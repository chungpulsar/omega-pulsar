# OmegaPulsar Architecture & Contributor Map

OmegaPulsar generates images and 22B video with stereo audio locally using **small static Pure-Omega binaries** (`< 2 MB` total). There is no Python, PyTorch, CUDA toolkit, or FFmpeg anywhere in the stack — everything compiles with one pinned `omc 2.1.7` compiler and talks straight to the Linux kernel.

```mermaid
flowchart LR
  User["Creator or Coding Agent"] --> UI["Studio UI (src/ui/)<br/>Wayland / DRM+ALSA / Recorder"]
  User --> CLI["CLI & Router (src/01..08)<br/>omegapulsar"]
  UI -->|"--pipe (warm TSV)"| CLI
  CLI -->|"TSV job line + env"| Worker["GPU Worker (src/gpu/)<br/>omega-flux3 / ltx25-worker"]
  Worker --> Shaders["Shared SPIR-V 1.3<br/>(spv_*.om)"]
  Shaders --> Backends["Pluggable Backends<br/>Ada / Ampere / Blackwell /<br/>RDNA3 / Xe2 / Vulkan 1.1"]
  Backends --> Kernel["Linux Kernel & GPU<br/>(/dev/nvidia*, /dev/dri, /dev/kfd)"]
  Worker --> Media["Media Engine (src/img/)<br/>bin/om-media & bin/spv2mp4"]
  Media --> Out["out/ (PNG, SPV1, WAV, MP4)"]
```

---

## The 4 Clean Layers

### 1. CLI & Agent Router (`src/01_rt.om` – `src/08_agent.om` → `omegapulsar`)
- Parses flags (`--model`, `--vram`, `--backend`, `--check`, `--agent`, `--pipe`, `--daemon`, `--init`, `--mask`, `--region`).
- Reads `models/*.tsv` presets, validates every weight path and dimension up front (fail-closed before spawning any worker), and logs every run to `recipes.tsv`.
- Launches the right worker process with a clean, bounded environment (`OMEGAPULSAR_VRAM_MB` and `OMEGAPULSAR_DEBUG` are inserted first so large parent environments never crowd them out).
- Runs interactively (REPL), one-shot, as a persistent warm-VRAM `--daemon`, or as a machine-friendly `--agent` / `--pipe` interface.

### 2. Studio UI & Capture (`src/ui/` → `omegapulsar-ui`, `omegapulsar-drm`, `omegapulsar-rec`)
- Draws every pixel on CPU into a shared-memory framebuffer (`0 MiB` VRAM overhead, `0%` GPU tax).
- Ships three frontends over the same Studio UI logic:
  - **`omegapulsar-ui`** — desktop Wayland (`wl_shm`) + PipeWire/Pulse audio (`06_plat_wayland.om`, `08_audio_pulse.om`).
  - **`omegapulsar-drm`** — bare-metal zero-socket Linux DRM/KMS + `evdev` + raw ALSA PCM (`07_plat_drm.om`, `08_audio_alsa.om`).
  - **`omegapulsar-rec`** — scripted offscreen UI capture to `.mp4` or lossless `.spv` (`07_plat_record.om`).
- Talks to `omegapulsar --pipe` via `09c_sd_ipc.om` and exports universal MP4s via `bin/om-media encode`.

### 3. Pure-Omega Media & Vector Engine (`src/img/` → `bin/om-media`, `bin/spv2mp4`)
- Self-contained image, vector, audio, and video codecs with zero external libraries:
  - **Images & Vectors:** PNG (`03_png.om`), QOI (`04_qoi.om`), deflate (`02_deflate.om`), SVG rasterizer (`14_svg.om`).
  - **Video & Audio:** Lossless `SPV1` (`07_spv.om`), WAV (`09_wav.om`), H.264 Constrained Baseline (`10b_h264_enc.om`), AAC-LC stereo (`10c_aac_enc.om`), ISO BMFF MP4 muxing & FLAC audio (`10_mp4_av.om`), SHA-256 integrity (`08_sha256.om`).
- Powers `bin/om-media` (`drawtext`, `fit`, `overlay`, `svg2png`, `png2spv`, `spv-edit`, `encode`) and `bin/spv2mp4` (`--verify` tamper check).

### 4. Pluggable GPU Engine (`src/gpu/` → `bin/omega-{flux3,ltx25}-worker`)
- **Shared model & math code:** GGUF/safetensors readers (`gguf.om`, `st_read.om`), tokenizers (`gguf_tok.om`, `qwen_bpe.om`), diffusion math (`dit_math.om`), feathered masked edits (`mask_edit.om`), and TSV worker IPC (`worker_io.om`).
- **Shared SPIR-V 1.3 shaders:** `spv_asm.om`, `spv_dit.om`, `spv_gguf.om`, `spv_conv3d.om`, `spv_diff_a.om`, `spv_diff_b.om` — written once and lowered per GPU architecture.
- **Hardware backends** *(converging on a unified `gpu_abi.om` interface — see [COMPATIBILITY.md](COMPATIBILITY.md) for live silicon verdicts)*:
  - **NVIDIA Ada (`sm_89`, RTX 4060–4090):** `nvrm_ctx.om`, `qmd_v3.om`, `sm89_enc.om`, `spv_sm89_cc.om` (**`VISUALLY_VERIFIED`**).
  - **NVIDIA Ampere (`sm_86`, RTX 3060–3090):** `sm86_arch.om` on `nvrm_ctx.om` / `qmd_v3.om` (host **`PASS`**, silicon **`BLOCKED_HARDWARE`**).
  - **NVIDIA Blackwell (`sm_120`, RTX 5070–5090):** `bw_arch.om`, `qmd_v5.om`, `sm120_enc.om`, `spv_sm120_cc.om` (host **`PASS`**, silicon **`BLOCKED_HARDWARE`**).
  - **AMD RDNA 3/4 (RX 7000/9000):** `rdna3_arch.om`, `rdna3_enc.om` (in progress, silicon **`BLOCKED_HARDWARE`**).
  - **Intel Arc Xe2 (Alchemist/Battlemage):** `xe2_arch.om`, `xe2_enc.om` (in progress, silicon **`BLOCKED_HARDWARE`**).
  - **Opt-in Vulkan 1.1 bridge (`--backend vk`):** `vk_link_std.om`, `vk_rt_std.om` (in progress for immediate cross-vendor coverage).

---

## How a Single Generation Flows

1. You run `./omegapulsar` (or click **Generate** in the Studio UI, which sends a line over `--pipe`).
2. `src/03_config.om` and `src/06_presets.om` validate flags, preset weights, `--vram`, and `--backend`.
3. `src/05_worker.om` spawns the selected worker with `OMEGAPULSAR_VRAM_MB` and `OMEGAPULSAR_DEBUG` forwarded at high priority.
4. The worker loads model weights, picks resident vs. streamed execution based on live/capped VRAM, runs the compiled compute shaders, and writes PNG or SPV1 (+ WAV) to `out/`.
5. `src/04_recipes.om` appends the job to `recipes.tsv`; video exports run through `bin/om-media encode` for universal H.264 + AAC-LC playback.

---

## Where Do I Make My Change?

| Goal | File(s) to Edit |
| :--- | :--- |
| Add a model preset | `models/<name>.tsv` (keys: `diffusion`, `llm`, `vae`, `audio_vae`, `steps`, `cfg`, `kind`, optional `worker`) |
| Plug in a custom worker binary | Set `worker\tbin/<my-worker>` in `models/<name>.tsv` (implements TSV pipe protocol in `src/gpu/worker_io.om`) |
| Add or change a CLI flag / `--check` | `src/01_rt.om`, `src/03_config.om`, `src/05_worker.om`, `src/06_presets.om`, `tests/cli_contract_test.om` |
| Edit UI header, tabs, or chrome | `src/ui/10a_studio_chrome.om` |
| Edit prompt box / composer bar | `src/ui/10b_studio_composer.om` |
| Edit inspector, Pro Options, or VRAM UI | `src/ui/10c_studio_inspector.om`, `src/ui/09_sd_worker.om` |
| Edit modals, palette, or shortcuts | `src/ui/10d_studio_overlays.om` |
| Edit canvas, zoom/pan, mask brush, compare | `src/ui/10e_studio_stage.om` |
| Edit UI presets, GPU telemetry, or pipe IPC | `src/ui/09a_sd_presets.om`, `src/ui/09b_sd_telemetry.om`, `src/ui/09c_sd_ipc.om` |
| Edit display or audio OS backend | `src/ui/06_plat_wayland.om`, `src/ui/07_plat_drm.om`, `src/ui/08_audio_alsa.om`, `src/ui/08_audio_pulse.om` |
| Add PNG / SVG / SPV / MP4 media features | `src/img/13_om_media.om`, `src/img/14_svg.om`, `src/img/10b_h264_enc.om`, `src/img/10c_aac_enc.om` |
| Add a GPU backend or compute shader | `src/gpu/spv_*.om`, arch/encoder module under `src/gpu/`, register in `src/UNITS.tsv`, wire target in `build.om` |

> **Contributor rule of thumb:** Keep every new `.om` file registered 1:1 in `src/UNITS.tsv`, use zero Python / C / C++, and verify host changes with `./build test` (never call a host pass GPU qualification — see [CONTRIBUTING.md](../CONTRIBUTING.md)).
