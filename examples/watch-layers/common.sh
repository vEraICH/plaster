# Shared by the scripts here. Not run by itself.
#
# The scripts and the runtime wrapper talk through files in one folder:
#   plan-before, plan-after   the watches to set, one on a line, as layerwatch's arguments
#   out/<name>                what each watch said
[ "$(id -u)" = 0 ] || { echo "needs root" >&2; exit 2; }
W=/run/layer-watch
here=$(cd "$(dirname "$0")" && pwd)
LAYERWATCH=${LAYERWATCH:-$here/build/layerwatch}
APP=${APP:-$here/build/app}

# start_watches <plan> <root> [pid] [config.json]: starts each watch in the plan and waits until it is set.
#   {root}     the container's root folder, as the host sees it
#   {upper}    the folder where the overlay keeps what the container writes
#   {inside}   the same root, reached through the container's first process: its own mounts
#   {mounts}   {inside}, and every other mount config.json asks for, reached the same way
start_watches() {
    [ -s "$1" ] || return 0
    upper=$(grep " $2 " /proc/self/mountinfo | grep -o 'upperdir=[^,]*' | cut -d= -f2 | tail -1)
    mounts=/proc/$3/root
    [ -z "${4:-}" ] || mounts=$mounts$(jq -r --arg in "/proc/$3/root" '[.mounts[].destination | "," + $in + .] | join("")' "$4")
    while read -r name line; do
        line=$(echo "$line" | sed "s#{root}#$2#g; s#{upper}#$upper#g; s#{inside}#/proc/$3/root#g; s#{mounts}#$mounts#g")
        # It must not hold the caller's output: Docker would wait for it. `setsid` lets it live on.
        # shellcheck disable=SC2086 # the line is a list of words
        setsid "$LAYERWATCH" "$name" $line </dev/null >"$W/out/$name" 2>&1 &
        until grep -q ': ready$' "$W/out/$name" 2>/dev/null; do
            kill -0 $! 2>/dev/null || { echo "$name did not start: $(cat "$W/out/$name")" >&2; return 1; }
            sleep 0.1
        done
    done < "$1"
}

# begin <title>: a clean start for one trial.
begin() {
    echo; echo "=== $*"
    rm -rf $W/out $W/stop $W/plan-before $W/plan-after
    mkdir -p $W/out
}

# finish: lets the watches read what is left, waits for them, and prints what each one said.
finish() {
    touch $W/stop
    while pgrep -x layerwatch >/dev/null; do sleep 0.2; done
    for f in $W/out/*; do echo "-- $(basename "$f")"; cat "$f"; done
}
