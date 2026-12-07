{ inputs, ... }: {
  flake.nixosModules.git = { config, pkgs, ... }: {
    programs.git = {
      enable = true;
      config = {
        user.name  = config.preferences.git.userName;
        user.email = config.preferences.git.userEmail;
      };
    };

    environment.systemPackages = [
      (inputs.wrapper-modules.wrappers.nh.wrap {
        inherit pkgs;
        flake = config.preferences.git.nhFlakePath;
      })
    ];
  };
}
