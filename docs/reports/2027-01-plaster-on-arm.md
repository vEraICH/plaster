# plaster on ARM: the first run

Report, 1 January 2027. Written by the architect from what the owner ran on the owner's Mac, one step at a time, and pasted back. For issues #55 and #11. Status: what was run. Each command was run once.

## Question

plaster had only ever run on x86-64. Does Blood, and does plaster, behave the same on ARM Linux? One kernel call, `pivot_root`, has a different number there.

## Short answer

**Yes. Every check plaster has passed on ARM at the first try, and `plaster run` started a container.** The one failure was expected: an older example still has the x86-64 number written in.

## The machine

| | |
|---|---|
| Computer | A Mac with an Apple M5 Pro processor |
| Linux virtual machine | Colima 0.10.3, a profile of its own named `plaster`, started with 4 processors, 4 GB of memory and 20 GB of disk, on macOS's own virtualization |
| Linux | Ubuntu 24.04.4 LTS, kernel 6.8.0-117, ARM (`aarch64`) |
| cgroup | Version 2 |
| Blood | 0.0.28. It reports its host as `aarch64-unknown-linux-gnu` |
| C compiler | Clang 18.1.3 |
| plaster | `develop` at `a3cc91e` |

The Mac's home folder is shared into the Linux machine at the same path, so the clone on the Mac is the folder used inside.

## How it was set up

On the Mac:

```sh
colima start plaster --cpu 4 --memory 4 --disk 20
colima ssh --profile plaster
```

Inside the Linux machine:

```sh
cd /tmp && curl -fsSLO https://github.com/anomalyco/blood/raw/HEAD/tools/install/install.sh
sh install.sh --version 0.0.28
echo 'export PATH="$HOME/.blood/bin:$PATH"' >> ~/.profile && . ~/.profile
sudo apt-get update && sudo apt-get install -y clang build-essential
```

**On a slow connection the installer did not finish.** It downloads a 148 MB archive, and it stopped with a time-out twice, each time starting again from nothing. What worked: fetch the two files on the Mac with a download that can resume, then give them to the installer inside the machine.

```sh
curl -L -C - --retry 20 --retry-all-errors -O https://github.com/anomalyco/blood/releases/download/v0.0.28/blood-0.0.28-linux-arm64.tar.gz
curl -L -O https://github.com/anomalyco/blood/releases/download/v0.0.28/SHA256SUMS.txt
sh install.sh --version 0.0.28 --archive <the archive> --checksums <the checksums file>
```

## Results

| What was run | As | Result |
|---|---|---|
| `blood check` | user | clean |
| `blood lint` | user | 0 findings |
| `blood test --skip-tag root` | user | 87 passed |
| `blood build plaster.main -o ./plaster-bin` | user | Built, 386.2 KiB. The linker printed `warning: -z pack-relative-relocs ignored` |
| `./plaster-bin --version` | user | `plaster 0.1.0` |
| `./plaster-bin probe` | user | 1 thread at start. Hostname, mount, process, network and IPC namespaces refused with `EPERM`. The user namespace allowed |
| `sudo ./plaster-bin probe` | root | 1 thread at start. All six allowed |
| `sh tests/bundle/make.sh /tmp/b`, then `sudo ./plaster-bin run /tmp/b` | root | The program ran, and the exit status was 0 |
| `blood test --tag root`, with `sudo` | root | 4 passed |
| `examples/container-in-blood`: `./prepare.sh`, `blood run`, `./cleanup.sh` | root | **Failed, as expected.** It printed "the app ended with wait status 32256" and nothing from inside |

The root runs of `blood` were given a build cache of their own (`XDG_CACHE_HOME=/tmp/rootcache`), so that root left no files in the user's cache.

### What the program in the container reported

```
pid: 1
hostname: plaster-test
folder: /bin
env: PATH=/sbin:/bin
env: GREETING=hello there
root: bin proc
processes: 1
descriptors: 0 1 2
blocked: 0000000000000000
ignored: 0000000000000000
mounts: / /proc
```

and five namespace lines, `pid`, `net`, `ipc`, `uts` and `mnt`, each with a number of its own.

### Was the machine left as it was?

After `plaster run`: `hostname` still gave the machine's own name, `findmnt` listed 32 mounts, and the shared folder was in place. The number of mounts was not taken before the run, so this shows a machine in working order and not an exact comparison.

## Compared with x86-64

- **The test counts are the same** as the automatic checks and the reviewers report for this code on x86-64: 87 without root, and 4 more with it.
- **`pivot_root` by number works on ARM in plaster.** plaster chooses the number with `std.os.host_cpu()`: 41 on ARM, 155 on x86-64. This was the call nobody had been able to check. Here the container started, so it worked.
- **The container example fails on ARM**, because it has the x86-64 number written in. Issue #117.
- **The linker warning** was not compared with x86-64 and not looked into. The program runs.
- **cgroup version 2.** Nothing plaster does today depends on the cgroup version. It will from 0.0.4.

## What it means

- The largest thing nobody had checked is checked. Blood's toolchain, plaster's kernel calls and its tests carried over to ARM without a change to plaster.
- From now on, each version's own test is run on this machine too, as [how a version is released](../release.md) asks.

## What was not tried

- **Anything under Docker.** That is for 0.0.3 and after.
- **The two ways of watching** on ARM. That is issue #73.
- **Changed or broken versions of plaster.** This machine is the owner's and is kept, so only reviewed code from `develop` was run as root.
- **The tasks of 0.0.1 that were still open** (#107, #110, #82, #67). They were not in `develop` at this commit, so 0.0.1's final code still needs its own run here.
- **Blood on macOS itself.** plaster needs a Linux kernel.
- **A second run** of anything.
