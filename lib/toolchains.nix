# Shared by your shell (develop.nix) and pi's sandbox (agents.nix).
pkgs: with pkgs; [
  gcc
  gnumake
  cmake
  pkg-config
  just
  python3
  uv
  nodejs
  bun
  rustc
  cargo
  clippy
  rustfmt
  go
]
