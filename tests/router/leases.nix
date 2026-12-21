{ package, pkgs, ... }:
let
  router = ../../packages/router/etc/local/router;
  elements = pkgs.runCommand "1-elements.nft" { nativeBuildInputs = [ pkgs.gnum4 ]; } ''
    set -Eeuo pipefail
    shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

    m4 --prefix-builtins --fatal-warnings --define=ENV_HOST_ALLOW_LIST='spot.home.arpa@tcp*8080' --define=ENV_HOST_FORWARD_LIST='spot.home.arpa@tcp*18080:8080,spot.home.arpa@udp*15000:5000' ${../../packages/unix/share/m4}/prelude.m4 ${router}/forward.d/1-elements.m4.nft > "$out"
  '';
in
{
  name = "router-leases";
  requiredFeatures.kvm = false;
  nodes.machine = {
    imports = [ (package ../../packages/nftables).nixos ];
    systemd.packages = [ (pkgs.linkFarm "nftables-units" { lib = ../../packages/nftables/lib; }) ];
    systemd.targets.sysinit.wants = [ "nftables@machine.service" ];
    environment.systemPackages = [
      (pkgs.linkFarm "router-tools" {
        "lib/libexec/router/port-fwd.sh" = ../../packages/router/lib/libexec/router/port-fwd.sh;
        "lib/libexec/vb/resolv-ip.sh" = pkgs.writeShellScript "leases" ''
          cat /run/leases
        '';
      })
    ];
    environment.etc = {
      "local/nftables".source = ../../packages/nftables/etc/local/nftables;
      "local/router/forward.d/0-flush.nft".source = router + "/forward.d/0-flush.nft";
      "local/router/forward.d/1-elements.nft".source = elements;
    };
  };

  testScript = ''
    machine.wait_for_unit("nftables@machine.service")
    machine.succeed("mkdir /run/forwards")
    refresh = "/run/current-system/sw/lib/libexec/router/port-fwd.sh /run/forwards"
    maps = "nft -n list map inet user fw_v4 && nft -n list map inet user fw_v6"
    passes = "nft -n list set inet user pass_v6"

    with subtest("IPv4 and ULA receive forwards, public IPv6 receives direct access"):
        machine.succeed(
            "printf '%s\\n' 'spot.home.arpa 192.0.2.4' 'spot.home.arpa fd42::4' "
            "'spot.home.arpa 2001:db8::4' 'spot.home.arpa 2001:db8::5' "
            "'other.home.arpa 192.0.2.8' '*.home.arpa 192.0.2.9' > /run/leases",
            refresh,
        )
        rules = machine.succeed(maps)
        for address in ["192.0.2.4", "fd42::4"]:
            assert f"6 . 18080 : {address} . 8080" in rules, rules
            assert f"17 . 15000 : {address} . 5000" in rules, rules
        for address in ["192.0.2.8", "192.0.2.9", "2001:db8:"]:
            assert address not in rules, rules
        allowed = machine.succeed(passes)
        for address in ["2001:db8::4", "2001:db8::5"]:
            assert f"6 . 8080 . {address}" in allowed, allowed
        assert "fd42::4" not in allowed, allowed
        machine.succeed("cp /run/forwards/old.nft /run/saved", refresh)
        machine.succeed("cmp /run/saved /run/forwards/old.nft")

    with subtest("a failed update leaves the last good rules and state intact"):
        machine.succeed("echo 'spot.home.arpa 999.999.999.999' > /run/leases")
        machine.fail(refresh)
        machine.succeed("cmp /run/saved /run/forwards/old.nft")
        assert machine.succeed(maps) == rules
        assert machine.succeed(passes) == allowed

    with subtest("lease changes remove stale access"):
        machine.succeed("echo 'spot.home.arpa 192.0.2.6' > /run/leases", refresh)
        changed = machine.succeed(maps)
        assert "192.0.2.6" in changed and "192.0.2.4" not in changed, changed
        assert "fd42::4" not in changed, changed
        assert "elements" not in machine.succeed(passes)
        machine.succeed("truncate -s0 /run/leases", refresh)
        assert "elements" not in machine.succeed(maps)
  '';
}
