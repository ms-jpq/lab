#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

RUN="$1"
NFT='/etc/local/router/forward.d'
SCRIPT="$RUN/tr.sed"
OLD="$RUN/old.nft"
NEW="$RUN/new.nft"

LS="$(/run/current-system/sw/lib/libexec/vb/resolv-ip.sh)"
readarray -t -- LINES <<< "$LS"
SED=()
declare -A -- SEEN=()

for LINE in "${LINES[@]}"; do
  DOMAIN="${LINE%% *}"
  IP="${LINE##* }"
  if [[ $DOMAIN =~ \* ]]; then
    continue
  fi

  TR="$DOMAIN"
  TR="${TR//'.'/'\.'}"
  if [[ $IP =~ : ]]; then
    if [[ $IP =~ ^fd ]]; then
      STAT='i'
    else
      N=$((SEEN["$DOMAIN"]++))
      STAT="e$((N))"
    fi
    SED+=("s/'$TR:6$STAT'/$IP/p")
  else
    SED+=("s/'$TR:4'/$IP/p")
  fi
done

printf -- '%s\n' "${SED[@]}" > "$SCRIPT"

{
  cat -- "$NFT/0-flush.nft"
  sed --regexp-extended --quiet --file "$SCRIPT" "$NFT/1-elements.nft"
} > "$NEW"

if ! [[ -f $OLD ]] || ! diff --brief -- "$OLD" "$NEW"; then
  nft --file "$NEW"
  mv -v -f -- "$NEW" "$OLD"
fi
