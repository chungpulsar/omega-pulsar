# SigmaPulsar Compatibility & Qualification Matrix

Status: Active contract tied to `release/CURRENT.tsv` (`1.0.0` candidate on `sigmapulsar-dev`).
Verdicts follow the 6 strict words (`PASS`, `FAIL`, `NOT_RUN`, `BLOCKED_HARDWARE`, `BLOCKED_OPERATOR`, `MISSING_IMPLEMENTATION`) plus `VISUALLY_VERIFIED` only after direct inspection of rendered outputs.

## Supported vs Fail-Closed Rejected

| Surface | Supported Subset | Explicitly Rejected (Fail-Closed) |
|---|---|---|
| **Host OS / Arch** | Linux x86-64 (static ELF, Wayland UI, Vulkan 1.1 GPU workers) | Non-x86-64 / non-Linux targets (`NOT_RUN`) |
| **Compiler** | Pure Omega `2.0.3` (`omc-x86_64`, SHA-256 pinned in `release/CURRENT.tsv`) | Unpinned compiler binaries or C/C++/CUDA/SRCL sources |
| **Dimensions (`--size`, `--init`)** | `64..4096` (multiples of 64), up to `9,437,184` px (9.4 MP) | Out-of-range, non-multiple-of-64, or `> 9.4 MP` → exits non-zero, writes zero output |
| **Steps (`--steps`)** | `1..100` (UI offers per-model `Draft` / `Balanced` / `Quality` pills + manual input) | `0` or `> 100` → exits non-zero |
| **Worker IPC (`worker_io.om`)** | Both 9-column and 10+-column TSV lines, `init=`, `frames=`, `fps=`, `audio=` | Empty output path or empty prompt (except unmasked `2×` upscale with `init`) → `ERR` |
| **Masked Edit (`is_edit=1`)** | PNG mask or `--region x,y,w,h`, crop-to-mask + 12 px feathered blend | `0` mask strokes in UI → rejected before worker spawn |
| **Upscale (`is_edit=2`)** | `2× Crisp` Catmull-Rom bicubic + 3×3 unsharp mask up to `4096×4096` (9.4 MP) | Target exceeding `4096` edge or `9.4 MP` → refused |

## Per-Model Workflow Qualification Status

> Host passes (`./build test`) are never reported as GPU qualification (`./build test-gpu`).

| Model Preset | Base Gen | Masked Edit | Image Ref (`--ref`) | `2× Crisp` Upscale | Animate (I2V) | Audio (`.wav`/MP4) |
|---|---|---|---|---|---|---|
| **`flux3-klein`** | `VISUALLY_VERIFIED` | `VISUALLY_VERIFIED` | `PASS` *(contrast tune in SM4)* | `VISUALLY_VERIFIED` | `NOT_RUN` *(still model)* | `NOT_RUN` *(still model)* |
| **`sdxl-turbo`** | `VISUALLY_VERIFIED` | `VISUALLY_VERIFIED` | `MISSING_IMPLEMENTATION` *(FLUX.3 only; hinted in UI)* | `VISUALLY_VERIFIED` | `NOT_RUN` *(still model)* | `NOT_RUN` *(still model)* |
| **`wan22-ti2v-5b`** | `PASS` *(full-step re-check in SM4)* | `NOT_RUN` *(video model)* | `MISSING_IMPLEMENTATION` | `NOT_RUN` *(video model)* | `PASS` *(frame-0 anchored; full-step re-check in SM4)* | `MISSING_IMPLEMENTATION` *(silent model; muted in UI)* |
| **`ltx25-22b`** | `FAIL` *(3D VAE fixed; DiT CFG + 3D RoPE in SM4)* | `NOT_RUN` *(video model)* | `MISSING_IMPLEMENTATION` | `NOT_RUN` *(video model)* | `FAIL` *(frame-0 + VAE fixed; DiT CFG + 3D RoPE in SM4)* | `PASS` *(24 kHz stereo `.wav` + MP4 mux verified)* |
