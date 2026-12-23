args:
let
  network = import ../network.nix args;
in
{
  name = "dnsmasq-permissions";
  requiredFeatures.kvm = false;
  nodes.machine = {
    imports = [ network.dnsmasq ];
    systemd.targets.fixture = {
      description = "Test network";
      requires = [ "2-dnsmasq@test0.service" ];
    };
  };
  testScript = ''
    machine.wait_for_unit("multi-user.target")
    machine.succeed(
        "ip link add test0 type dummy",
        "ip addr add 192.0.2.1/24 dev test0",
        "ip link set test0 up",
        "mkdir -p /run/local/ip",
        "printf '%s\\n' IPV4_MINADDR=192.0.2.2 IPV4_MAXADDR=192.0.2.254 PORT=1053 > /run/local/ip/test0.env",
        "systemctl start fixture.target",
    )
    machine.wait_for_open_port(1053, addr="192.0.2.1")
    run = "/run/local/dnsmasq/test0"
    pid = machine.succeed("systemctl show -P MainPID 2-dnsmasq@test0.service").strip()
    for path in [f"/proc/{pid}", run, f"{run}/dnsmasq.conf", f"{run}/leases", f"{run}/pid"]:
        assert machine.succeed(f"stat -c %U:%G {path}").strip() == "dnsmasq:dnsmasq", path
    machine.succeed(f"test -s {run}/dnsmasq.conf", f"test -f {run}/leases")
    for root in [run, "/etc/local/dnsmasq"]:
        assert not machine.succeed(f"find -L {root} -perm /0002 -print")
        assert not machine.succeed(f"runuser -u nobody -- find -L {root} -writable -print")
  '';
}
