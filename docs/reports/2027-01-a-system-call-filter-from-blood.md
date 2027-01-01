# Docker's system call filter, from Blood

Report, 1 January 2027. By a builder, for issue #101. Status: what was run. Nothing here is decided.

## Question

Docker asks the runtime to refuse every system call except 371 named ones. `runc` uses a C library for this, `libseccomp`. Can plaster build and install that filter from Blood, with no C library?

## Short answer

**Yes.** The real setting becomes a filter of 971 instructions, and the kernel takes it. It took about 430 lines of Blood, without comments and tests, and a table of call numbers that a script writes. There is no C file.

**For Docker's setting it gives the same answers as `runc`.** 8,290 questions were asked under both: every number from 0 to 599 in three kinds of call, and six calls with many arguments. 30 answers differed, and each is a call that `runc`'s library is too old to know. With those names taken out of the table, none differed. Other settings can differ: see [the list](#where-it-still-differs-from-runc).

**What plaster would take on is the table, and great care.** A name that is missing from the table is a rule that is silently not applied. And a first version of the example built a wrong filter without a word, because Blood cuts a number that does not fit.

## What was run

The example is [`examples/system-call-filter`](../../examples/system-call-filter/). `trials.sh` there repeats everything in this report, except where a line says otherwise. It ran in [the lab's virtual machine](../lab.md): x86-64, kernel 6.8, `runc` 1.5.3 with `libseccomp` 2.5.5.

The setting was recorded again, from Docker 29.10.2. The copy in `docker-recorder` keeps only 3 of its 42 entries.

**Observed** means seen in the lab. **Read** means from the source of `runc` 1.5.3 or Linux 6.8, and not run.

**How every call was asked about without making it.** A second filter on the same child hands each call to a tracer. The kernel takes the strictest answer of all filters, so a refused call comes back with its error. An allowed one reaches the tracer, which turns it into no call. So `reboot` could be asked about like any other.

**What those 8,290 answers cannot tell apart:** "allow", "log" and "trace" all show as allowed, and the two kinds of kill show as one. The reviewer compared both programs without this limit, by reading them back from the kernel and running them in an interpreter of their own, on 11 million records. For Docker's setting the only differences were the same 30 calls.

## The questions, one by one

### From names to numbers

- **The numbers come from the kernel's own tables**, here of Linux 6.18. `make-numbers.sh` turns them into one Blood file of 483 names, with a column each for x86-64, 32-bit x86, x32, 64-bit ARM and 32-bit ARM. Blood's standard library has only a few numbers, each for its own use.
- **A name this processor does not have is skipped**, as `runc` does. 61 of the 371 are not calls of x86-64. Docker sends names for several processors in one list.
- **A call this kernel does not have** is allowed by the filter if the setting names it. The kernel then answers 38, "no such call", by itself (read).
- **A call newer than all the names in the setting gets error 38, not error 1.** The setting does not say so. `runc` adds it, unless the default is to allow, log or trace. The example does it too, unless the default is to allow or log. Programs try a new call first and fall back to an old one when told "no such call". "Not permitted" would make them give up.

### What the setting holds

| Part | In Docker's setting | In the example |
|---|---|---|
| Default action and its error | Refuse, error 1 | Done |
| An entry's own error | `clone3`, error 38 | Done. Observed |
| Conditions on arguments | 36 entries, one condition each: 30 for `socket`, 5 for `personality`, 1 for `clone`. They use "equal", "less than" and "these bits equal" | Done, all seven tests, and several conditions in one entry. An entry too long for its jumps, at about 40 to 60 conditions, is refused by name |
| Other actions | None | Kill, trap, trace and log are done. **Asking a supervisor is refused by name** |
| Flags | None | Two are passed on, one is skipped as in `runc`, one is refused by name. Not tried |
| `includes` and `excludes` | **Not in the file.** Docker has already decided by capability and kernel version | Refused, like any unknown field |
| Fields nobody knows, such as `arg` written for `args` | None | **Refused by name.** See below |
| Architectures | x86-64, 32-bit x86, x32 | Done. Two kinds of ARM are built but were never run |

**An unknown field is refused, and that is a choice.** The first version dropped such a field in silence, so an entry with `arg` instead of `args` allowed `unshare` with no condition at all. Observed. Now the example refuses a field it does not know in the setting, in an entry or in a condition. That covers `valuetwo` and `listenerPath` too. But the OCI specification tells a runtime to ignore properties it does not know. So plaster's own version needs a decision: refuse, or ignore and say so loudly. Recommended: refuse inside the filter part only, because a filter that is almost right is worse than none.

With `--cap-add SYS_ADMIN` Docker sent another list: 395 names, with `mount`, `unshare`, `bpf` and others allowed, and without the `clone` and `clone3` entries. So the runtime needs no knowledge of capabilities here. That recording is not in `trials.sh`.

### The kind of processor

The same number is another call on each kind, so the filter looks at the kind first.

- **A 32-bit call** from a 64-bit program is judged by the 32-bit numbers. Observed.
- **An x32 call** looks like an x86-64 call with bit 30 set in the number. Observed: judged by x32's own numbers. This kernel was built without x32, so an allowed one would still fail.
- **A kind that the setting does not list is killed**, here and in `runc`. Observed with a setting for x86-64 only.
- **For 32-bit and x32 calls only the low half of an argument counts.** The first version of the example looked at all 64 bits and differed from `runc` 390 times. That was a real fault: the kernel ignores the high half, so a program could use it to slip past a "greater than".
- **The list has a hole, in `runc` too.** It allows `socketcall`, the old 32-bit way to do everything with sockets. Its arguments are in memory, where a filter cannot look. So the 30 conditions on `socket` do not hold for a 32-bit program. Observed: the filter allows the call. **The reviewer opened sockets that way:** an ordinary one works. Kind 40, which the filter refuses with error 1 when asked for directly, gets past the filter to the kernel. There it ended with error 97, because this kernel does not have that kind.

### Size and speed

- **A plain chain would fit.** The limit is 4,096 instructions. The names are 977 calls in the three kinds together. At two instructions each that is about 2,000, plus the conditions. This was worked out, not built.
- **A search by halves is better, and costs about 10 lines.** A call needs 13 instructions on average. In a plain chain, a call near the end would need several hundred. The longest way is 134, for a `socket` that all 30 conditions refuse.
- **Neighbours that are treated alike become one piece**, which is why the program is shorter than `runc`'s: 971 against 1,315. Both were read back from the kernel.
- **Jumps:** a comparison can jump over at most 255 instructions. One extra instruction reaches any distance. The example adds it only where it is needed. Inside one entry it does not, and refuses an entry that would need it.
- **The kernel remembers calls that are always allowed**, and skips the filter for them (read). That holds for 64-bit and 32-bit calls, not for x32. Times were not measured: the lab is emulated.

### When to install it

| Who installs it | Result |
|---|---|
| Root | Works |
| Root without `CAP_SYS_ADMIN` | Error 13 |
| User 1000 | Error 13 |
| User 1000, after giving up new privileges | Works |

Docker does not ask to give up new privileges unless the person adds `--security-opt no-new-privileges`. plaster must not do it on its own: programs like `sudo` would stop working. So the filter goes on while plaster's child still has `CAP_SYS_ADMIN`.

After the filter, observed:

| Still works | Refused, error 1 |
|---|---|
| `chdir`, `close_range`, dropping a capability, changing group and user, `execve` | `unshare`, `sethostname`, `mount`, `pivot_root`, `umount2` |

**So the order is:** namespaces, mounts and the new root, the hostname, **then the filter**, then capabilities and user, then wait for `start`, then `execve`. `runc` does the same (read). If the setting does ask to give up new privileges, the filter can go on last, just before `execve`.

A setting without `execve` starts nothing. `runc` fails in the same way, with "operation not permitted".

## Where it still differs from `runc`

| Case | Example | `runc` | Matters? |
|---|---|---|---|
| Names newer than `libseccomp` 2.5.5, such as `mseal` | The rule is applied | The rule is skipped | No harm. It depends on the age of each table |
| Two conditions on the same argument in one entry | Both must hold | Either is enough | If the entry allows, the example is the stricter. **If it refuses, the less strict.** Docker sends none |
| x32 not listed, and a call number of `0x80000000` or `0xffffffff` | Killed | An error | No real call has such a number |

| Two entries whose conditions overlap: `socket` above 3 allowed, `socket` equal to 5 refused with error 7. Asked with 5 | **Allowed.** The first entry wins | Error 7 | **The example is the less strict.** Docker sends no entries that disagree |
| Default action "trace", and a call newer than all names | Error 38 | Trace | The example is the stricter. Docker's default is to refuse |
| `SCMP_CMP_MASKED_EQ` where `valueTwo` has bits that `value` lacks | Never holds | The extra bits are ignored, so it can hold | **If the entry refuses, the example is the less strict.** If it allows, the stricter. Docker sends none |
| An entry that says the same as the default, then one without conditions that allows the same call | Refused. The first wins | Allowed. It skips the first | The example is the stricter. With "allow" as the default and a refusal second, it would be the **less strict** (from reading, not run) |

The first three were seen with a setting made up for the trial. The last four were found by the reviewer, who read both filters back from the kernel for made-up settings. `trials.sh` does not repeat them. Where an entry with conditions and one without name the same call, the one without wins in both.

**plaster's own version has to choose:** copy `runc` in each of these, or refuse a setting whose entries disagree. Recommended: refuse, because then nothing depends on which entry wins. A question for the architect.

The run with the names cut down was made by hand, by taking 14 lines out of `numbers.blood` and the x32 number out of one more.

## A lesson for plaster's own version

**Every narrowing of a number must be checked, because Blood does not do it.** `to_u8` and its relatives keep the low bits and drop the rest. Nothing stops, and nothing is printed. That is unlike `+` and `-`, which stop the program when the result does not fit.

It happened here, and the reviewer found it. A jump of 256 or more inside one entry was cut to a few instructions, and landed past conditions that had not been looked at. An entry of 60 conditions then allowed an `unshare` that its first condition refuses. Observed in the kernel, before the fix. Docker's entries have one condition each, so its filter was right all the time, and no comparison with Docker's setting could show the fault.

Every other narrowing in the example was then looked at:

| Where | Why it is safe |
|---|---|
| The jump over a block, in `choose` | Used only when the length is at most 255. Else a long jump, which holds 32 bits |
| A jump inside an entry, in `land` | Now checked. Tests at 254, 255, 256 and 299 |
| The halves of an argument | Each half is cut out on purpose, with a mask or a shift |
| The numbers in the table | A test reads the whole table, and every number is below 2^30 |
| The argument's place and the error number | Reading the file refuses a number too large for its field. A test covers the place. Then the range is checked |
| The program's length, in `install` | `build` refuses more than 4,096, and the field holds 65,535 |

## What it means for the design

- **plaster can do this itself.** No C library is needed, which keeps [decision 4](../decisions/0004-kernel-calls-in-one-part-blood-first.md) whole. Nothing found here contradicts a design page.
- **[Decision 16](../decisions/0016-what-0-1-0-holds-and-what-it-says-it-does-not.md) left the filter out of 0.1.0 because it was large and unproven.** It is now proven on x86-64, and smaller than feared. Whether it moves is the owner's and the architect's choice.
- **The building part needs no kernel**, so it can be a part of its own with ordinary tests. In `plaster/kernel.blood` it is two calls, `prctl` and `seccomp`, and a way to get a list's address. Blood has none of its own, so the example borrows `memset`: see [the examples guide](../../examples/README.md#the-system-call-filter).
- **It needs its place in `create`.** The filter must go on before capabilities are dropped, which is the work of 0.0.5.
- **For watching,** it closes the way out of a file watch through new namespaces and mounts, for a container without `CAP_SYS_ADMIN`. See [the layers report](2027-01-watching-a-layered-root.md).
- **For issue #76, half an answer.** Building and installing from Blood works. What is left is the "ask" action, its flag, and passing the descriptor the kernel gives back to plaster's own process. The example refuses that action. It is not a cheap addition, because the passing is the hard part.

### What has to be kept up to date

- **The table of numbers**, when a new kernel adds calls and Docker's list names them. The script does it in one command. Linux 6.18 ends at 469 on x86-64, and Linux 6.19 at 470. Docker's list ends at 466.
- **What an old table does depends on the default.** Docker's default is to refuse: a call missing from the table is refused although Docker allows it, which can break an app and is not dangerous. **When the default is to allow and the list names what to refuse, a call missing from the table is let through** (from reading). plaster should log the names it skips, as `runc` does in its debug output.
- **The words in the setting**, if the OCI specification gets a new action, test or flag. The example refuses an unknown word or field, and so should plaster.

## What was not tried

- **ARM.** The table and the program are built for it, and one test covers it, but no ARM kernel has run it. What Docker sends on ARM was not recorded.
- A program on a kernel with x32. A real app under the filter for longer than a short command.
- The flags, and what "trace" and "log" do. Trap and kill were seen only as answers.
- Arguments beyond the second, in the kernel. All calls with unusual arguments: only six calls were asked about with more than zeros.
- Speed on a real machine.
- Installing from a program with several threads. plaster's child has one.
