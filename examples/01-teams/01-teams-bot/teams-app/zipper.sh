#!/usr/bin/env bash
set -euo pipefail
# Builds the Teams app package: a zip whose three files sit AT THE ROOT, never in a folder.
#
#   bash teams-app/zipper.sh [output.zip]
#
# Start from manifest.example.json: copy it to manifest.json, replace `<bot id>` and the
# `<...>` placeholders, and bump `version` for every update. The zip is written next to this
# script; `zip` is not assumed, python3 builds the archive instead.
cd "$(dirname "$0")"
output="${1:-orkeon-host.zip}"

if [ ! -f manifest.json ]; then
  echo "missing: manifest.json" >&2
  echo "copy manifest.example.json to manifest.json and fill in the <...> placeholders" >&2
  exit 1
fi
for f in color.png outline.png; do
  [ -f "$f" ] || { echo "missing: $f" >&2; exit 1; }
done

rm -f "$output"
python3 -I - "$output" <<'PY'
import sys
import zipfile

output = sys.argv[1]
with zipfile.ZipFile(output, "w", zipfile.ZIP_DEFLATED) as z:
    for name in ("manifest.json", "color.png", "outline.png"):
        z.write(name, name)  # arcname = the file name alone: nothing is nested
with zipfile.ZipFile(output) as z:
    print(f"{output}: {len(z.namelist())} files, at the root: {', '.join(z.namelist())}")
PY
