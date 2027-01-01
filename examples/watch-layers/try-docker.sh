#!/bin/bash
# The same trials on containers a real Docker engine makes, and a few only an engine can show.
# For a machine you can throw away. The engine must be running, know watched-runc.sh as the runtime
# `watched`, and hold the image alpine:3.22.
here=$(cd "$(dirname "$0")" && pwd)
. "$here/common.sh"
VOL=$W/host/vol-on-host ID=layer-watch IMAGE=layer-watch
for program in docker runc jq "$LAYERWATCH" "$APP"; do command -v "$program" >/dev/null || { echo "missing: $program" >&2; exit 1; }; done
docker info 2>/dev/null | grep -q watched || { echo "the engine does not know the runtime 'watched'" >&2; exit 1; }
pkill -x layerwatch
mkdir -p $W/host $W/image; mountpoint -q $W/host || mount -t tmpfs tmpfs $W/host; mkdir -p $VOL
echo x > $VOL/from-host; echo x > $VOL/refuse-volume
"$here/make-layer.sh" $W/layer
tar -C $W/layer -cf $W/image/layer.tar .
printf 'FROM alpine:3.22\nADD layer.tar /\n' > $W/image/Dockerfile
docker build -q -t $IMAGE $W/image || exit 1
docker info 2>/dev/null | grep -E 'Server Version|Storage Driver|driver-type|Kernel Version'

start() { docker run -d --name $ID --runtime=watched -v $VOL:/vol $IMAGE "$@" > $W/id 2> $W/error || { status=$?; cat $W/error; return $status; }; }
pid() { docker inspect -f '{{.State.Pid}}' $ID; }
ended() { docker wait $ID > /dev/null; docker logs $ID 2>&1; }
container() {
    docker run --name $ID --runtime=watched -v $VOL:/vol $IMAGE "$@" 2>&1
    local status=$?
    KEPT=$(grep " $(cat $W/root) " /proc/self/mountinfo | grep -o 'upperdir=[^,]*' | cut -d= -f2)
    return $status
}
signal() { docker kill -s "$1" $ID > /dev/null; }
remove() { docker rm -f $ID > /dev/null; }

. "$here/trials.sh"
trial_where

trial_late
trial_already_running
trial_ask
trial_no_answer

begin "who else opens files in a running container?"
start /bin/sleep 1000
cat > $W/plan-now <<P
host-filesystem report filesystem {root} {root}
inside-all report mount {mounts} {root}
P
start_watches $W/plan-now "$(cat $W/root)" "$(pid)" $W/config.json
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
