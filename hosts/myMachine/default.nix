{ self, inputs, ... }:
let
  hostName = "myMachine";
  networkHostName = "myMachine";
  mkHost = import ../../lib/mkHost.nix { inherit self inputs; };
in {
  flake.nixosConfigurations.myMachine = mkHost {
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
