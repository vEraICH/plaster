# ask-before-open

A Blood supervisor the kernel asks before a child may open a file.

How to run it and what the code teaches: [the examples guide](../README.md). What it was evidence for: [the report](../../docs/reports/2026-12-watching-from-blood.md).

## Checked

One row for each time this example was run against a version of Blood. Newest first. When a new Blood breaks it, the row says what broke and what the fix was.

| Date | Blood | Where | What was run | Result |
|---|---|---|---|---|
| 2027-01-02 | 0.0.30 | The lab's virtual machine: x86-64, kernel 6.8, as root | `blood check`, `blood test` (1 passed), `blood run` | Passed. Nothing had to change. |
| 2026-12-31 | 0.0.28 | Linux x86-64, kernel 6.18, as root | `blood check`, `blood test` (1 passed), `blood run` | Passed. First trial. |
