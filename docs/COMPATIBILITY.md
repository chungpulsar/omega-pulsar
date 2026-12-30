# OmegaPulsar Compatibility & Qualification Matrix

Status: Active `1.0.0` contract tied to `release/CURRENT.tsv` (`1.0.0` on `omega-pulsar`, governed by [ADR-0002](adr/0002-staged-release-and-hardware-contract.md), [ADR-0003](adr/0003-hardening-and-rc-milestones.md), [ADR-0006](adr/0006-two-model-prompt-only-reset.md), and [ADR-0007](adr/0007-v1-schema-and-cli-contract-freeze.md)).
Verdicts follow the 6 strict words (`PASS`, `FAIL`, `NOT_RUN`, `BLOCKED_HARDWARE`, `BLOCKED_OPERATOR`, `MISSING_IMPLEMENTATION`) plus `VISUALLY_VERIFIED` only after direct inspection of rendered outputs backed by an immutable receipt in `evidence/`.

## Shipped `1.0.0` Static Binaries (`7/7` Pure-Omega ELFs)

All 7 shipped executables are compiled from 100% Pure Omega with pinned `omc 2.1.4` (`sha256: 8920a077...`), link **zero userspace shared libraries** (`ldd`: `not a dynamic executable`), contain **zero network URLs or `AF_INET` sockets**, and leak **zero local home-directory paths**:

| Binary | Size | Kernel / IPC Boundary | Gate Status |
|---|---:|---|---|
| `omegapulsar` | `110 KB` | POSIX `pipe`/`fork`/`execve`, file I/O, `/dev/urandom` | `PASS` (`CLI_CONTRACT_TEST`, `AGENT_PIPE_TEST`, `UB_AUDIT_TEST`) |
| `omegapulsar-ui` | `502 KB` | Local `AF_UNIX` Wayland (`wl_shm`) + PipeWire/Pulse WAV | `PASS` (`UI_OFFSCREEN_TEST`, `CLI_CONTRACT_TEST`, `UB_AUDIT_TEST`) |
| `omegapulsar-drm` | `521 KB` | Direct `/dev/dri/card*` DRM/KMS + `/dev/input/event*` `evdev` + `/dev/snd/pcmC*D*p` ALSA (`0` socket syscalls) | `PASS` (`HOST_VERIFIED`: `--offscreen` + ELF `SYS_SOCKET`/`SYS_CONNECT` scan; live VT takeover `NOT_RUN`) |
| `omegapulsar-rec` | `630 KB` | Offscreen UI + ITU-T H.264 + ISO AAC-LC `.mp4` writer (`0` sockets) | `PASS` (`UB_AUDIT_TEST`, `ffprobe`/decode verified) |
| `bin/spv2mp4` | `86 KB` | File-only `SPV1` (+ `.wav`) → ISO BMFF H.264 + FLAC muxer & `oMGa` `--verify` | `PASS` (`SPV_CODEC_TEST`, `MP4_READ_TEST`, `UB_AUDIT_TEST`) |
| `bin/omega-flux3-worker` | `560 KB` | Direct `/dev/nvidiactl`, `/dev/nvidia0`, `/dev/nvidia-uvm` (`sm_89` NVRM/QMDv3/SASS) | `VISUALLY_VERIFIED` (`PURE_OMEGA_TEST`, RTX 4090 `G-01..G-05`, `G-08`) |
| `bin/omega-ltx25-worker` | `533 KB` | Direct `/dev/nvidiactl`, `/dev/nvidia0`, `/dev/nvidia-uvm` (`sm_89` NVRM/QMDv3/SASS) | `VISUALLY_VERIFIED` (`PURE_OMEGA_TEST`, RTX 4090 `G-07`, `G-08`) |

## Hardware Qualification Scope

| Hardware / OS Surface | Status | Evidence / Notes |
|---|---|---|
| **Linux x86-64 Host (CLI, Wayland UI, `--offscreen` DRM, H.264+AAC recorder, codecs, IPC, governance)** | `PASS` | `./build test` (incl. `UB_AUDIT_TEST PASS checks=127`, `OS_CROSS_COMPILE_TEST 3/3`) + `./build release-gate` (`checks=17`, `mutants=16/16`) + `unshare --net` air-gapped tarball smoke (`G-09`) |
| **Single `NVIDIA GeForce RTX 4090` (`24564 MiB` VRAM, Ada Lovelace `sm_89`, NVIDIA Open Kernel Module `620.85.02`)** | `VISUALLY_VERIFIED` *(flux3-klein + ltx25-22b)* | `143.24 TFLOPs` Tensor-Core SASS, `PURE_OMEGA_VK_GEMM` (`0 ULP`), `flux3-klein` (`512²` `0.94s` warm / `3.02s` cold, `1024²` `2.99s` warm; `t2i`, `--ref`, mask, mask+ref, `--neg` Auto-CFG, `2x` upscale), `ltx25-22b` (`3.41s` warm / `10.75s` cold T2V & I2V + stereo `.wav` + `spv2mp4 --verify`), warm-VRAM soak `ZERO_XID` (`G-01..G-05`, `G-07..G-09`) |
| **Direct Linux DRM/KMS + `evdev` + raw ALSA PCM (`omegapulsar-drm`)** | `PASS` *(Host)* / `NOT_RUN` *(Live VT)* | `HOST_VERIFIED` via `./omegapulsar-drm --offscreen`, `UB_AUDIT_TEST`, and ELF machine-code zero-socket audit (`CLI_CONTRACT_TEST`); live physical VT console takeover & hardware ALSA DAC scanout `NOT_RUN` on shared desktop session |
| **LoRA Adapter Weight Injection (`G-06`, `models/lora/*.safetensors\|*.gguf`)** | `BLOCKED_HARDWARE` | No local LoRA adapter checkpoint present in `models/lora/` on qualification host; `--lora` path/weight fail-closed parser & UI picker boundaries `PASS` in `UB_AUDIT_TEST` |
| **All other GPUs (`sm_80`, `sm_86`, `sm_90`, `sm_120`, AMD, Intel), VRAM tiers (12–16 GB, 32 GB+), or multi-GPU** | `NOT_RUN` | Direct NVRM/QMDv3.00/SASS backend targets Ada `sm_89` exclusively; zero claims or guarantees on other silicon |
| **Non-Linux / Non-x86-64 targets** | `NOT_RUN` | Out of scope for `1.0.0` (`OS_CROSS_COMPILE_TEST` checks `x86linux`/`a64linux`/`a64macos` compiler emission only) |

## Supported vs Fail-Closed Rejected (`ADR-0007` & `UB_AUDIT_TEST`)

| Surface | Supported Subset | Explicitly Rejected (Fail-Closed, `0` Corrupt Bytes) |
|---|---|---|
| **Compiler & Supply Chain** | Pure Omega `2.1.4` (`omc-x86_64`, SHA-256 pinned in `release/CURRENT.tsv`), 100% air-gapped | Unpinned compiler, C/C++/CUDA/SRCL sources, removed `--pull`, or any `http://`/`https://` URL |
| **Dimensions (`--size`, `--init`)** | `64..4096` (multiples of `64`), up to `9,437,184` px (`9.4 MP`); presets clamp to `max_w × max_h` | Out-of-range, non-multiple-of-64, `> 9.4 MP`, or truncated/non-PNG `--init`/`--ref`/`--mask` -> non-zero exit |
| **Steps / CFG / Seed / Batch** | `--steps 1..100`, `--cfg 0.0..30.0`, `--seed 0..2147483647`, `--n 1..16`, `--frames 1..256`, `--fps 1..60` | `0`, negative, `NaN`, malformed decimals (`1.`, `.5`), or overflow -> non-zero exit |
| **Worker IPC (`worker_io.om`)** | Frozen 9-column and 10+-column TSV lines (`ADR-0007 §2.3`), per-job state reset | Truncated TSV, empty output path, or whitespace-only prompt (without `init`) -> `ERR` |
| **Masked Edit (`is_edit=1`)** | Verified PNG mask or `--region x,y,w,h` (`w,h >= 1`), crop-to-mask + 12 px feathered blend | `0` mask strokes in UI or `0`-area region -> rejected before worker spawn |
| **Upscale (`is_edit=2`)** | `Make Sharp` (`2x`) unmasked `--init` up to `4096` edge / `9.4 MP` | Target exceeding `4096` edge or `9.4 MP` -> refused |
| **Recorder & Muxer (`omegapulsar-rec`, `spv2mp4`)** | Even `320..1920 × 240..1080`, `1..60` fps, validated `SPV1`/WAV, `oMGa` `--verify` | Odd dimensions, unknown script commands, corrupt `SPV1`/WAV, or 1-bit `mdat` tamper -> `VERIFY FAIL` / exit `1..2` |

## Per-Model Workflow Qualification Status (`1.0.0` Frozen 2-Preset Roster)

> Host passes (`./build test`) are never reported as GPU qualification (`./build test-gpu`). Legacy `0.6.0`/`0.7.0` presets (`sdxl-turbo`, `wan22-ti2v-5b`) were retired at tag `v0.7.0-full` per [ADR-0006](adr/0006-two-model-prompt-only-reset.md).

| Model Preset | Base Gen (`T2I` / `T2V`) | Masked Edit | Image Ref (`--ref`) | Negative + Auto-CFG | `2x` Upscale | LoRA (`models/lora/`) | Animate (`I2V`) | Audio (`.wav`/MP4) |
|---|---|---|---|---|---|---|---|---|
| **`flux3-klein`** | `VISUALLY_VERIFIED` (`512²` `0.94s`, `1024²` `2.99s` warm) | `VISUALLY_VERIFIED` *(mask & mask+ref)* | `VISUALLY_VERIFIED` | `VISUALLY_VERIFIED` *(`1.0 → 2.5` A/B)* | `VISUALLY_VERIFIED` | `BLOCKED_HARDWARE` *(no local LoRA file; parser `PASS`)* | `MISSING_IMPLEMENTATION` *(still model; routes to `ltx25-22b`)* | `MISSING_IMPLEMENTATION` *(still model)* |
| **`ltx25-22b`** | `VISUALLY_VERIFIED` *(`512×320` 9f T2V)* | `MISSING_IMPLEMENTATION` *(video model)* | `MISSING_IMPLEMENTATION` *(video model)* | `MISSING_IMPLEMENTATION` *(distilled `cfg 1.0`)* | `MISSING_IMPLEMENTATION` *(video model)* | `MISSING_IMPLEMENTATION` *(video model)* | `VISUALLY_VERIFIED` *(`3.41s` warm / `10.75s` cold)* | `VISUALLY_VERIFIED` *(24 kHz stereo `.wav` + `spv2mp4 --verify`)* |
