{ inputs, user, ... }:
{
  imports = [
    inputs.apple-silicon.nixosModules.apple-silicon-support
    ./hardware.nix # generated on the installer, see README
    ../../modules/base.nix
    ../../modules/desktop.nix
    ../../modules/user.nix
    ../../modules/vpn.nix
  ];

  home-manager.users.${user}.imports = [
    ../../modules/home/terminal.nix
    ../../modules/home/files.nix
    ../../modules/home/desktop.nix
    ../../modules/home/browser.nix
    ../../modules/home/develop.nix
    ../../modules/home/agents.nix
  ];

  # Peripheral firmware (Wi-Fi/BT/camera) is loaded at boot from the ESP's
  # vendorfw/firmware.cpio. Leave peripheralFirmwareDirectory unset.
  hardware.asahi.enable = true;

  # Use the full panel, including the strip beside the notch (2560x1664 instead of 2560x1600).
  # The DCP driver is part of the appledrm module (the old apple_dcp name no longer exists).
  boot.kernelParams = [ "appledrm.show_notch=1" ];

  # U-Boot cannot store EFI variables.
  boot.loader.systemd-boot.enable = true;
  boot.loader.systemd-boot.configurationLimit = 10;
  boot.loader.timeout = 1;
  boot.loader.efi.canTouchEfiVariables = false;

  networking.hostName = "macbook";

  # The MacBook keyboard has no Delete key; Shift+Backspace sends Delete.
  services.keyd.keyboards.default.settings.shift.backspace = "delete";

  # Asahi only supports s2idle, which drains ~2%/h while suspended. Ignore lid
  # close so Noctalia's idle timer keeps running and powers the machine off.
  services.logind.settings.Login = {
    HandleLidSwitch = "ignore";
    HandleLidSwitchExternalPower = "ignore";
  };

  # Filled in by `just install`. Never change it afterwards.
  system.stateVersion = "27.05";
}
