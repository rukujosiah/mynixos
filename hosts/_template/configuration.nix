{ config, pkgs, lib, self, networkHostName, ... }:
let
  user = config.preferences.user.name;
  niri = lib.getExe self.packages.${pkgs.stdenv.hostPlatform.system}.myNiri;
in {
  # CHANGEME: uncomment if this device needs a newer kernel.
  # boot.kernelPackages = pkgs.linuxPackages_latest;

  boot.loader.systemd-boot.enable      = true;
  boot.loader.efi.canTouchEfiVariables = true;

  # CHANGEME: set real values for this device, or override them locally.
  preferences.user.name      = "CHANGEME";
  preferences.user.fullName  = "CHANGEME";
  preferences.user.email     = "CHANGEME@example.com";
  # preferences.user.hashedPasswordFile = "/persistent/passwd";

  # CHANGEME: adjust the locale for this device if needed.
  # preferences.locale.timeZone      = "UTC";
  # preferences.locale.defaultLocale = "en_US.UTF-8";

  networking.hostName              = networkHostName;
  networking.networkmanager.enable = true;

  services.greetd = {
    enable = true;
    settings = {
      default_session.command =
        "${pkgs.tuigreet}/bin/tuigreet --time --remember --cmd ${niri}";
      initial_session = {
        command = niri;
        inherit user;
      };
    };
  };

  security.polkit.enable = true;
  services.dbus.enable   = true;

  xdg.portal = {
    enable       = true;
    extraPortals = [ pkgs.xdg-desktop-portal-gtk ];
    config.common.default = [ "gtk" ];
  };

  hardware.graphics.enable       = true;
  hardware.bluetooth.enable      = true;
  hardware.bluetooth.powerOnBoot = true;

  persistance.system.directories = [
    "/var/lib/bluetooth"
    "/var/lib/NetworkManager"
  ];

  users.users.${user}.extraGroups = [ "networkmanager" "video" "audio" ];

  fonts.packages = with pkgs; [
    nerd-fonts.jetbrains-mono
    ubuntu-sans cm_unicode corefonts unifont
    noto-fonts-cjk-sans
  ];
  fonts.fontconfig.defaultFonts = {
    serif     = [ "Ubuntu Sans" ];
    sansSerif = [ "Ubuntu Sans" ];
    monospace = [ "JetBrainsMono Nerd Font" ];
  };

  environment.systemPackages = with pkgs; [
    xwayland-satellite
    nautilus
    pavucontrol
  ];

  # CHANGEME: use the value for the release you are installing.
  system.stateVersion = "24.11";
}
