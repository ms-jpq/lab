{ package, pkgs, ... }:
let
  dns = ../packages/dnsmasq;
  nft = ../packages/nftables;
in
rec {
  router = {
    imports = [
      firewall
      dnsmasq
    ];
    networking.useDHCP = false;
    networking.dhcpcd.denyInterfaces = [
      "lan"
      "wan"
      "authorized"
    ];
    environment.systemPackages = [ pkgs.dig ];
    systemd.targets.fixture.requires = [ "2-dnsmasq@lan.service" ];
    boot.kernel.sysctl."net.ipv4.ip_forward" = 1;
    boot.kernel.sysctl."net.ipv6.conf.all.forwarding" = 1;
    environment.etc = {
      "local/nftables/overlay.d/3-router.nft".source =
        ../packages/router/etc/local/nftables/overlay.d/3-router.nft;
      "local/nftables/overlay.d/3-dnsmasq-ports.nft".source =
        dns + "/etc/local/nftables/overlay.d/3-dnsmasq-ports.nft";
      "local/nftables/overlay.d/4-router-interfaces.nft".source =
        pkgs.runCommand "router-interfaces.nft" { nativeBuildInputs = [ pkgs.gnum4 ]; }
          ''
            m4 --prefix-builtins --fatal-warnings -DENV_WAN_IF=wan -DENV_INTERNAL_IFS=lan -DENV_AUTHORIZED_IFS=authorized \
              ${../packages/unix/share/m4}/prelude.m4 ${../packages/router/etc/local/nftables/overlay.d/4-router-interfaces.m4.nft} > "$out"
          '';
    };
  };

  firewall = {
    imports = [ (package nft).nixos ];
    systemd.packages = [ (pkgs.linkFarm "nftables-units" { lib = nft + "/lib"; }) ];
    systemd.targets.sysinit.wants = [ "nftables@machine.service" ];
    environment.etc = {
      "local/nftables/base.d".source = nft + "/etc/local/nftables/base.d";
      "local/nftables/machine.d".source = nft + "/etc/local/nftables/machine.d";
      "local/nftables/overlay.d/0-chains.nft".source = nft + "/etc/local/nftables/overlay.d/0-chains.nft";
    };
    environment.systemPackages = [
      pkgs.netcat-openbsd
      pkgs.socat
    ];
  };

  dnsmasq = {
    imports = [ (package dns).nixos ];
    environment.systemPackages = [
      (pkgs.linkFarm "dnsmasq-helpers" { "lib/libexec" = dns + "/lib/libexec"; })
      pkgs.gettext
      pkgs.moreutils
    ];
    environment.etc."local/dnsmasq".source = dns + "/etc/local/dnsmasq";
    systemd.units."2-dnsmasq@.service".text = builtins.readFile (
      dns + "/lib/systemd/system/2-dnsmasq@.service"
    );
  };

  links = ''
    machine.wait_for_unit("multi-user.target")

    def link(name, subnet, client=True):
        machine.succeed(
            f"ip netns add {name}",
            f"ip link add {name} address 02:00:00:00:{subnet:02x}:01 type veth peer name peer netns {name}",
            f"ip addr add 10.42.{subnet}.1/24 dev {name}",
            f"ip link set {name} up",
            f"ip -n {name} link set peer up",
        )
        if client:
            machine.succeed(
                f"ip -n {name} addr add 10.42.{subnet}.2/24 dev peer",
                f"ip -n {name} route add default via 10.42.{subnet}.1",
                f"ip -6 addr add 2001:db8:42:{subnet}::1/64 dev {name} nodad",
                f"ip -n {name} -6 addr add 2001:db8:42:{subnet}::2/64 dev peer nodad",
                f"ip -n {name} -6 route add default via 2001:db8:42:{subnet}::1",
            )

    def start_dnsmasq():
        machine.succeed(
            "mkdir -p /run/local/ip",
            "printf '%s\\n' IPV4_MINADDR=10.42.1.10 IPV4_MAXADDR=10.42.1.99 DOMAIN=lan.home.arpa UPSTREAM=127.0.0.1#1053 > /run/local/ip/lan.env",
            "systemctl start fixture.target",
        )
        machine.wait_for_open_port(53, addr="10.42.1.1")
  '';
}
