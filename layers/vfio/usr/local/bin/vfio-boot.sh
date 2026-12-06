#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit

/usr/local/libexec/hr-run.sh update-initramfs -u
/usr/local/libexec/hr-run.sh update-grub
