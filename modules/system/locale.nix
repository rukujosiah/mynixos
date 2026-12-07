{ ... }: {
  flake.nixosModules.locale = { config, lib, ... }:
  let
    cfg = config.preferences.locale;
  in {
    i18n = {
      defaultLocale = cfg.defaultLocale;
      supportedLocales = lib.unique (
        [ "${cfg.defaultLocale}/UTF-8" ]
        ++ lib.optional (cfg.extraLocale != null) "${cfg.extraLocale}/UTF-8"
      );
      extraLocaleSettings = lib.optionalAttrs (cfg.extraLocale != null) {
        LC_ADDRESS        = cfg.extraLocale;
        LC_IDENTIFICATION = cfg.extraLocale;
        LC_MEASUREMENT    = cfg.extraLocale;
        LC_MONETARY       = cfg.extraLocale;
        LC_NAME           = cfg.extraLocale;
        LC_NUMERIC        = cfg.extraLocale;
        LC_PAPER          = cfg.extraLocale;
        LC_TELEPHONE      = cfg.extraLocale;
        LC_TIME           = cfg.extraLocale;
      };
    };

    time.timeZone = cfg.timeZone;
  };
}
