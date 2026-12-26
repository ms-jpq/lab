{ package, ... }:
let
  gateway = ../../packages/http-gateway/etc/local/nginx;
  nginx = ../../packages/nginx/etc/local/nginx;
in
{
  name = "http-gateway-auth";
  requiredFeatures.kvm = false;

  nodes.machine =
    { ... }:
    {
      imports = [ (package ../../packages/nginx).nixos ];
      environment.etc = {
        "local/nginx/njs".source = gateway + "/njs";
        "local/nginx/js_import.nginx".source = gateway + "/js_import.nginx";
        "local/nginx/include/validate.nginx".source = gateway + "/include/validate.nginx";
      };
      systemd = {
        tmpfiles.rules = [
          "d /run/local/nginx 0755 nginx nginx -"
          "d /run/local/nginx/mtls 0755 nginx nginx -"
        ];
        services.nginx = {
          serviceConfig.SetCredential = [
            "gateway.htpasswd:spot:{PLAIN}dogs"
            "gateway.htpasswd.js:export default Buffer.from('spot:{PLAIN}dogs')"
            "llama.htpasswd:llama:{PLAIN}grass"
            "otlp.htpasswd:otlp:{PLAIN}logs"
            "allowlist.nginx.js:export default ['public.test/']"
          ];
        };
      };
      services.nginx = {
        validateConfigFile = false;
        commonHttpConfig = ''
          include ${nginx}/http.d/0-js.nginx;
          include ${nginx}/http.d/0-optimistic-host.nginx;
          include ${gateway}/http.d/0-auth.nginx;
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
    with subtest("gateway credentials are private to nginx"):
        for name in ["gateway.htpasswd", "gateway.htpasswd.js", "llama.htpasswd", "otlp.htpasswd", "allowlist.nginx.js"]:
            path = f"/run/credentials/nginx.service/{name}"
            machine.succeed(f"runuser -u nginx -- cat {path} >/dev/null")
            for user in ["systemd-network", "nobody"]:
                machine.fail(f"runuser -u {user} -- cat {path} >/dev/null")

    with subtest("each realm accepts only its own credentials"):
        accounts = {"gateway": "spot:dogs", "llama": "llama:grass", "otlp": "otlp:logs"}
        for realm in accounts:
            socket = "htaccess" if realm == "gateway" else "gateway-https"
            for owner, credentials in accounts.items():
                status = machine.succeed(f"curl -sS --unix-socket /run/local/nginx/{socket}.sock -o /dev/null -w '%{{http_code}}' -u {credentials} http://{realm}.test/")
                assert status == ("204" if realm == owner else "401"), (realm, owner, status)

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
