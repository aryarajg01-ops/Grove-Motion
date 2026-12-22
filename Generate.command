#!/bin/bash
set -eu
cd "$(dirname "$0")"
printf 'Describe your video and press Return\n'
IFS= read -r prompt
folder="$HOME/Movies/Grove Motion"
mkdir -p "$folder"
file="$folder/AI-$(uuidgen).mp4"
.venv/bin/python -u generate.py "$prompt" "$file" 320 8 "$RANDOM"
open "$file"
