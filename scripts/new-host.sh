#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd -- "$script_dir/.." && pwd)"
template_dir="$repo_root/hosts/_template"
hosts_file="$repo_root/hosts/default.nix"

die() {
  printf 'error: %s\n' "$*" >&2
  exit 1
}

note() {
  printf '%s\n' "$*"
}

section() {
  printf '\n== %s ==\n' "$*"
}

for command in awk cat cp grep mktemp mv; do
  command -v "$command" >/dev/null 2>&1 || die "missing required command: $command"
done

[[ -d "$template_dir" ]] || die "template not found: $template_dir"
[[ -f "$hosts_file" ]] || die "host registry not found: $hosts_file"

usage() {
  cat <<'EOF'
Usage: scripts/new-host.sh [--run-disko] [--force-mounted]

  --run-disko       Run disko after a passing build verification without asking.
  --force-mounted   Allow disko even if the target disk has mounted partitions.
  -h, --help        Show this help.

Without --run-disko, the script asks after build verification; the default is skip.
EOF
}

run_disko_requested=0
force_mounted=0

while (( $# > 0 )); do
  case "$1" in
    --run-disko)
      run_disko_requested=1
      ;;
    --force-mounted)
      force_mounted=1
      ;;
    -h | --help)
      usage
      exit 0
      ;;
    *)
      die "unknown option: $1 (use --help)"
      ;;
  esac
  shift
done

prompt() {
  local var_name="$1"
  local message="$2"
  local default_value="${3-}"
  local answer=""

  if [[ -n "$default_value" ]]; then
    read -r -p "$message [$default_value]: " answer || die "input closed"
  else
    read -r -p "$message: " answer || die "input closed"
  fi

  if [[ -z "$answer" ]]; then
    answer="$default_value"
  fi

  printf -v "$var_name" '%s' "$answer"
}

validate_text() {
  local label="$1"
  local value="$2"

  if printf '%s' "$value" | grep -q '["\\$]'; then
    die "$label cannot contain double quotes, backslashes, or dollar signs"
  fi
}

replace_line() {
  local file="$1"
  local needle="$2"
  local replacement="$3"
  local tmp
  local count

  count="$(grep -Fc -- "$needle" "$file" || true)"
  [[ "$count" == "1" ]] \
    || die "expected exactly one template line matching '$needle' in $file"

  tmp="$(mktemp "${file}.XXXXXX")"
  awk -v needle="$needle" -v replacement="$replacement" '
    index($0, needle) > 0 { print replacement; next }
    { print }
  ' "$file" > "$tmp"
  mv "$tmp" "$file"
}

stage_new_host_files() {
  local host_path="hosts/$host_name"

  if command -v git >/dev/null 2>&1; then
    if ! git -C "$repo_root" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
      note "WARNING: $repo_root is not a Git work tree; skipped git add -N."
      return 1
    fi
    if git -C "$repo_root" add -N -- "$host_path" hosts/default.nix; then
      note "PASS: staged $host_path and hosts/default.nix with git add -N."
      return 0
    fi
    note "WARNING: git add -N failed; continuing without staging."
    return 1
  fi

  if command -v nix >/dev/null 2>&1; then
    note "git not found; trying nix shell nixpkgs#git for staging."
    if nix --extra-experimental-features "nix-command flakes" \
      shell nixpkgs#git -c git -C "$repo_root" add -N -- \
      "$host_path" hosts/default.nix; then
      note "PASS: staged $host_path and hosts/default.nix with nix-provided git."
      return 0
    fi
    note "WARNING: could not stage files (offline or nix/git unavailable); continuing."
    return 1
  fi

  note "WARNING: git is not in PATH and nix is unavailable; skipped staging."
  return 1
}

run_flake_check() {
  note 'Running: nix --extra-experimental-features "nix-command flakes" flake check'
  if (cd "$repo_root" && nix --extra-experimental-features "nix-command flakes" flake check); then
    note "PASS: nix flake check"
    return 0
  fi
  note "FAIL: nix flake check"
  return 1
}

run_nixos_rebuild_build() {
  local -a rebuild_cmd

  if nixos-rebuild --help 2>&1 | grep -q -- '--extra-experimental-features'; then
    rebuild_cmd=(nixos-rebuild build --extra-experimental-features "nix-command flakes" --flake ".#$host_name")
  else
    rebuild_cmd=(nixos-rebuild build --flake ".#$host_name")
  fi

  note "Running: ${rebuild_cmd[*]}"
  if (cd "$repo_root" && "${rebuild_cmd[@]}"); then
    note "PASS: nixos-rebuild build"
    return 0
  fi
  note "FAIL: nixos-rebuild build"
  return 1
}

run_disko_install() {
  local disk="$1"
  local disko_file="$target_dir/disko.nix"
  local nix_bin
  local mounted=""
  local -a disko_cmd

  grep -Fq -- "device = \"$disk\";" "$disko_file" \
    || {
      note "FAIL: $disko_file does not point at $disk."
      return 1
    }

  if ! command -v lsblk >/dev/null 2>&1; then
    note "WARNING: lsblk is unavailable; cannot check mounted partitions."
    if (( force_mounted )); then
      note "WARNING: --force-mounted supplied; continuing without a mount check."
    else
      note "Refusing to run disko without a mount check. Run disko manually only if you are certain."
      return 1
    fi
  else
    local mount_check_ok=1
    if ! mounted="$(lsblk -nrpo NAME,MOUNTPOINTS "$disk" 2>/dev/null)"; then
      if ! mounted="$(lsblk -nrpo NAME,MOUNTPOINT "$disk" 2>/dev/null)"; then
        mount_check_ok=0
        mounted=""
      fi
    fi

    if (( mount_check_ok == 0 )); then
      note "WARNING: lsblk could not check mounted partitions on $disk."
      if (( force_mounted )); then
        note "WARNING: --force-mounted supplied; continuing without a mount check."
      else
        note "Refusing to run disko without a mount check. Use --force-mounted to override."
        return 1
      fi
    else
      mounted="$(printf '%s\n' "$mounted" | awk 'NF > 1 { print }')"

      if [[ -n "$mounted" ]]; then
        note "WARNING: mounted partitions detected on $disk:"
        printf '%s\n' "$mounted" | awk '{ print "  " $0 }'
        if (( force_mounted )); then
          note "WARNING: --force-mounted supplied; continuing anyway."
        else
          note "Refusing to run disko while partitions are mounted."
          note "Unmount them, then run disko manually if you are certain."
          return 1
        fi
      else
        note "PASS: no mounted partitions detected on $disk."
      fi
    fi
  fi

  nix_bin="$(command -v nix || true)"
  [[ -n "$nix_bin" ]] || {
    note "FAIL: nix not found; cannot run disko."
    return 1
  }

  if [[ "$EUID" -eq 0 ]]; then
    disko_cmd=(
      "$nix_bin" --extra-experimental-features "nix-command flakes"
      run github:nix-community/disko/latest --
      --mode disko "./hosts/$host_name/disko.nix"
    )
  elif command -v sudo >/dev/null 2>&1; then
    disko_cmd=(
      sudo "$nix_bin" --extra-experimental-features "nix-command flakes"
      run github:nix-community/disko/latest --
      --mode disko "./hosts/$host_name/disko.nix"
    )
  else
    note "FAIL: disko requires root and sudo is unavailable."
    return 1
  fi

  note "Running: ${disko_cmd[*]}"
  if (cd "$repo_root" && "${disko_cmd[@]}"); then
    note "PASS: disko completed."
    return 0
  fi
  note "FAIL: disko did not complete."
  return 1
}

section "New NixOS host"
note "This creates a new host from hosts/_template and registers it in hosts/default.nix."
note "It never modifies hosts/myMachine and never writes passwords or secret values."

section "Keyboard layout"
prompt keyboard_layout "Keyboard layout" "us"
validate_text "Keyboard layout" "$keyboard_layout"
[[ "$keyboard_layout" =~ ^[A-Za-z0-9_-]+$ ]] \
  || die "keyboard layout may only contain letters, numbers, hyphens, and underscores"

section "Time zone"
prompt timezone "Time zone" "UTC"
validate_text "Time zone" "$timezone"
[[ "$timezone" =~ ^[A-Za-z0-9_+-]+(/[A-Za-z0-9_+-]+)*$ ]] \
  || die "time zone must look like UTC or Europe/Berlin"

section "User"
while true; do
  prompt user_name "Username" ""
  [[ -n "$user_name" ]] || {
    note "Username is required."
    continue
  }
  [[ "$user_name" =~ ^[A-Za-z_][A-Za-z0-9_-]*$ ]] || {
    note "Use letters, numbers, hyphens, or underscores, starting with a letter or underscore."
    continue
  }
  validate_text "Username" "$user_name"
  break
done

prompt full_name "Full name for Git (optional, Enter skips)" ""
[[ -z "$full_name" ]] || validate_text "Full name" "$full_name"

prompt email "Email for Git (optional, Enter skips)" ""
if [[ -n "$email" ]]; then
  validate_text "Email" "$email"
  [[ "$email" =~ ^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$ ]] \
    || die "email address is not valid"
fi

section "Hostname"
while true; do
  prompt host_name "Hostname (host directory/config and network hostname)" ""
  [[ -n "$host_name" ]] || {
    note "Hostname is required."
    continue
  }
  [[ "$host_name" != "myMachine" && "$host_name" != "_template" ]] || {
    note "Choose a name other than myMachine or _template."
    continue
  }
  [[ "$host_name" =~ ^[A-Za-z0-9][A-Za-z0-9_-]*$ ]] || {
    note "Use letters, numbers, hyphens, or underscores, starting with a letter or number."
    continue
  }
  [[ ! -e "$repo_root/hosts/$host_name" ]] || {
    note "hosts/$host_name already exists."
    continue
  }
  break
done

network_hostname="${host_name//_/-}"
if [[ "$network_hostname" != "$host_name" ]]; then
  note "Network hostname will be $network_hostname because underscores are not valid."
fi

section "Install disk"
disks=()
if command -v lsblk >/dev/null 2>&1; then
  mapfile -t disks < <(lsblk -dpno NAME,SIZE,TYPE,MODEL 2>/dev/null | awk '$3 == "disk"')
  if (( ${#disks[@]} > 0 )); then
    note "Available disks:"
    for i in "${!disks[@]}"; do
      printf '  %d) %s\n' "$((i + 1))" "${disks[$i]}"
    done
  else
    note "No disks detected; enter a device path."
  fi
else
  note "lsblk is unavailable; enter a device path."
fi

while true; do
  prompt disk_choice "Install disk (number or /dev/path)" ""
  [[ -n "$disk_choice" ]] || {
    note "Disk selection is required."
    continue
  }

  if [[ "$disk_choice" =~ ^[0-9]+$ ]]; then
    disk_index=$((disk_choice - 1))
    if (( disk_index >= 0 && disk_index < ${#disks[@]} )); then
      install_disk="$(awk '{print $1}' <<< "${disks[$disk_index]}")"
      disk_description="${disks[$disk_index]}"
      break
    fi
    note "Choose a number from the list."
    continue
  fi

  if [[ "$disk_choice" =~ ^/dev/[A-Za-z0-9._/-]+$ ]]; then
    install_disk="$disk_choice"
    disk_description="$install_disk"
    break
  fi

  note "Enter a disk number or a /dev/... path."
done

[[ -b "$install_disk" ]] || die "$install_disk is not a block device"
if command -v lsblk >/dev/null 2>&1; then
  disk_type="$(lsblk -dno TYPE "$install_disk" 2>/dev/null || true)"
  [[ -z "$disk_type" || "$disk_type" == "disk" ]] \
    || die "$install_disk is a $disk_type, not a whole disk"
fi

section "Destructive confirmation"
cat <<EOF
WARNING: The selected disk will be erased during installation:

  $disk_description

Everything on that disk, including all partitions, filesystems, and data, will be
overwritten with NO RECOVERY POSSIBLE.

This script does not run disko or erase the disk. It only writes the selected
device into hosts/$host_name/disko.nix and prints the destructive command.

Type exactly "yes" to continue. Press Enter or type anything else to abort.
EOF

prompt disk_confirmation "Confirm disk overwrite" ""
if [[ "$disk_confirmation" != "yes" ]]; then
  note "Aborted. No files were changed."
  exit 1
fi

section "Creating host"
target_dir="$repo_root/hosts/$host_name"
cp -R "$template_dir" "$target_dir"

replace_line "$target_dir/default.nix" \
  '  hostName = "CHANGEME";' \
  "  hostName = \"$host_name\";"

replace_line "$target_dir/default.nix" \
  '  networkHostName = "CHANGEME";' \
  "  networkHostName = \"$network_hostname\";"

replace_line "$target_dir/disko.nix" \
  '      device = "/dev/CHANGEME";' \
  "      device = \"$install_disk\";"

replace_line "$target_dir/configuration.nix" \
  '  preferences.locale.timeZone = "UTC";' \
  "  preferences.locale.timeZone = \"$timezone\";"

replace_line "$target_dir/configuration.nix" \
  '  console.keyMap = "us";' \
  "  console.keyMap = \"$keyboard_layout\";"

replace_line "$target_dir/configuration.nix" \
  '  services.xserver.xkb.layout = "us";' \
  "  services.xserver.xkb.layout = \"$keyboard_layout\";"

replace_line "$target_dir/configuration.nix" \
  '  preferences.user.name = "CHANGEME";' \
  "  preferences.user.name = \"$user_name\";"

if [[ -n "$full_name" ]]; then
  replace_line "$target_dir/configuration.nix" \
    '  # preferences.user.fullName' \
    "  preferences.user.fullName = \"$full_name\";"
fi

if [[ -n "$email" ]]; then
  replace_line "$target_dir/configuration.nix" \
    '  # preferences.user.email' \
    "  preferences.user.email = \"$email\";"
fi

host_registered() {
  awk -v entry="./$host_name" '
    $1 == entry { found = 1 }
    END { if (found) exit 0; exit 1 }
  ' "$hosts_file"
}

if ! host_registered; then
  tmp="$(mktemp "${hosts_file}.XXXXXX")"
  awk -v entry="    ./$host_name" '
    /^[[:space:]]*\];$/ && !done {
      print entry
      done = 1
    }
    { print }
  ' "$hosts_file" > "$tmp"
  mv "$tmp" "$hosts_file"
fi

host_registered \
  || die "failed to register ./$host_name in $hosts_file; add it manually"

section "Staging new host files"
if stage_new_host_files; then :; fi

section "Build verification"
note "Using the copied hardware.nix; regenerate it for this machine before installing."
verification_failed=0

if command -v nix >/dev/null 2>&1; then
  if ! run_flake_check; then
    verification_failed=1
  fi
else
  note "SKIP: nix not found; nix flake check was not run."
  verification_failed=1
fi

if command -v nixos-rebuild >/dev/null 2>&1; then
  if ! run_nixos_rebuild_build; then
    verification_failed=1
  fi
else
  note "SKIP: nixos-rebuild not found; build was not run."
  verification_failed=1
fi

disko_completed=0
disko_failed=0

if (( verification_failed == 0 )); then
  if (( run_disko_requested )); then
    note "Disko requested with --run-disko."
  else
    disko_answer="n"
    if ! read -r -p "Run disko now and erase $install_disk? [y/N]: " disko_answer; then
      disko_answer="n"
    fi
    [[ -n "$disko_answer" ]] || disko_answer="n"
    case "${disko_answer,,}" in
      y | yes)
        run_disko_requested=1
        ;;
      *)
        run_disko_requested=0
        ;;
    esac
  fi

  if (( run_disko_requested )); then
    section "Disk installation"
    if run_disko_install "$install_disk"; then
      disko_completed=1
    else
      disko_failed=1
    fi
  else
    note "Disko skipped."
  fi
else
  note "Disko skipped because build verification did not pass."
  run_disko_requested=0
fi

section "Done"
note "Created:       hosts/$host_name"
note "Registered:    ./$host_name in hosts/default.nix"
note "Hostname:      $host_name"
note "Network name:  $network_hostname"
note "Install disk:  $install_disk"
note "Keyboard:      $keyboard_layout"
note "Time zone:     $timezone"
note "Password:      not written; configure a hash/password manually"
[[ -n "$full_name" ]] || note "Git full name: skipped"
[[ -n "$email" ]] || note "Git email:     skipped"

if (( disko_completed )); then
  cat <<EOF

Next steps:
  1. Generate hardware.nix for the now-mounted target:
       sudo nixos-generate-config --no-filesystems --root /mnt
       sudo cp /mnt/etc/nixos/hardware-configuration.nix hosts/$host_name/hardware.nix
       sudo chown "\$(id -u):\$(id -g)" hosts/$host_name/hardware.nix

  2. Re-run build verification after hardware.nix changes:
       git add .
       nix flake check
       nixos-rebuild build --flake .#$host_name

  3. Install NixOS:
       sudo nixos-install --flake .#$host_name

  4. Set the user's password before rebooting:
       sudo nixos-enter --root /mnt -c 'passwd $user_name'

  5. Reboot:
       sudo reboot
EOF
else
  cat <<EOF

Next steps:
  1. Generate hardware.nix before partitioning (disko owns filesystems):
       sudo nixos-generate-config --no-filesystems --show-hardware-config > hosts/$host_name/hardware.nix

  2. Review hosts/$host_name/disko.nix and confirm the disk target.

  3. If build verification failed above, fix and rerun:
       git add .
       nix flake check
       nixos-rebuild build --flake .#$host_name

  4. Only after reviewing the disk and backing up data, run disko (DESTRUCTIVE):
       sudo nix --extra-experimental-features 'nix-command flakes' \\
         run github:nix-community/disko/latest -- \\
         --mode disko ./hosts/$host_name/disko.nix

  5. Install NixOS:
       sudo nixos-install --flake .#$host_name

  6. Set the user's password before rebooting:
       sudo nixos-enter --root /mnt -c 'passwd $user_name'

  7. Reboot:
       sudo reboot
EOF
fi

if (( verification_failed )); then
  note ""
  note "Verification: FAILED or incomplete. Host files were written; do not install until it passes."
  exit 1
fi

note ""
note "Verification: PASSED (nix flake check and nixos-rebuild build)."

if (( disko_failed )); then
  note "Disko: FAILED or refused. Host files remain; resolve the warning and rerun disko manually."
  exit 1
fi

if (( disko_completed )); then
  note "Disko: PASSED (target disk partitioned and mounted)."
else
  note "Disko: SKIPPED. Review the disk and run disko manually when ready."
fi
