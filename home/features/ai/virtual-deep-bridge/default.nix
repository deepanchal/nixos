{
  config,
  pkgs,
  ...
}: let
  home = config.home.homeDirectory;

  bridge = pkgs.writeShellApplication {
    name = "virtual-deep-bridge";
    runtimeInputs = [pkgs.python3 pkgs.nodejs];
    text = ''
      export PATH="$PATH:${home}/.nix-profile/bin:/etc/profiles/per-user/${config.home.username}/bin:/run/current-system/sw/bin:/opt/homebrew/bin"
      umask 077
      exec python3 ${./bridge.py}
    '';
  };
in {
  launchd.agents.virtual-deep-bridge = {
    enable = true;
    config = {
      ProgramArguments = ["${bridge}/bin/virtual-deep-bridge"];
      WorkingDirectory = home;
      RunAtLoad = true;
      KeepAlive = true;
      ThrottleInterval = 30;
      StandardOutPath = "/tmp/virtual-deep-bridge.log";
      StandardErrorPath = "/tmp/virtual-deep-bridge.log";
    };
  };
}
