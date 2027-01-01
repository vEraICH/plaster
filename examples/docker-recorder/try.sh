#!/bin/bash
# Starts a Docker engine with the recorder as a runtime, runs the commands the report is about,
# and prints every call the recorder saw.
#
# For a throwaway machine only: it starts an engine of its own and deletes every container in it.
# Needs root, and that no Docker engine is running.
#
#   IMAGES=<folder>      load hello-world.tar and alpine.tar from there instead of downloading them
#   DOCKERD_FLAGS=...    extra flags for dockerd, such as --bridge=none --iptables=false
#   OUT=<folder>         where to copy the raw records (default: leave them in /run/recorder)
set -u
here=$(cd "$(dirname "$0")" && pwd)
H=/run/recorder
for program in docker dockerd script; do
    command -v $program >/dev/null || { echo "$program is not installed" >&2; exit 1; }
done
if docker info >/dev/null 2>&1; then echo "a Docker engine is already running: stop it first" >&2; exit 1; fi
rm -rf $H; mkdir -p $H/calls
install -m 755 "$here/recorder.sh" $H/recorder

step() { echo "$1" > $H/step; echo; echo "### $1"; }
# A terminal for `docker run -it`. `script` makes one and types what it is given.
typed() { local keys=$1; shift; { sleep "${WAIT:-20}"; printf '%b' "$keys"; sleep 5; } | script -qec "$*" /dev/null; }

start_engine() {
    dockerd --add-runtime recorder=$H/recorder "$@" >> $H/dockerd.log 2>&1 &
    engine=$!
    for _ in $(seq 120); do docker info >/dev/null 2>&1 && return; sleep 1; done
    echo "the engine did not start:" >&2; tail -5 $H/dockerd.log >&2; exit 1
}
stop_engine() { docker ps -aq | xargs -r docker rm -f >/dev/null; kill $engine; wait $engine; }

step "the engine starts"
start_engine ${DOCKERD_FLAGS:-}
docker info 2>/dev/null | grep -E 'Server Version|Storage Driver|driver-type|Cgroup|Runtimes|containerd version|runc version|Kernel|Architecture|cgroupns|seccomp|apparmor'
for image in hello-world alpine; do
    if [ -n "${IMAGES:-}" ]; then docker load -q -i "$IMAGES/$image.tar"; else docker pull -q $image; fi
done

step "docker run hello-world"
docker run --runtime=recorder hello-world; echo "exit status: $?"

step "docker run -it alpine sh"
typed 'tty; ip addr show eth0; ls /dev; cat /proc/1/mountinfo | cut -d" " -f4-; ls -l /proc/self/fd\nexit 7\n' docker run --runtime=recorder -it alpine sh; echo "exit status: $?"

step "docker run -d alpine sleep 1000"
docker run -d --name one --runtime=recorder alpine sleep 1000; echo "exit status: $?"
ps -eo pid,ppid,args | grep -E 'containerd-shim|sleep 1000' | grep -v grep
ls -la /run/docker/containerd/daemon/io.containerd.runtime.v2.task/moby/* /run/docker/runtime-runc/moby/* 2>/dev/null
step "docker exec one true"
docker exec one true; echo "exit status: $?"
step "docker exec -it one sh"
typed 'tty\nexit 5\n' docker exec -it one sh; echo "exit status: $?"
step "docker exec one /no-such-program"
docker exec one /no-such-program; echo "exit status: $?"
step "docker top one"
docker top one; echo "exit status: $?"
step "docker pause one, docker unpause one"
docker pause one; docker unpause one; echo "exit status: $?"
step "docker stop -t 3 one"
docker stop -t 3 one; echo "exit status: $?"
step "docker start one"
docker start one; echo "exit status: $?"
step "docker rm -f one"
docker rm -f one; echo "exit status: $?"

step "docker run alpine /no-such-program"
docker run --runtime=recorder alpine /no-such-program; echo "exit status: $?"
for how in stderr log; do
    for command in create start; do
        step "$command fails, and says so in: $how"
        echo "$how recorder: broken on purpose, in: $how" > $H/fail-$command
        docker run --runtime=recorder hello-world; echo "exit status: $?"
        rm $H/fail-$command
    done
done
step "create fails with permission denied, in: log"
echo "log recorder: permission denied" > $H/fail-create
docker run --runtime=recorder hello-world; echo "exit status: $?"
rm $H/fail-create

# `kill` and `delete` can fail only because the container is already gone. Docker knows that from the
# words. The same words in the two places show which one it reads.
helpers='^/usr/bin/containerd-shim-runc-v2'
pkill -9 -f "$helpers"; sleep 5    # a failed `delete` above left one behind
for how in stderr log; do
    step "kill fails with 'container not running', in: $how"
    docker run -d --name running --runtime=recorder alpine sleep 1000 >/dev/null
    echo "$how container not running" > $H/fail-kill
    timeout 60 docker kill running; echo "exit status: $?"
    rm $H/fail-kill
    docker ps -a --format '{{.Names}} {{.Status}}' | grep running
    docker rm -f running
    pkill -9 -f "$helpers"; sleep 5
    step "delete fails with 'container does not exist', in: $how"
    echo "$how container does not exist" > $H/fail-delete
    docker run --name gone --runtime=recorder alpine true; echo "exit status: $?"
    rm $H/fail-delete; sleep 3
    docker rm -f gone
    echo "helper processes still there: $(pgrep -fc "$helpers")"
    pkill -9 -f "$helpers"; sleep 5
done

step "docker run --network none"
docker run --network none --runtime=recorder alpine true; echo "exit status: $?"
step "docker run --network host"
docker run --network host --runtime=recorder alpine true; echo "exit status: $?"
step "the helper process is killed"
docker run -d --name orphan --runtime=recorder alpine sleep 1000
pkill -9 -f containerd-shim-runc-v2; sleep 5
docker ps -a --format '{{.Names}} {{.Status}}' | grep orphan
docker rm -f orphan

# `-dt` asks for a terminal but waits for nothing, so the time shows how long Docker was held up.
step "create leaves a process behind that holds its output for 20 seconds"
touch $H/linger
for how in -d -dt; do
    begin=$SECONDS; docker run $how --runtime=recorder alpine true >/dev/null
    echo "docker run $how: exit status $?, $((SECONDS - begin)) seconds"
done
begin=$SECONDS; docker run --runtime=recorder alpine true
echo "docker run: exit status $?, $((SECONDS - begin)) seconds"
rm $H/linger

# The same two runs with no recorder in between, watched from outside by strace. It checks that the
# recorder did not change what Docker sends, and it shows what the helper does around each call.
# strace must not stand where the recorder stands: it waits for the app to end, and the app waits
# for `start`, which Docker sends only when `create` has returned.
if command -v strace >/dev/null; then
    step "strace: hello-world and -it alpine with runc, no recorder"
    strace -f -qqq -tt -s 400 -o $H/strace -p "$(pgrep -x containerd)" -p $engine \
        -e trace=execve,connect,sendmsg,recvmsg,openat,setns,unlink,unlinkat,renameat,prctl,setsid,ioctl,mknodat,wait4 &
    tracer=$!; sleep 3
    docker run --runtime=runc hello-world > /dev/null; echo "exit status: $?"
    typed 'exit 7\n' docker run --runtime=runc -it alpine sh; echo "exit status: $?"
    kill -INT $tracer; wait $tracer
fi
stop_engine

# The engine again, with the recorder as the default runtime, a runtime that has no `features`, and
# the systemd cgroup driver, which is what an ordinary server uses. Without systemd running, `create`
# fails in runc, but by then the recorder has what was sent.
step "the engine starts: default runtime, no features, systemd cgroup driver"
echo stderr > $H/fail-features
start_engine ${DOCKERD_FLAGS:-} --default-runtime=recorder --exec-opt native.cgroupdriver=systemd
docker info 2>/dev/null | grep -E 'Cgroup Driver|Default Runtime|runc version'
step "systemd cgroup driver: docker run hello-world"
timeout 60 docker run hello-world; echo "exit status: $?"
step "the engine stops"
stop_engine

"$here/show.sh" $H/calls
[ -z "${OUT:-}" ] || cp -a $H/. "$OUT"
