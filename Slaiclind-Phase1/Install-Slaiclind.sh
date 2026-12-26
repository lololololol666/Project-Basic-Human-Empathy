#!/usr/bin/env bash
set -euo pipefail
src="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
dest="${SLAICLIND_HOME:-$HOME/Slaiclind}"
if [[ $(id -u) == 0 ]]; then echo 'Do not run this installer with sudo or as root.'; exit 1; fi
if ! command -v python3 >/dev/null || ! python3 -c 'import sys, sqlite3; assert sys.version_info >= (3,10)' 2>/dev/null; then echo 'Python 3.10+ with SQLite is required. No packages were installed.'; exit 1; fi
printf 'Installing Slaiclind Phase 1 in %s\n' "$dest"
mkdir -p "$dest/data" "$dest/app" "$dest/windows"
if [[ "$(cd "$dest" && pwd)" != "$src" ]]; then
  cp -R "$src/app/." "$dest/app/"
  cp -R "$src/windows/." "$dest/windows/"
  cp "$src/Start-Slaiclind.sh" "$src/Start-Terminal.sh" "$src/Start-Link-Test.sh" "$src/README.txt" "$dest/"
fi
chmod u+x "$dest/Start-Slaiclind.sh" "$dest/Start-Terminal.sh" "$dest/Start-Link-Test.sh"
export SLAICLIND_HOME="$dest"
python3 "$dest/app/game.py" init
python3 "$dest/app/game.py" export-windows
printf '\nInstallation complete. No packages, firewall rules or system settings changed.\nStart with: bash "%s/Start-Slaiclind.sh"\nWindows kit: %s/Windows-Setup.zip\n' "$dest" "$dest"
