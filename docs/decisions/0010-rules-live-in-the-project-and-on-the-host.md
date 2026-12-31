# Decision 10: rules live in the project and on the host

31 December 2026. Decided by the owner. This settles another point left open in [decision 8](0008-plaster-is-the-service-plastermon-is-the-surface.md).

## Decision

A rule can be written in two places, and plaster reads both.

- **Project rules** live in the project's git repository, beside the code. They are reviewed in pull requests and travel with the project.
- **Host rules** live on the machine that runs the containers. They are where an operator's "always allow" or "refuse" lands when answered in plastermon on that machine.

## Why

- Project rules alone would lose an operator's answer. A production host usually has no copy of the project's repository, so there would be nowhere to write the rule, and plaster would raise the same thing again after the next deploy.
- Host rules alone would never be reviewed, and every machine would drift its own way.
- Together, an answer is never lost, and the reviewed copy stays the long-term truth.

## How the two fit together

These are the architect's proposals. They are not yet decided.

- **A refusal from either place wins.** When the two disagree, the safer reading applies.
- **plastermon marks a host rule that is not in the project** as "not yet in the project", and can print it in a form ready to paste into a pull request. That moves each one toward review without blocking the operator in the moment.

## What this changes

- The rule file format has to work in both places, and has to say which container a rule is for in a way that survives a new image and a new container ID.
- plastermon needs to know where the project's rule file is. On a developer's machine that is the project folder. How plaster learns it for a given container is not designed.

## Still open

- The rule file's format and name.
- How a container is matched to its project's rules.
- Whether project rules travel inside the image, as a label or a file, or only beside it.
