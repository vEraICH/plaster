# Blood, first contact

Report, 31 December 2026. By the architect. Status: what was read and what was run, not a decision.

## Question

Before designing plaster, two things had to be known. Can a Blood program call the Linux kernel functions a container runtime needs? And where can that be tested?

## Short answer

- Yes for the first step. A Blood program called `unshare` through FFI and created new hostname, mount, network and user namespaces.
- A Blood program has one thread when `main` starts. That removes the problem that forces `runc`, written in Go, to do its namespace setup in C.
- The cloud workspace used here can create namespaces, so much more can be tested in the cloud than was assumed.
- A follow-up probe forked a child inside new namespaces. The child was process 1 there, with its own hostname.
- Nothing here is a container yet: the child still saw the host's files. See "What was not tried".

## What was run

Blood 0.0.28 on Linux x86-64: Ubuntu 24.04, glibc 2.39, clang 18, kernel 6.18 in a Firecracker virtual machine, running as root.

| Check | Result |
|---|---|
| Install the toolchain | Worked with `--version 0.0.28`. Asking for "latest" failed behind the workspace's network proxy |
| `blood new`, `blood test`, `blood run`, `blood build` | All worked. Each took about a second or less |
| Size of a hello-world binary | 83 KB, linked against libc only |
| Call libc from Blood (`getpid`) | Worked |
| Compile a C file into the package and call it | Worked |
| Threads when `main` starts and ends | 1 |
| `unshare` for a new hostname namespace, called directly from Blood | Allowed |
| `unshare` for a new mount namespace, called directly from Blood | Allowed |
| `unshare` for a new network namespace, through the C file | Allowed |
| `unshare` for a new user namespace, through the C file | Allowed |

The same workspace was also checked with ordinary Linux tools, without Blood:

| Check | Result |
|---|---|
| New hostname, mount, process, network and IPC namespaces together | Worked. The shell inside saw itself as process 1 |
| Mount a filesystem inside a new mount namespace | Worked |
| Create a cgroup folder | Worked. The layout is cgroup version 1, one folder per controller |
| Kernel features compiled in | seccomp filters, fanotify with permission events, the BPF system call, overlayfs, user namespaces |
| `runc` | Installed, version 1.5.3, runtime spec 1.3.0 |
| Docker | The `docker` command is installed. Whether its engine can run here was not established |

### The probe

Both probes are in the repository as runnable examples, with notes for reading them: [`examples/`](../../examples/README.md).

`package.blood`:

```blood
Package {
    name: "probe"
    version: "0.1.0"
    entry: "probe.main"
    ffi: Ffi {
        symbols: ["getpid", "unshare", "probe_*"]
        common: Link { c_sources: ["shim.c"] }
    }
}
```

`main.blood`:

```blood
namespace probe

/// Calls straight into libc, and into the small C file beside this one.
extern service Kernel {
    fn getpid() -> i32 = "getpid"
    fn unshare(flags: i32) -> i32 fails { std.os.Errno } = "unshare"
    fn shim_unshare(flags: i32) -> i32 = "probe_unshare"
    fn threads() -> i32 = "probe_thread_count"
}

fn try_unshare(flags: i32) -> str needs { Kernel } {
    try { let _ = Kernel.unshare(flags)?; "allowed" } catch { e => "refused (${e.name()})" }
}

pub fn main() needs { std.sys.Stdio } fails { std.sys.IoError } {
    provide { Kernel } {
        std.sys.Stdio.write_out("pid ${Kernel.getpid()}, threads at start of main: ${Kernel.threads()}\n")?
        std.sys.Stdio.write_out("new hostname namespace, libc from Blood: ${try_unshare(67108864)}\n")?
        std.sys.Stdio.write_out("new mount namespace, libc from Blood: ${try_unshare(131072)}\n")?
        std.sys.Stdio.write_out("new network namespace, C shim, errno: ${Kernel.shim_unshare(1073741824)}\n")?
        std.sys.Stdio.write_out("new user namespace, C shim, errno: ${Kernel.shim_unshare(268435456)}\n")?
        std.sys.Stdio.write_out("threads at end of main: ${Kernel.threads()}\n")?
    }
}
```

`shim.c` holds two small functions: `probe_unshare`, which calls `unshare` and returns 0 or `errno`, and `probe_thread_count`, which counts the entries in `/proc/self/task`.

Output:

```
pid 18257, threads at start of main: 1
new hostname namespace, libc from Blood: allowed
new mount namespace, libc from Blood: allowed
new network namespace, C shim, errno: 0
new user namespace, C shim, errno: 0
threads at end of main: 1
```

## Follow-up the same day: fork and exec

The biggest item left open above was whether a Blood program can fork a child and have it become another program. A second probe answered it.

The probe created new process, hostname and mount namespaces with `unshare`, called `fork` from Blood, and in the child ran a shell that printed its process ID and changed the hostname. The parent waited for it with `waitpid`.

```
inside: pid=1
plaster-child
parent: child wait status 0
```

The child was process 1 in its own namespace and had its own hostname. The host's hostname was unchanged afterwards.

Two things were learned on the way:

- **Blood refuses to pass a plain `str` to C.** The compiler said to use `std.ffi.CStr`, with a `c"..."` literal for fixed text. This is a safety feature, and it means `execve`'s argument list needs deliberate work. In the probe, the `execve` call itself was made from a four-line C function. Building the argument list in Blood was not tried.
- **Blood's own standard library forks on Linux.** `std/sys/process/linux_chdir.blood` declares `fork`, `execve` and `_exit` and uses them as a fallback when starting a process. So forking from Blood has a precedent inside the language's own code.

## What was read

From the Blood repository at the commit current on 31 December 2026: the FFI, effects, packages and testing guides, the targets page, and the `std/sys` and `std/os` folders.

- **Calling C is a first-class feature.** An `extern service` declares C functions, and the package must list each symbol under `ffi` in `package.blood`. A C function that returns a negative number can be declared `fails { std.os.Errno }`, which turns the error into a Blood failure carrying the errno.
- **C source can be compiled into the package** with `c_sources`, per platform (`Ffi.linux`). This is a fallback for anything awkward to express in Blood.
- **The standard library has no namespace, mount or seccomp calls.** Searching `std/os` and `std/sys` for `unshare`, `setns`, `pivot_root`, `fanotify` and `prctl` found nothing. plaster has to declare them itself.
- **The standard library starts processes with `posix_spawn`.** It does not expose `fork`. A container runtime needs `fork` or `clone`, so that is also plaster's to declare.
- **Raw system calls are possible.** The standard library calls libc's variadic `syscall` function for kernel calls that libc does not wrap. `pivot_root` is one of those.
- **Raw pointers need `std.Unsafe`,** which only a local package that declares `ffi` may provide. plaster is such a package, so this is allowed, and it keeps unsafe code in one visible place.
- **Capabilities are declared per package** (`caps`: file system, network, process and so on). This is the same idea plaster wants to apply to containers.
- **Tests can swap real services for fakes**, such as an in-memory file system, and a test can be limited to one operating system with `@target(os: "linux")`.
- **A fully static Linux binary is possible** through the musl targets, as a cross-compile.

## What this means for the design

1. The riskiest unknown, "can Blood make these kernel calls at all", is answered for `unshare`, `fork` and `waitpid`. The next unknowns are `execve` with arguments built in Blood, and `pivot_root`.
2. plaster needs one small module that declares the kernel calls, and it is the only place that should touch FFI. Everything above it can be tested with a fake.
3. Because a Blood program is single-threaded at start, plaster can try to do namespace setup in Blood itself. A C file remains available if that turns out not to work.
4. Pin the compiler version in `package.blood`. Blood went from 0.0.19 to 0.0.28 in nine days.
5. Tasks that only need namespaces can be labelled `env:cloud`, if the builders' workspace behaves like this one. Each builder should run the probe first, because cloud workspaces differ.

## What was not tried

- Calling `execve` with an argument list built in Blood. The follow-up probe used a small C function for that one call.
- `clone` with namespace flags, as an alternative to `unshare` followed by `fork`.
- `pivot_root`, mounting `/proc`, setting a hostname, or writing cgroup limits from Blood.
- Watching a process: seccomp notifications, fanotify or BPF. Only their presence in the kernel was checked.
- Running under Docker, or comparing behaviour with `runc`.
- ARM Linux. The owner's Mac provides an ARM virtual machine, and Blood's targets page lists `linux-arm64` as cross-built and smoke-tested under emulation, which is less coverage than `linux-x64` gets.
- cgroup version 2, which current Linux distributions use. This workspace has version 1.
- A static musl build.
- Running as a user other than root.
