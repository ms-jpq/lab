#!/usr/bin/env -S -- awk -f

BEGIN {
  TABLE = "main"
  NETDEV = "[NetDev]\nName=" IFACE "\nKind=wireguard\n\n[WireGuard]\n"
  NETWORK = "[Match]\nName=" IFACE "\n\n[Link]\nRequiredForOnline=no\n"
}

{
  sub(/#.*/, "", $0)
  gsub(/[[:space:]]/, "", $0)
}

! NF {
  next
}

/^\[.*\]$/ {
  SECTION = $0
  next
}

SECTION == "[Interface]" {
  if (/^(PrivateKey|ListenPort)=/) {
    NETDEV = NETDEV $0 "\n"
  } else if (/^FwMark=/) {
    sub(/^FwMark=/, "FirewallMark=", $0)
    NETDEV = NETDEV $0 "\n"
  } else if (/^Table=/) {
    TABLE = substr($0, 7)
  } else if (/^MTU=/) {
    NETWORK = NETWORK "MTUBytes=" substr($0, 5) "\n"
  } else if (/^(Address|DNS)=/) {
    KEY = substr($0, 1, index($0, "="))
    gsub(/,/, "\n" KEY, $0)
    ADDRESSES = ADDRESSES $0 "\n"
  }
}

SECTION == "[Peer]" {
  if (/^(PublicKey|PresharedKey|Endpoint|AllowedIPs|PersistentKeepalive)=/) {
    PEER = PEER $0 "\n"
  }
}

END {
  if (! PEER) {
    exit 1
  }
  print(NETDEV "RouteTable=" TABLE "\n\n[WireGuardPeer]\n" PEER) > ("0-" IFACE ".netdev")
  print(NETWORK "\n[Network]\n" ADDRESSES) > ("0-" IFACE ".network")
}
