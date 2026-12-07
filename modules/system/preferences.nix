{ lib, ... }: {
  flake.nixosModules.preferences = { config, ... }: {
    options.preferences = {
      user = {
        name = lib.mkOption {
          type        = lib.types.str;
          default     = "user";
          description = "Shared normal user name across hosts";
        };
        fullName = lib.mkOption {
          type        = lib.types.str;
          default     = "User";
          description = "Full name used for Git and desktop defaults";
        };
        email = lib.mkOption {
          type        = lib.types.str;
          default     = "user@example.com";
          description = "Email used for Git and desktop defaults";
        };
        hashedPasswordFile = lib.mkOption {
          type        = lib.types.nullOr lib.types.path;
          default     = null;
          description = "Optional host-specific password hash file";
        };
      };

      locale = {
        timeZone = lib.mkOption {
          type        = lib.types.str;
          default     = "UTC";
          description = "System time zone";
        };
        defaultLocale = lib.mkOption {
          type        = lib.types.str;
          default     = "en_US.UTF-8";
          description = "Default system locale";
        };
        extraLocale = lib.mkOption {
          type        = lib.types.nullOr lib.types.str;
          default     = null;
          description = "Optional locale for LC_* categories";
        };
      };

      git = {
        userName = lib.mkOption {
          type        = lib.types.str;
          default     = config.preferences.user.name;
          description = "Git user name; defaults to preferences.user.name";
        };
        userEmail = lib.mkOption {
          type        = lib.types.str;
          default     = config.preferences.user.email;
          description = "Git user email; defaults to preferences.user.email";
        };
        nhFlakePath = lib.mkOption {
          type        = lib.types.str;
          default     = "$HOME/mynixos";
          description = "Flake path used by the nh wrapper";
        };
      };

      storage = {
        gamesUuid = lib.mkOption {
          type        = lib.types.nullOr lib.types.str;
          default     = null;
          description = "Optional UUID for the /games filesystem";
        };
      };

      webapps = {
        homeUrl = lib.mkOption {
          type        = lib.types.str;
          default     = "http://localhost";
          description = "Base URL for relative webapp entries";
        };
        items = lib.mkOption {
          type = lib.types.listOf (lib.types.submodule {
            options = {
              key = lib.mkOption {
                type = lib.types.str;
              };
              description = lib.mkOption {
                type = lib.types.str;
              };
              url = lib.mkOption {
                type    = lib.types.nullOr lib.types.str;
                default = null;
              };
              command = lib.mkOption {
                type    = lib.types.nullOr lib.types.str;
                default = null;
              };
            };
          });
          default     = [ ];
          description = "Webapp/homelab launcher entries; each needs url or command";
        };
      };

      mt5InstallerPath = lib.mkOption {
        type        = lib.types.str;
        default     = "";
        description = "Optional default MT5 installer path; MT5_INSTALLER overrides";
      };
    };
  };
}
