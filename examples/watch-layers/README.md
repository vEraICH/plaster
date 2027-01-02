# watch-layers

Sets several file watches on one container at the same time, each in a different place, and prints what each was told. The container's root folder is stacked from layers: by hand with an overlay mount, or by a real Docker engine. The watch is written in Blood.

| File | Is |
|---|---|
| `main.blood` | One watch. Its arguments say where it is set and whether it only reports or asks |
| `mounts.blood` | Reads the kernel's list of a container's mounts, and writes names as text. Pure |
| `app.c` | The app that is watched. It opens files in every way the report asks about, and tries to get out of the watch |
| `watched-runc.sh` | Stands where `runc` stands. It sets the watches before and after `create`, and passes every call on to `runc` |
| `trials.sh` | The trials, the same for both kinds of root folder |
| `try-by-hand.sh` | Stacks the layers by hand and runs the trials. No Docker engine needed |
| `try-docker.sh` | Runs them on a real engine, and then asks who else opens files, and how a setting for plaster arrives |
| `make-layer.sh`, `common.sh` | Used by the others |

What the code teaches: [the examples guide](../README.md#the-watch-on-a-layered-root-folder). What it found: [the report](../../docs/reports/2027-01-watching-a-layered-root.md).

## Running it

**Only on a machine you can throw away**, such as [the lab](../../docs/lab.md). It needs Linux and root, mounts things, and in the asking trials every program in the container waits for an answer. A mistake there can hang the machine.

Build first. This can be done outside the lab:

```sh
cd examples/watch-layers
blood build -o /tmp/layerwatch
cc -static -O1 -o /tmp/layerwatch-app app.c
```

By hand. It needs `runc` and `jq`:

```sh
VM_TIMEOUT=900 $LAB/vmrun "$PWD" ./try-by-hand.sh
```

With Docker. The engine must know the runtime `watched`, and the lab's `docker.sh` passes that on:

```sh
VM_TIMEOUT=1800 $LAB/vmrun "$PWD" "DOCKERD_FLAGS='--add-runtime watched=$PWD/watched-runc.sh' bash $LAB/docker.sh ./try-docker.sh"
```

For Docker's older way to keep layers, add `--storage-driver overlay2` to those flags.

Each line of output is one report: the watch's name, what happened, the path as the app knows it, and the program that did it. Two lines may come in another order, or a file under its new name instead of its old one, from run to run. The report says why.

## Checked

One row for each time this example was run against a version of Blood. Newest first. When a new Blood breaks it, the row says what broke and what the fix was.

| Date | Blood | Where | What was run | Result |
|---|---|---|---|---|
| 2027-01-02 | 0.0.30 | The lab's virtual machine, versions as in the last row | `blood check`, `blood lint` (no findings), `blood test` (7 passed), `./try-by-hand.sh`, also with the program built with 0.0.28, and `./try-docker.sh` once with each kind of storage | Passed. Nothing had to change. By hand, twice with each build: what the app could and could not do was the same all four times. The watches' lines differ from run to run, as much between two runs of one build as between the builds |
| 2027-01-01 | 0.0.28 | The same machine and versions as the row below | After the mounts are read from the kernel's list, and with the trials of stepping out: `blood check`, `blood lint` (no findings), `blood test` (7 passed), `./try-by-hand.sh`, `./try-docker.sh` with both kinds of storage | Passed |
| 2027-01-01 | 0.0.28 | The lab's virtual machine: x86-64, kernel 6.8, `runc` 1.5.3, Docker 29.10.2, containerd 2.4.3, Compose 5.8.1, `alpine` 3.22 | `blood check`, `blood test` (4 passed), `./try-by-hand.sh`, `./try-docker.sh` with Docker's default storage and with `--storage-driver overlay2` | Passed. Two refusals on the way: a slice of a borrowed `str` needs `.clone()` to be given back inside a tuple, and a `catch` arm names an error as `std.os.Errno { code }`, not `std.os.Errno => e` |
