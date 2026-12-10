{ config, pkgs, ... }:
let
  addon = slug: {
    install_url = "https://addons.mozilla.org/firefox/downloads/latest/${slug}/latest.xpi";
    installation_mode = "force_installed";
  };
  folklore = "{0cf9e2d3-58f4-444b-898d-fec4139f8a8f}";
in
{
  programs.firefox = {
    enable = true;

    policies.ExtensionSettings = {
      ${folklore} = addon "folklore-theme";
      "uBlock0@raymondhill.net" = addon "ublock-origin";
      "sponsorBlocker@ajay.app" = addon "sponsorblock";
      "newtaboverride@agenedia.com" = addon "new-tab-override";
    };

    profiles.default.settings = {
      "extensions.activeThemeID" = folklore; # installing a theme doesn't switch to it

      "sidebar.revamp" = true;
      "sidebar.verticalTabs" = true;

      "browser.download.folderList" = 2; # 2 = custom dir
      "browser.download.dir" = "${config.home.homeDirectory}/downloads";
      "browser.download.useDownloadDir" = true;
    };
  };

  home.packages = with pkgs; [
    ungoogled-chromium
    ladybird
  ];
}
