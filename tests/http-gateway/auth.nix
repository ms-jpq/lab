{ package, ... }:
let
  gateway = ../../packages/http-gateway/etc/local/nginx;
  nginx = ../../packages/nginx/etc/local/nginx;
in
{
  name = "http-gateway-auth";

  nodes.machine =
    { pkgs, ... }:
    {
      imports = [
        (package ../../packages/nginx).nixos
        (import ../openldap/identity.nix { }).nodes.machine
      ];
      environment.etc = {
        "local/nginx/njs".source = gateway + "/njs";
        "local/nginx/http.d/0-proxy-headers.nginx".source = nginx + "/http.d/0-proxy-headers.nginx";
      };
      systemd = {
        tmpfiles.rules = [
          "d /run/local/nginx/mtls 0755 nginx nginx -"
          (builtins.readFile ../../packages/http-gateway/lib/tmpfiles.d/nginx-gateway.conf)
        ];
        services.nginx = {
          preStart = ''
            echo "export default '0123456789abcdef'.repeat(4)" > /run/local/nginx/gateway/session.js
          '';
        };
      };
      services.nginx = {
        validateConfigFile = false;
        commonHttpConfig = ''
          include ${
            pkgs.runCommand "auth.nginx" { nativeBuildInputs = [ pkgs.gnum4 ]; } ''
              set -Eeuo pipefail
              m4 --prefix-builtins --fatal-warnings '-DENV_GATEWAY_ROUTES=gateway:gateway.*,gateway:dogs.test,llama:llama.*,otlp:otlp.*' ${../../packages/unix/lib/libexec/m4/prelude.m4} ${gateway}/http.d/0-auth.m4.nginx > "$out"
            ''
          };
          include ${nginx}/http.d/0-js.nginx;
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
          server {
            listen unix:/run/local/nginx/mtls/console.freenas.enp1s0.pfsense.home.arpa.sock;
            location /media/ {
              add_header Set-Cookie "app=spot; Path=/media/";
              return 200 "$request_uri";
            }
            location /bt/ {
              add_header Set-Cookie "app=spot; Path=/";
              return 200 "$request_uri";
            }
          }
          include ${../../machines/pfsense/etc/local/nginx/http.d/1-bt.nginx};
          include ${../../machines/pfsense/etc/local/nginx/http.d/1-media.nginx};
          include ${../../machines/opnsense/etc/local/nginx/http.d/1-llama.nginx};
          include ${../../machines/pfsense/etc/local/nginx/http.d/1-otlp.nginx};
        '';
      };
    };

  testScript = ''
    from base64 import b64encode

    machine.wait_for_unit("nginx.service")
    machine.wait_for_open_unix_socket("/run/openldap-auth/http.sock")
    with subtest("the session key is private to nginx"):
        path = "/run/local/nginx/gateway/session.js"
        machine.succeed(f"runuser -u nginx -- cat {path} >/dev/null")
        for user in ["systemd-network", "nobody"]:
            machine.fail(f"runuser -u {user} -- cat {path} >/dev/null")

    curl = "curl -sS --unix-socket /run/local/nginx/frontend.sock"
    probe = curl + " -o /dev/null -w '%{http_code}:%header{x-forwarded-user}:%header{x-forwarded-groups}'"
    with subtest("FreeNAS apps serve their hostname root"):
        backend = "curl -fsS --unix-socket /run/local/nginx/gateway-https.sock"
        for app in ["bt", "media"]:
            for path in ["/", "/dogs/spot?format=json"]:
                response = machine.succeed(f"{backend} -w '|%header{{set-cookie}}' http://{app}.dogs.test{path}")
                assert response == f"/{app}{path}|app=spot; Path=/", response

    services = {"gateway": "spot", "llama": "llama", "otlp": "otlp"}
    for service, user in services.items():
        with subtest(f"{service} requires its own group"):
            site = f"http://{service}.dogs.test"
            for account in services.values():
                actual = machine.succeed(f"{probe} -u {account}:test-only {site}/")
                expected = f"204:{account}:{service}" if account == user else "403::"
                assert actual == expected, (service, account, actual)
            challenge = machine.succeed(f"{curl} -o /dev/null -w '%header{{www-authenticate}}' {site}/")
            assert challenge == f'Basic realm="{service}"', challenge
            browser = f"{curl} -H 'Accept: text/html' -H 'Origin: {site}' -c /tmp/session"
            page = machine.succeed(f"{browser} -i {site}/fetch?dog=spot")
            assert "401" in page and "www-authenticate:" not in page.lower(), page
            assert 'action="/_gateway/welcome"' in page and 'value="/fetch?dog=spot"' in page, page
            other = next(account for account in services.values() if account != user)
            denied = machine.succeed(f"{browser} -i -u {other}:test-only {site}/fetch?dog=spot")
            assert "403" in denied and 'action="/_gateway/welcome"' in denied and 'value="/fetch?dog=spot"' in denied, denied
            wrong = f"{browser} -d 'username={user}&password=wrong&redirect=/fetch?dog=spot'"
            retry = machine.succeed(f"{wrong} -i {site}/_gateway/welcome")
            assert "401" in retry.splitlines()[0] and "set-cookie:" not in retry.lower(), retry
            assert 'action="/_gateway/welcome"' in retry and 'value="/fetch?dog=spot"' in retry, retry
            assert f'name="username" value="{user}"' in retry, retry
            login = f"{browser} -d 'username={user}&password=test-only&redirect=/fetch?dog=spot'"
            status = machine.succeed(f"{login} -o /dev/null -w '%{{http_code}}:%header{{location}}' {site}/_gateway/welcome")
            assert status in ("303:/fetch?dog=spot", f"303:{site}/fetch?dog=spot"), status
            headers = curl + " -o /dev/null -w '%{http_code}:%header{x-cookie}:%header{x-authorization}'"
            cookies = "dog=spot; gateway=invalid; __Secure-gateway=invalid; toy=ball"
            basic = machine.succeed(f"{headers} -u {user}:test-only -H 'Cookie: {cookies}' {site}/")
            assert basic == "204:dog=spot; toy=ball:", basic
            session = f"{headers} -b /tmp/session -b dog=spot"
            token = b64encode(f"{user}:test-only".encode()).decode()
            for scheme in ["Bearer", "Token"]:
                auth = f"-H 'Authorization: {scheme} {token}'"
                assert machine.succeed(f"{headers} {auth} {site}/") == "204::"
                assert machine.succeed(f"{session} {auth} {site}/") == "204:dog=spot:"
            bearer = machine.succeed(f"{session} -H 'Authorization: Bearer app' {site}/")
            assert bearer == "204:dog=spot:", bearer
            basic = machine.succeed(f"{session} -u {user}:wrong {site}/")
            assert basic == "204:dog=spot:", basic
            for target in services:
                url = f"http://{target}.dogs.test/fetch"
                actual = machine.succeed(f"{probe} -b /tmp/session {url}")
                assert actual == (f"204:{user}:{service}" if target == service else "401::"), (target, actual)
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
