# OmegaPulsar

[chungpulsar.com](https://chungpulsar.com/) · [X (@chungpulsar)](https://x.com/chungpulsar)

**Offline local AI image & video generation studio written in 100% Pure Omega `2.1.4`.**

**Ω** Powered by [Omega](https://omegese.com/) · [`omega-compiler`](https://github.com/drakestapleton/omega-compiler) by [Drake Stapleton](https://x.com/drakestapleton)

Fast, private, offline generation on Linux x86-64. Zero C, C++, Python, Rust, CUDA, Vulkan ICD, `libc`, `ld-linux`, `make`, or `/bin/sh` in core build/test/report/gates — and **zero HTTP/TCP network code or URLs** anywhere in the compiled binaries. MIT licensed. Self-contained in a single folder.

> **Release `1.0.0` — Frozen Contract & Direct-to-Silicon `sm_89` Stack:**
> All **7 shipping binaries** are 100% statically linked Pure-Omega ELFs (`not a dynamic executable`, `86 KB – 630 KB`) pinned to the frozen `1.0.0` CLI, IPC, and TSV schemas ([ADR-0007](docs/adr/0007-v1-schema-and-cli-contract-freeze.md)). Qualified on a single **`NVIDIA GeForce RTX 4090` (`24 GB`, Ada Lovelace `sm_89`, driver `620.85.02`)**:
>
> | Preset | Worker | Warm / Cold on RTX 4090 (`sm_89`) | Status |
> |---|---|---|---|
> | **`flux3-klein`** (`FLUX.3` Klein `Q8_0` + `Qwen3-VL-4B` `Q8_0` + `FLUX.2` VAE) | `bin/omega-flux3-worker` (`560 KB`) | `512²` **`0.94s`** warm / `3.02s` cold · `1024²` **`2.99s`** warm *(4 steps)* | **`VISUALLY_VERIFIED`** |
> | **`ltx25-22b`** (`LTX-2.5` 22B Distilled `Q6_K` + `Gemma-4` 12B `Q8_0` + Video/Audio VAEs) | `bin/omega-ltx25-worker` (`533 KB`) | `512×320` 9f video + 24 kHz stereo audio **`3.41s`** warm / `10.75s` cold *(8 steps)* | **`VISUALLY_VERIFIED`** |

**Engineering Docs:** [SM_89 Benchmarks & Postmortem (`docs/SM89-BENCHMARKS-AND-POSTMORTEM.md`)](docs/SM89-BENCHMARKS-AND-POSTMORTEM.md) · [Direct-to-Kernel DRM/ALSA I/O (`docs/DIRECT-KERNEL-IO.md`)](docs/DIRECT-KERNEL-IO.md) · [Master Project Plan (`docs/PROJECT-PLAN.md`)](docs/PROJECT-PLAN.md) · [Compatibility Matrix (`docs/COMPATIBILITY.md`)](docs/COMPATIBILITY.md) · [`1.0.0` Schema & CLI Freeze (`ADR-0007`)](docs/adr/0007-v1-schema-and-cli-contract-freeze.md)

![OmegaPulsar 1.0.0 — Lunar Bokeh Studio UI (Orbital Rocket Launch)](docs/ui-main.png)

![OmegaPulsar 1.0.0 — Lunar Bokeh Studio UI with Pro Options & 5-Metric Hardware Telemetry](docs/ui-options.png)

## Benchmarks (RTX 4090, `sm_89` Direct-to-Silicon)

All numbers below are silicon-verified on a single **`NVIDIA GeForce RTX 4090`** (`24564 MiB`, Linux x86-64, NVIDIA Open Kernel Module `620.85.02`, `ZERO_XID`, `0` shared libraries).

### 1. Silicon Compute, Bandwidth & Efficiency
| Metric | Measured (`1.0.0` Pure Omega) | Hardware Ceiling / Reference | Notes |
|---|---:|---:|---|
| **`BF16 → FP32` Tensor-Core GEMM (`4096³`)** | **`143.24 TFLOPs`** (`959 µs`) | **`86.7%`** of `165.2 TFLOPs` `BF16→FP32` peak | `HMMA.16816.F32.BF16`, `0` mismatches, `0 ULP` exact (`330 TFLOPs` spec sheet is `BF16→FP16` acc.) |
| **VRAM Copy (`AMPERE_DMA_COPY_B`, `256 MiB`)** | **`908.5 GB/s`** (`295 µs`) | **`90.1%`** of `1,008 GB/s` GDDR6X peak | Direct `/dev/nvidia*` `0xC7B5` DMA engine, `0` mismatches |
| **Energy per Image (`flux3-klein` `512²`)** | **`0.257 kJ`** (`252 W` avg) | **`9.0×`** less vs `S0` (`16×` vs `0.8.0`) | `66°C` max, `0 µs` thermal throttle, `ZERO_XID` |
| **Studio UI Idle Overhead** | **`0.0%` GPU / `0 MiB` VRAM** | `wl_shm` / DRM dumb scanout | Full GPU VRAM reserved 100% for models |
| **Total Runtime Footprint (UI + 2 Workers)** | **`1.6 MB`** (`0` shared libs) | `~10–15 GB` (Python/PyTorch/CUDA/FFmpeg) | `not a dynamic executable` across all `7/7` static ELFs |

### 2. End-to-End Inference Speedups (`0.8.0` → `1.0.0`)
| Workload (RTX 4090, `sm_89`) | Pre-Tuning (`0.8.0`) | Step 0 (`d1b7aaf`) | **`1.0.0` Cold** | **`1.0.0` Warm (`--pipe`)** | Speedup vs `0.8.0` |
|---|---:|---:|---:|---:|---:|
| **`flux3-klein` `512×512`** (4 steps, `Q8_0`) | `22.61 s` | `6.85 s` | **`3.02 s`** | **`0.94 s`** | **`24.1×`** |
| **`flux3-klein` `1024×1024`** (4 steps, `Q8_0`) | — | `48.00 s` | **`5.05 s`** | **`2.99 s`** | **`16.1×`** *(vs `S0`)* |
| **`ltx25-22b` `512×320` 9f Video + Stereo Audio** (8 steps, `Q6_K`) | `172.19 s` | `93.97 s` | **`10.75 s`** | **`3.41 s`** *(same prompt)* / **`7.12 s`** *(new)* | **`50.5×`** |

Full ablation tables, `SM_89` ISA encodings, power/thermal curves, and pixel-parity PSNR are documented in [docs/SM89-BENCHMARKS-AND-POSTMORTEM.md](docs/SM89-BENCHMARKS-AND-POSTMORTEM.md).

## Architecture & `1.0.0` Highlights

- **Direct-to-Silicon Ada `sm_89` NVRM + Tensor-Core SASS (`143.24 TFLOPs`, `ZERO_XID`)** — Talks directly to `/dev/nvidiactl`, `/dev/nvidia0`, and `/dev/nvidia-uvm` via raw Linux `ioctl`/`mmap` (`AMPERE_CHANNEL_GPFIFO_A`, `ADA_COMPUTE_A`, `NVC9C0_QMDV03_00`, `AMPERE_DMA_COPY_B`, `2×16 MiB` double-buffered async `STAGE` DMA, and `13.3 GiB` full-VRAM `ltx25-22b` DiT+VAE residency). Compiles ~35 SPIR-V 1.3 shaders in memory in `~4 ms` to 128-bit `SM_89` SASS (`HMMA.16816.F32.BF16`, `LDSM.16.{M88,MT88}.4`, `SHFL.BFLY`, Tiled FlashAttention-2, Tensor-Core VAEs; see [postmortem](docs/SM89-BENCHMARKS-AND-POSTMORTEM.md)).
- **Lunar Bokeh & Darkroom Studio UI (`0.0%` GPU / `0 MiB` VRAM overhead)** — Frameless Wayland `wl_shm` UI (`omegapulsar-ui`), left `FRAMES` gallery rail, unified `[ Image | Video ]` routing, floating command verbs (`Again | Change Part | Make Sharp | Make It Move`), Before/After split-curtain compare, `120+ FPS` dirty-rect mask brush, `Ctrl+K` command palette, `Ctrl+/` hotkeys modal, and docked `Pro Options` drawer (`Ctrl+B`) with segmented aspect/step tracks and a 5-metric recessed telemetry card (`CPU / GPU / RAM / VRAM / DISK`).
- **Zero-Socket Direct Linux Kernel Kiosk Backend (`omegapulsar-drm`)** — Drives `/dev/dri/card*` DRM/KMS double-buffered `PAGE_FLIP`, `/dev/input/event*` `evdev` HID, and `/dev/snd/pcmC*D*p` raw ALSA kernel PCM with **zero socket syscalls** (`0` `SYS_SOCKET`/`SYS_CONNECT` instructions verified by `CLI_CONTRACT_TEST`; see [DIRECT-KERNEL-IO.md](docs/DIRECT-KERNEL-IO.md)).
- **Pure-Omega H.264 + AAC-LC Recorder & Lossless Verifier** — `omegapulsar-rec` renders scripted offscreen Studio UI + live terminal scenes directly to ITU-T H.264 Constrained Baseline (`I_16x16` + CAVLC + `P_Skip`) + ISO/IEC 14496-3 AAC-LC stereo 48 kHz `.mp4` (zero `ffmpeg`); `bin/spv2mp4` muxes `SPV1` (+ `.wav`) to H.264 + FLAC `.mp4` with bit-exact `oMGa` `--verify`.
- **Fail-Closed Verification & Frozen `1.0.0` Contracts** — Every invalid CLI flag, malformed header, or out-of-range request fails closed with non-zero exit status and **zero corrupt output bytes**, enforced by `UB_AUDIT_TEST` (`127/127` checks), `RELEASE_GATE` (`17/17` governance checks + `16/16` shadow-copy negative-control mutants), `PURE_OMEGA_VK_GEMM` (`0 ULP`), and [ADR-0007](docs/adr/0007-v1-schema-and-cli-contract-freeze.md).
- **Honest Single-Hardware Qualification Scope** — Qualified on Linux x86-64 with a single **`NVIDIA GeForce RTX 4090`** (`sm_89`, driver `620.85.02`). All other GPUs, VRAM tiers, multi-GPU setups, and non-Linux/x86-64 OSes are explicitly **`NOT_RUN`**; live LoRA weight injection (`G-06`) is **`BLOCKED_HARDWARE`** when `models/lora/` contains no local adapter weights (see [COMPATIBILITY.md](docs/COMPATIBILITY.md)).

### Verified `1.0.0` Static Binaries (`7/7` Pure-Omega ELFs, `ldd`: `not a dynamic executable`)

| Binary | Size | Role |
|---|---:|---|
| `omegapulsar` | `110 KB` | Core CLI, warm-VRAM interactive REPL, `--agent` key-value mode & `--pipe` IPC |
| `omegapulsar-ui` | `502 KB` | Desktop Wayland Studio UI (`wl_shm` + PipeWire/Pulse UNIX-socket WAV) |
| `omegapulsar-drm` | `521 KB` | Zero-socket direct Linux DRM/KMS + `evdev` + raw ALSA PCM Studio UI |
| `omegapulsar-rec` | `630 KB` | Scripted offscreen Studio UI + terminal H.264 + AAC-LC `.mp4` recorder |
| `bin/spv2mp4` | `86 KB` | `SPV1` (+ `.wav`) → ISO BMFF H.264 + FLAC `.mp4` muxer & `oMGa` `--verify` |
| `bin/omega-flux3-worker` | `560 KB` | Direct `sm_89` FLUX.3 Image Klein (`Q8_0` DiT + Qwen3-VL-4B + FLUX.2 VAE) worker |
| `bin/omega-ltx25-worker` | `533 KB` | Direct `sm_89` LTX-2.5 22B Distilled (`Q6_K` DiT + Gemma-4 12B + Video/Audio VAEs) worker |

## Build from Source (Linux x86-64)

Everything builds with a single pinned `omc-x86_64` (`v2.1.4`) compiler binary and the self-hosted Pure-Omega `./build` coordinator (`build.om` — zero `make`, zero `cmake`, zero `libc`):

```bash
git clone https://github.com/chungpulsar/omega-pulsar.git && cd omega-pulsar
curl -fsSLO https://github.com/drakestapleton/omega-mv/releases/download/v2.1.4/omc-x86_64
echo "8920a077fe444ae0212c4a32b6e7468daf83d53d6fd39c42ae873fd3cc63721b  omc-x86_64" | sha256sum -c
chmod +x omc-x86_64
./omc-x86_64 --target x86linux --out build < build.om
OMC=./omc-x86_64 ./build all
OMC=./omc-x86_64 ./build gpu-workers
OMC=./omc-x86_64 ./build ui-drm
OMC=./omc-x86_64 ./build ui-rec
OMC=./omc-x86_64 ./build release-gate
OMC=./omc-x86_64 ./build test
```

## Quick Start

OmegaPulsar binaries are 100% offline (zero network code). Place local model weights under `models/{diffusion,llm,vae,ltx2.5}` matching `models/*.tsv` (verified by `WEIGHT_SHA_TEST`), then run from the repo root:

```bash
./omegapulsar-ui                                                              # desktop Studio UI (Wayland)
./omegapulsar-drm                                                             # zero-socket DRM/KMS + ALSA kiosk UI (Linux VT)
./omegapulsar --model flux3-klein --size 1024x576 "a red fox in snow"         # one-shot image
./omegapulsar --model ltx25-22b --size 512x320 --frames 9 --audio "rain on neon asphalt"
./bin/spv2mp4 out/0002.spv out/0002.mp4 && ./bin/spv2mp4 --verify out/0002.mp4
./omegapulsar --model flux3-klein                                             # interactive warm-VRAM REPL
```

## Models

Layout: `models/{diffusion,llm,vae,ltx2.5,lora}` for local weights, plus `.tsv` presets in `models/`. `--model` takes a preset stem (`flux3-klein` or `ltx25-22b`), `.tsv` path, or checkpoint file.

| Preset | Local Weights | Preset Defaults | RTX 4090 Max | Status |
|---|---|---|---|---|
| `models/flux3-klein.tsv` | `flux3-image-klein-Q8_0.gguf`, `Qwen3VL-4B-Instruct-Q8_0.gguf`, `flux2-vae.safetensors` | `512x512`, `16 steps`, `cfg 1.0`, `euler` | `2048x2048` | **`VISUALLY_VERIFIED`** |
| `models/ltx25-22b.tsv` | `models/ltx2.5/` (`ltx-2.5-22b-distilled-Q6_K.gguf`, `gemma4-12b-with-proj-ltx-2.5-Q8_0.gguf`, video + audio VAEs) | `512x512`, `8 steps`, `cfg 1.0`, `24 fps` | `832x512`, `49 frames` | **`VISUALLY_VERIFIED`** |

## Samples

Generated locally with `flux3-klein` (exact prompts and parameters below):

![GT endurance race car in pouring rain (1600x896, flux3-klein)](docs/sample-0113.webp)

`flux3-klein` · `1600×896` · `24 steps` · `cfg 1.0` · `seed 720368322`
<details>
<summary>Prompt</summary>

`dramatic low-angle motorsport photography of a carbon-black and silver GT endurance race car tearing through pouring rain on a wet circuit at twilight, massive rooster-tail water spray exploding off slick tires, blazing yellow LED headlights cutting through rain mist, glowing red-hot brake discs, drenched asphalt reflecting trackside floodlights, crisp panning motion blur, 70mm telephoto lens, no text`
</details>

![Rocket booster descending at golden sunrise (1600x896, flux3-klein)](docs/sample-0119.webp)

`flux3-klein` · `1600×896` · `24 steps` · `cfg 1.0` · `seed 298426078`
<details>
<summary>Prompt</summary>

`dramatic aerospace photography of a tall scorched stainless-steel rocket booster descending vertically on a bright orange-blue hover-slam engine flame through coastal morning fog toward a towering steel catch tower at golden sunrise, warm low sunlight piercing misty air, crisp metallic soot texture and grid fins, 200mm telephoto compression, authentic documentary clarity, no text or logos`
</details>

![Christmas Eve watercolor storybook illustration (1024x576, flux3-klein)](docs/sample-0089.webp)

`flux3-klein` · `1024×576` · `16 steps` · `cfg 1.0` · `seed 566351697`
<details>
<summary>Prompt</summary>

`minimal watercolor and delicate ink storybook illustration of Christmas Eve in Bethlehem, loose velvety washes of deep midnight blue and subtle cyan-violet starlight across a vast quiet sky, a radiant Star of Bethlehem glowing brightly at top center with a gentle beam falling onto a tiny humble stone stable and glowing manger on a curved olive hillside, two simple sheep resting nearby, soft textured watercolor paper, light minimal linework, poetic and serene, no text`
</details>

![Futuristic sunlit megacity promenade with humanoid companion robot (1920x1088, flux3-klein)](docs/sample-0127.webp)

`flux3-klein` · `1920×1088` · `28 steps` · `cfg 1.0` · `seed 319845656`
<details>
<summary>Prompt</summary>

`35mm Leica candid documentary street photography on a sunlit multi-level futuristic megacity promenade in bright golden-morning light, a smiling young woman in structured sand-and-graphite futuristic street fashion walking casually beside a sleek articulated white-ceramic and brushed-titanium humanoid companion robot with warm amber optical sensors, other stylish pedestrians strolling past cantilevered glass skywalks, colossal terraced megastructures rising into a pale blue sky, and silent streamlined maglev pods gliding overhead, crisp natural sunlight reflecting off brushed metal and glass, real skin pores and fabric weave, shallow depth of field, authentic 35mm film grain, no text or floating holograms`
</details>

## Reference

UI shortcuts: `Ctrl+L` focuses the prompt, `Ctrl+Enter` manifests/runs, `Ctrl+B` toggles `Pro Options`, `Ctrl+I` toggles the local `Agent` panel, `Ctrl+K` opens the Command Palette, `Ctrl+/` opens the Keyboard Shortcuts modal, `Ctrl+M` toggles the Mask bar (`B` brush, `M` box, `[ / ]` brush size), `\` toggles Before/After split-curtain compare, `Tab` toggles Zen full-screen canvas, `Up`/`Down` browses `FRAMES`, scroll zooms (`1x–8x`), `0` resets zoom, `Esc` closes one layer per press.

<details>
<summary>CLI options and interactive commands (frozen per ADR-0007)</summary>

```
Usage: ./omegapulsar [--model <preset-or-path>] [--worker <path>] [--size WxH] [--steps N] [--cfg <float>] [--seed N] [--n N] [--neg <text>] [--lora <name[:weight]>] [--ref <png>] [--init <png>] [--mask <png|region:x,y,w,h>] [--region x,y,w,h] [--strength <float>] [--video] [--frames N] [--fps N] [--audio] [--models] [--recipe <id|last>] [--agent] [--pipe] [--debug] [--version] ["<prompt>"]
```
With a prompt, OmegaPulsar runs one generation, prints `out/NNNN.png (X.XXs)` (or `.spv`), appends `recipes.tsv`, and exits `0`. Without a prompt, it starts interactive warm-VRAM REPL mode.

| Option | Meaning |
|---|---|
| `--model <name-or-path>` | Preset (`flux3-klein`, `ltx25-22b`), `.tsv` path, or `.gguf`/`.safetensors` file. |
| `--worker <path>` | Override the worker binary path (default auto-selects `./bin/omega-{flux3,ltx25}-worker`). |
| `--size WxH` | Width and height, each `64..4096` (multiple of `64`), max `9,437,184` px (default `512x512`). |
| `--steps N` | Sampling steps, `1..100` (or preset default). |
| `--cfg <float>` | Guidance scale, `0.0..30.0` (Auto-CFG `1.0 → 2.5` when `--neg` is set on `flux3-klein`). |
| `--seed N` | Fixed seed, `0..2147483647` (random from `/dev/urandom` if omitted). |
| `--n N` | Batch count per prompt, `1..16` (default `1`). |
| `--neg <text>` | Negative prompt concepts to avoid. |
| `--lora <name[:weight]>` | Local adapter from `models/lora/` or path (optional `:weight` in `-10.0..10.0`). |
| `--ref <png>` | Style/subject reference PNG (`flux3-klein`). |
| `--init <png>` | Source PNG for img2img, `2x` upscale, masked edit, or `ltx25-22b` I2V. |
| `--mask <spec>` / `--region x,y,w,h` | Mask PNG or rectangle for feathered crop-to-mask inpainting (requires `--init`). |
| `--strength <float>` | Edit strength `0.0..1.0` (`0.95` masked default, `0.75` unmasked). |
| `--video` / `--frames N` / `--fps N` / `--audio` | Video (`1..256` frames, `1..60` fps) and stereo 24 kHz `.wav` output (`ltx25-22b`). |
| `--models` | Emit available presets from `models/*.tsv` and exit `0`. |
| `--recipe <id\|last>` | Print a saved recipe from `recipes.tsv` (`last` for latest). |
| `--agent` | Emit plain-text key-value blocks for agent tooling (see `AGENTS.md` & [ADR-0007](docs/adr/0007-v1-schema-and-cli-contract-freeze.md)). |
| `--pipe` | Line-delimited warm-VRAM `stdin`/`stdout` protocol used by `omegapulsar-ui` / `omegapulsar-drm`. |
| `--version` / `-V` | Print version (`omegapulsar 1.0.0`) and exit `0`. |

Interactive commands: `:size WxH`, `:steps N`, `:cfg F`, `:seed N|random`, `:n N`, `:model <preset>`, `:neg [text]`, `:lora [spec]`, `:ref [png]`, `:init [png]`, `:mask [spec]`, `:strength [F]`, `:replay <id>`, `:history`, `:open`, `:help`, `:quit`.

</details>

<details>
<summary>Folder layout & source map</summary>

```
omega-pulsar/
  build.om              100% Pure-Omega self-hosted build, test, and release coordinator
  AGENTS.md             Agent-first CLI workflow & pinned omc SHA-256
  release/CURRENT.tsv   Pinned 1.0.0 release version, omc 2.1.4 & LICENSE SHA-256
  src/UNITS.tsv         1:1 registry of all 68 Pure-Omega source modules & owning gates
  src/*.om              Core CLI, REPL, presets, recipes, and --agent/--pipe IPC
  src/os/00_linux.om    Raw Linux x86-64 syscall layer
  src/gpu/              Direct-to-silicon Ada SM_89 NVRM/UVM/QMDv3/DMA + SPIR-V -> SASS compiler
  src/img/              Pure-Omega PNG/QOI/SPV1/WAV/H.264/AAC-LC/FLAC/MP4 codecs & SHA-256
  src/ui/               Lunar Bokeh / Darkroom UI, Wayland, zero-socket DRM/KMS+ALSA, & recorder
  tests/                Pure-Omega governance, 127-check UB audit, UI, CLI, IPC, codec & GPU gates
  tools/                Pure-Omega status report (report.om) & release lock (release_lock.om)
  bin/omega-*-worker    Static Pure-Omega direct SM_89 GPU workers (flux3, ltx25)
  bin/spv2mp4           Pure-Omega SPV1 (+ WAV) -> MP4 (H.264 + FLAC) muxer & oMGa verifier
  models/               .tsv presets + local diffusion/, llm/, vae/, ltx2.5/, lora/
  evidence/             Append-only clean-commit hardware qualification receipts
  out/                  Generated PNG/SPV/WAV/MP4 outputs
  recipes.tsv           Append-only tab-separated generation ledger
```

</details>

## Milestones

- **`0.1.0` – `0.3.1`** — Pure-Omega CLI, warm workers over pipes, interactive REPL, `recipes.tsv`, desktop UI (`omegapulsar-ui`), feathered masked editing (`--init`, `--mask`, `--region`), `--agent` key-value blocks, tiled VAE, and zoom/pan.
- **`0.4.0` – `0.6.0`** — Native Pure-Omega Wayland `wl_shm` UI + PNG/QOI/SPV1/MP4 codecs (`bin/spv2mp4` + `oMGa` `--verify`), zero C/C++/CUDA across the entire repository (`100%` MIT Pure Omega), and 5-pillar release governance (`RELEASE_GATE`).
- **`0.7.0` – `0.8.0`** *(per [ADR-0006](docs/adr/0006-two-model-prompt-only-reset.md))* — Two-model distilled roster (`flux3-klein` `Q8_0` + `ltx25-22b` `Q6_K`), zero userspace shared libraries (`not a dynamic executable`), direct-to-silicon Ada Lovelace (`sm_89`) NVRM/UVM/GPFIFO/QMDv3.00 runtime + in-memory SPIR-V 1.3 → 128-bit `SM_89` Tensor-Core SASS compiler (`143.24 TFLOPs`).
- **`1.0.0`** *(per [ADR-0007](docs/adr/0007-v1-schema-and-cli-contract-freeze.md))* — Lunar Bokeh & Darkroom Studio UI + 5-metric Pro telemetry drawer, `2×16 MiB` async `STAGE` DMA (`flux3-klein` `512²` `0.94s` warm / `3.02s` cold, `1024²` `2.99s` warm), full-VRAM `ltx25-22b` DiT+VAE residency (`3.41s` warm / `10.75s` cold with stereo audio), 100% offline binaries (`--pull` & all URLs removed), zero-socket Linux DRM/KMS + raw ALSA backend (`omegapulsar-drm`), Pure-Omega ITU-T H.264 + ISO AAC-LC scripted recorder (`omegapulsar-rec`), 100% Pure-Omega report/gate toolchain, 127-check fail-closed `UB_AUDIT_TEST`, and frozen `1.0.0` CLI/IPC/TSV schemas across all `7/7` static ELFs.

## License

OmegaPulsar's entire source tree (`src/`, `build.om`, `tests/`, `tools/`) is licensed under the MIT License. See [LICENSE](LICENSE).

The only build dependency is the `omc` (`2.1.4`) compiler binary. Local model weights are governed by their respective upstream licenses.

## Contact

- X: [@chungpulsar](https://x.com/chungpulsar)
- Website: [chungpulsar.com](https://chungpulsar.com/)
