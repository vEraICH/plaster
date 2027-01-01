#!/bin/bash
# Shows what `runc` asks of systemd for Docker's kind of cgroup path, and what it writes into the
# cgroup's files itself. Only in a throwaway machine where systemd is process 1, as for trials.sh.
# It needs `runc`, `jq` and `strace`, and a machine in which no bus runs yet:
#
#     $LAB/vmrun "$PWD" 'bash record-runc.sh'
[ "$(hostname)" = throwaway-vm ] || { echo "only in the throwaway machine" >&2; exit 2; }
W=/tmp/work B=/tmp/work/bundle id=$(printf 'ab%.0s' $(seq 32))
scope=docker-$id.scope
mkdir -p $B/rootfs && cp /usr/bin/busybox $B/rootfs/sleep && cd $B && runc spec && mv config.json plain.json
jq --arg path "system.slice:docker:$id" '.process.terminal = false | .process.args = ["/sleep", "1000"] | .linux.cgroupsPath = $path
    | .linux.resources += {memory: {limit: 67108864, swap: 134217728}, cpu: {quota: 50000, period: 100000}, pids: {limit: 100}}' plain.json > config.json
short() { sed "s/$id/<id>/g" | cut -c1-1500; }
# Calls to systemd and to the bus. The bus alone knows who :1.0 is: systemd itself.
calls() { jq -c 'select((.type == "method_call" and .sender != ":1.0") or .member == "JobRemoved" or .type == "error")
    | [.type, .member // .error_name, .payload.type, .payload.data]' $W/monitor | short; }

round() {
    echo; echo "== $1: create"
    # strace would wait for the container too, so it is ended once `create` has written the number.
    strace -I1 -f -y -s 200 -e trace=connect,write,bpf -o $W/trace runc --systemd-cgroup create --pid-file $W/pid $id </dev/null >/dev/null 2>&1 & tracer=$!
    until [ -s $W/pid ]; do sleep 1; done; sleep 1; kill $tracer; wait $tracer
    grep -o 'sun_path="/[^"]*".*' $W/trace | sort | uniq -c
    grep -E 'write\([0-9]+</sys/fs/cgroup' $W/trace | sed 's/^[0-9]* *//' | short
    grep -o 'bpf(BPF_[A-Z_]*' $W/trace | sort | uniq -c
    short < /proc/$(cat $W/pid)/cgroup
    echo "== $1: delete"; rm $W/pid
    runc --systemd-cgroup delete --force $id; echo "exit status $?"
    sleep 1; ls -d /sys/fs/cgroup/system.slice/$scope 2>&1 | short
}

round "systemd's own socket"
systemctl --job-mode=ignore-dependencies start dbus.socket dbus.service
busctl monitor --json=short > $W/monitor 2>/dev/null & monitor=$!; sleep 2
round "the bus"
sleep 1; kill $monitor; calls

echo; echo "== a name that is taken"
systemd-run -q --scope --unit=$scope /bin/sleep 1000 & sleep 2
runc --systemd-cgroup create $id </dev/null 2>&1 | short
echo "processes in the scope: $(wc -l < /sys/fs/cgroup/system.slice/$scope/cgroup.procs)"
systemctl stop $scope
