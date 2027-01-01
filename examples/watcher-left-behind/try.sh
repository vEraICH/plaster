#!/bin/bash
# Runs containers with a watcher left behind, ends them in every way, and prints what became of it.
# For a machine you can throw away: it kills Docker's helper processes and restarts the engine.
# The engine must be running and know runtime.sh as the runtime `left-behind`. DOCKERD_FLAGS must hold
# the flags it was started with.    ./try.sh [part ...]    parts: see the end of this file
here=$(cd "$(dirname "$0")" && pwd)
W=/run/left-behind IMAGE=alpine:3.22
[ "$(id -u)" = 0 ] || { echo "needs root" >&2; exit 2; }
for program in docker runc python3 flock; do command -v $program > /dev/null || { echo "missing: $program" >&2; exit 1; }; done
rm -rf $W; mkdir -p $W; : > $W/settings
docker info 2> /dev/null | grep -q left-behind || { echo "no engine that knows the runtime 'left-behind'" >&2; exit 1; }

# The engine goes into a cgroup of its own, as on an ordinary server, so that a watcher that stays with
# the engine can be told from one that is nowhere.
mkdir -p /sys/fs/cgroup/engine
for pid in $(pgrep -x 'dockerd|containerd'); do echo "$pid" > /sys/fs/cgroup/engine/cgroup.procs; done

begin() { echo; echo "=== $1"; shift; printf '%s\n' "$@" > $W/settings; }
run() { docker run --runtime=left-behind "$@"; }
start() { docker rm -f "$1" > /dev/null 2>&1; run -d --name "$1" $IMAGE sleep 1000 > /dev/null; }
folder() { echo "$W/$(docker inspect -f '{{.Id}}' "$1")"; }
named() { echo "$(cat "/proc/$1/comm" 2> /dev/null || echo nobody)($1)"; }
field() { awk -v n="$1" '{print $n}' "/proc/$2/stat"; }
timed() { local t0; t0=$(date +%s%N); "$@"; echo "   exit status $?, $((($(date +%s%N) - t0) / 100000000)) tenths of a second: $*" | cut -c1-150; }
# What the watcher and the runtime wrote, with the time since the first line shown.
notes() { awk '{ if (!t) t = $1; $1 = sprintf("  %5.1f", $1 - t); print }' "$1/notes"; : > "$1/notes"; }
watchers() { pgrep -f 'python3 .*/watcher.py' | wc -l; }
none_left() { echo "   watchers left: $(watchers), helpers left: $(pgrep -fc '^/usr/bin/containerd-shim'), zombies: $(grep -l '^State:.Z' /proc/[0-9]*/status 2> /dev/null | wc -l)"; }
working() { local a b; a=$(stat -c %y "$1/alive"); sleep 2; b=$(stat -c %y "$1/alive"); [ "$a" != "$b" ] && echo yes || echo NO; }
show() {  # where a live watcher is
    local f pid app helper
    f=$(folder "$1"); pid=$(cat "$f/pid"); app=$(docker inspect -f '{{.State.Pid}}' "$1"); helper=$(field 4 "$app")
    echo "   container: $(named "$app"), child of $(named "$helper"), which is a child of $(named "$(field 4 "$helper")")"
    echo "   watcher:   $(named "$pid"), child of $(named "$(field 4 "$pid")"), at work: $(working "$f")"
    echo "   process group and session: watcher $(field 5 "$pid") $(field 6 "$pid"), helper $(field 5 "$helper") $(field 6 "$helper"), container $(field 5 "$app") $(field 6 "$app")"
    echo "   cgroup: watcher $(cut -d: -f3 "/proc/$pid/cgroup"), helper $(cut -d: -f3 "/proc/$helper/cgroup"), container $(cut -d: -f3 "/proc/$app/cgroup" | cut -c1-20)"
    for ns in /proc/"$pid"/ns/*; do
        ns=${ns##*/}
        [ "$(readlink "/proc/$pid/ns/$ns")" = "$(readlink "/proc/$helper/ns/$ns")" ] && a=helper || a=NOT-helper
        [ "$(readlink "/proc/$pid/ns/$ns")" = "$(readlink "/proc/$app/ns/$ns")" ] && a=$a+container
        printf '%s:%s ' "$ns" "$a"
    done | sed 's/^/   namespace shared with: /'; echo
    echo "   oom_score_adj: watcher $(cat "/proc/$pid/oom_score_adj"), helper $(cat "/proc/$helper/oom_score_adj"), container $(cat "/proc/$app/oom_score_adj")"
    echo "   the watcher's descriptors: $(for d in /proc/"$pid"/fd/*; do readlink "$d" | sed "s#$f#.#; s#/sys.*/#…/#"; done | tr '\n' ' ')"
}

ends() {
    begin "where the watcher is while the container runs"
    start one; show one
    docker top one | sed 's/^/   docker top: /'; docker stats --no-stream --format '   docker stats: {{.PIDs}} process, {{.MemUsage}}' one
    for how in "stop -t 2" "start" "kill" "start" "restart -t 2" "rm -f"; do
        f=$(folder one); echo "--- docker $how one"
        # shellcheck disable=SC2086 # a command and its flags
        timed docker $how one > $W/out; grep exit $W/out; sleep 1; notes "$f"; none_left
    done
    for LATE in 0 6; do
        begin "the container ends by itself. The watcher works on for $LATE seconds, and delete does not look" LINGER=$LATE WAIT=0
        timed run --name self $IMAGE sh -c 'exit 7'; none_left; sleep $((LATE + 2)); notes "$(folder self)"; none_left; docker rm self > /dev/null
    done
    begin "the same, and delete waits for it" LINGER=6
    timed run --name self $IMAGE sh -c 'exit 7'; notes "$(folder self)"; docker rm self > /dev/null
    begin "the watcher never ends, and delete gives it 5 seconds" LINGER=1000 WAIT=5
    timed run --name self $IMAGE true; notes "$(folder self)"; none_left; docker rm self > /dev/null
    begin "docker restart, when delete does not wait for a watcher that works on for 15 seconds" LINGER=15 WAIT=0
    start one; timed docker restart -t 1 one; sleep 2; notes "$(folder one)"; echo "   watchers: $(watchers)"
    docker rm -f one > /dev/null; sleep 17; none_left
    begin "delete waits for 25 seconds: docker kill, docker rm -f" LINGER=25 WAIT=60
    for how in kill "rm -f"; do
        start one; f=$(folder one)
        # shellcheck disable=SC2086 # a command and its flags
        timed docker $how one; docker ps -a --format '   docker says: {{.Status}}'; sleep 1; notes "$f"; none_left
    done
}

fails() {
    begin "create fails in runc: there is no such program"
    timed run --name bad $IMAGE /no-such-program; sleep 1; notes "$(folder bad)"; none_left; docker rm bad > /dev/null
    begin "create fails after the container and the watcher are there" FAIL=yes
    timed run --name bad $IMAGE sleep 1000; sleep 2; notes "$(folder bad)"; none_left; docker rm bad > /dev/null
    begin "the same, and the watcher works on for 15 seconds" FAIL=yes LINGER=15
    timed run --name bad $IMAGE sleep 1000; sleep 17; notes "$(folder bad)"; none_left; docker rm bad > /dev/null
}

keeps() {
    for keep in none extra all; do
        begin "the watcher keeps: $keep" KEEP=$keep
        timed run --rm $IMAGE echo "   hello"
        timed timeout -k 1 40 docker run --runtime=left-behind -dt --name held $IMAGE true
        pgrep -f 'python3 .*/watcher.py' | while read -r pid; do echo "   still there: $(named "$pid"), holding $(readlink /proc/"$pid"/fd/* | grep -cE '^(pipe|socket)') pipes and sockets"; done
        pkill -KILL -f 'python3 .*/watcher.py'; sleep 3; timeout -k 1 60 docker rm -f held > /dev/null; none_left
    done
    begin "how many create calls were given a socket by the helper"
    echo "   $(grep -cv '^0' $W/sockets) of $(wc -l < $W/sockets)"
    for keep in none extra; do
        begin "the helper is killed, and the watcher works on and keeps: $keep" KEEP=$keep LINGER=1000 WAIT=0
        start one; f=$(folder one); helper=$(field 4 "$(docker inspect -f '{{.State.Pid}}' one)"); pid=$(cat "$f/pid")
        socket=$(readlink /proc/"$pid"/fd/* | grep -c socket)
        kill -KILL "$helper"; sleep 4; echo "   docker says: $(docker ps -a --format '{{.Status}}')"; notes "$f"
        # The next watcher must not wait for this one, so this one's lock is taken out of its way.
        rm "$f/lock"; printf '%s\n' WAIT=0 > $W/settings
        echo "   the watcher held $socket sockets when the helper was killed. docker start, given 60 seconds:"; timed timeout -k 1 60 docker start one
        echo "   the old watcher, $pid, still has: $(named "$pid")"
        pkill -KILL -f 'python3 .*/watcher.py'; sleep 3; timeout -k 1 60 docker rm -f one > /dev/null; none_left
    done
}

others() {
    begin "two containers at once"
    start one; start two; for c in one two; do show $c | head -2; done
    docker kill one > /dev/null; sleep 1; notes "$(folder one)"; notes "$(folder two)"; docker rm -f two > /dev/null; none_left
    begin "docker exec, and docker pause"
    start one; f=$(folder one); docker exec one echo "   from exec"; docker exec one sh -c 'exit 5'; echo "   exec's exit status: $?"
    docker exec -d one sleep 999; docker pause one > /dev/null; echo "   paused. The watcher is at work: $(working "$f")"
    docker unpause one > /dev/null; docker kill one > /dev/null; sleep 1; notes "$f"; none_left
    begin "the watcher is killed while the container runs"
    start one; f=$(folder one); kill -KILL "$(cat "$f/pid")"; sleep 1
    echo "   docker says: $(docker ps -a --format '{{.Status}}')"; none_left; docker exec one echo "   the container still works"
    timed docker stop -t 1 one; notes "$f"; none_left
    begin "--pid=host: the first process ends, and another of the container's lives on" LINGER=2
    run --name host --pid=host $IMAGE sh -c 'sleep 30 & sleep 1'; sleep 3; notes "$(folder host)"; none_left; docker rm host > /dev/null
    begin "no session of its own" SESSION=same
    start one; show one | sed -n 2,3p; docker stop -t 1 one > /dev/null; notes "$(folder one)"; none_left
    begin "the watcher is in the container's cgroup" CGROUP=inside
    start one; f=$(folder one); show one | sed -n '2p;4p'; docker top one | sed 's/^/   docker top: /'
    docker stats --no-stream --format '   docker stats: {{.PIDs}} processes, {{.MemUsage}}' one
    docker pause one > /dev/null; echo "   paused. The watcher is at work: $(working "$f")"; docker unpause one > /dev/null
    timed docker stop -t 1 one; notes "$f"; none_left
    begin "the same, and it works on for 5 seconds" CGROUP=inside LINGER=5
    start one; f=$(folder one); timed docker stop -t 1 one; sleep 8; notes "$f"; none_left
    echo "   docker rm -f:"; docker rm -f one > /dev/null; sleep 3; notes "$f"; none_left; ls -d /sys/fs/cgroup/docker/*/
}

cost() {
    begin "how long docker run takes: without a watcher, then with one"
    for _ in 1 2 3 4 5; do for WATCHER in no yes; do echo WATCHER=$WATCHER > $W/settings; timed run --rm $IMAGE true; done; done
}

engine() {
    stop_engine() { pkill "$1" -x dockerd; while pgrep -x dockerd > /dev/null; do sleep 0.2; done; [ "$1" = -TERM ] || { pkill -KILL -x containerd; rm -f /run/docker.pid; sleep 1; }; }
    start_engine() {
        # shellcheck disable=SC2086 # a list of flags
        (echo $BASHPID > /sys/fs/cgroup/engine/cgroup.procs; exec dockerd ${DOCKERD_FLAGS:-} "$@" > $W/dockerd.log 2>&1) &
        for _ in $(seq 120); do docker info > /dev/null 2>&1 && return; sleep 1; done; echo "the engine did not start" >&2; tail -5 $W/dockerd.log; exit 1
    }
    for live in "" --live-restore; do for signal in -TERM -KILL; do
        begin "the engine is ended with $signal and started again, flags: ${live:-none}"
        stop_engine -TERM; start_engine $live; start one; f=$(folder one)
        stop_engine $signal; echo "   no engine. Watchers: $(watchers), at work: $(working "$f"), containers: $(pgrep -fxc 'sleep 1000')"; notes "$f"
        start_engine $live; sleep 2; echo "   engine back. docker says: $(docker ps -a --format '{{.Status}}'), watchers: $(watchers)"; notes "$f"
        [ "$(watchers)" = 0 ] || show one | head -2
        timed docker rm -f one; sleep 1; notes "$f"; none_left
    done; done
    stop_engine -TERM
}

for part in ${@:-ends fails keeps others cost engine}; do $part; done
