#!/bin/bash
# The same trials on containers a real Docker engine makes, and a few only an engine can show.
# For a machine you can throw away. The engine must be running, know watched-runc.sh as the runtime
# `watched`, and hold the image alpine:3.22 or be able to fetch it.
here=$(cd "$(dirname "$0")" && pwd)
. "$here/common.sh"
VOL=$W/host/vol-on-host ID=layer-watch IMAGE=layer-watch
LIBRARY=libz NEEDS_LIBRARY='/sbin/apk --version'
for program in docker runc jq "$LAYERWATCH" "$APP"; do command -v "$program" >/dev/null || { echo "missing: $program" >&2; exit 1; }; done
docker info >/dev/null 2>&1 || { echo "no Docker engine is running" >&2; exit 1; }
docker info 2>/dev/null | grep -q watched || { echo "the engine does not know the runtime 'watched'" >&2; exit 1; }
pkill -x layerwatch
clean_up() {
    pkill -KILL -x layerwatch; docker rm -f $ID >/dev/null 2>&1
    umount -R $W/host; rm -f /run/host-secret
}
trap clean_up EXIT; trap 'exit 130' INT TERM HUP
mkdir -p $W/image; make_host_files
"$here/make-layer.sh" $W/layer
tar -C $W/layer -cf $W/image/layer.tar .
printf 'FROM alpine:3.22\nADD layer.tar /\n' > $W/image/Dockerfile
docker build -q -t $IMAGE $W/image || exit 1
docker info 2>/dev/null | grep -E 'Server Version|Storage Driver|driver-type|Kernel Version'

# Docker's own system call filter stops one of the ways out. plaster will have none at first, so the
# trials run without it, and one runs with it.
FILTER="--security-opt seccomp=unconfined"
run() {
    local admin=; [ "${PRIVILEGE:-}" != admin ] || admin="--cap-add SYS_ADMIN"
    # shellcheck disable=SC2086 # no option, or two words
    docker run --name $ID --runtime=watched $FILTER $admin -v $VOL:/vol -v $VOL:/through-link/plug -v "$VOL:/with space" "$@"
}
start() { run -d $IMAGE "$@" > $W/id 2> $W/error || { status=$?; cat $W/error; return $status; }; }
pid() { docker inspect -f '{{.State.Pid}}' $ID; }
ended() { docker wait $ID > /dev/null; docker logs $ID 2>&1; }
container() {
    run $IMAGE "$@" 2>&1
}
signal() { docker kill -s "$1" $ID > /dev/null; }
remove() { docker rm -f $ID > /dev/null; }

. "$here/trials.sh"
trial_where

trial_late
trial_already_running
trial_ask
trial_names
trial_escape
begin "the same with Docker's own system call filter"
FILTER=
echo "ask ask mounts {pid} {root} refuse" > $W/plan-after
container /bin/app escape; finish | grep -E 'REFUSE|CANNOT|NOT WATCHED'; remove
trial_no_answer

begin "who else opens files in a running container?"
start /bin/sleep 1000
cat > $W/plan-now <<P
host-filesystem report filesystem {root} {root}
inside-mounts report mounts {pid} {root}
inside-filesystems report filesystems {pid} {root}
P
start_watches $W/plan-now "$(cat $W/root)" "$(pid)"
# Each step is written into both lists, so that the lists show what it caused.
step() { sleep 1; for f in $W/out/*; do echo "   \$ $*" >> "$f"; done; "$@" > /dev/null 2>&1; }
step docker exec $ID /bin/cat /data/from-image
step docker cp $ID:/data/from-image $W/copied-out
step docker cp $W/copied-out $ID:/data/copied-in
step docker diff $ID
step docker logs $ID
step docker top $ID
step docker commit $ID committed
step docker run --rm --runtime=runc $IMAGE /bin/cat /data/from-image
step cat "$(cat $W/root)/data/from-image"
sleep 1; finish; remove

begin "nobody answers, and somebody types docker exec"
start /bin/sleep 1000
echo "ask ask mounts {pid} {root}" > $W/plan-now
start_watches $W/plan-now "$(cat $W/root)" "$(pid)"
pkill -STOP -x layerwatch
timeout 20 docker exec $ID /bin/true; echo "docker exec, given 20 seconds: exit status $? (124 means it hung)"
timeout 60 docker rm -f $ID >/dev/null; echo "docker rm -f: exit status $?"
pkill -KILL -x layerwatch

begin "the file under /etc/hosts and its kind"
docker run --rm --runtime=watched $IMAGE /bin/cat /proc/self/mountinfo | grep -E ' / / | /etc/' 

begin "how does a setting for plaster arrive?"
arrived() {
    echo "$1"
    echo "  in config.json:  $(jq -c '[paths(strings | test("PLASTER_RULES")) as $p | {($p | map(tostring) | join(".")): getpath($p)}]' $W/config.json)"
    echo "  in the runtime's own environment: $(grep -c PLASTER_RULES $W/runtime-env) times, in its arguments: $(grep -c PLASTER_RULES $W/runtime-args) times"
}
docker run --rm --runtime=watched -e PLASTER_RULES=/some/path $IMAGE /bin/sh -c 'echo "the app sees: $PLASTER_RULES"'
arrived "docker run -e PLASTER_RULES=/some/path"
docker run --rm --runtime=watched $IMAGE /bin/true
arrived "docker run, without it"
PLASTER_RULES=/from/the/shell docker run --rm --runtime=watched -e PLASTER_RULES $IMAGE /bin/true
arrived "docker run -e PLASTER_RULES, with the value in the shell"
printf 'FROM %s\nENV PLASTER_RULES=/from/the/image\n' $IMAGE | docker build -q -t with-setting - > /dev/null
docker run --rm --runtime=watched with-setting /bin/true
arrived "docker run, with ENV PLASTER_RULES in the image"
docker run --rm --runtime=watched -e PLASTER_RULES=/some/path with-setting /bin/true
arrived "the same image, with -e PLASTER_RULES=/some/path"
if docker compose version > /dev/null 2>&1; then
    mkdir -p $W/project
    for value in /some/path ./plaster.toml; do
        printf 'services:\n  web:\n    image: %s\n    runtime: watched\n    command: /bin/true\n    environment:\n      - PLASTER_RULES=%s\n' $IMAGE $value > $W/project/compose.yaml
        docker compose -f $W/project/compose.yaml up > $W/compose 2>&1 || cat $W/compose
        arrived "compose: PLASTER_RULES=$value"
        echo "  the project's folder anywhere in config.json: $(grep -c "$W/project" $W/config.json) lines"
        docker compose -f $W/project/compose.yaml down > /dev/null 2>&1
    done
else
    echo "no docker compose here"
fi
