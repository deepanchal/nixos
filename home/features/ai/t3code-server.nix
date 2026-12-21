{
  config,
  lib,
  pkgs,
  ...
}: let
  darwinSwitch = pkgs.writeShellApplication {
    name = "darwin-switch";
    text = ''
      label=org.nix-community.darwin-switch
      plist=/private/var/tmp/$label.plist
      log=/private/var/log/darwin-switch.log
      flake=''${1:-${config.home.homeDirectory}/projects/nixos}
      host=$(/usr/sbin/scutil --get LocalHostName)

      system=$(nix build --no-link --print-out-paths "$flake#darwinConfigurations.$host.system")
      nix_env=$(command -v nix-env)

      sudo /bin/launchctl bootout "system/$label" 2>/dev/null || true
      sudo /bin/rm -f "$log"
      sudo /usr/bin/tee "$plist" >/dev/null <<EOF
      <?xml version="1.0" encoding="UTF-8"?>
      <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
      <plist version="1.0"><dict>
        <key>Label</key><string>$label</string>
        <key>ProgramArguments</key><array>
          <string>/bin/sh</string><string>-c</string>
          <string>$nix_env -p /nix/var/nix/profiles/system --set $system &amp;&amp; exec $system/activate</string>
        </array>
        <key>RunAtLoad</key><true/>
        <key>StandardOutPath</key><string>$log</string>
        <key>StandardErrorPath</key><string>$log</string>
      </dict></plist>
      EOF
      sudo /bin/launchctl bootstrap system "$plist"
      echo "darwin-switch: activating $system in launchd job system/$label (log: $log)"

      exitCode() {
        sudo /bin/launchctl print "system/$label" | sed -n 's/^[[:space:]]*last exit code = //p'
      }
      until [[ -e $log ]]; do sleep 0.2; done
      tail -n +1 -f "$log" &
      tailPid=$!
      until code=$(exitCode) && [[ -n $code && $code != "(never exited)" ]]; do sleep 1; done
      sleep 0.5
      kill "$tailPid"
      sudo /bin/launchctl bootout "system/$label"
      sudo /bin/rm -f "$plist"
      if [[ $code != 0 ]]; then
        echo "darwin-switch: activation failed with exit code $code, see $log" >&2
        exit 1
      fi
    '';
  };
in {
  imports = [./t3code.nix];

  home.packages = [darwinSwitch];

  launchd.agents.t3code = {
    enable = true;
    config = {
      ProgramArguments = [
        "${pkgs.fish}/bin/fish"
        "--login"
        "--command"
        "${config.keychainAgent.attachFish}; exec ${lib.getExe' config.t3code.package "t3"} serve --host 127.0.0.1 --tailscale-serve"
      ];
      WorkingDirectory = "${config.home.homeDirectory}/projects";
      RunAtLoad = true;
      KeepAlive = true;
      ThrottleInterval = 30;
      StandardOutPath = "/dev/null";
      StandardErrorPath = "/dev/null";
    };
  };
}
