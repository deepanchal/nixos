{
  config,
  lib,
  pkgs,
  ...
}: let
  settings = (pkgs.formats.yaml {}).generate "go2rtc.yaml" {
    api = {
      listen = "127.0.0.1:1984";
      allow_paths = [
        "/"
        "/api/ws"
        "/api/webrtc"
        "/api/frame.jpeg"
      ];
    };
    rtsp.listen = "127.0.0.1:8554";
    ffmpeg.bin = lib.getExe pkgs.ffmpeg;
    streams.camera = "ffmpeg:device?video=HD USB Camera&video_size=1280x720&framerate=60.000240#video=h264#raw=-fps_mode passthrough -g 10";
  };
in {
  launchd.agents.go2rtc = {
    enable = true;
    config = {
      ProgramArguments = [(lib.getExe pkgs.go2rtc) "-config" "${settings}"];
      RunAtLoad = true;
      KeepAlive = true;
      ThrottleInterval = 30;
      StandardOutPath = "${config.home.homeDirectory}/Library/Logs/go2rtc.log";
      StandardErrorPath = "${config.home.homeDirectory}/Library/Logs/go2rtc.log";
    };
  };
}
