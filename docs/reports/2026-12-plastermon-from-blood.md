# plastermon from Blood: the conversation and the screen

Report, 31 December 2026. By the architect. Status: what was read and what was run. Nothing here is decided. The options it opens are listed at the end for the owner.

## Question

[Decision 8](../decisions/0008-plaster-is-the-service-plastermon-is-the-surface.md) splits the product in two: plaster is the service, plastermon is where a person answers. [Decision 9](../decisions/0009-plastermon-lives-here-and-has-two-forms.md) gives plastermon two forms, a terminal program and a local web page. Three things had not been tried:

1. Can two Blood programs hold a conversation over a local socket, and can plaster know who it is talking to?
2. Can Blood draw a terminal screen with buttons, and can that screen be tested?
3. What else does Blood ship that plastermon or the rule file could use?

## Short answer

- **Yes to the conversation.** A stand-in for plaster and a stand-in for plastermon exchanged JSON-RPC messages over a Unix socket. It took Blood's own `jsonrpc` package and no C.
- **Yes to knowing who.** The socket file was created for its owner only, and the kernel told the service which user connected.
- **Yes to the screen.** A terminal screen with a list and buttons was built with Blood's `tui` package, tested in memory, and then driven through a pretend terminal with real key presses.
- **Blood ships more than expected.** A TOML package that keeps comments when it edits a file, a file watcher, a diff package, an MCP server core, and an HTTP server. Each one opens an option, listed under "Options this opens".

## What was run

Blood 0.0.28 on Linux x86-64. The examples are [`service-and-surface`](../../examples/service-and-surface/) and [`review-screen`](../../examples/review-screen/), explained in [`examples/README.md`](../../examples/README.md).

### The conversation

Two programs from one package. The service listens on `/tmp/plaster-example.sock` and holds two things waiting for an answer. The surface connects, asks for the list, shows each item, reads a key, and sends the answer back.

The surface, with `o` and `r` typed:

```
surface: 2 things are waiting for an answer
  web-api wants to connect to 203.0.113.40:443
  [a] always allow  [o] allow once  [r] refuse > allow once
  web-api wants to write under /app/cache
  [a] always allow  [o] allow once  [r] refuse > refuse
```

The service, at the same time:

```
service: waiting for a surface on /tmp/plaster-example.sock
service: a surface connected, run by user 0
service: item 1 -> allow once
service: item 2 -> refuse
```

Other checks:

- `blood check` passed, and 2 tests passed.
- The socket file's permissions were `srw-------`: its owner only.
- The service removed the socket file when it finished.
- With no service running, the surface printed "could not reach the service. Is it running?" and exited normally.
- Each program is about 490 KB.

Each message is one line of JSON ending in a newline. That is the same framing Blood's `mcp.stdio` package uses.

### The screen

One program. It shows the same two items, each with three buttons. Tab moves between buttons, Enter presses one, `q` quits.

- `blood check` passed, and 2 tests passed. The tests draw the screen into memory, press keys, and read the screen back as text. They need no terminal.
- The built program was then run inside a pretend terminal by a script, [`drive.py`](../../examples/review-screen/drive.py). The first screen showed both items and all six buttons. After Enter the screen showed "-> always allow". After Tab, Tab, Enter it showed "-> refuse". `q` ended the program with exit status 0.
- After the first screen (550 bytes), each change sent only what changed: 105 bytes, then 56.
- The program is about 970 KB and has no C files of its own.

### What the compiler refused

- **A forgotten socket.** The first version could leave a function early without closing its socket. Blood would not compile it. See "Some values must be used up" in the examples guide.
- **Two undeclared packages.** The first-program text in the `tui` package's own README does not compile on 0.0.28 as written: `terminal` and `ui.tokens` must be added to `deps`, and the `grants` line removed. `blood check` named both fixes.

## What it means for the design

- **The protocol idea holds.** The architecture's working idea, JSON-RPC over a local Unix socket, works with packages Blood already ships. The shared protocol package in decision 9 can be exactly what `protocol.blood` is here: the structs both sides use, so they cannot drift apart.
- **"Who may connect" has a simple first answer.** Owner-only socket file, plus the kernel's word on who connected. plaster can record the user who gave each answer, which matters for a rule that will be trusted later.
- **The terminal form of plastermon is cheap to start.** List, buttons, focus and key handling come with the package, and screens are testable in the cloud with no terminal. This supports the architect's earlier recommendation to build the terminal form first.
- **New questions can reach an open screen.** The `tui` run loop takes an inbox that another task can send messages to. That is the path for "plaster has a new question" while a person is looking at the screen. It was read, not run.
- **Linear sockets are a fit for plaster.** The same rule that caught the forgotten socket will catch a forgotten watcher handle or container handle.

## Options this opens

None of these is decided. Each was found by reading Blood's packages, and none was run.

| Blood package | What it does | Option it opens |
|---|---|---|
| `toml` | Reads and edits TOML and keeps the comments | The rule file could be TOML that people comment by hand and plaster still edits safely |
| `config` | Layers settings from files and the environment, and remembers where each value came from | Could carry decision 10: project rules and host rules merged, with each rule's origin known |
| `watch` | Tells a program when files change | plaster could pick up an edited rule file without a restart |
| `diff` | Compares text and writes patches | plastermon could show a proposed rule change as a diff before a person accepts it |
| `mcp` | The server side of the Model Context Protocol, built on `jsonrpc` | An AI agent could be a third surface, asking plaster what its container is allowed to do. This is the AI-native route in the manifesto |
| `http` | HTTP server with server-sent events | The local web page form of plastermon, with new questions pushed to the page |
| `ui` | Native desktop windows on macOS, Linux and Windows | A desktop form of plastermon, far later, if ever |

## What was not tried

- The screen and the socket together in one program. The two examples are separate.
- A question arriving while the screen is open (the inbox path).
- More than one surface connected at once, or a surface that disconnects mid-answer.
- A different user trying to connect to the socket. The permissions were read, not attacked.
- A message longer than one read, or many messages in a row.
- macOS, ARM Linux, and a real terminal with a person at it.
- Any of the packages in the options table.
- The local web page form.
