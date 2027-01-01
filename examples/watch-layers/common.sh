# Shared by the scripts here. Not run by itself.
#
# The scripts and the runtime wrapper talk through files in one folder:
#   plan-before, plan-after   the watches to set, one on a line, as layerwatch's arguments
#   out/<name>                what each watch said
#   hold                      when it is there, a watch keeps the container's mounts alive
[ "$(id -u)" = 0 ] || { echo "needs root" >&2; exit 2; }
W=/run/layer-watch
here=$(cd "$(dirname "$0")" && pwd)
LAYERWATCH=/tmp/layerwatch    # both are built as the README says
export APP=/tmp/layerwatch-app

# start_watches <plan> <root> [pid]: starts each watch in the plan and waits until it is set.
#   {root}     the container's root folder, as the host sees it
#   {upper}    the folder where the overlay keeps what the container writes
#   {inside}   the same root, reached through the container's first process: its own mounts
#   {pid}      the number of that process. layerwatch finds its mounts by itself
start_watches() {
    [ -s "$1" ] || return 0
    local upper hold name line
    upper=$(grep " $2 " /proc/self/mountinfo | grep -o 'upperdir=[^,]*' | cut -d= -f2 | tail -1)
    [ -z "$upper" ] || echo "$upper" > $W/upper
    # HOLD: the watch keeps the container's set of mounts open, so that they outlive the container.
    hold=/dev/null; [ ! -e $W/hold ] || [ -z "${3:-}" ] || hold=/proc/$3/ns/mnt
    while read -r name line; do
        line=$(echo "$line" | sed "s#{root}#$2#g; s#{upper}#$upper#g; s#{inside}#/proc/$3/root#g; s#{pid}#$3#g")
        # It must not hold the caller's output: Docker would wait for it. `setsid` lets it live on.
        # shellcheck disable=SC2086 # the line is a list of words
        setsid "$LAYERWATCH" "$name" $line <"$hold" >>"$W/out/$name" 2>&1 &
        disown
        until grep -q ': ready$' "$W/out/$name" 2>/dev/null; do
            kill -0 $! 2>/dev/null || { echo "$name did not start: $(cat "$W/out/$name")" >&2; return 1; }
            sleep 0.1
        done
    done < "$1"
}

# begin <title>: a clean start for one trial.
begin() {
    echo; echo "=== $*"
    rm -rf $W/hold $W/out $W/stop $W/plan-before $W/plan-after
    mkdir -p $W/out
}

# make_host_files: what the host keeps behind /vol, with another mount below it, and a file of the
# host's own that no container was given.
make_host_files() {
    mkdir -p $W/host; mountpoint -q $W/host || mount -t tmpfs tmpfs $W/host
    mkdir -p "$VOL/sub"; mount -t tmpfs tmpfs "$VOL/sub"
    echo x > "$VOL/from-host"; echo x > "$VOL/refuse-volume"; echo x > "$VOL/sub/deeper"
    echo x > /run/host-secret
}

# finish: lets the watches read what is left, waits for them, and prints what each one said.
finish() {
    touch $W/stop
    while pgrep -x layerwatch >/dev/null; do sleep 0.2; done
    for f in $W/out/*; do echo "-- $(basename "$f")"; cat "$f"; done
}
