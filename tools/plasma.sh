# Stop and start the Plasma panels. Sourced by the other scripts.
unit=plasma-plasmashell.service
use_unit=0

plasma_running() { ps -u "$UID" -o stat=,comm= | grep -qE '^[^Z][^ ]* +plasmashell$'; }

stop_plasma() {
  if systemctl --user is-active --quiet "$unit" 2>/dev/null; then
    use_unit=1
    systemctl --user stop "$unit"
  else
    kquitapp6 plasmashell 2>/dev/null || pkill -TERM -u "$UID" -x plasmashell || true
  fi
  for _ in $(seq 40); do plasma_running || return 0; sleep 0.25; done
  echo "Plasma did not stop." >&2
  start_plasma # never leave the desktop without panels
  return 1
}

start_plasma() {
  if [[ $use_unit -eq 1 ]]; then systemctl --user start "$unit"; else setsid plasmashell >/dev/null 2>&1 & fi
}
