{
  config,
  lib,
  pkgs,
  ...
}: let
  cameraSource = "ffmpeg:device?video=HD USB Camera&video_size=1280x720&framerate=60.000240#video=h264";
  defaultRaw = "-fps_mode passthrough -g 10";
  stateDir = "${config.xdg.stateHome}/camera";

  www = pkgs.runCommand "camera-www" {} ''
    mkdir $out
    cp ${./index.html} $out/index.html
    cp ${pkgs.go2rtc.src}/www/{video-stream,video-rtc}.js $out/
  '';

  baseConfig = (pkgs.formats.yaml {}).generate "go2rtc.yaml" {
    api = {
      listen = "127.0.0.1:1984";
      allow_paths = [
        "/api/ws"
        "/api/webrtc"
        "/api/frame.jpeg"
      ];
    };
    rtsp.listen = "127.0.0.1:8554";
    ffmpeg.bin = lib.getExe pkgs.ffmpeg;
    streams.camera = "${cameraSource}#raw=${defaultRaw}";
  };

  uvcctl = pkgs.runCommandCC "uvcctl" {} ''
    mkdir -p $out/bin
    cc -Wall -Wextra -Werror -O2 -o $out/bin/uvcctl ${./uvcctl.c} -framework IOKit -framework CoreFoundation
  '';

  camctl = pkgs.writeShellApplication {
    name = "camctl";
    runtimeInputs = [pkgs.curl pkgs.gawk];
    text = ''
      state_dir="${stateDir}"
      camera_source="${cameraSource}"
      default_raw="${defaultRaw}"
      uvcctl() { ${uvcctl}/bin/uvcctl 32e4:9230 1:2 "$@"; }
      ${builtins.readFile ./camctl.sh}
    '';
  };
  control = pkgs.writers.writePython3 "camera-control" {flakeIgnore = ["E501"];} (builtins.readFile ./control.py);
in {
  home.packages = [camctl];

  launchd.agents.go2rtc = {
    enable = true;
    config = {
      ProgramArguments = [(lib.getExe pkgs.go2rtc) "-config" "${baseConfig}" "-config" "${stateDir}/stream.yaml"];
      RunAtLoad = true;
      KeepAlive = true;
      ThrottleInterval = 30;
      StandardOutPath = "${config.home.homeDirectory}/Library/Logs/go2rtc.log";
      StandardErrorPath = "${config.home.homeDirectory}/Library/Logs/go2rtc.log";
    };
  };

  launchd.agents.camera-control-server = {
    enable = true;
    config = {
      ProgramArguments = ["${control}" (lib.getExe camctl) "${www}"];
      RunAtLoad = true;
      KeepAlive = true;
      ThrottleInterval = 30;
      StandardErrorPath = "${config.home.homeDirectory}/Library/Logs/camera-control.log";
    };
  };

  launchd.agents.camera-controls = {
    enable = true;
    config = {
      ProgramArguments = [(lib.getExe camctl) "apply"];
      RunAtLoad = true;
      StandardErrorPath = "${config.home.homeDirectory}/Library/Logs/camera-controls.log";
    };
  };
}
