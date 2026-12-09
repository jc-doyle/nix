{ inputs, ... }:
{
  imports = [
    inputs.apple-silicon.nixosModules.apple-silicon-support
    ./hardware.nix # generated on the installer, see README
    ../../modules/base.nix
    ../../users/jonty
  ];

  # Peripheral firmware (Wi-Fi/BT/camera) is loaded at boot from the ESP's
  # vendorfw/firmware.cpio. Leave peripheralFirmwareDirectory unset.
  hardware.asahi.enable = true;

  # U-Boot cannot store EFI variables.
  boot.loader.systemd-boot.enable = true;
  boot.loader.systemd-boot.configurationLimit = 10;
  boot.loader.efi.canTouchEfiVariables = false;

  networking.hostName = "macbook";

  # Filled in by `just install`. Never change it afterwards.
  system.stateVersion = throw "system.stateVersion is set by: just install";
}
