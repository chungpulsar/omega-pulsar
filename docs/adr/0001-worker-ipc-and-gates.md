# ADR-0001: Worker IPC Contract, Negative-Control Gates & Immutable Receipts

- **Status:** Accepted (frozen for 1.0.0)
- **Context:** During the initial `1.0.0` release, several visual defects (`sdxl-turbo` empty prompt from col 8 vs col 9 drift, `Upscale 2×` mask-required error, Flux2 VAE odd `Cin=3` color inversion, FLUX.3 `--ref` noisy modulation, and LTX-2.5 3D VAE checkerboard) passed `RC=0` build/smoke checks and reached `public`, requiring a rollback to `0.5.0`.

## Decisions

1. **Strict Worker IPC Validation:**
   - All workers using `src/gpu/worker_io.om` must accept both legacy 9-column and extended 10+-column TSV lines without dropping prompts, and **must fail fast (`ERR`) on empty output path or empty prompt** (except unmasked `2×` upscale where `init` is provided).
   - UI job modes use an explicit 3-state enum (`0` = generate, `1` = masked edit requiring painted strokes, `2` = unmasked upscale/img2img), never an overloaded boolean.

2. **Negative-Control Rule:**
   - Every verification gate (`./build release-gate`, `./build test`) must include **negative-control mutants** (deliberately broken inputs that *must* fail). A gate that cannot fail on a known defect does not count as coverage.

3. **Commit-Bound, Append-Only Qualification Receipts (`evidence/`):**
   - `./build test-gpu` computes automated pixel, mask-preservation, upscale-fidelity, frame-0 I2V, MP4, and WAV invariants and writes `evidence/gpu-gate-<shortsha>.tsv` bound to `git_head`, `dirty=0`, and `omc_sha256`.
   - Files under `evidence/` are **append-only**: existing receipts are never modified, renamed, or deleted.
   - `./build release` runs `./build release-gate` and checks for a valid clean-commit receipt before packaging a public release.

4. **Machine-Generated Status Reporting (`./build report`):**
   - Release readiness reports are generated directly from `release/CURRENT.tsv` and `evidence/*.tsv` rather than hand-typed.
