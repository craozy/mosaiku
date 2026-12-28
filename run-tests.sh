#!/usr/bin/env bash
# todas las pruebas que no necesitan pantalla, cada archivo en su proceso
cd "$(dirname "$0")" || exit 1
ps=(); for f in tests/test_*.py; do python3 -W ignore::ResourceWarning "$f" "$@" > "/tmp/mosaiku-$(basename "$f").$$" 2>&1 & ps+=($!:"$f"); done
bad=0; for p in "${ps[@]}"; do wait "${p%%:*}" || bad=1; f=/tmp/mosaiku-$(basename "${p#*:}").$$; tail -n 40 "$f"; done
exit $bad
