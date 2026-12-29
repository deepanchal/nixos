{
  config,
  pkgs,
  ...
}: {
  imports = [
    ./global
    ./features/ai
    ./features/ai/mcp-hub.nix
    ./features/ai/t3code-server.nix
    ./features/ai/virtual-deep-bridge
    ./features/ai/whatsapp-bridge.nix
    ./features/camera
    ./features/sync
    ./features/desktop/theme/catppuccin.nix
    ./features/editors/nvim
    ./features/editors/vscode
    ./features/editors/zed
    ./features/terminal/emulators/alacritty
    ./features/terminal/emulators/ghostty
    ./features/terminal/programs
    ./features/terminal/programs/unlock-keys.nix
    ./features/terminal/shell
  ];

  programs.nh = {
    enable = true;
    flake = "${config.home.homeDirectory}/projects/nixos";
  };

  services.gpg-agent = {
    enable = true;
    pinentry.package = pkgs.pinentry_mac;
    defaultCacheTtl = 86400;
    maxCacheTtl = 604800;
  };

  services.colima = {
    enable = true;
    profiles.default = {
      isActive = true;
      isService = true;
      settings = {
        runtime = "docker";
        arch = "aarch64";
        vmType = "vz";
        cpu = 4;
        memory = 6;
        disk = 100;
        mounts = [];
        network = {
          mode = "shared";
          dnsHosts."host.docker.internal" = "host.lima.internal";
        };
      };
    };
  };

  home.file.".docker/cli-plugins/docker-compose".source = "${pkgs.docker-compose}/libexec/docker/cli-plugins/docker-compose";
  home.file.".docker/cli-plugins/docker-buildx".source = "${pkgs.docker-buildx}/libexec/docker/cli-plugins/docker-buildx";

  home.file.keybase.source = config.lib.file.mkOutOfStoreSymlink "/Volumes/Keybase (deep)";

  home.packages = [
    pkgs.jetbrains-mono
    pkgs.nerd-fonts.symbols-only
    pkgs.nerd-fonts.jetbrains-mono

    pkgs.csvlens
    pkgs.jless
    pkgs.entr
    pkgs.httpie
    pkgs.kubectl
    pkgs.docker-client
    pkgs.bitwarden-cli
    pkgs.namespace-cli
    pkgs.mender-cli

    pkgs.aria2
    pkgs.ffmpeg
    pkgs.imagemagick
    pkgs.rsync

    pkgs.mpv
    pkgs.scrcpy
  ];
}
