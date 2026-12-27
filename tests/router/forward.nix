{ package, pkgs, ... }:
let
  rules = ../../packages/nftables/etc/local/nftables;
  overlay = ../../packages/router/etc/local/nftables/overlay.d;
in
{
  name = "router-forward";
  requiredFeatures.kvm = false;

  nodes = {
    lan = {
      virtualisation.vlans = [ 1 ];
      networking.firewall.allowedTCPPorts = [ 8080 ];
      services.nginx = {
        enable = true;
        virtualHosts."lan" = {
          listenAddresses = [
            "0.0.0.0"
            "[::]"
          ];
          locations."/".extraConfig = "return 200 'lan';";
        };
        defaultHTTPListenPort = 8080;
      };
    };
    router =
      { ... }:
      {
        imports = [
          (package ../../packages/nftables).nixos
          (package ../../packages/router).nixos
        ];
        virtualisation.vlans = [
          1
          2
        ];
        boot.kernel.sysctl = {
          "net.ipv4.ip_forward" = 1;
          "net.ipv6.conf.all.forwarding" = 1;
        };
        systemd = {
          packages = [ (pkgs.linkFarm "nftables-units" { lib = ../../packages/nftables/lib; }) ];
          targets.sysinit.wants = [ "nftables@overlay.service" ];
        };
        environment.etc = {
          "local/nftables/base.d".source = rules + "/base.d";
          "local/nftables/overlay.d/0-chains.nft".source = rules + "/overlay.d/0-chains.nft";
          "local/nftables/overlay.d/1-bastion.nft".source =
            ../../packages/bastion/etc/local/nftables/overlay.d/1-bastion.nft;
          "local/nftables/overlay.d/3-dnsmasq.nft".source = overlay + "/3-dnsmasq.nft";
          "local/nftables/overlay.d/3-router.nft".source = overlay + "/3-router.nft";
          "local/nftables/overlay.d/4-interfaces.nft".text = ''
            add element inet user authorized_input_ifs { eth1 }
            add element inet user external_ifs { eth2 }
            add element inet user masq_ifs { eth1 }
          '';
        };
      };
    wan = {
      virtualisation.vlans = [ 2 ];
      networking.firewall.allowedTCPPorts = [
        80
        853
      ];
      services.nginx = {
        enable = true;
        virtualHosts."wan" = {
          listen = pkgs.lib.attrsets.cartesianProduct {
            addr = [
              "0.0.0.0"
              "[::]"
            ];
            port = [
              80
              853
            ];
          };
          locations."/".extraConfig = "return 200 $remote_addr;";
        };
      };
    };
  };

  testScript = ''
    start_all()
    for node in [lan, router, wan]:
        node.wait_for_unit("network.target")
    router.wait_for_unit("nftables@overlay.service")
    for node in [lan, wan]:
        node.wait_for_unit("nginx.service")
    lan.succeed("ip route add 192.168.2.0/24 via 192.168.1.2")
    wan.succeed("ip route add 192.168.1.0/24 via 192.168.2.2")
    lan.succeed("ip -6 route add 2001:db8:2::/64 via 2001:db8:1::2")
    wan.succeed("ip -6 route add 2001:db8:1::/64 via 2001:db8:2::2")

    for family, inside, outside, gateway, source in [
        ("v4", "192.168.1.1", "192.168.2.3", "192.168.2.2", "192.168.2.2"),
        ("v6", "[2001:db8:1::1]", "[2001:db8:2::3]", "[2001:db8:2::2]", "2001:db8:1::1"),
    ]:
        curl = "curl -gfsS --max-time 5 http://"
        outbound = curl + outside
        direct = curl + inside + ":8080"
        forwarded = curl + gateway + ":18080"
        host = inside.strip("[]")
        remote = outside.strip("[]")

        with subtest(f"{family} outbound DNS policy and source address"):
            router.succeed(outbound, outbound + ":853")
            assert lan.succeed(outbound) == source
            router.succeed(f"nft add element inet user dns_resolved_{family} '{{ {remote} }}'")
            assert lan.succeed(outbound) == source
            lan.fail(outbound + ":853")
            router.succeed(f"nft delete element inet user dns_resolved_{family} '{{ {remote} }}'")
            assert lan.succeed(outbound) == source

        with subtest(f"{family} port forwarding and direct access are independent"):
            assert router.succeed(direct) == "lan"
            wan.fail(direct, forwarded)
            router.succeed(f"nft add element inet user fw_{family} '{{ tcp . 18080 : {host} . 8080 }}'")
            assert wan.succeed(forwarded) == "lan"
            wan.fail(direct)
            router.succeed(f"nft add element inet user pass_{family} '{{ tcp . 8080 . {host} }}'")
            assert wan.succeed(direct) == "lan"
            router.succeed(f"nft flush map inet user fw_{family}", f"nft flush set inet user pass_{family}")
            wan.fail(direct, forwarded)
  '';
}
