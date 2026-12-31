# Reporting through OpenTelemetry from Blood

Report, 31 December 2026. By the architect. Status: what was read and what was run. The owner's decision that followed is [decision 6](../decisions/0006-report-through-opentelemetry.md), which differs from this report in allowing remote collectors.

## Question

The owner asked whether plaster could report in the OpenTelemetry standard, so that a devops person can watch it in Grafana or any other tool they already use, and whether OpenTelemetry covers AI yet.

## Short answer

- Yes. A Blood program sent a log record and a trace span in OpenTelemetry's wire format to a receiver on the same machine, using Blood's own packages and no C.
- OpenTelemetry has conventions for AI: model calls, tool calls, agents and MCP. They are usable, and they are not yet stable.
- The two fit together. plaster's observation of what a tool call really did can be attached to the span an agent emits for that tool call.

## What was run

Blood 0.0.28 on Linux x86-64. The example is [`examples/report-through-opentelemetry`](../../examples/README.md).

The program sends two things to `http://127.0.0.1:4318`, the usual address of a local collector.

**A log record** saying a container did something new. Logs travel as protobuf, which is binary, so this shows the readable text inside it, lined up for reading:

```
received /v1/logs  application/x-protobuf  312 bytes
    service.name          plaster
    container.name        web-api
    container.image.id    4f2a91c
    plaster.watch         0.0.1
    WARN
    connected to 203.0.113.40:443 for the first time
    network.peer.address  203.0.113.40
    network.peer.port
    plaster.verdict       allowed
    plaster.behaviour.new
```

**A trace span** named the way an agent names a tool call, with plaster's observation as an event on it (shortened here):

```json
{
  "name": "execute_tool run_tests",
  "attributes": [
    { "key": "gen_ai.operation.name", "value": { "stringValue": "execute_tool" } },
    { "key": "gen_ai.tool.name", "value": { "stringValue": "run_tests" } }
  ],
  "events": [
    {
      "name": "plaster.observed",
      "attributes": [
        { "key": "network.peer.address", "value": { "stringValue": "203.0.113.40" } },
        { "key": "network.peer.port", "value": { "intValue": "443" } },
        { "key": "plaster.verdict", "value": { "stringValue": "refused" } }
      ]
    }
  ]
}
```

With nothing listening, the program printed a one-line message and exited normally.

The built program is 1.4 MB, against 83 KB for a hello-world, because it carries Blood's HTTP client and OpenTelemetry encoders.

## What was read

**Blood.** The repository at the commit current on 31 December 2026: the telemetry guide and the `pkg/otel` and `pkg/otel/http` packages.

- `pkg/otel` is written entirely in Blood, with no unsafe code and no C. It encodes traces, metrics and logs.
- Export over HTTP is in `otel.http`, and over gRPC in `otel.grpc`.
- Traces can be sent as protobuf or JSON. Metrics and logs are protobuf only.
- Configuration can be read from the standard `OTEL_EXPORTER_OTLP_*` environment variables.
- Plain HTTP is allowed only to `127.0.0.1`. Anything else needs TLS, and Blood's own TLS is unaudited.
- The package can read and write the `traceparent` header, the standard way of carrying a trace from one program into another.

**OpenTelemetry and AI.** Public pages, read through web search on 31 December 2026.

- The "GenAI" semantic conventions name the spans and attributes for model calls, tool execution and agent runs. There are matching conventions for MCP tool calls.
- In June 2026 they moved out of OpenTelemetry's main conventions into their own repository.
- Sources from May to autumn 2026 all describe them as in "Development" status, with no stable release. The advice given is to pin the version you emit.

## What this means for the design

1. **The record stays local by default, and OpenTelemetry is the way out.** plaster keeps writing its own record file, which needs no setup. When a collector address is configured, it also exports. One standard environment variable switches it on, which keeps the manifesto's "one flag is the whole setup".
2. **Three kinds of data, three signals.**

   | plaster data | OpenTelemetry signal | What devops does with it |
   |---|---|---|
   | Something new happened, or was refused | A log record | Alert on it |
   | Counts: connections, files, questions, refusals | Metrics | Dashboards and trends |
   | A summary of a run | One log record per run | Search and compare |

3. **Do not export every file open.** An app opens thousands. Files are counted and summarised; only new behaviour is sent one record at a time.
4. **Send to a collector on the same machine.** That is the usual OpenTelemetry arrangement, and it means plaster never needs TLS.
5. **For AI agents, attach to their trace.** If the agent passes its `traceparent` into the container, plaster can record what it saw as part of the agent's own tool-call span. Intent and effect then appear together. This is the route to the AI-native direction, and it needs no new mechanism, only the trace identifier.
6. **Use OpenTelemetry's existing attribute names** where they exist (`container.*`, `network.peer.*`, `process.*`), and a `plaster.*` prefix for the rest. Treat the `gen_ai.*` names as versioned.

## Limits and risks

- **The receiver was a stand-in.** It is a 40-line script that prints what arrives. A real OpenTelemetry Collector validates more strictly and was not used. The JSON looks correct by eye, and the protobuf was not decoded field by field.
- **The watcher gains a network client.** A process that sits beside every container and talks to the network is more to trust. Limiting it to `127.0.0.1` keeps that small.
- **Blood's packages are marked "early"** in its own catalogue.
- **The AI conventions will change.**

## What was not tried

- A real OpenTelemetry Collector, Grafana, or any dashboard.
- Metrics. Only a log record and a span were sent.
- Export over gRPC.
- Reading a `traceparent` from an agent and attaching to its trace. The span in the example is free-standing.
- Batching, retries and what happens when the collector is slow.
- Any of it from inside the watcher.

## Sources

- [Blood telemetry guide and `pkg/otel`](https://github.com/anomalyco/blood)
- [OpenTelemetry GenAI semantic conventions repository](https://github.com/open-telemetry/semantic-conventions-genai)
- [Semantic conventions for MCP](https://raw.githubusercontent.com/open-telemetry/semantic-conventions-genai/main/docs/gen-ai/mcp.md)
- [How OpenTelemetry traces LLM calls, agent reasoning and MCP tools (Greptime, May 2026)](https://greptime.com/blogs/2026-05-09-opentelemetry-genai-semantic-conventions)
- [OpenTelemetry GenAI semantic conventions explained (Dash0, September 2026)](https://www.dash0.com/knowledge/opentelemetry-genai-semantic-conventions-explained)
- [Tracing AI agents: what OTel's GenAI spans actually capture](https://pub.towardsai.net/tracing-ai-agents-what-otels-genai-spans-actually-capture-560fafc96de2)
- [Monitoring container runtime security events with OpenTelemetry](https://oneuptime.com/blog/post/2026-02-06-opentelemetry-container-runtime-security-falco-sysdig/view)
- [NVIDIA OpenShell: OCSF events exported as OTLP logs](https://docs.nvidia.com/openshell/observability/ocsf-events.md)
