#!/bin/sh
# Installs Oolha on macOS or Linux, for this person only and without sudo:
#
#   curl -fsSL https://iknevo.github.io/oolha-downloads/install.sh | sh
#
# Running it again updates Oolha. To remove it, add "-s -- --uninstall" after
# "sh". Settings, history and models are never touched.
set -eu

downloads=${OOLHA_DOWNLOADS:-https://github.com/iknevo/oolha-downloads/releases/latest/download}
id=io.github.iknevo.oolha

say() { printf '%s\n' "$*"; }
fail() {
  printf 'Oolha: %s\n' "$*" >&2
  exit 1
}

# Downloads $1 into $work and checks it against the published SHA-256.
fetch() {
  say "Downloading Oolha…"
  curl -fL --retry 3 --progress-bar -o "$work/$1" "$downloads/$1" ||
    fail "the download failed. Check your connection and try again."
  curl -fsSL --retry 3 -o "$work/SHA256SUMS" "$downloads/SHA256SUMS" ||
    fail "the list of checksums could not be downloaded."
  expected=$(awk -v name="$1" '$2 == name || $2 == "*" name { print $1 }' "$work/SHA256SUMS")
  if command -v sha256sum >/dev/null 2>&1; then
    actual=$(sha256sum "$work/$1" | awk '{ print $1 }')
  else
    actual=$(shasum -a 256 "$work/$1" | awk '{ print $1 }')
  fi
  if [ -z "$expected" ] || [ "$expected" != "$actual" ]; then
    fail "the download is damaged or is not the published file. Try again."
  fi
}

# Whether the program at $1 itself is running; another copy of Oolha elsewhere
# doesn't count and is left alone.
running() {
  if [ "$system" = mac ]; then
    ps -axo comm= | grep -Fxq "$1"
  else
    for process in /proc/[0-9]*/exe; do
      [ "$(readlink "$process" 2>/dev/null)" != "$1" ] || return 0
    done
    return 1
  fi
}

# Asks the program at $1 to quit, and waits for it.
quit_running() {
  running "$1" || return 0
  say "Closing the running Oolha…"
  "$1" quit >/dev/null 2>&1 || fail "it is busy. Finish your dictation or quit it, then try again."
  tries=0
  while running "$1"; do
    tries=$((tries + 1))
    [ "$tries" -lt 40 ] || fail "it is still open. Quit it, then try again."
    sleep 1
  done
}

mac_folder() {
  if [ -n "${OOLHA_FOLDER:-}" ]; then
    printf '%s' "$OOLHA_FOLDER"
  elif [ -w /Applications ]; then
    printf /Applications
  else
    printf '%s/Applications' "$HOME"
  fi
}

install_mac() {
  [ "$(uname -m)" = arm64 ] || [ "$(sysctl -n hw.optional.arm64 2>/dev/null || true)" = 1 ] ||
    fail "this needs a Mac with Apple silicon (M1 or newer)."
  [ "$(sw_vers -productVersion | cut -d. -f1)" -ge 15 ] || fail "this needs macOS 15 or later."
  folder=$(mac_folder)
  app="$folder/Oolha.app"
  fetch Oolha-macos-arm64.zip
  ditto -x -k "$work/Oolha-macos-arm64.zip" "$work/new"
  codesign --verify --deep --strict "$work/new/Oolha.app" 2>/dev/null ||
    fail "the downloaded app is damaged. Try again."
  quit_running "$app/Contents/MacOS/oolha"
  mkdir -p "$folder"
  if [ -e "$app" ]; then
    mv "$app" "$work/old.app" || fail "the old version in $folder could not be replaced."
  fi
  if ! ditto "$work/new/Oolha.app" "$app"; then
    rm -rf "$app"
    [ ! -e "$work/old.app" ] || mv "$work/old.app" "$app"
    fail "it could not be copied to $folder."
  fi
  say "Oolha is installed in $folder."
  [ -n "${OOLHA_NO_OPEN:-}" ] || open "$app"
  say "Allow the microphone and Accessibility when it asks."
}

uninstall_mac() {
  app="$(mac_folder)/Oolha.app"
  [ -e "$app" ] || fail "it is not in $(mac_folder)."
  quit_running "$app/Contents/MacOS/oolha"
  rm -rf "$app"
  say "Oolha is removed. Your settings, history and models are still in"
  say "$HOME/Library/Application Support/oolha."
}

# Names the system libraries the program at $1 can't find, and how to get them.
missing_libraries() {
  missing=$(ldd "$1" 2>/dev/null | awk '/not found/ { print $1 }' | sort -u)
  if ! { ldconfig -p 2>/dev/null || /sbin/ldconfig -p 2>/dev/null; } | grep -q 'libvulkan\.so\.1'; then
    missing="$missing libvulkan.so.1"
  fi
  [ -n "$(printf %s "$missing" | tr -d ' ')" ] || return 0
  say ""
  say "Oolha still needs these system libraries:"
  for library in $missing; do say "  $library"; done
  if command -v apt-get >/dev/null 2>&1; then
    say "On Ubuntu or Debian: sudo apt install libasound2t64 libvulkan1 mesa-vulkan-drivers libxkbcommon-x11-0 libopenblas0"
    say "(Debian 12 calls the first one libasound2.)"
  elif command -v dnf >/dev/null 2>&1; then
    say "On Fedora: sudo dnf install alsa-lib vulkan-loader mesa-vulkan-drivers libxkbcommon-x11 openblas"
  elif command -v pacman >/dev/null 2>&1; then
    say "On Arch: sudo pacman -S --needed alsa-lib vulkan-icd-loader libxkbcommon-x11 openblas openssl-3"
  fi
}

install_linux() {
  [ "$(uname -m)" = x86_64 ] || fail "this needs a 64-bit Intel or AMD computer (x86_64)."
  [ "$(id -u)" != 0 ] || fail "run this as yourself, not as root."
  [ ! -r /proc/cpuinfo ] || grep -qw avx2 /proc/cpuinfo ||
    fail "this needs a processor with AVX2 (2013 or newer)."
  glibc=$(getconf GNU_LIBC_VERSION 2>/dev/null | awk '{ print $2 }')
  case "$glibc" in
    2.*) [ "${glibc#2.}" -ge 36 ] || fail "this needs a newer Linux, such as Debian 12 or Ubuntu 24.04." ;;
    *) fail "this needs a Linux with glibc, such as Debian, Ubuntu, Fedora or Arch." ;;
  esac
  folder="$HOME/.local/opt/oolha"
  bin="$HOME/.local/bin"
  menu="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
  fetch oolha-linux-x64.tar.gz
  mkdir -p "$work/new"
  tar -xzf "$work/oolha-linux-x64.tar.gz" -C "$work/new"
  [ -x "$work/new/oolha/oolha" ] || fail "the downloaded file is not what was expected."
  quit_running "$folder/oolha"
  mkdir -p "$HOME/.local/opt" "$bin" "$menu"
  # Copied beside the old one first, so a full disk never leaves half a copy.
  rm -rf "$folder.new"
  cp -R "$work/new/oolha" "$folder.new"
  rm -rf "$folder"
  mv "$folder.new" "$folder"
  # What an update made in the app may have left beside it.
  rm -rf "$HOME/.local/opt/.Oolha-update-"*
  if [ ! -e "$bin/oolha" ] || [ -L "$bin/oolha" ]; then
    ln -sfn "$folder/oolha" "$bin/oolha"
  else
    say "Left $bin/oolha alone: it is another program."
  fi
  entry="$menu/$id.desktop"
  if [ ! -e "$entry" ] || grep -q '^X-Oolha-Managed=true' "$entry"; then
    cat > "$entry" <<ENTRY
[Desktop Entry]
Type=Application
Name=Oolha
Comment=Speak Egyptian Arabic, type English
Exec="$folder/oolha"
Icon=$id
Terminal=false
Categories=Utility;Accessibility;
StartupWMClass=$id
X-KDE-DBUS-Restricted-Interfaces=org.kde.KWin.ScreenShot2
X-Oolha-Managed=true
ENTRY
  fi
  say "Oolha is installed. Open it from your apps, or run $folder/oolha"
  missing_libraries "$folder/oolha"
  if [ -n "${WAYLAND_DISPLAY:-}" ]; then
    for tool in wl-copy:wl-clipboard wtype:wtype; do
      command -v "${tool%%:*}" >/dev/null 2>&1 || say "To paste on Wayland, also install ${tool##*:}."
    done
  fi
}

uninstall_linux() {
  folder="$HOME/.local/opt/oolha"
  data="${XDG_DATA_HOME:-$HOME/.local/share}"
  [ -e "$folder" ] || fail "it is not in $folder."
  quit_running "$folder/oolha"
  rm -rf "$folder" "$HOME/.local/opt/.Oolha-update-"*
  [ "$(readlink "$HOME/.local/bin/oolha" 2>/dev/null)" != "$folder/oolha" ] || rm -f "$HOME/.local/bin/oolha"
  for entry in "$data/applications/$id.desktop" "${XDG_CONFIG_HOME:-$HOME/.config}/autostart/$id.desktop"; do
    if grep -qs '^X-Oolha-Managed=true' "$entry"; then rm -f "$entry"; fi
  done
  say "Oolha is removed. Your settings, history and models are still in"
  say "$data/oolha."
}

# Everything runs from here, so a script cut off midway does nothing.
main() {
  action=install
  case "${1:-}" in
    '') ;;
    --uninstall) action=uninstall ;;
    *) fail "unknown option $1." ;;
  esac
  case "$(uname -s)" in
    Darwin) system=mac ;;
    Linux) system=linux ;;
    *) fail "on Windows, use the PowerShell command from the site." ;;
  esac
  work=$(mktemp -d "${TMPDIR:-/tmp}/oolha-install.XXXXXX")
  trap 'rm -rf "$work"' EXIT
  trap 'exit 1' HUP INT TERM
  "${action}_$system"
}

main "$@"
