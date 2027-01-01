#!/bin/bash
# Stacks layers by hand with an overlay mount, runs the app on them with runc, and prints what each
# watch was told. No Docker engine is needed. For a machine you can throw away: it mounts and, for a
# while, makes every program in the container wait for an answer.
here=$(cd "$(dirname "$0")" && pwd)
. "$here/common.sh"
D=$W/disk VOL=$W/host/vol-on-host ID=layer-watch
LIBRARY=libc.so NEEDS_LIBRARY='/bin/cat /data/for-cat'
for program in runc jq "$LAYERWATCH" "$APP"; do command -v "$program" >/dev/null || { echo "missing: $program" >&2; exit 1; }; done
pkill -x layerwatch
mkdir -p $W; mountpoint -q $W || mount -t tmpfs tmpfs $W
# The layers and the host's folder each get a disk of their own, so that a watch on one of them
# hears nothing else.
mkdir -p $D $W/host; mount -t tmpfs tmpfs $D; mount -t tmpfs tmpfs $W/host; mkdir -p $VOL
echo x > $VOL/from-host; echo x > $VOL/refuse-volume
mkdir -p $D/base/etc $D/base/proc $D/ours $W/bundle
# The lowest layer: two of this machine's own programs, with the loader and libraries they need.
for file in /bin/cat /bin/sh $(ldd /bin/cat /bin/sh | grep -o ' */[^ :]*\.so[^ ]*'); do cp -L --parents $file $D/base; done
for name in passwd group hosts; do cp /etc/$name $D/base/etc/; done
"$here/make-layer.sh" $D/ours

start() {
    rm -rf $D/upper $D/work; mkdir -p $D/upper $D/work $D/merged
    mount -t overlay -o lowerdir=$D/ours:$D/base,upperdir=$D/upper,workdir=$D/work overlay $D/merged
    rm -f $W/bundle/config.json; (cd $W/bundle && runc spec)
    # shellcheck disable=SC2016
    jq --arg root $D/merged --arg vol $VOL '.root = {path: $root} | .process.terminal = false | .process.args = $ARGS.positional
        | .mounts += [{destination: "/vol", type: "bind", source: $vol, options: ["rbind"]}]' \
        $W/bundle/config.json --args -- "$@" > $W/new.json && mv $W/new.json $W/bundle/config.json
    "$here/watched-runc.sh" create --bundle $W/bundle --pid-file $W/bundle/init.pid $ID > $W/app 2>&1 \
        && "$here/watched-runc.sh" start $ID >> $W/app 2>&1
}
pid() { cat $W/bundle/init.pid; }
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
