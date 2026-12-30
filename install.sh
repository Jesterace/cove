#!/usr/bin/env bash
# Cove: glass islands and dock for KDE Plasma 6.
# First run: saves the current panels, then replaces the top and bottom ones.
# Later runs: only update the files and keep the panels as they are.
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
data="${XDG_DATA_HOME:-$HOME/.local/share}"
conf="${XDG_CONFIG_HOME:-$HOME/.config}"
cache="${XDG_CACHE_HOME:-$HOME/.cache}"
state="${XDG_STATE_HOME:-$HOME/.local/state}/cove"

[[ $EUID -ne 0 ]] || { echo "Run this as your normal user, without sudo." >&2; exit 1; }
[[ -d "$here/dist" ]] || { echo "The dist folder is missing." >&2; exit 1; }
qdbus="$(command -v qdbus6 || command -v qdbus-qt6 || command -v qdbus || true)"
[[ -n "$qdbus" ]] || { echo "qdbus was not found." >&2; exit 1; }
"$qdbus" org.kde.plasmashell /PlasmaShell >/dev/null 2>&1 || { echo "Plasma is not running." >&2; exit 1; }

first=0
if [[ ! -d "$state/backup" ]]; then
  first=1
  rm -rf "$state/backup.tmp"
  mkdir -p "$state/backup.tmp"
  for f in plasma-org.kde.plasma.desktop-appletsrc plasmashellrc plasmarc plasmaparc; do
    [[ ! -f "$conf/$f" ]] || cp -p "$conf/$f" "$state/backup.tmp/"
  done
  mv "$state/backup.tmp" "$state/backup"
fi
echo "Backup of your panels: $state/backup"

echo "Copying files."
put() { mkdir -p "$(dirname "$2")"; rm -rf "$2.new"; cp -r "$1" "$2.new"; rm -rf "$2"; mv "$2.new" "$2"; }
for w in "$here"/dist/plasmoids/*; do put "$w" "$data/plasma/plasmoids/${w##*/}"; done
put "$here/dist/desktoptheme/cove" "$data/plasma/desktoptheme/cove"
put "$here/dist/fonts" "$data/fonts/cove"
fc-cache "$data/fonts" || true
rm -f "$cache"/plasma_theme_cove*.kcache
sync -f "$data"

# The island shows volume, brightness and the like, so Plasma's own pop-up on the screen goes off.
kwriteconfig6 --file plasmarc --group OSD --key Enabled --type bool false
[[ $first -eq 0 ]] || kwriteconfig6 --file plasmarc --group Theme --key name cove

. "$here/tools/plasma.sh"
script() { "$qdbus" org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "$1" 2>&1 || true; }
wait_plasma() {
  for _ in $(seq 90); do
    sleep 1
    [[ "$(script 'print("ready " + panels().length)')" != *ready* ]] || { sleep 2; return 0; }
  done
}
restart_plasma() { stop_plasma; start_plasma; }
fail() { echo "$1" >&2; echo "Run ./undo.sh to go back." >&2; exit 1; }

echo "Restarting the panels. This can take a minute."
if [[ $first -eq 1 ]]; then
  restart_plasma
  wait_plasma
  result="$(script "$(sed "s|@DATA@|$data|" "$here/tools/layout.js")")"
  [[ "$result" == *COVE_OK* ]] || fail "The panels could not be set up: $result"
  sleep 2
fi
# Notifications move from the tray to the island.
result="$(script "$(cat "$here/tools/tray.js")")"
[[ "$result" == *COVE_TRAY\ [1-9]* ]] || fail "The tray could not be changed: $result"
sleep 2
restart_plasma
wait_plasma
# After the restart, because only then Plasma knows a widget that is new in this version.
result="$(script "$(cat "$here/tools/dock.js")")"
[[ "$result" == *COVE_DOCK\ [0-9]* ]] || echo "The dock keeps working, but without animations: $result" >&2
# The style picker is added once, so it stays away after you remove it.
add=yes; [[ ! -e "$state/styles-added" ]] || add=no
result="$(script "$(sed "s|@ADD@|$add|" "$here/tools/styles.js")")"
if [[ "$result" == *COVE_STYLES\ [0-9]* ]]; then touch "$state/styles-added"; else echo "The style picker could not be added: $result" >&2; fi
# The media island too.
add=yes; [[ ! -e "$state/media-added" ]] || add=no
result="$(script "$(sed "s|@ADD@|$add|" "$here/tools/media.js")")"
if [[ "$result" == *COVE_MEDIA\ [0-9]* ]]; then touch "$state/media-added"; else echo "The media island could not be added: $result" >&2; fi
echo "Done. ./undo.sh brings your previous panels back."
