#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit
shopt -u failglob

BUCKET='s3://kfc-lab'

S3HOST='s3.ca-west-1.amazonaws.com'
export -- AWS_SHARED_CREDENTIALS_FILE="$HOME/.config/aws/credentials"
S3=(
  s3cmd
  --no-guess-mime-type
  --no-mime-magic
  --delete-after
  --host "$S3HOST"
  --host-bucket "%(bucket).$S3HOST"
)

case "${1:-}" in
'' | s3 | ls)
  "${S3[@]}" ls --recursive --human-readable-sizes -- "$BUCKET"
  ;;
push)
  FILES=(
    .facts/mcp.env
    .facts/*/*.{env,env.*}
    .facts/machines/*/{.env,.local.env,.passwd}
    inventory.json
    terraform/bootstrap/terraform.tfstate
    terraform/bootstrap/terraform.tfstate.backup
  )

  TMP="$(mktemp -d)"
  trap 'rm -rf -- "$TMP"' EXIT
  for F in "${FILES[@]}"; do
    if [[ -f $F ]]; then
      mkdir -p -- "$TMP/$(dirname -- "$F")"
      sq --batch --quiet encrypt --for-self --signer-self --binary --output "$TMP/$F.gpg" -- "$F"
    fi
  done

  env -C "$TMP" -- "${S3[@]}" sync --delete-after --delete-removed -- ./ "$BUCKET"
  ;;
pull)
  TMP="$(mktemp -d)"
  trap 'rm -rf -- "$TMP"' EXIT
  env -C "$TMP" -- "${S3[@]}" sync -- "$BUCKET/" ./
  FILES=("$TMP"/**/*.gpg)
  for F in "${FILES[@]}"; do
    sq --batch --quiet decrypt --output "${F%.gpg}" -- "$F"
  done
  for F in "${FILES[@]}"; do
    F="${F%.gpg}"
    NAME="${F#"$TMP/"}"
    case "$NAME" in
    .facts/w-*.env.netdev | .facts/w-*.env.network | .facts/machines/w-*.env.netdev | .facts/machines/w-*.env.network)
      NAME=".facts/wireguard/${NAME##*/}"
      ;;
    .facts/mcp.env | .facts/machines/mcp.env)
      NAME=".facts/mcp.env"
      ;;
    .facts/*/*)
      :
      ;;
    .facts/.k8s.env | .facts/*.k8s.* | .facts/qbt.id_ed25519.pub.env)
      NAME=".facts/k8s/${NAME##*/}"
      ;;
    .facts/.env | .facts/*.env.ini | .facts/*.env.json | .facts/*.env.netrc | .facts/lobechat.auth0.env)
      NAME=".facts/terraform/${NAME##*/}"
      ;;
    .facts/*)
      NAME=".facts/machines/${NAME##*/}"
      ;;
    *)
      :
      ;;
    esac
    if [[ $NAME =~ ^[.]facts/machines/([^/.]+)([.](local[.])?env)$ ]]; then
      MACHINE="${BASH_REMATCH[1]}"
      if [[ -f .facts/machines/$MACHINE/.json ]]; then
        NAME=".facts/machines/$MACHINE/${BASH_REMATCH[2]}"
      fi
    fi
    mkdir -p -- "$(dirname -- "$NAME")"
    mv -v -f -- "$F" "$NAME"
  done
  ;;
rmfr)
  read -r -p '>>> (yes/no)?' -- DIE
  if [[ $DIE == 'yes' ]]; then
    "${S3[@]}" rm --recursive --force -- "$BUCKET/"
  else
    exit 130
  fi
  ;;
*)
  set -x
  exit 2
  ;;
esac
