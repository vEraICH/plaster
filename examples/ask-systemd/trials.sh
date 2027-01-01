#!/bin/bash
# Tries the example against a running systemd. Only in a throwaway machine where systemd is process 1:
# README.md says how to get one. The example is built outside:
#
#     blood build -o /tmp/asksystemd
#     $LAB/vmrun "$PWD" 'bash trials.sh /tmp/asksystemd'
[ "$(hostname)" = throwaway-vm ] || { echo "only in the throwaway machine" >&2; exit 2; }
ask=$1 here=$PWD CG=/sys/fs/cgroup/system.slice
mkdir -p /tmp/work && cd /tmp/work || exit 1
title() { echo; echo "== $*"; }
state() { systemctl show -p ActiveState,Result "$1" | paste -sd' '; }

title "systemd's own socket: no bus is running"
ls /run/dbus 2>&1
"$ask" run system.slice:docker:one /bin/sh -c 'cat /proc/self/cgroup; systemctl list-units --type=scope --no-legend --plain'
sleep 1; echo "afterwards: $(ls -d $CG/docker-one.scope 2>&1)"

title "the bus"
systemctl --job-mode=ignore-dependencies start dbus.socket dbus.service
busctl monitor --json=short > monitor 2>/dev/null & monitor=$!; sleep 2
"$ask" run --memory 67108864 --processes 100 system.slice:docker:two /bin/sh -c 'cd '$CG'/docker-two.scope && grep -H . memory.max pids.max; systemctl list-units --type=scope --no-legend --plain'
"$ask" delete system.slice:docker:two
sleep 1; kill $monitor
jq -c 'select(.type == "method_call" and .sender != ":1.0" and (.destination // "" | test("freedesktop"))) | [.member, .payload.type, .payload.data]' monitor

title "an answer that comes one byte at a time"
python3 "$here/between.py" slow & sleep 2
"$ask" run --socket slow system.slice:docker:slow /bin/echo "the program ran"

title "a socket that never answers"
python3 -c 'import socket, time; s = socket.socket(socket.AF_UNIX); s.bind("silent"); s.listen(); time.sleep(60)' & silent=$!; sleep 1
before=$SECONDS; "$ask" run --socket silent system.slice:docker:three /bin/echo "MUST NOT RUN"; echo "after $((SECONDS - before)) seconds"
kill $silent

title "a socket whose waiting line is full"
python3 -c 'import socket, time
s = socket.socket(socket.AF_UNIX); s.bind("full"); s.listen(0); waiting = [socket.socket(socket.AF_UNIX) for _ in range(3)]
for one in waiting: one.setblocking(False); one.connect_ex("full")
time.sleep(60)' & full=$!; sleep 1
before=$SECONDS; timeout 30 "$ask" run --socket full system.slice:docker:full /bin/echo "MUST NOT RUN"; echo "after $((SECONDS - before)) seconds"
kill $full

# forge <mode>: user 65534 says that the job has ended, while between.py holds one question back.
forge() {
    rm -f go; python3 "$here/between.py" $1 & until [ -S $1 ]; do sleep 0.2; done
    "$ask" run --socket $1 system.slice:docker:forged /bin/echo "the program ran" & forged=$!; sleep 1
    # The newest connection is the example's. The next job has the number after the last one's.
    newest=$(busctl list --no-legend | grep -o '^:1[.][0-9]*' | sort -t. -k2n | tail -2 | head -1)
    /bin/sleep 1 & last=$(busctl call org.freedesktop.systemd1 /org/freedesktop/systemd1 org.freedesktop.systemd1.Manager StartTransientUnit \
        'ssa(sv)a(sa(sv))' docker-probe.scope replace 1 PIDs au 1 $! 0 | grep -o '[0-9]*"' | tr -d '"'); next=$((last + 1))
    busctl list --no-legend | grep "^$newest "
    for job in $(seq $next $((next + 9))); do
        setpriv --reuid 65534 --clear-groups busctl emit --destination="$newest" /org/freedesktop/systemd1 org.freedesktop.systemd1.Manager \
            JobRemoved uoss $job /org/freedesktop/systemd1/job/$job docker-forged.scope word-from-nobody || echo "could not send"
    done
    touch go; wait $forged
}
title "an ordinary user says that the job has ended"
forge hold
title "the same, before the example knows systemd's address"
forge early

title "the scope is made, but not around the child"
/bin/sleep 100 & other=$!
python3 "$here/between.py" another $other & sleep 1
"$ask" run --socket another system.slice:docker:another /bin/echo "MUST NOT RUN"
sleep 1; ls -d $CG/docker-another.scope 2>&1; state docker-another.scope; kill $other 2>/dev/null

title "a name that is taken"
"$ask" run system.slice:docker:four /bin/sleep 30 & sleep 2
"$ask" run system.slice:docker:four /bin/echo "MUST NOT RUN"
"$ask" delete system.slice:docker:four; wait %?sleep 2>/dev/null; echo "after delete: $(ls -d $CG/docker-four.scope 2>&1)"

title "limits that are hit"
"$ask" run --memory 16777216 system.slice:docker:five /usr/bin/tail /dev/zero
sleep 1; state docker-five.scope
"$ask" run --processes 1 system.slice:docker:six /bin/sh -c '/bin/true & wait; echo "a second process: $?"'

title "a scope that failed stays behind and keeps its name"
systemd-run -q --scope --unit=docker-failed.scope -p RuntimeMaxSec=1 /bin/sleep 30
sleep 1; state docker-failed.scope
"$ask" run system.slice:docker:failed /bin/echo "MUST NOT RUN"
"$ask" delete system.slice:docker:failed
"$ask" run system.slice:docker:failed /bin/echo "the name is free again"

title "a limit written into the cgroup's file, behind systemd's back"
"$ask" run --memory 67108864 system.slice:docker:behind /bin/sh -c 'cd '$CG'/docker-behind.scope
    echo 33554432 > memory.max; cat memory.max; systemctl daemon-reload; cat memory.max
    systemctl set-property --runtime docker-behind.scope TasksMax=50; cat memory.max'

title "a process that outlives the program keeps the scope"
"$ask" run system.slice:docker:seven /bin/sh -c 'sleep 100 >/dev/null 2>&1 & echo left one behind'
sleep 1; state docker-seven.scope
"$ask" delete system.slice:docker:seven; sleep 1; echo "processes left: $(pgrep -c -x sleep)"; state docker-seven.scope

title "names"
for path in 'system.slice:docker:a b' 'system.slice:docker:a/b' 'system.slice:docker:é' 'system.slice:docker:a+b' \
    'system.slice:docker:a\x2db' 'system.slice:docker:a@b' 'system.slice:docker:_a.b' 'system.slice:docker:a:b' "system.slice:docker:$(printf 'x%.0s' $(seq 250))" ':docker:default' 'pla-ster.slice:docker:nested' 'nothing:docker:noslice'; do
    "$ask" run "$path" /bin/true 2>&1 | grep -v 'made it' | cut -c1-200
done

title "what busctl gets for a process that is already gone"
busctl call org.freedesktop.systemd1 /org/freedesktop/systemd1 org.freedesktop.systemd1.Manager StartTransientUnit 'ssa(sv)a(sa(sv))' \
    docker-gone.scope replace 1 PIDs au 1 4000000 0
sleep 1; state docker-gone.scope

title "the device filter, made by systemd"
systemd-run -q --scope -p DevicePolicy=strict -p DeviceAllow='/dev/null rwm' /bin/sh -c 'head -c1 /dev/null && echo null: yes; head -c1 /dev/zero >/dev/null && echo zero: yes'
exit 0
