{ package, pkgs, ... }:
let
  fqdn = "peer.lan.router.home.arpa";
  mtls = ../../packages/mtls/etc/local/nginx/include;
  nginx = ../../packages/nginx/etc/local/nginx;
  console = ../../packages/console/etc/local/nginx/http.d;
  telemetry = ../../packages/telemetry-collector;
  declarations = pkgs.lib.fileset.toSource {
    root = ../..;
    fileset = pkgs.lib.fileset.unions [
      ../../packages/console/etc/local/default/console.mtls-server.env
      ../../packages/journal-remote/etc/local/default/journal-remote.mtls-client.env
      ../../packages/journald/etc/local/default/journald.mtls-server.env
      ../../packages/k3s/etc/local/default/k8s.mtls-server.env
      ../../packages/llama-cpp/etc/local/default/llama-cpp.mtls-server.env
      ../../packages/mtls/etc/local/default/mtls.mtls-client.env
      ../../packages/node-exporter/etc/local/default/node-exporter.mtls-server.env
      ../../packages/telemetry-collector/etc/local/default/telemetry-collector.mtls-client.env
      ../../packages/telemetry-collector/etc/local/default/telemetry-collector.mtls-server.env
    ];
  };
  portals = pkgs.runCommand "portals.nginx" { nativeBuildInputs = [ pkgs.gnum4 ]; } ''
    ln -s ${declarations}/packages packages
    m4 --prefix-builtins --fatal-warnings \
      -DENV_INTERNAL_FQDN=${fqdn} \
      -DENV_MTLS_MODE=peer \
      -DENV_JOURNAL_HOSTS=remote.lan.router.home.arpa \
      -DENV_PROMETHEUS_HOSTS=${fqdn},ENV_JOURNAL_HOSTS \
      -DENV_MTLS_CLIENTS=console.remote.lan.router.home.arpa@127.0.0.2,llama.remote.example.org@127.0.0.2 \
      ${../../packages/unix/lib/libexec/m4}/prelude.m4 \
      ${../../packages/mtls/etc/local/nginx/stream.d/1-mtls.m4.nginx} > "$out"
    substituteInPlace "$out" --replace-fail '[::]:8443' '127.0.0.1:8443' --replace-fail 'ipv6only=off' ""
  '';
in
{
  name = "mtls-handshake";
  nodes.machine = {
    imports = [
      (package ../../packages/nginx).nixos
      (package ../../packages/mtls).nixos
    ];
    environment = {
      systemPackages = [
        pkgs.mcp-grafana
        pkgs.openssl
        (pkgs.writeShellScriptBin "local-cert" (
          builtins.readFile ../../packages/local-certs/bin/local-cert.sh
        ))
      ];
      etc = {
        "local/nginx/include/mtls-client.nginx".source = mtls + "/mtls-client.nginx";
        "local/nginx/include/mtls-server.nginx".source = mtls + "/mtls-server.nginx";
        "local/nginx/server.d/admin.nginx".text = ''
          location /admin {
            access_log /var/log/nginx/admin.log combined;
            return 200 'admin';
          }
        '';
      };
    };
    users.groups.telemetry = { };
    systemd = {
      units."0-grafana-mcp.service".text = builtins.readFile (
        telemetry + "/lib/systemd/system/0-grafana-mcp.service"
      );
      tmpfiles.rules = [
        "d /run/local 0755 nginx nginx -"
        "d /run/local/llama 0700 nginx nginx -"
        "d /run/local/otelcol-contrib 0700 nginx nginx -"
        "d /run/local/nginx 0700 nginx nginx -"
        "d /run/local/nginx/mtls 0700 nginx nginx -"
      ];
      services.nginx = {
        aliases = [ "grafana.service" ];
        wantedBy = pkgs.lib.mkForce [ ];
        serviceConfig.LoadCredential = [
          "mtls.pem:/run/peer.pem"
          "remote.pem:/run/remote.pem"
        ];
      };
    };
    services.nginx = {
      validateConfigFile = false;
      streamConfig = ''
        include ${nginx}/stream.d/0-proxy-ssl.nginx;
        include ${portals};
        ${pkgs.lib.concatMapStrings
          (peer: ''
            server {
              listen unix:/run/local/nginx/${peer}.sock;
              include ${mtls}/mtls-client.nginx;
              proxy_ssl_name ${peer};
              proxy_pass 127.0.0.1:8444;
            }
          '')
          [
            fqdn
            "wrong.home.arpa"
          ]
        }
      '';
      commonHttpConfig = ''
        include ${console}/1-console.nginx;
        server {
          listen 127.0.0.53:3000;
          location = /grafana/api/datasources {
            default_type application/json;
            return 200 '[{"uid":"dogs","name":"dogs","type":"prometheus"}]';
          }
        }
        include ${../../packages/journald/etc/local/nginx/http.d/1-systemd-journal-gatewayd.nginx};
        server {
          listen unix:/run/local/llama/server.sock;
          return 200 "llama$request_uri";
        }
        server {
          listen unix:/run/local/otelcol-contrib/otlp.sock;
          return 200 "otlp$request_uri";
        }
        server {
          listen unix:/run/local/node-exporter.sock;
          return 200 "metrics$request_uri";
        }
        server {
          listen unix:/run/local/systemd-journal-gatewayd.sock;
          return 200 "journal$request_uri";
        }
        server {
          listen 127.0.0.2:8443 ssl proxy_protocol;
          ssl_certificate /run/credentials/nginx.service/remote.pem;
          ssl_certificate_key /run/credentials/nginx.service/remote.pem;
          ssl_client_certificate /etc/local/mtls/ca.crt;
          ssl_verify_client on;
          return 200 "$ssl_server_name|$ssl_client_s_dn";
        }
        server {
          listen 127.0.0.1:8444 ssl proxy_protocol;
          include ${mtls}/mtls-server.nginx;
          return 200 "$ssl_client_verify|$ssl_client_s_dn|$http_authorization";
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
    for mode, name, cn, ca in [
        ("peer", "peer", "${fqdn}", "lab"),
        ("client", "client", "client.home.arpa", "lab"),
        ("client", "other", "other.home.arpa", "foreign"),
    ]:
        issue = (
            f"local-cert --mode {mode} --name {cn} --in-ca-pem /run/{ca}.pem "
            f"--out-cert /run/{name}.crt --out-key /run/{name}.key --out-pem /run/{name}.pem"
        )
        if mode == "peer":
            issue += " --out-trust-anchor /etc/local/mtls/ca.crt"
        machine.succeed(issue)
        machine.fail(issue)

    machine.succeed(
        "local-cert --mode server --name remote.example.org --in-ca-pem /run/lab.pem "
        "--out-cert /run/remote.crt --out-key /run/remote.key --out-pem /run/remote.pem"
    )

    with subtest("peer, server and client certificate purposes"):
        machine.succeed("cmp /run/lab.crt /etc/local/mtls/ca.crt")
        verify = "openssl verify -CAfile /run/lab.crt -purpose "
        machine.succeed(verify + "sslclient /run/client.crt /run/peer.crt")
        machine.succeed(verify + "sslserver -verify_hostname ${fqdn} /run/peer.crt")
        machine.fail(verify + "sslserver /run/client.crt")
        machine.succeed(verify + "sslserver -verify_hostname llama.remote.example.org /run/remote.crt")
        machine.fail(verify + "sslclient /run/remote.crt")

        machine.succeed(verify + "sslserver -verify_hostname llama.${fqdn} /run/peer.crt")
        machine.succeed(verify + "sslserver -verify_hostname k8s.${fqdn} /run/peer.crt")
        machine.fail(verify + "sslserver -verify_hostname llama.peer.example.net /run/peer.crt")

    machine.succeed("chmod 0644 /etc/local/mtls/ca.crt", "systemctl start nginx.service")
    machine.wait_for_open_port(8444)
    direct = (
        "curl -fsS --max-time 5 --haproxy-protocol --cacert /run/lab.crt "
        "--resolve ${fqdn}:8444:127.0.0.1 https://${fqdn}:8444/"
    )
    with subtest("only clients issued by the trusted CA can connect"):
        machine.fail(direct, direct + " --cert /run/other.pem")
        assert machine.succeed(direct + " --cert /run/client.pem") == "SUCCESS|CN=client.home.arpa|"

    with subtest("the stream verifies the peer and passes the request unchanged"):
        def tunnel(peer):
            return f"curl -fsS --max-time 5 --unix-socket /run/local/nginx/{peer}.sock http://localhost/"

        response = machine.succeed(tunnel("${fqdn}") + " -H 'Authorization: Bearer fixture'")
        assert response == "SUCCESS|CN=${fqdn}|Bearer fixture", response
        machine.fail(tunnel("wrong.home.arpa"))

    def portal(name, uri):
        return f"curl -fsS --max-time 5 --haproxy-protocol --resolve {name}:8443:127.0.0.1 https://{name}:8443{uri}"

    with subtest("Grafana MCP portal requires a trusted client certificate"):
        machine.succeed("systemctl start 0-grafana-mcp.service")
        mcp = portal("grafana-mcp.${fqdn}", "/mcp") + " --cacert /run/lab.crt"
        request = mcp + """ -H 'Content-Type: application/json' -H 'Accept: application/json, text/event-stream' -d '{"jsonrpc":"2.0","method":"tools/call","params":{"name":"list_datasources","arguments":{}},"id":1}'"""
        authenticated = request + " --cert /run/client.pem"
        result = machine.wait_until_succeeds(authenticated, timeout=30)
        assert "dogs" in result and "prometheus" in result, result
        machine.fail(request, request + " --cert /run/other.pem")
        assert "dogs" in machine.succeed(authenticated + " -H 'Host: console.dogs.test'")

    console = portal("console.${fqdn}", "/admin")
    with subtest("unauthenticated requests never reach the console socket"):
        original = console + " --cacert /run/lab.crt"
        machine.fail(original, original + " --cert /run/other.pem")
        machine.fail(original + " --cert /run/remote.pem")
        machine.succeed("test ! -s /var/log/nginx/admin.log")
        assert machine.succeed(original + " --cert /run/client.pem") == "admin"
        machine.succeed("test -s /var/log/nginx/admin.log")

    with subtest("only remote services get client sockets"):
        for service in ["console", "journal", "metrics"]:
            machine.succeed(f"test -S /run/local/nginx/mtls/{service}.remote.lan.router.home.arpa.sock")
            machine.succeed(f"test ! -e /run/local/nginx/mtls/{service}.${fqdn}.sock")

    with subtest("the remote service authenticates the original client through the relay"):
        remote = portal("llama.remote.example.org", "/") + " --cacert /run/lab.crt"
        machine.fail(remote, remote + " --cert /run/other.pem")
        assert machine.succeed(remote + " --cert /run/client.pem") == "llama.remote.example.org|CN=client.home.arpa"
        local = "curl -fsS --max-time 5 --unix-socket /run/local/nginx/mtls/llama.remote.example.org.sock http://localhost/"
        assert machine.succeed(local) == "llama.remote.example.org|CN=${fqdn}"

    with subtest("SNI selects the service independently of HTTP Host"):
        for name in ["llama.wrong.home.arpa", "llama.peer.home.arpa", "llama.peer.example.net"]:
            machine.fail(portal(name, "/") + " --insecure --cert /run/client.pem")
        for service, uri in [("llama", "/v1/models?q=1"), ("otlp", "/v1/traces"), ("metrics", "/metrics"), ("journal", "/entries?follow")]:
            request = portal(service + ".${fqdn}", uri) + " --cacert /run/lab.crt -H 'Host: console.dogs.test'"
            machine.fail(request)
            assert machine.succeed(request + " --cert /run/client.pem") == service + uri
        metrics = portal("metrics.${fqdn}", "/admin") + " --cacert /run/lab.crt --cert /run/client.pem"
        assert machine.succeed(metrics) == "metrics/admin"
        for name in ["${fqdn}", "unknown.${fqdn}", "journal.${fqdn}"]:
            machine.fail(portal(name, "/admin") + " --cacert /run/lab.crt --cert /run/client.pem")

    with subtest("CA rotation preserves the internal FQDN"):
        machine.succeed(
            "local-cert --mode peer --name ${fqdn} --in-ca-pem /run/foreign.pem "
            "--out-cert /run/rotated.crt --out-key /run/rotated.key --out-pem /run/peer.pem",
            "openssl verify -CAfile /run/foreign.crt -verify_hostname ${fqdn} /run/rotated.crt",
            "install -m 0644 /run/foreign.crt /etc/local/mtls/ca.crt",
            "systemctl restart nginx.service",
        )
        machine.wait_for_open_port(8443)
        machine.fail(console + " --cacert /run/lab.crt --cert /run/other.pem")
        rotated = console + " --cacert /run/foreign.crt"
        machine.fail(rotated + " --cert /run/client.pem")
        assert machine.succeed(rotated + " --cert /run/other.pem") == "admin"
        assert machine.succeed("wc -l < /var/log/nginx/admin.log").strip() == "2"
  '';
}
