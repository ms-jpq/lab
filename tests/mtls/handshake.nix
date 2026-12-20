{ package, pkgs, ... }:
let
  mtls = ../../packages/mtls/etc/local/nginx/include;
  nginx = ../../packages/nginx/etc/local/nginx;
  console = ../../packages/console/etc/local/nginx/http.d;
in
{
  name = "mtls-handshake";
  requiredFeatures.kvm = false;
  nodes.machine = {
    imports = [
      (package ../../packages/nginx).nixos
      (package ../../packages/mtls).nixos
    ];
    environment.systemPackages = [
      pkgs.openssl
      (pkgs.writeShellScriptBin "local-cert" (
        builtins.readFile ../../packages/local-certs/bin/local-cert.sh
      ))
    ];
    environment.etc = {
      "local/nginx/http.d/0-proxy-headers.nginx".source = nginx + "/http.d/0-proxy-headers.nginx";
      "local/nginx/include/mtls-server.nginx".source = mtls + "/mtls-server.nginx";
      "local/nginx/include/proxy-nginx.nginx".source = nginx + "/include/proxy-nginx.nginx";
      "local/nginx/server.d/admin.nginx".text = ''
        location /admin {
          access_log /var/log/nginx/admin.log combined;
          return 200 'admin';
        }
      '';
    };
    systemd.tmpfiles.rules = [ "d /run/local/nginx 0700 nginx nginx -" ];
    systemd.services.nginx = {
      wantedBy = pkgs.lib.mkForce [ ];
      serviceConfig.LoadCredential = "mtls.pem:/run/peer.pem";
    };
    services.nginx = {
      validateConfigFile = false;
      commonHttpConfig = ''
        include ${nginx}/http.d/0-proxy-ssl.nginx;
        include ${console}/1-console.nginx;
        include ${console}/1-https-alt.nginx;
        server {
          listen 127.0.0.1:8444 ssl;
          include ${mtls}/mtls-server.nginx;
          add_header Alt-Svc "h3";
          return 200 "$ssl_client_verify|$ssl_client_s_dn|$http_authorization";
        }
        server {
          listen 127.0.0.1:8080;
          location / {
            include ${mtls}/mtls-client.nginx;
            include ${mtls}/proxy-mtls.nginx;
            proxy_ssl_name $host;
            proxy_pass https://127.0.0.1:8444;
          }
        }
      '';
    };
  };
  testScript = ''
    machine.wait_for_unit("multi-user.target")
    machine.succeed("mkdir -p /etc/local/mtls")
    for ca in ["lab", "foreign"]:
        machine.succeed(
            f"local-cert --mode ca --name {ca} --out-cert /run/{ca}.crt "
            f"--out-key /run/{ca}.key --out-pem /run/{ca}.pem"
        )
    for mode, name, ca in [
        ("peer", "peer", "lab"),
        ("client", "client", "lab"),
        ("client", "other", "foreign"),
    ]:
        issue = (
            f"local-cert --mode {mode} --name {name}.home.arpa --in-ca-pem /run/{ca}.pem "
            f"--out-cert /run/{name}.crt --out-key /run/{name}.key --out-pem /run/{name}.pem"
        )
        if mode == "peer":
            issue += " --out-trust-anchor /etc/local/mtls/ca.crt"
        machine.succeed(issue)
        machine.fail(issue)

    with subtest("peer and client certificate purposes"):
        machine.succeed("cmp /run/lab.crt /etc/local/mtls/ca.crt")
        verify = "openssl verify -CAfile /run/lab.crt -purpose "
        machine.succeed(verify + "sslclient /run/client.crt /run/peer.crt")
        machine.succeed(verify + "sslserver -verify_hostname peer.home.arpa /run/peer.crt")
        machine.fail(verify + "sslserver /run/client.crt")

    machine.succeed("chmod 0644 /etc/local/mtls/ca.crt", "systemctl start nginx.service")
    machine.wait_for_open_port(8444)
    direct = (
        "curl -fsS --max-time 5 --cacert /run/lab.crt "
        "--resolve peer.home.arpa:8444:127.0.0.1 https://peer.home.arpa:8444/"
    )
    with subtest("only clients issued by the trusted CA can connect"):
        machine.fail(direct, direct + " --cert /run/other.pem")
        assert machine.succeed(direct + " --cert /run/client.pem") == "SUCCESS|CN=client.home.arpa|"

    with subtest("proxy verifies the peer name and removes HTTP credentials"):
        proxy = "curl -sS --max-time 5 http://127.0.0.1:8080/ "
        response = machine.succeed(
            proxy + "-H 'Host: peer.home.arpa' -H 'Authorization: Bearer fixture' -i"
        )
        assert response.endswith("SUCCESS|CN=peer.home.arpa|"), response
        assert "alt-svc:" not in response.lower(), response
        status = machine.succeed(proxy + "-H 'Host: wrong.home.arpa' -o /dev/null -w '%{http_code}'")
        assert status == "502", status

    console = (
        "curl -fsS --max-time 5 --resolve peer.home.arpa:8443:127.0.0.1 "
        "https://peer.home.arpa:8443/admin"
    )
    with subtest("unauthenticated requests never reach the console socket"):
        original = console + " --cacert /run/lab.crt"
        machine.fail(original, original + " --cert /run/other.pem")
        machine.succeed("test ! -s /var/log/nginx/admin.log")
        assert machine.succeed(original + " --cert /run/client.pem") == "admin"
        machine.succeed("test -s /var/log/nginx/admin.log")

    with subtest("replacing the CA and server credential revokes the old client"):
        machine.succeed(
            "local-cert --mode peer --name peer.home.arpa --in-ca-pem /run/foreign.pem "
            "--out-cert /run/next.crt --out-key /run/next.key --out-pem /run/next.pem",
            "mv /run/next.pem /run/peer.pem",
            "install -m 0644 /run/foreign.crt /etc/local/mtls/ca.crt",
            "systemctl restart nginx.service",
        )
        machine.wait_for_open_port(8443)
        rotated = console + " --cacert /run/foreign.crt"
        machine.fail(original + " --cert /run/other.pem", rotated + " --cert /run/client.pem")
        assert machine.succeed(rotated + " --cert /run/other.pem") == "admin"
        assert machine.succeed("wc -l < /var/log/nginx/admin.log").strip() == "2"
  '';
}
