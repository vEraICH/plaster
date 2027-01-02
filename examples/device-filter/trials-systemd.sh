#!/bin/bash
# The device filter when systemd makes the cgroup. Run it in a throwaway machine where systemd is
# process 1: the README of examples/ask-systemd says how to make one. It needs `runc` and `jq`, and
# the example built outside:
#
#     VM_TIMEOUT=600 $LAB/vmrun "$PWD" 'bash trials-systemd.sh /tmp/devicefilter'
[ "$(hostname)" = throwaway-vm ] && [ "$(cat /proc/1/comm)" = systemd ] || { echo "only in the throwaway machine with systemd" >&2; exit 2; }
filter=$1 here=$PWD C=/sys/fs/cgroup/system.slice W=/tmp/work B=/tmp/work/bundle docker=$PWD/../docker-recorder/config-alpine-sh.json
mkdir -p $B/rootfs && cd $W && cp /usr/bin/busybox $B/rootfs/sleep && (cd $B && runc spec && mv config.json plain.json)
ask() { python3 -I "$here/ask.py" "$C/$1" > "$2"; echo "  $(wc -l < "$2") questions, $(grep -c yes "$2") allowed"; }
# A scope with a sleeping process in it, as plaster would ask for one. The rest are its properties.
scope() {
    name=$1; shift
    systemd-run -q --scope --slice=system.slice --unit="$name" -p Delegate=yes "$@" sleep 1000 > /dev/null 2>&1 < /dev/null &
    until grep -qs . "$C/$name.scope/cgroup.procs"; do sleep 0.2; done
}
systemctl --version | head -1

echo "== A scope for which nobody says anything about devices"
scope silent; "$filter" list $C/silent.scope

echo "== The list given to systemd as properties, and nothing else"
# What runc would send: one pair for each line that is left when later lines have undone earlier ones.
properties=(-p DevicePolicy=strict)
for device in "char-* m" "block-* m" /dev/char/1:{3,5,7,8,9}" rwm" /dev/char/5:{0,1,2}" rwm" "char-136 rwm" "/dev/char/10:200 rwm"; do properties+=(-p "DeviceAllow=$device"); done
scope asked "${properties[@]}"; "$filter" list $C/asked.scope; ask asked.scope asked

echo "== The example's filter, in a cgroup made directly"
mkdir $C/mine && "$filter" attach "$docker" $C/mine; ask mine mine
echo "answers that differ from systemd's: $(diff mine asked | grep -c '^<')"

echo "== runc --systemd-cgroup"
jq --slurpfile docker "$docker" '.linux.resources.devices = $docker[0].linux.resources.devices | .process.terminal = false
    | .process.args = ["/sleep", "1000"] | .linux.cgroupsPath = "system.slice:docker:one"' $B/plain.json > $B/config.json
runc --systemd-cgroup create --bundle $B one < /dev/null > create.log 2>&1 || cat create.log
"$filter" list $C/docker-one.scope; ask docker-one.scope runc
echo "answers that differ from the example's: $(diff mine runc | grep -c '^<')"

echo "== The example's filter attached beside systemd's, and to the scope for which nothing was said"
"$filter" attach "$docker" $C/asked.scope; "$filter" list $C/asked.scope
"$filter" attach "$docker" $C/silent.scope; "$filter" list $C/silent.scope

echo "== After systemctl daemon-reload, and after a changed property"
systemctl daemon-reload
for one in asked silent docker-one; do echo "$one:"; "$filter" list $C/$one.scope; done
systemctl set-property --runtime asked.scope TasksMax=50; echo "asked:"; "$filter" list $C/asked.scope
# What systemd knows is now less than what the example's filter allows. The stricter one counts.
systemctl set-property --runtime silent.scope DevicePolicy=strict; echo "silent:"; "$filter" list $C/silent.scope; ask silent.scope silent
systemctl set-property --runtime docker-one.scope TasksMax=50; echo "docker-one:"; "$filter" list $C/docker-one.scope
