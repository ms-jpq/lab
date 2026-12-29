#!/usr/bin/env -S -- awk -f

BEGIN {
  NETDEV = "[NetDev]\nName=" IFACE "\nKind=wireguard\n\n[WireGuard]\n"
  NETWORK = "[Match]\nName=" IFACE "\n\n[Link]\nRequiredForOnline=no\n"
  TABLE = "main"
}

{
  sub(/#.*/, "", $0)
  gsub(/[[:space:]]/, "", $0)
}

! NF {
  next
}

$0 == "[Interface]" {
  SECTION = "Interface"
  next
}

$0 == "[Peer]" && SECTION == "Interface" {
  SECTION = "Peer"
  next
}

SECTION == "Interface" && /^(PrivateKey|ListenPort)=/ {
  NETDEV = NETDEV $0 "\n"
  next
}

SECTION == "Interface" && /^FwMark=/ {
  sub(/^FwMark=/, "FirewallMark=", $0)
  NETDEV = NETDEV $0 "\n"
  next
}

SECTION == "Interface" && /^MTU=/ {
  NETWORK = NETWORK "MTUBytes=" substr($0, 5) "\n"
  next
}

SECTION == "Interface" && /^Table=/ {
  TABLE = substr($0, 7)
  next
}

SECTION == "Interface" && /^(Address|DNS)=/ {
  KEY = substr($0, 1, index($0, "="))
  gsub(/,/, "\n" KEY, $0)
  ADDRESSES = ADDRESSES $0 "\n"
  next
}

SECTION == "Peer" && /^(PublicKey|PresharedKey|Endpoint|AllowedIPs|PersistentKeepalive)=/ {
  PEER = PEER $0 "\n"
}

END {
  if (! PEER) {
    exit 1
  }
  print(NETDEV "RouteTable=" (TABLE == "auto" ? "main" : TABLE) "\n\n[WireGuardPeer]\n" PEER) > ("0-" IFACE ".netdev")
  print(NETWORK "\n[Network]\n" ADDRESSES) > ("0-" IFACE ".network")
}
