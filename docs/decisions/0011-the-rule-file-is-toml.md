# Decision 11: the rule file is TOML, and plastermon only adds or deletes

31 December 2026. Decided by the owner, on the architect's proposal. This settles the format left open in [decision 10](0010-rules-live-in-the-project-and-on-the-host.md). The evidence is the [rule file report](../reports/2026-12-rules-in-toml.md).

## Decision

1. **The rule file is TOML.**
2. **Rules are a list of `[[rule]]` items**, read top to bottom.
3. **plastermon only adds a rule at the end or deletes a whole rule.** It never rewrites, reorders or tidies a file a person wrote.
4. **A rule file plaster cannot read stops the container from starting.** plaster says which line is wrong.

A file in this shape:

```toml
# Reviewed by the team.

[[rule]]
container = "web-api"
action = "connect"
target = "203.0.113.40:443"   # the payment provider
verdict = "allow"
```

The four keys shown are the ones the research example used. The exact keys are not part of this decision.

## Why

- **Two writers share the file**: a person, and plastermon. In the trial, Blood's own `toml` package edited a file and kept every comment on the lines it did not touch.
- **A security file should not guess.** In TOML, text is always in quotes and spaces at the start of a line mean nothing.
- **A list needs no names.** Nobody has to invent a name for each rule, and the file reads like a firewall table.
- **Add or delete only keeps diffs small.** A rule plastermon adds is a few new lines at the end, which is what a reviewer wants in a pull request, and it is how a host rule is offered to the project.
- **A half-understood rule file is worse than none.** If plaster skipped a rule it could not read, a refusal could silently disappear.

## What was not chosen

- **YAML.** Familiar from Docker Compose, but indentation carries meaning, bare values are guessed, and Blood has no package for it that was tried.
- **Named sections**, such as `[rule.payments]`. Blood's package can add these directly, which a list needs three extra lines for. The owner chose the list for readability.
- **plastermon editing freely.** It would let plastermon tidy files, at the cost of a person's layout and larger diffs.
- **Starting without rules when the file is broken**, or a per-container setting for it.

## What this changes

- Point 4 is separate from [decision 7](0007-no-rule-and-nobody-to-ask.md). Decision 7 covers an action no rule mentions. This covers a file that cannot be read at all.
- Reading the rule file is the same code in plaster and plastermon, so it belongs in the shared package from [decision 9](0009-plastermon-lives-here-and-has-two-forms.md).
- Changing a rule in place is done by a person in an editor, or in plastermon as a delete followed by an add.

## Still open

- The rule file's name, and the exact keys of a rule.
- Patterns in a target, such as any port on an address or anything under a folder. The trial matched exact text only.
- Two writers at the same moment.
- How a container is matched to its project's rules, and whether project rules travel inside the image. Both are carried over from decision 10.
