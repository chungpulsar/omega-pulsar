# OmegaPulsar Architecture (`0.0.0 -> 1.0.0` Ground-Up Blueprint)

**Complete, ground-up system architecture for OmegaPulsar — a 100% clean-room MIT Pure-Omega local AI image & video generation studio.**

> **Target Release:** `1.0.0` (governed by `release/CURRENT.tsv`, `docs/ROADMAP-1.0.md`, and `docs/COMPATIBILITY.md`).
> **Pinned Compiler:** `omc-x86_64` (Omega `2.1.0`, SHA-256 `655f9131e8754cd8f59316f3570e3443588b79bec077e483abd91594012a47a2`).
> **Normative Precedence:** Where this architecture document summarizes an interface, gate, or rule, `release/CURRENT.tsv`, `docs/adr/`, `docs/ENGINEERING-HANDBOOK.md`, `docs/OM-CODING-GUIDE.md`, and the executable gates (`./build test`, `./build release-gate`, `./build test-gpu`) are authoritative.

---

## 1. Core Architectural Laws

Every subsystem in OmegaPulsar obeys five standing design laws:

| Law | Principle | How It Is Enforced |
|---|---|---|
| **1. Single Inspectable Chain** | One pinned compiler (`omc 2.1.0`), one Pure-Omega build coordinator (`build.om`), zero C/C++/CUDA/Python runtime dependencies, zero `LicenseRef-SRCL`. | `release/CURRENT.tsv` + `./build release-gate` (`checks=17`, `mutants=16/16`). |
| **2. Explicit Unit Composition** | Every binary is built by explicit ordered concatenation of `.om` units (zero hidden `#include`/imports, zero `libc`, zero external linker). | `build.om` build recipes + `src/UNITS.tsv` (60/60 modules mapped to owning gates). |
| **3. Declarative Config vs. Codegen** | Model weights, defaults, and release truth live in plain `.tsv` manifests (`models/*.tsv`, `release/CURRENT.tsv`), never hardcoded inside workers or UI. | Preset loader (`src/06_presets.om`, `src/ui/09_sd_worker.om`) + `release_gate.om`. |
| **4. Fail-Closed Boundaries** | Invalid dimensions, missing prompts, 0-stroke masked edits, tampered MP4s, or mismatched GPU dispatches exit non-zero and write zero corrupt bytes. | `wio_validate_req`, `vk_rt.om` dispatch guards, `UI_OFFSCREEN_TEST`, `WORKER_IPC_TEST`, `PIXEL_VERIFY_TEST`. |
| **5. Proof-Backed Layers** | Every architectural layer maps to an executable gate and (for GPU/visual claims) an immutable commit-bound receipt under `evidence/` + direct visual inspection. | `./build test` (9 suites), `./build test-gpu` (12 cases + `pixel_verify`), `./build report`. |

---

## 2. System Layer Architecture

```mermaid
flowchart TD
    subgraph L0["Layer 0: Trust Anchor & Build Coordinator"]
        OMC["Pinned omc-x86_64 (Omega 2.1.0)<br/>SHA-256 in release/CURRENT.tsv"]
        BLD["build.om (Pure-Omega Builder)<br/>all · gpu-workers · test · release-gate · test-gpu · report · release"]
        OMC --> BLD
    end

    subgraph L1["Layer 1: Shared Pure-Omega Libraries (Zero Duplication)"]
        IMG["src/img/ (12 units)<br/>IO · Deflate · PNG · QOI · SPV1 · SHA-256 · WAV · MP4 A/V"]
        GPUCORE["src/gpu/ Shared Vulkan 1.1 & SPIR-V 1.3 Core<br/>vk_slot · vk_rt · vk_link · spv_asm · spv_diff_a/b · spv_gguf · spv_dit · spv_conv3d"]
        GPUIO["src/gpu/ Shared I/O, Tokenizers & Edit Ops<br/>gguf · st_read · gguf_tok · qwen_bpe · vk_ops · dit_math · worker_io · mask_edit · png_out · spv_out"]
    end

    subgraph L2["Layer 2: Composed Static Binaries & Vulkan 1.1 GPU Workers"]
        SDXL["bin/omega-vk-worker<br/>SDXL-Turbo (CLIP-L/G + UNet + VAE)"]
        FLUX["bin/omega-flux3-worker<br/>FLUX.3 Klein (Qwen3-VL + 33-blk DiT + Flux2 VAE Enc/Dec)"]
        WAN["bin/omega-wan22-worker<br/>Wan 2.2 TI2V-5B (UMT5-XXL + DiT + 3D VAE)"]
        LTX["bin/omega-ltx25-worker<br/>LTX-2.5 22B (Gemma4 + Dual DiT + 3D Depth-to-Space VAE + Audio)"]
        MP4["bin/spv2mp4<br/>SPV1 + WAV -> MP4 Muxer & --verify"]
    end

    subgraph L3["Layer 3: User & Agent Surfaces"]
        CLI["omegapulsar (src/01..08)<br/>One-shot · --agent · --pipe · --pull · --notes · --recipe"]
        UI["omegapulsar-ui (src/ui/01..11)<br/>Native Wayland Studio · Draft/Balanced/Quality · 2x Crisp · Animate · Compare"]
        PRESETS["models/*.tsv<br/>Declarative Model Presets"]
        STATE["Studio State on Disk<br/>out/ · recipes.tsv · notes.txt · cache/"]
    end

    subgraph L4["Layer 4: Verification Gates & Immutable Receipts"]
        T1["./build test (9 Pure-OM Suites + Negative Controls)"]
        T2["./build release-gate (14 Checks + 15 Shadow-Copy Mutants)"]
        T3["./build test-gpu (12-Case 4-Model Matrix + pixel_verify)"]
        EV["evidence/ (Append-Only Receipts + FAILURE_LEDGER.tsv)"]
        REP["./build report (Machine-Generated Status)"]
    end

    BLD --> L1
    IMG --> MP4
    IMG --> L2
    GPUCORE --> L2
    GPUIO --> L2
    PRESETS --> CLI
    PRESETS --> UI
    CLI -->|TSV IPC stdin/stdout| L2
    UI -->|TSV IPC stdin/stdout| L2
    L2 --> STATE
    MP4 --> STATE
    L2 --> T3
    L3 --> T1
    L0 --> T2
    T3 --> EV
    EV --> REP
```

---

## 3. Ground-Up Construction Plan (`0.0.0 -> 1.0.0`)

How OmegaPulsar is constructed from an empty directory (`0.0.0`) to a fully qualified `1.0.0` studio, where **each phase must pass its own executable gate before the next phase begins**:

| Phase | Version | What Gets Built (Exact Dependency Order) | Exit Gate Required Before Next Phase |
|---|---|---|---|
| **Phase 0** | `0.0.0` | Pin `omc-x86_64` SHA-256 in `release/CURRENT.tsv`, freeze MIT `LICENSE` SHA-256, create `build.om` coordinator, `docs/ROADMAP-1.0.md`, and `docs/adr/0001-worker-ipc-and-gates.md`. | `omc` compiles `build.om` -> `./build` cleanly. |
| **Phase 1** | `0.1.0` | **Pure-Omega Media & Hash Core (`src/img/01..12`):** dynamic `g_rgba` pool, zlib deflate, PNG/QOI codecs, SPV1 video container, FIPS 180-4 SHA-256, WAV reader, MP4 A/V muxer & `--verify` reader (`bin/spv2mp4`). | `SPV_CODEC_TEST PASS` + `MP4_READ_TEST PASS` + 1-bit tamper `VERIFY FAIL`. |
| **Phase 2** | `0.2.0` | **CLI, Presets & Agent IPC (`src/01..08`, `models/*.tsv`):** flag/size/step validation (64..4096, <= 9.4 MP), `O(1)` tail-read `recipes.tsv`, `--agent` plain-text blocks, `--pipe` warm-VRAM loop, `--notes`/`--note-done`, opt-in `--pull`. | `CLI_CONTRACT_TEST PASS` + `AGENT_PIPE_TEST PASS` (with bogus-flag/size/step negative controls). |
| **Phase 3** | `0.3.0 -> 0.4.0` | **Native Wayland Studio UI (`src/ui/01..11`):** zero-dependency Wayland client, TTF + bounds-guarded bitmap font fallback, filmstrip + lineage badges, canvas zoom/pan/mask brush, 3-state job enum (`0` gen / `1` masked edit / `2` unmasked upscale), `Draft`/`Balanced`/`Quality` pills, `Animate` drawer, Hold-`C` Compare, Agent chat panel. | `UI_OFFSCREEN_TEST PASS` (13 deterministic framebuffer states + `0`-stroke Masked Edit negative control + 4-distro minimal container CI). |
| **Phase 4** | `0.5.0 -> 0.7.0` | **Shared Vulkan 1.1 + SPIR-V 1.3 Compute Core (`src/gpu/`):** `vk_slot`, `vk_rt` (fail-fast dispatch guards), `vk_link` (static-ELF Vulkan linker), `spv_asm`, `spv_diff_a/b`, `spv_gguf`, `spv_dit`, `spv_conv3d`, `gguf`, `st_read`, `vk_ops` (16 MiB staging + F16->BF16 LUT), `worker_io` (`wio_validate_req`), `mask_edit` (Catmull-Rom 2x Crisp up to 9.4 MP + 12 px feather), `png_out`, `spv_out`. | `PURE_OMEGA_TEST PASS` (`VK_GEMM max_err_u32_ulp=0`, `VK_GGUF Q8_0+Q4_K`), `MASK_EDIT_TEST PASS`, `WORKER_IPC_TEST PASS`, `PIXEL_VERIFY_TEST PASS`. |
| **Phase 5** | `0.8.0 -> 0.9.0` | **Four Composed GPU Workers (`bin/omega-{vk,flux3,wan22,ltx25}-worker`):** compose each worker by ordered concatenation of Phase-4 shared units + thin model graph; install atomically (`.new -> mv -f`). | All 4 workers build `OK` + pass `./build test-gpu` automated `pixel_verify` & `spv2mp4 --verify`. |
| **Phase 6** | `1.0.0` | **5-Pillar Governance & Visual Qualification:** `tests/release_gate.om` (`checks=14`), `tests/test_release_gate.sh` (`mutants=15/15`, `UNITS.tsv` orphan audit, `LESSONS.tsv` cross-check, `.env` refusal), `evidence/gpu-gate-<sha>.<hash>.tsv` + `FAILURE_LEDGER.tsv` (`dirty=0`), `./build report`, `RELEASE_LOCK`, `evidence-immutable.yml`, and **12/12 `VISUALLY_VERIFIED`** sign-off. | Single clean commit passing `./build release-gate`, `./build test`, `./build test-gpu`, Hostile Review (`0 BLOCKER`, `0 MAJOR`), and visual inspection. |

---

## 4. End-to-End Request Lifecycle Diagrams

### 4.1 Still Generation, Masked Edit & Image Ref (`flux3-klein` / `sdxl-turbo`)

```mermaid
sequenceDiagram
    participant U as User / Coding Agent
    participant F as omegapulsar / omegapulsar-ui
    participant W as omega-flux3-worker (Warm VRAM)
    participant GPU as Vulkan 1.1 GPU (SPIR-V 1.3)

    U->>F: Prompt + optional --init / --mask / --ref / 2x Crisp
    F->>F: Validate size (64..4096, <=9.4 MP), steps (1..100), is_edit (0|1|2)
    F->>W: 1-line TSV on stdin (out, W, H, steps, cfg, seed, ref, neg, prompt, init, mask, strength)
    W->>W: Fail-closed wio_validate_req (ERR if empty out or empty prompt without init)
    alt Unmasked 2x Crisp Upscale (meActive == 1)
        W->>W: Catmull-Rom bicubic + 3x3 unsharp mask (<0.5s, up to 4096x4096)
    else Generation / Masked Edit / Image Ref
        opt --init or --ref present
            W->>GPU: Flux2 VAE Encoder (Cin 3->4 padded) -> fwInitLat / fwRefLat
        end
        W->>GPU: Text Encoder (Qwen3-VL 4B or CLIP-L+CLIP-G)
        loop Euler Steps (st = 0..steps-1)
            W->>GPU: DiT / UNet step (target t=sCur, ref t=0, txt t=0) + latent mask blend
            W-->>F: PROG <st+1> <steps>
        end
        W->>GPU: VAE Decoder -> RGB pixels
        W->>W: 12 px feathered composite (outside-mask bit-exact) + dynamic PNG encode
    end
    W-->>F: OK
    F->>F: Append row to recipes.tsv & display / emit --agent block
```

### 4.2 Video + Audio I2V (`wan22-ti2v-5b` / `ltx25-22b`)

```mermaid
sequenceDiagram
    participant F as omegapulsar / omegapulsar-ui (Animate)
    participant W as omega-ltx25-worker / omega-wan22-worker
    participant GPU as Vulkan 1.1 GPU
    participant M as bin/spv2mp4

    F->>W: TSV with vid, frames=N, fps=N, audio=0|1, init=out/NNNN.png
    W->>W: wio_validate_req + spvo_load_init (PNG -> g_rgba)
    W->>GPU: Gemma4-12B (48L streamed) or UMT5-XXL Q8_0 (prompt cached)
    loop Denoising Steps
        W->>GPU: Dual Video+Audio DiT (Q4_K/Q8_0 streamed chunks)
        W-->>F: PROG <st+1> <steps>
    end
    W->>GPU: 3D VAE Decoder (per-frame chunked im2col3d + Depth-to-Space + stats denorm)
    W->>W: Unpatchify (px*4+py) + frame-0 I2V anchor -> write out/NNNN.spv + out/NNNN.wav
    W-->>F: OK
    F->>M: ./bin/spv2mp4 out/NNNN.spv out.mp4 && --verify out.mp4
    M-->>F: VERIFY PASS
```

---

## 5. SPIR-V 1.3 Kernel Inventory (`src/gpu/spv_*.om`)

All GPU compute shaders are emitted directly as raw SPIR-V 1.3 bytecode by Pure-Omega functions (zero `glslang`, zero `nvcc`, zero external shader compilers):

| Source File | Kernel Function | Workgroup | Role | Used By |
|---|---|---|---|---|
| `spv_diff_a.om` | `emit_k0_bf16_gemm` | `16×16×1` | Shared-memory tiled BF16 GEMM (`WORK/WT0/WT1` + bias + res) | All 4 workers |
| `spv_diff_a.om` | `emit_k1_cast_bf16` | `256×1×1` | F32 -> packed BF16 pair casting | All 4 workers |
| `spv_diff_a.om` | `emit_k2_im2col3x3_bf16` | `16×16×1` | 2D 3×3 `im2col` (paired BF16, `Cin % 2 == 0`, 10 push constants) | SDXL, Flux2 VAE, Wan22, LTX25 Audio |
| `spv_diff_a.om` | `emit_k5_geglu` | `256×1×1` | Fused GEGLU activation | SDXL UNet |
| `spv_diff_a.om` | `emit_k8_emb_add` | `256×1×1` | Broadcast timestep embedding add | SDXL UNet |
| `spv_diff_a.om` | `emit_k9_res_add` | `256×1×1` | Scaled residual add (`alpha*A + beta*B`) | All 4 workers |
| `spv_diff_a.om` | `emit_k10_concat` | `256×1×1` | Channel-wise UNet skip concatenation | SDXL UNet |
| `spv_diff_a.om` | `emit_k11_upsample2x` | `256×1×1` | Spatial 2× nearest upsample | SDXL, Flux2 VAE, Wan22 |
| `spv_diff_a.om` | `emit_k12_silu` | `256×1×1` | SiLU activation (`x / (1 + exp(-x))`) | All 4 workers |
| `spv_diff_a.om` | `emit_k13_clip_act` | `256×1×1` | CLIP QuickGELU (`mode=0`) / GELU (`mode=1`) | SDXL CLIP-L / CLIP-G |
| `spv_diff_b.om` | `emit_k3_groupnorm` | `256×1×1` | 32-group GroupNorm + optional SiLU (8 PCs, `gx=32`) | SDXL, Flux2 VAE |
| `spv_diff_b.om` | `emit_k4_layernorm` | `256×1×1` | Per-token LayerNorm | SDXL CLIP & UNet |
| `spv_diff_b.om` | `emit_k6_attn_hd64` | `64×1×1` | Online FlashAttention (`hd=64`, causal when `Nkv==0`) | SDXL CLIP & UNet |
| `spv_diff_b.om` | `emit_k7_attn_hd512` | `256×1×1` | Online FlashAttention (`hd=512`, single-head VAE mid-attn) | SDXL VAE, Flux2 VAE |
| `spv_gguf.om` | `emit_gguf_q8_0` / `q4_k` / `q6_k` | `16×16×1` | Quantized GGUF dequantize + GEMM (`Q8_0`, `Q4_K`, `Q6_K`) | FLUX.3, Wan22, LTX25 |
| `spv_dit.om` | `emit_dit_rmsnorm` / `adaln` / `rope128` / `attn128` / `swiglu` / `gate_add` | `256×1×1` / `128×1×1` | Shared DiT transformer primitives (interleaved + split RoPE) | FLUX.3, Wan22, LTX25 |
| `spv_conv3d.om` | `emit_vid_im2col3d_bf16` | `16×16×1` | 3D 3×3×3 `im2col` (causal, non-causal symmetric replicate, single-frame chunking) | Wan22 VAE, LTX25 VAE |
| `spv_conv3d.om` | `emit_vid_upsample_t2x` | `256×1×1` | Temporal 2× frame upsampling | Wan22 VAE |
| `spv_conv3d.om` | `emit_vid_depth_to_space` | `16×16×1` | 3D/2D/1D Depth-to-Space (`in_ch = ((c*st+pt)*sh+py)*sw+px`, `tTrim`) | LTX25 VAE |

---

## 6. Vulkan VRAM Arena Maps (Exact Verified Offsets)

Every worker allocates a fixed set of Vulkan device-local buffers (`VK_BUF_WORK`, `VK_BUF_WT` / `WT0`, `VK_BUF_LORA` / `WT1`, and `VK_BUF_STAGE` 16 MiB) with non-overlapping byte offsets:

### 6.1 FLUX.3 Klein DiT (`src/gpu/flux3_vk.om`)
| Region | Byte Offset | Size / Role |
|---|---:|---|
| `F3_W_IMG` | `0x00000000` | `32 MiB` — target + ref image patch latents `[nImg+nRef, 128]` |
| `F3_W_TXT` | `0x02000000` | `32 MiB` — Qwen3-VL 4B text embeddings `[nTxt, 20480]` |
| `F3_W_JOINT` | `0x04000000` | `64 MiB` — projected joint stream `[nImg+nRef+nTxt, 3072]` |
| `F3_W_XMOD` / `Q` / `K` / `V` / `O` / `UPD` | `0x08000000 .. 0x1c000000` | `6 × 64 MiB` — AdaLN, attention Q/K/V/O, parallel residual update |
| `F3_W_MLP1` / `MLP2` / `BF16` | `0x20000000 .. 0x48000000` | `384 MiB + 256 MiB + 128 MiB` — SwiGLU MLP & BF16 staging |
| `F3_W_COS` / `SIN` | `0x50000000 .. 0x50400000` | `2 × 4 MiB` — 4D axial RoPE cos/sin tables |
| `F3_M_EIMG` .. `F3_M_SIMG0` | `0x50800000 .. 0x50860000` | `7 × 64 KiB` — shared AdaLN modulation tables (`t=sCur` & `t=0`) |
| `F3_W_TVEC` / `F3_W_OUT` | `0x50c00000` / `0x52000000` | Timestep vectors & final velocity output `[nImg, 128]` |

### 6.2 SDXL-Turbo (`src/gpu/sdxl_vk.om`, `WORK` = 1.125 GiB, `WT0`/`WT1` = 3.5 GiB each)
| Region | Byte Offset | Role |
|---|---:|---|
| `SX_W_A` / `B` / `R` | `0x00000000`, `0x08000000`, `0x10000000` | `3 × 128 MiB` — ping-pong UNet/VAE/CLIP activations |
| `SX_W_IM` / `TMP` | `0x18000000`, `0x24000000` | `192 MiB` `im2col` + `128 MiB` scratch |
| `SX_W_Q` / `K` / `V` / `O` | `0x2c000000 .. 0x2f000000` | `4 × 16 MiB` — attention Q/K/V/O |
| `SX_W_CTX` / `EMB` / `EMBS` | `0x30000000`, `0x30200000`, `0x30210000` | CLIP `77×2048` context & timestep/label embeddings |
| `SX_W_SKIP` | `0x31000000` (`stride 0x01800000`) | 9 UNet skip slots (`9 × 24 MiB = 216 MiB`) |

### 6.3 3D Video VAEs (`ltx25_vae.om` & `wan22_vae.om`, `WORK` = 512 MiB)
- **LTX-2.5 (`ltx25_vae.om`):** `A` `0x00000000` (80 MiB), `B` `0x05000000` (80 MiB), `R` `0x0a000000` (80 MiB), `TMP` `0x0f000000` (96 MiB), `IM` `0x15000000` (176 MiB) — single-frame chunked `im2col3d` guarantees zero overlaps up to `512×512 T=9`.
- **Wan 2.2 (`wan22_vae.om`):** `A` `0x00000000` (96 MiB), `B` `0x06000000` (96 MiB), `R` `0x0c000000` (96 MiB), `IM` `0x12000000` (288 MiB), `TMP` `0x24000000` — causal 3D convolution decoder.

### 6.4 LTX-2.5 Audio VAE (`src/gpu/ltx25_audio.om`, `WORK` = 512 MiB)
- **28 BF16 2D conv layers** (`audio_vae.decoder.*` from `models/ltx2.5/ltx-2.5-audio-vae-bf16.safetensors`) decoding `[T_lat, 16, 8]` audio latents -> `[4*T_lat, 64, 2]` stereo mel spectrogram (`l2aMel f32 65536`) -> 24 kHz stereo PCM (`l2aPcm f32 262144`).
- **Offsets:** `L2A_W_A` `0x00000000` (64 MiB), `L2A_W_B` `0x04000000` (64 MiB), `L2A_W_R` `0x08000000` (64 MiB), `L2A_W_IM` `0x0c000000` (128 MiB), `L2A_W_TMP` `0x14000000`.

---

## 7. Binary, Wire & Studio Disk Contracts

### 7.1 CLI/UI <-> Worker TSV IPC (ADR-0001)
- **Startup:** Worker writes `READY\n` on `stdout` once models/pipelines are ready.
- **Request line (`stdin`):**
  - 9-column plain txt2img: `out\tW\tH\tsteps\tcfg\tseed\tsampler\tref\tprompt\n`
  - 10+-column extended: `out\tW\tH\tsteps\tcfg\tseed\tsampler\tref\tneg\tprompt[\tlora][\tinit\tmask\tstrength | \tvid\tframes=N\tfps=N\taudio=0|1[\tinit=path]]\n`
- **Fail-closed validation (`wio_validate_req`):** Missing `out` -> `ERR parse\n`; empty `prompt` when `init` is empty -> `ERR missing prompt\n` (zero output files written).
- **Responses (`stdout`):** `PROG <cur> <tot>\n`, `OK\n`, or `ERR <reason>\n`. Shutdown: `quit\n`.

### 7.2 SPV1 Video Container (`src/gpu/spv_out.om`, `src/img/07_spv.om`)
- **32-byte header:** `"SPV1"` (`4 B`), `width` (`u32 LE`), `height` (`u32 LE`), `fps` (`u32 LE`), `version=1` (`u32 LE`), `nframes` (`u32 LE`), `flags` (`u32 LE`, bit 0 = companion `.wav`), `reserved=0` (`u32 LE`).
- **Frame table:** `nframes × 12 B` (`offset u64 LE`, `length u32 LE`).
- **Payloads:** Spec-compliant QOI RGB frames (`"qoif"`, `w BE`, `h BE`, `channels=3`, `colorspace=0`, 8-byte end marker `00..01`).

### 7.3 Studio Disk State (Self-Contained Workspace)
- `models/*.tsv`: Tab-separated `key\tvalue` presets (`kind`, `model`/`diffusion`/`llm`/`t5xxl`/`vae`/`audio_vae`, `steps`, `cfg`, `sampler`, `note`).
- `recipes.tsv`: Append-only TSV log (`id`, `model`, `w`, `h`, `steps`, `cfg`, `seed`, `path`, `ms`, `prompt`, `neg`, `sampler`, `lora`, `ref`, `timestamp_utc`, `init`, `mask`, `strength`).
- `notes.txt`: Pending UI highlight fix notes (`id`, `image`, `mask`, `region`, `text`), cleared via `--note-done <id>`.
- `out/`: Generated `NNNN.png`, `NNNN_mask.png`, `NNNN.spv`, `NNNN.wav`.
- `cache/`: Isolated Vulkan driver shader cache.

### 7.4 Pure-Omega Audio Pipeline (Generation, WAV, MP4 Mux & UI Playback)
1. **Dual-Stream Generation (`ltx25_worker.om` + `ltx25_audio.om`):** When `audio=1` on `ltx25-22b`, the 22B Dual Video+Audio DiT denoises audio latents (`Ta × 128`) alongside video latents, then decodes them via the 28-layer BF16 Audio VAE into stereo mel spectrograms and 24 kHz stereo float PCM (`l2a_mel_to_pcm`).
2. **Soft-Limited WAV Output (`spv_out.om`):** `spvo_write_wav` peak-normalizes / soft-limits stereo float PCM to **-3 dB (`0.707`)** and writes a standard **44-byte RIFF/WAVE 16-bit signed stereo PCM `.wav` at 24,000 Hz** (`out/NNNN.wav`, paired with `out/NNNN.spv` `flags` bit 0 = `1`).
3. **MP4 A/V Muxing & Verification (`src/img/{09_wav,10_mp4_av,11_spv2mp4,12_mp4_read}.om`):** `bin/spv2mp4` auto-detects the companion `.wav`, muxes video + audio into a single ISO BMFF `.mp4`, and `--verify` checks structural + payload integrity (rejecting 1-bit corruption). `tests/gpu_receipt.om` additionally verifies the companion `.wav` exists with `> 44` bytes.
4. **Native Studio UI Playback (`src/ui/`):** Frame-accurate scrub-synced `.wav` playback (`aud_make_seek_wav`) when scrubbing or playing `SPV1` clips; automatically displays muted `Off (LTX-2.5)` capability hint when silent `wan22-ti2v-5b` is active.

---

## 8. Complete 63-Module Subsystem Map (`src/UNITS.tsv`)

Every `.om` file under `src/` is registered in `src/UNITS.tsv` (enforced by `tests/test_release_gate.sh`):

- **CLI & Agent Frontend (`src/01..08`, 8 units):** `01_rt` (syscalls/globals), `02_buf` (formatting), `03_config` (arg/dimension/step validation), `04_recipes` (`O(1)` tail `recipes.tsv` + `notes.txt`), `05_worker` (pipe IPC client), `06_presets` (`models/*.tsv` + opt-in `--pull`), `07_repl` (`--pipe` REPL), `08_agent` (`--agent` block output & `main`).
- **Media Codecs (`src/img/01..12`, 12 units):** `01_io`, `02_deflate`, `03_png`, `04_qoi`, `05_raw`, `06_main`, `07_spv`, `08_sha256`, `09_wav`, `10_mp4_av`, `11_spv2mp4`, `12_mp4_read`.
- **Vulkan GPU Engine (`src/gpu/`, 33 units):**
  - Runtime & linker (5): `vk_slot`, `vk_rt`, `vk_link`, `vk_ops`, `vk_diff_rt`.
  - SPIR-V 1.3 shaders (6): `spv_asm`, `spv_diff_a`, `spv_diff_b`, `spv_gguf`, `spv_dit`, `spv_conv3d`.
  - Shared I/O, math & edit ops (10): `gguf`, `st_read`, `gguf_tok`, `qwen_bpe`, `dit_math`, `worker_io`, `mask_edit`, `png_out`, `spv_out`, `flux2_vae`.
  - Model graphs & workers (12): `sdxl_vk`, `qwen3_vk`, `flux3_vk`, `flux3_worker`, `umt5_vk`, `wan22_vk`, `wan22_vae`, `wan22_worker`, `ltx25_vk`, `ltx25_vae`, `ltx25_audio`, `ltx25_worker`.
- **Native Wayland Studio UI (`src/ui/`, 10 units):** `01_ui_core`, `02_font_raster`, `03_ttf`, `04_editor_picker`, `05_plat_web`, `06_plat_wayland`, `08_canvas_gallery`, `09_sd_worker`, `10_studio_ui`, `11_agent_worker`.

---

## 9. Threat Model, Trust Boundaries & Failure Modes

| Boundary | Untrusted Inputs | Trusted Anchors | Fail-Closed Defenses |
|---|---|---|---|
| **Build & Release** | Modified docs/presets, accidental `.env` secrets, local path leaks, `LicenseRef-SRCL` contamination | Pinned `omc-x86_64` SHA-256 (`release/CURRENT.tsv`), MIT `LICENSE` SHA-256 | `./build release-gate` (`checks=14`, `mutants=15/15`), `.git/hooks/pre-commit`, `.github/workflows/evidence-immutable.yml`, `RELEASE_LOCK`. |
| **CLI & Worker IPC** | Malformed flags, out-of-range dimensions (`> 9.4 MP`), empty prompts, truncated TSV lines | Validated `src/03_config.om` & `wio_validate_req` | Non-zero exit / `ERR missing prompt` / `ERR parse`, zero corrupt output files written. |
| **Model Weights & Media** | Corrupt/truncated `safetensors`/`GGUF`/PNG/SPV1/MP4 files | Exact header & magic checks + `bin/spv2mp4 --verify` | Header guards refuse bad weights before GPU alloc; `pixel_verify.om` rejects flat/bleed/inverted outputs; `spv2mp4 --verify` rejects 1-bit MP4 corruption. |
| **GPU Execution** | Mismatched push-constant counts, OOB dispatches, VRAM overlaps | `vk_rt.om` / `vk_ops.om` dispatch guards + verified arena maps | Fail-fast before `vkCmdDispatch` (prevents Vulkan GPU hangs); Omega always-on runtime traps `101..114` prevent memory corruption. |
| **Evidence & Receipts** | Dirty working trees, overwritten/edited past receipts | Append-only `evidence/` (`dirty=0`) | `tests/gpu_receipt.om` refuses to write into `evidence/` when `dirty != 0`; pre-commit & CI block any modification/deletion of existing `evidence/*` files. |
