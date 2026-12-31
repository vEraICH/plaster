# watch-cost

Two C programs that measure what being watched costs an app. They use no Blood, so a Blood upgrade cannot break them.

How to run them: [the examples guide](../README.md). What they were evidence for: [the report](../../docs/reports/2026-12-watching-from-blood.md).

## Checked

| Date | Compiler | Where | What was run | Result |
|---|---|---|---|---|
| 2026-12-31 | clang 18 | Linux x86-64, kernel 6.18, as root | `./connect_cost 20000`, `./open_cost 20000`, `./open_cost 20000 report`, 3 runs each | Ran. The numbers are in the report. |
