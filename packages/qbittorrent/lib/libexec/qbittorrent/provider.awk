#!/usr/bin/env -S -- awk -f

BEGIN {
  FS = "="
  OUT = ENVIRON["PROVIDER_ENV"]
}

$1 == "Name" {
  print("ENV_NETDEV=" $2) > OUT
}

$1 == "Address" {
  print(($2 ~ /:/ ? "IPV6_IF=" : "IPV4_IF=") $2) > OUT
}
