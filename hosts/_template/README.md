# New host template

Copy this directory to a new host name:

```sh
cp -r hosts/_template hosts/<name>
```

Then complete the checklist:

1. Edit `hosts/<name>/default.nix` and set `hostName` and `networkHostName`.
2. Add `./<name>` to the `imports` list in `hosts/default.nix`.
3. Generate `hosts/<name>/hardware.nix` for the target hardware, without
   filesystem entries (disko owns those):

   ```sh
   sudo nixos-generate-config --no-filesystems --show-hardware-config > hosts/<name>/hardware.nix
   ```

4. In `hosts/<name>/disko.nix`, replace `/dev/CHANGEME` with the target disk and review the partition layout.
5. In `hosts/<name>/configuration.nix`, set the user name, optional Git full name/email,
   keyboard layout, time zone, password source, and `system.stateVersion`.
6. Enable the optional features this device needs in `hosts/<name>/features.nix`.
7. If needed, enable the optional secondary filesystem in `hosts/<name>/storage.nix`.
8. Validate and build from the repository root:

   ```sh
   nix flake check
   nh os build .#<name>
   nixos-rebuild build --flake .#<name>
   ```
