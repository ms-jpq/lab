{ package, pkgs, ... }:
let
  inherit (pkgs) lib;
  rules = ../../packages/nftables/etc/local/nftables;
  overlays = [
    "avahi"
    "chrony"
    "cloudflare-warp"
    "cups"
    "dnsmasq"
    "http-gateway"
    "iscsi-server"
    "k3s"
    "mail"
    "mtls"
    "nfs-server"
    "openvpn-server"
    "pgbouncer"
    "samba"
    "vnet"
    "wireguard-server"
    "wsdd"
  ];
  overlay =
    name:
    let
      dir = ../../packages/${name}/etc/local/nftables/overlay.d;
    in
    lib.mapAttrs (file: _: dir + "/${file}") (builtins.readDir dir);
in
{
  name = "nftables-zones";
  requiredFeatures.kvm = false;
  nodes.firewall = {
    networking.useDHCP = false;
    imports = [ (package ../../packages/nftables).nixos ];
    systemd = {
      packages = [ (pkgs.linkFarm "nftables-units" { lib = ../../packages/nftables/lib; }) ];
      targets.sysinit.wants = [ "nftables@overlay.service" ];
    };
    environment = {
      systemPackages = [ pkgs.python3 ];
      etc = {
        "local/nftables/base.d".source = rules + "/base.d";
        "local/nftables/overlay.d".source = pkgs.linkFarm "overlays" (
          lib.mergeAttrsList (map overlay ([ "nftables" ] ++ overlays))
          // {
            "1-bastion.nft" = ../../packages/bastion/etc/local/nftables/overlay.d/1-bastion.nft;
          }
        );
        "zones.py".source = ./zones.py;
      };
    };
  };

  testScript = ''
    firewall.wait_for_unit("nftables@overlay.service")
    firewall.wait_for_unit("multi-user.target")
    firewall.succeed(
        "ip netns add client",
        "ip link add zone address 02:00:00:00:01:01 type veth peer name peer address 02:00:00:00:01:02 netns client",
        "udevadm settle",
        "ip link set zone up",
        "ip addr add 192.0.2.1/30 dev zone",
        "ip -6 addr add fd42::1/64 dev zone nodad",
        "ip -6 addr add 2001:db8::1/64 dev zone nodad",
        "ip -n client link set peer up",
        "ip -n client addr add 192.0.2.2/30 dev peer",
        "ip -n client -6 addr add fd42::2/64 dev peer nodad",
        "ip -n client -6 addr add 2001:db8::2/64 dev peer nodad",
        "ip netns exec client ping -c1 192.0.2.1",
        "ip netns exec client ping -c1 fd42::1",
    )
    for zone in ["external", "masq", "authorized_input"]:
        with subtest(zone):
            firewall.succeed(
                f"nft add element inet user {zone}_ifs '{{ zone }}'",
                f"python3 /etc/zones.py {zone} || {{ ip addr show zone; ip -n client neigh; ip neigh; nft list chain inet user input_final; exit 1; }}",
                f"nft delete element inet user {zone}_ifs '{{ zone }}'",
            )
  '';
}
