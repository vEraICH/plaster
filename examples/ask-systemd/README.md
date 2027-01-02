# ask-systemd

Asks a running systemd for a cgroup, as `runc` does when Docker uses the systemd cgroup driver, and starts a program in it. All in Blood: no C file, and no library for D-Bus.

| File | Is |
|---|---|
| `dbus.blood` | D-Bus messages: made from values, and read from bytes. No kernel call, so its tests run anywhere |
| `main.blood` | The conversation with systemd, and the child that waits until it is in the scope |
| `trials.sh` | Everything that was tried with the example: both sockets, limits, errors, names |
| `between.py` | Stands between the example and the bus for three of the trials: it makes answers slow, holds a question back, or changes it |
| `record-runc.sh` | What `runc` asks of systemd for the same kind of path, and what it writes into the cgroup's files itself |

How to read it: [the examples guide](../README.md#asking-systemd). What it found: [the report](../../docs/reports/2027-01-a-cgroup-from-systemd.md).

## Running it

`blood check`, `blood lint`, `blood test` and `blood build` can run outside. Run the program and the scripts **only in a machine you can throw away**, and one where systemd is process 1.

[The lab's machine](../../docs/lab.md) has no systemd. Make a second copy of the lab's folder, and install `systemd`, `dbus`, `jq`, `strace`, `python3` and `runc` outside. In the copy's `ird/init`, put this in place of the last line:

```sh
$B mkdir -p /new/etc/systemd/system
$B cat > /new/etc/systemd/system/lab.service <<U
[Unit]
DefaultDependencies=no
[Service]
Type=oneshot
TimeoutStartSec=infinity
ExecStart=/bin/sh /vmjob/job.sh
StandardOutput=file:/dev/ttyS0
StandardError=file:/dev/ttyS0
U
exec $B switch_root /new /lib/systemd/systemd --unit=lab.service --show-status=no --log-target=null
```

`$LAB` is that copy's folder:

```sh
cd examples/ask-systemd
blood test
blood build -o /tmp/asksystemd
$LAB/vmrun "$PWD" '/tmp/asksystemd run system.slice:docker:one /bin/sh -c "systemctl list-units --type=scope --no-legend --plain"'
```

It prints:

```
docker-one.scope: asked over /run/systemd/private, and systemd made it
process 148 waits in /system.slice/docker-one.scope
docker-one.scope loaded active running plaster example docker-one.scope
init.scope       loaded active running System and Service Manager
process 148 ended with wait status 0
```

All the trials, and the recording of `runc`. The first takes about two minutes:

```sh
$LAB/vmrun "$PWD" 'bash trials.sh /tmp/asksystemd'
$LAB/vmrun "$PWD" 'bash record-runc.sh'
```

In the trials, `MUST NOT RUN` must never be printed.

## Checked

One row for each time this example was run. Newest first. When a new Blood breaks it, the row says what broke and what the fix was.

| Date | Blood | Where | What was run | Result |
|---|---|---|---|---|
| 2027-01-02 | 0.0.30 | The lab's virtual machine with systemd, as below: x86-64, kernel 6.8 | `blood check`, `blood lint`, `blood test` (10 passed), then inside: `trials.sh`, and the same with the program built with 0.0.28. `record-runc.sh` was not run: it does not use the example | Passed. Nothing had to change. The two outputs differ only in numbers and times |
| 2027-01-01 | 0.0.28 | The same machine | After the second review: `blood check`, `blood lint`, `blood test` (10 passed), then inside: `trials.sh`, and its early signal once against the version before | Passed. **The version before believed a signal that came before it knew systemd's address** |
| 2027-01-01 | 0.0.28 | The same machine | After the review: `blood check`, `blood lint`, `blood test` (9 passed), then inside: `trials.sh` twice, and the first version once against the new trials. `record-runc.sh` was not run again | Passed. **The first version failed three of them:** it believed a signal from an ordinary user, started a program outside its scope, and waited without end on a socket whose waiting line was full |
| 2027-01-01 | 0.0.28 | The lab's virtual machine with the change above: x86-64, kernel 6.8, systemd 255, `dbus-daemon` 1.14.10, `runc` 1.5.3 | `blood check`, `blood lint`, `blood test` (6 passed), then inside: `trials.sh` twice, and `record-runc.sh` twice, once in a machine where the bus already ran | Passed. The two runs of `trials.sh` differ only in process numbers |
