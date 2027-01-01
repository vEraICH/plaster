# The trials, the same for both kinds of root folder. The script that reads this file supplies:
#   container <word>...   runs the program in a new container, and waits until it ends
#   start <word>...       the same, but does not wait
#   ended                 waits for the container that `start` started
#   signal <n>            sends it a signal
#   remove                removes it
# They read PRIVILEGE: `admin` gives the container CAP_SYS_ADMIN.
# LIBRARY is a library, and NEEDS_LIBRARY a program that needs it.
# VOL is the host's folder behind /vol.
trial_where() {
    begin "where can the watch be set? (report only)"
    cat > $W/plan-before <<P
host-filesystem report filesystem {root} {root}
host-mount report mount {root} {root}
host-folder report folder {root}/data {root}
layers report filesystem {upper} {root}
P
    cat > $W/plan-after <<P
inside-root report mount {inside} {root}
inside-mounts report mounts {pid} {root}
inside-filesystems report filesystems {pid} {root}
volume-filesystem report filesystem $VOL {root}
P
    container /bin/app files
    # Somebody else on the host opens a file of the volume, and two files no container was given.
    cat "$VOL/from-host" /run/host-secret /proc/sys/kernel/ostype > /dev/null
    remove
    finish
}

trial_late() {
    for hold in no yes; do
        begin "what if the reports are read only after the container is removed? Are its mounts held open: $hold"
        [ $hold = no ] || touch $W/hold
        echo "host-filesystem late filesystem {root} {root}" > $W/plan-before
        echo "inside-mounts late mounts {pid} {root}" > $W/plan-after
        container /bin/app files > /dev/null
        remove
        finish
    done
}

trial_already_running() {
    begin "what if the watch is set while the app runs?"
    start /bin/app wait
    sleep 2
    cat > $W/plan-now <<P
host-filesystem report filesystem {root} {root}
inside-mounts report mounts {pid} {root}
P
    start_watches $W/plan-now "$(cat $W/root)" "$(pid)"
    signal 10
    ended
    finish
    remove
}

# ask <when> <what> <path> <word> <program>...
ask() {
    when=$1; shift
    echo "ask ask $1 $2 {root} $3" > "$W/plan-$when"; shift 3
    container "$@"
    echo "exit status: $?"
    finish
}

trial_ask() {
    begin "asking, on the whole file system, set before the container exists. Refused: names with 'refuse'"
    ask before filesystem '{root}' refuse /bin/app refused
    echo "-- in the container's own layer afterwards:"; ls -s "$(cat $W/upper)/data"
    remove
    begin "asking, on every mount inside, set between create and start. Refused: names with 'refuse'"
    ask after mounts '{pid}' refuse /bin/app refused; remove
    begin "the app's program itself is refused"
    ask after mounts '{pid}' /bin/app /bin/app files; remove
    begin "the loader of a dynamic program is refused"
    ask after mounts '{pid}' /ld- /bin/cat /data/for-cat; remove
    begin "a library is refused"
    ask after mounts '{pid}' "$LIBRARY" $NEEDS_LIBRARY; remove
}

trial_names() {
    begin "names that are not plain text, and another root folder. Refused: names with 'refuse'"
    ask after mounts '{pid}' refuse /bin/app names; remove
}

# Each way to watch, against an app that tries to get out of it. Only refusals and trouble are printed.
trial_escape() {
    for way in "filesystem {root}" "mounts {pid}" "both {pid}" "filesystems {pid}"; do
        for how in escape remount; do
            begin "asking on: ${way% *}. The app tries: $how. Refused: names with 'refuse'"
            echo "ask ask $way {root} refuse" > $W/plan-after
            PRIVILEGE=
            [ $how = escape ] || PRIVILEGE=admin
            container /bin/app $how
            finish | grep -E 'REFUSE|CANNOT|NOT WATCHED'
            PRIVILEGE=
            remove
        done
    done
}

trial_no_answer() {
    for then in "the watcher is killed" "the app is killed"; do
        begin "nobody answers, and then $then"
        start /bin/app wait
        sleep 2
        echo "ask ask mount {inside} {root}" > $W/plan-now
        start_watches $W/plan-now "$(cat $W/root)" "$(pid)"
        pkill -STOP -x layerwatch
        signal 10
        sleep 5
        echo "5 seconds later the app is in state: $(grep State "/proc/$(pid)/status")"
        if [ "$then" = "the app is killed" ]; then signal 9; else pkill -KILL -x layerwatch; fi
        ended
        pkill -KILL -x layerwatch
        remove
    done
}
