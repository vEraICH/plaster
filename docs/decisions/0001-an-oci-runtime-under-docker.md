# Decision 1: plaster is an OCI runtime that sits under Docker

31 December 2026. Decided by the owner with the architect.

## Decision

plaster is built as an OCI runtime: the component a container engine calls to create one container, where `runc` normally sits. People keep using the `docker` command and select plaster with `--runtime=plaster`.

## Why

- The owner works with the `docker` command every day and wants to keep it. A runtime plugs in underneath without changing anything above it.
- It is the smallest piece of the container stack that can be replaced on its own.
- The OCI runtime specification fixes only the interface: a config goes in, and create, start, kill and delete must work. What a container is behind that interface is left open, which is where plaster's ideas live.

## What was considered and not chosen

- **Replacing the engine** (the part that pulls images and manages networks and volumes). It is mostly HTTP and archive handling, a good fit for Blood, but it leaves little room for new ideas and is a large surface.
- **A new command-line tool** in place of `docker`. It gives up the owner's existing habits for no gain.
- **A virtual machine manager for macOS**, like Colima. That is a different project with almost no container work in it.

## What this changes

- plaster targets Linux only. On macOS it runs inside a Linux virtual machine.
- Image pulling, unpacking, networking and volumes are not plaster's job. The engine does them.

## What was not tried

Nothing has been built yet. Whether Blood can make the kernel calls an OCI runtime needs is the first thing to prove.
