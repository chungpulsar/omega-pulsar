# OmegaPulsar Compatibility & Qualification Matrix

Status: Active contract tied to `release/CURRENT.tsv` (`0.6.0` on `omega-pulsar-dev`, governed by [ADR-0002](adr/0002-staged-release-and-hardware-contract.md); clean-commit stills receipt: `evidence/gpu-gate-61820b4.ab577a813f44.tsv`).
Verdicts follow the 6 strict words (`PASS`, `FAIL`, `NOT_RUN`, `BLOCKED_HARDWARE`, `BLOCKED_OPERATOR`, `MISSING_IMPLEMENTATION`) plus `VISUALLY_VERIFIED` only after direct inspection of rendered outputs backed by an immutable receipt in `evidence/`.

## Hardware Qualification Scope

| Hardware / OS Surface | Status | Evidence / Notes |
|---|---|---|
| **Linux x86-64 Host (CLI, Wayland UI, codecs, IPC, governance)** | `PASS` | `./build test` (10/10 suites) + `./build release-gate` (`checks=17`, `mutants=16/16`) |
| **Single `NVIDIA GeForce RTX 4090` (`24564 MiB` VRAM, Vulkan 1.1)** | `VISUALLY_VERIFIED` *(stills)* | Clean-commit receipt `evidence/gpu-gate-61820b4.ab577a813f44.tsv` (`01..08` `VISUALLY_VERIFIED`; `09..12` video `NOT_RUN` until `0.7.0`) |
| **All other GPUs, VRAM tiers (12-16 GB, 32 GB+), or multi-GPU** | `NOT_RUN` | Not available on test host; zero claims or guarantees |
| **Non-Linux / Non-x86-64 targets** | `NOT_RUN` | Out of scope for `0.6.0`..`1.0.0` |

## Supported vs Fail-Closed Rejected

| Surface | Supported Subset | Explicitly Rejected (Fail-Closed) |
|---|---|---|
| **Compiler** | Pure Omega `2.1.0` (`omc-x86_64`, SHA-256 pinned in `release/CURRENT.tsv`) | Unpinned compiler binaries or C/C++/CUDA/SRCL sources |
| **Dimensions (`--size`, `--init`)** | `64..4096` (multiples of 64), up to `9,437,184` px (9.4 MP) | Out-of-range, non-multiple-of-64, or `> 9.4 MP` -> exits non-zero, writes zero output |
| **Steps (`--steps`)** | `1..100` (UI offers per-model `Draft` / `Balanced` / `Quality` pills + manual input) | `0` or `> 100` -> exits non-zero |
| **Worker IPC (`worker_io.om`)** | Both 9-column and 10+-column TSV lines, `init=`, `frames=`, `fps=`, `audio=` | Empty output path or empty prompt (except unmasked `2x` upscale with `init`) -> `ERR` |
| **Masked Edit (`is_edit=1`)** | PNG mask or `--region x,y,w,h`, crop-to-mask + 12 px feathered blend | `0` mask strokes in UI -> rejected before worker spawn |
| **Upscale (`is_edit=2`)** | `2x Crisp` Catmull-Rom bicubic + 3x3 unsharp mask up to `4096x4096` (9.4 MP) | Target exceeding `4096` edge or `9.4 MP` -> refused |

## Per-Model Workflow Qualification Status

> Host passes (`./build test`) are never reported as GPU qualification (`./build test-gpu`). Every GPU cell remains `NOT_RUN` until an immutable clean-commit receipt exists in `evidence/` and outputs are directly inspected (`VISUALLY_VERIFIED`).

| Model Preset | Target Milestone | Base Gen | Masked Edit | Image Ref (`--ref`) | `2x Crisp` Upscale | Animate (I2V) | Audio (`.wav`/MP4) |
|---|---|---|---|---|---|---|---|
| **`flux3-klein`** | `0.6.0` (Stills) | `VISUALLY_VERIFIED` | `VISUALLY_VERIFIED` | `VISUALLY_VERIFIED` | `VISUALLY_VERIFIED` | `MISSING_IMPLEMENTATION` *(still model)* | `MISSING_IMPLEMENTATION` *(still model)* |
| **`sdxl-turbo`** | `0.6.0` (Stills) | `VISUALLY_VERIFIED` | `VISUALLY_VERIFIED` | `MISSING_IMPLEMENTATION` *(FLUX.3 only; hinted in UI)* | `VISUALLY_VERIFIED` | `MISSING_IMPLEMENTATION` *(still model)* | `MISSING_IMPLEMENTATION` *(still model)* |
| **`wan22-ti2v-5b`** | `0.7.0` *(experimental in 0.6.0)* | `NOT_RUN` | `MISSING_IMPLEMENTATION` *(video model)* | `MISSING_IMPLEMENTATION` | `MISSING_IMPLEMENTATION` *(video model)* | `NOT_RUN` | `MISSING_IMPLEMENTATION` *(silent model; muted in UI)* |
| **`ltx25-22b`** | `0.7.0` *(experimental in 0.6.0)* | `NOT_RUN` | `MISSING_IMPLEMENTATION` *(video model)* | `MISSING_IMPLEMENTATION` | `MISSING_IMPLEMENTATION` *(video model)* | `NOT_RUN` | `NOT_RUN` *(24 kHz stereo `.wav` + MP4 mux; awaiting receipt)* |
