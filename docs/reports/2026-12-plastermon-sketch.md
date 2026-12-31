# A first plastermon sketch

Report, 31 December 2026. By the architect. Status: what was run. The two questions at the end were decided the same day as [decision 12](../decisions/0012-plaster-pushes-and-plaster-writes.md), and the example was then changed to push. See [Update: push](#update-push).

## Question

Earlier reports tried plastermon's pieces one at a time: [a conversation over a socket and a terminal screen](2026-12-plastermon-from-blood.md), and [a rule file in TOML](2026-12-rules-in-toml.md). Three things were left untried:

1. Do the screen and the socket work together in one program?
2. Can a new question reach a screen that is already open?
3. Can an answer be written into a real rule file on disk?

## Short answer

Yes to all three, in one example. A person at the screen saw two waiting items that came from the service, answered one, saw a third appear without pressing anything, and answered another. The service received both answers, and the "always allow" answer was in a rule file on disk.

One honest limit: the monitor learns about new items by asking the service three times a second. The service does not yet push them.

## How it is built

```mermaid
flowchart LR
    P[Person] -- keys --> S[Screen]
    S -- answers --> T[Background task]
    T -- new items, then a wake --> S
    T <-- JSON-RPC over a Unix socket --> V[Service: stand-in for plaster]
    T -- always allow --> R[(Rule file, TOML)]
```

- **The screen** draws and takes key presses. It never touches the socket.
- **The background task** owns the socket. It carries answers to the service, asks what is waiting, and wakes the screen when something new has arrived.
- **Channels** connect the two. They share no data.

## What was run

Blood 0.0.28 on Linux x86-64. The example is [`examples/plastermon-sketch`](../../examples/plastermon-sketch/).

`blood check` passed and 3 tests passed. Then a script, `drive.py`, started the service, ran the monitor inside a pretend terminal, and pressed keys. These are the words that reached the screen at each step.

1. **The screen opens.** Both of the service's items appear, each with its three buttons: `web-api: connect 203.0.113.40:443` and `web-api: open /app/cache/index`.
2. **Enter on the first button.** The screen shows `-> always allow`.
3. **Nothing is pressed for three seconds.** A third item appears: `web-api: connect 198.51.100.7:53`, with its buttons.
4. **Tab, Tab, Enter.** The screen shows `-> refuse`.
5. **`q`.** The monitor exits with status 0.

The service then printed what it had received:

```
service: item 1 -> always allow
service: item 2 -> refuse
```

And the rule file on disk held:

```toml
# Rules added by the plastermon sketch.

[[rule]]
container = "web-api"
action = "connect"
target = "203.0.113.40:443"
verdict = "allow"
```

With no service running, the monitor opened, showed "lost the connection to plaster", and quit normally on `q`.

The monitor is about 1.7 MB and the service about 490 KB.

## What it means for the design

- **plastermon's terminal form is within reach.** Every piece it needs has now run together: socket, protocol, screen, live updates, rule file.
- **"One task owns the socket" should be the rule for plastermon.** It keeps the screen responsive whatever the service does, and it gave a clean "lost the connection" state for free.
- **Blood's scopes fit this well.** The background task cannot outlive the screen, and closing a channel is all it takes to stop it.
- **The shared package is real now.** `protocol.blood` holds the message shapes, the framing and the rule-adding function, used by both programs. That is the shared protocol package from [decision 9](../decisions/0009-plastermon-lives-here-and-has-two-forms.md) in miniature.
- **Who writes the rule file is still a question.** Here the monitor wrote it, as [decision 11](../decisions/0011-the-rule-file-is-toml.md) words it. In the real product, host rules belong to plaster, which must read them anyway and may run as a different user from the person at the screen. The architect's suggestion: plastermon asks, plaster writes. It is listed below as open.

## Open, for the owner

Each has the architect's suggestion.

1. **Push or ask?** The sketch asks three times a second. Suggestion: plaster pushes a short "something is new" notice down the same socket, and the monitor then asks for the list. Asking alone wastes work on an idle host and adds up to a third of a second of delay.
2. **Who writes a host rule to disk: plastermon or plaster?** Suggestion: plaster writes, on plastermon's request, so one program owns the file and file permissions stay simple.

## Update: push

Later on 31 December 2026, after decision 12, the example was changed so that nothing runs on a timer.

- **The service speaks first.** A timer in the stand-in adds the third item and sends `pending.changed`, a JSON-RPC notification, which is a message with no id that expects no reply.
- **The monitor has two background tasks.** A reader waits on the socket and passes on every line. A carrier waits on one queue that receives both the screen's answers and the reader's lines. A reply is handled the same way as a pushed notice: as a line that arrives when it arrives.
- **The same run gave the same result.** The third item appeared on the open screen with nothing pressed, both answers reached the service, and the rule was on disk. 3 tests passed. With no service, the screen still shows "lost the connection to plaster".

The diagram and the "asks three times a second" limit above describe the first version. The example in the repository is the push version.

Still true after the change: the sketch's monitor writes the rule file itself. Decision 12 gives that job to plaster, and the stand-in service has no rule file yet.

One thing to watch: the stand-in's timer and its request loop both write to the same socket. Each message is one small write, which was enough here. Real plaster needs one writer per socket, as the monitor already has.

## What was not tried

- The service pushing a notice. The monitor asks on a timer.
- More than one monitor at once, and a monitor that reconnects after losing the service.
- A long list that needs scrolling, and a terminal smaller than the content.
- Deleting or reviewing rules from the screen. The sketch only adds.
- Two writers to the rule file at the same moment.
- A real person at a real terminal, macOS, and ARM Linux.
- A service that takes a long time to reply.
