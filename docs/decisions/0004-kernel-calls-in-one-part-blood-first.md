# Decision 4: kernel calls live in one part, in Blood first

31 December 2026. Decided by the architect, in the [architecture](../design/architecture.md).

## Decision

- Every kernel and C function plaster calls is declared in one part of the code, `kernel`, as a Blood service. No other part declares C functions.
- Other parts ask for that service. Tests give them a fake.
- A kernel call is made from Blood unless there is a stated reason it cannot be. Where C is used, it is one small function per need, with a comment saying why.

## Why

- A Blood program has one thread when `main` starts, and a probe forked a child inside new namespaces from Blood. So the reason `runc` does this work in C does not apply here. See [the first report](../reports/2026-12-blood-first-contact.md).
- FFI and unsafe code are the riskiest code in the project. Keeping them in one place makes every such change easy to find and review.
- A fake `kernel` lets most of plaster be tested without root, and on a Mac.
- It is the manifesto's own idea turned inward: code states what it needs and gets nothing else.

## What this changes

- A pull request that adds a C function, or declares a C function outside `kernel`, is high risk and needs the architect's verdict.

## What was not tried

- Building `execve`'s argument list in Blood. If that cannot be done cleanly, that call stays in C.
- A fake `kernel` in practice. The pattern is taken from Blood's guides, not yet from our own code.
