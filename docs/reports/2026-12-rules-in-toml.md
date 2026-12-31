# A rule file in TOML

Report, 31 December 2026. By the architect. Status: what was read and what was run. The owner accepted the proposal at the end the same day, as [decision 11](../decisions/0011-the-rule-file-is-toml.md).

## Question

[Decision 10](../decisions/0010-rules-live-in-the-project-and-on-the-host.md) says rules live in the project's git repository and on the host. That means two writers: a person, who edits the file by hand and reviews it in a pull request, and plastermon, which adds a rule when someone answers "always allow". Can one file serve both? The [plastermon report](2026-12-plastermon-from-blood.md) found that Blood ships a TOML package that claims to keep comments when it edits. This report tests that claim.

## Short answer

- **Yes, comments survive.** A Blood program changed a value, added a key, added a whole rule and deleted a rule. Every comment on an untouched line was kept exactly.
- **One gap.** The package would not append a new item to a list of rules. The way round is three lines: add the `[[rule]]` header as text, then let the package write the values.
- **The file cannot be broken through a value.** A file name crafted to smuggle in an extra `verdict = "allow"` line was stored as plain text, and the rule stayed a refusal.
- **A broken file is refused with its line number**, which is what a person fixing it needs.

## What TOML is

A text format for settings, in the same family as YAML. `key = value` is one setting, `[[rule]]` starts one more item in a list called `rule`, and `#` starts a comment. Unlike YAML, spaces at the start of a line mean nothing and text is always in quotes, so the format never guesses what a value is.

## What was run

Blood 0.0.28 on Linux x86-64. The example is [`examples/rules-in-toml`](../../examples/rules-in-toml/).

The file it starts from:

```toml
# Rules for the web-api container.
# Reviewed by the team. Edit by hand, or let plastermon add to it.

[[rule]]
container = "web-api"
action = "connect"
target = "203.0.113.40:443"   # the payment provider
verdict = "allow"

[[rule]]
container = "web-api"
action = "open"
target = "/etc/shadow"        # never, whatever the app says
verdict = "refuse"
```

The program reads it and asks three questions:

```
read 2 rules
connect to 203.0.113.40:443 -> allow
open /etc/shadow            -> refuse
connect to 198.51.100.7:53  -> no rule, so ask
```

Then it adds a rule, as an "always allow" answer would. The file afterwards is the same text, comments included, with this at the end:

```toml
[[rule]]
container = "web-api"
action = "connect"
target = "198.51.100.7:53"
verdict = "allow"
```

Asked again, the third question now answers `allow`.

`blood check` passed and 4 tests passed:

- A refusal wins over an allow for the same thing, and no rule means ask.
- Adding a rule keeps every comment.
- A target with a quote and a line break in it cannot break the file.
- A broken file is refused, with the line.

A first trial, not kept as an example, tried five edits on the same file. Four worked: change a value in place, add a key to an existing rule, add a named section, delete a rule. One was refused: adding a third rule by writing to `rule[2]`.

The program is about 650 KB and the `toml` package needs no access to anything: no files, no network, no C.

## What it means for the design

- **One file can serve both writers.** A person's comments are safe from plastermon.
- **A rule added by plastermon is a small, clean diff**: five new lines at the end of the file. That is what a reviewer wants to see in a pull request, and it is the bridge between decision 10's two places: a host rule can be offered to the project as exactly those lines.
- **Deciding stays pure.** `decide` takes rules and a question and returns allow, refuse or ask. It touches nothing, so it is tested with no file and no kernel. This is the shape the manifesto asks for.
- **Reading the file is the same code in plaster and plastermon**, so it belongs in the shared package from [decision 9](../decisions/0009-plastermon-lives-here-and-has-two-forms.md).

## Proposal for the owner

Each was the architect's suggestion. The owner accepted all four: see [decision 11](../decisions/0011-the-rule-file-is-toml.md).

1. **The rule file is TOML.**
2. **Rules are a list of `[[rule]]` items**, not named sections. A list reads top to bottom like a firewall table and nobody has to invent a name for each rule.
3. **plastermon only ever adds to the end or deletes a whole rule.** It never rewrites or reorders a file a person wrote.
4. **A file plaster cannot read stops the container from starting**, with the line number. A security file that is half understood is worse than none.

## What was not tried

- A real file on disk. The example edits text held in the program.
- Two writers at the same moment, such as a person saving while plastermon adds.
- A large file. Each added rule reads the whole file several times, which is fine for hundreds of rules and untested for thousands.
- Patterns in a target, such as "any port on this address" or "anything under /app/cache". The example matches exact text only, and real rules will need patterns.
- The package's formatter, its `config` layering for project and host files, and the `watch` package for picking up a changed file.
- How a container is matched to its project's file.
