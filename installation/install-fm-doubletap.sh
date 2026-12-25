#!/usr/bin/env bash

# --------------------------------------------------
# Meta+E: Nemo einmal mittig, zweimal nebeneinander (KDE Plasma 6)
# --------------------------------------------------
# Installiert das KWin-Skript aus config/kwin/fm-doubletap samt systemd-User-Unit
# und legt Meta+E darauf um. Wer die Taste vorher hatte (z.B. Dolphin), wird
# gemerkt und bekommt sie beim Entfernen zurück.
#
# Voraussetzungen: KDE Plasma 6, Nemo
#
# Aufruf:
#   ./install-fm-doubletap.sh              installieren / aktualisieren
#   ./install-fm-doubletap.sh --uninstall  entfernen, Meta+E zurückgeben

# --------------------------------------------------
# Sicherheit & Umgebung
# --------------------------------------------------
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="$(cd "$SCRIPT_DIR/../config" && pwd)"

ID=fm-doubletap
META_E=268435525 # Qt::META | Qt::Key_E
UNIT_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/$ID"
STATE_FILE="$STATE_DIR/previous-shortcut" # Zeile: <komponente> <aktion> <anzahl> <tasten...>

# --------------------------------------------------
# Funktionen
# --------------------------------------------------
require() {
  local cmd
  for cmd in "$@"; do
    command -v "$cmd" &>/dev/null || { echo "✘ $cmd fehlt" >&2; exit 1; }
  done
}

accel() {
  busctl --user call org.kde.kglobalaccel /kglobalaccel org.kde.KGlobalAccel "$@"
}

# keys_of <komponente> <aktion>   -> "<anzahl> <tasten...>"
keys_of() {
  accel shortcut as 4 "$1" "$2" "$1" "$2" | cut -d' ' -f2-
}

# set_keys <komponente> <aktion> <anzahl> <tasten...>
set_keys() {
  local component="$1" action="$2"
  shift 2
  accel setForeignShortcut asai 4 "$component" "$action" "$component" "$action" "$@" >/dev/null
}

kwin_scripting() {
  qdbus6 org.kde.KWin /Scripting "org.kde.kwin.Scripting.$1" "${@:2}"
}

# Meta+E freigeben und den bisherigen Besitzer merken
release_meta_e() {
  local count component action old keys=() remaining=() key
  # Ausgabe: as 4 "<komponente>" "<aktion>" "..." "..."  bzw.  as 0
  read -r _ count component action _ <<<"$(accel action i "$META_E")"
  [[ "$count" != 0 ]] || return 0
  component="${component//\"/}"
  action="${action//\"/}"
  [[ "$component/$action" != "kwin/$ID" ]] || return 0

  old="$(keys_of "$component" "$action")"
  mkdir -p "$STATE_DIR"
  echo "$component $action $old" > "$STATE_FILE"

  read -ra keys <<<"$old"
  for key in "${keys[@]:1}"; do
    [[ "$key" == "$META_E" ]] || remaining+=("$key")
  done
  set_keys "$component" "$action" "${#remaining[@]}" "${remaining[@]}"
  echo "➖ Meta+E von $component gelöst"
}

install() {
  require nemo kpackagetool6 kwriteconfig6 qdbus6 busctl

  mkdir -p "$UNIT_DIR"
  cp -- "$CONFIG_DIR/systemd/user/$ID@.service" "$UNIT_DIR/"
  systemctl --user daemon-reload

  kwin_scripting unloadScript "$ID" >/dev/null
  local mode=--install
  if kpackagetool6 --type=KWin/Script --show "$ID" &>/dev/null; then mode=--upgrade; fi
  kpackagetool6 --type=KWin/Script "$mode" "$CONFIG_DIR/kwin/$ID" >/dev/null

  release_meta_e
  kwriteconfig6 --file kwinrc --group Plugins --key "${ID}Enabled" true
  qdbus6 org.kde.KWin /KWin reconfigure
  kwin_scripting start
  sleep 1
  set_keys kwin "$ID" 1 "$META_E"

  if [[ "$(keys_of kwin "$ID")" != "1 $META_E" ]]; then
    echo "✘ Meta+E konnte nicht zugewiesen werden - bitte in den Systemeinstellungen prüfen." >&2
    exit 1
  fi
  echo "✔ Installiert. Meta+E einmal = mittig, zweimal = nebeneinander."
}

uninstall() {
  require kpackagetool6 kwriteconfig6 qdbus6 busctl

  kwriteconfig6 --file kwinrc --group Plugins --key "${ID}Enabled" --delete
  kwin_scripting unloadScript "$ID" >/dev/null
  qdbus6 org.kde.KWin /KWin reconfigure
  kpackagetool6 --type=KWin/Script --remove "$ID" &>/dev/null || true
  accel unregister ss kwin "$ID" >/dev/null

  if [[ -f "$STATE_FILE" ]]; then
    local saved=()
    read -ra saved < "$STATE_FILE" # <komponente> <aktion> <anzahl> <tasten...>
    set_keys "${saved[@]}"
    rm -r -- "$STATE_DIR"
    echo "➕ Meta+E wieder an ${saved[0]}"
  fi

  rm -f -- "$UNIT_DIR/$ID@.service"
  systemctl --user daemon-reload
  echo "✔ Entfernt."
}

# --------------------------------------------------
# Start
# --------------------------------------------------
case "${1:-}" in
  "") install ;;
  --uninstall) uninstall ;;
  -h|--help) sed -n '3,14p' "$0" | sed 's/^# \{0,1\}//' ;;
  *) echo "Unbekannte Option: $1" >&2; exit 1 ;;
esac
