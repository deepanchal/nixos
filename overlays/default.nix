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
      if prev.lib.versionOlder prev.t3code.version "0.1.13"
      then let
        t3code-unwrapped = prev.t3code.unwrapped.overrideAttrs (finalAttrs: _: {
          version = "0.1.13";
          src = prev.fetchFromGitHub {
            owner = "pingdotgg";
            repo = "t3code";
            tag = "v${finalAttrs.version}";
            hash = "sha256-Frk9YQmkR5MrIo0+eMmYqFkit/Y2tf3JkOXy1c6srbs=";
          };
          pnpmDeps = prev.fetchPnpmDeps {
            inherit (finalAttrs) pname version src pnpmWorkspaces;
            pnpm = prev.pnpm_12;
            fetcherVersion = 5;
            hash = "sha256-5ncmrXOIU3sxrB6XaauC/6PPL4YyHaUO62ST1y1O2B8=";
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
    atuin = prev.atuin.overrideAttrs (oldAttrs: {
      checkFlags =
        oldAttrs.checkFlags
        ++ prev.lib.optionals prev.stdenv.hostPlatform.isDarwin [
          "--skip=a_diverged_copy_resumes_only_as_chosen::agent_4_Agent__Pi"
          "--skip=a_session_gone_on_with_elsewhere_catches_up_where_it_came_from::agent_3_Agent__Pi"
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
