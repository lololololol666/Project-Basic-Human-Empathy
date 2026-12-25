#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"
printf 'Enter the Bazzite Radmin IPv4 address (26.x.x.x): '
read -r ip
exec python3 app/game.py link-test --ip "$ip"
