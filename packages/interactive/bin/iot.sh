#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

sysctl -- kernel.task_delayacct=1
exec -- iotop --processes --accumulated --fullcmdline --only "$@"
