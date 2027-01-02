# ask-before-connect

A Blood supervisor the kernel asks before a child may connect to the network.

How to run it and what the code teaches: [the examples guide](../README.md). What it was evidence for: [the report](../../docs/reports/2026-12-watching-from-blood.md).

## Checked

One row for each time this example was run against a version of Blood. Newest first. When a new Blood breaks it, the row says what broke and what the fix was.

| Date | Blood | Where | What was run | Result |
|---|---|---|---|---|
| 2027-01-02 | 0.0.30 | The lab's virtual machine: x86-64, kernel 6.8, as root. Kernel 6.18, the row below's, was not used | `blood check`, `blood test` (2 passed), `blood run`, and the same program built with 0.0.28 | **Did not end.** Both answers were right: one address allowed, one refused. Then the program waited without end, and was stopped after 200 seconds. Built with 0.0.28 it does the same on this kernel, twice out of twice, so it is not Blood's upgrade. Its child had ended and the program still waited for a question. Not fixed here. See [the report](../../docs/reports/2027-01-blood-0-0-30.md#one-example-does-not-end-on-an-older-kernel). |
| 2026-12-31 | 0.0.28 | Linux x86-64, kernel 6.18, as root | `blood check`, `blood test` (2 passed), `blood run` | Passed. First trial. |
