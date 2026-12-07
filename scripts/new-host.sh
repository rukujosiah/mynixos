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

for command in awk cp grep mktemp mv; do
  command -v "$command" >/dev/null 2>&1 || die "missing required command: $command"
done

[[ -d "$template_dir" ]] || die "template not found: $template_dir"
[[ -f "$hosts_file" ]] || die "host registry not found: $hosts_file"

prompt() {
  local var_name="$1"
  local message="$2"
  local default_value="${3-}"
  local answer=""

  if [[ -n "$default_value" ]]; then
    read -r -p "$message [$default_value]: " answer || true
  else
    read -r -p "$message: " answer || true
  fi

  if [[ -z "$answer" ]]; then
    answer="$default_value"
  fi

  printf -v "$var_name" '%s' "$answer"
}

validate_text() {
  local label="$1"
  local value="$2"

  if printf '%s' "$value" | grep -q '["\\]'; then
    die "$label cannot contain double quotes or backslashes"
  fi
}

replace_line() {
  local file="$1"
  local needle="$2"
  local replacement="$3"
  local tmp

  tmp="$(mktemp "${file}.XXXXXX")"
  awk -v needle="$needle" -v replacement="$replacement" '
    index($0, needle) > 0 { print replacement; next }
    { print }
  ' "$file" > "$tmp"
  mv "$tmp" "$file"
}

section "New NixOS host"
note "This creates a new host from hosts/_template and registers it in hosts/default.nix."
note "It never modifies hosts/myMachine and never writes passwords or secret values."

while true; do
  prompt host_name "New host name (for example: laptop)"
  [[ -n "$host_name" ]] || {
    note "Host name is required."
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

default_network_name="${host_name//_/-}"
prompt network_hostname "Network hostname (optional)" "$default_network_name"
[[ "$network_hostname" =~ ^[A-Za-z0-9]([A-Za-z0-9.-]*[A-Za-z0-9])?$ ]] \
  || die "invalid network hostname: $network_hostname"

section "User and preferences"
note "Leave identity fields at CHANGEME to fill them in manually later."
prompt user_name "Login user name" "CHANGEME"
prompt full_name "Full name" "CHANGEME"
prompt email "Email" "CHANGEME@example.com"
prompt password_file "Password hash file path (optional, not the password)" ""

validate_text "Login user name" "$user_name"
validate_text "Full name" "$full_name"
validate_text "Email" "$email"
validate_text "Password hash file path" "$password_file"

if [[ -n "$password_file" && "$password_file" != /* ]]; then
  die "password hash file path must be absolute, for example /persistent/passwd"
fi

section "Disk and state"
prompt disk_target "Disk target for disko.nix" "/dev/CHANGEME"
[[ "$disk_target" =~ ^/dev/[A-Za-z0-9._/-]+$ ]] \
  || die "disk target must look like /dev/nvme0n1 or /dev/sda"

prompt state_version "NixOS stateVersion" "24.11"
[[ "$state_version" =~ ^[0-9]{2}\.[0-9]{2}$ ]] \
  || die "stateVersion must look like 24.11 or 25.05"

prompt write_identity "Write non-secret identity values into the copied host config? (Y/n; n leaves CHANGEME for manual or local overrides)" "Y"
case "${write_identity,,}" in
  y | yes) write_identity="yes" ;;
  *) write_identity="no" ;;
esac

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
  "      device = \"$disk_target\";"

replace_line "$target_dir/configuration.nix" \
  '  system.stateVersion = "24.11";' \
  "  system.stateVersion = \"$state_version\";"

if [[ "$write_identity" == "yes" ]]; then
  replace_line "$target_dir/configuration.nix" \
    '  preferences.user.name' \
    "  preferences.user.name               = \"$user_name\";"

  replace_line "$target_dir/configuration.nix" \
    '  preferences.user.fullName' \
    "  preferences.user.fullName           = \"$full_name\";"

  replace_line "$target_dir/configuration.nix" \
    '  preferences.user.email' \
    "  preferences.user.email              = \"$email\";"

  if [[ -n "$password_file" ]]; then
    replace_line "$target_dir/configuration.nix" \
      '  # preferences.user.hashedPasswordFile' \
      "  preferences.user.hashedPasswordFile = \"$password_file\";"
  fi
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

section "Done"
note "Created:      hosts/$host_name"
note "Registered:   ./$host_name in hosts/default.nix"
note "Disk target:  $disk_target"
note "State version: $state_version"
note "No passwords, password hashes, keys, or other secrets were written."

if [[ "$write_identity" != "yes" ]]; then
  note "Identity values were left as CHANGEME in hosts/$host_name/configuration.nix."
fi

cat <<EOF

Next steps:
  1. Generate or copy the hardware configuration:
       sudo nixos-generate-config --no-filesystems --show-hardware-config > hosts/$host_name/hardware.nix

  2. Review hosts/$host_name/disko.nix before partitioning.

  3. Validate and build:
       nix flake check
       nh os build .#$host_name
       nixos-rebuild build --flake .#$host_name

  4. If this looks correct:
       git add hosts/$host_name hosts/default.nix
EOF
