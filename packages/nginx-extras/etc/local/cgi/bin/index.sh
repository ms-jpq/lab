#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit
shopt -u failglob

if ! [[ -t 1 ]]; then
  exec <&3 >&3
fi

printf -- 'HTTP/1.0 200 OK\r\nContent-Type: text/html; charset=utf-8\r\nConnection: close\r\n\r\n'
printf -- '<!doctype html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>/</title></head><body><ul>\n'

{
  for FILE in /etc/local/nginx/index.d/*.index; do
    while IFS= read -r LINK || [[ -n $LINK ]]; do
      case "$LINK" in
      '' | \#*) continue ;;
      *) printf -- '%s\n' "$LINK" ;;
      esac
    done < "$FILE"
  done

  for SOCK in /run/local/cgi/*.sock; do
    if [[ -S $SOCK ]] && [[ ${SOCK##*/} != index.sh.sock ]]; then
      NAME="${SOCK##*/}"
      printf -- 'cgi/%s\n' "${NAME%.sock}"
    fi
  done
} | sort -u | while IFS= read -r LINK; do
  LINK="${LINK//&/\&amp;}"
  LINK="${LINK//</\&lt;}"
  LINK="${LINK//>/\&gt;}"
  LINK="${LINK//\"/\&quot;}"
  printf -- '<li><a href="/%s">%s</a></li>\n' "$LINK" "$LINK"
done

printf -- '</ul></body></html>\n'
