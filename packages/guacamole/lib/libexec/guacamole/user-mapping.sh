#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

: "${CREDENTIALS_DIRECTORY:?}"
: "${RUNTIME_DIRECTORY:?}"

umask 077

CONNECTIONS="$(xmlstarlet sel -t -i '/connections and not(/connections/*[not(self::connection)])' -c '/connections/connection' -n "$CREDENTIALS_DIRECTORY/connections.xml")"

{
  tee -- <<- 'EOF'
	<user-mapping>
	EOF

  read-list.sh guac | jq --exit-status --raw-input --raw-output 'split(",")[] | @html' | while IFS= read -r LOGIN; do
    NAME="${LOGIN%%:*}"
    PASSWORD="${LOGIN#*:}"

    tee -- <<- EOF
	  <authorize username="$NAME" password="$PASSWORD">
	    $CONNECTIONS
	  </authorize>
	EOF
  done

  tee -- <<- 'EOF'
	</user-mapping>
	EOF
} > "$RUNTIME_DIRECTORY/user-mapping.xml"
