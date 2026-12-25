# `just` lists recipes. Variables come from .env (gitignored; see .env.example).
set dotenv-load

host := env("NIXOS_HOST", "")

default:
    @just --list

# Check NIXOS_HOST (must match this machine)
validate:
    @bash scripts/validate.sh

# First install from a live installer, as root (extra args go to nixos-install)
[positional-arguments]
install *args:
    bash scripts/install.sh "$@"

# Evaluate everything; warn about files flakes can't see, fail on formatting
check:
    #!/usr/bin/env bash
    set -euo pipefail
    untracked=$(git ls-files --others --exclude-standard)
    [[ -z $untracked ]] || { echo "untracked (invisible to the flake):"; echo "$untracked"; }
    nix fmt -- --check
    nix flake check

# Formatting + evaluate the system without building it (fast)
check-fast: validate
    nix fmt -- --check
    nix build --dry-run --no-link .#nixosConfigurations.{{host}}.config.system.build.toplevel

# Format every Nix file in the repo (nixfmt, via the flake's formatter)
format:
    nix fmt

# Build only, then show what changes against the running system
build: validate
    nixos-rebuild build --flake .#{{host}}
    nix store diff-closures /run/current-system ./result

# Activate now, no boot entry (reboot reverts)
test: validate
    nixos-rebuild test --sudo --flake .#{{host}}

# Activate now and make it the boot default
switch: validate
    nixos-rebuild switch --sudo --flake .#{{host}}

# Go back to the previous generation
rollback:
    nixos-rebuild switch --sudo --rollback

# Update inputs (refuses with uncommitted changes, so you can always revert)
update:
    git diff --quiet && git diff --cached --quiet || { echo "commit first"; exit 1; }
    @echo "read the release notes of hardware inputs before switching"
    nix flake update
    git diff --stat flake.lock

# List system generations
generations:
    nixos-rebuild list-generations
