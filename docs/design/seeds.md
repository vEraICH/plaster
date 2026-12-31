# Seeds: what a container could be

Status: living notes. Last updated 2026-12-31.

The open questions plaster grew from. An OCI runtime (the component Docker calls to create a container, such as runc) fixes only its interface: a config goes in, and create, start, kill and delete must work. What sits behind that interface is open. These four seeds are ideas for what could sit there.

All four are kept. Seeds 2, 3 and 4 became plaster's permission harness; seed 1 is parked.

## Seed 1: Forkable container

Freeze a running container and split it into two copies that continue separately, like a git branch for a live system.

- Reaction: no use case found yet. Code already has git, and a container feels like a static room.
- It would matter where the running state itself is valuable and slow to rebuild: a test environment that takes minutes to load, or an AI agent that wants to try two approaches from the same point.

## Seed 2: Self-watching container

Records every file and network address the app touched, then reports the minimum permissions it really needs.

- Reaction: resonates. Good for the wall (isolation).
- Position: the runtime wires the watching in before the app starts and leaves a small watcher process beside the container. The kernel does the observing.
- Framing: the watcher is built-in telemetry that serves two hats. The developer builds features and fixes bugs, and security is not their strength. The devops person monitors and keeps things running, and development is not their strength. The watcher answers both.
- If one hat has to come first, it is devops, because that leaves room to grow toward AI agents later.

## Seed 3: Declared permissions, like Blood

An image declares what it needs (as Blood code does with `needs { Fs, Net }`), and the runtime grants nothing else.

- Reaction: resonates. Good for the wall (isolation).
- Framing: the harness model, taken from how Claude's permission system works. The runtime is the harness and the app is what it supervises. The harness learns the app's behaviour, asks a human the first time something happens or when it sees a red flag, then writes a rule so it does not ask again. Modes range from manual (ask often) to auto (ask only on red flags). The same harness applies to AI agents later, which is the route to the AI-native angle.
- Open design points: an app cannot wait for an answer the way an agent can, so production needs a default for unknown behaviour; too many questions cause approval fatigue, so rules must generalise and low-risk actions must pass without asking.

## Seed 4: Dry-run container

Writes and network calls are simulated, so you see what a run would do without it doing anything.

- Reaction: helpful for CI, and indirectly supports seeds 2 and 3.

## How they connect

Seeds 2, 3 and 4 form one loop: run dry (4) to observe safely, watch (2) to learn what the app needs, declare (3) and enforce it. Seen through the harness model they stop being three features and become one thing: a permission harness for any process.

| Harness for an AI agent | Harness for a container |
|---|---|
| A tool call | A kernel call: open a file, connect out, start a program |
| Allow once | Let this one call through |
| Always allow | Write a rule |
| Manual mode | Ask about everything new |
| Auto mode | Ask only on red flags |
| Plan mode (look, don't touch) | Dry run |
| Skip all permissions | A plain container today |
