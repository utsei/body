#!/usr/bin/env bash
set -euo pipefail

release="${GODOT_VERSION}-stable"
base="https://github.com/godotengine/godot-builds/releases/download/$release"
editor_dir="$RUNNER_TEMP/godot"
if [[ "$RUNNER_OS" == macOS ]]; then
  editor="Godot_v${release}_macos.universal.zip"
else
  editor="Godot_v${release}_linux.x86_64.zip"
fi

curl --fail --location --silent --show-error --retry 3 "$base/$editor" -o "$RUNNER_TEMP/godot.zip"
unzip -q "$RUNNER_TEMP/godot.zip" -d "$editor_dir"
if [[ "$RUNNER_OS" == macOS ]]; then
  echo "$editor_dir/Godot.app/Contents/MacOS" >> "$GITHUB_PATH"
  templates="$HOME/Library/Application Support/Godot/export_templates"
else
  mv "$editor_dir/${editor%.zip}" "$editor_dir/godot"
  echo "$editor_dir" >> "$GITHUB_PATH"
  templates="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates"
fi

if [[ "${1:-}" == "templates" ]]; then
  curl --fail --location --silent --show-error --retry 3 "$base/Godot_v${release}_export_templates.tpz" -o "$RUNNER_TEMP/templates.tpz"
  unzip -q "$RUNNER_TEMP/templates.tpz" -d "$editor_dir"
  mkdir -p "$templates"
  mv "$editor_dir/templates" "$templates/${GODOT_VERSION}.stable"
fi
