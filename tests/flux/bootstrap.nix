{ pkgs, fixturePackage, ... }@args:
let
  flux = fixturePackage ../../packages/flux;
  artifacts = import ./artifacts.nix args;
  offlineInstaller = pkgs.writeShellScriptBin "flux-operator" ''
    set -Eeuo pipefail
    shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

    [[ $# == 3 && $1 == install && $2 == -f ]]
    ${pkgs.fluxcd-operator}/bin/flux-operator "$@" --help >/dev/null
    test ! -e /run/fail-install

    CONFIG=${pkgs.fluxcd-operator.src}/config
    DIST="$(printf '%s\n' "$CONFIG"/data/flux/v* | sort -V | tail -1)"
    CRDS=("$CONFIG/crd/bases/fluxcd.controlplane.io_fluxinstances.yaml")
    for COMPONENT in $(gojq --yaml-input -er '.spec.components[]' "$3"); do
      CRDS+=("$DIST/$COMPONENT.yaml")
    done
    gojq --yaml-input --slurp '{apiVersion:"v1",kind:"List",items:map(select(.kind == "CustomResourceDefinition"))}' "''${CRDS[@]}" > /run/crds.json
    k3s kubectl apply --server-side -f /run/crds.json
    k3s kubectl wait --for=condition=Established -f /run/crds.json
    k3s kubectl create namespace flux-system
    k3s kubectl apply -n flux-system --server-side --validate=strict -f "$3"
  '';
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
    environment = {
      systemPackages = [
        flux.out
        pkgs.rclone
        pkgs.fluxcd
        pkgs.sops
        pkgs.gojq
      ];
      variables.KUBECONFIG = "/etc/rancher/k3s/k3s.yaml";
    };
    systemd = {
      units."0-flux-bootstrap.service".text = ''
        ${builtins.readFile ../../packages/flux/lib/systemd/system/0-flux-bootstrap.service}
        [Service]
        Restart=no
        ExecSearchPath=
        ExecSearchPath=${offlineInstaller}/bin:%t/current-system/sw/bin
        LoadCredentialEncrypted=
        LoadCredential=flux-init.yml:${artifacts}/flux-init.yml
      '';
      services = {
        k3s.name = lib.mkForce "0-k3s.service";
        bucket = {
          serviceConfig = {
            EnvironmentFile = "${../../packages/flux/share/doc/flux/examples/flux.env}";
            ExecStart = "${pkgs.rclone}/bin/rclone serve s3 /srv/s3 --addr 192.0.2.1:9000 --auth-key \${SEC_FLUX_RO_AWS_ACCESS_KEY_ID},\${SEC_FLUX_RO_AWS_SECRET_ACCESS_KEY}";
          };
        };
      };
    };
  };

  testScript = ''
    from json import loads
    from shlex import quote

    kube = "k3s kubectl -n flux-system"

    def resource(name: str) -> object:
        return loads(machine.succeed(f"{kube} get {name} -o json"))

    def revision(release: object) -> tuple[int, str]:
        match release:
            case {"revision": int(number), "status": str(status)}:
                return number, status
            case _:
                raise AssertionError(release)

    def history() -> list[tuple[int, str]]:
        releases = loads(machine.succeed("env -u KUBECONFIG helm history flux-system -n flux-system -o json"))
        return [revision(release) for release in releases]

    with subtest("a failed operator install leaves bootstrap retryable"):
        machine.wait_for_unit("0-k3s.service")
        machine.succeed("touch /run/fail-install")
        machine.fail("systemctl start 0-flux-bootstrap.service")
        machine.succeed("test ! -e /var/lib/rancher/k3s/bootstrap/done", "rm /run/fail-install")
        assert not machine.succeed(f"{kube} get secret -l owner=helm,name=flux-system -o name")

    with subtest("local Helm installs revision 1 with no object store"):
        machine.succeed("systemctl start 0-flux-bootstrap.service", timeout=660)
        machine.succeed(
            "test -f /var/lib/rancher/k3s/bootstrap/done",
            f"{kube} get fluxinstance/flux bucket/mein kustomization/mein secret/flux-s3 secret/sops-age",
        )
        assert history() == [(1, "deployed")]
        assert not machine.succeed(f"{kube} get helmrelease/flux-system configmap/bucket-probe --ignore-not-found -o name")

    with subtest("download the published tree using the installed Bucket and Secret"):
        machine.succeed(
            "ip address add 192.0.2.1/32 dev lo",
            "mkdir -p /srv/s3/flux",
            "cp -R ${artifacts}/mein /srv/s3/flux/",
            "systemctl start bucket.service",
        )
        machine.wait_for_open_port(9000, addr="192.0.2.1")
        match resource("bucket/mein"):
            case {"spec": {
                "secretRef": {"name": str(credentials)},
                "endpoint": str(endpoint),
                "bucketName": str(bucket),
                "prefix": str(prefix),
            }}:
                pass
            case unexpected:
                raise AssertionError(unexpected)
        machine.succeed(
            f"{kube} get secret/{credentials} -o json > /run/s3.json",
            "export AWS_ACCESS_KEY_ID=$(gojq -r '.data.accesskey | @base64d' /run/s3.json) && "
            "export AWS_SECRET_ACCESS_KEY=$(gojq -r '.data.secretkey | @base64d' /run/s3.json) && "
            f"rclone copy --s3-provider Other --s3-env-auth --s3-endpoint http://{endpoint} "
            f":s3:{bucket}/{prefix} /run/tree/{prefix}",
        )

    with subtest("build the Kustomization and decrypt each release Secret"):
        match resource("kustomization/mein"):
            case {"spec": {
                "sourceRef": {"kind": "Bucket", "name": "mein"},
                "decryption": {"provider": "sops", "secretRef": {"name": str(key)}},
                "path": str(path),
            }}:
                pass
            case unexpected:
                raise AssertionError(unexpected)
        machine.succeed(
            f"{kube} get secret/{key} -o json | gojq -er '.data[\"identity.agekey\"] | @base64d' > /run/key",
            f"flux build ks mein --path /run/tree/{path} > /run/manifests.yaml",
            """set -eo pipefail
            export SOPS_AGE_KEY_FILE=/run/key
            gojq --yaml-input -ec 'select(.kind == "Secret")' /run/tree/mein/manifests/*.yaml | while read -r object; do
              sops decrypt --input-type json --output-type json /dev/stdin <<< "$object" | k3s kubectl apply -f -
            done""",
            """gojq --yaml-input --slurp -ec '{apiVersion:"v1",kind:"List",items:map(select(.kind == "HelmRelease"))}' /run/manifests.yaml > /run/release.json""",
            "k3s kubectl apply -f /run/release.json",
        )

    with subtest("upgrade revision 1 using the HelmRelease chart and merged values"):
        match resource("helmrelease/flux-system"):
            case {"spec": {"chart": {"spec": {
                "sourceRef": {"kind": "Bucket", "name": "mein"},
                "reconcileStrategy": "Revision",
                "chart": str(chart),
            }}}}:
                pass
            case unexpected:
                raise AssertionError(unexpected)
        machine.succeed(
            "flux debug hr flux-system --show-values > /run/values.yaml",
            f"helm upgrade -n flux-system -f /run/values.yaml -- flux-system {quote('/run/tree/' + chart)}",
        )
        assert history() == [(1, "superseded"), (2, "deployed")]

    with subtest("install independent folder releases"):
        for name in ("crds", "probe"):
            machine.succeed(
                f"flux debug hr {name} --show-values > /run/values.yaml",
                f"helm install -n flux-system -f /run/values.yaml -- {name} /run/tree/mein/{name}.tgz",
            )
        match resource("namespace/dogs"):
            case {"metadata": {"labels": {"owner": "rover"}, "annotations": {"meta.helm.sh/release-name": "crds"}}}:
                pass
            case unexpected:
                raise AssertionError(unexpected)
        match resource("configmap/bucket-probe"):
            case {"data": {"origin": "bucket"}, "metadata": {"annotations": {"meta.helm.sh/release-name": "probe"}}}:
                pass
            case unexpected:
                raise AssertionError(unexpected)
        assert "bucket-probe" not in machine.succeed("helm get manifest flux-system -n flux-system --revision 2")
  '';
}
