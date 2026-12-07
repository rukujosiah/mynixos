{
  flake.nixosModules.mt5 = { config, pkgs, lib, ... }:
  let
    launcher = pkgs.writeShellApplication {
      name          = "mt5";
      runtimeInputs = [ pkgs.wineWow64Packages.stable pkgs.findutils ];
      text = ''
        export WINEPREFIX="''${XDG_DATA_HOME:-$HOME/.local/share}/mt5"
        export WINEDEBUG=-all
        # mt5 needs neither mono nor gecko, skip their install prompts
        export WINEDLLOVERRIDES="mscoree,mshtml="

        setup="${config.preferences.mt5InstallerPath}"
        if [ -z "$setup" ]; then
          setup="''${MT5_INSTALLER:-}"
        fi

        find_terminal() {
          find "$WINEPREFIX/drive_c" -maxdepth 3 -iname terminal64.exe -print -quit 2>/dev/null || true
        }

        # preservation pre-creates the (empty) prefix dir, so check for the registry instead
        if [ ! -f "$WINEPREFIX/system.reg" ]; then
          wineboot --init
        fi

        terminal="$(find_terminal)"

        if [ -z "$terminal" ]; then
          if [ -z "$setup" ] || [ ! -f "$setup" ]; then
            echo "mt5: not installed; set preferences.mt5InstallerPath or MT5_INSTALLER" >&2
            exit 1
          fi
          # the installer offers to launch the terminal itself, so don't start a second one
          wine "$setup" || true
          exit 0
        fi

        cd "$(dirname "$terminal")"
        exec wine "$terminal" "$@"
      '';
    };
  in {
    environment.systemPackages = [
      (pkgs.symlinkJoin {
        name  = "mt5";
        paths = [
          launcher
          (pkgs.makeDesktopItem {
            name        = "mt5";
            desktopName = "MetaTrader 5";
            exec        = lib.getExe launcher;
            categories  = [ "Office" "Finance" ];
          })
        ];
        meta.mainProgram = "mt5";
      })
    ];

    persistance.data.directories = [ ".local/share/mt5" ];
  };
}
