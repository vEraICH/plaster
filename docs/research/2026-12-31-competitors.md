# Competitor analysis: the built-in container watcher

Status: research snapshot, 2026-12-31. Facts here were checked on that date and will go stale.

Scope: tools that observe what a container does and turn that into reports, baselines or permissions. The idea being compared is seed 2 from [the seeds](../design/seeds.md): a watcher built into an OCI runtime, giving devops telemetry first, with a learned wall as a by-product.

## Summary

- The concept "watch behaviour, learn a baseline, enforce it" already exists. It is not new.
- Almost all of it is built for Kubernetes, installed as a separate agent, and aimed at security teams.
- Two projects put watching inside the runtime itself: gVisor (mature, security focus) and Vigilant (a Rust project with the same goal, but still at design and scaffold stage, not a working runtime).
- The closest rival in spirit is Mint (formerly DockerSlim): plain Docker, aimed at developers, and it already turns observed behaviour into security profiles. It is an add-on used at build time, not a runtime.
- The open space is packaging and audience: built in, working with plain Docker, speaking to devops, and covering the whole loop in one tool.
- For the AI-native angle, there is a published argument that learned baselines do not work for AI agents. That pushes the AI direction toward declared permissions (seed 3) rather than learned ones.

## The landscape at a glance

| | Separate add-on | Built into the runtime |
|---|---|---|
| **Read by developers and devops** | Mint, Inspektor Gadget, Cilium Hubble (network), AgentSight (AI agents) | plaster. No working tool found here |
| **Read by security teams** | Falco, Tracee, Tetragon, KubeArmor, Kubescape, Bill of Behavior, Security Profiles Operator, Sysdig, Aqua, ARMO, Wiz | gVisor runtime monitoring, Edera (commercial), Vigilant (not working yet) |

## Group A: add-on watchers (security agents)

| Tool | What it does | Acts or only reports |
|---|---|---|
| Falco | Rule engine over kernel events; the common default | Reports |
| Tracee | Deepest event detail, used for forensics | Reports |
| Tetragon | Kernel-level observation with blocking | Can block |
| KubeArmor | Policy enforcement through Linux security modules | Can block |
| Sysdig, Aqua, ARMO, Wiz | Commercial platforms on the same foundations | Can block |

How they differ from the idea:
- Installed and tuned separately from the runtime.
- Output is security alerts. A recurring complaint is alert volume that teams end up ignoring.
- Written about almost entirely in a Kubernetes context.

## Group B: profile learners (closest in concept)

| Tool | What it learns | Limits |
|---|---|---|
| Kubescape (ARMO) | An "application profile" per workload: files, network, processes, system calls, capabilities. Learns for a set period (commonly 24 hours), then flags deviations | Kubernetes only; needs its operator and node agent |
| Bill of Behavior (SBoB) | A profile shipped and signed by the software vendor inside the image packaging, so users get a baseline without learning it themselves | Built on Kubescape; early |
| Inspektor Gadget | Records a pod's system calls and proposes a seccomp profile | Kubernetes; a toolkit, not a product |
| Security Profiles Operator, `spoc` | Records seccomp, SELinux and AppArmor profiles; `spoc` works outside a cluster | Security profiles only, no report for humans |
| oci-seccomp-bpf-hook | An OCI hook that traces a container's system calls and writes an allow-list | System calls only, needs root, Podman-oriented, little recent activity |
| Mint (was DockerSlim, SlimToolkit) | Runs your container with a sensor inside, records files and system calls used, then produces a smaller image plus seccomp and AppArmor profiles | Works with plain Docker and targets developers. A build-time tool: no ongoing watching in production, no behaviour report as the main output. Its pitch, that you should not need to be a security expert, is the same as this idea's |
| Cilium Hubble | Shows network flows between workloads for platform and devops teams | Network only, Kubernetes with Cilium. Turning flows into policies needs third-party or enterprise tooling |

How they differ from the idea:
- They prove the learn-then-enforce loop works technically.
- None is part of the runtime; each is a separate install.
- SBoB is the nearest thing to seed 3 (declared permissions travelling with the image).

## Group C: runtimes with watching built in (closest in position)

| Runtime | What it does | Notes |
|---|---|---|
| gVisor | Streams every system call and key events from inside the sandbox to an outside monitoring process | Built for threat detection; Falco is the usual consumer. Works under Docker with `--runtime=runsc` |
| Vigilant | A rootless-first OCI runtime in Rust with native kernel observability and "evidence-driven hardening"; exports a candidate seccomp profile | Same goal as this idea, but its own description says it is not yet an operational runtime (early development, design and scaffold) |
| Edera | Commercial runtime giving each container its own kernel, with kernel telemetry collected per container | Regulated-industry focus; isolation is the product, telemetry supports it |

How they differ from the idea:
- gVisor shows the architecture is sound: runtime plus a separate watcher process is exactly its design.
- gVisor's output is raw events for security tools, not a report for devops.
- Vigilant shares the position and much of the goal, which confirms the idea is reasonable, but it is not a working product today.

## Group D: watching AI agents

- **Kernel-level agent observers** (research and open source): record process trees, file access, network connections and model API calls for agents like Claude Code, to answer "what actually happened". AgentSight is the most developed one found: open source, past version 1.0, local-first, and it links each prompt to its effects on the machine. It is an add-on that needs root for kernel probes.
- **Docker Sandboxes**: Docker's own product for coding agents. Each agent gets a microVM with a private Docker daemon and network allow and deny lists. It is a wall, not a watcher, and it is the strongest incumbent on the AI sandbox side.
- **Agent sandboxes with policy**: capability-based sandboxes and vendor runtimes that enforce file and network allow-lists outside the agent's control.
- **Learned least privilege for agents** (ARMO): run the agent in observation mode, then let the evidence define the boundary.

Two findings that matter for the AI-native direction:
- The same vendor argues that behavioural baselines are a poor fit for AI agents, because baselines need a stable identity, consistent behaviour and time to settle, and agents have none of those.
- A sandbox alone does not record what the agent tried inside its limits. Observation is treated as a separate, needed layer.

## Where the idea has room

1. **Built in, nothing to install.** Every profile learner is an add-on. A runtime where `docker run --runtime=...` is the whole setup has only gVisor and Vigilant as company.
2. **Plain Docker, no Kubernetes.** The ecosystem assumes a cluster. Single-host Docker users are poorly served. This is an inference from what the tools require, not a measured market fact.
3. **Devops as the audience.** Existing output is alerts and security profiles. A readable behaviour report, and a behaviour diff between two versions of an image, were not found in any tool surveyed. Image diff tools exist (container-diff, diffoci, `docker scout compare`), but they compare what is inside the image, not what it does when it runs.
4. **The whole loop in one tool.** Dry run, watch, declare, enforce exist as separate pieces from different projects.

## Risks

- **Not novel at the core.** The differentiation is packaging and audience, which is easier for an established project to copy than a new mechanism would be.
- **Vigilant overlaps heavily** and is written in Rust, a more mature language for this work, though it is not operational yet.
- **Mint could extend toward this.** It already has the developer audience, the Docker workflow and the observation engine.
- **Learning is incomplete by nature.** A code path that never ran during observation gets blocked later. The literature stresses that "observed" is not the same as "allowed".
- **Baselines drift** with every release and with scaling, which is the source of the alert noise in group A.
- **Blood unknowns.** Every kernel observation mechanism needs FFI, and none has been tried from Blood.

## Lessons from Mint

Mint (formerly DockerSlim, then Slim, then SlimToolkit) is the closest rival in spirit. Facts checked 2026-12-31: the repository under the new name has 368 stars, and the latest release listed is 1.41.8 from December 2025.

1. **Observation is only as good as the exercise.** Mint's best-known failure is cutting files the app did not touch while being watched, which breaks the image later. Users describe looping: run, find a missing file, add an include flag, repeat. Design consequence: watch for a long time on real traffic, and never enforce automatically from a short observation.
2. **Make mistakes cheap.** Mint's mistake is a broken image found after deployment. A report cannot break anything. Telemetry first, enforcement as an opt-in step with a warn-only mode before blocking.
3. **Drive the app, or it shows you nothing.** Mint added an HTTP probe and ways to run your own tests during observation, because idle apps load little. Design consequence: link observation to CI tests (seed 4) as well as production.
4. **Mechanism fits the moment.** Mint puts a sensor inside the container and uses process tracing, which is acceptable for a one-off build step but too slow and intrusive for production. A production watcher has to sit outside the container and use a low-overhead kernel mechanism.
5. **The pitch works.** "Change nothing, and you should not need to be a security expert" is what made it known. Keep setup to a single runtime flag.
6. **The by-product is the opportunity.** Mint's security profiles and report are side artifacts of shrinking an image. Here the report is the product.
7. **Stay narrow, keep one name.** Mint grew a dozen commands and changed names three times; the renamed repository has a small fraction of the recognition the old name had.
8. **Quiet maintenance is a mixed signal.** A year since the last listed release may mean the space is open, or that demand is modest.

## Sources

Security agents and platforms:
- [Container Runtime Security Tools in 2026 (Minimus)](https://www.minimus.io/post/container-runtime-security-tools)
- [Falco alternatives comparison (TechYorker)](https://techyorker.com/falco-alternatives/)
- [eBPF runtime security tools (Decryption Digest)](https://www.decryptiondigest.com/blog/ebpf-runtime-security-tools-falco-tetragon)
- [Falco vs Tetragon (DEV)](https://dev.to/yash_pritwani_07a77613fd6/falco-vs-tetragon-detection-vs-enforcement-for-container-runtime-security-10kl)

Profile learners:
- [KubeCop (ARMO, GitHub)](https://github.com/armosec/kubecop)
- [Kubescape application profiler](https://godoc.org/github.com/kubescape/kapprofiler)
- [Runtime anomaly detection in Kubernetes (ARMO)](https://www.armosec.io/blog/kubernetes-runtime-anomaly-detection/)
- [Software Bill of Behavior (k8sstormcenter)](https://gh.r-mj.com/k8sstormcenter/bob)
- [Anomaly detection without AI in Kubernetes (netidee)](https://www.netidee.at/node/2822)
- [Inspektor Gadget: advise seccomp-profile](https://github.com/danielpacak/inspektor-gadget/blob/main/docs/builtin-gadgets/advise/seccomp-profile.md)
- [Seccomp profiles on the edge: spoc (Kubernetes blog)](https://v1-33.docs.kubernetes.io/blog/2023/05/18/seccomp-profiles-edge/)
- [oci-seccomp-bpf-hook](https://redirect.github.com/containers/oci-seccomp-bpf-hook)
- [Cilium Hubble](https://pkg.go.dev/github.com/cilium/hubble)
- [hubble-audit2policy](https://pypi.org/project/hubble-audit2policy/)

Mint:
- [Mint, formerly DockerSlim (GitHub)](https://github.com/mintoolkit/mint)
- [Mint: system security (DeepWiki)](https://deepwiki.com/mintoolkit/mint/7-system-security)
- [Docker Slim field report: rounds of include-path (Kastanday)](https://kastanday.com/docker-slim/)
- [SlimToolkit overview noting broken containers (8grams)](https://8grams.medium.com/slimtoolkit-optimizing-images-for-efficiency-and-performance-30be62b26fdf)
- [Slim issue: missing files](https://github.com/slimtoolkit/slim/issues/163)
- [Dynamic vs static syscall analysis limits (Computers & Security, 2026)](https://nss.kaist.ac.kr/assets/papers/comsec2025-kang.pdf)

Runtimes with watching built in:
- [gVisor runtime monitoring](https://gvisor.dev/docs/user_guide/runtimemonitor/)
- [Vigilant (GitHub)](https://github.com/Ahmed-Sobhi-Ali/vigilant)
- [Edera runtime](https://edera.dev/stories/finally-a-container-runtime-built-for-highly-regulated-systems)

AI agents:
- [Docker Sandboxes](https://docs.docker.com/sandboxes/)
- [AgentSight (arXiv)](https://arxiv.org/html/2508.02736v2)
- [Runtime observability for opaque AI agents with eBPF](https://medium.com/@yunwei356/runtime-observability-and-enforcement-for-opaque-ai-agents-with-ebpf-beyond-sandboxes-and-6f4eb21edc7f)
- [AgentSpy: Making AI Agent Behavior Observable (arXiv)](https://arxiv.org/html/2610.06001)
- [Runtime-derived least privilege for AI agents (ARMO)](https://www.armosec.io/blog/runtime-derived-least-privilege-for-ai-agents/)
- [Detecting intent drift in AI agents (ARMO)](https://www.armosec.io/blog/detecting-intent-drift-in-ai-agents-with-runtime-behavioral-data/)

Image comparison tools:
- [container-diff](https://github.com/GoogleContainerTools/container-diff)
- [docker scout compare](https://docs.docker.com/reference/cli/docker/scout/compare/)
