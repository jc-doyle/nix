#!/usr/bin/env bash
# Asahi (Apple Silicon) checks, run by scripts/install.sh before anything is written.
set -euo pipefail
die() { echo "error: $*" >&2; exit 1; }

[[ $(uname -m) == aarch64 ]] || die "not aarch64; run this on the Mac"
findmnt -n --mountpoint "$ROOT/boot" >/dev/null || die "nothing mounted at $ROOT/boot"

# /boot must be the ESP that m1n1 booted from, not another install's.
dt_esp=/proc/device-tree/chosen/asahi,efi-system-partition
[[ -r $dt_esp ]] || die "$dt_esp missing; not booted via Asahi m1n1?"
want=$(tr -d '\0' < "$dt_esp")
have=$(blkid -s PARTUUID -o value "$(findmnt -no SOURCE --mountpoint "$ROOT/boot")")
[[ ${want,,} == "${have,,}" ]] || die "$ROOT/boot is PARTUUID $have, expected this install's ESP $want"

[[ -f $ROOT/boot/vendorfw/firmware.cpio ]] \
  || die "no vendorfw/firmware.cpio on the ESP (Wi-Fi would not work)"
