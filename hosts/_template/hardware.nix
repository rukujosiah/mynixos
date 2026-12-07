{ lib, modulesPath, ... }: {
  imports = [
    (modulesPath + "/installer/scan/not-detected.nix")
  ];

  boot.initrd.availableKernelModules = [
    "nvme"
    "xhci_pci"
    "ahci"
    "usb_storage"
    "sd_mod"
  ];

  # CHANGEME: uncomment the module for this CPU vendor.
  # boot.kernelModules = [ "kvm-amd" ];
  # boot.kernelModules = [ "kvm-intel" ];

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";

  hardware.enableRedistributableFirmware = true;

  # CHANGEME: enable the matching CPU microcode update.
  # hardware.cpu.amd.updateMicrocode   = lib.mkDefault true;
  # hardware.cpu.intel.updateMicrocode = lib.mkDefault true;
}
