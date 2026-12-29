# ADR-0006: Two-Model Prompt-Only Reset (`0.8.0-dev`)

- **Status:** Accepted (2026-12-29)
- **Owner:** OmegaPulsar maintainer
- **Location:** `docs/adr/0006-two-model-prompt-only-reset.md`
- **Relation to settled records:** Supersedes [ADR-0005](0005-video-scope-wan22-first.md) and updates [ADR-0002](0002-staged-release-and-hardware-contract.md) and [ROADMAP-1.0.md](../ROADMAP-1.0.md) for `0.8.0-dev`.

## Context

Maintaining four independent model families (`sdxl-turbo`, `flux3-klein`, `wan22-ti2v-5b`, `ltx25-22b`), a CPU fallback worker (`omega-sd-worker`), and image-editing pipelines (masking, init/region inpainting, image reference conditioning, LoRA loading, and 2x upscaling) across Pure-Omega GPU workers and the Wayland UI spreads verification and kernel optimization thin.

The `v0.7.0-full` git tag preserves the complete 4-model + CPU-fallback + mask/edit/ref/lora/upscale history. For `0.8.0-dev`, OmegaPulsar resets its active model roster and build targets to a focused, prompt-generation-only studio built around two modern architectures:

1. **`flux3-klein` (`models/flux3-klein.tsv`)** — FLUX.3 Image Klein Text-to-Image + `--ref` (`bin/omega-flux3-worker`).
2. **`moss-image-sft` (`models/moss-image-sft.tsv`)** — Text-to-Image (`bin/omega-moss-worker`).
3. **`ltx25-22b` (`models/ltx25-22b.tsv`)** — LTX-2.5 22B Distilled Text-to-Video + audio (`bin/omega-ltx25-worker`).

## Decision

1. **Pin Three Prompt-Only Models (Updated from 2-Model Reset on `0.7.0`):**
   - `flux3-klein` is restored as the 3rd pinned prompt-only model (`models/flux3-klein.tsv`, `src/gpu/flux3_vk.om`, `src/gpu/flux3_worker.om`, `src/gpu/qwen3_vk.om`, `bin/omega-flux3-worker`) alongside `moss-image-sft` and `ltx25-22b`.
   - `release/CURRENT.tsv` sets `release_version` to `0.7.0`, `cli_version_line` to `omegapulsar 0.7.0`, and `presets` to `flux3-klein,moss-image-sft,ltx25-22b`.
   - `models/flux3-klein.tsv`, `models/moss-image-sft.tsv`, and `models/ltx25-22b.tsv` form the active preset roster (`tests/release_gate.om`, `tests/test_release_gate.sh`).
2. **Retain Retired Workers Cleanup & Active 3-Worker Targets:**
   - Remove `src/gpu/sdxl_vk.om`, `src/gpu/wan22_vk.om`, `src/gpu/wan22_vae.om`, `src/gpu/wan22_worker.om`, `src/gpu/umt5_vk.om`, and prebuilt `bin/omega-vk-worker`, `bin/omega-wan22-worker`, and `bin/omega-sd-worker`.
   - `./build gpu-workers` builds `bin/omega-flux3-worker`, `bin/omega-moss-worker`, and `bin/omega-ltx25-worker`.
   - Remove `vk-worker`, `wan22-worker`, and `cpu-worker` targets from `build.om` (keep `flux3-worker`, `moss-worker`, and `ltx25-worker`).
3. **Prompt-Generation-Only Scope:**
   - Retire SDXL, FLUX.3, Wan 2.2, CPU-fallback, and mask/edit/ref/lora/upscale workflows from active `0.8.0-dev` development (historical code remains tagged at `v0.7.0-full`).
   - Preserve `evidence/` receipts as append-only historical records without modification.

## Consequences

- `build.om`, `src/UNITS.tsv`, `tests/cli_contract_test.om`, `tests/release_gate.om`, and `tests/test_release_gate.sh` track the 3-preset (`flux3-klein`, `moss-image-sft`, `ltx25-22b`), 3-GPU-worker contract cleanly.
- Future Phase 2/3 work implements and verifies the `moss-image-sft` (`moss_vk.om`, `qwen35_vk.om`, `moss_tok.om`) and `ltx25-22b` Distilled Pure-Omega Vulkan pipelines.
