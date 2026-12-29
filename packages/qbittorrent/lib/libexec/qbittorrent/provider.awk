#!/usr/bin/env -S -- awk -f

BEGIN {
  FS = "="
  OUT = ENVIRON["PROVIDER_ENV"]
  print("ENV_NETDEV=" ENVIRON["ENV_NETDEV"]) > OUT
}

$1 == "Address" {
  print(($2 ~ /:/ ? "IPV6_IF=" : "IPV4_IF=") $2) > OUT
}
