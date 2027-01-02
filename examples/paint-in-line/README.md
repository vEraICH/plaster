# paint-in-line

A terminal program that prints what happened as ordinary lines, which scroll up into the history, and keeps a small live area below them. It never takes a separate screen.

What the code teaches: [the examples guide](../README.md#painting-in-line). What it was evidence for: [the report](../../docs/reports/2027-01-painting-in-line.md).

## Running it

It needs no root and changes nothing.

```sh
cd examples/paint-in-line
blood run                                  # after 3 seconds a second task sends one message
blood run inline.main -- news=3 burst=200  # 3 seconds after that, 200 at once
```

Up and Down move, Enter opens a row and closes it, `q` or Ctrl-C leaves.

Two scripts run it without a person:

```sh
blood build inline.main -o /tmp/inline
python3 drive.py /tmp/inline      # in a pretend terminal: counts the bytes, and looks for forbidden ones
python3 in_tmux.py /tmp/inline    # inside tmux: prints what a person would see
```

`in_tmux.py` starts a tmux server of its own, and stops it. Each script takes less than a minute.

`area.blood` holds what the live area shows, and is tested in memory. `main.blood` holds the loop, and writes to the terminal.

`package.blood` gives `tui` and `terminal` the `.Env` capability, because they read `TERM`, `NO_COLOR` and the like. `package.lock` names the exact packages.

## Checked

One row for each time this example was run against a version of Blood. Newest first. When a new Blood breaks it, the row says what broke and what the fix was.

| Date | Blood | Where | What was run | Result |
|---|---|---|---|---|
| 2027-01-02 | 0.0.30 | Linux x86-64, kernel 6.18, tmux 3.4 | `blood check`, `blood lint`, `blood test` (5 passed), `drive.py`, `in_tmux.py`. By hand: in xterm, and through a remote login to the same machine. No person at a real terminal | Passed. Four marks are known, and [the report](../../docs/reports/2027-01-painting-in-line.md#what-breaks) names them: two when a tmux window changes its size, one in a terminal without UTF-8, and one when `TERM` comes before the terminal has answered |
