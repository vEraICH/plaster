# docker-recorder

A small shell script that sits where `runc` sits, writes down every call Docker makes, and passes each one on to the real `runc`. It answers what Docker really sends to a runtime. There is no Blood in it.

| File | Is |
|---|---|
| `recorder.sh` | The recorder. Docker calls it as if it were a runtime |
| `try.sh` | Starts a Docker engine that knows the recorder, runs the commands, and prints what was recorded |
| `show.sh` | Prints the records. `try.sh` calls it at the end |
| `config-alpine-sh.json` | The `config.json` Docker wrote for `docker run -it alpine sh`, recorded here. Names are replaced by `<id>`, and only 3 of the 42 system call entries are kept |

How to read it: [the examples guide](../README.md#the-docker-recorder). What it found: [the report](../../docs/reports/2027-01-what-docker-sends.md).

## Running it

**Only on a machine you can throw away.** `try.sh` starts an engine of its own and removes every container in it, and it kills Docker's helper processes on purpose.

It needs Linux, root, `docker`, `dockerd`, `runc` at `/usr/bin/runc`, and `script` from util-linux. `jq` and `strace` are used when they are there. No Docker engine may be running.

```sh
sudo systemctl stop docker docker.socket    # if there is one
sudo ./try.sh
sudo ./show.sh                              # the records again, from /run/recorder/calls
```

Without a network, put `hello-world.tar` and `alpine.tar`, in the form `docker load` takes, in a folder and name it in `IMAGES`.

On a machine without systemd, the last run in `try.sh` ("systemd cgroup driver") ends in an error from `runc`. That is expected: the recorder has what was sent by then.

## Checked

One row for each time this example was run. Newest first. It uses no Blood, so the versions that matter are Docker's.

| Date | Blood | Where | What was run | Result |
|---|---|---|---|---|
| 2027-01-01 | none | The same machine and versions as the row below | `try.sh`, after it gained the steps where `kill`, `delete` and a "permission denied" fail on purpose | Passed. 90 calls. Docker reads the reason for a failed `kill` or `delete` from standard error, not from the log file |
| 2027-01-01 | none | Docker 29.10.2, containerd 2.4.3, `runc` 1.5.3. A throwaway virtual machine, x86-64, kernel 6.8, cgroup version 2, no systemd, no AppArmor, no network outside. Docker's default bridge network worked | `try.sh`, with the images loaded from files: `hello-world` `sha256:d1a8d0a4…` and `alpine` 3.22 `sha256:9db29348…` | Passed. 75 calls recorded. The 8 calls for the two runs had the same arguments when `strace` watched them with no recorder in between |
