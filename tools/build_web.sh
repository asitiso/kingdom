#!/usr/bin/env bash
set -euo pipefail

cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
root="$(pwd -P)"
mkdir -p dist
scratch="$(mktemp -d "$root/dist/.web-build.XXXXXXXX")"
cleanup() {
    if [[ "$scratch" == "$root/dist/.web-build."???????? && ! -L "$scratch" ]]; then
        rm -rf -- "$scratch"
    fi
}
trap cleanup EXIT

godot_version=4.7.2
engine_zip="Godot_v${godot_version}-stable_linux.x86_64.zip"
engine_checksum=cadd3204e728a35d3f13adb7fd0d7902636b79f6b95c40c265eb73b6c35329e4

if [[ -n "${GODOT_BIN:-}" ]]; then
    godot="$GODOT_BIN"
else
    archive="$scratch/$engine_zip"
    godot="$scratch/${engine_zip%.zip}"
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

project="$scratch/project"
mkdir -p "$project/tools/web-template"
cp -R assets data scenes scripts "$project"
cp project.godot export_presets.cfg default_bus_layout.tres "$project"
cp tools/web-template/web_nothreads_release.zip "$project/tools/web-template"

# Recompress the previously optimized backdrops in the isolated Web build.
find "$project/assets/backdrops" -type f -name '*.webp.import' \
    -exec sed -i -E 's|^compress/lossy_quality=0\.96\r?$|compress/lossy_quality=0.90|' {} +

"$godot" --headless --editor --path "$project" --import
generated="$scratch/export"
mkdir -p "$generated"
"$godot" --headless --path "$project" --export-release Web "$generated/index.html"
for output in index.html index.js index.pck index.wasm; do
    test -s "$generated/$output"
done
node tools/prepare_web_release.mjs "$generated" "$root/dist"
cp tools/web-template/LICENSE.txt dist/godot-license.txt
cp tools/web-template/COPYRIGHT.txt dist/godot-copyright.txt
