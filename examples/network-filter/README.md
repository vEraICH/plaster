# network-filter

Puts a filter on a child, so that the Linux kernel asks this program before the child may connect to the network. It allows this machine and refuses everything else. It does what [`ask-before-connect`](../ask-before-connect/) does, with no C file.

| File | Is |
|---|---|
| `filter.blood` | The filter: a program of 16 instructions, or 11 on ARM, that picks out `connect`. No kernel call |
| `address.blood` | The address the app gave, read from its bytes, and the rule about it. No kernel call |
| `main.blood` | The kernel calls: the child puts the filter on, the parent takes hold of the questions and answers them |
| `filter_tests.blood`, `address_tests.blood` | Their tests, which run anywhere |
| `app.py`, `probe.c`, `trials.sh` | For the trials only. `app.py` is an ordinary app. `probe.c` connects in unusual ways |

How to read it: [the examples guide](../README.md#the-network-filter). What it found: [the report](../../docs/reports/2027-01-a-network-filter-from-blood.md).

## Running it

`blood check`, `blood lint`, `blood test` and `blood build` can run outside. Run the program itself as root, and **only in a machine you can throw away**, such as [the lab](../../docs/lab.md). `$LAB` is the lab's folder:

```sh
cd examples/network-filter
blood test
blood build -o /tmp/networkfilter
$LAB/vmrun "$PWD" '/tmp/networkfilter'
$LAB/vmrun "$PWD" '/tmp/networkfilter python3 app.py'    # any program
```

The first prints this. The process number differs:

```
supervisor: process 121 wants 127.0.0.1:53 -> allow
app: connect 127.0.0.1:53 -> connected
supervisor: process 121 wants 10.9.9.9:443 -> refuse
app: connect 10.9.9.9:443 -> error 1
supervisor: child finished with status 0
```

The trials take about a minute and need `python3`, `setpriv` and `unshare`. They run in a network of their own. At the end they change a setting of the machine that cannot be changed back before it restarts:

```sh
cc -O1 -static -no-pie -o /tmp/probe probe.c
(cd ../system-call-filter && blood build -o /tmp/syscallfilter)
VM_TIMEOUT=600 $LAB/vmrun "$PWD" './trials.sh /tmp/networkfilter /tmp/probe /tmp/syscallfilter'
```

## What it does not see

It asks about `connect` only. `sendto`, `sendmsg` and `sendmmsg` can be given an address too, and are not asked about. Some programs look up names that way. **A whole TCP connection can be made that way as well**, with `sendto` and the flag `MSG_FASTOPEN`. Nor is a 32-bit program that connects through the old call `socketcall`. And an app that means to cheat can change the address after it was read. [The report](../../docs/reports/2027-01-a-network-filter-from-blood.md#what-the-filter-does-not-see) has the list.

## Checked

One row for each time this example was run. Newest first. When a new Blood breaks it, the row says what broke and what the fix was.

| Date | Blood | Where | What was run | Result |
|---|---|---|---|---|
| 2027-01-02 | 0.0.30 | The lab's virtual machine: x86-64, kernel 6.8, as root. Not run on ARM, nor on any other kernel | `blood check`, `blood lint`, `blood test` (12 passed, the last one added after the runs inside) outside. Inside, `trials.sh` twice, which runs the example 5 times. Two trials by hand, which are not in this folder: an app that gets signals while its question waits, and name lookups with `wget` from `alpine` 3.22 and with Python. [The report](../../docs/reports/2027-01-a-network-filter-from-blood.md) describes both | Passed. The example printed the same 5 times out of 5 |
