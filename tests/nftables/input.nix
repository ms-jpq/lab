{ package, ... }:
{
  name = "nftables-input";
  requiredFeatures.kvm = false;

  nodes.client = { };
  nodes.firewall =
    { pkgs, ... }:
    {
      imports = [ (package ../../packages/nftables).nixos ];
      systemd.packages = [ (pkgs.linkFarm "nftables-units" { lib = ../../packages/nftables/lib; }) ];
      systemd.targets.sysinit.wants = [ "nftables@machine.service" ];
      environment.etc."local/nftables".source = ../../packages/nftables/etc/local/nftables;

      services.nginx.enable = true;
      services.nginx.virtualHosts."firewall".locations."/".extraConfig = "return 200 'ok';";
    };

  testScript = ''
    start_all()
    client.wait_for_unit("network.target")
    for layer in ["base", "overlay", "machine"]:
        firewall.wait_for_unit(f"nftables@{layer}.service")
    firewall.wait_for_unit("nginx.service")
    firewall.succeed("curl -fsS http://localhost/")
    client.succeed("ping -4 -c1 firewall")

    probe = "curl -4fsS --max-time 5 http://firewall/"
    client.fail(probe)
    firewall.succeed("nft add element inet user external_ports '{ tcp . 80 }'")
    assert client.succeed(probe) == "ok"
    firewall.succeed("systemctl restart nftables@base.service")
    firewall.wait_for_unit("nftables@machine.service")
    client.fail(probe)
  '';
}
