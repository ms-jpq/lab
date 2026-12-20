{ package, ... }:
let
  rules = ../../packages/nftables/etc/local/nftables;
  overlay = ../../packages/router/etc/local/nftables/overlay.d;
in
{
  name = "router-forward";
  requiredFeatures.kvm = false;

  nodes.lan.virtualisation.vlans = [ 1 ];
  nodes.router =
    { pkgs, ... }:
    {
      imports = [
        (package ../../packages/nftables).nixos
        (package ../../packages/router).nixos
      ];
      virtualisation.vlans = [
        1
        2
      ];
      boot.kernel.sysctl."net.ipv4.ip_forward" = 1;
      systemd.packages = [ (pkgs.linkFarm "nftables-units" { lib = ../../packages/nftables/lib; }) ];
      systemd.targets.sysinit.wants = [ "nftables@machine.service" ];
      environment.etc = {
        "local/nftables/base.d".source = rules + "/base.d";
        "local/nftables/machine.d".source = rules + "/machine.d";
        "local/nftables/overlay.d/0-chains.nft".source = rules + "/overlay.d/0-chains.nft";
        "local/nftables/overlay.d/3-dns-resolved.nft".source = overlay + "/3-dns-resolved.nft";
        "local/nftables/overlay.d/3-router.nft".source = overlay + "/3-router.nft";
        "local/nftables/overlay.d/4-interfaces.nft".text = ''
          add element inet user internal_ifs { eth1 }
          add element inet user external_ifs { eth2 }
          add element inet user masq_ifs { eth1 }
        '';
      };
    };
  nodes.wan = {
    virtualisation.vlans = [ 2 ];
    networking.firewall.allowedTCPPorts = [
      80
      853
    ];
    services.nginx.enable = true;
    services.nginx.virtualHosts."wan" = {
      listen = [
        {
          addr = "0.0.0.0";
          port = 80;
        }
        {
          addr = "0.0.0.0";
          port = 853;
        }
      ];
      locations."/".extraConfig = "return 200 $remote_addr;";
    };
  };

  testScript = ''
    start_all()
    for node in [lan, router, wan]:
        node.wait_for_unit("network.target")
    router.wait_for_unit("nftables@machine.service")
    wan.wait_for_unit("nginx.service")
    lan.succeed("ip route add 192.168.2.0/24 via 192.168.1.2")
    probe = "curl -4fsS --max-time 5 http://192.168.2.3"
    router.succeed(probe + ":853")
    lan.fail(probe)
    router.succeed("nft add element inet user dns_resolved_v4 '{ 192.168.2.3 }'")
    assert lan.succeed(probe) == "192.168.2.2"
    lan.fail(probe + ":853")
  '';
}
