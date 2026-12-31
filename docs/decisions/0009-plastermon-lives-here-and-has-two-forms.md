# Decision 9: plastermon lives in this repository and has two forms

31 December 2026. Decided by the owner. This settles two points left open in [decision 8](0008-plaster-is-the-service-plastermon-is-the-surface.md).

## Decision

- **plastermon lives in the plaster repository**, at least for now. It can move to its own repository once plaster is adopted and separating them makes more sense.
- **plastermon has two forms: a terminal program and a local web page.** They serve different uses, and both are wanted.

## Why

- plaster and plastermon share one protocol, and both will change often at this stage. In one repository a change to the protocol and to both sides lands in one pull request.
- One repository means one set of issues, rules and docs for a small project.
- The two forms suit different moments. The terminal program is there wherever the containers are, including over a remote login, and is quick for answering. The web page has room to show a report, and the difference between two runs, the way a person wants to read them.

## What this changes

- The repository becomes a Blood workspace with more than one package: plaster, plastermon, and a small shared package holding the protocol's types so the two sides cannot drift apart. The skeleton task is updated to start as a workspace, so nothing has to move later.
- Both forms of plastermon are clients of the same protocol. Neither gets a private way into plaster.
- The web page is served by plastermon, on the same machine only. plaster itself still serves nothing but its local socket.

## The architect's recommendation on order

Build the terminal program first. It is the smaller of the two, it proves the protocol, and it works over a remote login from day one. The web page follows on the same protocol.

## What was not tried

- Blood's terminal UI package, its HTTP server, and whether its UI package can produce a web page. All three are listed in Blood's repository and none has been used here.
