# OmegaPulsar Documentation Hub

Welcome to the OmegaPulsar docs. Everything is organized into four quick groups so you can find what you need in seconds.

---

## Start Here

- **[GETTING-STARTED.md](GETTING-STARTED.md)** — 60-second setup, exact local weight paths, `--check`, `--vram`, `--backend`, 8–24 GB VRAM tiers, and universal MP4 export.
- **[AGENT-STUDIO.md](AGENT-STUDIO.md)** — `--daemon` (`0.66 s` warm), `--agent`, `--pipe`, masked edits, and `bin/om-media` workflows for coding agents.
- **[HARDWARE-TESTING.md](HARDWARE-TESTING.md)** — 3-minute guide to verify RTX 3000/4000/5000, AMD RX 7000/9000, or Intel Arc GPUs and submit a hardware test report.
- **[WSL2-QUICKSTART.md](WSL2-QUICKSTART.md)** — Windows 11 + WSL2 quickstart (`--backend vk` / CPU fallback; `NOT_RUN` / `BLOCKED_HARDWARE` — community testers welcome).
- **[CONTRIBUTING.md](../CONTRIBUTING.md)** — Pure-Omega `2.1.7` rules, `0 Python`, `src/UNITS.tsv`, and verification gates.

## Architecture & Hardware

- **[ARCHITECTURE.md](ARCHITECTURE.md)** — plain-English 4-layer diagram (`CLI`, `Studio UI`, `om-media`, pluggable GPU backends) and "Where do I make my change?" table.
- **[COMPATIBILITY.md](COMPATIBILITY.md)** — CPU, GPU, OS, and per-model compatibility matrix with strict verdict words.
- **[DIRECT-KERNEL-IO.md](DIRECT-KERNEL-IO.md)** — zero-socket Linux DRM/KMS + `evdev` + raw ALSA PCM design and cross-OS blueprint.
- **[SM89-BENCHMARKS-AND-POSTMORTEM.md](SM89-BENCHMARKS-AND-POSTMORTEM.md)** — direct-to-silicon Ada Lovelace (`sm_89`) benchmarks and engineering postmortem.
- **[BRAND-AND-LOGO.md](BRAND-AND-LOGO.md)** — V1b SVG brand kit, color tokens, and usage guidelines.

## Plans, Governance & ADRs

- **[PROJECT-PLAN.md](PROJECT-PLAN.md)** — current `1.2.0` / `1.3.0+` plan, executive summary, Drake's Six Pillars, execution log, and issue register.
- **[ENGINEERING-HANDBOOK.md](ENGINEERING-HANDBOOK.md)** — **Drake's Engineering Approach & visual Design → Development → Verification → Shipment pipeline** (Mermaid lifecycle & multi-agent control-loop diagrams, 6 Pillars × mechanical enforcement map), qualification discipline, and immutable `evidence/` rules.
- **[OM-CODING-GUIDE.md](OM-CODING-GUIDE.md)** — Omega `2.1.7` language patterns and coding conventions.
- **[LAWS-STATUS.tsv](LAWS-STATUS.tsv)** & **[LESSONS.tsv](LESSONS.tsv)** — structured governance standing and append-only root-cause ledger.
- **Architecture Decision Records (`adr/`):**
  - [ADR-0001: Worker IPC & Gates](adr/0001-worker-ipc-and-gates.md)
  - [ADR-0002: Staged Release & Hardware Contract](adr/0002-staged-release-and-hardware-contract.md)
  - [ADR-0003: Hardening & RC Milestones](adr/0003-hardening-and-rc-milestones.md)
  - [ADR-0004: Cross-Platform & Bridge](adr/0004-cross-platform-and-bridge.md)
  - [ADR-0005: Video Scope (Wan2.2 First)](adr/0005-video-scope-wan22-first.md)
  - [ADR-0006: Two-Model Prompt-Only Reset](adr/0006-two-model-prompt-only-reset.md)
  - [ADR-0007: `1.0.0` Schema & CLI Contract Freeze](adr/0007-v1-schema-and-cli-contract-freeze.md)

## Historical Snapshots

- **[ROADMAP-1.0.md](ROADMAP-1.0.md)** — frozen `0.6.0` → `1.0.0` roadmap snapshot *(see [PROJECT-PLAN.md](PROJECT-PLAN.md) for `1.2.0+`)*.
- **[STACK-MAP.md](STACK-MAP.md)** — `0.8.0` stack map snapshot *(see [ARCHITECTURE.md](ARCHITECTURE.md) for `1.2.0+`)*.
- **[PROJECT-GUIDE.md](PROJECT-GUIDE.md)** — earlier project overview snapshot.
