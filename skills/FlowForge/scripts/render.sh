#!/bin/bash
# Render a .drawio file to PNG for visual self-checking.
# Usage: render.sh <file.drawio> [out.png]
# Requires draw.io desktop:
#   macOS    brew install --cask drawio
#   Windows  winget install JGraph.Draw, or the Microsoft Store build (auto-detected)
set -euo pipefail

IN="${1:?usage: render.sh <file.drawio> [out.png]}"
OUT="${2:-${IN%.drawio}.png}"

BIN=""
for candidate in \
    drawio \
    "/Applications/draw.io.app/Contents/MacOS/draw.io" \
    "/c/Program Files/draw.io/draw.io.exe" \
    "/c/Program Files (x86)/draw.io/draw.io.exe" \
    "${LOCALAPPDATA:-/nonexistent}/Programs/draw.io/draw.io.exe"; do
    if command -v "$candidate" >/dev/null 2>&1 || [ -x "$candidate" ]; then
        BIN="$candidate"
        break
    fi
done

# Microsoft Store (MSIX) build. It is absent from PATH, registers no execution
# alias, and "Program Files\WindowsApps" cannot be listed at all — so a glob
# never expands and the loop above cannot see it. Query the package registry
# instead. The folder name carries the version, so it must never be hard-coded.
if [ -z "$BIN" ] && command -v powershell.exe >/dev/null 2>&1; then
    pkg=$(powershell.exe -NoProfile -NonInteractive -Command \
        "(Get-AppxPackage -Name 'draw.io*' | Sort-Object {[version]\$_.Version} | Select-Object -Last 1).InstallLocation" \
        2>/dev/null | tr -d '\r' || true)
    if [ -n "$pkg" ]; then
        root=$(cygpath -u "$pkg" 2>/dev/null || echo "$pkg")
        if [ -x "$root/app/draw.io.exe" ]; then
            BIN="$root/app/draw.io.exe"
        fi
    fi
fi

if [ -z "$BIN" ]; then
    echo "draw.io CLI not found — skip the visual check, or install once with:" >&2
    echo "  macOS:   brew install --cask drawio" >&2
    echo "  Windows: winget install JGraph.Draw" >&2
    exit 2
fi

"$BIN" -x -f png --scale 2 -b 10 -o "$OUT" "$IN" >/dev/null 2>&1 || true

# draw.io can return 0 without writing anything — confirm the PNG really exists
# so the caller never treats a silent failure as a successful render.
if [ ! -s "$OUT" ]; then
    echo "draw.io ran but produced no PNG: $OUT" >&2
    echo "  binary: $BIN" >&2
    exit 3
fi

echo "$OUT"
