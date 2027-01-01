#!/bin/sh
# Builds a test bundle in the folder named by the first argument: a config.json, and a root folder
# that holds one small program. Nothing is downloaded. It needs a C compiler and a static libc.
set -eu
if [ $# -ne 1 ]; then echo "usage: make.sh <folder>" >&2; exit 2; fi
here=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$1/rootfs/bin" "$1/rootfs/proc"
cc -static -O1 -Wall -Werror -o "$1/rootfs/bin/inside" "$here/inside.c"
cp "$here/config.json" "$1/config.json"
