#!/bin/sh
# Fetch the public ROM dumps and convert them into roms/*.hex (git-ignored).
set -e
here=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
git clone -q --depth 1 https://github.com/larsbrinkhoff/terminal-simulator "$tmp/ts"
git clone -q --depth 1 https://github.com/fritzm/vt52 "$tmp/fm"
python3 -I "$here/tools/make_roms.py" "$tmp/ts/vt52/rom" "$tmp/fm/data/vt52rom.dat" "$here/roms"
rm -rf "$tmp"
