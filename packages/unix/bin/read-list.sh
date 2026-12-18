#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit
shopt -u failglob dotglob

DOMAIN="${1:?}"

sed --regexp-extended --quiet --file /dev/stdin -- /dev/null /etc/local/default/*."$DOMAIN".env <<- 'SED'
	/^[[:space:]]*(#|$)/d
	s/$/\n/
	P
SED
