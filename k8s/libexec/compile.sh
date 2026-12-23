#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

cd -- "${0%/*}/../.."
umask 077

TARGET=./var/tmp/target
REPO=./var/applicationset

# shellcheck source=/dev/null
source -- ./.facts/.k8s.env

: "${K8S_REPO_URL:?}"
: "${K8S_REPO_AUTH:?}"

mkdir -p -- "$TARGET"

true

AUTH="$(printf -- '%s' "$K8S_REPO_AUTH" | base64 | tr -d -- '\n')"
export -- GIT_CONFIG_COUNT=1
export -- GIT_CONFIG_KEY_0="http.$K8S_REPO_URL.extraHeader"
export -- GIT_CONFIG_VALUE_0="Authorization: Basic $AUTH"

if [[ -d $REPO/.git ]]; then
  git -C "$REPO" pull --ff-only
else
  git clone -- "$K8S_REPO_URL" "$REPO"
fi

rsync --archive --delete --exclude='/.git' -- "$TARGET/" "$REPO/"

MESSAGE="$(date)"

git -C "$REPO" add -- .
git -C "$REPO" commit -m "$MESSAGE"
git -C "$REPO" push
