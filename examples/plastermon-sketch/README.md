# plastermon-sketch

A first sketch of plastermon: a terminal screen that shows what a stand-in for plaster is really holding, takes answers, shows a new question when it arrives, and writes an "always allow" answer into a rule file.

How to run it and what the code teaches: [the examples guide](../README.md). What it was evidence for: [the report](../../docs/reports/2026-12-plastermon-sketch.md).

## Checked

One row for each time this example was run against a version of Blood. Newest first. When a new Blood breaks it, the row says what broke and what the fix was.

| Date | Blood | Where | What was run | Result |
|---|---|---|---|---|
| 2027-01-02 | 0.0.30 | Linux x86-64, kernel 6.18 | `blood pkg lock`, `blood check`, `blood test` (3 passed), both programs built and run together by `drive.py` | Passed. Nothing but the lock file had to change. |
| 2026-12-31 | 0.0.28 | Linux x86-64, kernel 6.18 | Same commands, after the example was changed so the service pushes a notice ([decision 12](../../docs/decisions/0012-plaster-pushes-and-plaster-writes.md)) | Passed. Two refusals on the way: a channel is linear, so it cannot be a field of the request handler, and it must be released before any line that can leave the function early. |
| 2026-12-31 | 0.0.28 | Linux x86-64, kernel 6.18 | `blood check`, `blood test` (3 passed), both programs built and run together by `drive.py` | Passed. The only refusal was `@derive(Clone)` on a plain struct: Blood gives those a `clone` already. |
