# Decision 6: plaster reports through OpenTelemetry, to local or remote collectors

31 December 2026. Decided by the owner, from [the OpenTelemetry report](../reports/2026-12-opentelemetry-from-blood.md).

## Decision

- plaster keeps writing its own record of each run to a file on the host. That is the default and needs no setup.
- When a collector address is configured, plaster also exports in the OpenTelemetry standard, so a devops person can watch it in Grafana or any other tool they already use.
- The collector may be on the same machine or on another one. The owner chose to allow remote collectors; the architect had recommended same-machine only.
- File opens are counted and summarised. Only new behaviour, and refusals, are sent one record at a time.
- Configuration follows OpenTelemetry's standard `OTEL_EXPORTER_OTLP_*` environment variables.

## Why

- Devops teams already have dashboards and alerting. plaster should feed them and not ask anyone to adopt a new screen.
- A first test worked: a Blood program sent a log record and a trace span using Blood's own packages.
- Many teams run one central collector, and requiring a collector on every host would get in their way.
- OpenTelemetry has conventions for AI agents and tool calls, so the same export serves the AI-native direction later.

## What this changes

- **Remote collectors need TLS.** Blood allows plain HTTP only to `127.0.0.1`. Blood's own TLS is unaudited, and its documentation says to use the AWS-LC backend, which is C code linked in through FFI, for real use. So sending to a remote collector brings either unaudited TLS or a C dependency into the watcher. Which one is not decided here.
- The watcher becomes a program that talks to the network. That is more to trust in a process that sits beside every container.
- Until the TLS question is settled, export to a same-machine collector is the supported path, and a local collector can forward to a remote one.

## What was not tried

- A real OpenTelemetry Collector or Grafana.
- Any export over TLS.
- Metrics, gRPC, batching and retries.
