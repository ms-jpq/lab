{ package, ... }:
let
  gateway = ../../packages/http-gateway/etc/local/nginx;
  nginx = ../../packages/nginx/etc/local/nginx;
in
{
  name = "http-gateway-auth";

  nodes.machine =
    { ... }:
    {
      imports = [
        (package ../../packages/nginx).nixos
        (import ../openldap/identity.nix { }).nodes.machine
      ];
      environment.etc = {
        "local/nginx/include/https.nginx".text = "listen unix:/run/local/nginx/frontend.sock;";
        "local/nginx/njs".source = gateway + "/njs";
        "local/nginx/http.d/0-proxy-headers.nginx".source = nginx + "/http.d/0-proxy-headers.nginx";
      };
      systemd = {
        tmpfiles.rules = [
          "d /run/local/nginx/mtls 0755 nginx nginx -"
        ];
        services.nginx = {
          serviceConfig.SetCredential = [
            "gateway.session.js:export default Buffer.alloc(32, 1)"
            "allowlist.nginx.js:export default ['public.test/']"
          ];
        };
      };
      services.nginx = {
        validateConfigFile = false;
        commonHttpConfig = ''
          include ${nginx}/http.d/0-js.nginx;
          include ${nginx}/http.d/0-optimistic-host.nginx;
          js_import gateway from /etc/local/nginx/njs/gateway.js;
          server {
            listen unix:/run/local/nginx/frontend.sock;
            include /etc/local/nginx/njs/gateway.nginx;
          }
          server {
            listen unix:/run/local/nginx/gateway-https.sock default_server;
            add_header X-Forwarded-User $http_x_forwarded_user;
            add_header X-Forwarded-Groups $http_x_forwarded_groups;
            return 204;
          }
          include ${../../machines/opnsense/etc/local/nginx/http.d/1-llama.nginx};
          include ${../../machines/pfsense/etc/local/nginx/http.d/1-otlp.nginx};

          server {
            listen unix:/run/local/nginx/mtls/llama.orthanc.enp1s0.opnsense.home.arpa.sock;
            listen unix:/run/local/nginx/mtls/otlp.freenas.enp1s0.pfsense.home.arpa.sock;
            return 204;
          }
        '';
      };
    };

  testScript = ''
    machine.wait_for_unit("nginx.service")
    machine.wait_for_open_unix_socket("/run/openldap-auth/http.sock")
    with subtest("gateway credentials are private to nginx"):
        for name in ["gateway.session.js", "allowlist.nginx.js"]:
            path = f"/run/credentials/nginx.service/{name}"
            machine.succeed(f"runuser -u nginx -- cat {path} >/dev/null")
            for user in ["systemd-network", "nobody"]:
                machine.fail(f"runuser -u {user} -- cat {path} >/dev/null")

    probe = "curl -sS --unix-socket /run/local/nginx/frontend.sock -o /dev/null -w '%{http_code}:%header{x-forwarded-user}:%header{x-forwarded-groups}'"
    with subtest("each realm accepts only its own credentials"):
        accounts = {"gateway": "spot", "llama": "llama", "otlp": "otlp"}
        for realm in accounts:
            for owner, user in {**accounts, "none": "ungrouped"}.items():
                status = machine.succeed(f"{probe} -u {user}:test-only http://{realm}.test/").split(":")[0]
                assert status == ("204" if realm == owner else "401"), (realm, owner, status)

    for request, expected in [
        ("http://dogs.test/", "401::"),
        ("-u spot:wrong http://dogs.test/", "401::"),
        ("-u spot:test-only http://dogs.test/", "204:spot:gateway"),
        ("http://public.test/", "204::"),
    ]:
        actual = machine.succeed(f"{probe} {request}")
        assert actual == expected, (request, actual, expected)
  '';
}
