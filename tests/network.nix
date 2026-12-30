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
    networking = {
      useDHCP = false;
      dhcpcd.denyInterfaces = [
        "lan"
        "wan"
        "lan2"
        "guest"
      ];
    };
    environment = {
      systemPackages = [ pkgs.dig ];
      etc = {
        "local/nftables/overlay.d/3-router.nft".source =
          ../packages/router/etc/local/nftables/overlay.d/3-router.nft;
        "local/nftables/overlay.d/3-dnsmasq-ports.nft".source =
          dns + "/etc/local/nftables/overlay.d/3-dnsmasq-ports.nft";
        "local/nftables/overlay.d/4-router-interfaces.nft".source =
          pkgs.runCommand "router-interfaces.nft" { nativeBuildInputs = [ pkgs.gnum4 ]; }
            ''
              m4 --prefix-builtins --fatal-warnings -DENV_WAN_IF=wan -DENV_LAN_IFS=lan,lan2 ${../packages/unix/lib/libexec/m4}/prelude.m4 ${../packages/bastion/etc/local/nftables/overlay.d/4-bastion.m4.nft} ${../packages/router/etc/local/nftables/overlay.d/4-router-interfaces.m4.nft} > "$out"
            '';
      };
    };
    systemd.targets.fixture.requires = [ "2-dnsmasq@lan.service" ];
    boot.kernel.sysctl = {
      "net.ipv4.ip_forward" = 1;
      "net.ipv6.conf.all.forwarding" = 1;
    };
  };

  firewall = {
    imports = [ (package nft).nixos ];
    systemd = {
      packages = [ (pkgs.linkFarm "nftables-units" { lib = nft + "/lib"; }) ];
      targets.sysinit.wants = [ "nftables@overlay.service" ];
    };
    environment = {
      etc = {
        "local/nftables/base.d".source = nft + "/etc/local/nftables/base.d";
        "local/nftables/overlay.d/0-chains.nft".source = nft + "/etc/local/nftables/overlay.d/0-chains.nft";
        "local/nftables/overlay.d/1-bastion.nft".source =
          ../packages/bastion/etc/local/nftables/overlay.d/1-bastion.nft;
      };
      systemPackages = [
        pkgs.netcat-openbsd
        pkgs.socat
      ];
    };
  };

  dnsmasq = {
    imports = [ (package dns).nixos ];
    environment = {
      systemPackages = [
        (pkgs.linkFarm "dnsmasq-helpers" { "lib/libexec" = dns + "/lib/libexec"; })
        pkgs.gettext
        pkgs.moreutils
      ];
      etc."local/dnsmasq".source = dns + "/etc/local/dnsmasq";
    };
    systemd.units."2-dnsmasq@.service".text = builtins.readFile (
      dns + "/lib/systemd/system/2-dnsmasq@.service"
    );
  };

  links = ''
    machine.wait_for_unit("multi-user.target")

    def link(name: str, *, subnet: int, client: bool = True) -> None:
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

    def start_dnsmasq() -> None:
        machine.succeed(
            "mkdir -p /run/local/ip",
            "printf '%s\\n' IPV4_MINADDR=10.42.1.10 IPV4_MAXADDR=10.42.1.99 DOMAIN=lan.home.arpa UPSTREAM=127.0.0.1#1053 > /run/local/ip/lan.env",
            "systemctl start fixture.target",
        )
        machine.wait_for_open_port(53, addr="10.42.1.1")
  '';

  dhcp =
    let
      lease = pkgs.writeShellScript "lease" ''
        case "$1" in
          bound | renew)
            ip addr replace "$ip/24" dev "$interface"
            echo "$1 $ip" >> /run/client-events
            ;;
        esac
      '';
    in
    links
    + ''
      def bind_client() -> str:
          machine.succeed(
              "ip netns exec lan ${pkgs.busybox}/bin/udhcpc -i peer -f -n -x hostname:spot "
              "-p /run/client.pid -s ${lease} >/run/client.log 2>&1 &"
          )
          event = machine.wait_until_succeeds("grep '^bound ' /run/client-events", timeout=20)
          _, address = event.split()
          return address

      def renew_client(address: str) -> None:
          machine.succeed("date -s '+1 second'", "kill -USR1 $(cat /run/client.pid)")
          machine.wait_until_succeeds(f"grep -Fx 'renew {address}' /run/client-events", timeout=15)
    '';
}
