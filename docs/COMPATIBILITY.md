# OmegaPulsar Compatibility & Qualification Matrix

Status: Active `1.1.0` shipped baseline (`release/CURRENT.tsv`) plus `1.2.0`+ additions (`8–24 GB` VRAM streaming, `--check`, `--vram`, `--backend`, `--audio-only`, Pure-Omega DSP audio mastering & `bin/auto-tune`, and all-4-vendors direct-to-silicon foundations), keeping frozen `1.0.0` CLI/IPC/TSV schemas ([ADR-0002](adr/0002-staged-release-and-hardware-contract.md), [ADR-0003](adr/0003-hardening-and-rc-milestones.md), [ADR-0006](adr/0006-two-model-prompt-only-reset.md), and [ADR-0007](adr/0007-v1-schema-and-cli-contract-freeze.md)).
Verdicts follow the 6 strict words (`PASS`, `FAIL`, `NOT_RUN`, `BLOCKED_HARDWARE`, `BLOCKED_OPERATOR`, `MISSING_IMPLEMENTATION`) plus `VISUALLY_VERIFIED` only after direct inspection of rendered outputs backed by an immutable receipt in `evidence/`.

## Shipped `1.1.0` Static Binaries (`8/8` Pure-Omega ELFs)

All 8 shipped executables are compiled from 100% Pure Omega with pinned `omc 2.1.7` (`sha256: e0589639...`), link **zero userspace shared libraries** (`ldd`: `not a dynamic executable`), contain **zero network URLs or `AF_INET` sockets**, and leak **zero local home-directory paths**:

| Binary | Size | Kernel / IPC Boundary | Gate Status |
|---|---:|---|---|
| `omegapulsar` | `121 KB` | POSIX `pipe`/`fork`/`execve`, file I/O, `/dev/urandom` | `PASS` (`CLI_CONTRACT_TEST`, `AGENT_PIPE_TEST`, `UB_AUDIT_TEST`) |
| `omegapulsar-ui` | `517 KB` | Local `AF_UNIX` Wayland (`wl_shm`) + PipeWire/Pulse WAV | `PASS` (`UI_OFFSCREEN_TEST`, `CLI_CONTRACT_TEST`, `UB_AUDIT_TEST`) |
| `omegapulsar-drm` | `536 KB` | Direct `/dev/dri/card*` DRM/KMS + `/dev/input/event*` `evdev` + `/dev/snd/pcmC*D*p` ALSA (`0` socket syscalls) | `PASS` (`HOST_VERIFIED`: `--offscreen` + ELF `SYS_SOCKET`/`SYS_CONNECT` scan; live VT takeover `NOT_RUN`) |
| `omegapulsar-rec` | `652 KB` | Offscreen UI + ITU-T H.264 + ISO AAC-LC `.mp4` / lossless `.spv` writer (`0` sockets) | `PASS` (`UB_AUDIT_TEST`, decode verified) |
| `bin/om-media` | `467 KB` | Pure-Omega PNG/SVG/SPV1/WAV/MP4 media & audio CLI (`drawtext`, `fit`, `overlay`, `svg2png`, `png2spv`, `spv-edit`, `encode`, `audio` `.m4a`, `master` `[--sr 48000]`) | `PASS` (`CLI_CONTRACT_TEST`, `MP4_READ_TEST`, fail-closed flag checks) |
| `bin/spv2mp4` | `86 KB` | File-only `SPV1` (+ `.wav`) → ISO BMFF H.264 + FLAC muxer & `oMGa` `--verify` | `PASS` (`SPV_CODEC_TEST`, `MP4_READ_TEST`, `UB_AUDIT_TEST`) |
| `bin/omega-flux3-worker` | `603 KB` | Direct `/dev/nvidiactl`, `/dev/nvidia0`, `/dev/nvidia-uvm` (`sm_89` NVRM/QMDv3/SASS) | `VISUALLY_VERIFIED` (`PURE_OMEGA_TEST`, RTX 4090 `G-01..G-05`, `G-08`) |
| `bin/omega-ltx25-worker` | `712 KB` | Direct `/dev/nvidiactl`, `/dev/nvidia0`, `/dev/nvidia-uvm` (`sm_89` NVRM/QMDv3/SASS) | `VISUALLY_VERIFIED` (`PURE_OMEGA_TEST`, RTX 4090 `G-07`, `G-08`) |

## Hardware, CPU & OS Compatibility Matrix

| Surface | Status | Evidence / Notes |
|---|---|---|
| **CPUs — Linux x86-64 (AMD Ryzen/EPYC & Intel Core/Xeon)** | `PASS` | Static x86-64 Pure-Omega ELFs (`./build test`, `CLI_CONTRACT_TEST`, `UB_AUDIT_TEST`, `RELEASE_GATE`, `unshare --net` air-gap smoke) |
| **NVIDIA Ada (`sm_89`, RTX 4060–4090, 8–24 GB)** | `PASS` / `VISUALLY_VERIFIED` | Direct zero-`.so` static ELFs; verified across **8/12/16/24 GB tiers** on RTX 4090 via live NVRM `FB_GET_INFO_V2` (`24564 MiB`) + `OMEGAPULSAR_VRAM_MB` / `--vram`: `flux3-klein` (`6688`/`10016`/`11296 MiB`, bit-exact SHA-256, `0.66 s` warm `512²`, 8 GB `1024²` & `--ref` `VISUALLY_VERIFIED`) and `ltx25-22b` (`5760`/`9344`/`13440`/`20585 MiB` + stereo audio + I2V + seamless `>5 s` MultiDiffusion & HD cross-fade, `2.21 s` warm video, `VISUALLY_VERIFIED`) |
| **NVIDIA Ampere (`sm_86`, RTX 3060–3090, 8–24 GB)** | `BLOCKED_HARDWARE` *(Live silicon)* / `PASS` *(Host)* | Direct zero-`.so` `AMPERE_COMPUTE_B (0xc7c0)` + `SASS_VERSION=0x86` + `src/gpu/sm86_arch.om` (`SM86_TEST PASS`, zero Ada-only opcodes); live RTX 3000 silicon qualification `BLOCKED_HARDWARE` |
| **NVIDIA Blackwell (`sm_120`, RTX 5070–5090)** | `BLOCKED_HARDWARE` *(Live silicon)* / `PASS` *(Host)* | Direct zero-`.so` foundation (`src/gpu/bw_arch.om`, `src/gpu/sm120_enc.om`, `src/gpu/qmd_v5.om`, `src/gpu/spv_sm120_cc.om` — host tests `PASS`); live RTX 5000 silicon qualification `BLOCKED_HARDWARE` |
| **AMD RDNA 3/4 (RX 7000/9000)** | `BLOCKED_HARDWARE` *(Live silicon)* / `PASS` *(Host)* | Direct zero-`.so` `/dev/kfd` HSA AQL foundation (`src/gpu/rdna3_arch.om`, `src/gpu/rdna3_enc.om`, `src/gpu/kfd_ctx.om`, `src/gpu/spv_rdna3_cc.om` — `RDNA3_TEST`, `KFD_CTX_TEST`, `SPV_RDNA3_TEST` host `PASS`); live AMD silicon qualification `BLOCKED_HARDWARE` |
| **Intel Arc Xe2 (Alchemist/Battlemage)** | `BLOCKED_HARDWARE` *(Live silicon)* / `PASS` *(Host)* | Direct zero-`.so` `DRM_IOCTL_XE_*` `COMPUTE_WALKER` foundation (`src/gpu/xe2_arch.om`, `src/gpu/xe2_enc.om`, `src/gpu/xe_ctx.om`, `src/gpu/spv_xe2_cc.om` — `XE2_TEST`, `XE_CTX_TEST`, `SPV_XE2_TEST` host `PASS`); live Intel silicon qualification `BLOCKED_HARDWARE` |
| **Opt-in Vulkan 1.1 Bridge (`./build vk-workers`, `--backend auto\|vk`)** | `PASS` / `VISUALLY_VERIFIED` *(RTX 4090 Vulkan ICD)* · `BLOCKED_HARDWARE` *(Non-4090 ICDs)* | `src/gpu/vk_link_std.om`, `src/gpu/vk_rt_std.om`, `src/gpu/spv_vk_lower.om` (`VK_STD_TEST PASS`, 34/34 `spirv-val PASS`): **both `flux3-klein` (8 GB bit-exact) and `ltx25-22b` (25f + stereo audio) live `VISUALLY_VERIFIED` on RTX 4090 Vulkan ICD**; AMD RADV / Intel ANV / RTX 3000 / RTX 5000 / WSL2 hardware `BLOCKED_HARDWARE` |
| **Apple Silicon (`G13–G16` M1/M2/M3/M4 — Bare-Metal AGX / macOS & Asahi Linux)** | `BLOCKED_HARDWARE` *(Live silicon)* / `PASS` *(Host & Cross-Compile)* | Direct bare-metal AGX foundation (`src/gpu/agx_arch.om`, `src/gpu/agx_enc.om`, `src/gpu/agx_ctx.om`, `src/gpu/spv_agx_cc.om` — `AGX_TEST`, `AGX_CTX_TEST`, `SPV_AGX_TEST` host `PASS`) + `omc --target a64macos` Mach-O 64-bit arm64 & `a64linux` ELF64 ARM64 cross-compile (`OS_CROSS_COMPILE_TEST PASS`); live M1–M4 silicon `BLOCKED_HARDWARE` |
| **Pure-Omega Audio, Mastering & Auto-Tune Studio** | `PASS` *(Host & RTX 4090 LTX-2.5 Audio-Only)* · `MISSING_IMPLEMENTATION` *(Standalone music workers)* | `./omegapulsar --audio-only` (`OMEGAPULSAR_AUDIO_ONLY=1`, `CLI_CONTRACT_TEST PASS`; LTX-2.5 audio-only live RTX 4090 `PASS`), `./bin/om-media master <in.wav> --out <out.wav> [--sr 48000]` (DSP mastering + 24 kHz → 48 kHz stereo upsampler, `MP4_READ_TEST PASS`), `./bin/om-media audio <in.wav> --out <out.m4a>`, and closed-loop `bin/auto-tune` (`--png`/`--wav`/`--spv`/`--master-if-needed`/`--pipe-cmd`, `AUTO_TUNE_TEST PASS`); standalone Stable Audio Open 1.0 & ACE-Step 3.5B workers (`src/gpu/music_arch.om`, `MUSIC_ARCH_TEST PASS`) remain `MISSING_IMPLEMENTATION` |
| **Direct Linux DRM/KMS + `evdev` + raw ALSA PCM (`omegapulsar-drm`)** | `PASS` *(Host)* / `NOT_RUN` *(Live VT)* | `HOST_VERIFIED` via `./omegapulsar-drm --offscreen`, `UB_AUDIT_TEST`, and ELF machine-code zero-socket audit (`CLI_CONTRACT_TEST`); live physical VT console takeover & hardware ALSA DAC scanout `NOT_RUN` on shared desktop session |
| **LoRA Adapter Weight Injection (`G-06`, `models/lora/*.safetensors\|*.gguf`)** | `BLOCKED_HARDWARE` | No local LoRA adapter checkpoint present in `models/lora/` on qualification host; `--lora` path/weight fail-closed parser & UI picker boundaries `PASS` in `UB_AUDIT_TEST` |
| **Windows / macOS Desktop UI** | `NOT_RUN` | Native `a64macos` Cocoa/CoreAudio & Windows Win32/WASAPI UI adapters `NOT_RUN` / `1.3.0+` (`OS_CROSS_COMPILE_TEST` verifies `x86linux`/`a64linux`/`a64macos` CLI + `spv2mp4` emission only); Linux x86-64 CLI/media tools run on Windows 11 via WSL2 (`NOT_RUN` on WSL2 GPU) |

## Supported vs Fail-Closed Rejected (`ADR-0007` & `UB_AUDIT_TEST`)

| Surface | Supported Subset | Explicitly Rejected (Fail-Closed, `0` Corrupt Bytes) |
|---|---|---|
| **Compiler & Supply Chain** | Pure Omega `2.1.7` (`omc-x86_64`, SHA-256 pinned in `release/CURRENT.tsv`), 100% air-gapped | Unpinned compiler, C/C++/CUDA/SRCL sources, removed `--pull`, or any `http://`/`https://` URL |
| **Dimensions (`--size`, `--init`)** | `64..4096` (multiples of `64`), up to `9,437,184` px (`9.4 MP`); presets clamp to `max_w × max_h` | Out-of-range, non-multiple-of-64, `> 9.4 MP`, or truncated/non-PNG `--init`/`--ref`/`--mask` -> non-zero exit |
| **Steps / CFG / Seed / Batch** | `--steps 1..100`, `--cfg 0.0..30.0`, `--seed 0..2147483647`, `--n 1..16`, `--frames 1..256`, `--fps 1..60` | `0`, negative, `NaN`, malformed decimals (`1.`, `.5`), or overflow -> non-zero exit |
| **VRAM Cap / Backend / Preflight** | `--vram 2048..131072` (forwards `OMEGAPULSAR_VRAM_MB`), `--backend auto\|ada\|vk` (`auto` default; honors `OMEGAPULSAR_BACKEND=ada\|vk`), `--check` (devices + binaries + preset weights) | Out-of-range/non-numeric `--vram`, unknown `--backend`, or unbuilt explicit `--backend vk` worker -> non-zero exit |
| **Weights & Preset `worker=` Safety** | Automatic GGUF file-bounds checks; preset `worker=` restricted to `bin/omega-*` (`[a-zA-Z0-9._-]`, no `..`, no leading `/`) | Truncated/out-of-bounds GGUF, absolute `worker=` path, or `..` traversal -> rejected before spawn (non-zero exit / cleared in UI) |
| **Worker IPC (`worker_io.om`)** | Frozen 9-column and 10+-column TSV lines (`ADR-0007 §2.3`), per-job state reset | Truncated TSV, empty output path, or whitespace-only prompt (without `init`) -> `ERR` |
| **Masked Edit (`is_edit=1`)** | Verified PNG mask or `--region x,y,w,h` (`w,h >= 1`), crop-to-mask + 12 px feathered blend | `0` mask strokes in UI or `0`-area region -> rejected before worker spawn |
| **Upscale (`is_edit=2`)** | `Make Sharp` (`2x`) unmasked `--init` up to `4096` edge / `9.4 MP` | Target exceeding `4096` edge or `9.4 MP` -> refused |
| **Recorder, Mastering & Auto-Tune (`omegapulsar-rec`, `spv2mp4`, `om-media`, `auto-tune`)** | Even `320..1920 × 240..1080`, `1..60` fps, validated `SPV1`/WAV, `oMGa` `--verify`, `--audio-only`, `om-media master [--sr 48000]`, `om-media audio`, `bin/auto-tune` (`--png`/`--wav`/`--spv`/`--master-if-needed`/`--pipe-cmd`) | Odd dimensions, unknown script commands, corrupt `SPV1`/WAV/PNG, unsupported sample rates, or 1-bit `mdat` tamper -> `VERIFY FAIL` / non-zero exit |

## Per-Model Workflow Qualification Status (`1.1.0` / `1.2.0-wip` Roster)

> Host passes (`./build test`) are never reported as GPU qualification (`./build test-gpu`). Legacy `0.6.0`/`0.7.0` presets (`sdxl-turbo`, `wan22-ti2v-5b`) were retired at tag `v0.7.0-full` per [ADR-0006](adr/0006-two-model-prompt-only-reset.md).

| Model Preset | Base Gen (`T2I` / `T2V`) | Masked Edit | Image Ref (`--ref`) | Negative + Auto-CFG | `2x` Upscale | LoRA (`models/lora/`) | Animate (`I2V`) | Audio (`.wav`/MP4) |
|---|---|---|---|---|---|---|---|---|
| **`flux3-klein`** | `VISUALLY_VERIFIED` (`512²` `0.66 s` warm, `8–24 GB` bit-exact) | `VISUALLY_VERIFIED` *(mask & mask+ref)* | `VISUALLY_VERIFIED` *(incl. 8 GB)* | `VISUALLY_VERIFIED` *(`1.0 → 2.5` A/B)* | `VISUALLY_VERIFIED` | `BLOCKED_HARDWARE` *(no local LoRA file; parser `PASS`)* | `MISSING_IMPLEMENTATION` *(still model; routes to `ltx25-22b`)* | `MISSING_IMPLEMENTATION` *(still model)* |
| **`ltx25-22b`** | `VISUALLY_VERIFIED` *(`2.21 s` warm video, `8–24 GB`, seamless `>5 s`)* | `MISSING_IMPLEMENTATION` *(video model)* | `MISSING_IMPLEMENTATION` *(video model)* | `MISSING_IMPLEMENTATION` *(distilled `cfg 1.0`)* | `MISSING_IMPLEMENTATION` *(video model)* | `MISSING_IMPLEMENTATION` *(video model)* | `VISUALLY_VERIFIED` *(incl. 8 GB I2V)* | `VISUALLY_VERIFIED` *(24 kHz stereo `.wav`, `--audio-only` RTX 4090 `PASS`, `om-media master [--sr 48000]`, `om-media audio` `.m4a`, `spv2mp4 --verify` & `om-media encode`)* |
