#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

ID="$HOSTNAME"
ULA=$((0xfd << 56))
B3="$(b3sum --no-names --length 6 <<< "$ID")"
MASK=$((~(0xffff << 48)))
printf -v BITS -- '%08x' $(((ULA ^ "0x$B3" << 8) >> 16 & MASK))
exec -- perl -CASD -wpe 's/(.{4})(?=.)/$1:/g' <<< "$BITS"
