#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit

PYTHONPATH="$(realpath -- "${0%/*}/.."):/opt/python3/elasticsearch"
export -- PYTHONPATH
exec -- python3 -m libexec "$@"
