{ package, ... }:
let
  gateway = ../../packages/http-gateway/etc/local/nginx;
  nginx = ../../packages/nginx/etc/local/nginx;
in
{
  name = "http-gateway-auth";
  requiredFeatures.kvm = false;

  nodes.machine =
    { pkgs, ... }:
    {
      imports = [
        (package ../../packages/nginx).nixos
        (package ../../packages/http-gateway).nixos
      ];
      environment.etc = {
        "local/nginx/njs".source = gateway + "/njs";
        "local/nginx/js_import.nginx".source = gateway + "/js_import.nginx";
        "local/nginx/include/validate.nginx".source = gateway + "/include/validate.nginx";
      };
      systemd.tmpfiles.rules = [
        "d /run/local/nginx 0755 nginx nginx -"
        "L+ /var/lib/local/nginx/gateway.htpasswd - - - - ${pkgs.writeText "gateway.htpasswd" "spot:{PLAIN}dogs\n"}"
      ];
      systemd.services.nginx = {
        environment.HTPASSWD_SECRET_FILE = "/run/credentials/nginx.service/htpasswd.secret";
        serviceConfig.SetCredential = [
          "htpasswd.secret:test-secret"
          "allowlist.nginx.js:export default ['public.test/']"
        ];
      };
      services.nginx = {
        validateConfigFile = false;
        prependConfig = "env HTPASSWD_SECRET_FILE;";
        commonHttpConfig = ''
          include ${nginx}/http.d/0-js.nginx;
          include ${nginx}/http.d/0-optimistic-host.nginx;
          include ${gateway}/http.d/0-auth.nginx;
        '';
      };
    };

  testScript = ''
    machine.wait_for_unit("nginx.service")
    with subtest("gateway credentials are private to nginx"):
        for name in ["htpasswd.secret", "allowlist.nginx.js"]:
            path = f"/run/credentials/nginx.service/{name}"
            machine.succeed(f"runuser -u nginx -- cat {path} >/dev/null")
            for user in ["systemd-network", "nobody"]:
                machine.fail(f"runuser -u {user} -- cat {path} >/dev/null")

    probe = "curl -sS --unix-socket /run/local/nginx/direct_auth.sock -o /dev/null -w '%{http_code}:%header{x-forwarded-user}'"
    for request, expected in [
        ("http://dogs.test/", "401:"),
        ("-u spot:wrong http://dogs.test/", "401:"),
        ("-u spot:dogs http://dogs.test/", "204:spot"),
        ("http://public.test/", "204:"),
    ]:
        actual = machine.succeed(f"{probe} {request}")
        assert actual == expected, (request, actual, expected)
  '';
}
