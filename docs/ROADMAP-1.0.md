# OmegaPulsar Staged Roadmap (0.6.0 -> 0.7.0 -> 0.8.0 -> 0.9.0 -> 1.0.0)

Status: ACTIVE contract on `omega-pulsar-dev` (governed by [ADR-0001](adr/0001-worker-ipc-and-gates.md), [ADR-0002](adr/0002-staged-release-and-hardware-contract.md), [ADR-0003](adr/0003-hardening-and-rc-milestones.md), and [ADR-0005](adr/0005-video-scope-wan22-first.md)).
Nothing in this file is a release claim. A release is reached **only** when every milestone gate below records `PASS` (and in-scope GPU cases record `VISUALLY_VERIFIED` with an immutable `evidence/` receipt + read-only Hostile Review) at **one clean commit** (`dirty=0`).

## Evidence Ladder, Verdict Words & Hardware Contract

- **Lifecycle states:** `PROPOSED` -> `IMPLEMENTED` -> `EXERCISED` -> `QUALIFIED` -> `MERGED` -> `DEPLOYED`.
- **Verdict words:** `PASS`, `FAIL`, `NOT_RUN`, `BLOCKED_HARDWARE`, `BLOCKED_OPERATOR`, `MISSING_IMPLEMENTATION` (plus `VISUALLY_VERIFIED` only after direct inspection of rendered outputs).
- **Hard separation:** Host passes (`./build test`) are never reported as GPU qualification (`./build test-gpu`). Receipts under `evidence/` are append-only, name the exact commit, and refuse a dirty tree.
- **Single Qualified Hardware Target:** Linux x86-64 + Vulkan 1.1 on one `NVIDIA GeForce RTX 4090` (`24564 MiB` VRAM). All other GPUs, VRAM tiers, and multi-GPU setups are explicitly `NOT_RUN`.

## Staged Bounded Scope Contract

| Release | Includes (In Scope) | Explicitly Excludes (Out of Scope) | Required Release Gate |
|---|---|---|---|
| **`0.6.0`** *(Still Image Studio)* | 100% Pure-Omega `2.1.0` MIT codebase + 5-pillar governance + still-image presets: `sdxl-turbo` (base, mask, 2x upscale) & `flux3-klein` (base, `--ref`, mask, mask+ref, 2x upscale). Current Wayland UI frozen (bug/limit fixes only). | `wan22-ti2v-5b` & `ltx25-22b` explicitly marked `experimental` / `NOT_RUN`. No new models, no new UI features, no multi-GPU, no AI Refine tiled img2img. | `./build release-gate` `PASS`, `./build test` 9/9 `PASS`, `tests/gpu_receipt.sh --stills` clean-commit receipt `0 FAIL`, **8/8 `VISUALLY_VERIFIED`**, Hostile Review (`BLOCKER 0, MAJOR 0`), 6-section `RECEIPT.md`. |
| **`0.7.0`** *(Video Studio — Wan 2.2, per ADR-0005)* | Everything in `0.6.0` + `wan22-ti2v-5b` (T2V, I2V with separated-timestep DiT + 3D Video VAE encoder/decoder, `spv2mp4` MP4 export & `--verify`). | `ltx25-22b` explicitly deferred to `experimental` / `NOT_RUN` (moved to `0.8.0`). No new models beyond the 4-model roster; no multi-GPU; no LoRA training; no Windows/macOS GPU drivers. | `./build release-gate` `PASS`, `./build test` `PASS`, `tests/gpu_receipt.sh --wan22` (`01..10`) clean-commit receipt `0 FAIL`, **10/10 `VISUALLY_VERIFIED`** (`11..12` `NOT_RUN`), Hostile Review, `RECEIPT.md`. |
| **`0.8.0`** *(Hardening, Supply-Chain & Studio Polish)* | Model weight SHA-256 pinning in `models/*.tsv` for `--pull` (+ tampered-weight mutant), warm-VRAM multi-job `--pipe` soak across all 4 models, Studio UI limit guardrails & cancel polish, `bench/HISTORY.tsv` 12-case baseline on RTX 4090. | No new models beyond the 4-model roster; no multi-GPU; no AI Refine tiled img2img. | `./build release-gate` `PASS`, `./build test` `PASS` (incl. weight-SHA mutant + soak), `./build test-gpu` `0 FAIL` / `0 NOT_RUN` (`12/12 VISUALLY_VERIFIED`), Hostile Review (`BLOCKER 0, MAJOR 0`). |
| **`0.9.0`** *(1.0.0 Release Candidate — Contract Freeze)* | Freeze CLI flags, `--agent` blocks, `--pipe` protocol, `recipes.tsv`, and `models/*.tsv` schemas; reproducible static tarball clean-host smoke test; full `1.0.0` Hostile Review dress rehearsal + `RECEIPT.md` + `SHA256SUMS.txt`. | **Strict feature freeze:** zero new features, zero new UI controls, zero model changes — only `BLOCKER`/`MAJOR` fixes from Hostile Review. | Clean-commit `./build release` (`dirty=0`, `0 FAIL`, `0 NOT_RUN`, `12/12 VISUALLY_VERIFIED`), clean-host tarball smoke test `PASS`, Hostile Review `BLOCKER 0 / MAJOR 0`. |
| **`1.0.0`** *(Frozen Contract Promotion)* | Exact `0.9.0` code and contracts promoted with zero feature churn (version bump + final clean-commit receipt + operator sign-off). | Any unverified change. | Final clean-commit receipt + `./build release` + operator confirmation before `public` push. |

## Milestones & Current Verified Status

| Milestone | Scope | Executable Acceptance Gate | Status |
|---|---|---|---|
| **SM1** | `release/CURRENT.tsv`, ADRs (`0001..0003`), `REVIEW-LESSONS.md`, `docs/LESSONS.tsv`, Pure-OM `tests/release_gate.om` + 16 shadow-copy mutants | `./build release-gate` + `tests/test_release_gate.sh` | `PASS` |
| **SM2** | Composed-binary positive + negative controls in `./build test` (9 suites incl. `WORKER_IPC_TEST`, `PIXEL_VERIFY_TEST`), `evidence/` immutability guard, pre-commit hook & CI | `./build test` (9/9 suites) | `PASS` |
| **SM3** | `tests/gpu_receipt.sh` (`--stills` and full 12-case modes), `tools/report.sh`, `RELEASE_LOCK`, and `evidence/FAILURE_LEDGER.tsv` | `./build report` + `tests/gpu_receipt.sh` | `PASS` |
| **SM4-A (`0.6.0`)** | Qualify `sdxl-turbo` + `flux3-klein` (`01..08`, incl. `--ref` / `mask+ref` contrast & adherence), mint clean-commit GPU receipt, inspect 8/8 PNGs, Hostile Review | `tests/gpu_receipt.sh --stills` (`8/8 VISUALLY_VERIFIED`, `evidence/gpu-gate-61820b4.ab577a813f44.tsv`) | `PASS` |
| **SM4-B (`0.7.0`)** | Qualify `wan22-ti2v-5b` T2V & I2V (`09..10` at 12 steps, `ADR-0005` deferring `ltx25-22b` to `experimental`/`NOT_RUN`), mint clean-commit GPU receipt (`01..10`), inspect 10/10 outputs, Hostile Review | `tests/gpu_receipt.sh --wan22` (`10/10 VISUALLY_VERIFIED`, `evidence/gpu-gate-bccae14.2bab8b5381bb.tsv`, `11..12 NOT_RUN`) | `PASS` |
| **SM5-A (`0.8.0`)** | `--pull` weight SHA-256 pinning + mutant, warm-VRAM 4-model soak, UI limit guardrails, `bench/HISTORY.tsv` 12-case baseline | `./build test` + `./build test-gpu` (`12/12 VISUALLY_VERIFIED`) | `NOT_RUN` |
| **SM5-B (`0.9.0`)** | Feature/contract freeze, deterministic tarball clean-host smoke test, full Hostile Review (`BLOCKER 0, MAJOR 0`), 6-section `RECEIPT.md` + `SHA256SUMS.txt` | `./build release` (`dirty=0`, `0 FAIL`, `0 NOT_RUN`) | `NOT_RUN` |
| **SM6 (`1.0.0`)** | Zero-churn promotion of `0.9.0` -> `1.0.0`, final clean-commit receipt, operator approval, `public` release | `./build release` + operator sign-off | `NOT_RUN` |
