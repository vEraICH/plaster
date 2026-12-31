# Examples

Two small Blood programs from [the first report](../docs/reports/2026-12-blood-first-contact.md). They are experiments, not part of plaster, and they are kept here because they are a short way to learn the Blood that plaster will be written in.

Checked with Blood 0.0.28 on Linux x86-64, as root.

| Example | What it does |
|---|---|
| [`kernel-probe`](kernel-probe/) | Calls libc and a small C file, and asks the kernel whether it will create each kind of namespace |
| [`fork-in-namespaces`](fork-in-namespaces/) | Starts a child process that is process 1 in its own namespace, with its own hostname |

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

Neither example changes the machine. Namespaces created by a process disappear when it exits, and the hostname is changed only inside the child's own namespace.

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

## Where to go next

- Blood's own guide: run `blood guide`, or read `docs/guide/` in the [Blood repository](https://github.com/anomalyco/blood).
- A C library example from the Blood authors: `examples/c-library` in the same repository.
