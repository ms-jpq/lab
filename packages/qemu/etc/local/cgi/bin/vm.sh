#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit
shopt -u failglob dotglob

if ! [[ -t 1 ]]; then
  exec <&3 >&3
fi

tee -- <<- 'EOF'
HTTP/1.0 200 OK
Content-Type: text/html; charset=utf-8
Cache-Control: no-store

<!doctype html>
<html>
  <head>
    <meta charset="utf-8">
    <title>Virtual machines</title>
  </head>
  <body>
    <ul>
EOF

for DIR in /var/lib/local/qemu/*/; do
  NAME="${DIR%/}"
  NAME="${NAME##*/}"
  tee -- <<- EOF
	      <li>
	        <a href="../../novnc/vnc.html?path=qemu/$NAME/&amp;autoconnect=true">$NAME/</a>
	      </li>
	EOF
done

tee -- <<- 'EOF'
    </ul>
  </body>
</html>
EOF
