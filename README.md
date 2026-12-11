# nixos

NixOS config. One host for now: `macbook` (M2 MacBook Air, Asahi, dual-boot with macOS).

```
flake.nix                    inputs, the one user, one line per host
hosts/<host>/                hardware, boot, hostname, stateVersion, chosen modules
hosts/<host>/configs/        per-host replacements, same paths as configs/
modules/base.nix             nix settings, locale, network, swap
modules/desktop.nix          umbriel (niri kept, off), noctalia, greeter, audio, bluetooth, fonts
modules/user.nix             the user account + home-manager
modules/home/                shell, terminal, editor, files, desktop (home-manager)
configs/                     native configs, live-linked into ~/.config
pkgs/                        local packages (Iosevka Custom)
scripts/validate.sh          checks NIXOS_HOST
scripts/install.sh           first install of any host (just install)
scripts/<host>/preflight.sh  optional host-specific install checks
.env.example                 per-machine settings; copy to .env (gitignored)
justfile                     install + day-to-day rebuild commands
```

## Rules

1. Hosts hold hardware, per-machine facts and the list of modules they use; modules hold anything reusable; configs/ holds native config files.
2. Importing a module enables it. No `enable` flags.
3. Hardware inputs (e.g. `apple-silicon`) are only used in their host.
4. Configs stay in their native formats; convert to Nix only when it earns it.
5. Flakes only see tracked files: `git add` new files before building.
6. Never change `stateVersion`.
7. Nothing secret or proprietary in the repo. Apple firmware is loaded from the ESP at boot.

## Install (from the live installer, as root; macbook shown)

Mount the new root at `/mnt` and this install's ESP (contains `vendorfw/`, `m1n1/`) at `/mnt/boot` first.
The installer must be online. The repo must be committed and pushed.

```bash
systemctl restart systemd-timesyncd     # a wrong clock breaks git/https
nix --extra-experimental-features 'nix-command flakes' shell nixpkgs#git nixpkgs#just
git clone <repo-url> /mnt/home/jonty/nix
cd /mnt/home/jonty/nix
echo NIXOS_HOST=macbook > .env
just install                    # add --max-jobs 1 if the kernel build is OOM-killed
reboot
```

The script never partitions or formats. It validates `.env`, runs `scripts/macbook/preflight.sh`
(aarch64, `/mnt/boot` is the ESP m1n1 booted from, firmware present), generates `hardware.nix`,
sets `stateVersion`, evaluates (including that the host defines the user), asks
before `nixos-install`, builds on the target disk (not the installer's RAM), leaves root
locked, and retries the user password until it is set. The Asahi kernel will
likely compile locally; expect a long build.

## After first boot

- Wi-Fi: `nmtui`
- Commit and push the install's changes using an SSH key:
  ```bash
  ssh-keygen -t ed25519            # add ~/.ssh/id_ed25519.pub to your git host from another device
  git remote set-url origin git@<host>:<you>/<repo>.git
  git commit -am "macbook: install" && git push
  ```
- From the repo: `just check`, `just build` (shows the diff), `just test` (reverts on reboot),
  `just switch`, `just rollback`, `just update` (refuses with uncommitted changes).
- `just build|test|switch` first run `scripts/validate.sh`: `NIXOS_HOST` must be set, exist in `hosts/`,
  and match this machine.
- The repo must live at `~/nix`: configs are live-linked from there.
- Bad boot: pick an older generation in the systemd-boot menu.

## Never

- Modify, resize or delete existing partitions (macOS, APFS stub, recovery). No disko / nixos-anywhere.
- Set `canTouchEfiVariables = true`.
- Install macOS betas; check the Asahi blog before major macOS upgrades.

If Wi-Fi is missing after boot, `vendorfw/firmware.cpio` is missing from the ESP: rebuild it from macOS with `curl https://alx.sh | sh` → "Rebuild vendor firmware package".
