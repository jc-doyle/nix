#!/usr/bin/env bash
# First install of $NIXOS_HOST from a NixOS live installer. Run via: just install
#
# Never partitions, formats or mounts anything. Expects:
#   - the new root filesystem mounted at /mnt (plus /boot etc. as the host needs)
#   - this repo cloned to /mnt/home/<user>/nix (<user> is set in flake.nix)
#   - .env with NIXOS_HOST
# Host-specific checks live in scripts/$NIXOS_HOST/preflight.sh (optional).
#
# Extra arguments go to nixos-install, e.g. --max-jobs 1
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
"$REPO/scripts/validate.sh" --install

HOST=$NIXOS_HOST
export ROOT=/mnt
NIX=(nix --extra-experimental-features 'nix-command flakes')

die()  { echo "error: $*" >&2; exit 1; }
info() { echo "==> $*"; }

# --- preflight checks (read-only) -------------------------------------------
command -v git >/dev/null || die "git missing: ${NIX[*]} shell nixpkgs#git"
[[ $REPO == "$ROOT"/home/*/nix ]] || die "repo is at $REPO; clone it to $ROOT/home/<user>/nix"
findmnt -n --mountpoint "$ROOT" >/dev/null || die "nothing mounted at $ROOT"

preflight=$REPO/scripts/$HOST/preflight.sh
if [[ -f $preflight ]]; then
  info "running $HOST preflight"
  bash "$preflight"
fi

# A wrong clock breaks TLS downloads.
systemctl restart systemd-timesyncd || true

cd "$REPO"

# --- machine-specific files ---------------------------------------------------
hw=hosts/$HOST/hardware.nix
if [[ -s $hw ]]; then
  info "$hw already exists, keeping it"
else
  info "generating $hw"
  nixos-generate-config --root "$ROOT" --show-hardware-config > "$hw.tmp"
  mv "$hw.tmp" "$hw"
fi

# Lock inputs (creates flake.lock on first run) and set stateVersion to the
# release of the locked nixpkgs, which is what nixos-generate-config would write.
"${NIX[@]}" flake lock
hostcfg=hosts/$HOST/default.nix
if grep -q 'system.stateVersion = throw' "$hostcfg"; then
  ver=$("${NIX[@]}" eval --raw --inputs-from . nixpkgs#lib.trivial.release)
  [[ $ver =~ ^[0-9]{2}\.[0-9]{2}$ ]] || die "unexpected release '$ver'"
  info "setting system.stateVersion = \"$ver\""
  sed -i "s|system.stateVersion = throw .*|system.stateVersion = \"$ver\";|" "$hostcfg"
fi

git add -A   # flakes only see tracked files

# --- evaluate before building -------------------------------------------------
info "evaluating configuration"
cfg=".#nixosConfigurations.$HOST.config"
"${NIX[@]}" eval --raw "$cfg.system.build.toplevel.drvPath" >/dev/null

# The user comes from flake.nix; read it back from the config rather than duplicating it.
USER_NAME=$("${NIX[@]}" eval --raw "$cfg.home-manager.users" \
  --apply 'u: builtins.concatStringsSep " " (builtins.attrNames u)')
[[ $USER_NAME =~ ^[a-z][a-z0-9-]*$ ]] || die "expected exactly one user in $HOST, got '$USER_NAME'"
# Dotfiles are live-linked from ~/nix, so the clone must be exactly there.
[[ $REPO == "$ROOT/home/$USER_NAME/nix" ]] || die "repo is at $REPO; clone it to $ROOT/home/$USER_NAME/nix"
echo

cat <<MSG
About to install:
  flake   $REPO#$HOST
  user    $USER_NAME
  root    $(findmnt -no SOURCE --mountpoint "$ROOT") -> $ROOT
Nothing is partitioned or formatted.
MSG
read -rp "Continue? [y/N] " ok
[[ $ok == [yY] ]] || die "aborted"

# The installer's / is in RAM; build on the target disk so large builds can't exhaust it.
TMPDIR=$(mktemp -d -p "$ROOT" nixos-install-build.XXXXXX)
export TMPDIR
trap 'rm -rf "$TMPDIR"' EXIT

# Root stays locked (no root password); $USER_NAME uses sudo.
nixos-install --root "$ROOT" --flake "$REPO#$HOST" --no-root-passwd --no-channel-copy "$@"

# Without this password nobody can log in, so retry until it succeeds.
info "set password for $USER_NAME"
until nixos-enter --root "$ROOT" -c "passwd $USER_NAME"; do
  echo "try again"
done
nixos-enter --root "$ROOT" -c "chown -R $USER_NAME:users /home/$USER_NAME"

info "done. Reboot, then commit and push the changes (git status) from the repo."
