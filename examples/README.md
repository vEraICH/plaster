# Examples

Small programs written while researching plaster. They are experiments, not part of plaster, and they are kept here for two reasons: they are the evidence behind the reports in [`docs/reports/`](../docs/reports/), and they are a short way to learn the Blood that plaster will be written in.

Checked with Blood 0.0.28 on Linux x86-64, as root.

| Example | What it does |
|---|---|
| [`kernel-probe`](kernel-probe/) | Calls libc and a small C file, and asks the kernel whether it will create each kind of namespace |
| [`fork-in-namespaces`](fork-in-namespaces/) | Starts a child process that is process 1 in its own namespace, with its own hostname |
| [`ask-before-connect`](ask-before-connect/) | A Blood supervisor the kernel asks before a child may connect to the network. It allows one address and refuses another |
| [`ask-before-open`](ask-before-open/) | A Blood supervisor the kernel asks before a child may open a file. It allows one file and refuses another |
| [`watch-cost`](watch-cost/) | Two C programs that measure what being watched costs an app |
| [`report-through-opentelemetry`](report-through-opentelemetry/) | Sends a log record and a trace span in the OpenTelemetry standard to a receiver on the same machine |

The first two belong to [the first report](../docs/reports/2026-12-blood-first-contact.md), the next three to [the watching report](../docs/reports/2026-12-watching-from-blood.md), and the last to [the OpenTelemetry report](../docs/reports/2026-12-opentelemetry-from-blood.md).

## Running them

They need Linux, because namespaces are a Linux kernel feature, and they need root. On a Mac, run them inside a Linux virtual machine.

```sh
# Install Blood once. Asking for "latest" can fail behind a proxy, so name the version.
curl -fsSLO https://github.com/anomalyco/blood/raw/HEAD/tools/install/install.sh
sh install.sh --version 0.0.28
export PATH="$HOME/.blood/bin:$PATH"

cd examples/kernel-probe
blood check     # types and ownership, no program is run
blood test      # the test at the bottom of main.blood
blood run       # build and run
```

None of the examples changes the machine. Namespaces created by a process disappear when it exits, and the hostname is changed only inside the child's own namespace. `ask-before-open` and `open_cost` mount a small temporary file system under `/tmp` and remove it before they exit.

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

If the code calls a C function that is not in `symbols`, `blood check` refuses it. So one glance at `package.blood` shows everything a program can reach outside Blood.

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

Read `ask-before-connect/main.blood` next. It adds four ideas.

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

## Where to go next

- Blood's own guide: run `blood guide`, or read `docs/guide/` in the [Blood repository](https://github.com/anomalyco/blood).
- A C library example from the Blood authors: `examples/c-library` in the same repository.
