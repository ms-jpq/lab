#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

LONG_OPTS='mode:,name:,in-ca-pem:,out-cert:'
GO="$(getopt --options='' --longoptions="$LONG_OPTS" --name="$0" -- "$@")"
eval -- set -- "$GO"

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
  --out-cert)
    CERT="$2"
    ;;
  --in-ca-pem)
    CA_PEM="$2"
    ;;
  *)
    set -x
    exit 2
    ;;
  esac
  shift -- 2
done

umask 077

REQ=(
  openssl req
  -new -x509
  -newkey 'ML-DSA-65'
  -noenc

  -days 69420
  -subj "/CN=$NAME"

  -keyout -
  -out "$CERT"
)

USAGE=''
case "$MODE" in
ca)
  REQ+=(
    -addext "basicConstraints=critical,CA:TRUE"
    -addext "keyUsage=critical,digitalSignature,keyCertSign,cRLSign"
  )
  ;;
peer)
  USAGE=serverAuth,clientAuth
  ;;
server)
  USAGE=serverAuth
  ;;
client)
  USAGE=clientAuth
  ;;
*)
  set -x
  exit 2
  ;;
esac

if [[ $MODE != ca ]]; then
  REQ+=(
    -CA "$CA_PEM"
    -addext "basicConstraints=critical,CA:FALSE"
    -addext "keyUsage=critical,digitalSignature"
    -addext "extendedKeyUsage=$USAGE"
  )
  if [[ ,$USAGE, == *,serverAuth,* ]]; then
    REQ+=(-addext "subjectAltName=DNS:$NAME,DNS:*.$NAME")
  fi
fi

exec -- "${REQ[@]}"
