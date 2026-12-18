#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit

b3sum --no-names --length 8 | perl -CASD -wpe 's/(.{4})(?=.)/$1:/g'
