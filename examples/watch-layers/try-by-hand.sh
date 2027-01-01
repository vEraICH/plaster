#!/bin/bash
# Stacks layers by hand with an overlay mount, runs the app on them with runc, and prints what each
# watch was told. No Docker engine is needed. For a machine you can throw away: it mounts and, for a
# while, makes every program in the container wait for an answer.
#
#   ALPINE=<file>    an alpine image as `docker save` or skopeo writes it
here=$(cd "$(dirname "$0")" && pwd)
. "$here/common.sh"
D=$W/disk VOL=$W/host/vol-on-host ID=layer-watch
for program in runc jq "$LAYERWATCH" "$APP"; do command -v "$program" >/dev/null || { echo "missing: $program" >&2; exit 1; }; done
pkill -x layerwatch
mkdir -p $W; mountpoint -q $W || mount -t tmpfs tmpfs $W
# The layers and the host's folder each get a disk of their own, so that a watch on one of them
# hears nothing else.
mkdir -p $D $W/host; mount -t tmpfs tmpfs $D; mount -t tmpfs tmpfs $W/host; mkdir -p $VOL
echo x > $VOL/from-host; echo x > $VOL/refuse-volume
mkdir -p $D/alpine $D/ours $D/bundle
layer=$(tar -xOf "${ALPINE:?name an alpine image file}" manifest.json | jq -r '.[0].Layers[0]')
tar -xOf "$ALPINE" "$layer" | { tar -xz -C $D/alpine 2>/dev/null || tar -xOf "$ALPINE" "$layer" | tar -x -C $D/alpine; }
"$here/make-layer.sh" $D/ours

start() {
    rm -rf $D/upper $D/work; mkdir -p $D/upper $D/work $D/merged
    mount -t overlay -o lowerdir=$D/ours:$D/alpine,upperdir=$D/upper,workdir=$D/work overlay $D/merged
    KEPT=$D/upper
    rm -f $D/bundle/config.json; (cd $D/bundle && runc spec)
    # shellcheck disable=SC2016
    jq --arg root $D/merged --arg vol $VOL '.root = {path: $root} | .process.terminal = false | .process.args = $ARGS.positional
        | .mounts += [{destination: "/vol", type: "bind", source: $vol, options: ["rbind"]}]' \
        $D/bundle/config.json --args -- "$@" > $W/new.json && mv $W/new.json $D/bundle/config.json
    "$here/watched-runc.sh" create --bundle $D/bundle --pid-file $D/bundle/init.pid $ID > $W/app 2>&1 \
        && "$here/watched-runc.sh" start $ID >> $W/app 2>&1
}
pid() { cat $D/bundle/init.pid; }
ended() {
    while [ "$(runc state $ID 2>/dev/null | jq -r .status)" = running ]; do sleep 0.3; done
    cat $W/app
}
container() { start "$@"; local status=$?; ended; return $status; }
signal() { runc kill $ID "$1"; }
remove() { runc delete --force $ID 2>/dev/null; umount $D/merged; }

. "$here/trials.sh"
trial_where
trial_late
trial_already_running
trial_ask
trial_no_answer

begin "more files than the queue holds"
echo "host-filesystem late filesystem {root} {root}" > $W/plan-before
container /bin/app many 17000
finish > $W/all
echo "reports: $(grep -c ' opened ' $W/all)"; grep -v ' opened ' $W/all
remove

umount $D $W/host $W
