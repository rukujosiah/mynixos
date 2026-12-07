{ ... }: {
  flake.nixosModules.users = { config, lib, ... }:
  let
    user = config.preferences.user;
  in {
    users.users.${user.name} = {
      isNormalUser = true;
      extraGroups  = [ "wheel" ];
    } // lib.optionalAttrs (user.hashedPasswordFile != null) {
      hashedPasswordFile = user.hashedPasswordFile;
    };
  };
}
