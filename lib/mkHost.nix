{ self, inputs }:
{ hostName, networkHostName ? hostName, modules ? [ ] }:
inputs.nixpkgs.lib.nixosSystem {
  specialArgs = { inherit self inputs hostName networkHostName; };

  modules = [
    { networking.hostName = networkHostName; }
  ] ++ modules;
}
