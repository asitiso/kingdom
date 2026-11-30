#!/usr/bin/env bash
set -euo pipefail

cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."

godot_version=4.7.2
engine_zip="Godot_v${godot_version}-stable_linux.x86_64.zip"
engine_checksum=cadd3204e728a35d3f13adb7fd0d7902636b79f6b95c40c265eb73b6c35329e4

if [[ -n "${GODOT_BIN:-}" ]]; then
    godot="$GODOT_BIN"
else
    scratch="$(mktemp -d)"
    archive="$scratch/$engine_zip"
    godot="$scratch/${engine_zip%.zip}"
    trap 'rm -f -- "$archive" "$godot"; rmdir -- "$scratch"' EXIT
    curl -fsSL --retry 3 -o "$archive" \
        "https://github.com/godotengine/godot-builds/releases/download/${godot_version}-stable/$engine_zip"
    printf '%s  %s\n' "$engine_checksum" "$archive" | sha256sum --check --status
    unzip -q "$archive" -d "$scratch"
    chmod +x "$godot"
fi

if [[ "$("$godot" --version)" != "$godot_version".stable.* ]]; then
    printf 'Godot %s stable is required for the bundled Web template.\n' "$godot_version" >&2
    exit 1
fi

mkdir -p dist
"$godot" --headless --editor --path . --import
"$godot" --headless --path . --export-release Web dist/index.html
for output in index.html index.js index.pck index.wasm; do
    test -s "dist/$output"
done
cp tools/web-template/LICENSE.txt dist/godot-license.txt
cp tools/web-template/COPYRIGHT.txt dist/godot-copyright.txt
