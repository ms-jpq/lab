{ package, ... }:
{
  name = "nftables-input";
  requiredFeatures.kvm = false;

  nodes = {
    client = { };
    firewall =
      { pkgs, ... }:
      {
        imports = [ (package ../../packages/nftables).nixos ];
        systemd = {
          packages = [ (pkgs.linkFarm "nftables-units" { lib = ../../packages/nftables/lib; }) ];
          services."nftables@".startLimitBurst = 10;
          targets.sysinit.wants = [ "nftables@overlay.service" ];
        };
        environment.etc = {
          "local/nftables/base.d".source = ../../packages/nftables/etc/local/nftables/base.d;
          "local/nftables/overlay.d/0-chains.nft".source =
            ../../packages/nftables/etc/local/nftables/overlay.d/0-chains.nft;
        };

        services.nginx = {
          enable = true;
          virtualHosts."firewall".locations."/".extraConfig = "return 200 'ok';";
        };
      };
  };

  testScript = ''
    start_all()
    client.wait_for_unit("network.target")
    for layer in ["base", "overlay"]:
        firewall.wait_for_unit(f"nftables@{layer}.service")
    firewall.wait_for_unit("nginx.service")
    firewall.wait_for_open_port(80)
    firewall.succeed("curl -fsS http://localhost/")
    client.succeed("ping -4 -c1 firewall")

    probe = "curl -4fsS --max-time 5 http://firewall/"
    client.fail(probe)
    firewall.succeed("nft add element inet user exposed_input_ports '{ tcp . 80 }'")
    assert client.succeed(probe) == "ok"
    firewall.succeed("systemctl restart nftables@base.service")
    firewall.wait_for_unit("nftables@overlay.service")
    client.fail(probe)

    overlay = "/etc/local/nftables/overlay.d/9-test.nft"
    restriction = "/etc/local/nftables/overlay.d/9-restrict.nft"
    allow = "add element inet user exposed_input_ports { tcp . 80 }"
    deny = "add rule inet user input_overlay tcp dport 80 reject"
    probes = [probe, "curl -6fsS --max-time 5 http://[2001:db8:1::2]/"]

    with subtest("a base restart revokes stale input rules"):
        firewall.succeed(
            "nft 'add set inet user exposed_ports { type inet_proto . inet_service; flags interval; }'",
            "nft add element inet user exposed_ports '{ tcp . 80 }'",
            "nft 'add rule inet user input_base meta l4proto . th dport @exposed_ports accept'",
            "systemctl restart nftables@base",
        )
        firewall.wait_for_unit("nftables@overlay.service")
        client.fail(probe)

    with subtest("host restrictions survive overlay and base restarts"):
        firewall.succeed(f"echo '{allow}' > {overlay}", "systemctl restart nftables@overlay")
        for request in probes:
            assert client.succeed(request) == "ok"
        firewall.succeed(f"echo '{deny}' > {restriction}")
        for layer in ["overlay", "base"]:
            firewall.succeed(f"systemctl restart nftables@{layer}")
            firewall.wait_for_unit("nftables@overlay.service")
            client.fail(*probes)

    with subtest("an invalid replacement cannot partially flush a live restriction"):
        firewall.succeed(f"echo 'add rule inet user nonexistent tcp dport 80 accept' > {restriction}")
        firewall.fail("systemctl restart nftables@overlay")
        firewall.succeed("systemctl is-active nftables@base", "nft get element inet user exposed_input_ports '{ tcp . 80 }'")
        client.fail(*probes)
        firewall.succeed(f"truncate -s0 {restriction}", "systemctl restart nftables@overlay")
        for request in probes:
            assert client.succeed(request) == "ok"

    with subtest("removing an overlay revokes access"):
        firewall.succeed(f"truncate -s0 {overlay}", "systemctl restart nftables@overlay")
        firewall.wait_for_unit("nftables@overlay.service")
        client.fail(*probes)
        firewall.succeed("curl -fsS http://localhost/")
  '';
}
