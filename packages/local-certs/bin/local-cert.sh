#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

LONG_OPTS='mode:,name:,cert:,key:,ca-cert:,ca-key:,trust-anchor:,pem:'
GO="$(getopt --options='' --longoptions="$LONG_OPTS" --name="$0" -- "$@")"
eval -- set -- "$GO"

PEM=''
TRUST_ANCHOR=''
while (($#)); do
  case "$1" in
  --)
    shift -- 1
    break
    ;;
  --mode)
    MODE="$2"
    ;;
  --name)
    NAME="$2"
    ;;
  --cert)
    CERT="$2"
    ;;
  --key)
    KEY="$2"
    ;;
  --ca-cert)
    CA_CERT="$2"
    ;;
  --ca-key)
    CA_KEY="$2"
    ;;
  --trust-anchor)
    TRUST_ANCHOR="$2"
    ;;
  --pem)
    PEM="$2"
    ;;
  *)
    set -x
    exit 2
    ;;
  esac
  shift -- 2
done

umask 077

# TODO: Revisit hybrid certificate signatures when Prometheus and stock curl have support.
REQ=(openssl req -newkey ec -pkeyopt ec_paramgen_curve:P-256 -noenc -days 6969 -subj "/CN=$NAME" -keyout "$KEY" -out "$CERT")

case "$MODE" in
ca)
  if [[ -e $KEY ]]; then
    test -s "$CERT"
  else
    "${REQ[@]}" -x509 -addext basicConstraints=critical,CA:TRUE -addext keyUsage=critical,digitalSignature,keyCertSign,cRLSign
  fi
  ;;
client | peer)
  test ! -e "$KEY"
  REQ+=(-CA "$CA_CERT" -CAkey "$CA_KEY" -addext "basicConstraints=critical,CA:FALSE")
  if [[ $MODE == peer ]]; then
    REQ+=(-addext "extendedKeyUsage=clientAuth,serverAuth" -addext "subjectAltName=DNS:$NAME")
  else
    REQ+=(-addext "extendedKeyUsage=clientAuth")
  fi
  "${REQ[@]}"
  if [[ -n $TRUST_ANCHOR ]]; then
    openssl x509 -in "$CA_CERT" -out "$TRUST_ANCHOR"
  fi
  ;;
*)
  set -x
  exit 2
  ;;
esac

if [[ -n $PEM ]]; then
  cat -- "$CERT" "$KEY" > "$PEM"
fi
