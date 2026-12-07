{ self, ... }: {
  imports = [
    # Baseline desktop stack.
    self.nixosModules.locale
    self.nixosModules.environment
    self.nixosModules.pipewire
    self.nixosModules.gtk
    self.nixosModules.zsh
    self.nixosModules.git
    self.nixosModules.niri
    self.nixosModules.alacritty
    self.nixosModules.fuzzel
    self.nixosModules.webapps

    # Optional features: uncomment only what this device needs.
    # self.nixosModules.capture
    # self.nixosModules.chromium
    # self.nixosModules.gimp
    # self.nixosModules.qutebrowser
    # self.nixosModules.yazi
    # self.nixosModules.neovim
    # self.nixosModules.mpv
    # self.nixosModules.telegram
    # self.nixosModules.vesktop
    # self.nixosModules.fastfetch
    # self.nixosModules.gaming
    # self.nixosModules.mt5
    # self.nixosModules.tailscale
    # self.nixosModules.samba
    # self.nixosModules.ssh
  ];
}
