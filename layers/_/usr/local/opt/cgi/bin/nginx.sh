#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit

if ! [[ -t 1 ]]; then
  exec <&3 >&3
fi

tee -- <<- 'EOF'
HTTP/1.0 200 OK
Content-Type: text/plain; charset=utf-8

EOF

while read -r LINE; do
  LINE="${LINE%$'\r'}"
  if [[ -z $LINE ]]; then
    break
  fi
  printf -- '%s\n' "> $LINE"
done

printf -- '\n\n'

/usr/local/libexec/hr-run.sh curl --fail --location --unix /run/local/nginx/console.sock --no-progress-meter -- localhost/nginx
/usr/local/libexec/hr-run.sh nginx -p /run/local/nginx/ -c /etc/local/nginx/main.nginx -T
