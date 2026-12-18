#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

WORD="${1-"#"}"
COLS="${FZF_PREVIEW_COLUMNS:-${2:-$(tput -- cols 2> /dev/null || :)}}"
COLS="${COLS:-80}"

LEN="${#WORD}"
REPS=$((COLS / LEN + 1))

ACC=()
for ((i = 0; i < REPS; i++)); do
  ACC+=("$WORD")
done

IFS='' RAW="${ACC[*]}"

printf -- '%s\n' "${RAW:0:COLS}"
