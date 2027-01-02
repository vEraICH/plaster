# The throwaway virtual machine

How to make a small Linux machine, run one command in it as root, and throw it away. The smallest command takes about 10 seconds. For builders and reviewers in a cloud machine.

- **It protects the machine outside from damage.** The files outside can be read but not written. What is written inside is kept in memory and is gone at the end.
- **It does not keep the files outside secret.** Everything inside can read every file outside, keys and tokens too. Do not run a program in it that you would not trust to read them.
- **Never unmount `/proc` inside.** That uncovers the list of programs running outside, and commands inside then read about the wrong machine.
- **Times measured inside mean nothing for a real machine.** The processor is emulated.

## When to use it

Always, for these:

- A changed version of code that makes kernel calls, as root. [`orchestrator.md`](orchestrator.md) has this rule, under "Brief for a reviewer".
- `plaster run`, `runc run`, a Docker engine, and the tests tagged `root`.

`blood check`, `blood lint`, `blood build` and `blood test --skip-tag root` can run outside.

## What you need

| Need | Why |
|---|---|
| Ubuntu 24.04 on x86-64 | The only system this was tried on. The scripts do not work on ARM as they are |
| Root | To install the packages. Only root was tried |
| About 1 GB of disk | About 170 MB for the folder, the rest for the packages. Docker needs more |
| 2 processors and 4 GB of memory for each machine | More than half of the memory holds the files written inside |
| `blood` on your `PATH`, and a C compiler named `cc` | For plaster's tests. See [Building](../README.md#building) |

It works inside a cloud machine too: it needs no processor support for virtual machines.

## Make it

Once, as root, in a new empty folder outside the repository. Do all the steps in the same shell.

**1. The packages.**

```sh
apt-get update
apt-get install -y qemu-system-x86 busybox-static cpio zstd kmod procps
```

**2. The kernel.** Ubuntu takes old versions out of its archive, so ask for today's. `$K` is then a name like `6.8.0-163-generic`.

```sh
K=$(apt-cache depends linux-image-generic | sed -n 's/.*Depends: linux-image-//p')
echo "$K"
apt-get download "linux-image-$K" "linux-modules-$K"
for deb in linux-*.deb; do dpkg-deb -x "$deb" x; done
cp "x/boot/vmlinuz-$K" kernel
depmod -b x "$K"
```

A warning from `apt-get download` about "unsandboxed" does no harm. No kernel is installed outside, only unpacked.

**3. What the machine starts with.**

```sh
mkdir -p ird/bin ird/mods
cp /usr/bin/busybox ird/bin/
for m in netfs 9pnet 9pnet_virtio 9p overlay; do
  find x -name "$m.ko.zst" -exec zstd -dqf {} -o "ird/mods/$m.ko" \;
done
ls ird/mods    # must list five files
```

**4. The two scripts.** Save this one as `ird/init`:

```sh
#!/bin/busybox sh
# The first program in the machine. It puts a layer in memory over the files outside, and moves there.
B=/bin/busybox
$B mkdir -p /proc /lower /over /new
$B mount -t proc proc /proc
for m in netfs 9pnet 9pnet_virtio 9p overlay; do $B insmod /mods/$m.ko || echo "VM: cannot load $m"; done
$B mount -t 9p -o trans=virtio,version=9p2000.L,ro,msize=512000,cache=loose host /lower || echo "VM: no files from outside"
$B mount -t tmpfs -o size=2500m tmpfs /over
$B mkdir -p /over/up /over/work
$B mount -t overlay -o lowerdir=/lower,upperdir=/over/up,workdir=/over/work overlay /new || echo "VM: no overlay"
$B mkdir -p /new/proc /new/sys /new/dev /new/vmjob
$B mount -t proc proc /new/proc
$B mount -t sysfs sys /new/sys
$B mount -t cgroup2 cgroup2 /new/sys/fs/cgroup
$B mount -t devtmpfs dev /new/dev
$B mkdir -p /new/dev/pts /new/dev/shm
$B mount -t devpts devpts /new/dev/pts -o ptmxmode=666
$B mount -t tmpfs tmpfs /new/dev/shm
$B ln -sf /proc/self/fd /new/dev/fd
n=0; for d in stdin stdout stderr; do $B ln -sf /proc/self/fd/$n /new/dev/$d; n=$((n+1)); done
$B ip link set lo up
$B cp /job.sh /cmd.sh /new/vmjob/
$B umount /proc
exec $B switch_root /new /bin/sh /vmjob/job.sh
```

Save this one as `vmrun`:

```bash
#!/bin/bash
# vmrun <folder> <command>: runs a shell command as root in a throwaway virtual machine.
# The command's output comes here, and its exit status is this script's. 124 means it did not finish.
# VM_TIMEOUT: seconds before the machine is stopped (default 300).
set -u
V=$(cd "$(dirname "$0")" && pwd)
[ $# -ge 2 ] || { echo "usage: vmrun <folder> <command>" >&2; exit 2; }
dir=$1; shift
T=$(mktemp -d "$V/run.XXXXXX"); machine=
trap '[ -z "$machine" ] || { kill $machine; wait $machine; } 2>/dev/null; rm -rf "$T"' EXIT
trap 'exit 130' INT; trap 'exit 143' TERM; trap 'exit 129' HUP
mark=VM-$(cat /proc/sys/kernel/random/uuid)   # new each time, so no command prints it by chance
cp -a "$V/ird" "$T/ird"
printf '%s\n' "$*" > "$T/ird/cmd.sh"
cat > "$T/ird/job.sh" <<J
export HOME=$(printf %q "$HOME") TERM=dumb PAGER=cat GIT_PAGER=cat
export PATH="\$HOME/.blood/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"
hostname throwaway-vm
mkdir -p /vmcache && mount -t tmpfs tmpfs /vmcache
cp -a $(printf %q "$V")/seed/blood /vmcache/ 2>/dev/null
export XDG_CACHE_HOME=/vmcache
echo; echo $mark BEGIN
cd $(printf %q "$dir") && /bin/bash -c "set -o pipefail; /bin/bash /vmjob/cmd.sh </dev/null 2>&1 | cat"
echo "$mark \$?"
sync
echo o > /proc/sysrq-trigger
sleep 60
J
(cd "$T/ird" && find . | cpio -o -H newc --quiet | gzip -1) > "$T/i.gz"
# Two at once is the most that 4 processors hold. This waits for as long as it takes. The lock is kept
# until the new machine can be counted, so that two starts in the same instant see each other.
exec 9>/run/lock/throwaway-vm
until flock -n 9 && [ "$(pgrep -c -x qemu-system-x86)" -lt 2 ]; do flock -u 9; sleep 1; done
# setpriv stops the machine when this script is gone, even after kill -9.
# readonly=on is what protects the files outside. Never take it out.
setpriv --pdeathsig TERM timeout -k 10 "${VM_TIMEOUT:-300}" qemu-system-x86_64 -accel tcg,thread=multi -cpu max -smp 2 -m 4G \
  -kernel "$V/kernel" -initrd "$T/i.gz" -append "console=ttyS0 quiet loglevel=3 panic=-1" \
  -fsdev local,id=h,path=/,security_model=none,readonly=on,multidevs=remap \
  -device virtio-9p-pci,fsdev=h,mount_tag=host \
  -nic none -nographic -no-reboot -monitor none -serial stdio </dev/null >"$T/raw" 2>"$T/err" 9>&- &
machine=$!
while kill -0 $machine 2>/dev/null && ! pgrep -x -P $machine qemu-system-x86 >/dev/null; do sleep 0.1; done
flock -u 9
wait $machine; ended=$?; machine=
tr -d '\r' < "$T/raw" > "$T/out"
cp "$T/out" "$V/last-raw.txt"
sed "1,/^$mark BEGIN\$/d" "$T/out" | sed -n "/$mark [0-9]*\$/{s///;/./p;q};p"
code=$(sed -n "s/.*$mark \([0-9]*\)\$/\1/p" "$T/out" | tail -1)
if [ $ended -ne 0 ] || [ -z "$code" ]; then
  echo "vmrun: the command did not finish. Last lines:" >&2; tail -15 "$T/out" >&2; cat "$T/err" >&2; exit 124
fi
exit "$code"
```

Then:

```sh
chmod +x ird/init vmrun
LAB=$PWD
```

**5. Prove it, before anything dangerous runs in it.** Write a file inside, and look for it outside:

```sh
./vmrun / 'hostname; echo written inside > /root/lab-proof; cat /root/lab-proof'
ls /root/lab-proof
```

The first must print `throwaway-vm` and `written inside`, the second `No such file or directory`. **If it finds the file, stop: do not use the machine.**

**6. A small build cache.** From the top folder of this repository. Without it, each start compiles everything again. Do not copy the whole `~/.cache/blood` instead: it grows, and then the machine starts too slowly.

```sh
XDG_CACHE_HOME=$LAB/seed blood test --skip-tag root
```

**When plaster moves to a new Blood,** install it outside. The machine then has it too, and the folder's pin picks it. Make the build cache again: one made by an older Blood is not used, and everything is compiled at each start.

## Use it

`vmrun` takes a folder and one command, in quotes. `$LAB` is the folder you made above: set it again in a new shell. From the top folder of the repository:

```sh
VM_TIMEOUT=900 $LAB/vmrun "$PWD" 'blood test'
```

- **Code gets in by itself.** Every file outside is there inside, at the same path. Programs too: install what you need outside. There is no network inside.
- **Results get out only as output.** To get files out, print them as text. Keep other output apart, and show it if something fails:

  ```sh
  mkdir -p /tmp/results
  $LAB/vmrun / '{ mkdir /tmp/out && uname -a > /tmp/out/kernel.txt; } > /tmp/log 2>&1 || { cat /tmp/log; exit 1; }
    tar -C /tmp/out -cz . | base64' > /tmp/out.txt && base64 -d /tmp/out.txt | tar -xz -C /tmp/results || cat /tmp/out.txt
  ```

- **Something that needs a terminal**: use `script`, as in `script -qec "tty" /dev/null`.
- **More than one command** is easier as a script file. Begin it with this line, so that it cannot run outside by mistake:

  ```sh
  [ "$(hostname)" = throwaway-vm ] || { echo "only in the throwaway machine" >&2; exit 2; }
  ```

**How many at once.** At most two on 4 processors. `vmrun` waits by itself until fewer than two are running. Never start one around that wait, however long it takes: with three, commands run out of time and look like failures. To count them: `pgrep -c -x qemu-system-x86`.

## Throw it away

There is nothing to do. When the command ends, the machine is gone with everything in it. Each `vmrun` is a new machine. To stop one early, press Ctrl-C, or end `vmrun` with `kill`. Both stop the machine at once and leave nothing. `kill -9` stops the machine too, but leaves a `run.*` folder in the lab folder: delete it. To remove the lab itself, delete its folder.

## `runc` inside

`runc` must be installed outside. cgroups, version 2, are ready inside. This starts a container that prints one line:

```sh
$LAB/vmrun / 'mkdir -p /tmp/b/rootfs/bin && cd /tmp/b && cp /usr/bin/busybox rootfs/bin/sh && runc spec &&
  sed -i "s/\"terminal\": true/\"terminal\": false/; s/\"sh\"/\"sh\", \"-c\", \"echo hello from runc\"/" config.json && runc run one'
```

## A Docker engine inside

Install Docker's packages outside, from [Docker's own page](https://docs.docker.com/engine/install/ubuntu/). On an ordinary machine that also starts an engine outside. Stop that one, and work only with the one inside.

**Images get in as files**, because there is no network inside. Fetch them outside, in the lab folder. This does not need an engine:

```sh
apt-get install -y skopeo
mkdir -p images
skopeo copy docker://docker.io/library/alpine:3.22 docker-archive:images/alpine.tar:alpine:3.22
```

Save this as `docker.sh` in the lab folder:

```bash
#!/bin/bash
# docker.sh <command>: starts a Docker engine, loads images/*.tar, runs a shell command, stops the engine.
# DOCKERD_FLAGS: more flags for the engine. Set it inside vmrun's quotes.
[ "$(hostname)" = throwaway-vm ] || { echo "only in the throwaway machine" >&2; exit 2; }
here=$(cd "$(dirname "$0")" && pwd)
# The engine cannot keep its layers on the machine's own layered disk, so it gets plain memory.
for d in /run /var/lib/docker /var/lib/containerd; do mkdir -p $d; mount -t tmpfs tmpfs $d; done
# The kernel loads what Docker's network needs by itself, when it finds its modules here.
k=$(uname -r); mkdir -p /lib/modules
[ -e "/lib/modules/$k" ] || ln -s "$here/x/lib/modules/$k" "/lib/modules/$k"
dockerd ${DOCKERD_FLAGS:-} >/run/dockerd.log 2>&1 &
engine=$!
for _ in $(seq 120); do docker info >/dev/null 2>&1 && break; sleep 1; done
docker info >/dev/null 2>&1 || { echo "the engine did not start:"; tail -20 /run/dockerd.log; exit 1; }
for image in "$here"/images/*.tar; do docker load -q -i "$image"; done
bash -c "$*"; code=$?
docker ps -aq | xargs -r docker rm -f >/dev/null
kill $engine; wait $engine
exit $code
```

Then, in the lab folder:

```sh
VM_TIMEOUT=900 ./vmrun "$PWD" 'bash docker.sh "docker run --rm alpine:3.22 ping -c 1 172.17.0.1"'
```

`172.17.0.1` is the engine's side of Docker's bridge network, so an answer shows that the network works. Flags for the engine go inside the quotes: `'DOCKERD_FLAGS="--debug" bash docker.sh "..."'`. [`examples/docker-recorder`](../examples/docker-recorder/README.md) and [what Docker sends](reports/2027-01-what-docker-sends.md) were made in such a machine.

## What it cannot do

- Keep a secret, reach a network, or keep anything. At most 2.5 GB can be written inside.
- Show an ordinary server. There is no systemd, no AppArmor, and one kernel version.

## What goes wrong

| What you see | Why, and what to do |
|---|---|
| The command is done, but `vmrun` waits until the time limit | A process left running inside, such as `sleep 1000`, holds the output open: stop it, or send its output to a file. Or a program waits for a key. The pager is set to `cat` for this reason |
| `the command did not finish`, exit status 124 | The time limit, or the machine stopped. Raise `VM_TIMEOUT`. `last-raw.txt` in the lab folder has everything the last machine printed, the kernel's messages too |
| A file changed outside is old inside | The machine may keep what it has read. Do not change files outside while it runs |
