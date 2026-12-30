# OmegaPulsar Master Project Plan (Drake's Six Pillars)

- **Status:** ACTIVE operational plan on `omega-pulsar-dev` (`main`)
- **Authority:** Repo-docs-only governance (zero external skills). Authoritative sources are this plan, [ENGINEERING-HANDBOOK.md](ENGINEERING-HANDBOOK.md), [ROADMAP-1.0.md](ROADMAP-1.0.md), [DIRECT-KERNEL-IO.md](DIRECT-KERNEL-IO.md), [LAWS-STATUS.tsv](LAWS-STATUS.tsv), [release/CURRENT.tsv](../release/CURRENT.tsv), and [docs/adr/](adr/).
- **Target Hardware Contract:** Single qualified target — Linux x86-64 on `NVIDIA GeForce RTX 4090` (`24564 MiB` VRAM, Ada Lovelace `sm_89` direct-to-silicon NVRM/UVM/QMDv3.00 + Pure-Omega SASS). All other GPUs/OSes are explicitly `NOT_RUN` until qualified by an immutable receipt.

---

## 1. Drake's Six Pillars — Current Standing & `1.0.0` Exit Criteria

Every commit, milestone, and release is audited against the Six Laws tracked in [LAWS-STATUS.tsv](LAWS-STATUS.tsv):

| Law | Principle | Current Standing (`0.8.1` dev) | `1.0.0` Exit Gate (`PASS` Required) |
|---|---|---|---|
| **1. One inspectable chain** | Pinned `omc 2.1.4` SHA-256; 100% static ELFs (`0` shared libs); zero hidden daemons/HTTP/TCP. | **`PASS`** — `6/6` static ELFs (`not a dynamic executable`), zero `AF_INET`/HTTP (`05_plat_web.om` removed), synced in `LAWS-STATUS.tsv`. | `ldd` reports `not a dynamic executable` on all shipped binaries; `omc` & `LICENSE` SHA-256 match `release/CURRENT.tsv`; `unshare --net` passes. |
| **2. Pure `.om` forward (Zero `make`)** | Zero C, C++, CUDA, Python, Rust, `make`/`Makefile`/`cmake`/`ninja` in product or build; 100% self-hosted Pure-Omega `./build` (`build.om`); migrate remaining test/report glue to Pure `.om`. | Product, build (`build.om`), and core tests are 100% Pure `.om` (zero `Makefile`); `tests/*.sh` and `tools/report.sh` remain shell wrappers. | Zero `Makefile`/`make`; all core gates (`release_gate`, `ui_offscreen`, `cli_contract`, `pixel_verify`, `pure_omega`) in Pure `.om`; any remaining POSIX `sh` harness explicitly scoped in `LAWS-STATUS.tsv`. |
| **3. No undefined behavior** | Every invalid input is a compile-time refusal or deterministic fail-closed trap; zero silent fallback. | Negative controls exist across CLI, UI, mask, IPC, and 16 release-gate mutants; formal UB audit `NOT_RUN`. | Full negative-control matrix (`FAIL` on bad dims/steps/empty prompt/0-stroke mask/bad weights/IPC truncation) + zero corrupt output bytes on refusal. |
| **4. Trust is earned by checks** | Non-self-certification (`non_self_cert=1`); hard split `HOST_VERIFIED != GPU_QUALIFIED != VISUALLY_VERIFIED`. | Host suite passes on `HEAD`; `0.8.1` live GPU visual receipt `NOT_RUN` at current `HEAD`. | Clean-commit (`dirty=0`) `./build release-gate`, `./build test`, and live GPU receipt with **100% `VISUALLY_VERIFIED`** + independent Hostile Review (`BLOCKER 0, MAJOR 0`). |
| **5. Immutable evidence** | Append-only `evidence/` receipts pinned to exact `git HEAD`, `omc_sha256`, and model digests. | `PASS` — append-only receipts & `evidence/FAILURE_LEDGER.tsv` enforced by `RELEASE_GATE`. | Every release has an immutable `evidence/gpu-gate-<sha>.tsv`, `RECEIPT.md`, and `SHA256SUMS.txt` created with `O_CREAT\|O_EXCL` at `dirty=0`. |
| **6. Honest scope labels** | Zero aspirational docs; `src/UNITS.tsv` 1:1 with `src/**/*.om`; strict 6-word verdict vocabulary. | `PASS` — `src/UNITS.tsv` enforced by `RELEASE_GATE`; `README.md` & `COMPATIBILITY.md` synced per release. | Zero unregistered `.om` units, zero unverified claims, and `docs/COMPATIBILITY.md` + `docs/LAWS-STATUS.tsv` updated at the exact release commit. |

---

## 2. Project Goals

1. **Zero-Dependency Local Studio:** 100% clean-room MIT Pure Omega (`omc 2.1.4`), self-hosted `./build` (`build.om`, **zero `make`/`Makefile`/`cmake`**), static ELFs, zero HTTP/TCP/cloud telemetry, `0.0%` GPU / `0 MiB` VRAM UI overhead on `wl_shm`.
2. **Direct-to-Silicon `sm_89` Performance:** Maximize RTX 4090 throughput for `flux3-klein` (`Q8_0`, `~1.0s` warm) and `ltx25-22b` (`Q6_K`, full-VRAM DiT residency + async DMA overlap).
3. **Production-Grade Studio Ergonomics:** Color-accurate neutral smoked-obsidian UI (`Lunar Bokeh` + `Darkroom`), frameless CSD, `120+ FPS` tight dirty-rect brush, draggable Split-Curtain Compare, live 5-metric zero-tax telemetry, and clean default keymap (`Ctrl+/` cheatsheet).
4. **Auditable Release Discipline:** Every claim backed by an executable gate, negative-control mutant, and clean-commit immutable receipt.

---

## 3. Staged Milestones & Bounded Scope

### Milestone M1 — `0.8.1` Closeout (UI & Parity Qualification)
- **Status:** `IMPLEMENTED` / `HOST_VERIFIED` on `origin/main`; awaiting live GPU receipt (`EXERCISED` → `QUALIFIED`).
- **In Scope:**
  - Live GPU smoke test on RTX 4090 via `./omegapulsar-ui` & CLI:
    - `flux3-klein`: `t2i`, `ref`, `mask`, `mask+ref`, `neg+Auto-CFG`, `lora`.
    - `ltx25-22b`: `i2v` + `bin/spv2mp4 --verify`.
  - Fix any `BLOCKER`/`MAJOR` UI or worker defect found during live runs.
  - Bump `release/CURRENT.tsv` to `0.8.1`, refresh `docs/LAWS-STATUS.tsv` & `docs/COMPATIBILITY.md`, and mark `SM5-A1 = PASS` in `docs/ROADMAP-1.0.md`.
- **Excludes:** New UI features, new models, `07_plat_drm.om`, `omega-ui` repo split.
- **Exit Gate:** `dirty=0`, `./build release-gate PASS`, `./build test PASS`, live GPU cases `VISUALLY_VERIFIED`, clean-commit receipt recorded in `evidence/`.

### Milestone M2 — `0.9.0` Release Candidate (Strict Feature Freeze — Perf, Soak & Hardening)
- **Status:** `NOT_RUN` (starts immediately after M1 closes).
- **Strict Rule:** **Zero new features, zero new UI controls, zero model roster changes.** Only performance tuning, testing, schema freeze, and `BLOCKER`/`MAJOR` fixes.
- **Workstreams:**
  1. **`ltx25-22b` Speed Tuning:** Full-VRAM DiT residency + `io-async-stage` async DMA overlap + `sm_89` kernel fusion profiling (with before/after wall-clock receipts and `ZERO_XID`).
  2. **Contract Freeze (ADR):** Freeze CLI flags, `--agent` block format, `--pipe` protocol, `recipes.tsv`, and `models/*.tsv` schemas.
  3. **Law 3 & Law 2 Hardening:** Complete fail-closed negative-control audit across CLI/UI/GPU/IPC; decide and record `--pull` air-gap disposition (keep opt-in CLI vs. docs-only removal).
  4. **Warm-VRAM Multi-Job Soak:** Back-to-back mixed `flux3-klein` + `ltx25-22b` runs verifying zero VRAM leak, zero `Xid`, and deterministic outputs.
  5. **Reproducible Static Tarball & Clean-Host Smoke:** Deterministic tarball (`--sort=name --owner=0 --group=0 --numeric-owner --mtime='UTC 2026-01-01' | gzip -n -9`), zero `/home/` paths, `ldd` 0 shared libs, `unshare --net` zero-network smoke.
  6. **Hostile Review Dress Rehearsal:** Independent read-only audit yielding `BLOCKER 0, MAJOR 0`, plus clean-commit `evidence/` receipt, `RECEIPT.md`, and `SHA256SUMS.txt`.
- **Exit Gate:** Clean-commit `./build release` (`dirty=0`, `0 FAIL`, `0 NOT_RUN`), Hostile Review `BLOCKER 0 / MAJOR 0`.

### Milestone M3 — `1.0.0` Frozen Contract Promotion
- **Status:** `NOT_RUN`.
- **In Scope:** Zero-churn promotion of exact `0.9.0` code (version bump `0.9.0 → 1.0.0`, final clean-commit receipt, `SHA256SUMS.txt`, operator sign-off before `public` push).
- **Exit Gate:** Final `./build release PASS` at `dirty=0` + explicit operator approval (`BLOCKED_OPERATOR` until approved).

### Milestone M4 — Post-`1.0.0` (`1.1.0+`, Explicitly Excluded from `1.0.0`)
- Standalone **`omega-ui`** extraction & upstream PR to `omega-mv/ui/` (see [DIRECT-KERNEL-IO.md §6](DIRECT-KERNEL-IO.md#6-cross-platform-extraction-blueprint-omega-ui--omega-mvui)).
- Direct zero-socket Linux VT backend (`07_plat_drm.om` + `08_audio_alsa.om`) and macOS/Windows `plat/<os>/` adapters.
- Pure-Omega local offline VLM/chat agent worker (CPU-RAM resident `0 MiB` VRAM, reusing local weights in `models/`).
- Dynamic VRAM arena sizing for smaller GPUs (e.g. 12 GB VRAM tier) and latent-space I2V on `ltx25-22b` if an encoder-equipped VAE checkpoint is adopted.

---

## 4. Logging, Status Tracking & Evidence Protocol

### 4.1 Single-Source Ledgers (Never Hand-Type Metrics)

| File | Role | Update Rule |
|---|---|---|
| [release/CURRENT.tsv](../release/CURRENT.tsv) | Pinned `release_version`, `omc_version`, `omc_sha256`, `license_sha256`, `presets`, `required_gates` | Updated only on milestone bump with matching clean commit |
| [src/UNITS.tsv](../src/UNITS.tsv) | 1:1 registry of every `src/**/*.om` module + owning gate | Updated in the same commit whenever any `.om` file is added/split/removed |
| [docs/LAWS-STATUS.tsv](LAWS-STATUS.tsv) | Timestamped standing of Drake's 6 Laws at an exact `git_head` | Updated after each milestone qualification sweep |
| [docs/LESSONS.tsv](LESSONS.tsv) | Permanent root-cause & prevention log for bugs/incidents | Append-only whenever a non-trivial defect is fixed |
| `evidence/gpu-gate-<sha>.tsv` | Immutable clean-commit (`dirty=0`) GPU qualification receipt | Append-only (`O_CREAT\|O_EXCL`); never edited, renamed, or deleted |
| `evidence/FAILURE_LEDGER.tsv` | Append-only ledger of rejected/failed qualification runs | Append-only on any failed gate or soak |
| `recipes.tsv` | Runtime studio generation log (`id`, model, params, duration, prompt) | Append-only by `omegapulsar` / `omegapulsar-ui` |

### 4.2 Strict Evidence Ladder & Verdict Words

- **Lifecycle Ladder (never skip a rung):**
  `PROPOSED` → `IMPLEMENTED` → `EXERCISED` → `QUALIFIED` → `MERGED` → `DEPLOYED`
- **Permitted Verdicts (exact 6 words + visual tag):**
  `PASS` | `FAIL` | `NOT_RUN` | `BLOCKED_HARDWARE` | `BLOCKED_OPERATOR` | `MISSING_IMPLEMENTATION` (plus `VISUALLY_VERIFIED` only after direct pixel/frame inspection).
- **Status Generation Commands:**
  - Host gate: `./build && ./build test`
  - Governance & mutation gate: `./build release-gate` (`17` checks + `16/16` mutants)
  - Machine-generated status report: `./build report`
  - Hardware qualification receipt: `tests/gpu_receipt.sh` (only on `dirty=0`)

### 4.3 Commit, Privacy & Handoff Discipline

- **Atomic commits:** Single concern per commit (`<type>(<scope>): <summary>`), `TZ=UTC`, `git diff --check` clean, pre-commit hook passing (`RELEASE_GATE` + `./build test`).
- **Privacy invariant:** Zero `/home/` paths, local usernames, or hardware serials in tracked files or compiled binaries (`CLI_CONTRACT_TEST` scan).
- **Remote safety:** Push to `origin` (`omega-pulsar-dev`) first; **never** push to `public` (`omega-pulsar`) without explicit operator instruction.
- **Session handoff (zero skills required):** Any new session/account resumes strictly from `git log -n 15`, `docs/PROJECT-PLAN.md`, `docs/ROADMAP-1.0.md`, `docs/LAWS-STATUS.tsv`, and `release/CURRENT.tsv`.

---

## 5. Qualification Test Cases Matrix & Issue / Risk Register

### 5.1 Host & Static Gate Cases (`./build release-gate` + `./build test`)

| Case ID | Gate / Suite | What It Proves | Negative Control | Current Status |
|---|---|---|---|---|
| `H-01` | `RELEASE_GATE` | 17 governance checks (`omc` SHA, `LICENSE` SHA, `UNITS.tsv` 1:1, immutability, zero `/home/`) | 16/16 shadow-copy mutants must `FAIL` | `PASS` |
| `H-02` | `SPV_CODEC_TEST` + `MP4_READ_TEST` | Lossless SPV1 encode/decode + MP4 mux/verify round-trip | Corrupt/unreadable SPV1 exits non-zero (`VERIFY FAIL`) | `PASS` |
| `H-03` | `UI_OFFSCREEN_TEST` | 14 UI states (idle, Lunar/Darkroom themes, popups, Pro drawer, video, mask, step pills, I2V) | 0-stroke Masked Edit must refuse (`sd_build_req` fail) | `PASS` |
| `H-04` | `CLI_CONTRACT_TEST` | Arg validation (`--size`, `--steps`, `--pull`), zero `/home/` paths in all compiled binaries | Invalid `--size`/`--steps`/`--pull` exit non-zero | `PASS` |
| `H-05` | `AGENT_PIPE_TEST` + `MASK_EDIT_TEST` + `WORKER_IPC_TEST` | Local pipe IPC, feathered mask blend, worker TSV protocol | Missing model fails closed (`8/8` IPC checks) | `PASS` |
| `H-06` | `PIXEL_VERIFY_TEST` + `WEIGHT_SHA_TEST` | Pixel oracle bounds + weight SHA-256 verification | Corrupt/flat outputs & bad hashes rejected | `PASS` |
| `H-07` | `OS_CROSS_COMPILE_TEST` | Cross-compile `x86linux`, `a64linux`, `a64macos` | Non-zero on compiler error (`3/3`) | `PASS` |
| `H-08` | `PURE_OMEGA_TEST` | Direct `sm_89` GPU GEMM (`0 ULP` error) + `Q8_0`/`Q4_K` GGUF matmul on RTX 4090 | Exact `max_err_u32_ulp=0` check | `PASS` |

### 5.2 Live GPU Qualification Cases (RTX 4090 — Required for `0.8.1` & `0.9.0`)

| Case ID | Model | Mode / Scenario | Verification Criterion | `0.8.1` Status |
|---|---|---|---|---|
| `G-01` | `flux3-klein` | Base `t2i` (`1024×1024`, 4 steps, `cfg=1.0`) | Crisp output, `~1.0s` warm, `ZERO_XID`, `VISUALLY_VERIFIED` | `NOT_RUN` (at `HEAD`) |
| `G-02` | `flux3-klein` | `--ref` style/subject reference | Subject/style adherence, `ZERO_XID`, `VISUALLY_VERIFIED` | `NOT_RUN` (at `HEAD`) |
| `G-03` | `flux3-klein` | Masked Edit (`--init` + `--mask`, feathered blend) | Unmasked region preserved, masked region edited, `VISUALLY_VERIFIED` | `NOT_RUN` (at `HEAD`) |
| `G-04` | `flux3-klein` | Masked + Ref combined | Ref blended into mask cleanly, `VISUALLY_VERIFIED` | `NOT_RUN` (at `HEAD`) |
| `G-05` | `flux3-klein` | Negative prompt + Auto-CFG (`1.0 → 2.5`) | A/B diff removes avoided concept, `VISUALLY_VERIFIED` | `EXERCISED` (needs `HEAD` receipt) |
| `G-06` | `flux3-klein` | LoRA discovery + application (`models/lora/`) | Filtered `.safetensors`/`.gguf`, visible LoRA effect, `VISUALLY_VERIFIED` | `NOT_RUN` (at `HEAD`) |
| `G-07` | `ltx25-22b` | I2V (`spv` → `spv2mp4 --verify`) + audio | Temporal coherence, `VERIFY PASS`, `ZERO_XID`, `VISUALLY_VERIFIED` | `NOT_RUN` (at `HEAD`) |
| `G-08` | Mixed | Warm-VRAM multi-job soak (`flux3` ↔ `ltx25`, 10+ jobs) | Zero VRAM leak, zero `Xid`, clean model reload & UI telemetry | `NOT_RUN` (`0.9.0` gate) |
| `G-09` | Static Tarball | Clean-host + `unshare --net` air-gap smoke | `ldd` 0 shared libs, zero network, UI launches & renders | `NOT_RUN` (`0.9.0` gate) |

### 5.3 Active Issue & Risk Register

Log every open defect or architectural debt here (and mirror permanent root causes into [docs/LESSONS.tsv](LESSONS.tsv) and failed runs into `evidence/FAILURE_LEDGER.tsv`):

| ID | Severity | Area | Description | Target Milestone | Status |
|---|---|---|---|---|---|
| `ISS-01` | `MAJOR` | Law 4 / GPU | No clean-commit GPU qualification receipt (`G-01..G-07`) at current `0.8.1` `HEAD` | `M1 (0.8.1)` | `OPEN` |
| `ISS-02` | `MAJOR` | Law 1 | Refresh `docs/LAWS-STATUS.tsv` (stale `0.8.0` rows still list old `libvulkan` link & pre-split SHA) | `M1 (0.8.1)` | `CLOSED` |
| `ISS-03` | `MINOR` | UI / Agent | Left Agent panel (`Ctrl+I`, `sp_emit_agent_left`) still uses pre-overhaul flat styling; needs Lunar Bokeh alignment + docking at `y=52` | `M1 (0.8.1)` | `OPEN` |
| `ISS-04` | `MAJOR` | Perf (`ltx25`) | `ltx25-22b` DiT residency & `io-async-stage` async DMA overlap not yet merged/benchmarked | `M2 (0.9.0)` | `OPEN` |
| `ISS-05` | `MINOR` | Law 2 | `tests/*.sh` and `tools/report.sh` remain POSIX shell wrappers instead of Pure `.om` | `M2 (0.9.0)` | `OPEN` |
| `ISS-06` | `MINOR` | Law 3 | Formal UB & fail-closed negative-control audit across all CLI/UI/IPC/GPU entrypoints (`NOT_RUN`) | `M2 (0.9.0)` | `OPEN` |
| `ISS-07` | `INFO` | Air-Gap | Decide final disposition of CLI `--pull` (`/usr/bin/curl` in `src/08_agent.om`): keep opt-in or move to docs-only for 100% URL-free binaries | `M2 (0.9.0)` | `OPEN` |
| `ISS-08` | `INFO` | Post-1.0 | Standalone `omega-ui` extraction + `07_plat_drm.om` / `08_audio_alsa.om` + cross-OS `plat/<os>/` | `M4 (1.1.0+)` | `DEFERRED` |
