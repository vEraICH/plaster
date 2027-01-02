# Examples

Small programs written while researching plaster. They are experiments, not part of plaster, and they are kept here for two reasons: they are the evidence behind the reports in [`docs/reports/`](../docs/reports/), and they are a short way to learn the Blood that plaster will be written in.

Each example has its own `README.md` with a **Checked** table: the date it was run, the Blood version, the machine, and the result. Blood is pre-alpha and will break things, so that table is the record to read when upgrading. See [When Blood is upgraded](#when-blood-is-upgraded).

| Example | What it does |
|---|---|
| [`kernel-probe`](kernel-probe/) | Calls libc and a small C file, and asks the kernel whether it will create each kind of namespace |
| [`fork-in-namespaces`](fork-in-namespaces/) | Starts a child process that is process 1 in its own namespace, with its own hostname |
| [`ask-before-connect`](ask-before-connect/) | A Blood supervisor the kernel asks before a child may connect to the network. It allows one address and refuses another |
| [`ask-before-open`](ask-before-open/) | A Blood supervisor the kernel asks before a child may open a file. It allows one file and refuses another |
| [`watch-cost`](watch-cost/) | Two C programs that measure what being watched costs an app |
| [`report-through-opentelemetry`](report-through-opentelemetry/) | Sends a log record and a trace span in the OpenTelemetry standard to a receiver on the same machine |
| [`service-and-surface`](service-and-surface/) | Two programs, a stand-in for plaster and one for plastermon, that talk JSON-RPC over a local socket |
| [`review-screen`](review-screen/) | A terminal screen that lists what is waiting for an answer, with buttons to answer it |
| [`rules-in-toml`](rules-in-toml/) | Reads a rule file in TOML, decides from it, and adds a rule while keeping a person's comments |
| [`plastermon-sketch`](plastermon-sketch/) | The earlier pieces joined: a terminal screen fed by a service over a socket, with new questions arriving while it is open |
| [`rule-patterns`](rule-patterns/) | Matches a rule against folders, kinds of file and ranges of network addresses, and counts how many questions patterns save |
| [`container-in-blood`](container-in-blood/) | A whole container from Blood with no C: namespaces, its own root folder, a program started with arguments, and a report of the files it touched |
| [`docker-recorder`](docker-recorder/) | A shell script that Docker calls instead of `runc`. It writes down every call and passes it on |
| [`watch-layers`](watch-layers/) | Sets several file watches on one container whose root folder is stacked from layers, by hand and by Docker, and compares what each one is told |
| [`watcher-left-behind`](watcher-left-behind/) | A script that Docker calls instead of `runc`. It leaves a process behind, as plaster will leave its watcher, and shows what becomes of it |
| [`system-call-filter`](system-call-filter/) | Turns Docker's list of allowed system calls into a kernel filter, and shows an allowed call working and a refused one failing |
| [`ask-systemd`](ask-systemd/) | Asks systemd for a cgroup with limits, puts a waiting process in it, and only then lets the program start |
| [`device-filter`](device-filter/) | Turns Docker's list of allowed devices into a small program for the kernel, attaches it to a cgroup, and shows one device allowed and one refused |
| [`lose-and-find-again`](lose-and-find-again/) | A service that is killed and comes back, and two monitors at once that say when they are not live and find it again |
| [`network-filter`](network-filter/) | Puts a filter on a child so that the kernel asks before it connects to the network. The same as `ask-before-connect`, with no C file |
| [`paint-in-line`](paint-in-line/) | A terminal program that prints lines into the normal flow and keeps a small live area below them, as Claude Code does |

The first two belong to [the first report](../docs/reports/2026-12-blood-first-contact.md), the next three to [the watching report](../docs/reports/2026-12-watching-from-blood.md), the next to [the OpenTelemetry report](../docs/reports/2026-12-opentelemetry-from-blood.md), the next two to [the plastermon report](../docs/reports/2026-12-plastermon-from-blood.md), the next to [the rule file report](../docs/reports/2026-12-rules-in-toml.md), the next to [the plastermon sketch report](../docs/reports/2026-12-plastermon-sketch.md), the next to [the rule patterns report](../docs/reports/2026-12-rule-patterns.md), the next to [the container report](../docs/reports/2026-12-container-in-blood.md), the next to [the Docker report](../docs/reports/2027-01-what-docker-sends.md), the next to [the layers report](../docs/reports/2027-01-watching-a-layered-root.md), the next to [the watcher report](../docs/reports/2027-01-a-watcher-under-docker.md), the next to [the system call filter report](../docs/reports/2027-01-a-system-call-filter-from-blood.md), the next to [the report on systemd](../docs/reports/2027-01-a-cgroup-from-systemd.md), the next to [the device filter report](../docs/reports/2027-01-a-device-filter-from-blood.md), the next to [the report on losing plaster](../docs/reports/2027-01-when-plastermon-loses-plaster.md), the next to [the network filter report](../docs/reports/2027-01-a-network-filter-from-blood.md), and the last to [the report on painting in line](../docs/reports/2027-01-painting-in-line.md).

## Running them

They need Linux, because namespaces are a Linux kernel feature, and they need root. On a Mac, run them inside a Linux virtual machine.

```sh
# Install Blood once. Name the version the example's Checked table gives.
# (Asking for "latest" can also fail behind a proxy.)
curl -fsSLO https://github.com/anomalyco/blood/raw/HEAD/tools/install/install.sh
sh install.sh --version 0.0.30   # replace with the version in the Checked table
export PATH="$HOME/.blood/bin:$PATH"

cd examples/kernel-probe
blood check     # types and ownership, no program is run
blood test      # the test at the bottom of main.blood
blood run       # build and run
```

`docker-recorder`, `watch-layers` and `watcher-left-behind` change the machine, and must be run on one you can throw away: see [the first one's README](docker-recorder/README.md), [the second one's](watch-layers/README.md) and [the third one's](watcher-left-behind/README.md). None of the others does. `system-call-filter` changes only its own child, but run it there too: see [its README](system-call-filter/README.md). `device-filter` changes only a cgroup of its own, and its trials much more, so run it there as well: see [its README](device-filter/README.md#running-it). `network-filter` changes only its own child, but its trials change a setting of the machine, so run it there too: see [its README](network-filter/README.md#running-it). `ask-systemd` changes what systemd runs, and needs such a machine with systemd in it: see [its README](ask-systemd/README.md#running-it). Namespaces created by a process disappear when it exits, and the hostname is changed only inside the child's own namespace. `ask-before-open` and `open_cost` mount a small temporary file system under `/tmp` and remove it before they exit.

The two programs in `watch-cost` are C, so they are built with the C compiler:

```sh
cd examples/watch-cost
cc -O2 -o connect_cost connect_cost.c && ./connect_cost 20000
cc -O2 -o open_cost open_cost.c && ./open_cost 20000 && ./open_cost 20000 report
```

## Reading the code

Each example is three files.

| File | Holds |
|---|---|
| `package.blood` | The package's name, the function to start at, the compiler version, and the C functions it is allowed to call |
| `main.blood` | The program |
| `shim.c` | A few lines of C, compiled into the program |

Start with `kernel-probe/main.blood`. The ideas below appear in it from top to bottom.

### A package must list the C functions it calls

```blood
ffi: Ffi {
    symbols: ["getpid", "unshare", "probe_*"]
    common: Link { c_sources: ["shim.c"] }
}
```

If the code calls a C function that is not in `symbols`, the build refuses it: `blood build` and `blood run` stop and name the function. `blood check` alone does not catch it, so build before saying a change works. One glance at `package.blood` still shows everything a program can reach outside Blood.

### C functions are declared as a service

```blood
extern service Kernel {
    fn getpid() -> i32 = "getpid"
    fn unshare(flags: i32) -> i32 fails { std.os.Errno } = "unshare"
}
```

The text after `=` is the C function's name. The name before it is what Blood code calls: `Kernel.getpid()`.

### A function says what it needs and how it can fail

```blood
fn try_unshare(flags: i32) -> str needs { Kernel } { ... }
pub fn main() needs { std.sys.Stdio } fails { std.sys.IoError } { ... }
```

- `needs { Kernel }` means the function uses the `Kernel` service. It cannot be called from code that does not have it.
- `fails { std.sys.IoError }` lists the errors the function can pass up to its caller.

A function with neither is pure: it cannot touch the outside world or fail. This is the idea plaster wants to apply to containers.

### `provide` hands a service to the code inside it

```blood
provide { Kernel } {
    ... Kernel.getpid() ...
}
```

Only a starting point, such as `main` or a test, provides the real thing. A test can provide a fake instead, which is how plaster will test its logic without touching the kernel.

### Errors are handled with `?` and `catch`

```blood
try { let _ = Kernel.unshare(flags)?; "allowed" } catch { e => "refused (${e.name()})" }
```

- `?` after a call means: if it failed, stop here and pass the failure on.
- `try { ... } catch { e => ... }` handles the failure instead. The whole expression has a value: `"allowed"` or the refusal text.
- `let _ =` throws away a result that is not needed.

Blood will not compile a call that can fail unless the failure is handled or passed on.

### Text interpolation uses `$`

```blood
"pid ${Kernel.getpid()}\n"
```

`${...}` puts a value into the text. To write a real `$`, double it: `$$`. That is why `fork-in-namespaces` writes `$$$$` to hand the shell its `$$`.

### Values do not change

```blood
let status: i32 = 0
let _ = Kernel.waitpid(pid, mut status, 0)?
```

A `let` value cannot be reassigned. Writing `mut status` at the call lends it to the function so the function can fill it in. For a C function, that passes a pointer.

### Blood protects the boundary with C

```blood
fn exec_sh(script: std.ffi.CStr) -> i32 = "probe_exec_sh"
Kernel.exec_sh(c"echo inside ...")
```

Blood's own `str` is not a C string, and the compiler refuses to pass one to C. `std.ffi.CStr` is the C kind, and `c"..."` writes one directly.

The OpenTelemetry example needs no root and no Linux-only feature. It needs two terminals:

```sh
cd examples/report-through-opentelemetry
python3 receiver.py 2      # first terminal: a stand-in collector that prints what arrives
blood run                  # second terminal
```

The first `blood run` downloads Blood's own packages named in `package.lock`.

## More, from the watching examples

Read `ask-before-connect/main.blood` next. It and `ask-before-open` add five ideas.

### A struct can be laid out exactly as C expects

```blood
@repr(C) @derive(Copy)
struct Answer {
    id: u64
    val: i64
    error: i32
    flags: u32
}
```

`@repr(C)` fixes the order and size of the fields to match a C struct, here one the Linux kernel defines. Passing it as `mut q: Question` gives C a pointer it can write through. Passing it plainly gives C a pointer it may only read.

### One C function can be declared more than once

```blood
fn next_question(fd: i32, request: u64, ...mut q: Question) -> i32 fails { std.os.Errno } = "ioctl"
fn send_answer(fd: i32, request: u64, ...a: Answer) -> i32 fails { std.os.Errno } = "ioctl"
```

Both lines call C's `ioctl`, which takes different arguments depending on the request. Each Blood name gives one use its own exact types. The `...` marks where C's variable arguments begin.

### Waiting for two things at once

```blood
let on: [Watched; 2] = [
    Watched { fd: fd, wanted: READABLE, happened: 0 },
    Watched { fd: child_end, wanted: READABLE, happened: 0 },
]
let _ = Kernel.poll(mut on, FOR_EVER) catch { ... }
```

Receiving a question puts the supervisor to sleep until there is one. If the child ends first, some kernels never wake it. So the supervisor does not receive yet. It asks C's `poll` to wait for whichever comes first: a question, or the child's end. `child_end` is a descriptor that stands for the child, from the kernel call `pidfd_open`.

Three things to notice:

- **The child's end comes first,** before a question that waits. No question of the child's is lost: a child that asks is paused, so it has not ended. `after_waiting` decides this. It is pure, so its tests need no kernel.
- **The child's end is the end of the watch.** A child may leave processes of its own behind. If their questions came first, enough of them could keep the supervisor for ever. So it does not stay for them: it closes the descriptor the questions arrive on, and from then on the kernel refuses them every connection, with "Function not implemented".
- **A failed wait is not always the end.** `EINTR` only says that a signal came in between, so the supervisor waits again.

### The decision is a pure function

```blood
fn allowed(ip: u32, port: u32) -> bool {
    ip == LOCALHOST
}

test "only localhost is allowed" {
    assert allowed(LOCALHOST, 53)
    assert !allowed(168364297, 443)
}
```

`allowed` has no `needs`, so it cannot reach the kernel, and its test runs anywhere. The code that talks to the kernel calls it. plaster's rules will be built this way.

### A buffer for C to fill

From `ask-before-open/main.blood`:

```blood
let buf: Vec<u8> = Vec.filled(4096, 0)
let n = Kernel.path_of(fd, mut buf)
std.text.from_utf8_slice(buf[0..n.to_u64()]) catch { _ => "?" }
```

`mut buf: [u8]` reaches C as a pointer and a length. Afterwards, `buf[0..n]` is the part C filled, and `from_utf8_slice` turns those bytes into text, failing if they are not valid text.

## More, from the OpenTelemetry example

`report-through-opentelemetry` is the first example that uses other packages. Two ideas are new.

### A dependency is given only the access you grant it

```blood
deps: [
    Dep { name: "otel", source: .Blood, caps: [.Clock, .Env, .Random] }
    Dep { name: "http", source: .Blood, caps: [.Clock, .Fs, .Net, .Process, .Random, .Scheduler] }
]
grants: [
    Grant { via: ["http", "tls.io"], source: .Blood, caps: [.Fs, .Net] }
]
```

`caps` lists what a package may touch: the clock, files, the network and so on. A package you depend on gets none of these unless your `package.blood` says so, and the same goes for the packages it depends on, through `grants`. `blood pkg add NAME --dry-run` prints exactly the lines to add. `blood pkg lock` then writes `package.lock`, which pins each package to an exact version.

So this file answers, for a whole program, "which code can reach the network?". plaster wants to answer the same question for a container.

### A function that only builds a value needs nothing

```blood
fn new_connection(time: u64, address: str, port: i64) -> otel.LogRecord {
    otel.LogRecord {
        time_unix_nano: time,
        severity_number: .Warn,
        event_name: "plaster.behaviour.new",
        ...
    }
}
```

Building the record is separate from sending it. `new_connection` has no `needs`, so its test runs with no network and no clock. Only `send_log`, which calls it, needs `http.Client`. Fields left out of a struct take their defaults.

## More, from the plastermon examples

Neither example needs root. `service-and-surface` needs Linux or macOS and two terminals:

```sh
cd examples/service-and-surface
blood run pair.service.main     # first terminal: waits for a surface
blood run pair.surface.main     # second terminal: shows what is waiting and asks you
```

`review-screen` runs in one terminal with `blood run`. Its `drive.py` runs the built program inside a pretend terminal and presses the keys, which is how it was checked with nobody at the keyboard.

### One package can hold more than one program

`service-and-surface` has three files that share the namespace `pair`: `protocol.blood` holds what both sides agree on, and `service.blood` and `surface.blood` each have their own `main`. `blood run pair.service.main` picks which one to start. Because both programs use the same `Pending` and `Decision` structs, they cannot disagree about a message.

### A struct can turn itself into JSON

```blood
@derive(std.Json)
pub struct Pending {
    pub id: u64
    pub container: str
    pub action: str
}
```

`@derive(std.Json)` writes the code that turns the struct into JSON text and back. `std.json.encode(p)` and `std.json.decode<Pending>(text)?` do the work.

### A trait is a promise to supply certain functions

```blood
impl jsonrpc.Handler for Waiting {
    fn call(mut h: Self, req: jsonrpc.RequestView, mut out: jsonrpc.ResultWriter) fails { jsonrpc.RpcError } {
        if req.method_eq("pending.list") {
            out.value<Vec<pair.Pending>>(h.items)
            return
        }
        fail jsonrpc.RpcError.method_not_found()
    }
}
```

The `jsonrpc` package handles the protocol: reading the request, checking it, writing the reply, and turning a failure into a proper error reply. It asks one thing of us, a `Handler`. `impl ... for Waiting` is our struct keeping that promise.

### Some values must be used up

```blood
let conn = std.sys.Unix.accept(listener)?
let outcome: Result<(), std.sys.IoError> = try talk(conn)
std.sys.Net.close(move conn)?
if outcome is .Err(e) { fail e }
```

A socket is a "linear" value. Blood refuses to compile any path through a function that forgets to close it, and that includes the paths where a `?` leaves early. So the work goes in another function, `try` holds its result instead of leaving, the socket is closed, and only then is a failure passed on. `move conn` hands the socket over for good. This is the first thing the compiler refused in this example, and it was right.

### The kernel says who is on the other end

```blood
let listener = std.sys.Unix.listen_with_mode(pair.SOCKET, 8, 0o600u32)?
let who = std.sys.Unix.peer(conn)?
```

`0o600` makes the socket file readable and writable by its owner only. `peer` returns the user and process the kernel recorded for the other end, which a program cannot fake. Those two lines are most of the answer to "who may answer plaster's questions?".

### A screen is a function of the state

From `review-screen/main.blood`:

```blood
fn draw(s: State, mut v: tui.View<Msg>) {
    v.text("plastermon: ${waiting(s)} waiting for an answer", .{ bold: true })
    v.button("refuse-${item.id}", "Refuse", .Refuse(item.id))
}

fn update(mut s: State, msg: Msg) -> tui.Action { ... }
```

`draw` describes the whole screen from the state every time. A button carries a message, here `.Refuse(item.id)`. When it is pressed, `update` receives the message and changes the state, and the screen is drawn again. The `tui` package works out which characters on the terminal actually changed.

### A screen can be tested with no terminal

```blood
let app = tui.TestApp.new<Msg>(70, 14)
app.draw { mut v => draw(state, mut v) }
if app.press(terminal.KEY_ENTER, 0) is .Some(i) { update(mut state, app.rt.view.msgs[i]) }
app.draw { mut v => draw(state, mut v) }
assert app.contains("-> always allow")
```

`TestApp` draws into memory. The test presses Enter, passes the message to `update`, draws again, and reads the screen as text.

### A package you name in code must be in `deps`

`review-screen` uses `tui`, which is built on `terminal` and `ui.tokens`. Because `main.blood` names those two itself (`terminal.KEY_ENTER`, `ui.tokens.Theme.Dark`), they must be listed in `deps` as well. Blood's own first-program text for `tui`, still in 0.0.30, leaves them out, and `blood check` says exactly what to add.

## More, from the rule file example

`rules-in-toml` needs no root and runs anywhere with `blood run`.

### A block of text starts on the line after `"""`

```blood
const SAMPLE: str = """
# Rules for the web-api container.
[[rule]]
container = "web-api"
"""
```

Three quotes open a block string. Its text begins on the next line, and Blood refuses text on the same line as the opening quotes.

### A missing value has a fallback with `??`

```blood
for item in doc.get_array("rule") ?? [] {
    let target = item.get_str("target") ?? ""
```

`get_str` returns an `Option`: a value, or nothing. `??` supplies what to use when there is nothing.

### An enum names every possible answer

```blood
@derive(Copy, std.Eq)
enum Verdict { Allow, Refuse, Ask }
```

`decide` returns a `Verdict`, and a `match` on it must cover all three. If plaster ever gains a fourth answer, the compiler points at every place that has to handle it.

### A value given away is gone

```blood
let grown = add(SAMPLE, Rule { target: odd.clone(), ... })?
assert rules[2].target == odd
```

Putting `odd` into the struct moves it there, and the compiler refuses a later use of `odd`. `.clone()` makes a copy to give away. This is the same ownership rule that made the socket example close its socket.

### Let the package do the quoting

```blood
let grown = "${text.trim_end()}\n\n[[rule]]\n"
let a = toml.set_string_with(grown, "rule[${at}].container", rule.container, toml.Spec.V1_1)?
```

The example never builds `target = "..."` by joining text. It hands the value to the `toml` package, which escapes it. The test "a target with a quote in it cannot break the file" tries to smuggle a second `verdict` line in through a file name, and fails to.

## More, from the plastermon sketch

`plastermon-sketch` needs no root. It uses two terminals:

```sh
cd examples/plastermon-sketch
blood run sketch.service.main     # first terminal: waits for a monitor
blood run sketch.monitor.main     # second terminal: the screen. Tab, Enter, q
```

After a couple of seconds the service pushes a notice and a third item appears on the screen by itself. Or let `drive.py` play the person: build both programs with `blood build`, then run `python3 drive.py <service> <monitor>`.

It writes two files under `/tmp`: the socket, which the service removes, and `plaster-sketch-rules.toml`, which it leaves for you to read.

### Two things can run at once

```blood
scope {
    let task = fork {
        ... talk to the service ...
    }
    status = tui.run(...)
    answers.close()
    let _ = std.tasks.Task.join(move task)
}
```

`fork` starts a task that runs alongside the code after it. `scope` is a fence: nothing started inside can outlive it, so the program cannot leave a stray task behind. `join` waits for the task to finish.

### Tasks talk through channels

```blood
let events = std.sync.Channel.new<Event>(64)
let _ = events.send(Event.Answer(sketch.Decision { id: id, verdict: "refuse" }))
match events.recv()? { ... }
```

A channel is a queue with a sender at one end and a receiver at the other. The tasks share no data. `recv` sleeps until a message arrives, so nothing here runs on a timer.

### One queue for everything that can wake a task

```blood
enum Event {
    Answer(sketch.Decision),
    Line(str),
    Gone,
}
```

The carrier task has two things to wait for: an answer from the screen, and a line from the service. A task can only sleep on one queue, so both are put into one, as variants of one enum. The screen sends `Answer`, the reader task sends `Line`, and the carrier's `match` handles whichever comes first.

### A reply is just another line

The carrier never sends a request and then waits for its reply. It sends, and goes back to sleep. The reply arrives later as a `Line`, the same way a pushed notice does:

```blood
.Line(text) => match jsonrpc.parse_message(text)? {
    .Notification { notification } => ...   // plaster pushed: something changed
    .Response { response } => ...           // the answer to something we asked
```

That is what lets the service speak first. A notification is a message with no id, so no reply is expected.

### One owner for each direction of the socket

The reader task is the only one that reads the socket, and the carrier is the only one that writes to it. The screen touches neither, so a slow or dead service cannot freeze it: the screen just shows "lost the connection to plaster".

### Send first, then wake

```blood
let _ = inbox.send(Msg.Arrived)
let _ = waker.wake()
```

The screen sleeps until a key is pressed. `waker.wake()` is how a task taps it on the shoulder. The message goes in before the wake, so the screen always finds something when it looks.

### Stopping: close a queue, cancel a wait

```blood
events.close()
std.tasks.Task.cancel(move reader)
let _ = std.tasks.Task.join(move carrier)
```

When the person quits, closing the queue makes the carrier's `recv` fail, which ends its loop. The reader is asleep inside the socket, where a closed queue cannot reach it, so it is cancelled.

### A linear value cannot hide inside an ordinary one

A channel is linear, like a socket: it must be released. Blood refused to let the service's request handler hold one as a field, because the `jsonrpc` server needs a handler it is free to drop. So the channel stays outside, and the service's loop moves new items across before each request.

## More, from the rule patterns example

`rule-patterns` needs nothing: no root, no other package, no file. Run it with `blood run`.

### A package with no dependencies can touch nothing

Its `package.blood` has no `deps` and no `ffi`. Every function except `main` has no `needs`. So the whole matching logic is provably unable to read a file, open a socket or call C. For the code that decides what a container may do, that is worth having.

### Text is compared as bytes when you need to walk it

```blood
let p = std.bytes.of_str(pattern)
if p[pi] == '*' { ... }
```

Blood will not let you index a `str` by position, because one character can be several bytes. `std.bytes.of_str` gives the bytes, which can be indexed and compared with a character like `'*'`.

### A slice of text

```blood
let folder = pattern[0..pattern.len() - 3]
```

`text[a..b]` is the part from position `a` up to, not including, `b`.

### `catch` can leave the function

```blood
let base = address_number(range[0]) catch { _ => return false }
```

If the pattern cannot be read, the function answers "no match" at once. A pattern that cannot be understood must never be treated as "matches everything".

### Shifting bits to compare address ranges

```blood
(base >> (32 - bits)) == (addr >> (32 - bits))
```

`10.0.0.0/8` means "the first 8 bits must be the same". An address is 32 bits, so shifting both numbers right by 24 leaves only those first 8 to compare.

## More, from the container example

`container-in-blood` needs Linux and root. It is the closest example to plaster itself.

```sh
cd examples/container-in-blood
./prepare.sh      # builds the container's root folder under /tmp/plaster-box
blood run
./cleanup.sh      # removes it
```

Three files matter. `main.blood` is the runtime. `inside.c` is the app that runs in the container; it is C only because it stands for somebody else's program. `prepare.sh` builds the root folder, which in real life Docker does by unpacking an image.

### No shim: every kernel call is declared in Blood

Earlier examples kept a `shim.c` for the awkward calls. This one has none. Its `package.blood` lists fifteen libc functions and no `c_sources`.

### C's "nothing here" is `.None`

```blood
fn mount(source: Option<std.ffi.CStr>, target: std.ffi.CStr, kind: Option<std.ffi.CStr>, flags: u64, data: Option<std.ffi.CStr>) -> i32 fails { std.os.Errno } = "mount"
Kernel.mount(.None, c"/", .None, PRIVATE_EVERYWHERE, .None)?
```

C code passes NULL to mean "no value". Blood has no NULL. A parameter that may be empty is an `Option`, and the call says `.None` or `.Some(x)`.

### A list as a bare pointer

```blood
fn execve(path: std.ffi.CStr, @ptr argv: [u64], @ptr envp: [u64]) -> i32 fails { std.os.Errno } = "execve"
```

A list normally reaches C as two values, a pointer and a length. `@ptr` sends the pointer alone, which is what C's argument table wants: a row of pointers ending in zero. `c_table` builds that row.

### Text made at run time needs an arena to become a C string

```blood
table.push(std.ffi.CStr.from_str(word)?.as_ptr())
```

`c"..."` only works for text written in the source. For text made while running, `CStr.from_str` copies it into an *arena*, a block of memory that is freed all at once when its scope ends. That is why these functions say `needs { std.mem.Arena }`, and why `main` provides one.

### A call libc does not name

```blood
fn pivot_root(number: i64, ...new_root: std.ffi.CStr, put_old: std.ffi.CStr) -> i64 fails { std.os.Errno } = "syscall"
```

libc has no `pivot_root` function. Its `syscall` function reaches any kernel call by number. The number differs between kinds of processor: 155 on x86-64, 41 on ARM.

### The order that makes a container

Read `run` and `become_the_app` top to bottom. The order is the lesson: start the watch, make new namespaces, fork, and then in the child make the mounts private, swap the root, set the hostname, and become the app.

## The Docker recorder

[`docker-recorder`](docker-recorder/) has no Blood in it. Read it to see what plaster's own commands will have to answer.

When you type `docker run`, three programs work before your app starts. The Docker engine prepares a folder. A helper process, `containerd-shim-runc-v2`, is started to look after the container. The helper then runs the **runtime**, normally `runc`, several times: once to create the container, once to start it, and again to clean up. Each time it is an ordinary program with ordinary arguments:

```
runc --root <folder> --log <file> --log-format json create --bundle <folder> --pid-file <file> <container>
```

So a script can stand in its place. Docker is told where it is when the engine starts (`dockerd --add-runtime recorder=/run/recorder/recorder`), and is asked to use it with `docker run --runtime=recorder`.

| To see | Look at |
|---|---|
| How a program finds out what it was given | The first lines of `recorder.sh`. Linux shows every process its own arguments, environment and open files under `/proc/<number>/`, and `$$` is the script's own number |
| Why it must be quiet | Docker reads what a runtime prints. One stray line on standard error broke `docker top` while this was being written |
| Why `create` and `exec` are passed straight on, while the others have their output copied | The app inherits what `create` and `exec` were given as input and output. Anything put in between would become part of the app's own output |
| What Docker does when a runtime fails | The `fail-` and `linger` files in `try.sh` make the recorder misbehave on purpose |
| What a real `config.json` looks like | `config-alpine-sh.json` |

The lesson for plaster's Blood code: a runtime command is a short program that reads its arguments, does one thing, writes the files it was told to write, and exits with 0 or says why not. It says why in two places, the log file and standard error, because Docker reads the one for some commands and the other for others.

## The watch on a layered root folder

[`watch-layers`](watch-layers/) follows on from `container-in-blood`. That one watched a plain folder. Docker's containers do not have a plain folder.

An image is a stack of **layers**, each one a folder. The kernel lays them over each other with an **overlay mount**, and the result looks like one folder. The layers below are only read. When the app changes a file, the kernel first copies it into a top layer that belongs to this container alone. That is called **copying up**. So one file the app sees may be one of several files on the disk, and the question is which of them a watch is told about.

Read `main.blood` first. It is one watch, set where its arguments say. Then `trials.sh`, which starts several on the same container and prints what each was told. `watched-runc.sh` shows when each is set: it stands where the runtime stands, before and after `create`.

### One watch, three widths

```blood
const WATCH_FOLDER: u32 = 1                        // FAN_MARK_ADD
const WATCH_MOUNT: u32 = 17                        // FAN_MARK_ADD | FAN_MARK_MOUNT
const WATCH_FILE_SYSTEM: u32 = 257                 // FAN_MARK_ADD | FAN_MARK_FILESYSTEM
```

A **file system** is the files themselves. A **mount** is one place where they can be reached. A container gets mounts of its own, so a watch on the host's mount hears nothing from it, while a watch on the file system does.

### Reaching a container's mounts from outside

`/proc/<number>/root` is the root folder of the process with that number, as that process sees it. `/proc/<number>/root/vol` goes through the container's own mounts to its `/vol`. The watch is set there without going in.

There is a trap. If `/vol` is a link to `/run` in the image, the kernel follows it to the **host's** `/run`. `watch_container` shows the way round it: open each place once, with the container's root as the top and no link followed, check that it is the mount the kernel's list names, and then work with what is open.

```blood
const STAY_INSIDE: u64 = 0x10                      // RESOLVE_IN_ROOT: the given folder is "/"
const FOLLOW_NO_LINK: u64 = 0x4                    // RESOLVE_NO_SYMLINKS
```

### A file name is not text

Linux allows any byte in a name but `/` and zero. `mounts.blood` keeps names as `Vec<u8>`, a list of bytes, for as long as they are used, and turns them into text only to show them. `as_text` is pure, so its tests need no container.

### A function can answer two things at once

```blood
fn as_the_app_sees_it(root: str, reported: str) -> (str, View) { ... }
let (path, view) = as_the_app_sees_it(plan.root, reported)
```

Two values in brackets are a *tuple*. The function gives back both, and `let (path, view)` takes them apart.

### Not every failure means the same

```blood
let got = Kernel.read_event(watch, mut event, EVENT_BYTES) catch {
    std.os.Errno { code } => {
        if code == std.os.EAGAIN { break }
        ...
```

The pattern `std.os.Errno { code }` takes the error number out of the failure. `EAGAIN` only says "nothing waits now", so the loop ends. Anything else is a report the kernel could not give, and the program says so. A watcher that hides what it missed is worse than none.

## The watcher left behind

[`watcher-left-behind`](watcher-left-behind/) has no Blood in it either. It follows on from `docker-recorder`: the same place in Docker, another question.

When a process ends, its children live on. The kernel gives them a new parent: process 1, or a nearer process that has asked for such **orphans**. Docker's helper process asks for them. That is how it gets hold of the container, whose first process is started by a runtime that exits at once. plaster's watcher will take the same road.

Read `create` in `runtime.sh`, then `watcher.py` from top to bottom, then `delete`. Four ideas are worth taking into Blood:

| Idea | Where |
|---|---|
| **A child gets every open file of its parent**, also those nobody meant to give it. An open output, or a forgotten socket, can make somebody else wait for ever | `KEEP`, in `watcher.py` |
| **A pipe closes when its last writer is gone.** So a process that waits at the other end learns that `create` has failed, even if `create` was killed and could say nothing | `exec 8>` in `runtime.sh`, `told` in `watcher.py` |
| **A process descriptor**, once open, stands for one process for good. A process number can be used again for another, even just before the descriptor is opened | `pidfd_open` |
| **A lock is let go by the kernel** when its holder ends, however it ends, unless a child of it has a copy. So getting the lock proves that the holder is gone, but not getting it does not prove that the holder is alive | `lock`, and `flock` in `delete` |

In Blood, the first of these is the one to watch: the compiler makes sure that a `linear` value is closed, but a descriptor that was inherited is no value in the program at all. It has to be closed by its number.

## The system call filter

[`system-call-filter`](system-call-filter/) asks the kernel to refuse a program every system call that is not on a list. An app uses only some of them. The others are ways into the kernel that it does not need, and that an attacker might.

The filter is itself a small program, and the kernel runs it at every call. Its machine is tiny: it can load a number, compare it, jump forwards, and answer. So this example is a small compiler: a list of names goes in, and a list of instructions comes out.

Read `setting.blood`, then `filter.blood` from `choose` to `build`, then `install` in `main.blood`.

### Blocks that fit together

```blood
fn choose(compare: u16, value: u32, move yes: Vec<Instruction>, move no: Vec<Instruction>) -> Vec<Instruction> {
```

"If this holds do `yes`, else do `no`" takes two finished blocks and gives back a bigger one. `move` hands the lists over, so nothing is copied. Every block ends with an answer, so a block never runs into the next. That makes it safe to build the whole program from the inside out: `search` calls itself on each half of the list.

### The same bytes as C

```blood
@repr(C) @derive(Copy, std.Eq)
pub struct Instruction {
    pub code: u16
    pub if_true: u8
    pub if_false: u8
    pub value: u32
}
```

`@repr(C)` lays a struct out as C does, so a `Vec<Instruction>` is exactly the list the kernel expects. Nothing has to be converted.

### The address of a list

The kernel wants a struct that *holds* the list's address. Blood passes lists to C, but has no way to ask for an address. The way round is a C function that answers the address it was given:

```blood
fn address_of(@ptr mut list: [filter.Instruction], byte: i32, count: u64) -> u64 = "memset"
```

Asked to set 0 bytes, `memset` changes nothing. From then on Blood does not know that the address is in use, and it may free a list after its last use. So `install` uses the list once more after the call, in `keep`, which does nothing. Here the caller holds the list as well, and the example also worked without that line. Blood's own guide recommends the habit, for the day when nobody else holds the list.

### Words in a file as an enum

```blood
@std.Json(rename: "SCMP_CMP_EQ") Equal
```

The file's word becomes a value with a readable name. A word that is not in the list makes reading fail. `deny_unknown_fields: true` on a struct does the same for a field that is not listed. For a guard that is the right way round: skipping a condition would let more through than the setting says.

### A number that does not fit is cut, in silence

```blood
if distance > 255 { return false }
if one.if_true == place { one.if_true = distance.to_u8() }
```

Adding too much stops a Blood program. `to_u8` does not: it keeps the low 8 bits, and 300 becomes 44. Without the first line, a long jump landed in the wrong place, and the filter allowed what it should refuse. So look at every `to_u8`, `to_u16` and `to_u32`, and ask what happens when the number is too large.

## Asking systemd

`ask-systemd` starts a program in a cgroup that systemd made. systemd is another program, so this is a conversation over a socket, in a format called D-Bus. The example speaks just enough of it.

**Read `dbus.blood` first.** It turns values into bytes and back, and never touches a socket. Then `make_scope` in `main.blood`, which is the one question the example is about.

It works in this order:

1. Start a child. It waits at a socket for one byte.
2. Connect to systemd, and say who is calling.
3. Ask for a *scope*: a cgroup around processes that somebody else started. The child's number is in the question, and so are the limits.
4. The answer comes at once, and is only the name of a job. Wait until systemd says that this job has ended.
5. Ask the kernel whether the child really is in the scope.
6. Send the byte. Now the child becomes the program.

### Bytes that may not all be there yet

```blood
pub fn take_message(mut inbox: std.bytes.Bytes) -> Option<Message> fails { Problem } {
    if inbox.len() < FIXED_PART { return .None }
```

A socket gives bytes, not messages. Half a message may come, or two at once. So everything that arrives goes into `inbox`, and this function answers one of three things: a whole message, `.None` for "more must come first", or a failure for bytes that can never become a message.

### A condition on what a function is given

```blood
fn size(n: u64) -> u32 requires n <= MOST { n.to_u32() }
```

`to_u32` [cuts a number that does not fit](#a-number-that-does-not-fit-is-cut-in-silence). `requires` stops the program first, and names the caller. It is for mistakes in our own code. A wrong number from outside is not such a mistake, so for that `take_message` uses `fail`.

### Who is speaking

```blood
pub enum Speaker {
    NotKnown
    Address(str)
    OnlyOne
}
```

Every user of the machine can send a message over the system bus, also one that says "the job is done". The bus writes the sender's address into each message, and the sender cannot change it. So the example asks the bus once which address is systemd's, and takes an ended job from no other.

Until the bus has answered, the address is `NotKnown`, and nobody is believed. On systemd's own socket nobody else can speak, and that is `OnlyOne`. An earlier version used an empty text for both. So it believed everybody until the address was known, and an ordinary user got in. With an enum, `match` asks what to do in each case, and none can be forgotten. Even now the last word is the kernel's: `is_inside` compares what it says about the child with the scope's folder.

### Cleaning up on every way out

```blood
std.sys.Process.ignore_sigpipe()
defer finish(move mine, pid)
make_scope(mut options, place, pid)?
```

`defer` runs when the function is left, whether it succeeds or a `?` leaves it early. Here it closes the socket to the child. If the byte was never sent, the child sees the socket close and ends without starting the program. So no failure can leave a program running outside its limits.

Blood helped with this: `mine` is a descriptor that must be used up, and the compiler refused the first version, in which a failing `fork` would have left it open.

## The device filter

`device-filter` attaches a small program to a cgroup. The kernel then asks the program whenever a process in the cgroup opens a device. Read `filter.blood` first. It is the same idea as [the system call filter](#the-system-call-filter), with other instructions: a list of numbers, built by a pure function.

It works in this order:

1. Read the list of devices from Docker's setting. Add the lines `runc` adds.
2. Turn each line into a few instructions, the last line first, because a later line wins.
3. Give the program to the kernel, which reads all of it before it takes it.
4. Attach it to the cgroup.

Run with only a setting, the example prints its program in words. That is the easiest way to see what it does:

```
6: if type is not 2, jump over 4
7: if major is not 10, jump over 3
8: if minor is not 200, jump over 2
9: answer = 1
10: end
```

### A line of the setting, checked once

```blood
struct Checked {
    allow: bool
    kind: Option<i32>
    major: Option<i32>
    minor: Option<i32>
    access: i32
}
```

The setting has words, and numbers that may be missing or too large. `check` turns a line into this struct or fails. After that, no other function has to think about wrong input. `.None` means "any device", so it makes no instruction.

### One call, several shapes

```blood
fn load(number: i64, ...command: i64, what: NewProgram, size: u64) -> i64 fails { std.os.Errno } = "syscall"
fn attach(number: i64, ...command: i64, what: Attachment, size: u64) -> i64 fails { std.os.Errno } = "syscall"
```

The kernel's `bpf` is one call with many commands, and each command has its own record. Here each gets a name and a struct of its own, so the compiler stops a record that is given to the wrong command.

### Giving descriptors back

```blood
let cgroup = std.sys.Fs.open(folder, .Read)?
defer std.sys.Fs.close_quiet(move cgroup)
```

A `std.os.Fd` must be given back, and the compiler refuses a function that forgets it on any way out. Closing them here does not take the filter away: the cgroup holds the program.

### Saying the same thing twice, in a test

`meaning`, in `filter_tests.blood`, says what the setting means in another and slower way: for each kind of access by itself, the last line about it decides. The test compares the program with that for 392 questions under each of twelve settings. It does not know how the program is built, so a wrong jump cannot hide in both.

## Losing plaster and finding it again

[`lose-and-find-again`](lose-and-find-again/) follows on from `plastermon-sketch`. There, one monitor talks to one service, and when either goes it is over. Here the service may be killed and come back, and there may be many monitors. It needs no root. [Its README](lose-and-find-again/README.md#running-it) says how to run it by hand, in three terminals. Or let `drive.py` do all that can go wrong, and read what it prints.

Read `protocol.blood` first: one request, one notice. Then `take_in` and `picture` in `monitor.blood`, and then `serve` in `service.blood`.

### "What came after 57?"

```blood
pub struct Ask {
    pub after: u64,
}
```

Every item has a number, one higher than the last. So the monitor's only question is "what came after the last one I have?". It is the same question at the start, after a notice, and after an hour alone. The service need not remember who has read what.

The numbers alone are not enough. The comment at the top of `protocol.blood` names three rules that the service keeps, and the tests in `service.blood` check them.

`take_in` decides what a reply means. It has no `needs`, so each case has a test with no socket: a number that is missing, another run, the same reply twice.

### Silence has to end somewhere

```blood
let patience: Option<u64> = if silent { .None } else if asked { .Some(REPLY_MS * MS) } else { .Some(QUIET_MS * MS) }
let _ = std.sys.Poll.wait(mut poll, mut ready, patience)?
```

`Poll.wait` sleeps until a socket has something, or until the time is over. `.None` means for ever. A service that is stuck keeps its connection open and says nothing. So the monitor asks once after a quiet time, and if no reply comes, it says so.

### One loop for everybody

```blood
let sent = std.sys.Net.send_from(v.fd, v.to_send, 0) catch {
    std.sys.IoError { kind, path } => if kind == .WouldBlock { break } else { fail std.sys.IoError { kind: kind, path: path } },
}
```

The sketch's service gives its one monitor all its time. This one has one loop for all. Its sockets are *non-blocking*: where an ordinary one would sleep until there is room, a non-blocking one fails with `WouldBlock`. Then the loop goes on with the next monitor, and asks the kernel to say when there is room.

### A list of values that must be used up

```blood
let visitors: Vec<Visitor> = Vec.new_linear<Visitor>()
Vec.drain_with<Visitor>(move visitors, { move v => ... close its socket ... })
```

A `Visitor` holds a socket, which [must be used up](#some-values-must-be-used-up). So the visitor must be as well, and so must the list. `new_linear` makes such a list, and `drain_with` empties it. The compiler refused an early version in which a `?` could leave while the list was full.

### A lock that ends with its holder

```blood
std.sys.Fs.lock(lock, .ExclusiveNonBlocking)?
```

A socket is also a file, and the file stays when its program is killed. So the file does not show that anybody is there. The lock does: the kernel lets go of it when the program ends, however it ends. Whoever gets the lock may remove the old file.

### A package from a commit

```blood
Dep { name: "protocol", source: .Git { url: "...", rev: "ed266b5...", path: "protocol" }, caps: [] }
```

The example uses plaster's own `protocol` package. Blood takes a package by its folder only inside one workspace, and the examples are not in plaster's. So this one names a commit. That suits an example: it goes on using what was tried.

## The network filter

[`network-filter`](network-filter/) follows on from `ask-before-connect`. That one has two parts in C: putting the filter on, and getting hold of the questions. Here both are in Blood. Read `filter.blood`, then `main.blood` in the order its first comment gives.

It works in this order:

1. The parent makes a pair of sockets, and then the child.
2. The child puts the filter on itself. The kernel gives it a descriptor on which the questions will arrive.
3. The child tells the parent the number of that descriptor. The parent takes a copy, and says so.
4. The child becomes the app. Its own descriptor closes by itself.
5. At each `connect` the kernel pauses the app and asks the parent.

### A number means nothing in another process

```blood
let questions = Kernel.pidfd_getfd(PIDFD_GETFD, process, number, 0)?.to_i32()
```

A descriptor is a small number, and each process has its own list. Number 5 in the child is something else in the parent, or nothing. So sending the number is not enough. `pidfd_getfd` asks the kernel: "give me a copy of that process's number 5". `process` is itself a descriptor, which stands for the child.

The kernel does this only for a process that may look into the other one's memory. A supervisor must be able to do that anyway, because the address the app gave to `connect` is there.

### Waiting for a word

```blood
let _ = Kernel.write_number(parent, mut number, 4)?
let word: i32 = 0
if Kernel.read_number(parent, mut word, 4)? != 4 { return }
```

If the child became the app at once, its descriptor would be gone before the parent had its copy. So it waits. When the parent fails, its socket closes, `read` answers 0, and the child ends. So the app never starts without somebody to answer for it.

### The same call by another number

```blood
Door { processor: 0xc000003e, number: 42 },
Door { processor: 0x40000003, number: 362 },         // 32-bit
```

A system call is a number, and the number depends on the kind of program. A 64-bit kernel runs 32-bit programs too, and their `connect` is 362. So the filter looks at the kind first. With only the first line, a 32-bit program would connect without a question.

### Is it still the same process?

```blood
let _ = Kernel.still_there(questions, STILL_THERE, mut q.id) catch { error => return gone(error)? }
```

The address is read from `/proc/<number>/mem`. If the app is killed just before that, another process may have its number, and what was read is not the app's. So after reading, and before believing it, the example asks the kernel whether the question is still open. If it is, the app was there all the time.

## Painting in line

[`paint-in-line`](paint-in-line/) follows on from `review-screen`. That one takes the whole terminal, and nothing of it is left afterwards. This one prints ordinary lines, and keeps a small live area below them. It needs no root. [Its README](paint-in-line/README.md#running-it) says how to run it.

Read `area.blood` first: what the live area shows, as plain text. Then `paint` in `main.blood`, and then `run`.

A terminal does what it is told by *escape codes*: a few characters that begin with ESC, written `\u{1b}` in Blood. `ESC [ K` empties the rest of a line. Blood's `tui` package writes nearly all of them. This example adds a few by hand.

### No separate screen

```blood
let config = tui.RunConfig { alt_screen: false, inline_rows: first }
```

With `alt_screen: false`, `tui` paints `inline_rows` lines where the cursor is. It moves only up and down from there, and never asks where on the screen it is. Between two frames the cursor is hidden, and waits at the live area's top left corner.

### A line above the live area

```blood
push_before_frame(mut frame, s.to_print)
frame.push_bytes(rt.out.view_of())
rt.out = move frame
```

`tui.run` has no way to do this, so the example has its own loop, from the same parts. `rt.render` puts the bytes of the next frame in `rt.out`. The example puts its own before them: empty the live area, then the new lines. `tui` paints the live area again below. All of it leaves in one write.

### Text that gives orders

```blood
let safe = std.text.escape_term_hazards(name)
```

A file name may hold an ESC, and then the terminal obeys the file name. This turns such characters into ones a person can see: ESC becomes `\x1b`. It is done once, where the text comes in, so nothing later can forget it.

### Wake after each message

```blood
if inbox.send(News { ... }) is .Err(_) { return }
let _ = waker.wake()
```

The inbox holds 64 messages, and `send` waits when it is full. If the task woke the screen only after all 200, the screen would sleep, the task would wait, and nothing would ever move.

### Wait for the last answer

```blood
if ev is terminal.Event.DeviceAttrs { .. } { answered = true }
```

At the start `terminal` asks the terminal what it is and what it can do. The answers come back as if they were typed. If the program has ended by then, the shell takes them for a command. So when a person leaves at once, the example waits for the last answer, but never longer than one second after the start.

### Tidying up when there is no time

```blood
std.os.term_exit_set_prop_for(STDOUT, UNDO_LIVE_AREA, 1, b"", "\u{1b}8$EMPTY_BELOW") == 0
```

When `TERM` ends a program, its own code does not get to run. So Blood keeps a list of bytes that put the terminal right, and writes them by itself. `terminal` has put one there that leaves the live area on the screen. This line replaces it by one that empties it. Blood refuses more than 32 bytes. An early version sent more and did not look at the answer, and the live area stayed on the screen.

## When Blood is upgraded

The examples are the upgrade guide, except `docker-recorder`, `watcher-left-behind` and `watch-cost`, which have no Blood in them. Each one pins its Blood version in `package.blood` (the `toolchain` line) and records its trials in its own `README.md`.

First, once:

- **Read Blood's notes.** `UPGRADE.md`, in the new version's folder under `~/.blood/toolchains/`, covers the last step only. If you skip a version, read its page under `releases/` in the Blood repository too. `blood guide upgrading` has the steps, not the changes.
- **Install the new version beside the old one:** `blood toolchain install X.Y.Z`. Each folder runs the version it pins. The default stays as it was.
- **Ask what the new version would touch:** `BLOOD_TOOLCHAIN=X.Y.Z blood rewrite --to X.Y.Z`, in each folder, changes nothing and lists the places to look at. In a folder with a `package.lock` it refuses at first: do step 1 there, then add `--from` and the old version.

Then, for each example, on the new version:

1. Change `toolchain` in `package.blood`, and run `blood pkg lock` if it has a `package.lock`.
2. Run what the top row of its **Checked** table says was run. Rows from another kind of machine, such as ARM, are for that machine. What needs root, or changes mounts or processes, runs in [the throwaway machine](../docs/lab.md).
3. Add a row at the top of the table: the date, the new version, the machine, and the result.
4. If something broke, the row says what the compiler refused and what the fix was, and the fix goes in the same pull request. If the lesson in this guide changed, fix the guide too.

**A test can break where nothing else does.** From 0.0.28 to 0.0.30 the compiler refused nothing. Two of plaster's tests failed, because a stand-in of Blood's had changed. `blood check` cannot show that: run the tests.

Old rows stay. Read from the bottom up, a table is that example's history across Blood versions, and the rows that say "broke" are the list of breaking changes plaster has to follow.

## Where to go next

- Blood's own guide: run `blood guide`, or read `docs/guide/` in the [Blood repository](https://github.com/anomalyco/blood).
- A C library example from the Blood authors: `examples/c-library` in the same repository.
