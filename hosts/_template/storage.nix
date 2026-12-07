{ config, lib, ... }: {
  # Optional secondary filesystem. Set preferences.storage.gamesUuid in
  # configuration.nix, then uncomment this block.
  #
  # fileSystems = lib.mkIf (config.preferences.storage.gamesUuid != null) {
  #   "/games" = {
  #     device  = "/dev/disk/by-uuid/${config.preferences.storage.gamesUuid}";
  #     fsType  = "ext4";
  #     options = [ "nofail" "x-systemd.device-timeout=5" ];
  #   };
  # };
}
