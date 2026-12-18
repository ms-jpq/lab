#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit
shopt -u failglob dotglob

DOMAIN="${1:?}"

sed --regexp-extended --separate -e '/^[[:space:]]*(#|$)/d' -e "\$a\\" -- /dev/null /etc/local/default/*."$DOMAIN".env
