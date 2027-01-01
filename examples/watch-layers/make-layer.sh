#!/bin/sh
# make-layer.sh <folder>: fills a folder with the files the app opens. It becomes one layer.
# shellcheck disable=SC2016
set -e
mkdir -p "$1/bin" "$1/data" "$1/vol"
cp "$APP" "$1/bin/app"
cd "$1/data"
for name in from-image changed remade old-name behind-soft-link hard-1 soon-gone only-looked-at for-cat \
    early refuse-read refuse-change refuse-empty; do echo "$name" > $name; done
ln -s behind-soft-link soft-link
ln hard-1 hard-2
printf '#!/bin/sh\nread line < /data/for-cat\n' > script.sh
chmod +x script.sh
cp "$APP" refuse-program
mkdir -p ../run ../other ../new
ln -s /run ../through-link    # an image chooses its own links, and this one is absolute
