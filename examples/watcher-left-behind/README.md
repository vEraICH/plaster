# watcher-left-behind

A script that Docker calls instead of `runc`. It passes every call on, and around `create` it leaves a small process behind, as plaster will leave its watcher. Then containers are ended in every way, and the process writes down what became of it. There is no Blood in it.

| File | Is |
|---|---|
| `runtime.sh` | Stands where `runc` stands. Starts the watcher in `create`, and waits for its end in `delete` |
| `watcher.py` | The stand-in for the watcher. It waits for the container's end and notes who its parent is |
| `try.sh` | The trials, in six parts: `ends`, `fails`, `keeps`, `others`, `cost`, `engine` |

How to read it: [the examples guide](../README.md#the-watcher-left-behind). What it found: [the report](../../docs/reports/2027-01-a-watcher-under-docker.md).

## Running it

**Only in a machine you can throw away**, such as [the lab](../../docs/lab.md). It kills Docker's helper processes, and the engine. It needs `docker`, `dockerd`, `runc`, `python3`, `flock`, root, cgroup version 2, and the image `alpine:3.22`.

`$LAB` is the lab's folder. One part at a time, because each takes 5 to 10 minutes there:

```sh
cd examples/watcher-left-behind
VM_TIMEOUT=1500 $LAB/vmrun "$PWD" "DOCKERD_FLAGS='--add-runtime left-behind=$PWD/runtime.sh' bash $LAB/docker.sh './try.sh ends'"
```

Each line from the watcher or the runtime starts with the seconds since the first line shown. After `engine`, two complaints that there is no engine are expected: that part stops it.

`others` leaves one helper process and one cgroup folder behind on purpose. Its last trial shows that they stay when a watcher in the container's cgroup works on for too long. They go with the machine.

`keeps` gives `docker run -dt` 40 seconds and `docker start` 60, and then stops them. Exit status 137 or 124 there means that it hung. Before its `docker start`, it deletes the old watcher's lock file, because that lock alone would make the start hang. The report says why.

The example is not a pattern to copy as it is. Its wait in `create`, and the second one in `delete`, have no limit, and it opens the process descriptor from a bare number. The report says what to do instead.

`create` and `start` are two calls, so "ready" comes before the app runs. "Parent: sh(1)" is the lab's first process. On a server that would be systemd.

## Checked

One row for each time this example was run. Newest first. It uses no Blood, so the versions that matter are Docker's.

| Date | Blood | Where | What was run | Result |
|---|---|---|---|---|
| 2027-01-01 | none | The lab's virtual machine: x86-64, kernel 6.8, cgroup version 2, Docker 29.10.2, containerd 2.4.3, `runc` 1.5.3, Python 3, `alpine` 3.22 | `try.sh`, every part at least twice | Passed. The watcher lives on under the helper. Two hangs on purpose, both from descriptors it kept |
