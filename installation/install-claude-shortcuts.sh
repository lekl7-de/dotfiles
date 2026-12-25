#!/usr/bin/env bash

# --------------------------------------------------
# Claude Code Verknüpfungen installieren
# --------------------------------------------------
# 1. Desktop-Eintrag "Claude": öffnet ein Terminal und startet Claude Code
#    in ~/Documents
# 2. Nemo-Aktion "Open in Claude": startet Claude Code im angeklickten bzw.
#    aktuell geöffneten Ordner
#
# Voraussetzungen: gnome-terminal, Claude Code unter ~/.local/bin/claude,
# Nemo (nur für die Aktion)
#
# Vorhandene, abweichende Dateien werden als <name>.bak.<zeitstempel> gesichert.

# --------------------------------------------------
# Sicherheit & Umgebung
# --------------------------------------------------
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

# --------------------------------------------------
# Verzeichnisse
# --------------------------------------------------
DATA_DIR="${XDG_DATA_HOME:-$HOME/.local/share}"
APP_DIR="$DATA_DIR/applications"
ICON_DIR="$DATA_DIR/icons/hicolor/scalable/apps"
ACTION_DIR="$DATA_DIR/nemo/actions"
WORK_DIR="$HOME/Documents"
CLAUDE="$HOME/.local/bin/claude"

# --------------------------------------------------
# Funktionen
# --------------------------------------------------
# install_file <ziel> <rechte>   (Inhalt kommt über stdin)
install_file() {
  local dest="$1" mode="$2" name tmp="$TMP_DIR/file"
  name="$(basename -- "$dest")"
  cat > "$tmp"

  if [[ -f "$dest" ]] && cmp -s -- "$tmp" "$dest"; then
    echo "✔ $name (aktuell)"
  else
    if [[ -e "$dest" || -L "$dest" ]]; then
      mv -- "$dest" "$dest.bak.$(date +%Y%m%d-%H%M%S)"
      echo "💾 $name gesichert"
    fi
    cp -- "$tmp" "$dest"
    echo "➕ $name"
  fi
  chmod "$mode" -- "$dest"
}

mkdir -p "$APP_DIR" "$ICON_DIR" "$ACTION_DIR" "$WORK_DIR"

# --------------------------------------------------
# Desktop-Eintrag
# --------------------------------------------------
install_file "$ICON_DIR/claude-code.svg" 644 < "$SCRIPT_DIR/claude-code.svg"

install_file "$APP_DIR/claude-documents.desktop" 644 <<EOF
[Desktop Entry]
Type=Application
Name=Claude
Comment=Claude Code im Ordner Documents starten
Exec=gnome-terminal --working-directory=$WORK_DIR -- /usr/bin/bash -lc $CLAUDE
Icon=claude-code
Terminal=false
Categories=Development;
EOF

# --------------------------------------------------
# Nemo-Aktion
# --------------------------------------------------
install_file "$ACTION_DIR/open-here.sh" 755 <<'EOF'
#!/bin/bash
# usage: open-here.sh PARENT_DIR [SELECTED_DIR]
# the terminal closes as soon as claude exits
# ~/.local/bin is where claude lives; a bash login shell does not add it by itself
exec gnome-terminal --working-directory="${2:-$1}" -- bash -l -i -c 'PATH="$HOME/.local/bin:$PATH"; exec claude'
EOF

install_file "$ACTION_DIR/11_open-in-claude.nemo_action" 644 <<'EOF'
[Nemo Action]
Name=Open in Claude
Comment=Open in Claude
Exec=<open-here.sh %P %F>
Icon-Name=utilities-terminal
Selection=any
Extensions=dir;
Quote=double
EOF

# --------------------------------------------------
# Hinweise
# --------------------------------------------------
command -v gnome-terminal &>/dev/null || echo "⚠ gnome-terminal fehlt - ohne startet keine der beiden Verknüpfungen."
[[ -x "$CLAUDE" ]] || echo "⚠ Claude Code nicht gefunden ($CLAUDE)."
command -v nemo &>/dev/null || echo "⚠ Nemo ist nicht installiert - die Aktion greift erst, wenn Nemo da ist."

echo "📂 Claude Code Verknüpfungen installiert"
