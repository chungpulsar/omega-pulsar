# ADR-0005: Scope 0.7.0 Video Studio to Wan 2.2 TI2V-5B (Defer LTX-2.5 to Experimental)

- **Status:** Accepted (2026-12-28)
- **Owner:** OmegaPulsar maintainer
- **Location:** `docs/adr/0005-video-scope-wan22-first.md`
- **Relation to settled records:** Amends [ADR-0002](0002-staged-release-and-hardware-contract.md) `0.7.0` release scope and [ROADMAP-1.0.md](../ROADMAP-1.0.md).

## Context

`wan22-ti2v-5b` (Pure-Omega Vulkan 1.1 30-block DiT + UMT5-XXL GGUF SentencePiece Unigram Viterbi tokenizer + 3D Video VAE encoder & decoder + separated-timestep TI2V-5B I2V) now produces visually coherent, verified `.spv` -> `.mp4` outputs for both Text-to-Video (`09_wan_t2v`) and Image-to-Video (`10_wan_i2v`) on the single qualified RTX 4090 target.

By contrast, `ltx25-22b` (22B DiT + Gemma4 projector + 24 kHz audio) requires additional visual qualification and debugging. Holding `0.7.0` on `ltx25-22b` delays shipping verified Pure-Omega still + video generation (`sdxl-turbo`, `flux3-klein`, `wan22-ti2v-5b`) and the `omega-pulsar` rename.

## Decision

1. **`0.7.0` (Video Studio — Wan 2.2) Bounded Scope:**
   - Includes everything qualified in `0.6.0` (`sdxl-turbo` and `flux3-klein`, cases `01..08`) **plus** `wan22-ti2v-5b` T2V and I2V (`09_wan_t2v`, `10_wan_i2v`, Pure-Omega `bin/spv2mp4` export and `--verify`), gated by `tests/gpu_receipt.sh --wan22`.
   - Requires `0 FAIL` on `01..10`, **10/10 `VISUALLY_VERIFIED`**, `./build release-gate` `PASS`, `./build test` `PASS`, immutable clean-commit `evidence/` receipt, and read-only Hostile Review (`BLOCKER 0, MAJOR 0`).
2. **`ltx25-22b` Explicitly Deferred to Experimental (`NOT_RUN` in `0.7.0`):**
   - `ltx25-22b` remains in the 4-model preset roster (`models/ltx25-22b.tsv`) and `bin/omega-ltx25-worker` continues to build, but cases `11_ltx_t2v` and `12_ltx_i2v` are explicitly recorded as `NOT_RUN` (`experimental`) in `0.7.0` and deferred to `0.8.0` / post-`0.7.0` qualification.
3. **Zero Unverified Claims:**
   - `docs/COMPATIBILITY.md` and `README.md` must explicitly mark `ltx25-22b` as `experimental` / `NOT_RUN` until a clean-commit receipt verifies cases `11..12`.

## Consequences

- `tests/gpu_receipt.sh` gains a `--wan22` suite mode that runs cases `01..10` and explicitly logs `11_ltx_t2v` and `12_ltx_i2v` as `NOT_RUN`.
- `0.7.0` ships a clean, verified 3-model Pure-Omega image & video studio (`sdxl-turbo`, `flux3-klein`, `wan22-ti2v-5b`) without compromising governance or claiming unverified `ltx25-22b` output.
