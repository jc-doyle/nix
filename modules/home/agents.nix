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

  home = config.home.homeDirectory;
  repo = "${home}/nix";
  agentDir = "${config.xdg.configHome}/pi/agent";
  workspaceSecretFiles = [
    ".env"
    ".env.local"
    ".env.development"
    ".env.development.local"
    ".env.test"
    ".env.test.local"
    ".env.production"
    ".env.production.local"
    ".dev.vars"
    ".dev.vars.local"
    "credentials"
    "secrets.json"
    "secrets.yaml"
    "secrets.yml"
    "secrets.toml"
  ];
  workspaceSecretDirs = [
    ".secrets"
    "secrets"
    ".ssh"
    ".gnupg"
    ".aws"
    ".kube"
  ];

  # must exist at launch, or the sandbox refuses to start
  caches = with config.xdg; [
    "${cacheHome}/npm"
    "${cacheHome}/uv"
    "${cacheHome}/go-build"
    "${cacheHome}/librarian" # repo_checkout clones
    "${cacheHome}/nix" # flake registry and tarballs
    "${dataHome}/cargo"
    "${dataHome}/go"
    "${dataHome}/nix" # nix profiles
    "${dataHome}/rtk" # token-savings history and full-output recall
  ];

  # Read the key on the host; the sandbox proxy injects it. No outer quotes:
  # agent-sandbox JSON-encodes and evals this value.
  providerKey = "\${OPENCODE_API_KEY:-$(PROVIDER=opencode-go ${pkgs.jq}/bin/jq -r '.[env.PROVIDER].key' ${agentDir}/auth.json 2>/dev/null)}";

  # Outbound HTTP(S); the nix daemon bypasses the proxy, so builds are not limited.
  allowedDomains = {
    "opencode.ai" = "*"; # the provider
    "pi.dev" = "*"; # catalog, share, changelog
    "github.com" = "*";
    "api.github.com" = "*";
    "raw.githubusercontent.com" = [
      "GET"
      "HEAD"
    ];
    "objects.githubusercontent.com" = [
      "GET"
      "HEAD"
    ];
    "codeload.github.com" = [
      "GET"
      "HEAD"
    ];
    "gitlab.com" = "*";
    "bitbucket.org" = "*";
    "registry.npmjs.org" = [
      "GET"
      "HEAD"
    ];
    "pypi.org" = [
      "GET"
      "HEAD"
    ];
    "files.pythonhosted.org" = [
      "GET"
      "HEAD"
    ];
    "crates.io" = "*";
    "static.crates.io" = [
      "GET"
      "HEAD"
    ];
    "index.crates.io" = [
      "GET"
      "HEAD"
    ];
    "proxy.golang.org" = [
      "GET"
      "HEAD"
    ];
    "sum.golang.org" = [
      "GET"
      "HEAD"
    ];
    "cache.nixos.org" = "*";
    "channels.nixos.org" = [
      "GET"
      "HEAD"
    ];
    "releases.nixos.org" = [
      "GET"
      "HEAD"
    ];
    "grep.app" = [
      "GET"
      "HEAD"
    ]; # grep-app skill
  };

  pi = sandbox.mkSandbox {
    pkg = pkgs.pi-coding-agent;
    binName = "pi";
    outName = "pi";
    allowedPackages =
      sandbox.commonTools ++ import ../../lib/toolchains.nix pkgs ++ lsp.agentPackages ++ [ pkgs.rtk ];
    rwDirs = [ agentDir ] ++ caches;
    rwFiles = [ "${repo}/configs/pi/agent/settings.json" ];
    roFiles = [
      "/etc/nix/nix.conf"
      "${config.xdg.configHome}/git/config" # commit identity
    ];
    maskedDirs = map (name: "$PWD/${name}") workspaceSecretDirs;
    maskedFiles = [ "${agentDir}/auth.json" ] ++ map (name: "$PWD/${name}") workspaceSecretFiles;
    # agent runs `nix develop` for a project's own toolchain; needs the daemon socket
    allowNix = true;
    allowUnixSockets = true;
    inherit allowedDomains;
    injectedCredentials.OPENCODE_API_KEY = {
      secret = providerKey;
      placeholder = "sk-opencode-go-sandbox";
      # pi uses Bearer for openai-compatible APIs and x-api-key for anthropic
      hosts."opencode.ai" = [
        { scheme = "bearer"; }
        {
          scheme = "header";
          header = "x-api-key";
        }
      ];
    };
    env = with config.xdg; {
      COLORTERM = "$COLORTERM";
      LANG = "$LANG";
      LOCALE_ARCHIVE = "$LOCALE_ARCHIVE";
      PI_CODING_AGENT_DIR = agentDir;
      PI_LSP_SERVERS = "${lsp.json}";
      LIBRARIAN_CACHE = "${cacheHome}/librarian";
      NPM_CONFIG_CACHE = "${cacheHome}/npm";
      CARGO_HOME = "${dataHome}/cargo";
      GOPATH = "${dataHome}/go";
    };
  };
in
{
  home.packages = [ pi ];

  home.activation.piSandboxDirs = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run mkdir -p ${lib.escapeShellArgs ([ "${agentDir}/sessions" ] ++ caches)}
  '';

  # Store copies prevent editing; the gate blocks replacing them. settings.json
  # stays a live link because pi saves model changes to it.
  xdg.configFile = {
    "pi/agent/settings.json".source =
      config.lib.file.mkOutOfStoreSymlink "${repo}/configs/pi/agent/settings.json";
    "pi/agent/themes".source = ../../configs/pi/agent/themes;
    "pi/agent/skills".source = ../../configs/pi/agent/skills;
    "pi/agent/extensions".source = ../../configs/pi/agent/extensions;
  };
}
