# Declarative secrets via sops-nix.
#
# Edit secrets with your personal age key:
#   SOPS_AGE_KEY_FILE=~/.secrets/.age/deep.key sops secrets/secrets.yaml
#
# Each secret is placed as a symlink at the path below, pointing into the
# tmpfs-backed /run/secrets.d, with the real decrypted file owned by deep:users
# mode 0600. The home dirs are impermanence-persisted at directory granularity,
# so the real key never lands in /persist — only the symlink does.
{
  config,
  lib,
  pkgs,
  ...
}: let
  user = "deep";
  home = config.users.users.${user}.home;
  homeSecret = path: {
    path = "${home}/${path}";
    owner = user;
    group =
      if pkgs.stdenv.hostPlatform.isDarwin
      then "staff"
      else "users";
    mode = "0600";
  };
in {
  environment.systemPackages = [
    pkgs.sops
    pkgs.age
  ];

  sops = {
    defaultSopsFile = ../../../secrets/secrets.yaml;
    defaultSopsFormat = "yaml";

    age.sshKeyPaths = [];
    gnupg.sshKeyPaths = [];
    age.keyFile = lib.mkDefault "/var/lib/sops-nix/key.txt";

    secrets = {
      ssh_id_ed25519 = homeSecret ".ssh/id_ed25519";
      aws_credentials = homeSecret ".aws/credentials";
      aws_config = homeSecret ".aws/config";
      age_deep = homeSecret ".secrets/.age/deep.key";

      # Armored GPG secret key; imported into the keyring by the
      # gpg-import-key user service (home/features/terminal/programs).
      gpg_private = homeSecret ".secrets/gpg-private.asc";

      # Also deploy default age identity to the standard sops location so the
      # `sops` CLI finds it automatically (no SOPS_AGE_KEY_FILE needed)
      sops_age_keys =
        (homeSecret ".config/sops/age/keys.txt")
        // {
          key = "age_deep";
        };
    };
  };
}
