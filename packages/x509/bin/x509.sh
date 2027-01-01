#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

LONG_OPTS='mode:,name:,days:,in-ca-cert:,out-cert:'
GO="$(getopt --options='' --longoptions="$LONG_OPTS" --name="$0" -- "$@")"
eval -- set -- "$GO"

CA_CERT=''
DAYS=69420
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
  --days)
    DAYS="$2"
    ;;
  --in-ca-cert)
    CA_CERT="$2"
    ;;
  --out-cert)
    CERT="$2"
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

  -days "$DAYS"
  -subj "/CN=$NAME"

  -keyout -
  -out "$CERT"
)

USAGE=''
case "$MODE" in
intermediate)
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

if [[ $MODE != intermediate ]] || [[ -n $CA_CERT ]]; then
  REQ+=(-CA "${CA_CERT:?}" -CAkey /dev/stdin)
fi

if [[ -n $USAGE ]]; then
  REQ+=(
    -addext "basicConstraints=critical,CA:FALSE"
    -addext "keyUsage=critical,digitalSignature"
    -addext "extendedKeyUsage=$USAGE"
  )
  if [[ ,$USAGE, == *,serverAuth,* ]]; then
    REQ+=(-addext "subjectAltName=DNS:$NAME,DNS:*.$NAME")
  fi
fi

exec -- "${REQ[@]}"
