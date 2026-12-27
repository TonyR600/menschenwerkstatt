#!/bin/sh
# Batch mode on Linux, macOS and Git Bash: ./menschen.sh help
# GODOT may name the program file of Godot 4.8.
here=$(cd "$(dirname "$0")" && pwd)
export MENSCHEN_FROM="$(pwd)"
exec "${GODOT:-godot}" --path "$here/app" --windowed --resolution 64x64 --position -4000,-4000 --audio-driver Dummy --disable-vsync -s cli/run.gd -- "$@"
