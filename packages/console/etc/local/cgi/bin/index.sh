#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit
shopt -u failglob

if ! [[ -t 1 ]]; then
  exec <&3 >&3
fi

tee -- <<- 'EOF'
HTTP/1.0 200 OK
Content-Type: text/html; charset=utf-8
Connection: close

<!doctype html>
<html>
  <head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>/</title>
  </head>
  <body>
    <ul>
EOF

{
  for SOCK in /run/local/cgi/*.sock; do
    if [[ -S $SOCK ]] && [[ ${SOCK##*/} != index.sh.sock ]]; then
      NAME="${SOCK##*/}"
      printf -- 'cgi/%s/\n' "${NAME%.sock}"
    fi
  done

  sed -E -e '/^(#|$)/d' -- /dev/null /etc/local/nginx/index.d/*.index

} | sort -u | sed -E -e 's#&#\&amp;#g; s#<#\&lt;#g; s#>#\&gt;#g; s#"#\&quot;#g' | while IFS= read -r LINK; do
  tee -- <<- EOF
	      <li>
	        <a href="/$LINK">$LINK</a>
	      </li>
	EOF
done

tee -- <<- 'EOF'
    </ul>
  </body>
</html>
EOF
