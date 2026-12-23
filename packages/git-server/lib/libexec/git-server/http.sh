#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

: "${REQUEST_METHOD?}"
: "${QUERY_STRING?}"
: "${PATH_INFO?}"
: "${GIT_PROJECT_ROOT?}"

if [[ $REQUEST_METHOD == GET ]] && [[ $QUERY_STRING == service=git-receive-pack ]]; then
  if [[ $PATH_INFO =~ ^/([^/]+[.]git)/info/refs$ ]]; then
    REPO="$GIT_PROJECT_ROOT/${BASH_REMATCH[1]}"
    if ! [[ -e $REPO ]]; then
      git init --quiet --bare --initial-branch=main -- "$REPO"
    fi
  fi
fi

exec -- git http-backend
