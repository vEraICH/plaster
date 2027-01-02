# rule-patterns

Pattern matching for rules: one rule that covers a folder, a kind of file, or a range of network addresses, so plaster asks less often. Pure code with no dependencies.

How to run it and what the code teaches: [the examples guide](../README.md). What it was evidence for: [the report](../../docs/reports/2026-12-rule-patterns.md).

## Checked

One row for each time this example was run against a version of Blood. Newest first. When a new Blood breaks it, the row says what broke and what the fix was.

| Date | Blood | Where | What was run | Result |
|---|---|---|---|---|
| 2027-01-02 | 0.0.30 | Linux x86-64, kernel 6.18 | `blood check`, `blood test` (5 passed), `blood run` | Passed. Nothing had to change. |
| 2026-12-31 | 0.0.28 | Linux x86-64, kernel 6.18 | `blood check`, `blood test` (5 passed), `blood run` | Passed. One refusal on the way: `std.Malformed` needs its `at` field. |
