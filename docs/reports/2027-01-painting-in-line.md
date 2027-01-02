# Painting in line from Blood

Report, 2 January 2027. By a builder, for [issue 165](https://github.com/vEraICH/plaster/issues/165). Status: what was run. Nothing here is decided.

## Question

The owner wants plastermon's terminal form to work the way Claude Code does by default. What happened is printed once, and scrolls up into the terminal's history. A small live area stays below it and is repainted. Every trial of Blood's `tui` package so far took the whole screen. Can Blood paint in line, and what does it cost?

## Short answer

**Yes.** `tui` can paint a live area in line by itself. Printing a line above it, and removing it at the end, took one loop of our own and a few escape codes by hand. A key press costs about 100 bytes. A new line costs about 400.

**One thing breaks.** When the window is made narrower in tmux, a piece of the old live area can stay in the history. Nothing is lost, but it does not look clean.

So the design need not fall back to a separate screen.

## What was run

Blood 0.0.30 on Linux x86-64. The example is [`examples/paint-in-line`](../../examples/paint-in-line/). `blood check`, `blood lint` and its 5 tests pass.

- `drive.py` runs it in a pretend terminal and counts the bytes.
- `in_tmux.py` runs it in tmux 3.4 and prints what a person would see.
- By hand, with scripts that are not kept: in xterm, on a virtual display with a pretend mouse, and through a remote login.

This is tmux, after the second task sent a message with no key pressed:

```
412 files read, as before
new: web-api connected to 203.0.113.40:443
new: web-api wrote /app/cache/index
new: web-api opened /tmp/\x1b[2J\x1b[1A\x1b[2K\rnothing new\x07
new: web-api wrote /app/cache/late
  > web-api connected to 203.0.113.40:443
* v web-api wrote /app/cache/index
      once, at 02:15
  > web-api opened /tmp/\x1b[2J\x1b[1A\x1b[2K\rnothing new\x07
  > web-api wrote /app/cache/late
4 new. Up and Down move, Enter opens, q quits
```

The first lines are history. The last six are the live area.

### News while a row is open

The row stays open, and the cursor stays on it. The message becomes one more line above, and one more row at the end of the list. While there is room in the window, the live area moves down by one line. This works because new rows go to the end. The example does not try a list with the newest first.

### What one repaint costs

| What happened | Lines painted | Bytes |
|---|---|---|
| Up or Down | 2 | 94 to 109 |
| A row opens or closes | All 5 | 319 to 325 |
| News: one line printed, one row more | 1, and all 6 | 394 |
| 200 messages at once | 200, and the live area 4 times | 9095 |

**Flicker.** Up and Down erase nothing, so there is nothing to flicker. The other two empty the live area and paint it again. The whole frame is one `write`, seen with `strace`. Where the terminal says that it knows mode 2026 ("show nothing until I am done"), the frame uses it. No person has watched it, so whether an old terminal flickers is not known.

### 200 messages at once

The live area survives. All 200 lines were printed, in order, and all 200 are in tmux's history. They went out in 4 frames of about 50 lines, because the screen takes whatever has arrived.

The live area shows at most 10 lines, and counts the rest: `204 new`. Without such a limit, 200 new rows would fill the window. But it shows the rows around the cursor, so the newest row may be out of view.

### Never the whole screen

`drive.py` looks through every byte of the trials of keys, of the burst, and of each way to end. It looks for the alternate screen (`ESC [?1049h`, and its two older forms), for clearing the whole screen (`ESC [2J`, `ESC [3J`, `ESC c`), and for asking for the mouse. It found none.

### Text that is not plastermon's own

One name in the example holds "clear the screen", "go up", "empty the line" and a bell. In the captured bytes it arrives as visible text:

```
new: web-api opened /tmp/\\x1b[2J\\x1b[1A\\x1b[2K\\rnothing new\\x07\r\n
```

This is how Python writes the bytes. `\\` is one real backslash, so no ESC is there. Only the last `\r\n` is a real line end. `std.text.escape_term_hazards` does it, once, when a message comes in.

### How it ends

| Ended by | What is left | Typing |
|---|---|---|
| `q` | The printed lines. The live area is gone, and the prompt is on the line below them | Works |
| Ctrl-C | The same | Works |
| `TERM` | The same, and the shell adds its own `Terminated` | Works |
| `HUP` | In the bytes, the same as `TERM` | Settings are as before |
| `KILL` | The printed lines and the live area. The prompt lands on top of the live area. The cursor is hidden | Broken: Enter does nothing in a plain `sh` |

After `KILL`, `reset` and then Ctrl-J puts the terminal right. Another shell may repair some of this by itself. That was not tried.

### Each condition

| Condition | Result |
|---|---|
| Window wider | **Works** in tmux and xterm |
| Window narrower | **Works** in xterm, except that it cuts printed lines for good. **Breaks** in tmux, see below |
| A printed line wider than the window | **Works.** The terminal folds it, and tmux unfolds it when the window is wider again |
| Live area taller than the window | **Works**, because the example shows only what fits: the rows around the cursor, and the status line. With one line left, it is the status line |
| Inside tmux | **Works**, after one change, see below |
| Through a remote login | **Works.** News, a new window size, `q` and `TERM` are as on the spot. If the connection is cut, the live area stays on the near screen and the cursor is hidden, as after `KILL`. But typing works. The program at the far end was gone |
| `NO_COLOR` set | **Works.** No colour is sent. Bold and dim still are |
| A pipe or a file | **Works.** The five lines are written, with no escape codes, and the program ends |
| A terminal that does not know UTF-8 | **Breaks.** `tui` ends a cut line with `…`. An old-style xterm shows two or three wrong characters, the line folds, and pieces are left behind |

The remote login went to an SSH server of our own on the same machine. It was unpacked and not installed, and the machine's own settings were not touched. It is no test of a slow line.

**Narrower in tmux.** tmux folds the live area's lines before the program hears of the new size. If the live area then no longer fits below its first line, tmux moves its top into the history, where nobody can change it. From 80 columns to 30, one line was left behind:

```
  * v web-api connected to 203.0
```

When the edge was moved one column at a time, three lines were left in one run and four in the next. Short rows make it rarer, because a row that is not folded does not grow.

**tmux keeps what is erased from the top left corner.** When the cursor is there, tmux takes "erase from here down" for "clear the screen", and first copies what stood there into the history. The first version left a whole copy of the live area in the history at many changes of size. The example now empties the first line, goes one place to the right, and erases from there.

### Selecting with the mouse

**In xterm, yes.** A pretend mouse selected a printed line while the live area was up, and the copied text was right. It was still selected after the live area had changed. The program never asks for the mouse, so the terminal keeps it. Other terminals, and a person's hand, were not tried.

## How it was done

With `tui`, its own loop, and a few codes by hand. Which package lacks what, for the Blood project:

| Package | What it lacks for this |
|---|---|
| `tui` | `tui.run` has no way to print a line above the live area. The parts to write another loop are all public |
| `tui` | No call changes the height of the live area. Setting the public field `inline_rows` and calling `resize` works, but nothing says that it may be done |
| `tui` | Its README does not mention painting in line. We found it in the code |
| `tui` | Its dark theme paints a dark block behind the live area, until `set_ground_follow(true)` is called |
| `terminal` | No choice to remove the live area at the end. It always leaves it. We replaced that step with a call in `std`, using a number that `terminal` keeps private |
| `terminal` | It cannot be told of a live area taller than at the start. If it has grown, the prompt lands inside it. Our replacement does not have this fault |
| `terminal` | It erases from the top left corner of the live area, and tmux then keeps a copy |

`terminal` also has `split_scrollback.blood`, with parts for lines above a fixed foot. They count rows from the top of the screen, and nothing in `tui` uses them. That was read, not run.

The source we read is a copy from 31 December 2026, which may be a little newer than 0.0.30. Everything in the tables of results was run on 0.0.30.

## What it means for the design

- **The in-line design can go on.** List, open row, status line and plaster's notice all work.
- **Keep the live area low, and give it a limit.** It must work with any number of rows.
- **Keep rows short.** A cut row is safe. A folded one is what tmux leaves behind.
- **Put new rows at the end,** or hold the open row by what it is and not by its place.
- **What is printed is final.** It cannot be corrected later, and xterm does not fold it again.
- **Make foreign text harmless where it comes in,** not where it is drawn.
- **The step in `std` may change** with a new Blood. The example shows it if it does: run `drive.py` and look at how it ends.

Claude Code has the same choice to make. [Its documentation](https://code.claude.com/docs/en/fullscreen) offers a full-screen way as well, against flicker and jumping in some terminals.

## What was not tried

- A person at a real terminal. Nobody has looked for flicker.
- Any terminal but tmux and xterm: not Terminal on macOS, iTerm2, VS Code, or the ones on Linux desktops.
- A slow or broken line, and a remote login from another machine.
- Stopping it with `kill -TSTP` and going on with `fg`.
- A crash of the program itself.
- What happens when news arrives while a person has scrolled up. Some terminals jump to the bottom.
- macOS and ARM Linux.
- Drawings or wide characters, such as Chinese, in the rows.

**For the owner to try,** in the terminal she uses, on the Linux machine or through `ssh` to it:

1. `cd examples/paint-in-line`, then `blood run inline.main -- news=10 burst=200`.
2. Before 10 seconds are over, select a printed line with the mouse and copy it. Paste it somewhere.
3. Press Up, Down and Enter, and look for flicker. Look again when the 200 arrive, 3 seconds after the first message.
4. Start it again, scroll up, and wait for the message. Does the window jump?
5. Drag the window narrower and wider, and scroll up. Are there pieces of the live area in the history?
6. Press `q`. Is the prompt right below the last line?
