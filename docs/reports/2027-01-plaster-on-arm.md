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

## The second run: the final code of 0.0.1

2 January 2027, on the same machine, by the owner, one step at a time, and written up by the architect from what was pasted back. For issues #119 and #117. The first run was at `a3cc91e`, before the last tasks of 0.0.1 were merged. This one is at the tag `v0.0.1`, commit `5eca666`. Each command was run once.

| What was run | As | Result |
|---|---|---|
| `git checkout v0.0.1` | user | At `5eca666` |
| `blood check` | user | clean |
| `blood lint` | user | 0 findings |
| `blood test --skip-tag root` | user | 117 passed |
| `blood build` of both programs, then `--version` | user | `plaster 0.0.1` and `plastermon 0.0.1`. The linker gave the same warning as in the first run |
| `sh tests/bundle/make.sh /tmp/b`, then `sudo ./plaster-bin run /tmp/b` | root | The program ran, and the exit status was 0 |
| `blood test --tag root`, with `sudo` | root | 10 passed |
| `examples/container-in-blood`, on `develop` as pulled that morning: `./prepare.sh`, `blood run`, `./cleanup.sh` | root | **Passed.** It failed in the first run. Since pull request #134 it chooses the number of `pivot_root` by processor |

`plaster probe` was not run again.

The program in the container reported four lines it did not report in the first run, because the test program has learned to ask:

```
session and group: 1 1
users: 0 0 0
groups: 0 0 0
extra groups:
```

The rest was as in the first run.

The example printed, from inside: process 1, the hostname `plaster-box`, its three arguments, a root folder holding `tmp etc bin`, its own `/etc/motd`, and "No such file or directory" for the host's `/etc/shadow`. Then "the app ended with wait status 0", and that plaster saw `/bin/inside` run and `/etc/motd` opened. Afterwards `hostname` gave the machine's own name.

**What this settles**

- **The signal code runs on ARM.** It hands the kernel a signal set as a Blood struct, which had only run on x86-64. The ten root tests include the signal tests, and all passed.
- **The program has its own session and no groups of the caller's on ARM**, as the lines above show.
- **The container example works on both processors.** Issue #117 can be closed.
- Version 0.0.1 has passed its own tests on x86-64 and on ARM, at the tagged commit.

**Not done in this run:** `plaster probe`, a second run of anything, and the steps of issues #104, #105 and #109 by hand.

## The third run: Blood 0.0.30

2 January 2027, in the evening. For issue #140. Run by the owner on the same machine, one step at a time, with the Orchestrator guiding. Written by the architect from the results the owner passed on. Each check was run once.

- **Code:** `64497658a5795e1029120c91f1212591e5a4612b`, the commit of the branch `version/0.0.2`. It is the end of 0.0.2's code.
- **Machine:** the same Colima machine, `aarch64`. The kernel version was not printed this time.
- **Blood:** 0.0.30, installed beside 0.0.28. The archive was fetched by hand on the Mac, and its checksum was OK. The installer was given the two files:

```sh
curl -fsSL -o /tmp/install.sh https://github.com/anomalyco/blood/raw/HEAD/tools/install/install.sh
# In the folder with the archive:
sh /tmp/install.sh --version 0.0.30 --archive blood-0.0.30-linux-arm64.tar.gz --checksums SHA256SUMS.txt
```

The installer also made 0.0.30 the default.

| What was run | As | Result |
|---|---|---|
| `blood check` | user | Clean |
| `blood lint` | user | 0 findings |
| `blood test --skip-tag root` | user | 165 passed |
| `blood build` of both programs, then `--version` | user | `plaster 0.0.2` (450.2 KiB) and `plastermon 0.0.2` (194.2 KiB). The linker warning `-z pack-relative-relocs ignored`, as before |
| `tests/bundle/make.sh /tmp/b`, then `plaster-bin run /tmp/b` | user, then root | Exit status 0. The same lines as in the second run, apart from the namespace numbers |
| `blood test --tag root` | root | 11 passed |
| `examples/container-in-blood`: prepare, `blood run`, clean up | root | Passed: wait status 0, `/bin/inside` run and `/etc/motd` opened were seen, and the host's `/etc/shadow` was not there |

**Was the machine left as it was?** It had 33 mounts before the first root run, after it, and at the end. The hostname did not change.

**Compared with Blood 0.0.28:** nothing behaved differently. There are more tests than in the second run because the code has grown. The counts are the same as on x86-64 at this commit: 165 without root, and 11 as root.

**What this settles**

- **Blood 0.0.30 builds and runs plaster on ARM** as 0.0.28 did.
- **0.0.2's code has passed its own tests on x86-64 and on ARM**, at the commit of `version/0.0.2`. That was the last thing 0.0.2 waited for.

**Not done in this run:** `plaster probe`, and a second run of anything. `create`, `start` and `features` are not in this commit: they belong to 0.0.3 and have not run on ARM.

## What was not tried

- **Anything under Docker.** That is for 0.0.3 and after.
- **The two ways of watching** on ARM. That is issue #73.
- **Changed or broken versions of plaster.** This machine is the owner's and is kept, so only reviewed code from `develop` was run as root.
- **The tasks of 0.0.1 that were still open** (#107, #110, #82, #67). They were not in `develop` at this commit, so 0.0.1's final code still needs its own run here.
- **Blood on macOS itself.** plaster needs a Linux kernel.
- **A second run** of anything.
