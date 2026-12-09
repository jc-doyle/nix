#!/usr/bin/env bash
# Validate the NIXOS_* variables (loaded from .env by just; the shell environment wins).
#
#   scripts/validate.sh            installed machine: NIXOS_HOST must match the hostname
#   scripts/validate.sh --install  live installer: must be root, hostname not checked
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

fail() { echo "error: $*" >&2; exit 1; }
name_re='^[a-z][a-z0-9-]*$'

host="${NIXOS_HOST:-}"
user="${NIXOS_USER:-}"

[[ -n $host ]] || fail "NIXOS_HOST is not set (cp .env.example .env and edit it)"
[[ -n $user ]] || fail "NIXOS_USER is not set (cp .env.example .env and edit it)"
[[ $host =~ $name_re ]] || fail "NIXOS_HOST='$host' is not a valid name"
[[ $user =~ $name_re ]] || fail "NIXOS_USER='$user' is not a valid name"
[[ -f hosts/$host/default.nix ]] || fail "no hosts/$host/; available: $(ls hosts | tr '\n' ' ')"
[[ -f users/$user/default.nix ]] || fail "no users/$user/; available: $(ls users | tr '\n' ' ')"
grep -q "users/$user" "hosts/$host/default.nix" || fail "hosts/$host does not import users/$user"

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
