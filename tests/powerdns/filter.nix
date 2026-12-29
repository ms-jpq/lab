{ package, pkgs, ... }:
let
  powerdns = ../../packages/powerdns;
in
{
  name = "powerdns-filter";
  nodes.machine = {
    imports = [
      (package powerdns).nixos
      (package ../../packages/dnsmasq).nixos
    ];
    environment = {
      systemPackages = [ pkgs.dig ];
      etc."local/powerdns".source = powerdns + "/etc/local/powerdns";
    };
    systemd = {
      packages = [ (pkgs.linkFarm "powerdns-units" { lib = powerdns + "/lib"; }) ];
      units."2-dnsmasq@.service".text = ''
        [Service]
        ExecStart=${pkgs.dnsmasq}/bin/dnsmasq --keep-in-foreground --pid-file= --no-resolv --no-hosts \
          --bind-interfaces --listen-address=10.0.%i.1,fd00:%i::1 --user=dnsmasq \
          --host-record=dog.home.arpa,192.168.1.%i,fd00::%i \
          --host-record=dog.home.arpa,8.8.8.8,2001:4860:4860::8888 \
          --host-record=home.arpa,8.8.8.8 --host-record=mapped.home.arpa,::ffff:192.168.1.2 \
          --host-record=public.home.arpa,8.8.8.8 --host-record=dog.example,8.8.8.8 \
          --cname=alias.home.arpa,dog.example --local=/home.arpa/
      '';
      targets.fixture = {
        description = "Test bridges";
        wants = [
          "1-powerdns@1.service"
          "1-powerdns@2.service"
        ];
      };
    };
  };
  testScript = ''
    machine.wait_for_unit("multi-user.target")
    machine.succeed("mkdir -p /run/local/ip")
    for i in [1, 2]:
        machine.succeed(
            f"ip addr add 10.0.{i}.1/24 dev lo",
            f"ip addr add fd00:{i}::1/64 dev lo",
            f"printf '%s\\n' IPV4_ADDR=10.0.{i}.1 IPV6_ADDR=fd00:{i}::1 > /run/local/ip/{i}.env",
        )
    machine.succeed("systemctl start fixture.target")
    for i in [1, 2]:
        pid = machine.succeed(f"systemctl show -P MainPID 1-powerdns@{i}.service").strip()
        assert machine.succeed(f"stat -c %U:%G /proc/{pid}").strip() == "pdns-recursor:pdns-recursor"
        for address, transport in [(f"10.0.{i}.1", "+notcp"), (f"fd00:{i}::1", "+tcp")]:
            dig = f"dig +tries=1 +time=3 {transport} @{address} "
            raw = machine.succeed(dig + "+short dog.home.arpa A")
            assert set(raw.splitlines()) == {f"192.168.1.{i}", "8.8.8.8"}, raw
            raw6 = machine.succeed(dig + "+short dog.home.arpa AAAA")
            assert set(raw6.splitlines()) == {f"fd00::{i}", "2001:4860:4860::8888"}, raw6
            recursor = dig + "-p 3535 "
            query = recursor + "+short "
            assert machine.succeed(query + "dog.home.arpa A").strip() == f"192.168.1.{i}"
            assert machine.succeed(query + "dog.home.arpa AAAA").strip() == f"fd00::{i}"
            assert machine.succeed(query + "alias.home.arpa A").splitlines() == ["dog.example.", "8.8.8.8"]
            assert machine.succeed(query + "home.arpa A").strip() == "8.8.8.8"
            assert machine.succeed(query + "mapped.home.arpa AAAA").strip() == "::ffff:192.168.1.2"
            empty = machine.succeed(recursor + "+noall +comments public.home.arpa A")
            assert "status: NOERROR" in empty and "ANSWER: 0" in empty, empty
    machine.succeed("systemctl stop 2-dnsmasq@1.service")
    machine.succeed("systemctl is-active 1-powerdns@2.service")
    machine.succeed("test $(systemctl show -P ActiveState 1-powerdns@1.service) = inactive")
  '';
}
