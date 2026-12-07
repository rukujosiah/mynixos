{ self, inputs, ... }:
let
  # CHANGEME: unique host/config name, for example "laptop".
  hostName = "CHANGEME";

  # CHANGEME: network hostname; this may match hostName.
  networkHostName = "CHANGEME";

  mkHost = import ../../lib/mkHost.nix { inherit self inputs; };
in {
  # The flake output name follows hostName.
  flake.nixosConfigurations.${hostName} = mkHost {
    inherit hostName networkHostName;
    modules = [
      inputs.disko.nixosModules.disko
      inputs.preservation.nixosModules.default
      self.nixosModules.preferences
      self.nixosModules.users
      self.nixosModules.persistance
      self.nixosModules.impermanence
      ./hardware.nix
      ./disko.nix
      ./storage.nix
      ./configuration.nix
      ./features.nix
    ];
  };
}
