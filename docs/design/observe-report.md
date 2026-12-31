# The observe-mode report

Status: design sketch, 31 December 2026. By the architect. A target to aim at, not a specification. Nothing here is built.

## What it is for

After a container has run under plaster in observe mode, a person opens plastermon and reads what the app did. The reader is the devops person first: someone who keeps the service running and does not know its code. The report has to answer three questions without any security knowledge:

1. What did this container touch?
2. Is that different from last time?
3. Is anything here surprising?

## What it looks like

The sketches below use a `plaster report` command. Since [decision 8](../decisions/0008-plaster-is-the-service-plastermon-is-the-surface.md) the report is shown by plastermon, not by plaster. The content is the same; only where it appears has changed.

```
$ plaster report web-api

web-api   image 4f2a91c   ran 14 min 2 s   exit 0
compared with the run of 30 December (image 77be03d)

NETWORK
  listened on    0.0.0.0:8080
  connected to   10.0.4.12:1521               212 times
                 203.0.113.40:443               9 times   NEW

FILES
  read           412 files under /app, /usr/lib, /etc/ssl
  wrote          /app/logs                     38 files
                 /tmp                           3 files
                 /app/cache                     5 files   NEW

PROGRAMS
  started        none

SUMMARY
  2 things this run did that the last run did not:
    connected to 203.0.113.40:443
    wrote under /app/cache
```

## Choices in this sketch

- **Grouped by what a person asks about**, network, files and programs, not by kernel event.
- **Folders, not files.** "412 files under /app" is readable; 412 lines are not. The full list is available with a flag.
- **Counts where they tell you something.** 212 connections to a database is normal. One would be a question.
- **New things are marked, and repeated at the end.** The summary is the part a busy reader looks at. If it says "nothing new", they can stop.
- **Plain words.** No system call names, no kernel terms.
- **Addresses as the kernel saw them.** The kernel sees numbers, not names. Showing a name beside the number would need plaster to watch name lookups as well, which is left open.

## The same thing for a pull request

The developer reads the difference between two versions. The same data, shown as a change:

```
$ plaster report web-api --compare 77be03d 4f2a91c

behaviour changed between image 77be03d and 4f2a91c

  + connected to 203.0.113.40:443
  + wrote under /app/cache
  - read /app/legacy.conf
```

## How the report reaches a person

Nobody watches plaster's own output. Docker's engine starts it in the background, and `docker run` shows only the app's output. So the watcher writes a record of the run, and everything a person sees is read from that record.

| Channel | Who it serves | Status |
|---|---|---|
| The record, a file on the host | Everything below | The default. Needs no setup |
| plastermon | Anyone who needs to look closer, or to answer plaster | Decided. See [decision 8](../decisions/0008-plaster-is-the-service-plastermon-is-the-surface.md) |
| OpenTelemetry export | Devops, in the tools they already use, such as Grafana | Decided. See [decision 6](../decisions/0006-report-through-opentelemetry.md) |
| A comment on a pull request | The developer | Later |
| An AI agent reading the record | The AI-native direction | Later |

A devops person does not read reports on a quiet day. What reaches them should be "this container did something it never did before", sent as an OpenTelemetry log record that their own alerting picks up. plastermon is for looking closer afterwards, and for answering.

## What the watcher has to collect for this

| Section | Needs | From |
|---|---|---|
| Network: connected to | Address, port, count | seccomp notification on `connect` |
| Network: listened on | Address, port | seccomp notification on `bind` or `listen` |
| Files: read, wrote | Path, and whether it was opened for writing | fanotify, report-only |
| Programs: started | Path of the program | fanotify's open-to-run event |
| Header | Image, start and end time, exit status | The runtime itself |
| Comparison | The stored record of an earlier run | A file plaster keeps per container name |

Two of these have not been tried yet: telling a read from a write in a fanotify report, and the open-to-run event. See [the watching report](../reports/2026-12-watching-from-blood.md).

## Open questions

- Where the record of a run is kept, and for how long.
- Which TLS plaster uses to reach a remote collector. See [decision 6](../decisions/0006-report-through-opentelemetry.md).
- How a container is named across runs, so that "last time" means something. Docker gives each run a new ID.
- Whether to show names for addresses.
- What counts as the same folder when grouping: a fixed depth, or wherever the files cluster.
