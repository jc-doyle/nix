#!/usr/bin/env bash
# Validate NIXOS_HOST (loaded from .env by just; the shell environment wins).
#
#   scripts/validate.sh            installed machine: NIXOS_HOST must match the hostname
#   scripts/validate.sh --install  live installer: must be root, hostname not checked
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

fail() { echo "error: $*" >&2; exit 1; }

host="${NIXOS_HOST:-}"

[[ -n $host ]] || fail "NIXOS_HOST is not set (cp .env.example .env and edit it)"
[[ $host =~ ^[a-z][a-z0-9-]*$ ]] || fail "NIXOS_HOST='$host' is not a valid name"
[[ -f hosts/$host/default.nix ]] || fail "no hosts/$host/; available: $(ls hosts | tr '\n' ' ')"

case "${1:-}" in
  "")
    actual=$(cat /proc/sys/kernel/hostname)
    [[ $host == "$actual" ]] || fail "NIXOS_HOST='$host' but this machine is '$actual'"
    ;;
  --install)
    [[ $EUID -eq 0 ]] || fail "install must run as root"
    ;;
  *) fail "usage: $0 [--install]" ;;
esac
