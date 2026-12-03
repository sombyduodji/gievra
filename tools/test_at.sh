#!/bin/bash
# Testit siirretyllä kellolla (vuodenvaihde, kesäaika, karkauspäivä):
#   tools/test_at.sh "2027-03-28 12:00" [flutter test -argumentit]
# Muu aikavyöhyke: TZ=Asia/Kolkata tools/test_at.sh …
set -euo pipefail
cd "$(dirname "$0")/.."
[ $# -ge 1 ] || { sed -n "2,4p" "$0"; exit 2; }
lib=$(mktemp -d)
trap 'rm -rf "$lib"' EXIT
gcc -shared -fPIC -O2 -o "$lib/shift_clock.so" tools/shift_clock.c -ldl
export TZ=${TZ:-Europe/Helsinki}
export GIEVRA_CLOCK_SHIFT=$(($(date -d "$1" +%s) - $(date +%s)))
shift
LD_PRELOAD="$lib/shift_clock.so" flutter test "$@"
