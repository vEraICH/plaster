# container-in-blood

A whole container started and watched by a Blood program, with no C in the runtime: its own namespaces, its own root folder, a program started with arguments, and a report of the files it touched.

How to run it and what the code teaches: [the examples guide](../README.md). What it was evidence for: [the report](../../docs/reports/2026-12-container-in-blood.md).

## Checked

One row for each time this example was run against a version of Blood. Newest first. When a new Blood breaks it, the row says what broke and what the fix was.

| Date | Blood | Where | What was run | Result |
|---|---|---|---|---|
| 2026-12-31 | 0.0.28 | Linux x86-64, kernel 6.18, as root | `./prepare.sh`, `blood check`, `blood test` (2 passed), `blood run`, `./cleanup.sh` | Passed. Two refusals on the way: a borrowed `str` cannot be returned without `.clone()`, and a slice of a `str` is already a `str`, so `.to_owned()` is refused. |
