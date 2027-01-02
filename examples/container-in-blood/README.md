# container-in-blood

A whole container started and watched by a Blood program, with no C in the runtime: its own namespaces, its own root folder, a program started with arguments, and a report of the files it touched.

How to run it and what the code teaches: [the examples guide](../README.md). What it was evidence for: [the report](../../docs/reports/2026-12-container-in-blood.md).

## Checked

One row for each time this example was run against a version of Blood. Newest first. When a new Blood breaks it, the row says what broke and what the fix was.

| Date | Blood | Where | What was run | Result |
|---|---|---|---|---|
| 2027-01-02 | 0.0.30 | Linux ARM (`aarch64`), as root. The kernel version was not printed | `./prepare.sh`, `blood run`, `./cleanup.sh` | Passed. Wait status 0, `/bin/inside` run and `/etc/motd` opened were seen, and the host's `/etc/shadow` was not there. See [the ARM report](../../docs/reports/2027-01-plaster-on-arm.md#the-third-run-blood-0030). |
| 2027-01-02 | 0.0.30 | The lab's virtual machine: x86-64, kernel 6.8, as root. Not run on ARM: no such machine here | `./prepare.sh`, `blood check`, `blood test` (3 passed), `blood run`, `./cleanup.sh` | Passed. Nothing had to change. |
| 2027-01-02 | 0.0.28 | Linux ARM (`aarch64`), kernel 6.8, as root | `./prepare.sh`, `blood run`, `./cleanup.sh` | Passed. The number of `pivot_root` is now chosen by processor (pull request #134). See [the ARM report](../../docs/reports/2027-01-plaster-on-arm.md). |
| 2027-01-01 | 0.0.28 | The lab's virtual machine: x86-64, kernel 6.8, as root | `./prepare.sh`, `blood test` (3 passed), `blood run`, `./cleanup.sh` | Passed, with the number of `pivot_root` now chosen by processor. |
| 2027-01-01 | 0.0.28 | Linux ARM (`aarch64`), kernel 6.8, as root | `./prepare.sh`, `blood run`, `./cleanup.sh` | **Failed, as expected.** It printed "the app ended with wait status 32256" and nothing from inside. The example calls `pivot_root` by its x86-64 number. The fix is to choose the number by processor. It has not been run on ARM yet. See [the ARM report](../../docs/reports/2027-01-plaster-on-arm.md). |
| 2026-12-31 | 0.0.28 | Linux x86-64, kernel 6.18, as root | `./prepare.sh`, `blood check`, `blood test` (2 passed), `blood run`, `./cleanup.sh` | Passed. Two refusals on the way: a borrowed `str` cannot be returned without `.clone()`, and a slice of a `str` is already a `str`, so `.to_owned()` is refused. |
