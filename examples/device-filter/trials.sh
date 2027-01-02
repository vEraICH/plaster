#!/bin/bash
# Compares this example's filter with the one `runc` attaches, and tries what a container can do
# without one. Everything here is for Docker's own ("cgroupfs") way to make a cgroup: see
# trials-systemd.sh for the other. Run it in the throwaway machine of docs/lab.md. It needs `runc` and
# `jq`, and the example built outside:
#
#     blood build -o /tmp/devicefilter
#     VM_TIMEOUT=600 $LAB/vmrun "$PWD" 'bash trials.sh /tmp/devicefilter'
[ "$(hostname)" = throwaway-vm ] || { echo "only in the throwaway machine" >&2; exit 2; }
filter=$1 here=$PWD C=/sys/fs/cgroup W=/tmp/work B=/tmp/work/bundle docker=$PWD/../docker-recorder/config-alpine-sh.json
mkdir -p $B/rootfs/old $W/volume && cd $W
for name in sh sleep head mknod mount cat echo; do cp /usr/bin/busybox $B/rootfs/$name; done
# `runc`'s own plain setting, with the devices and the capabilities Docker sends.
(cd $B && runc spec) && jq --slurpfile docker "$docker" '.linux.resources.devices = $docker[0].linux.resources.devices
    | .process.capabilities = $docker[0].process.capabilities | .process.terminal = false | .root.readonly = false
    | .process.env = ["PATH=/"]' $B/config.json > docker.json
devices() { jq "{linux: {resources: {devices: $1}}}" -n; }

echo "== The example, as it is, and with nothing added to the setting"
"$filter" "$docker" | tail -6
"$filter" "$docker" --as-written | tail -4

# The cgroup /mine has the example's filter. /theirs is made by runc, for the same setting.
compare() {
    mkdir -p $C/mine && "$filter" attach $1.json $C/mine && "$filter" list $C/mine && python3 -I "$here/ask.py" $C/mine > $1.mine
    jq --slurpfile from $1.json '.linux.resources = $from[0].linux.resources | .linux.cgroupsPath = "/theirs" | .process.args = ["sleep", "1000"]' docker.json > $B/config.json
    if runc create --bundle $B theirs < /dev/null > create.log 2>&1; then
        "$filter" list $C/theirs; python3 -I "$here/ask.py" $C/theirs > $1.theirs
        echo "$(wc -l < $1.mine) questions, $(grep -c yes $1.mine) allowed by the example, $(grep -c yes $1.theirs) by runc. Different: $(paste -d' ' $1.mine $1.theirs | awk '$4 != $8' | wc -l)"
        # One line for each major number and kind of access.
        paste -d' ' $1.mine $1.theirs | awk '$4 != $8 { split($2, n, ":"); print "  ", $1, n[1], $3 ": the example says", $4 ", runc", $8 }' | sort | uniq -c
        runc delete -f theirs
    else echo "runc does not start it: $(tail -1 create.log | cut -c1-300)"; runc delete -f theirs 2>/dev/null; fi
    rmdir $C/mine
}
cp docker.json as-docker.json
devices '[{allow: true, access: "rwm"}]' > privileged.json
devices '[{allow: false, access: "rwm"}, {allow: true, type: "c", major: 1, access: "r"}, {allow: true, type: "b", major: 7, access: "rw"},
    {allow: true, type: "c", minor: 64, access: "w"}, {allow: true, type: "c", major: 250, minor: 1, access: "r"}]' > wide.json
devices '[{allow: false, access: "rwm"}, {allow: true, type: "c", major: 250, access: "r"}, {allow: true, type: "c", major: 250, minor: 1, access: "w"}]' > two-lines.json
devices '[{allow: true, access: "rwm"}, {allow: false, type: "b", major: 7, access: "rwm"}, {allow: false, type: "c", major: 1, minor: 11, access: "w"}]' > all-but.json
devices '[{allow: false, access: "rwm"}, {allow: true, type: "c", major: 250, access: "rw"}, {allow: false, type: "c", major: 250, minor: 1, access: "rw"}]' > hole.json
for setting in as-docker privileged wide two-lines all-but hole; do echo "== Example and runc: $setting"; compare $setting; done

echo "== What a container can reach. The disk of the host is 7:0, a file made here"
head -c 1M /dev/zero > disk && printf 'the secret of the host\n' | dd of=disk conv=notrunc status=none && losetup /dev/loop0 disk
head -c 8M /dev/zero > disk2 && mke2fs -q disk2 && losetup /dev/loop1 disk2
for place in $B/rootfs volume; do mknod -m 666 $place/disk b 7 0; mknod -m 600 $place/disk-600 b 7 0; done
chown -R 100000:100000 $B/rootfs/disk-600
# try <name> <change to the setting> <command>: three times. "No filter" is runc told to allow everything.
# For the example it is the same, with the example's filter at the cgroup above.
mkdir $C/above && "$filter" attach "$docker" $C/above
try() {
    echo "- $1"
    for who in "no filter" runc example; do
        case $who in
            "no filter") change='.linux.resources.devices = [{allow: true, access: "rwm"}] | .linux.cgroupsPath = "/free"' ;;
            runc) change='.linux.cgroupsPath = "/theirs"' ;;
            example) change='.linux.resources.devices = [{allow: true, access: "rwm"}] | .linux.cgroupsPath = "/above/one"' ;;
        esac
        jq --arg command "$3" "$2 | $change | .process.args = [\"sh\", \"-c\", \$command]" docker.json > $B/config.json
        printf '    %-10s %s\n' "$who:" "$(runc run --bundle $B one < /dev/null 2>&1 | tr '\0\n' ' ' | cut -c1-110)"
        rm -f $B/rootfs/new $B/rootfs/new1
    done
}
no_mknod='.process.capabilities |= map_values(map(select(. != "CAP_MKNOD")))'
in_user_namespace='.linux.namespaces += [{type: "user"}] | .linux.uidMappings = [{containerID: 0, hostID: 100000, size: 65536}] | .linux.gidMappings = .linux.uidMappings'
volume='.mounts += [{destination: "/volume", type: "bind", source: "/tmp/work/volume", options: ["rbind"]}]'
make='mknod /new b 7 0 && head -c 22 /new'
try "Docker's capabilities: makes a file for the disk" . "$make"
try "the same, in /dev" . 'mknod /dev/new b 7 0 && head -c 22 /dev/new'
try "without CAP_MKNOD" "$no_mknod" "$make"
try "without CAP_MKNOD, the file is already in the image" "$no_mknod" 'head -c 22 /disk'
try "without CAP_MKNOD, the file is in a volume" "$no_mknod | $volume" 'head -c 22 /volume/disk'
try "user namespace: makes a file" "$in_user_namespace" 'mknod /dev/new b 7 0 && head -c 22 /dev/new'
try "user namespace: file in the image, mode 666" "$in_user_namespace" 'head -c 22 /disk'
try "user namespace: file in the image, mode 600, owned by the container's root" "$in_user_namespace" 'head -c 22 /disk-600'
try "CAP_SYS_ADMIN added, no CAP_MKNOD: mounts the host's own /dev" "$no_mknod"' | .process.capabilities |= map_values(. + ["CAP_SYS_ADMIN"])' 'mount -t devtmpfs d /old && head -c 22 /old/loop0'
try "CAP_SYS_ADMIN added: mounts a disk" '.process.capabilities |= map_values(. + ["CAP_SYS_ADMIN"])' 'mknod /new1 b 7 1 && mount -t ext2 /new1 /old && echo mounted'
echo "With the root folder and the volume mounted nodev:"
mount --bind $B/rootfs $B/rootfs && mount -o remount,bind,nodev $B/rootfs
nodev_volume=${volume/\"rbind\"/\"rbind\", \"nodev\"}
try "without CAP_MKNOD, the file is in the image" "$no_mknod" 'head -c 22 /disk'
try "without CAP_MKNOD, the file is in a volume" "$no_mknod | $nodev_volume" 'head -c 22 /volume/disk'
try "Docker's capabilities: makes a file in /dev" . 'mknod /dev/new b 7 0 && head -c 22 /dev/new'
umount $B/rootfs

echo "== A terminal, with the setting as written and with what runc adds"
for how in --as-written ""; do
    mkdir $C/strict$how && "$filter" attach "$docker" $C/strict$how $how
    jq '.linux.resources.devices = [{allow: true, access: "rwm"}] | .process.terminal = true | .process.args = ["sh", "-c", "echo a terminal works"] | .linux.cgroupsPath = "/strict'$how'/one"' docker.json > $B/config.json
    echo "${how:-with the additions}: $(script -qec "runc run --bundle $B one" /dev/null < /dev/null 2>&1 | tr -d '\r' | tail -1 | cut -c1-200)"
done

echo "== Who may attach it"
mkdir $C/who
may() { echo "$1: $(shift; "$@" "$filter" attach "$docker" $C/who 2>&1 && echo works)"; }
may "root" env
may "root without CAP_SYS_ADMIN" setpriv --bounding-set -sys_admin
may "root without CAP_SYS_ADMIN and CAP_BPF" setpriv --bounding-set -sys_admin,-bpf
may "root without CAP_SYS_ADMIN and CAP_NET_ADMIN" setpriv --bounding-set -sys_admin,-net_admin
may "root with CAP_SYS_ADMIN and nothing else" setpriv --bounding-set -all,+sys_admin
may "user 1000" setpriv --reuid 1000 --clear-groups

echo "== Several filters, and what it does not take back"
python3 -I - "$filter" "$docker" <<'P'
import os, subprocess, sys
filter, docker, root = sys.argv[1], sys.argv[2], "/sys/fs/cgroup"
def attach(setting, folder): subprocess.run([filter, "attach", setting, root + folder], check=True)
def join(folder):
    with open(root + folder + "/cgroup.procs", "w") as f: f.write("0")
def log(what):
    try: os.close(os.open("/dev/kmsg", os.O_RDONLY | os.O_NONBLOCK)); print(f"  {what}: /dev/kmsg opens")
    except OSError as e: print(f"  {what}: /dev/kmsg does not open, error {e.errno}")
for folder in ["/p", "/p/c", "/q", "/q/c", "/r"]: os.mkdir(root + folder)
attach(docker, "/p"); attach("privileged.json", "/p/c")
join("/p/c"); log("the cgroup above refuses, this one allows"); join("")
attach("privileged.json", "/q"); attach(docker, "/q/c")
join("/q/c"); log("the cgroup above allows, this one refuses"); join("")
attach(docker, "/r"); attach("privileged.json", "/r")
join("/r"); log("two at one cgroup, the second allows"); join("")
log("outside again")
os.mkdir(root + "/s"); join("/s")
held = os.open("/dev/kmsg", os.O_RDONLY | os.O_NONBLOCK)
attach(docker, "/s"); log("attached while the process is inside")
print("  a descriptor opened before still reads", len(os.read(held, 8192)) > 0, "bytes")
try: os.close(os.open(f"/proc/self/fd/{held}", os.O_RDONLY | os.O_NONBLOCK)); print("  and can be opened again through /proc")
except OSError as e: print("  and cannot be opened again through /proc, error", e.errno)
P
echo "== The largest program"
devices '[range(584) | {allow: true, type: "c", major: 200, minor: ., access: "r"}]' > longest.json
mkdir $C/long && "$filter" attach longest.json $C/long --as-written; "$filter" list $C/long
devices '[range(585) | {allow: true, type: "c", major: 200, minor: ., access: "r"}]' > longer.json
"$filter" attach longer.json $C/long --as-written
jq '.linux.resources.devices[1].mayor = 1' "$docker" > wrong.json; "$filter" attach wrong.json $C/long
echo "== Nothing is left when the cgroup is gone"
rmdir $C/long; "$filter" list $C/long
