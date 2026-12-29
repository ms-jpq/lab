#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

LONG_OPTS='mode:,name:,in-ca-pem:,out-cert:,out-key:,out-ssh-pubkey:,out-trust-anchor:,out-pem:'
GO="$(getopt --options='' --longoptions="$LONG_OPTS" --name="$0" -- "$@")"
eval -- set -- "$GO"

PEM=''
SSH_PUBKEY=''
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
  --out-cert)
    CERT="$2"
    ;;
  --out-key)
    KEY="$2"
    ;;
  --out-ssh-pubkey)
    SSH_PUBKEY="$2"
    ;;
  --in-ca-pem)
    CA_PEM="$2"
    ;;
  --out-trust-anchor)
    TRUST_ANCHOR="$2"
    ;;
  --out-pem)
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

# TODO: Revisit hybrid certificate signatures when curl have support.
REQ=(
  openssl req
  -newkey ec
  -pkeyopt ec_paramgen_curve:P-256
  -noenc
  -days 69420
  -subj "/CN=$NAME"
  -keyout "$KEY"
  -out "$CERT"
)

USAGE=''
case "$MODE" in
ca)
  if [[ -e $KEY ]]; then
    test -s "$CERT"
  else
    REQ+=(
      -x509
      -addext "basicConstraints=critical,CA:TRUE"
      -addext "keyUsage=critical,digitalSignature,keyCertSign,cRLSign"
    )
    "${REQ[@]}"
  fi
  if [[ -n $SSH_PUBKEY ]]; then
    ssh-keygen -y -f "$KEY" > "$SSH_PUBKEY"
  fi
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
  test ! -e "$KEY"
  REQ+=(
    -CA "$CA_PEM"
    -addext "basicConstraints=critical,CA:FALSE"
    -addext "keyUsage=critical,digitalSignature"
    -addext "extendedKeyUsage=$USAGE"
  )
  if [[ ,$USAGE, == *,serverAuth,* ]]; then
    REQ+=(-addext "subjectAltName=DNS:$NAME,DNS:*.$NAME")
  fi
  "${REQ[@]}"
  if [[ -n $TRUST_ANCHOR ]]; then
    openssl x509 -in "$CA_PEM" -out "$TRUST_ANCHOR"
  fi
fi

if [[ -n $PEM ]]; then
  cat -- "$CERT" "$KEY" > "$PEM"
fi
