{ package, pkgs, ... }:
let
  nginx = ../../packages/nginx/etc/local/nginx;
  gateway = pkgs.runCommand "services.nginx" { nativeBuildInputs = [ pkgs.gnum4 ]; } ''
    m4 --prefix-builtins --fatal-warnings -DENV_K8S_CLUSTER=mein ${../../packages/unix/lib/libexec/m4}/prelude.m4 ${../../machines/droplet/etc/local/nginx/http.d/1-services.m4.nginx} > "$out"
  '';
in
{
  name = "nginx-health";
  nodes.machine = {
    imports = [ (package ../../packages/nginx).nixos ];
    networking.extraHosts = "fd00:43::1c00 traefik.traefik.svc.mein.home.arpa";
    environment.etc = {
      "local/nginx/include/proxy-nginx.nginx".source = nginx + "/include/proxy-nginx.nginx";
      "local/nginx/http.d/0-proxy-headers.nginx".source = nginx + "/http.d/0-proxy-headers.nginx";
    };
    systemd.tmpfiles.rules = [ "d /run/local/nginx 0755 nginx nginx -" ];
    services = {
      resolved.enable = true;
      nginx = {
        validateConfigFile = false;
        commonHttpConfig = ''
          include ${nginx}/http.d/0-resolver.nginx;
          include ${gateway};

          server {
            listen [::]:8000;
            return 200 "$host $request_uri $http_upgrade";
          }
        '';
      };
    };
  };
  testScript = ''
    machine.wait_for_unit("systemd-resolved.service")
    machine.succeed("ip -6 addr add fd00:43::1c00/128 dev lo nodad")
    machine.wait_for_unit("nginx.service")
    socket = "/run/local/nginx/gateway-https.sock"
    machine.wait_for_open_unix_socket(socket, timeout=30)
    curl = f"curl -fsS --unix-socket {socket}"
    for upgrade in ["", "websocket"]:
        result = machine.succeed(f"{curl} -H 'Upgrade: {upgrade}' 'http://dogs.test/health?dog=spot'")
        assert result == f"dogs.test /health?dog=spot {upgrade}", result
  '';
}
