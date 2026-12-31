#!/bin/sh
# Builds the container's root folder. In real life Docker does this by unpacking an image;
# the runtime is only handed the finished folder.
set -e
ROOT=/tmp/plaster-box
here=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$ROOT"
mountpoint -q "$ROOT" || mount -t tmpfs none "$ROOT"
mkdir -p "$ROOT/bin" "$ROOT/etc" "$ROOT/tmp"
cc -static -O1 -o "$ROOT/bin/inside" "$here/inside.c"
echo "hello from inside the box" > "$ROOT/etc/motd"
echo "prepared $ROOT"
