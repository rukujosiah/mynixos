{ self, inputs, ... }: {
  flake.nixosModules.webapps = { config, lib, pkgs, ... }:
  let
    cfg = config.preferences.webapps;

    chromium = lib.getExe pkgs.ungoogled-chromium;
    noctalia = lib.getExe self.packages.${pkgs.stdenv.hostPlatform.system}.myNoctalia;

    resolveUrl = url:
      if lib.hasPrefix "http://" url || lib.hasPrefix "https://" url then url
      else "${cfg.homeUrl}${url}";

    itemCommand = item:
      if item.command != null then item.command
      else "${chromium} --app=${if item.url == null then "" else resolveUrl item.url}";

    menu = map (item: {
      key  = item.key;
      desc = item.description;
      cmd  = itemCommand item;
    }) cfg.items ++ [
      {
        key  = "b";
        desc = "Bluetooth";
        cmd  = "${noctalia} ipc call bluetooth togglePanel";
      }
    ];

    webappsPackage = inputs.wrapper-modules.wrappers.wlr-which-key.wrap {
      inherit pkgs;
      settings = {
        font          = "JetBrainsMono Nerd Font 12";
        background    = self.theme.base00;
        color         = self.theme.base06;
        border        = self.theme.base0F;
        separator     = " → ";
        border_width  = 2;
        corner_r      = 8;
        padding       = 15;
        anchor        = "bottom-right";
        margin_right  = 5;
        margin_bottom = 5;
        menu          = menu;
      };
    };
  in {
    assertions = [
      {
        assertion = lib.all (item: item.url != null || item.command != null) cfg.items;
        message   = "Each preferences.webapps.items entry needs either url or command.";
      }
    ];

    environment.systemPackages = [
      (pkgs.writeShellScriptBin "myWebapps" ''
        exec ${lib.getExe webappsPackage} "$@"
      '')
    ];
  };
}
