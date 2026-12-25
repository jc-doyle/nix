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

    profiles.default = {
      search = {
        force = true;
        default = "ddg";
        privateDefault = "ddg";
      };

      settings = {
        "extensions.activeThemeID" = folklore; # installing a theme doesn't switch to it

        "sidebar.revamp" = true;
        "sidebar.verticalTabs" = true;

        "browser.download.folderList" = 2; # 2 = custom dir
        "browser.download.dir" = "${config.home.homeDirectory}/downloads";
        "browser.download.useDownloadDir" = true;

        # niri has prefer-no-csd; stop Firefox drawing its own titlebar/close button.
        "browser.tabs.inTitlebar" = 0;
      };
    };

    policies.ExtensionSettings = {
      ${folklore} = addon "folklore-theme";
      "uBlock0@raymondhill.net" = addon "ublock-origin";
      "sponsorBlocker@ajay.app" = addon "sponsorblock";
      "newtaboverride@agenedia.com" = addon "new-tab-override";
    };
  };

  home.packages = with pkgs; [
    ungoogled-chromium
  ];
}
