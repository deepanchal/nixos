{
  pkgs,
  lib,
  ...
}:
pkgs.stdenv.mkDerivation rec {
  pname = "grok-bot";
  version = "1.15.1";
  buildCommit = "09441e5c0e28313d0bb280cd4c7a2658e9d1916b";

  src = pkgs.fetchurl {
    url = "https://downloads.cursor.com/grokbot/stable/${buildCommit}/linux/x64/grok-bot_${version}_amd64.deb";
    hash = "sha256-tFzBNfhmYqe9VpAhNe1MFbMYOkgiaL0jUkzhJYYJ90A=";
  };

  nativeBuildInputs = with pkgs; [
    autoPatchelfHook
    dpkg
    makeShellWrapper
    (wrapGAppsHook3.override {makeWrapper = makeShellWrapper;})
  ];

  buildInputs = with pkgs; [
    alsa-lib
    at-spi2-core
    cairo
    cups
    dbus
    expat
    glib
    gtk3
    libgbm
    libx11
    libxcb
    libxcomposite
    libxdamage
    libxext
    libxfixes
    libxkbcommon
    libxrandr
    nspr
    nss
    pango
    stdenv.cc.cc.lib
    systemdLibs
  ];

  runtimeDependencies = with pkgs; [
    libayatana-appindicator
    libGL
    libnotify
    libpulseaudio
    libsecret
    pipewire
    vulkan-loader
  ];

  dontStrip = true;
  dontWrapGApps = true;

  installPhase = ''
    runHook preInstall

    mkdir -p $out/lib
    cp -r "opt/Grok Bot" $out/lib/grok-bot
    cp -r usr/share $out/share
    rm $out/lib/grok-bot/chrome-sandbox

    runHook postInstall
  '';

  preFixup = ''
    makeShellWrapper $out/lib/grok-bot/grok-bot $out/bin/grok-bot \
      "''${gappsWrapperArgs[@]}" \
      --suffix PATH : ${lib.makeBinPath [pkgs.xdg-utils]}
  '';

  meta = with lib; {
    homepage = "https://docs.grok.com/grok-bot/get-started";
    description = "Desktop app for running Grok Bot agents";
    license = licenses.unfree;
    sourceProvenance = [sourceTypes.binaryNativeCode];
    mainProgram = "grok-bot";
    platforms = ["x86_64-linux"];
  };
}
