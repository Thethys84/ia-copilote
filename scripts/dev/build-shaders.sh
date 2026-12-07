#!/usr/bin/env bash
# Compile shaders/*.vert and *.frag into the .qsb files the widget loads. Run it after each change to a shader.
set -euo pipefail
cd "$(dirname "$0")/../../shaders"
# SceneCommon.frag is only included by others.
for f in *.vert *.frag; do [ "$f" = SceneCommon.frag ] || /usr/lib/qt6/bin/qsb --qt6 -o "$f.qsb" "$f"; done
