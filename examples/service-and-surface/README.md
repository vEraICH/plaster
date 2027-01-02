# service-and-surface

Two programs, a stand-in for plaster and one for plastermon, that talk JSON-RPC over a local socket.

How to run it and what the code teaches: [the examples guide](../README.md). What it was evidence for: [the report](../../docs/reports/2026-12-plastermon-from-blood.md).

## Checked

One row for each time this example was run against a version of Blood. Newest first. When a new Blood breaks it, the row says what broke and what the fix was.

| Date | Blood | Where | What was run | Result |
|---|---|---|---|---|
| 2027-01-02 | 0.0.30 | Linux x86-64, kernel 6.18 | `blood pkg lock`, `blood check`, `blood test` (2 passed), both programs run against each other | Passed. Nothing but the lock file had to change. |
| 2026-12-31 | 0.0.28 | Linux x86-64, kernel 6.18 | `blood check`, `blood test` (2 passed), both programs run against each other | Passed. The first version was refused for a path that did not close its socket. |
