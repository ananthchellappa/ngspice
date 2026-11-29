#!/bin/sh
# F10: `.lib <file> <section>` reads the include lines of every section of the file.
#
#     NGSPICE=/path/to/ngspice ./f10_lib_reads_every_section.sh
#
# Loads one sky130 nfet twice: through sky130.lib.spice as shipped, and through a
# copy of that file that holds only the tt section (written into a scratch
# folder, with its include lines made absolute).  Prints the time and the peak
# memory of both and whether every printed value is the same.
set -u
HERE=$(cd "$(dirname "$0")" && pwd) || exit 2
NG=${NGSPICE:-/home/analog/opx_spike/bin/ngspice_v53}
C=/home/analog/dev/xschem-claude/sky130A/models/libs.tech/combined
LIB=$C/sky130.lib.spice
GREP=/usr/bin/grep; [ -x "$GREP" ] || GREP=grep
[ -x "$NG" ] || { echo "no ngspice at $NG (set NGSPICE)"; exit 2; }
[ -x /usr/bin/time ] || { echo "/usr/bin/time is needed"; exit 2; }
W=$(mktemp -d "${TMPDIR:-/tmp}/ngreq_f10.XXXXXX") || exit 2
trap 'rm -rf "$W"' EXIT
mkdir -p "$W/home"
awk -v C="$C" '
  tolower($1) == ".lib" && tolower($2) == "tt" && NF == 2 { on = 1 }
  on { if (tolower($1) == ".include") { p = $2; gsub(/"/, "", p); if (p !~ /^\//) p = C "/" p; print ".include " p } else print }
  on && tolower($1) == ".endl" { exit }' "$LIB" > "$W/tt_only.lib.spice"
cp "$HERE/f3_full_library.spice" "$W/full.spice"
sed "s#^\.lib .*#.lib $W/tt_only.lib.spice tt#" "$HERE/f3_full_library.spice" > "$W/one.spice"
one() {     # $1 deck name without .spice
    ( cd "$W" && HOME="$W/home" /usr/bin/time -f '%e s, %M KB peak' -o "$1.time" \
        env -u DISPLAY timeout 300 "$NG" -b "$1.spice" > "$1.out" 2> "$1.err" )
    echo "$(cat "$W/$1.time" | tail -n 1), $($GREP -c ' = ' "$W/$1.out") values"
}
echo "sections in the library file: $($GREP -ci '^\.lib ' "$LIB"); include lines: $($GREP -ci '^\.include' "$LIB") in all, $($GREP -c '^\.include' "$W/tt_only.lib.spice") in tt"
echo "as shipped:       $(one full)"
echo "tt section only:  $(one one)"
$GREP ' = ' "$W/full.out" > "$W/full.val"; $GREP ' = ' "$W/one.out" > "$W/one.val"
if [ -s "$W/full.val" ] && cmp -s "$W/full.val" "$W/one.val"; then echo "values: identical"; else echo "values: DIFFERENT or none"; fi
