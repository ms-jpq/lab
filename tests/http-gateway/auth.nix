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
          ];
        };
      };
      services.nginx = {
        validateConfigFile = false;
        commonHttpConfig = ''
          include ${nginx}/http.d/0-js.nginx;
          include ${nginx}/http.d/0-optimistic-host.nginx;
          server {
            listen unix:/run/local/nginx/frontend.sock;
            include /etc/local/nginx/njs/gateway.nginx;
          }
          server {
            listen unix:/run/local/nginx/gateway-https.sock default_server;
            listen unix:/run/local/nginx/mtls/llama.orthanc.enp1s0.opnsense.home.arpa.sock;
            listen unix:/run/local/nginx/mtls/otlp.freenas.enp1s0.pfsense.home.arpa.sock;
            add_header X-Forwarded-User $http_x_forwarded_user;
            add_header X-Forwarded-Groups $http_x_forwarded_groups;
            add_header X-Cookie $http_cookie;
            add_header X-Authorization $http_authorization;
            return 204;
          }
          include ${../../machines/opnsense/etc/local/nginx/http.d/1-llama.nginx};
          include ${../../machines/pfsense/etc/local/nginx/http.d/1-otlp.nginx};
        '';
      };
    };

  testScript = ''
    machine.wait_for_unit("nginx.service")
    machine.wait_for_open_unix_socket("/run/openldap-auth/http.sock")
    with subtest("the session key is private to nginx"):
        path = "/run/credentials/nginx.service/gateway.session.js"
        machine.succeed(f"runuser -u nginx -- cat {path} >/dev/null")
        for user in ["systemd-network", "nobody"]:
            machine.fail(f"runuser -u {user} -- cat {path} >/dev/null")

    curl = "curl -sS --unix-socket /run/local/nginx/frontend.sock"
    probe = curl + " -o /dev/null -w '%{http_code}:%header{x-forwarded-user}:%header{x-forwarded-groups}'"
    with subtest("each realm accepts only its own credentials"):
        accounts = {"gateway": "spot", "llama": "llama", "otlp": "otlp"}
        for realm in accounts:
            for owner, user in {**accounts, "none": "ungrouped"}.items():
                status = machine.succeed(f"{probe} -u {user}:test-only http://{realm}.test/").split(":")[0]
                assert status == ("204" if realm == owner else "401"), (realm, owner, status)

    for realm, user in accounts.items():
        with subtest(f"{realm} browser and API authentication"):
            site = f"http://{realm}.dogs.test"
            challenge = machine.succeed(f"{curl} -o /dev/null -w '%header{{www-authenticate}}' {site}/")
            assert challenge == f'Basic realm="{realm}"', challenge
            browser = f"{curl} -H 'Accept: text/html' -H 'Origin: {site}' -c /tmp/session"
            page = machine.succeed(f"{browser} -i {site}/fetch?dog=spot")
            assert "401" in page and "www-authenticate:" not in page.lower(), page
            assert 'action="/_gateway/welcome"' in page and 'value="/fetch?dog=spot"' in page, page
            login = f"{browser} -d 'username={user}&password=test-only&redirect=/fetch?dog=spot'"
            status = machine.succeed(f"{login} -o /dev/null -w '%{{http_code}}:%header{{location}}' {site}/_gateway/welcome")
            assert status in ("303:/fetch?dog=spot", f"303:{site}/fetch?dog=spot"), status
            headers = curl + " -o /dev/null -w '%{http_code}:%header{x-cookie}:%header{x-authorization}'"
            cookies = "dog=spot; gateway=invalid; __Secure-gateway=invalid; toy=ball"
            basic = machine.succeed(f"{headers} -u {user}:test-only -H 'Cookie: {cookies}' {site}/")
            assert basic == "204:dog=spot; toy=ball:", basic
            session = f"{headers} -b /tmp/session -b dog=spot"
            bearer = machine.succeed(f"{session} -H 'Authorization: Bearer app' {site}/")
            assert bearer == "204:dog=spot:Bearer app", bearer
            basic = machine.succeed(f"{session} -u {user}:wrong {site}/")
            assert basic == "204:dog=spot:", basic
            for target, account in accounts.items():
                url = f"http://{target}.dogs.test/fetch"
                actual = machine.succeed(f"{probe} -b /tmp/session {url}")
                assert actual == (f"204:{user}:{realm}" if target == realm else "401::"), actual
                fallback = machine.succeed(f"{probe} -b /tmp/session -u {account}:test-only {url}")
                assert fallback == f"204:{account}:{target}", fallback
            machine.succeed(f"{browser} -b /tmp/session -o /dev/null {site}/_gateway/die")
            assert machine.succeed(f"{probe} -b /tmp/session {site}/") == "401::"

    for request, expected in [
        ("http://dogs.test/", "401::"),
        ("-u spot:wrong http://dogs.test/", "401::"),
        ("-u spot:test-only http://dogs.test/", "204:spot:gateway"),
        ("http://public.test/", "401::"),
    ]:
        actual = machine.succeed(f"{probe} {request}")
        assert actual == expected, (request, actual, expected)
  '';
}
