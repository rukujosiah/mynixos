{ config, lib, ... }:
let
  cfg = config.preferences.storage;
in {
  fileSystems = lib.mkIf (cfg.gamesUuid != null) {
    "/games" = {
      device  = "/dev/disk/by-uuid/${cfg.gamesUuid}";
      fsType  = "ext4";
      options = [ "nofail" "x-systemd.device-timeout=5" ];
    };
  };
}
