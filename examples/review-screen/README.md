# review-screen

A terminal screen that lists what is waiting for an answer, with buttons to answer it.

How to run it and what the code teaches: [the examples guide](../README.md). What it was evidence for: [the report](../../docs/reports/2026-12-plastermon-from-blood.md).

## Checked

One row for each time this example was run against a version of Blood. Newest first. When a new Blood breaks it, the row says what broke and what the fix was.

| Date | Blood | Where | What was run | Result |
|---|---|---|---|---|
| 2027-01-02 | 0.0.30 | Linux x86-64, kernel 6.18 | `blood pkg lock`, `blood check`, `blood test` (2 passed), built program driven by `drive.py`. Not tried in a real terminal | Passed. Nothing but the lock file had to change. The `tui` package's own first-program text still does not compile as written. |
| 2026-12-31 | 0.0.28 | Linux x86-64, kernel 6.18 | `blood check`, `blood test` (2 passed), built program driven by `drive.py` | Passed. The `tui` package's own first-program text did not compile as written: `terminal` and `ui.tokens` had to be added to `deps` and the `grants` line removed. |
