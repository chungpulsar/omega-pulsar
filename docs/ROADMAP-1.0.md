# SigmaPulsar Staged Roadmap (0.6.0 -> 0.7.0 -> 1.0.0)

Status: ACTIVE contract on `sigmapulsar-dev` (governed by [ADR-0001](adr/0001-worker-ipc-and-gates.md) and [ADR-0002](adr/0002-staged-release-and-hardware-contract.md)).
Nothing in this file is a release claim. A release is reached **only** when every milestone gate below records `PASS` (and in-scope GPU cases record `VISUALLY_VERIFIED` with an immutable `evidence/` receipt + read-only Hostile Review) at **one clean commit** (`dirty=0`).

## Evidence Ladder, Verdict Words & Hardware Contract

- **Lifecycle states:** `PROPOSED` -> `IMPLEMENTED` -> `EXERCISED` -> `QUALIFIED` -> `MERGED` -> `DEPLOYED`.
- **Verdict words:** `PASS`, `FAIL`, `NOT_RUN`, `BLOCKED_HARDWARE`, `BLOCKED_OPERATOR`, `MISSING_IMPLEMENTATION` (plus `VISUALLY_VERIFIED` only after direct inspection of rendered outputs).
- **Hard separation:** Host passes (`./build test`) are never reported as GPU qualification (`./build test-gpu`). Receipts under `evidence/` are append-only, name the exact commit, and refuse a dirty tree.
- **Single Qualified Hardware Target:** Linux x86-64 + Vulkan 1.1 on one `NVIDIA GeForce RTX 4090` (`24564 MiB` VRAM). All other GPUs, VRAM tiers, and multi-GPU setups are explicitly `NOT_RUN`.

## Staged Bounded Scope Contract

| Release | Includes (In Scope) | Explicitly Excludes (Out of Scope) | Required Release Gate |
|---|---|---|---|
| **`0.6.0`** *(Still Image Studio)* | 100% Pure-Omega `2.0.3` MIT codebase + 5-pillar governance + still-image presets: `sdxl-turbo` (base, mask, 2x upscale) & `flux3-klein` (base, `--ref`, mask, mask+ref, 2x upscale). Current Wayland UI frozen (bug/limit fixes only). | `wan22-ti2v-5b` & `ltx25-22b` explicitly marked `experimental` / `NOT_RUN`. No new models, no new UI features, no multi-GPU, no AI Refine tiled img2img. | `./build release-gate` `PASS`, `./build test` 9/9 `PASS`, `tests/gpu_receipt.sh --stills` clean-commit receipt `0 FAIL`, **8/8 `VISUALLY_VERIFIED`**, Hostile Review (`BLOCKER 0, MAJOR 0`), 6-section `RECEIPT.md`. |
| **`0.7.0`** *(Video & Audio Studio)* | Everything in `0.6.0` + `wan22-ti2v-5b` (T2V, I2V) & `ltx25-22b` (T2V, I2V with CFG + exact 3D RoPE + 24 kHz `.wav` audio, `spv2mp4` A/V export, UI scrub-synced playback). | No new models beyond the 4-model roster; no multi-GPU; no LoRA training; no Windows/macOS GPU drivers. | `./build release-gate` `PASS`, `./build test` `PASS`, `./build test-gpu` (`01..12`) clean-commit receipt `0 FAIL`, `0 NOT_RUN`, **12/12 `VISUALLY_VERIFIED`**, Hostile Review, `RECEIPT.md`. |
| **`1.0.0`** *(Frozen Contract)* | Full 4-model suite + frozen CLI/`--pipe` contract + warm-VRAM multi-job soak verification + reproducible static tarball verified on clean host. | Anything not explicitly added by a recorded ADR. | Clean-commit receipt `0 FAIL`, `0 NOT_RUN`, **12/12 `VISUALLY_VERIFIED`**, zero open `P0`/`P1` defects, Hostile Review, operator approval. |

## Milestones & Current Verified Status

| Milestone | Scope | Executable Acceptance Gate | Status |
|---|---|---|---|
| **SM1** | `release/CURRENT.tsv`, ADRs, `REVIEW-LESSONS.md`, `docs/LESSONS.tsv`, Pure-OM `tests/release_gate.om` + 16 shadow-copy mutants | `./build release-gate` + `tests/test_release_gate.sh` | `PASS` |
| **SM2** | Composed-binary positive + negative controls in `./build test` (9 suites incl. `WORKER_IPC_TEST`, `PIXEL_VERIFY_TEST`), `evidence/` immutability guard, pre-commit hook & CI | `./build test` (9/9 suites) | `PASS` |
| **SM3** | `tests/gpu_receipt.sh` (`--stills` and full 12-case modes), `tools/report.sh`, `RELEASE_LOCK`, and `evidence/FAILURE_LEDGER.tsv` | `./build report` + `tests/gpu_receipt.sh` | `IMPLEMENTED` *(GPU run `NOT_RUN`)* |
| **SM4-A (`0.6.0`)** | Qualify `sdxl-turbo` + `flux3-klein` (`01..08`, incl. `--ref` / `mask+ref` contrast & adherence), mint clean-commit GPU receipt, inspect 8/8 PNGs, Hostile Review | `tests/gpu_receipt.sh --stills` (`8/8 VISUALLY_VERIFIED`) | `NOT_RUN` |
| **SM4-B (`0.7.0`)** | Fix `ltx25-22b` DiT CFG + 3D RoPE + AdaLN, verify `wan22-ti2v-5b` at full steps (`8..16`), mint clean-commit GPU receipt (`01..12`), inspect 12/12 outputs, Hostile Review | `./build test-gpu` (`12/12 VISUALLY_VERIFIED`) | `NOT_RUN` |
| **SM5 (`1.0.0`)** | Warm-VRAM multi-job soak test, frozen CLI/`--pipe` audit, reproducible tarball clean-host verification, final Hostile Review & operator sign-off | `./build release` (`dirty=0`, `0 FAIL`, `0 NOT_RUN`) | `NOT_RUN` |
