# device-filter

Reads the device setting Docker sends, builds the small eBPF program the kernel wants for it, and attaches that to a cgroup. All in Blood: no C file, no library for it, and no eBPF compiler.

| File | Is |
|---|---|
| `setting.blood` | The setting's shape, read from JSON, and the lines `runc` adds to it |
| `filter.blood` | The setting made into a program. No kernel call |
| `filter_tests.blood` | Its tests, which run anywhere. `decide` runs a program as the kernel would |
| `main.blood` | The kernel calls: loading, attaching, listing, and trying it on a child |
| `ask.py` | Asks the kernel 58,368 questions from inside a cgroup. It opens no device |
| `trials.sh` | The comparison with `runc`, and what a container can reach without a filter. Cgroups made directly |
| `trials-systemd.sh` | The same questions, when systemd makes the cgroup |
| `try-docker.sh` | What a container can reach, put to Docker itself |

The setting is the one in [`docker-recorder`](../docker-recorder/config-alpine-sh.json), as Docker sent it.

How to read it: [the examples guide](../README.md#the-device-filter). What it found: [the report](../../docs/reports/2027-01-a-device-filter-from-blood.md).

## Running it

`blood check`, `blood lint`, `blood test` and `blood build` can run outside. Run the program and the scripts **only in a machine you can throw away**, such as [the lab](../../docs/lab.md). `$LAB` is the lab's folder:

```sh
cd examples/device-filter
blood test
blood build -o /tmp/devicefilter
$LAB/vmrun "$PWD" '/tmp/devicefilter ../docker-recorder/config-alpine-sh.json'
```

It prints the program in words, and then:

```
without the filter, a new file for zero: made, opened
without the filter, a new file for kmsg: made, opened
with the filter, a new file for zero: made, opened
with the filter, a new file for kmsg: made, not opened (error 1)
```

`zero` is `/dev/zero`, which Docker's setting allows. `kmsg` is the kernel's log, which it does not.

The trials need `runc`, `jq`, `python3`, `setpriv`, `script` and `mke2fs`, installed outside. The first takes about 4 minutes:

```sh
VM_TIMEOUT=900 $LAB/vmrun "$PWD" 'bash trials.sh /tmp/devicefilter'
VM_TIMEOUT=900 $LAB/vmrun "$PWD" "bash $LAB/docker.sh 'bash try-docker.sh'"
```

`trials-systemd.sh` needs the lab's second machine, where systemd is process 1: [how to make it](../ask-systemd/README.md#running-it). `$LAB` is then that one's folder:

```sh
VM_TIMEOUT=600 $LAB/vmrun "$PWD" 'bash trials-systemd.sh /tmp/devicefilter'
```

## Checked

One row for each time this example was run. Newest first. When a new Blood breaks it, the row says what broke and what the fix was.

| Date | Blood | Where | What was run | Result |
|---|---|---|---|---|
| 2027-01-02 | 0.0.30 | The lab's virtual machine: x86-64, kernel 6.8, `runc` 1.5.3, Docker 29.10.2. The one with systemd 255 for `trials-systemd.sh` | `blood check`, `blood lint`, `blood test` (5 passed), then inside: the example as above, `trials.sh` and `trials-systemd.sh` twice each, `try-docker.sh` once | Passed. For Docker's setting, no answer differs from `runc`'s or systemd's |
