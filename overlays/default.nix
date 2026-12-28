# This file defines overlays
{inputs, ...}: {
  # This one brings our custom packages from the 'pkgs' directory
  additions = final: _prev: import ../pkgs {pkgs = final;};

  # This one contains whatever you want to overlay
  # You can change versions, add patches, set compilation flags, anything really.
  # https://nixos.wiki/wiki/Overlays
  modifications = _final: prev: {
    # example = prev.example.overrideAttrs (oldAttrs: rec {
    # ...
    # });
    t3code =
      if prev.lib.versionOlder prev.t3code.version "0.1.16"
      then let
        pnpm =
          (prev.pnpm_12.override {
            version = "12.26.0";
            srcHash = "sha256-2tfLwn9otsByuIEozksOVV9f7jcPhIkVveMd6CfkQdc=";
            cargoHash = "sha256-VIwECY9es+86zTHN6nI+E8AakBn+1aB1+U0jbcV2H88=";
            patches = [];
            cargoPatches = [];
          }).overrideAttrs (oldAttrs: {
            buildInputs = oldAttrs.buildInputs ++ [prev.zstd];
          });
        t3code-unwrapped = (prev.t3code.unwrapped.override {pnpm_12 = pnpm;}).overrideAttrs (finalAttrs: _: {
          version = "0.1.16";
          src = prev.fetchFromGitHub {
            owner = "pingdotgg";
            repo = "t3code";
            tag = "v${finalAttrs.version}";
            hash = "sha256-g7iwYrCBnxcIZ/oOC7JmHyY3Z32dVq6R5j0+1MJtw8M=";
          };
          postPatch = "";
          pnpmDeps = prev.fetchPnpmDeps {
            inherit (finalAttrs) pname version src pnpmWorkspaces;
            inherit pnpm;
            fetcherVersion = 5;
            hash = "sha256-knQiHSpNtu9qI3Ac52SGrejLsU7AXlQuZpyKH/a18Yg=";
          };
        });
        t3code-resource-monitor = prev.t3code.resourceMonitor.overrideAttrs (finalAttrs: oldAttrs: {
          inherit (t3code-unwrapped) version src;
          nativeCheckInputs =
            (oldAttrs.nativeCheckInputs or [])
            ++ prev.lib.optionals prev.stdenv.hostPlatform.isDarwin [
              prev.ps
              (prev.runCommand "bsd-date" {} ''
                mkdir -p $out/bin
                ln -s ${prev.darwin.shell_cmds}/bin/date $out/bin/date
              '')
            ];
          sourceRoot = "${t3code-unwrapped.src.name}/native/resource-monitor";
          cargoDeps = prev.rustPlatform.fetchCargoVendor {
            inherit (finalAttrs) pname version src sourceRoot;
            hash = "sha256-QartZALjE2BxgfKcV3CJjtG6oSNE/Vcbz2ESx1UrRbk=";
          };
        });
      in
        prev.t3code.override {inherit t3code-unwrapped t3code-resource-monitor;}
      else prev.t3code;
    codex =
      if prev.lib.versionOlder prev.codex.version "0.178.0"
      then
        prev.codex.overrideAttrs (finalAttrs: _: {
          version = "0.178.0";
          buildCommit = "1009efd55b938f3e7c7e04d2ca19e4e54b2d389d";
          src = prev.fetchFromGitHub {
            owner = "openai";
            repo = "codex";
            rev = finalAttrs.buildCommit;
            hash = "sha256-ls/Hb3jtxm2XpWPpIh3cDmAgs0PDv65oMxF1vXmSkLQ=";
          };
          cargoHash = "sha256-X6rgy9ZvkJ4GN/eRWI27JNqSjzdhFUaQMR9JqZCuKIU=";
        })
      else prev.codex;
    lazygit =
      if prev.lib.versionOlder prev.lazygit.version "0.69.0"
      then
        prev.lazygit.overrideAttrs (finalAttrs: _: {
          version = "0.69.0";
          src = prev.fetchFromGitHub {
            owner = "jesseduffield";
            repo = "lazygit";
            tag = "v${finalAttrs.version}";
            hash = "sha256-/Q3rI0vrPCjG4s8tEGkwrOjGQ/816LqpPdVGRKhTEV8=";
          };
        })
      else prev.lazygit;
    swayfx-unwrapped = prev.swayfx-unwrapped.overrideAttrs (oldAttrs: {
      patches =
        oldAttrs.patches
        ++ [
          (prev.fetchpatch2 {
            name = "handle-libinput-config-scroll-circular.patch";
            url = "https://github.com/swaywm/sway/commit/1652c54b73f67df17b7b4ab0b0f7048204aa8104.patch?full_index=1";
            hash = "sha256-BZGG0e9vTwCNe1j5J0QUA7wKfqxSEz3w5OH8PgvIL+k=";
          })
        ];
    });
    tenere = prev.tenere.overrideAttrs (oldAttrs: {
      nativeBuildInputs = (oldAttrs.nativeBuildInputs or []) ++ [prev.pkg-config];
      buildInputs = (oldAttrs.buildInputs or []) ++ [prev.oniguruma];
      preBuild = (oldAttrs.preBuild or "") + "export LIBGIT2_NO_VENDOR=0\n";
      preCheck = (oldAttrs.preCheck or "") + "export LIBGIT2_NO_VENDOR=0\n";
    });
  };

  # When applied, the unstable nixpkgs set (declared in the flake inputs) will
  # be accessible through 'pkgs.unstable'
  unstable-packages = final: _prev: {
    unstable = import inputs.nixpkgs-unstable {
      inherit (final) system;
      config.allowUnfree = true;
    };
  };
}
