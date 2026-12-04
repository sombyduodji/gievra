#!/bin/bash
# Testit siirretyllä kellolla (vuodenvaihde, kesäaika, karkauspäivä):
#   tools/test_at.sh "2027-03-28 12:00" [flutter test -argumentit]
# Muu aikavyöhyke: TZ=Asia/Kolkata tools/test_at.sh …
set -euo pipefail
cd "$(dirname "$0")/.."
[ $# -ge 1 ] || { sed -n "2,4p" "$0"; exit 2; }
lib=$(mktemp -d)
trap 'rm -rf "$lib"' EXIT
# Kellon siirto on pieni C-kirjasto (LD_PRELOAD): tarvitaan C-kääntäjä (yötesti 4.12.: testikoneella ei ollut gcc:tä).
cc=$(command -v gcc || command -v cc || command -v clang || true)
[ -n "$cc" ] || { echo "test_at.sh: C-kääntäjä puuttuu (gcc, cc tai clang). Asenna esim. sudo apt install gcc" >&2; exit 3; }
"$cc" -shared -fPIC -O2 -o "$lib/shift_clock.so" tools/shift_clock.c -ldl
export TZ=${TZ:-Europe/Helsinki}
export GIEVRA_CLOCK_SHIFT=$(($(date -d "$1" +%s) - $(date +%s)))
shift
LD_PRELOAD="$lib/shift_clock.so" flutter test "$@"
