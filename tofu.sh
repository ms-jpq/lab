#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

BASE="${0%/*}"

NAME="$1"
shift -- 1

GCP_PROJECTS=()
case "$NAME" in
wsb)
  GCP_PROJECTS+=(dalaran)
  ;&
wtc4)
  GCP_PROJECTS+=(kalimdor lordaeron)
  ;;
*)
  ;;
esac

for PROJECT in "${GCP_PROJECTS[@]}"; do
  CREDENTIALS="$("$BASE/var/nix/bin/sq" --batch --quiet decrypt -- "$BASE/.encrypted/terraform/gcp.$PROJECT.env.json.asc")"
  export -- "TF_VAR_gcp_$PROJECT=$CREDENTIALS"
done

exec -- "$BASE/var/nix/bin/denv" -- "$BASE/.facts/terraform/.env" "$BASE/var/nix/bin/tofu" -chdir="$BASE/terraform/$NAME" "$@"
