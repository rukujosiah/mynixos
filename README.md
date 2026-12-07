# mynixos

A reusable NixOS flake for a shared desktop setup across multiple devices. It uses
`flake-parts` and `import-tree` so feature modules are discovered automatically, while
hosts are added explicitly under `hosts/`.

The configuration favors a small, shared baseline: common preferences, a shared user,
impermanence with `/persistent`, Niri, zsh, PipeWire, and optional feature modules for
browsers, media, chat, gaming, homelab tools, and more.

## Features

- Multi-host flake with shared modules and per-host hardware/disk configuration.
- Shared preferences for user identity, locale, Git, webapps, storage, and MT5.
- Impermanence: tmpfs `/`, persistent `/nix` and `/persistent`.
- Niri desktop with a consistent Gruvbox theme and wallpaper.
- Guided host creation with `scripts/new-host.sh`.
- Copyable `hosts/_template/` with placeholders instead of personal values.
- Optional feature modules that can be enabled per host.
- No secrets or password hashes stored in tracked files.

## Repository layout

```text
.
├── flake.nix                 # Inputs and flake-parts entry point
├── flake.lock                # Locked input revisions
├── lib
│   └── mkHost.nix            # Shared nixosSystem helper and specialArgs
├── modules
│   ├── features              # Optional NixOS features
│   ├── system                # Shared preferences, users, locale, theme, persistence
│   └── parts.nix             # Flake-parts systems and wrapper-modules import
├── hosts
│   ├── default.nix           # Explicit list of host modules
│   ├── myMachine             # Reference host (review before publishing)
│   └── _template             # Copyable starter host; not imported by default
├── scripts
│   └── new-host.sh           # Interactive host onboarding
├── .gitignore
└── README.md
```

### How modules are discovered

Everything under `modules/` is imported automatically by `import-tree`. Most feature
files expose a `flake.nixosModules.<name>` output. Shared system files such as
`theme.nix` and `wallpaper.nix` expose flake-level values instead. `modules/parts.nix`
sets the supported systems and imports `wrapper-modules`.

Hosts are **not** auto-imported. `hosts/default.nix` explicitly lists each host module,
and `hosts/_template/` is intentionally left unimported until copied.

`lib/mkHost.nix` builds each `nixosSystem`, passes `self`, `inputs`, `hostName`, and
`networkHostName` through `specialArgs`, and sets `networking.hostName`.

## Prerequisites

- A NixOS installation ISO or an existing NixOS system.
- Git.
- Flakes enabled:
  ```sh
  nix --extra-experimental-features 'nix-command flakes' --version
  ```
- A target disk with no data you need, or a separate test disk.
- Root/sudo access for disko and installation.
- Optional: [`nh`](https://github.com/nix-community/nh) for friendlier rebuilds.
- `disko` is provided through the flake; no global install is required.

## Quick start

```sh
git clone <your-repo-url> mynixos
cd mynixos
./scripts/new-host.sh
```

The script prompts for keyboard layout, time zone, username, optional Git full name and
email, hostname, install disk, and a destructive overwrite confirmation. It copies
`hosts/_template` to `hosts/<name>`, registers the host in `hosts/default.nix`, stages
the new files, and runs a safe build verification. Disko is optional and only runs after
an explicit opt-in. It never modifies `hosts/myMachine` and never writes passwords,
hashes, keys, or other secrets.

Validate the flake:

```sh
nix flake check
```

Build the host system without switching:

```sh
nh os build .#<name>
# or
nixos-rebuild build --flake .#<name>
```

Install or switch only after reviewing the generated hardware and disk configuration.
For the full installer flow, see [Installing from a NixOS Live USB](#installing-from-a-nixos-live-usb).

## Guided setup vs manual host creation

### Guided setup

```sh
./scripts/new-host.sh
```

The script:

1. Prompts for keyboard layout, time zone, username, optional Git full name/email,
   hostname, and install disk.
2. Warns that the selected disk will be overwritten with no recovery, requires
   explicit `yes`, and aborts without changes otherwise.
3. Refuses to overwrite `hosts/myMachine`, `hosts/_template`, or an existing host.
4. Copies `hosts/_template` to `hosts/<name>`.
5. Replaces keyboard, time zone, host/network, disk, and username placeholders.
6. Writes Git full name/email only if provided.
7. Registers `./<name>` in `hosts/default.nix` if it is missing.
8. Stages `hosts/<name>` and `hosts/default.nix` with `git add -N` when possible.
9. Runs `nix flake check` and `nixos-rebuild build` as safe verification and reports
   pass/fail.
10. Optionally runs disko after a passing build if `--run-disko` was supplied or you
    answer yes to the post-build prompt; the default is skip.
11. Refuses to run disko if target partitions are mounted unless `--force-mounted` is
    supplied.
12. Reminds you to generate `hardware.nix` and prints installation commands.

If you skip Git full name or email, the preference module defaults apply; set them later
if needed.

### Manual host creation

Copy the template:

```sh
cp -r hosts/_template hosts/<name>
```

Or copy the reference host if the new device is very similar:

```sh
cp -r hosts/myMachine hosts/<name>
```

When copying `hosts/myMachine`, review and remove any host-specific values, usernames,
hostnames, device paths, and state settings that do not apply to the new device.

Then:

1. Edit `hosts/<name>/default.nix` and set `hostName` and `networkHostName`.
2. Add `./<name>` to `hosts/default.nix`.
3. Review `hosts/<name>/disko.nix`.
4. Generate or copy `hosts/<name>/hardware.nix`.
5. Set preferences and `system.stateVersion` in `hosts/<name>/configuration.nix`.
6. Enable optional features in `hosts/<name>/features.nix`.
7. Build and check.

## Installing from a NixOS Live USB

This is the end-to-end flow for installing on a machine booted from a NixOS live USB.
The live environment needs network access to fetch flake inputs and disko.

The template assumes a UEFI system with:

- a FAT32 EFI partition mounted at `/boot`
- an optional swap partition
- a btrfs root containing `persistent` and `nix` subvolumes
- tmpfs mounted at `/`
- `/persistent` and `/nix` as the durable filesystems

Review `hosts/<name>/disko.nix` before running anything destructive.

### 1. Clone and create the host

```sh
git clone <your-repo-url> mynixos
cd mynixos
./scripts/new-host.sh
```

Answer the eight prompts. The script confirms the destructive disk warning before
writing files, then:

- writes the host and updates `hosts/default.nix`
- stages `hosts/<name>` and `hosts/default.nix` with `git add -N` when possible
- runs `nix flake check` and `nixos-rebuild build --flake .#<name>`
- reports build pass/fail; disko only runs after a passing build
- asks whether to run disko after a passing build; the default is skip
- refuses to run disko when the target disk has mounted partitions unless
  `--force-mounted` is supplied

To opt into disko without the post-build prompt:

```sh
./scripts/new-host.sh --run-disko
```

Only use the mounted-partition override from the initial run, when you are certain:

```sh
./scripts/new-host.sh --run-disko --force-mounted
```

If build verification fails, fix it before installation. The disk has not been changed
by the build checks.

### 2. Generate `hardware.nix`

Before partitioning, generate hardware information without filesystem entries because
disko owns the filesystems:

```sh
sudo nixos-generate-config --no-filesystems --show-hardware-config \
  > hosts/<name>/hardware.nix
```

Review the generated file. Then re-run the safe build verification:

```sh
git add .
nix flake check
nixos-rebuild build --flake .#<name>
```

If you already let the script run disko, generate from the mounted target instead:

```sh
sudo nixos-generate-config --no-filesystems --root /mnt
sudo cp /mnt/etc/nixos/hardware-configuration.nix hosts/<name>/hardware.nix
sudo chown "$(id -u):$(id -g)" hosts/<name>/hardware.nix
```

Then re-run `nix flake check` and `nixos-rebuild build --flake .#<name>`.

### 3. Run disko

Only after reviewing `hosts/<name>/disko.nix` and backing up any data. This erases the
selected disk with no recovery.

If the script did not run disko:

```sh
sudo nix --extra-experimental-features 'nix-command flakes' \
  run github:nix-community/disko/latest -- \
  --mode disko ./hosts/<name>/disko.nix
```

Before running it manually, confirm no partitions on the target disk are mounted:

```sh
lsblk -o NAME,SIZE,MOUNTPOINT /dev/<disk>
```

If the script refused because partitions are mounted, unmount them first. If you
intentionally used `--force-mounted` during host creation, review the warning; otherwise
run disko manually after unmounting.

### 4. Install NixOS

```sh
sudo nixos-install --flake .#<name>
```

Set a root password when prompted. The normal user's password is configured separately.

### 5. Set user credentials

Set the user's password before rebooting:

```sh
sudo nixos-enter --root /mnt -c 'passwd <user>'
```

Or set it after first boot as root:

```sh
sudo passwd <user>
```

Do not write plaintext passwords into tracked files. If you want declarative password
setup, point `preferences.user.hashedPasswordFile` at an untracked file under
`/persistent` or another secure location.

### 6. Reboot

```sh
sudo reboot
```

Remove the live USB before booting the installed system.

## Impermanence and persistence

The reference design uses:

- `/` as tmpfs, cleared on every boot.
- `/nix` on a dedicated btrfs subvolume.
- `/persistent` on a dedicated btrfs subvolume.
- `preservation` plus the local `persistance` module to restore selected paths.

The `persistance` module maps data/cache/system entries into
`preservation.preserveAt."/persistent"`. Add directories or files there when state must
survive a reboot. Examples already covered include shell state, SSH host keys, GPG,
Tailscale state, NetworkManager, Bluetooth, and application caches.

### Password and state setup

The recommended pattern is to keep the password hash outside tracked files and point
`preferences.user.hashedPasswordFile` at it, for example:

```nix
preferences.user.hashedPasswordFile = "/persistent/passwd";
```

Create the file before first boot if you rely on it:

```sh
mkpasswd -m sha-512 > /tmp/hash
sudo install -D -m 600 /tmp/hash /mnt/persistent/passwd
```

If `mkpasswd` is unavailable in the live environment, set a root password during
`nixos-install`, boot, log in as root, and run `passwd <user>`.

`system.stateVersion` records the release used for the first install. Set it once and
leave it alone unless you understand the migration implications.

## Customization

Shared options live in `modules/system/preferences.nix`:

| Option | Purpose |
| --- | --- |
| `preferences.user.name` | Login user name |
| `preferences.user.fullName` | Full name for defaults |
| `preferences.user.email` | Email for defaults |
| `preferences.user.hashedPasswordFile` | Optional path to a password hash file |
| `preferences.locale.timeZone` | System time zone |
| `preferences.locale.defaultLocale` | Default locale |
| `preferences.locale.extraLocale` | Optional `LC_*` locale |
| `preferences.git.userName` | Git author name; defaults to user name |
| `preferences.git.userEmail` | Git author email; defaults to user email |
| `preferences.git.nhFlakePath` | Flake path used by the `nh` wrapper |
| `preferences.storage.gamesUuid` | Optional UUID for a secondary games filesystem |
| `preferences.webapps.homeUrl` | Base URL for relative webapp entries |
| `preferences.webapps.items` | Webapp launcher entries |
| `preferences.mt5InstallerPath` | Optional default MT5 installer path |

Enable or disable features per host in `hosts/<name>/features.nix`. The baseline
includes locale, environment settings, PipeWire, GTK, zsh, Git, Niri, Alacritty,
Fuzzel, and webapps. Optional modules include capture, browsers, editors, media,
gaming, MT5, Tailscale, Samba, and SSH.

Theme colors live in `modules/system/theme.nix`; the shared wallpaper is selected in
`modules/system/wallpaper.nix`.

### Local overrides and secrets

`.gitignore` excludes build outputs, `local/`, `local.nix`, `secrets/`, and common key
and credential files. However, Nix flakes evaluate the Git tree in pure mode, so an
untracked local file is **not** available to `nix flake check` or `nh os build`. Keep
non-secret host values in the tracked host directory. Never put secrets in tracked
files.

For secrets, prefer an out-of-repo path for password hashes, or integrate a secret
manager such as `sops-nix` or `agenix`.

## Maintenance

```sh
# Validate
nix flake check

# Build, test, or switch
nh os build .#<name>
nh os test .#<name>
nh os switch .#<name>
nh os boot .#<name>

# Without nh
nixos-rebuild build --flake .#<name>
nixos-rebuild switch --flake .#<name>
nixos-rebuild boot --flake .#<name>

# Update inputs and review the lock diff
nix flake update
git diff flake.lock

# Garbage collect old generations when appropriate
sudo nix-collect-garbage -d
```

Use `nh os boot` or `nixos-rebuild boot` for a safer change that takes effect on the
next reboot. Keep at least one known-good generation available.

## Troubleshooting

- **Evaluation error or missing module:** run `nix flake check --show-trace` and verify
  the host is imported in `hosts/default.nix`.
- **Host not found:** confirm `hostName` in `hosts/<name>/default.nix`; the
  flake output name follows it.
- **`/dev/CHANGEME` still present:** update `hosts/<name>/disko.nix` before running
  disko or installing.
- **Filesystem conflict:** regenerate `hardware.nix` with `--no-filesystems`; disko owns
  `/`, `/boot`, `/nix`, and `/persistent`.
- **No login after reboot:** configure `preferences.user.hashedPasswordFile` or set a
  password after boot. Check the file exists under `/persistent`.
- **State disappears after reboot:** add the path to `persistance` in the relevant
  module or host configuration.
- **Untracked `local.nix` has no effect:** pure flake evaluation ignores untracked files.
  Put non-secret values in the tracked host config or use a deliberate secret-manager
  integration.
- **Disk not found:** check `lsblk` and the `device` in `hosts/<name>/disko.nix`.
- **Build fails after input update:** roll back `flake.lock`, then update one input at a
  time and run `nix flake check`.

## Secrets and state

- Never commit passwords, password hashes, private keys, API tokens, Tailscale auth
  keys, or `.env` files.
- Prefer `hashedPasswordFile` pointing to `/persistent/passwd` or another untracked
  location.
- SSH host keys, user SSH keys, GPG state, Tailscale state, and application credentials
  belong on `/persistent`, not in Git.
- Review `.gitignore` and `git status` before every push.
- If a secret was ever committed, rotate it and rewrite history before publishing.

## Pre-publish privacy checklist

Automated searches help, but manual review is required. Before pushing to a public
repository:

```sh
git status --short
git diff
git diff --cached
git ls-files

# Look for emails, home paths, host names, private IPs, Tailscale domains, UUIDs
git grep -nE '(@|/home/|hostname|tailscale|ts\.net|by-uuid|100\.|192\.168\.|10\.|172\.)'
git grep -nE '[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}'
git grep -nE 'password|passwd|secret|token|private.?key'

# Inspect history as well as the working tree
git log -p --all -- . ':!flake.lock'
```

Checklist:

- [ ] Replace or remove personal usernames, full names, emails, hostnames, and private
      IPs/Tailscale domains.
- [ ] Remove real disk UUIDs and any hardware serial numbers.
- [ ] Review `hosts/myMachine/` or remove it from a public fork if it contains personal
      values.
- [ ] Confirm no password hashes, keys, tokens, or secret files are tracked.
- [ ] Check image and asset metadata for embedded personal information.
- [ ] Review `local/`, `secrets/`, and ignored files; ensure they are not force-added.
- [ ] Review Git history, not just the current files.
- [ ] Run `nix flake check` after sanitizing.
- [ ] Consider keeping the repository private if you want to retain host/user identity.
