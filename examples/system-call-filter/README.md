# system-call-filter

Reads the system call setting Docker sends, builds the kernel filter it asks for, and installs it on a child. All in Blood: no C file, and no library for it.

| File | Is |
|---|---|
| `docker-default.json` | The whole setting, as Docker 29.10.2 sent it for `docker run alpine` on x86-64: 42 entries, 371 names. The line about new privileges was added: Docker leaves it out |
| `setting.blood` | The setting's shape, read from JSON |
| `filter.blood` | The setting made into a filter program. No kernel call, so its tests run anywhere. `decide` runs a program as the kernel would |
| `numbers.blood` | The number of each call, by name, for five kinds of processor. Written by `make-numbers.sh` |
| `main.blood` | The kernel calls: installing the filter, and trying it on a child |
| `probe.c`, `trials.sh` | For the comparison with `runc` only |

How to read it: [the examples guide](../README.md#the-system-call-filter). What it found: [the report](../../docs/reports/2027-01-a-system-call-filter-from-blood.md).

## Running it

`blood check`, `blood lint`, `blood test` and `blood build` can run outside. Run the program itself **only in a machine you can throw away**, such as [the lab](../../docs/lab.md). `$LAB` is the lab's folder:

```sh
cd examples/system-call-filter
blood test
blood build -o /tmp/filter
$LAB/vmrun "$PWD" '/tmp/filter docker-default.json'
$LAB/vmrun "$PWD" '/tmp/filter docker-default.json /bin/sh -c "unshare -m true"'    # refused
```

The first prints, after the size and the names this processor does not have:

```
getppid(0): without the filter works, with it works
unshare(0): without the filter works, with it error 1
personality(4294967295): without the filter works, with it works
personality(262144): without the filter works, with it error 1
clone3(0): without the filter error 22, with it error 38
```

The comparison with `runc`, about 4 minutes in the lab:

```sh
cc -O1 -static -o /tmp/probe probe.c
VM_TIMEOUT=560 $LAB/vmrun "$PWD" './trials.sh /tmp/filter /tmp/probe'
```

It prints only the answers that differ. `probe.c` makes none of the calls it asks about: its first comment says how.

## What it refuses, and where it is not `runc`

- **A field it does not know stops it**, in the setting, in an entry or in a condition. If `arg`, written for `args`, were skipped, the call would be allowed with no condition. The OCI specification says to ignore unknown properties, so this is stricter than the specification.
- **It refuses by name** an unknown action, test, flag or kind of processor, and an entry with too many conditions for its jumps.
- **Settings unlike Docker's can get another answer than from `runc`, and some a less strict one:** when conditions overlap, the first entry wins. [The report](../../docs/reports/2027-01-a-system-call-filter-from-blood.md#where-it-still-differs-from-runc) lists every case that is known.
- `trials.sh` shows "allow", "log" and "trace" all as allowed, and both kinds of kill as killed.

## Checked

One row for each time this example was run. Newest first. When a new Blood breaks it, the row says what broke and what the fix was.

| Date | Blood | Where | What was run | Result |
|---|---|---|---|---|
| 2027-01-02 | 0.0.30 | The lab's virtual machine: x86-64, kernel 6.8, `runc` 1.5.3 | `blood check`, `blood lint`, `blood test` (8 passed), then inside: the example, an entry with `arg` for `args`, and `trials.sh`, also with the program built with 0.0.28. The entry that is too long was tried only by the test | Passed. Nothing had to change. `trials.sh` gives the same answers with both builds: 30 differ from `runc`'s, as before |
| 2027-01-01 | 0.0.28 | The same machine | After the review: `blood check`, `blood lint`, `blood test` (8 passed), then inside: the example, an entry with 60 conditions, an entry with `arg` for `args`, and the program read back from the kernel. `trials.sh` was not run again | Passed. Both entries are refused by name. Docker's setting gives the same program as before, byte for byte |
| 2027-01-01 | 0.0.28 | The lab's virtual machine: x86-64, kernel 6.8, `runc` 1.5.3 with `libseccomp` 2.5.5 | `blood check`, `blood lint`, `blood test` (5 passed), then inside: the example as above, and `trials.sh` | Passed. 30 of 8,290 answers differ from `runc`'s, all because this table of names is newer. None differ with the names cut down to what `libseccomp` 2.5.5 knows. **The review then broke it:** an entry of more than about 40 to 60 conditions let through what it should refuse, because `to_u8` cuts a number without a word |
