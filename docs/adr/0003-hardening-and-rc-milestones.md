# ADR-0003: Hardening (0.8.0) & Release Candidate (0.9.0) Milestones

- **Status:** Accepted (2026-12-28)
- **Owner:** SigmaPulsar maintainer
- **Location:** `docs/adr/0003-hardening-and-rc-milestones.md`
- **Relation to settled records:** Amends ADR-0002; expands the staged ladder in `docs/ROADMAP-1.0.md` between `0.7.0` and `1.0.0`.

## Context

ADR-0002 established `0.6.0` (Still Image Studio) and `0.7.0` (Video & Audio Studio) before `1.0.0`. Several mandatory hardening and release-readiness disciplines in `docs/ENGINEERING-HANDBOOK.md` (§4.4, §5, §6.2, §6.4, §6.6, §7.3–7.4) — weight SHA-256 supply-chain verification, warm-VRAM cross-model soak testing, UI limit guardrails deferred from the `0.6.0` UI freeze, benchmark baselines, and a feature-frozen clean-host Release Candidate — should be qualified in dedicated pre-`1.0.0` milestones rather than bundled directly into the `1.0.0` tag.

## Decision

1. **`0.8.0` (Hardening, Supply-Chain & Studio Polish):**
   - **Model Weight SHA-256 Pinning (§6.6.3):** Pin `.gguf` and `.safetensors` SHA-256 digests in `models/*.tsv` so `./sigmapulsar --pull` fails closed on corrupt or tampered weights (paired with a negative-control mutant).
   - **Warm-VRAM Multi-Job Soak (§6.6.2):** Automated `--pipe` soak switching across all 4 models (`sdxl-turbo`, `flux3-klein`, `wan22-ti2v-5b`, `ltx25-22b`), verifying zero cross-job state-bleed, clean cancel, and clean VRAM release.
   - **Studio UI Guardrails:** Add explicit UI resolution/MP/step/frame limit guards, fail-closed error banners, and responsive cancel (without adding new models).
   - **Benchmark Baseline (§6.2 & §4.4):** Populate `bench/HISTORY.tsv` for all 12 GPU cases on the single qualified `NVIDIA GeForce RTX 4090` (`24564 MiB`) with per-case anti-aggregate-cheat regression checks.
2. **`0.9.0` (1.0.0 Release Candidate — Contract & Feature Freeze):**
   - **Interface & Schema Freeze (§1.2):** Lock CLI flags, `--agent` plain-text blocks, `--pipe` protocol, `recipes.tsv` schema, and `models/*.tsv` format. Zero new features or breaking changes allowed after `0.9.0`.
   - **Reproducible Static Tarball Verification (§7.3–7.4):** Build deterministic tarball via `./build release`, verify zero local home-directory paths via `strings`, and smoke-test extraction in a clean environment.
   - **Full `1.0.0` Dress Rehearsal (§5 & §6.4):** Complete read-only Hostile Review (`BLOCKER 0, MAJOR 0`), 6-section `RECEIPT.md`, and single-authoritative-row `SHA256SUMS.txt`.
3. **`1.0.0` (Frozen Contract Promotion):**
   - Promotes the exact `0.9.0` code and contracts with zero feature churn (version bump + final clean-commit GPU receipt + operator sign-off).

## Ordering Rules

- `0.8.0` work does not begin until `0.7.0` (`SM4-B`) records `12/12 VISUALLY_VERIFIED` with an immutable clean-commit receipt.
- `0.9.0` enters strict feature freeze: only `BLOCKER`/`MAJOR` defects surfaced by clean-host verification or Hostile Review may be fixed before promoting to `1.0.0`.

## Consequences

- `docs/ROADMAP-1.0.md` tracks the complete 5-stage ladder (`0.6.0 -> 0.7.0 -> 0.8.0 -> 0.9.0 -> 1.0.0`).
- `tests/release_gate.om` verifies `docs/adr/0003-hardening-and-rc-milestones.md` existence and zero local-path leaks.
