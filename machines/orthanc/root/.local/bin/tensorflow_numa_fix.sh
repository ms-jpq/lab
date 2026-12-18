#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

PCI="$(lspci -mm | awk '/VGA/ && /NVIDIA/ { print "0000:"$1 }')"

NODE="/sys/bus/pci/devices/$PCI/numa_node"
printf -- '%s' 0 > "$NODE"
