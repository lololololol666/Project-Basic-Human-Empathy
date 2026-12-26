#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"
export SLAICLIND_HOME="$PWD"
exec python3 app/game.py dashboard "$@"
