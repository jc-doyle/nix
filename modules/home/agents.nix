# pi, only ever run inside agent-sandbox.nix (bubblewrap). The unsandboxed binary is not installed.
{
  inputs,
  config,
  pkgs,
  lib,
  ...
}:
let
  sandbox = import inputs.agent-sandbox { inherit pkgs; };
  lsp = import ../../lib/lsp.nix pkgs;

  agentDir = "${config.xdg.configHome}/pi/agent";
  # must exist at launch, or the sandbox refuses to start
  caches = with config.xdg; [
    "${cacheHome}/npm"
    "${cacheHome}/uv"
    "${cacheHome}/go-build"
    "${dataHome}/cargo"
    "${dataHome}/go"
  ];

  pi = sandbox.mkSandbox {
    pkg = pkgs.pi-coding-agent;
    binName = "pi";
    outName = "pi";
    allowedPackages = sandbox.commonTools ++ import ../../lib/toolchains.nix pkgs ++ lsp.agentPackages;
    rwDirs = [ agentDir ] ++ caches;
    rwFiles = [ "${config.home.homeDirectory}/nix/configs/pi/agent/settings.json" ];
    roFiles = [ "/etc/nix/nix.conf" ];
    # agent runs `nix develop` for a project's own toolchain; needs the daemon socket
    allowNix = true;
    allowUnixSockets = true;
    env = with config.xdg; {
      COLORTERM = "$COLORTERM";
      LANG = "$LANG";
      LOCALE_ARCHIVE = "$LOCALE_ARCHIVE";
      PI_CODING_AGENT_DIR = agentDir;
      PI_LSP_SERVERS = "${lsp.json}";
      NPM_CONFIG_CACHE = "${cacheHome}/npm";
      CARGO_HOME = "${dataHome}/cargo";
      GOPATH = "${dataHome}/go";
    };
  };
in
{
  home.packages = [ pi ];

  home.activation.piSandboxDirs = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run mkdir -p ${lib.escapeShellArgs caches}
  '';

  # store copies, so the agent cannot edit its own extensions (safety-gate) or skills;
  # settings.json stays a live link because pi saves model changes to it
  xdg.configFile = {
    "pi/agent/settings.json".source =
      config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/nix/configs/pi/agent/settings.json";
    "pi/agent/themes".source = ../../configs/pi/agent/themes;
    "pi/agent/skills".source = ../../configs/pi/agent/skills;
    "pi/agent/extensions".source = ../../configs/pi/agent/extensions;
  };
}
