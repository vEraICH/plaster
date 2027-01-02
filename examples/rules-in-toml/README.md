# rules-in-toml

Reads a rule file written in TOML, decides from it, and adds a rule to it without losing the comments a person wrote.

How to run it and what the code teaches: [the examples guide](../README.md). What it was evidence for: [the report](../../docs/reports/2026-12-rules-in-toml.md).

## Checked

One row for each time this example was run against a version of Blood. Newest first. When a new Blood breaks it, the row says what broke and what the fix was.

| Date | Blood | Where | What was run | Result |
|---|---|---|---|---|
| 2027-01-02 | 0.0.30 | Linux x86-64, kernel 6.18 | `blood pkg lock`, `blood check`, `blood test` (4 passed), `blood run` | Passed. Nothing but the lock file had to change. |
| 2026-12-31 | 0.0.28 | Linux x86-64, kernel 6.18 | `blood check`, `blood test` (4 passed), `blood run` | Passed. The `toml` package refused to append a new `[[rule]]` by index, so the example adds the header as text and lets the package write the values. |
