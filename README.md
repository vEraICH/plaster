<div align="center">

<img src="assets/brand/mark.svg" alt="plaster" width="160">

# plaster

</div>

plaster is what we call a band-aid in Thai. It is small, quick to apply, and it stops blood loss.

This plaster is a container runtime that learns what your app needs, and asks before anything new happens. It is written in [Blood](https://blood-lang.org).

> **Status: design stage.** plaster can start one isolated program from a folder, or leave it waiting, start it later and send it signals, and does nothing else for it yet: it does not watch, ask or work under Docker. What exists is the design, written down; small experiments in [`examples/`](examples/README.md) that test its ideas; and the first real code. Blood itself is pre-alpha. This is an experiment, and nothing here should be used in production.

## Why

A container is usually given far more access than its app uses, because nobody knows what the app really needs. Developers are busy building features. Devops keeps things running. Neither is a security expert, so the default is to allow everything.

plaster is meant to close that gap without asking anyone to become a security expert.

## The idea

plaster is a permission harness for containers. It is designed to sit where `runc` sits, so Docker keeps working as before:

```sh
# planned usage, not implemented yet
docker run --runtime=plaster myapp
```

It does three things:

1. **Watches.** It records what the app does from the outside: files, ports, hosts contacted, programs started. The app is not changed.
2. **Asks.** The first time something new happens, or on a red flag, it asks a human.
3. **Remembers.** The answer becomes a rule, so it does not ask again.

Over time the rules describe what the app needs. That is telemetry on day one, and a wall when you choose to make it one.

## Planned modes

| Mode | What happens to something new | Where it fits |
|---|---|---|
| Observe | Recorded and reported | First runs, any environment |
| Manual | plaster asks, and the answer becomes a rule | Development and CI |
| Auto | Known behaviour passes; only red flags are raised | Production |
| Dry run | Writes and network calls are simulated | CI, and trying something untrusted |

## What plaster is not

- Not a replacement for Docker. It is one component underneath it.
- Not a security product for security teams. Those exist, and they are good.
- Not a strong isolation boundary on its own. It shares the host kernel, like any ordinary container.

## Roadmap

| Version | What it can do |
|---|---|
| 0.0.1 | plaster runs a container from a folder |
| 0.0.2 | It works on ARM |
| 0.0.3 | The commands Docker uses |
| 0.0.4 | A real image starts |
| 0.0.5 | A real image is held |
| **0.1.0** | **Docker can call plaster** |
| 0.2.0 | plaster observes, and plastermon shows it |
| next | Asking and rules, then the rest |

We are building 0.0.2. The full plan, and the rules that go with it, are in [the road map](docs/roadmap.md). It will change as we learn.

## Requirements

plaster targets Linux, because containers are a Linux kernel feature. On macOS it runs inside a Linux virtual machine such as [Colima](https://github.com/abiosoft/colima).

## Building

Building needs Blood 0.0.30 and Clang 16 or newer, or Clang 18 or newer on ARM. It has been run on Linux x86-64, and on Linux ARM in a virtual machine on a Mac ([report](docs/reports/2027-01-plaster-on-arm.md)). So far plaster has seven commands, `--version`, `probe`, `features`, `run`, `create`, `start` and `kill`. It also reads the rest of the command line Docker uses (`delete`, `state`), but answers only that the command is not built yet. plastermon, the separate program where a person will answer plaster, has only `--version`. Install Blood once, naming the version:

```sh
curl -fsSLO https://github.com/anomalyco/blood/raw/HEAD/tools/install/install.sh
sh install.sh --version 0.0.30
export PATH="$HOME/.blood/bin:$PATH"
```

Then, from the top folder of this repository:

```sh
blood check && blood lint && blood test
blood build plaster.main -o ./plaster-bin
./plaster-bin --version
./plaster-bin probe
./plaster-bin features
blood build plastermon.main -o ./plastermon-bin
./plastermon-bin --version
```

`run` starts the program in a bundle, which is a folder with a `config.json` and a root folder. It needs root and Linux 5.9 or newer. This builds a small test bundle and runs it:

```sh
sh tests/bundle/make.sh /tmp/b
sudo ./plaster-bin run /tmp/b
```

A `config.json` that `runc spec` writes on a machine with cgroup version 2 is refused for now, because it asks for a `cgroup` namespace, which plaster cannot create yet. The sample in this repository, [`plaster/spec_samples/runc-default.json`](plaster/spec_samples/runc-default.json), asks for none, and runs.

To stop the program, send a signal to plaster, or press Ctrl-C. plaster passes `TERM`, `INT`, `HUP`, `QUIT`, `USR1` and `USR2` on to the program, and waits for it to end. A program that does not catch the signal runs on, as it does under `runc`. When plaster itself is killed with `KILL`, the kernel ends the program too, with one exception: **a program that changed its user runs on**, and nothing watches it. Many servers change their user.

`create` and `start` are the two halves of what Docker asks for. `create` sets up the container, leaves its first process waiting, one step before it becomes the program, and ends. `start` lets that process go on, and ends too. The program then runs without plaster, and writes to where `create` was told to write:

```sh
sudo ./plaster-bin --root /run/plaster create --bundle /tmp/b --pid-file /tmp/b/init.pid c1
ps -p "$(cat /tmp/b/init.pid)"
sudo ./plaster-bin --root /run/plaster start c1
```

`kill` sends a signal, by its number, to the container's first process, or with `--all` to every process in it. When the container has ended, it fails and says `container not running`:

```sh
sudo ./plaster-bin --root /run/plaster kill c1 15
sudo ./plaster-bin --root /run/plaster kill --all c1 9
```

Until `delete` is built, this takes the container away again: the `kill` with 9 above, then `sudo rm -r /run/plaster/c1`.

Known limits of `create`:

- **Docker must use its `cgroupfs` driver.** plaster refuses `--systemd-cgroup`, which Docker sends on most servers. Put `"exec-opts": ["native.cgroupdriver=cgroupfs"]` in `/etc/docker/daemon.json` and restart Docker ([decision 16](docs/decisions/0016-what-0-1-0-holds-and-what-it-says-it-does-not.md)).
- **`--no-pivot` is refused.** Without `pivot_root`, the host's files are harder to keep out of the container. Docker sends this flag when `DOCKER_RAMDISK` is set for its engine, as minikube does.
- **No terminal yet.** `--console-socket` is refused.
- **A `create` that is killed with `KILL` cannot clean up.** The kernel ends the container's process, but the container's folder under `--root` may stay, and the pid file too. A new `create` with the same id is then refused until that folder is removed.
- **One reason can be missing from the log file.** If plaster is killed after it starts the container's process and before that process has opened the log file, the process says "plaster has ended" on standard error only. No program is started. This is so for `run` too.

`start` says why when the program cannot start, on standard error and in the log file. Known limits of `start`:

- **It cannot tell a program that ended at once from a process that was killed, or ran out of memory, just before it became the program.** It answers 0 for all of these.
- **It waits at most 10 seconds for the process.** One that was stopped with the signal `STOP` does not answer. `start` then fails, the program has not started, and `start` can be tried again. If the process was stopped or stuck after it had taken the word to start, `start` answers 0 with a warning.
- **A `start` that is killed with `KILL` at the wrong moment leaves a process that waits for ever**, in a container that is called `running`. It is never the other way round: a program that runs is not called `created`. The container must then be removed.

Known limits of `kill`:

- **It says that the signal was sent, not that it did anything.** The first process of a container is special to the kernel: a signal that it does not catch is dropped, all but `KILL` and `STOP`. So before `start`, `TERM` does nothing. Under `runc`, it ends a container that waits.
- **With `--all`, a process that starts while the signal is being sent may not get it.** `KILL` has no such gap: the kernel ends every process in the container when the first one ends.
- **It needs the `/proc` of the process namespace that it runs in.** With another one, as in a container that has the host's `/proc`, it refuses and signals nobody.
- **A program whose main thread has ended counts as ended, although its other threads go on.** `kill` then says `container not running`, as `runc` does.
- **Signal 0 is refused**, and so is a `kill` with no signal. `runc` takes both.

Some tests make real kernel calls and need root. Some of those also build the test bundle, which needs a C compiler named `cc` and a static libc. Those that need root are tagged `root`:

- `blood test --skip-tag root` leaves them out.
- `blood test --tag root` runs only them.
- Plain `blood test` as an ordinary user skips them and still passes. `blood test --show-output` shows which were skipped.

## How this project is built

Design and direction are set by the owner together with an AI architect. Implementation is done by AI agents working from GitHub issues, and every change goes through a pull request. The reasoning behind the project is in the [manifesto](docs/manifesto.md), and the rest of the documentation is indexed in [`docs/`](docs/README.md).

## Examples

Two small Blood programs that call the Linux kernel are in [`examples/`](examples/README.md), with notes for reading Blood for the first time.

## Contributing

plaster is experimental. Issues are welcome: ideas, use cases, corrections. Pull requests from outside are not accepted yet. See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

MIT
