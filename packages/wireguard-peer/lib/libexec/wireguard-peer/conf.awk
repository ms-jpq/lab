#!/usr/bin/env -S -- awk -f

BEGIN {
  # Array: SOURCES
  FS = "[=,]"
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

SECTION == "[Interface]" && /^Address=/ {
  for (I = 2; I <= NF; I++) {
    SOURCE = $I
    sub(/\/.*/, "", SOURCE)
    SOURCES[SOURCE] = 1
  }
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
    gsub(/,/, "\n" $1 "=", $0)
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
  NETWORK = NETWORK "\n[Network]\n" ADDRESSES
  if (TABLE != 254 && TABLE ~ /^[1-9][0-9]*$/) {
    for (SOURCE in SOURCES) {
      NETWORK = NETWORK "\n[RoutingPolicyRule]\nFrom=" SOURCE "\nTable=" TABLE "\nPriority=101\n"
    }
  }
  print(NETWORK) > ("0-" IFACE ".network")
}
