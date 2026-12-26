{ package, pkgs, ... }:
let
  router = ../../packages/router;
in
{
  name = "router-dnsdist";
  requiredFeatures.kvm = false;
  nodes.machine = {
    imports = [ (package router).nixos ];
    environment = {
      systemPackages = [ pkgs.dig ];
      etc."local/dnsdist".source = router + "/etc/local/dnsdist";
    };
    systemd.packages = [
      (pkgs.linkFarm "dnsdist-overrides" {
        "lib/systemd/system/dnsdist.service.d/z-local.conf" =
          router + "/lib/systemd/system/dnsdist.service.d/0-overrides.conf";
      })
    ];
    services.resolved.enable = true;
    networking.extraHosts = ''
      192.0.2.42 spot.test
      2001:db8::42 spot.test
    '';
  };
  testScript = ''
    machine.wait_for_unit("systemd-resolved.service")
    machine.wait_for_unit("dnsdist.service")
    dig = "dig +short +tries=1 +time=2 @127.0.0.53"
    for record, address in [("A", "192.0.2.42"), ("AAAA", "2001:db8::42")]:
        query = f"spot.test {record}"
        assert machine.succeed(f"{dig} {query}").strip() == address
        for mode in ["http-plain", "http-plain-get"]:
            machine.wait_until_succeeds(
                f"{dig} -p 8053 +{mode}=/doh {query} | grep -Fx {address}", timeout=20
            )
  '';
}
