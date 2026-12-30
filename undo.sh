#!/usr/bin/env bash
# Puts back the panels and Plasma style from before Cove, and removes Cove.
set -euo pipefail
data="${XDG_DATA_HOME:-$HOME/.local/share}"
conf="${XDG_CONFIG_HOME:-$HOME/.config}"
state="${XDG_STATE_HOME:-$HOME/.local/state}/cove"
[[ -d "$state/backup" ]] || { echo "No backup found in $state/backup" >&2; exit 1; }

. "$(dirname "${BASH_SOURCE[0]}")/tools/plasma.sh"
stop_plasma
for f in plasma-org.kde.plasma.desktop-appletsrc plasmashellrc plasmarc plasmaparc; do
  if [[ -f "$state/backup/$f" ]]; then cp -p "$state/backup/$f" "$conf/$f"; else rm -f "$conf/$f"; fi
done
python3 "$data/plasma/plasmoids/io.github.jesterace.cove.styles/contents/scripts/titlebars.py" restore 2>/dev/null || true
python3 "$data/plasma/plasmoids/io.github.jesterace.cove.styles/contents/scripts/appcolors.py" restore 2>/dev/null || true
rm -rf "$data"/plasma/plasmoids/io.github.jesterace.cove.{center,spaces,quick,dock,styles,media} "$data/plasma/desktoptheme/cove" "$data"/plasma/desktoptheme/cove-bb-* "$data/fonts/cove"
rm -f "$state/styles-added" "$state/media-added" "$state/titlebars.json" "$state/appcolors.json"
rm -rf "${XDG_CACHE_HOME:-$HOME/.cache}/cove" # weather and calendar copies
mv "$state/backup" "$state/restored-$(date +%Y%m%d-%H%M%S)"
start_plasma
echo "Your previous panels are back."
