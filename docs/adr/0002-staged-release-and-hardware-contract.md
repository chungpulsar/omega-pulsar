# ADR-0002: Staged Release Ladder (0.6.0 -> 0.7.0 -> 1.0.0) & Single-GPU Hardware Contract

- **Status:** Accepted (2026-12-28)
- **Owner:** OmegaPulsar maintainer
- **Location:** `docs/adr/0002-staged-release-and-hardware-contract.md`
- **Relation to settled records:** Follows ADR-0001; refines release milestones in `docs/ROADMAP-1.0.md` and `docs/COMPATIBILITY.md`.

## Context

After rolling back the premature `1.0.0` release on `public` to `0.5.0` (`16bbc30`) and instituting the 5-pillar governance system, an honest audit at `dc5872e` showed:

1. Host tests (`./build test` 9/9 `PASS`) and governance (`./build release-gate` `PASS`, `15/15` mutants) are solid, but `./build test-gpu` is `NOT_RUN` at clean `HEAD` (zero immutable GPU receipts in `evidence/`).
2. Still-image workflows (`sdxl-turbo`, `flux3-klein`) are close to full visual qualification, whereas video/audio workflows (`wan22-ti2v-5b`, `ltx25-22b` DiT CFG + 3D RoPE) require dedicated engineering before they can pass visual inspection.
3. This project has **one** local test GPU (`NVIDIA GeForce RTX 4090`, `24564 MiB` VRAM, Linux x86-64 Vulkan 1.1). Claiming untested GPUs or other VRAM tiers violates §1.5 (Zero Aspirational Documentation).
4. `release/CURRENT.tsv`, `src/01_rt.om`, and `README.md` still carried `1.0.0` before qualification.

## Decision

1. **Staged Release Ladder (0.5.0 -> 0.6.0 -> 0.7.0 -> 1.0.0):**
   - **`0.6.0` (Still Image Studio):** Qualifies 100% Pure-Omega `2.0.3` MIT core + governance + still-image presets (`sdxl-turbo`, `flux3-klein`; cases `01..08` in `tests/gpu_receipt.sh --stills`) with `0 FAIL` and `8/8 VISUALLY_VERIFIED`. Video presets (`wan22-ti2v-5b`, `ltx25-22b`) are explicitly documented as `experimental` / `NOT_RUN` in `0.6.0`.
   - **`0.7.0` (Video & Audio Studio):** Qualifies all 4 presets (`01..12` in `tests/gpu_receipt.sh`) including `wan22-ti2v-5b` (T2V/I2V) and `ltx25-22b` (T2V/I2V + 24 kHz `.wav` + `spv2mp4` A/V mux + UI playback) with `0 FAIL`, `0 NOT_RUN`, and `12/12 VISUALLY_VERIFIED`.
   - **`1.0.0` (Frozen Contract):** Declared only after all 4 models, warm-VRAM multi-job soak tests, CLI/`--pipe` contracts, and reproducible static packaging pass clean-commit qualification with zero open `P0`/`P1` defects.
2. **Frozen 4-Model Roster & `0.6.0` UI Freeze:**
   - The 4-model roster (`sdxl-turbo`, `flux3-klein`, `wan22-ti2v-5b`, `ltx25-22b`) is frozen through `1.0.0`; no new models are added until post-`1.0.0` or a superseding ADR.
   - Studio UI scope is frozen for `0.6.0` (only bug fixes and limit guards surfaced by visual qualification).
3. **Single-GPU Hardware Contract:**
   - The **only** qualified hardware target is Linux x86-64 + Vulkan 1.1 on a single `NVIDIA GeForce RTX 4090` (`24564 MiB` VRAM).
   - Every other GPU vendor, VRAM tier, or multi-GPU configuration is explicitly recorded as `NOT_RUN`.
4. **Pre-Release Hostile Review & Receipt Gate:**
   - Before pushing any `0.6.0`, `0.7.0`, or `1.0.0` release tag to `public`, a read-only Hostile Review (`BLOCKER 0, MAJOR 0`) and a 6-section `RECEIPT.md` + `SHA256SUMS.txt` must be completed at the exact clean release commit.
5. **De-Aspiration Rule:**
   - Active development on `origin` (`omega-pulsar-dev`) uses `0.6.0-dev` in `release/CURRENT.tsv`, `src/01_rt.om`, and `README.md`, enforced by `tests/release_gate.om` and negative-control mutants.

## Ordering Rules

- No GPU worker code changes for `0.6.0` begin until this ADR, `release/CURRENT.tsv` (`0.6.0-dev`), `docs/ROADMAP-1.0.md`, `docs/COMPATIBILITY.md` (all unbacked GPU verdicts reset to `NOT_RUN`), and `tests/release_gate.om` (`cli_version_line` check + Mutant 16) pass `./build release-gate` and `./build test` on `origin`.
- No push to `public` occurs until the target release's immutable GPU receipt (`evidence/gpu-gate-<sha>.<hash>.tsv`), visual inspection, Hostile Review, and explicit operator confirmation are complete.

## Consequences

- `tests/gpu_receipt.sh` supports `--stills` (qualifying cases `01..08` and explicitly recording `09..12` as `NOT_RUN`) in addition to the full 12-case run.
- `docs/COMPATIBILITY.md` can never display `PASS` or `VISUALLY_VERIFIED` for any GPU cell unless an immutable receipt in `evidence/` proves it at the audited commit.
