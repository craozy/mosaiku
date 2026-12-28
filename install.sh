#!/usr/bin/env bash
# Instala Mosaiku desde esta carpeta. Nada cambia hasta que lo confirmas.
#   ./install.sh            con preguntas
#   ./install.sh --yes      con lo recomendado, sin preguntas
#   ./install.sh --dry-run  solo dice lo que haría
set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
if ! command -v python3 >/dev/null; then
  command -v pacman >/dev/null || { echo "Mosaiku funciona en Arch y derivados." >&2; exit 1; }
  sudo pacman -S --needed --noconfirm python
fi
PYTHONPATH="$here" exec python3 -P -m mosaiku install "$@"
