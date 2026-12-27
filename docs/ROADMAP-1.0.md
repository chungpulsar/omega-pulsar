# SigmaPulsar 1.0.0 — Bounded Scope, Audit & Acceptance Gates

Status: ACTIVE contract on `sigmapulsar-dev`. Audited baseline: `17238f5`.  
Nothing in this file is a release claim. `1.0.0` is reached only when every milestone gate below records `PASS` (and GPU visual cases record `VISUALLY_VERIFIED`) at **one clean commit**, or when an item is explicitly moved out of scope by recorded decision.

## Evidence Ladder & Verdict Words

- **Lifecycle states:** `PROPOSED` → `IMPLEMENTED` (code exists) → `EXERCISED` (ran with expected vs observed + negative control) → `QUALIFIED` (repo gate passed at an exact clean commit) → `MERGED` → `DEPLOYED`.
- **Verdict words:** `PASS`, `FAIL`, `NOT_RUN`, `BLOCKED_HARDWARE`, `BLOCKED_OPERATOR`, `MISSING_IMPLEMENTATION`.
- **Hard separation:** Host passes (`./build test`) are never reported as GPU qualification (`./build test-gpu`). Receipts under `evidence/` are append-only, name the exact commit, and refuse a dirty tree.

## 1.0.0 Bounded Scope Contract

| 1.0.0 includes | 1.0.0 explicitly excludes (unless a recorded decision adds it) |
|---|---|
| 100% Pure-Omega MIT codebase (`omc 2.0.3+` only build dep, zero C/C++/CUDA/SRCL) | Multi-GPU sharding or distributed inference |
| 4 Vulkan 1.1 / SPIR-V 1.3 GPU workers (`sdxl-turbo`, `flux3-klein`, `wan22-ti2v-5b`, `ltx25-22b`) | LoRA training or fine-tuning |
| Base txt2img, Masked Edit (`--init` + `--mask`/`--region`), Image Ref (`--ref` on FLUX.3), `2× Crisp` upscale up to 9.4 MP, I2V Animate (`--init`) | AI Refine tiled img2img upscale (tracked post-1.0.0) |
| Native Wayland Studio UI (`sigmapulsar-ui`) with Draft/Balanced/Quality step pills, editable Animate drawer, capability hints, Compare, and scrub-synced `.wav` | Windows / macOS native GPU drivers (Linux x86-64 Vulkan 1.1 target) |
| 5-Pillar Verification System (`CURRENT.tsv`, `./build release-gate` with mutants, composed-binary negative controls, commit-bound `evidence/` GPU receipts, pre-commit/CI guards) | Automatic model weight downloads (strictly opt-in via `--pull`) |

## Milestones & Acceptance Gates

| Milestone | Scope | Executable Acceptance Gate | Status |
|---|---|---|---|
| **SM1** | `release/CURRENT.tsv`, `docs/ROADMAP-1.0.md`, `docs/adr/0001-worker-ipc-and-gates.md`, `REVIEW-LESSONS.md`, Pure-OM `tests/release_gate.om` + negative-control mutants | `./build release-gate` → `RELEASE_GATE PASS` | IN PROGRESS |
| **SM2** | Composed-binary positive + negative controls in `./build test` (worker IPC 9/10-col + empty-prompt `ERR`, `Cin=3→4`, `me_catmull`, UI mask-required negative control), `evidence/` immutability guard, pre-commit hook & CI wiring | `./build test` → all suites `PASS` | PENDING |
| **SM3** | `tests/gpu_receipt.om` wired into `./build test-gpu` (clean-tree check, automated pixel/mask/upscale/I2V/audio invariants, append-only `evidence/gpu-gate-<sha>.tsv`, `./build report`, and `./build release` lock) | `./build test-gpu` + `./build report` | PENDING |
| **SM4** | Close 3 open visual items (`ltx25` DiT CFG + 3D RoPE, `wan22` full-step visual re-check, `flux3` `--ref` contrast) and qualify all 12 cases at one clean commit | Clean-commit receipt `0 FAIL`, `0 NOT_RUN`, `12/12 VISUALLY_VERIFIED` | PENDING |
