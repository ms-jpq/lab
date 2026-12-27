{ pkgs, fixturePackage, ... }@args:
let
  flux = fixturePackage ../../packages/flux;
  artifacts = import ./artifacts.nix args;
in
{
  name = "flux-bootstrap";
  nodes.machine = { config, lib, ... }: {
    imports = [ flux.nixos ];
    virtualisation = {
      memorySize = 4096;
      diskSize = 8192;
      cores = 4;
    };
    networking.firewall.enable = false;
    services.k3s = {
      enable = true;
      disable = [
        "traefik"
        "metrics-server"
        "local-storage"
      ];
      extraFlags = [ "--cluster-domain=cluster.home.arpa" ];
      images = [ config.services.k3s.package.airgap-images ];
    };
    environment.systemPackages = [
      flux.out
      pkgs.rclone
      pkgs.fluxcd
      pkgs.sops
      pkgs.gojq
    ];
    environment.variables.KUBECONFIG = "/etc/rancher/k3s/k3s.yaml";
    systemd.services.k3s.name = lib.mkForce "0-k3s.service";
    systemd.units."0-flux-bootstrap.service".text = ''
      ${builtins.readFile ../../packages/flux/lib/systemd/system/0-flux-bootstrap.service}
      [Service]
      LoadCredentialEncrypted=
      LoadCredential=flux-install.yml:${artifacts}/flux-install.yml
      LoadCredential=flux-init.yml:${artifacts}/flux-init.yml
    '';
    systemd.services.bucket = {
      serviceConfig = {
        EnvironmentFile = "${../../packages/flux/share/doc/flux/examples/flux.env}";
        ExecStart = "${pkgs.rclone}/bin/rclone serve s3 /srv/s3 --addr 192.0.2.1:9000 --auth-key \${SEC_FLUX_RO_AWS_ACCESS_KEY_ID},\${SEC_FLUX_RO_AWS_SECRET_ACCESS_KEY}";
      };
    };
  };

  testScript = ''
    import json
    from shlex import quote

    kube = "k3s kubectl -n flux-system"

    def resource(name):
        return json.loads(machine.succeed(f"{kube} get {name} -o json"))

    def history():
        releases = json.loads(machine.succeed("helm history root -n flux-system -o json"))
        return [(r["revision"], r["status"]) for r in releases]

    with subtest("local Helm installs revision 1 with no object store"):
        machine.wait_for_unit("0-k3s.service")
        machine.succeed("systemctl start 0-flux-bootstrap.service", timeout=660)
        machine.succeed(
            "test -f /var/lib/rancher/k3s/bootstrap/done",
            f"{kube} get bucket/mein kustomization/mein secret/flux-s3 secret/sops-age",
        )
        assert history() == [(1, "deployed")]
        assert not machine.succeed(f"{kube} get helmrelease/root configmap/bucket-probe --ignore-not-found -o name")

    with subtest("download the published tree using the installed Bucket and Secret"):
        machine.succeed(
            "ip address add 192.0.2.1/32 dev lo",
            "mkdir -p /srv/s3/flux",
            "cp -R ${artifacts}/mein /srv/s3/flux/",
            "systemctl start bucket.service",
        )
        machine.wait_for_open_port(9000, addr="192.0.2.1")
        source = resource("bucket/mein")["spec"]
        sync = resource("kustomization/mein")["spec"]
        assert sync["sourceRef"]["kind"] == "Bucket" and sync["sourceRef"]["name"] == "mein"
        credentials = source["secretRef"]["name"]
        machine.succeed(
            f"{kube} get secret/{credentials} -o json > /run/s3.json",
            "export AWS_ACCESS_KEY_ID=$(gojq -r '.data.accesskey | @base64d' /run/s3.json) && "
            "export AWS_SECRET_ACCESS_KEY=$(gojq -r '.data.secretkey | @base64d' /run/s3.json) && "
            f"rclone copy --s3-provider Other --s3-env-auth --s3-endpoint http://{source['endpoint']} "
            f":s3:{source['bucketName']}/{source['prefix']} /run/tree/{source['prefix']}",
        )

    with subtest("build the Kustomization and decrypt each SOPS shard"):
        decryption = sync["decryption"]
        assert decryption["provider"] == "sops"
        key = decryption["secretRef"]["name"]
        machine.succeed(
            f"{kube} get secret/{key} -o json | gojq -er '.data[\"identity.agekey\"] | @base64d' > /run/key",
            f"flux build ks mein --path /run/tree/{sync['path']} > /run/manifests.yaml",
            # flux build replaces encrypted Secret values with **SOPS**.
            f"cp /run/tree/{sync['path']}/root.yaml /run/root.yaml",
            """set -eo pipefail
            export SOPS_AGE_KEY_FILE=/run/key
            gojq --yaml-input -ec 'select(.kind == "Secret")' /run/root.yaml | while read -r object; do
              sops decrypt --input-type json --output-type json /dev/stdin <<< "$object" | k3s kubectl apply -f -
            done""",
            """gojq --yaml-input -ec 'select(.kind == "HelmRelease")' /run/manifests.yaml > /run/release.json""",
            "k3s kubectl apply -f /run/release.json",
        )

    with subtest("upgrade revision 1 using the HelmRelease chart and merged values"):
        spec = resource("helmrelease/root")["spec"]
        chart = spec["chart"]["spec"]
        assert chart["sourceRef"]["kind"] == "Bucket" and chart["sourceRef"]["name"] == "mein"
        assert chart["reconcileStrategy"] == "Revision"
        machine.succeed(
            "flux debug hr root --show-values > /run/values.yaml",
            f"helm upgrade -n flux-system -f /run/values.yaml -- root {quote('/run/tree/' + chart['chart'])}",
        )
        assert history() == [(1, "superseded"), (2, "deployed")]
        probe = resource("configmap/bucket-probe")
        assert probe["data"]["origin"] == "bucket", probe
        assert probe["metadata"]["annotations"]["meta.helm.sh/release-name"] == "root", probe
        assert "bucket-probe" in machine.succeed("helm get manifest root -n flux-system --revision 2")
  '';
}
