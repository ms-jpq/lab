{ pkgs, ... }:
let
  console = ../../packages/console;
  nginx = console + "/etc/local/nginx";
  query = pkgs.writeShellScript "query" ''
    read -r METHOD URI VERSION <&3
    printf 'HTTP/1.0 200 OK\r\n\r\n%s %s' "$METHOD" "$URI" >&3
  '';
  fixture = pkgs.runCommand "console-cgi" { nativeBuildInputs = [ pkgs.gnum4 ]; } ''
    set -Eeuo pipefail
    shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

    mkdir -p -- packages/console/etc/local/cgi/bin machines/test "$out"
    cp -- ${console}/etc/local/cgi/bin/{index,ps-aux}.sh packages/console/etc/local/cgi/bin/
    cp -- ${query} packages/console/etc/local/cgi/bin/query.sh
    m4 --prefix-builtins --fatal-warnings -DENV_MACHINE=test ${../../packages/unix/lib/libexec/m4}/prelude.m4 ${nginx}/server.d/2-cgi.m4.nginx > "$out/2-cgi.nginx"
    mv -- packages/console/etc/local/cgi/bin "$out/bin"
  '';
in
{
  name = "console-cgi";
  requiredFeatures.kvm = false;
  nodes.machine = {
    environment = {
      etc = {
        "local/cgi/6-cgi-.socket".source = console + "/etc/local/cgi/6-cgi-.socket";
        "local/cgi/6-cgi-@.service".source = "${console}/etc/local/cgi/6-cgi-@.service";
        "local/cgi/bin".source = "${fixture}/bin";
        "local/nginx/index.d/0-nginx.index".text = "nginx/\n";
        "local/nginx/server.d/2-cgi.nginx".source = "${fixture}/2-cgi.nginx";
      };
      systemPackages = [
        (pkgs.linkFarm "cgi-tools" {
          "lib/libexec/cgi.sh" = console + "/lib/libexec/cgi.sh";
          "bin/hr.sh" = ../../packages/unix/bin/hr.sh;
          "bin/hr-run.sh" = ../../packages/unix/bin/hr-run.sh;
        })
      ];
    };
    systemd = {
      generators."cgi.sh" = console + "/lib/systemd/system-generators/cgi.sh";
      generatorPath = [
        pkgs.bash
        pkgs.coreutils
        pkgs.systemd
      ];
      tmpfiles.rules = [ "d /run/local/nginx 0700 nginx nginx -" ];
    };
    services.nginx = {
      enable = true;
      validateConfigFile = false;
      commonHttpConfig = ''
        include ${../../packages/nginx/etc/local/nginx/http.d/0-proxy.nginx};
        include ${nginx}/http.d/1-console.nginx;
      '';
    };
  };
  testScript = ''
    machine.wait_for_unit("nginx.service")
    machine.wait_for_unit("6-cgi-index.sh.socket")
    curl = "curl -fsS --max-time 10 --unix-socket /run/local/nginx/console.sock http://localhost/cgi/"
    machine.wait_until_succeeds("test -S /run/local/nginx/console.sock")
    assert machine.succeed(curl + "index.sh -o /dev/null -w '%{http_code}'") == "307"
    index = machine.succeed(curl + "index.sh/")
    assert 'href="/nginx/"' in index, index
    assert 'href="/cgi/ps-aux.sh/"' in index, index
    assert index.endswith("</html>\n"), index
    assert "index.sh" not in index
    assert "nginx.service" in machine.succeed(curl + "ps-aux.sh/")
    assert machine.succeed(curl + "query.sh/?test=1") == "GET /?test=1"
    machine.fail(curl + "missing.sh")
    assert "Connection reset by peer" not in machine.succeed("journalctl -u nginx.service --no-pager")
  '';
}
