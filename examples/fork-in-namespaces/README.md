# fork-in-namespaces

Starts a child process that is process 1 in its own namespace, with its own hostname.

How to run it and what the code teaches: [the examples guide](../README.md). What it was evidence for: [the report](../../docs/reports/2026-12-blood-first-contact.md).

## Checked

One row for each time this example was run against a version of Blood. Newest first. When a new Blood breaks it, the row says what broke and what the fix was.

| Date | Blood | Where | What was run | Result |
|---|---|---|---|---|
| 2027-01-02 | 0.0.30 | The lab's virtual machine: x86-64, kernel 6.8, as root | `blood check`, `blood run`. It has no tests | Passed. Nothing had to change. |
| 2026-12-31 | 0.0.28 | Linux x86-64, kernel 6.18, as root | `blood check`, `blood run` | Passed. Blood refused a plain `str` passed to C, so the exec call is in `shim.c`. |
