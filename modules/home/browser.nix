# Browsers, all from nixpkgs (built by Hydra, so they download from the cache).
{ pkgs, ... }:
let
  # Installed by Firefox itself from addons.mozilla.org on start, and kept installed.
  addon = slug: {
    install_url = "https://addons.mozilla.org/firefox/downloads/latest/${slug}/latest.xpi";
    installation_mode = "force_installed";
  };
  folklore = "{0cf9e2d3-58f4-444b-898d-fec4139f8a8f}";
in
{
  programs.firefox = {
    enable = true; # plain firefox: free source build (firefox-bin is unfree and not cached)

    policies.ExtensionSettings = {
      ${folklore} = addon "folklore-theme";
      "uBlock0@raymondhill.net" = addon "ublock-origin";
      "sponsorBlocker@ajay.app" = addon "sponsorblock";
      "newtaboverride@agenedia.com" = addon "new-tab-override";
    };

    profiles.default.settings = {
      "extensions.activeThemeID" = folklore; # installing a theme doesn't switch to it
    };
  };

  home.packages = [ pkgs.ladybird ];
}
