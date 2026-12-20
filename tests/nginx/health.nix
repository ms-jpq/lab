{ package, ... }:
{
  name = "nginx-health";
  requiredFeatures.kvm = false;

  nodes.machine = {
    imports = [ (package ../../packages/nginx).nixos ];
    services.nginx.virtualHosts."localhost".locations."/health".extraConfig = "return 200 'ok';";
  };

  testScript = ''
    machine.start()
    machine.wait_for_unit("nginx.service")
    machine.wait_for_open_port(80)
    assert machine.succeed("curl -fsS http://localhost/health") == "ok"
  '';
}
