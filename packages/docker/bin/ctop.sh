#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

exec -- docker run --rm -ti --volume /run/docker.sock:/var/run/docker.sock:ro -- quay.io/vektorlab/ctop:latest -i
