#!/usr/bin/env bash
# Run a corrected Linux simulator, or compare it with the original renderer.
set -euo pipefail
usage() {
    echo "usage: run.sh --single SIM OUTPUT_DIR [DEJAVU_FONT]"
    echo "       run.sh BEFORE_SIM AFTER_SIM OUTPUT_DIR [DEJAVU_FONT]"
    exit 1
}

SINGLE=0
if [[ "${1:-}" = --single ]]; then
    SINGLE=1
    shift
    [[ $# -ge 2 && $# -le 3 ]] || usage
else
    [[ $# -ge 3 && $# -le 4 ]] || usage
    BEFORE="$(realpath "$1")"
    shift
fi
AFTER="$(realpath "$1")"
mkdir -p "$2"
OUT="$(realpath "$2")"
FONT="${3:-/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf}"
HERE="$(cd "$(dirname "$0")" && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
mkdir "$WORK/project"
cp "$HERE/"{main,config}.lua "$WORK/project/"
python3 "$HERE/make_fonts.py" "$FONT" "$WORK/project"

capture() {
    local label="$1" sim="$2"
    mkdir -p "$OUT/$label" "$WORK/$label/.Solar2D/Sandbox/project"
    printf 'h=600\ntitle=project\nw=640\nx=0\ny=0\n' > "$WORK/$label/.Solar2D/Sandbox/project/app.conf"
    HOME="$WORK/$label" LIBGL_ALWAYS_SOFTWARE=1 ALSOFT_DRIVERS=null \
        timeout 45s xvfb-run -a -s '-screen 0 720x720x24 +extension GLX +render -noreset' \
        "$sim" "$WORK/project/main.lua" > "$OUT/$label/simulator.log" 2>&1
    grep -q '^\[TEXT\] done' "$OUT/$label/simulator.log"
    find "$WORK/$label/.Solar2D/Sandbox" -type f -name '*.png' -exec cp {} "$OUT/$label/" \;
}

if [[ "$SINGLE" = 1 ]]; then
    capture after "$AFTER"
    python3 "$HERE/check.py" --single "$OUT/after" "$WORK/project" | tee "$OUT/measurements.txt"
else
    capture before "$BEFORE"
    capture after "$AFTER"
    python3 "$HERE/check.py" "$OUT" "$WORK/project" | tee "$OUT/measurements.txt"
fi
