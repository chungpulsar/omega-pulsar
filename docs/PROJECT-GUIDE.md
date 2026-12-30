# OmegaPulsar Project Guide (How Everything Fits Together)

Because Pure Omega (`om2`) has **no `import` or `#include`**, [`build.om`](../build.om) builds each binary by **concatenating `.om` files in order** and piping them into `./omc-x86_64`. Once you see the 4 layers and which files feed which binary, the whole repo is very simple.

---

## 1. The Big Picture (5 Folders, 6 Binaries)

```mermaid
flowchart LR
    subgraph BUILD["build.om (The Only Build Coordinator)"]
        B["./build all · ./build gpu-workers · ./build test"]
    end

    subgraph CLI_SRC["src/01..08 + src/os/"]
        S1["01_rt → 08_agent.om"]
    end
    subgraph IMG_SRC["src/img/01..12"]
        S2["PNG · QOI · SPV1 · WAV · H.264/FLAC MP4 · SHA-256"]
    end
    subgraph UI_SRC["src/ui/01..11"]
        S3["Wayland · TTF · Canvas · Studio UI"]
    end
    subgraph GPU_SRC["src/gpu/ (Shared Core + 2 Models)"]
        G_CORE["Shared: vk_* · spv_* · gguf · st_read · flux2_vae"]
        G_F3["FLUX.3: qwen3_vk + flux3_vk + flux3_worker"]
        G_LX["LTX-2.5: gguf_tok + ltx25_vk + ltx25_vae + ltx25_audio + ltx25_worker"]
    end

    S1 --> BIN_CLI["./omegapulsar (CLI)"]
    S2 --> BIN_MP4["./bin/spv2mp4 (Video Exporter)"]
    S2 --> BIN_UI["./omegapulsar-ui (Desktop UI)"]
    S3 --> BIN_UI
    G_CORE --> BIN_F3["./bin/omega-flux3-worker"]
    G_F3 --> BIN_F3
    G_CORE --> BIN_LX["./bin/omega-ltx25-worker"]
    G_LX --> BIN_LX
```

---

## 2. What Happens When You Run a Prompt (End-to-End Flow)

```mermaid
sequenceDiagram
    actor You
    participant CLI as ./omegapulsar (or UI)
    participant Preset as models/*.tsv + 06_presets.om
    participant Worker as bin/omega-*-worker
    participant GPU as Direct SM_89 SASS + NVRM/UVM → RTX 4090
    participant Out as out/NNNN.png or .spv

    You->>CLI: ./omegapulsar --model flux3-klein "a red fox..."
    CLI->>Preset: Read models/flux3-klein.tsv (paths, steps, cfg)
    Preset-->>CLI: Pick ./bin/omega-flux3-worker
    CLI->>Worker: Spawn worker over stdin/stdout pipe
    Worker-->>CLI: READY
    CLI->>Worker: Send 1 TSV line (out, W, H, steps, cfg, seed, prompt)
    Worker->>GPU: 1. Tokenize + Run LLM text encoder (Qwen / Gemma-4)
    Worker->>GPU: 2. Run N-step DiT denoise loop (SPIR-V shaders)
    Worker->>GPU: 3. Run VAE decode (FLUX.2 VAE or LTX 3D VAE)
    Worker->>Out: Write .png (image) or .spv + .wav (video)
    Worker-->>CLI: OK
    CLI-->>You: Print out/NNNN.png (time · seed) + save recipes.tsv
```

---

## 3. "I Want to Change X → Open File Y"

| What you want to do | Open this file | Why |
|---|---|---|
| Change default steps, CFG, or weight file paths | `models/flux3-klein.tsv`, `models/ltx25-22b.tsv` | Plain tab-separated preset configs |
| Change version number (`0.8.0`) | `release/CURRENT.tsv`, `src/01_rt.om`, `README.md`, `tests/cli_contract_test.om` | All 4 are cross-checked by `./build release-gate` |
| Change `--pull` download URLs | `src/08_agent.om` | Holds Hugging Face URLs and local target paths |
| Change which worker binary a preset spawns | `src/06_presets.om` (CLI) and `src/ui/09_sd_worker.om` (UI) | Maps preset slots/name → `bin/omega-*-worker` |
| Change CLI flags or help text | `src/01_rt.om` & `src/03_config.om` | Argument parsing, validation (`--size`, `--steps`, etc.) |
| Change desktop UI layout / buttons | `src/ui/10_studio_ui.om` & `src/ui/08_canvas_gallery.om` | Main window, prompt bar, gallery, video/audio playback |
| Change FLUX.3 Klein inference | `src/gpu/flux3_worker.om`, `flux3_vk.om`, `qwen3_vk.om` | Loop, DiT blocks, Qwen3-VL-4B encoder |
| Change LTX-2.5 Distilled inference | `src/gpu/ltx25_worker.om`, `ltx25_vk.om`, `ltx25_vae.om`, `ltx25_audio.om` | Loop, 48-layer DiT + Gemma-4, 3D video & audio VAEs |
| Change how binaries are built / tested | `build.om` | Recompile after editing: `./omc-x86_64 < build.om > build` |

---

## 4. Whole-Repo Annotated Map (Every Folder & Root File)

```text
omega-pulsar/
├── omc-x86_64              # Pinned Pure-Omega 2.1.4 compiler binary (only build tool)
├── build.om  →  ./build    # 100% Pure-Omega build, test, report, and release coordinator (0 make)
├── ./omegapulsar           # Built CLI binary (static ELF, 0 shared libs)
├── ./omegapulsar-ui        # Built Wayland desktop UI binary (static ELF, 0 shared libs)
├── README.md               # Main user-facing overview, showcase & CLI reference
├── ARCHITECTURE.md         # Deep technical architecture & IPC protocol spec
├── AGENTS.md               # Rules & CLI contract for AI coding agents working in this repo
├── REVIEW-LESSONS.md       # Permanent log of past bugs & prevention rules (never repeat)
├── LICENSE                 # MIT license (SHA-256 pinned in release/CURRENT.tsv)
├── recipes.tsv             # Auto-appended log of every image/video you generate
├── notes.txt               # Local UI correction notes (--notes / --note-done)
│
├── src/                    # ALL Pure-Omega (.om) source code (registered in src/UNITS.tsv)
│   ├── 01_rt.om..08_agent.om     # CLI, config, presets, worker pipes, REPL, --agent/--pull
│   ├── os/                       # OS syscall shims (00_linux.om, 00_macos.om)
│   ├── img/                      # PNG, QOI, SPV1, WAV, H.264+FLAC MP4 mux/verify, SHA-256
│   ├── ui/                       # Wayland window, TTF font, canvas/gallery, studio UI
│   └── gpu/                      # Direct Ada SM_89 NVRM/SASS runtime, SPIR-V 1.3 kernels, & 2 model workers
│
├── bin/                    # Built helper & GPU worker binaries (all static ELFs, 0 shared libs)
│   ├── spv2mp4                   # Static .spv → .mp4 + --verify exporter
│   ├── omega-flux3-worker        # Static FLUX.3 Klein GPU worker (direct /dev/nvidia* + SM_89 SASS)
│   └── omega-ltx25-worker        # Static LTX-2.5 22B Distilled GPU worker (direct /dev/nvidia* + SM_89 SASS)
│
├── models/                 # Pinned model presets (.tsv, tracked) + downloaded weights (gitignored)
│   ├── flux3-klein.tsv           # Preset 1: FLUX.3 Klein Q8_0 + Qwen3-VL-4B + FLUX.2 VAE
│   ├── ltx25-22b.tsv             # Preset 2: LTX-2.5 22B Distilled Q6_K + Gemma-4 + VAEs
│   └── {diffusion,llm,vae,ltx2.5,lora,tokenizer}/   # Local model weight files on disk
│
├── tests/                  # All host, governance, and GPU tests
│   ├── release_gate.om           # Pure-OM 17-check governance gate (version, MIT, no leaks)
│   ├── test_release_gate.sh      # Runs release_gate + 16 negative-control mutants
│   ├── test_cross_compile.sh     # Verifies x86linux, a64linux, a64macos cross-compile
│   ├── gpu_receipt.sh            # Runs GPU qualification & writes immutable evidence/ receipts
│   ├── *_test.om                 # Host unit/contract tests (CLI, pipe, IPC, pixel, MP4, UI)
│   └── gpu/                      # Direct Vulkan/GEMM/GGUF/model GPU tests
│
├── release/                # Single source of truth for release metadata
│   └── CURRENT.tsv               # Version (0.8.0), omc SHA-256, LICENSE SHA-256, pinned presets
│
├── evidence/               # APPEND-ONLY immutable GPU qualification receipts (never edit/delete)
│   ├── gpu-gate-*.tsv            # Commit-bound SHA-256 receipts from clean GPU runs
│   └── FAILURE_LEDGER.tsv        # Append-only ADMIT / REJECT audit ledger
│
├── docs/                   # Governance, roadmaps, architecture diagrams & benchmarks
│   ├── SM89-BENCHMARKS-AND-POSTMORTEM.md # Direct SM_89 postmortem, ISA ref & Step 0->7 benchmarks
│   ├── PROJECT-GUIDE.md          # This guide (whole-repo map & om2 cheat sheet)
│   ├── STACK-MAP.md              # App → Direct SM_89 Silicon → Kernel Space map
│   ├── ROADMAP-1.0.md            # Staged release milestones & exit criteria
│   ├── COMPATIBILITY.md          # Hardware & per-model qualification matrix
│   ├── ENGINEERING-HANDBOOK.md   # Verification doctrine & release rules
│   ├── OM-CODING-GUIDE.md        # Idiomatic Pure-Omega (om2) programming guide
│   ├── LESSONS.tsv               # Machine-checked lessons registry
│   └── adr/                      # Architecture Decision Records (0001..0006)
│
├── bench/                  # Performance tracking
│   └── HISTORY.tsv               # Per-commit latency log on RTX 4090
│
├── tools/                  # Maintainer scripts
│   ├── report.sh                 # Generates machine-verified status report (./build report)
│   └── install-hooks.sh          # Installs git pre-commit hook (runs release-gate + test)
│
├── dist/                   # Packaged release tarballs & .sha256 (./build release)
├── out/                    # Generated images (.png) & videos (.spv/.wav), gitignored
├── cache/                  # Local runtime cache, gitignored
├── examples/               # Sample prompts / usage scripts
└── skills/                 # Agent skill definitions for operating OmegaPulsar
```

### Detailed `src/` Breakdown

### `src/` — CLI (`./omegapulsar`)
- `01_rt.om` — Constants, version string, error strings, syscall helpers
- `02_buf.om` — Memory arena & string/number formatting
- `03_config.om` — CLI flag parser (`--model`, `--size`, `--steps`, `--cfg`, `--seed`)
- `04_recipes.om` — Logs every generation to `recipes.tsv`
- `05_worker.om` — Spawns GPU worker over `pipe()` + `fork()` + `execve()`, speaks TSV protocol
- `06_presets.om` — Reads `models/*.tsv` and selects the right `bin/omega-*-worker`
- `07_repl.om` — Interactive `> ` session (`:size`, `:steps`, `:model`, inline previews)
- `08_agent.om` — `--agent`, `--pipe`, `--pull`, and `main()` entry point

### `src/gpu/` — The 2 GPU Workers
- **Direct-to-Silicon Ada `SM_89` GPU Runtime & SASS Compiler (shared):** `vk_slot.om` (`vkIo` buffer) + 4-file `sm_89` stack (`nvrm_ctx.om`, `sm89_enc.om`, `spv_sm89_cc.om`, `qmd_v3.om` — 100% Pure-Omega SPIR-V 1.3 → `SM_89` 128-bit SASS compiler + direct `/dev/nvidiactl`, `/dev/nvidia0`, `/dev/nvidia-uvm` NVRM/UVM/GPFIFO/QMDv3.00/DMA runtime — zero `libvulkan.so.1`, zero `libGLX_nvidia.so.0`, zero `libc`, zero `ld-linux`), `vk_ops.om` & `vk_diff_rt.om` (dispatch helpers)
- **SPIR-V 1.3 Compute Kernels (shared):** `spv_asm.om` (assembler), `spv_diff_a.om` / `spv_diff_b.om` (BF16 GEMM, GroupNorm, LayerNorm, Attention, Conv), `spv_gguf.om` (Q8_0 & Q4_K GEMM), `spv_dit.om` (RMSNorm, SwiGLU, RoPE, FlashAttn, Q6_K GEMM, AdaLN), `spv_conv3d.om` (3D video convolutions)
- **File Loaders & Output (shared):** `gguf.om` (GGUF v2/v3 parser), `st_read.om` (safetensors parser), `png_out.om`, `spv_out.om`, `worker_io.om`, `dit_math.om`, `flux2_vae.om`
- **Model-Specific:**
  - `flux3-klein`: `qwen_bpe.om` + `qwen3_vk.om` + `flux3_vk.om` + `flux3_worker.om`
  - `ltx25-22b`: `gguf_tok.om` + `ltx25_vk.om` + `ltx25_vae.om` + `ltx25_audio.om` + `ltx25_worker.om`

### `src/img/` — Pure-Omega Media Codecs (`./bin/spv2mp4` + UI)
- `01_io.om`..`05_raw.om` — Deflate, PNG, QOI, raw RGBA
- `07_spv.om` — `.spv` (`SPV1`) lossless raw video container
- `08_sha256.om` — FIPS 180-4 SHA-256 (used by governance gates & receipts)
- `09_wav.om`, `10_mp4_av.om`, `11_spv2mp4.om`, `12_mp4_read.om` — WAV, H.264 + FLAC + ISO BMFF `.mp4` muxer & verifier

### `src/ui/` — Desktop Studio (`./omegapulsar-ui`)
- `01_ui_core.om`..`04_editor_picker.om` — 2D drawing primitives, anti-aliased TTF text, text input & file picker
- `06_plat_wayland.om` — Native Wayland `wl_shm` window with frameless CSD (zero HTTP/TCP/AF_INET)
- `08_canvas_gallery.om` — Zoom/pan canvas, filmstrip thumbnails, video & Pure-Omega PipeWire/Pulse UNIX-socket WAV playback
- `09_sd_worker.om` — Persistent background worker pipe manager
- `10_studio_ui.om` — Top-level UI layout, controls, and event loop

---

## 5. Omega (`om2`) Reading Cheat Sheet (Complete Crash Course)

Omega (`om2`) looks strange at first only because it uses **prefix notation** (operator comes *before* its arguments, like Lisp without parentheses) and **bounded loops** (so the compiler can verify memory/termination safety). Once you know these 6 patterns, you can read any file in `src/` like normal C or Python.

### A. Prefix Math & Logic (Read Right-to-Left or Inside-Out)

| Omega (`om2`) | C / Python / JS equivalent |
|---|---|
| `x = add a b` | `x = a + b` |
| `x = sub a b` | `x = a - b` |
| `x = mul a b` | `x = a * b` |
| `x = div a b` | `x = a / b` |
| `x = rem a b` | `x = a % b` |
| `x = neg a` | `x = -a` |
| `x = add mul a b c` | `x = (a * b) + c` |
| `x = div add n 255 256` | `x = (n + 255) / 256` *(ceiling division!)* |
| `x = shl a 4` / `shr a 2` | `x = a << 4` / `x = a >> 2` |
| `x = and a 255` / `or a b` / `xor a b` | `a & 255` / `a \| b` / `a ^ b` |
| `eq`, `ne`, `lt`, `le`, `gt`, `ge` | `==`, `!=`, `<`, `<=`, `>`, `>=` |
| `if and ge a 0 lt a n` | `if (a >= 0 && a < n)` |
| `if or eq a 0 not ok` | `if (a == 0 \|\| !ok)` |

### B. Types & Conversions

| Omega (`om2`) | Meaning |
|---|---|
| `uchar` / `uint` / `ulong` | Unsigned `u8` / `u32` / `u64` |
| `int` / `long` | Signed `i32` / `i64` |
| `f32` / `f64` / `bool` | IEEE-754 float / double / boolean |
| `f32 x` / `ulong x` / `int x` | Numeric cast (`(float)x`, `(uint64_t)x`) |
| `bitcast uint x` / `bitcast f32 u` | Raw bit reinterpret (e.g. `float` ↔ `u32` bits for Vulkan push constants) |
| `0.5f32`, `f64 1.0`, `ulong 0` | Typed literals |

### C. Variables, Arrays & Memory

| Omega (`om2`) | Equivalent | Notes |
|---|---|---|
| `const DIM ulong 4096` | `const uint64_t DIM = 4096;` | Compile-time constant |
| `global buf f32 4096` | `static float buf[4096];` | Zero-initialized static array (even scalars are `global flag ulong 1`) |
| `text msg "READY\n"` | `static const char msg[] = "READY\n";` | Immutable byte string (`len msg` = byte length) |
| `arr = new f64 16 0.0` | `double arr[16] = {0.0};` | Local heap/arena array of 16 `f64`s |
| `v = get buf i` | `v = buf[i]` | Read element `i` (`get flag 0` reads a scalar global!) |
| `put buf i val` | `buf[i] = val` | Write element `i` (`put flag 0 1` sets a scalar global) |
| `s view uchar *` | `const uint8_t *s` | Read-only slice/array parameter |
| `d edit f32 *` | `float *d` | Mutable slice parameter *(globals can't be passed as `edit`)* |

### D. Control Flow & `bound`

| Omega (`om2`) | Equivalent |
|---|---|
| `if cond ... else ... end` | `if (cond) { ... } else { ... }` |
| `for i ulong N bound 1024 ... end` | `for (u64 i = 0; i < N; i++) { ... }` *(compiler proves ≤ 1024 iters)* |
| `while lt i N bound 64 ... end` | `while (i < N) { ... }` *(compiler proves ≤ 64 iters)* |
| `break` / `continue` / `ret val` | `break;` / `continue;` / `return val;` |
| `ign = write 1 s 0 len s` | Ignore return value (`om2` requires binding non-`void` returns) |
| `note comment text` | `// comment text` |

### E. Functions & Syscalls

```text
fn add_scaled a f32 b f32 s f32 to f32
  ret add a mul b s
end
```
- `fn <name> <arg1> <type1> ... to <return_type>` (`to void` for no return value).
- **No `#include` / `import`:** Files are concatenated in order by `build.om`. Functions can only call functions defined *above* them.
- **Built-in Linux syscalls:** `fopen`, `fclose`, `read`, `pread`, `write`, `mmap`, `munmap`, `argcnt`, `argread` — no `libc` involved.

### F. Real Annotated Example (From `src/gpu/flux3_worker.om`)

```text
for i ulong ch bound 8192               # for (i = 0; i < ch; i++)  [max 8192]
  idx = add lDone i                     #   idx = lDone + i
  v = bitcast f32 vk_r32 add 16384 mul i 4   # v = *(float*)(stage + 16384 + i*4)
  put fwLat idx add get fwLat idx mul dt v   # fwLat[idx] = fwLat[idx] + dt * v [Euler step!]
end
```

**Fastest way to read any `.om` file:**
1. Jump to the **bottom** (`fn main` or `fn *_generate` / `fn *_forward_*`) and read upward — helpers always live above their callers.
2. When you see a long chain like `add get fwLat idx mul dt v`, mentally insert parentheses from the **right**: `get fwLat idx` + (`dt` * `v`).
3. Ignore `bound N` when reading logic — it's just the safety cap for the compiler.

---

## 6. AI Image / Video Gen & GPU Glossary (Mapped to `omega-pulsar`)

### A. The 3 Core Parts of Every Modern Image/Video Model

| Term | Plain-English Meaning | Where it lives in `omega-pulsar` |
|---|---|---|
| **Tokenizer (BPE / Unigram)** | Splits your text prompt into integer token IDs (e.g. `"red fox"` → `[1428, 39102]`). | `qwen_bpe.om`, `gguf_tok.om` |
| **Text Encoder (LLM)** | Turns token IDs into rich meaning vectors (`[T, 4096]`) so the image/video model understands your prompt. | `qwen3_vk.om` (FLUX.3), `ltx25_vk.om` (Gemma-4) |
| **DiT (Diffusion Transformer)** | The main neural network that removes noise over `N` steps inside compressed *latent space* guided by the text vectors. | `flux3_vk.om`, `ltx25_vk.om` |
| **VAE (Variational Autoencoder)** | Compresses pixels ↔ small *latents* (e.g. `512×512` RGB → `32×32` latent patches). The **decoder** turns final latents back into RGB pixels/video frames. | `flux2_vae.om` (FLUX.3), `ltx25_vae.om` & `ltx25_audio.om` (LTX-2.5) |

### B. Sampling & Generation Controls

| Term | Plain-English Meaning |
|---|---|
| **Latent** | A tiny compressed grid of floats representing the image/video (`16×`–`32×` smaller than pixels) so the DiT runs fast. |
| **Seed** | Starting number for the random noise generator (`fwRng` / `wioRng`). Same prompt + same seed = reproducible output. |
| **Steps & Sigma Schedule** | How many denoising iterations run from pure noise (`sigma = 1.0`) down to clean image (`sigma = 0.0`). Distilled models (`flux3-klein`, `ltx25-22b`) need only `8–16` steps. |
| **Euler / Flow Matching** | The update rule at each step: `latent += (sigma_next - sigma_cur) * velocity`, where the DiT predicts the direction (`velocity`) toward the clean image. |
| **CFG (Classifier-Free Guidance)** | Runs the DiT twice per step (guided vs unguided) and pushes harder toward your prompt: `v = vu + cfg * (vc - vu)`. Distilled models (`flux3-klein`, `ltx25-22b`) use `cfg = 1.0` (1 pass/step = 2× faster). |
| **T2I / T2V / I2V** | **Text-to-Image** (prompt → `.png`), **Text-to-Video** (prompt → `.spv`/`.mp4` + `.wav`), **Image-to-Video** (starting `.png` + prompt → video). |

### C. Transformer & Neural Network Building Blocks

| Term | Plain-English Meaning | Where in `omega-pulsar` |
|---|---|---|
| **GEMM / Linear** | Matrix multiplication (`Y = X @ W^T + bias`) — **~90% of total GPU compute**. | `spv_gguf.om`, `spv_diff_a.om` (`k0_bf16_gemm`) |
| **Attention / FlashAttention / GQA** | Lets every image/video patch look at every other patch and every prompt word (`Q`, `K`, `V`). **FlashAttention** fuses softmax in fast on-chip memory. **GQA** shares fewer `K/V` heads across more `Q` heads to save VRAM. | `spv_dit.om` (`emit_dit_attn_hd128`) |
| **RoPE (1D / 3D / 4D)** | Rotary Position Embedding — rotates `Q`/`K` vectors by `(time, y, x)` angles so the DiT knows *where* each pixel patch and frame sits in space and time. | `spv_dit.om` (`emit_dit_rope128`), `ltx25_vk.om` (`emit_ltx_rope_split`) |
| **RMSNorm / AdaLN** | Keeps numbers from exploding across 30–48 layers. **AdaLN** injects the current noise timestep (`sigma`) as `shift`, `scale`, and `gate` vectors into every block. | `spv_dit.om` (`emit_dit_rmsnorm`), `ltx25_vk.om` (`emit_ltx_rms_adaln`) |
| **SwiGLU / GeGLU** | Gated MLP activations inside each block's feed-forward network. | `spv_dit.om` |
| **Conv2D / Conv3D** | Spatial (2D) and space+time (3D) convolutions used inside VAEs to upsample latents into smooth images and video frames. | `spv_diff_a.om`, `spv_conv3d.om` |

### D. Weights, Quantization & GPU Hardware Terms

| Term | Plain-English Meaning |
|---|---|---|
| **GGUF & Safetensors** | Two safe binary weight file formats (`gguf.om` for quantized LLMs/DiTs; `st_read.om` for BF16/F16 VAEs & LoRAs). |
| **F32 / BF16 / F16** | Floating-point precision (`32-bit` = 4 bytes/weight, `16-bit` = 2 bytes/weight). `BF16` has the same exponent range as `F32` so it rarely overflows. |
| **Quantization (`Q8_0`, `Q6_K`, `Q5_K`, `Q4_K_M`)** | Packs weights into 4–8 bits per weight in small blocks with scale factors — shrinks a 22B model from 44 GB down to **12.65 GB** so it fits on a 24 GB RTX 4090. |
| **VRAM Arenas (`VK_BUF_WORK`, `VK_BUF_WT`)** | Large pre-allocated GPU memory slabs (`vk_rt.om`) so the worker never calls `malloc`/free mid-generation: `WT` holds model weights, `WORK` holds live activations. |
| **SPIR-V 1.3** | Portable binary GPU compute shader bytecode assembled directly in Pure Omega (`spv_asm.om`). |
| **NVIDIA Vulkan ICD (`libGLX_nvidia.so.0`)** | `libvulkan.so.1` is bypassed completely by our Pure-Omega ICD loader (`vk_link.om` + `vk_rt.om`, 2 imported symbols); the NVIDIA ICD compiles our SPIR-V 1.3 into native RTX 4090 **SASS** machine instructions and submits them to `/dev/nvidia*`. |
| **Workgroup & Push Constants** | A **workgroup** is a block of parallel GPU threads (e.g. `16×16` or `256` threads) running one shader; **push constants** (`vk_w32 3072 ...`) are tiny fast arguments (dimensions, buffer offsets) passed to each GPU dispatch. |

---

## 7. Function-Level Code Execution Flow Wireframe

```text
[ STAGE 1: STARTUP & PRESET RESOLUTION — ./omegapulsar ]
  src/08_agent.om : main()
    ├─► src/03_config.om : parse_args()         (--model, --size, --steps, --cfg, --seed, prompt)
    ├─► src/06_presets.om : load_preset() + resolve_worker()
    │     reads models/<name>.tsv ──► picks bin/omega-{flux3,ltx25}-worker
    └─► src/05_worker.om : worker_start() + worker_gen()
          pipe() + fork() + execve(worker) ──► waits "READY\n"
          sends 1 TSV line ──► reads "PROG s N\n" ──► waits "OK\n"
          └─► src/04_recipes.om : append_recipe() ──► recipes.tsv

[ STAGE 2: INSIDE THE GPU WORKER — bin/omega-*-worker ]
  main() -> loads vocab -> prints "READY\n" -> loops on TSV stdin
    └─► fw_generate() / lxw_generate():
          1. GPU Init (once):  dfGpuInit() -> vk_init() -> *_build_pipes() (SPIR-V -> VkPipeline)
          2. Text Encoder:     tokenize -> gguf_open(LLM) -> forward (Qwen3 / Qwen3.5 / Gemma-4)
          3. N-Step DiT Loop:  gguf_open(DiT) -> upload weights -> RoPE -> N Euler steps (+ CFG)
          4. VAE & Output:     st_open(VAE) -> decode on GPU -> PNG (or SPV1 + WAV) -> "OK\n"

[ STAGE 3: DESKTOP UI — ./omegapulsar-ui ]
  src/ui/10_studio_ui.om : main()
    ├─► src/ui/06_plat_wayland.om   (Wayland window + CPU wl_shm buffer, 0 MiB VRAM)
    ├─► src/ui/09_sd_worker.om      (keeps 1 persistent worker alive across prompts)
    └─► src/ui/08_canvas_gallery.om (renders images/video, filmstrip, Pure-OM PipeWire/Pulse WAV audio)
```

---

## 8. Common Commands Cheat Sheet

```bash
# 1. Build everything (rebuild ./build first if you edited build.om)
./omc-x86_64 < build.om > build && chmod 755 build
./build all                 # builds ./omegapulsar, ./omegapulsar-ui, ./bin/spv2mp4
./build gpu-workers         # builds omega-flux3-worker, omega-ltx25-worker

# 2. Verify governance & host/GPU tests
./build release-gate        # 17 checks + 16 negative-control mutants
./build test                # all host, CLI, pipe, IPC, cross-compile & Vulkan unit tests
./build report              # machine-generated status report from evidence/

# 3. Generate (one-shot, interactive warm session, or desktop UI)
./omegapulsar --model flux3-klein --size 512x512 --steps 12 "a red fox in snow"
./omegapulsar --model flux3-klein --size 512x512 --steps 12      # interactive warm REPL
./omegapulsar-ui                                                 # native Wayland desktop UI

# 4. Export & verify video (.spv -> .mp4)
./bin/spv2mp4 out/0001.spv out/0001.mp4 && ./bin/spv2mp4 --verify out/0001.mp4
```

---

## 9. Troubleshooting Quick-Fixes

| Symptom | Most Likely Cause | Fix |
|---|---|---|
| `ERR generation failed` immediately (`< 1 s`) | Another GPU app / `./omegapulsar-ui` is holding VRAM (`vk_init` needs ~11.5 GiB free) | Check `nvidia-smi`; click **Unload VRAM** or close the other GPU process. |
| `model file not found or not readable` | Weights not downloaded yet or wrong working directory | Run from repo root (`omega-pulsar/`) and run `./omegapulsar --pull <preset>`. |
| `omc: line N: error E` | Syntax/type error in concatenated `.om` files | Run the exact `cat ...` command from `build.om` piped to `nl -ba \| sed -n '<N-5>,<N+5>p'` to see the exact failing line. |
| `RELEASE_GATE FAIL` on commit | Version string drifted across files or new `.om` file missing from `src/UNITS.tsv` | Sync version across `release/CURRENT.tsv`, `src/01_rt.om`, `README.md`, `tests/cli_contract_test.om`, and register new `.om` files in `src/UNITS.tsv`. |
| `VERIFY FAIL` on `.mp4` | Corrupted or truncated `.spv` input | Re-export with `./bin/spv2mp4 <in.spv> <out.mp4>` and re-run `--verify`. |

---

## 10. Remarks & Work-On Later

Tracked roadmap for the pinned 2-model distilled studio (`flux3-klein` `Q8_0` + `ltx25-22b` `Q6_K`, both `VISUALLY_VERIFIED` on RTX 4090):

- [x] **Live VRAM / RAM visibility & clear OOM errors:**
  - Explicit `ERR insufficient VRAM or Vulkan init failed` when `vk_init` fails (`flux3_worker.om`, `ltx25_worker.om`).
  - `/proc/meminfo` host RAM + Vulkan `DEVICE_LOCAL` heap VRAM readout (`RAM X/YG · VRAM X/YG`) in `./omegapulsar-ui` Options drawer.
- [x] **Finish `ltx25-22b` Distilled (`VISUALLY_VERIFIED`) & upgrade to `Q6_K` + SPV1 disk streaming:**
  - Upgraded to `ltx-2.5-22b-distilled-Q6_K.gguf` (16.58 GB) + `shA`/`shB`-tiled `Q6_K` GEMM + 128 MiB DMA staging + SPV1 disk streaming (cap lifted to `832×512 · 49f`) + bilinear `--init` I2V anchoring (`out/0403.spv`, 16 MB, `640×384` 17f, `spv2mp4 --verify PASS`).
- [x] **Upgrade `flux3-klein` (`Q8_0` text encoder, real `2x` AI upscale, feathered tiled VAE up to `2048×2048`, warm VRAM cache, `heun` sampler, `--lora`):**
  - Upgraded text encoder to `Qwen3VL-4B-Instruct-Q8_0.gguf`, added dynamic resolution-aware flow shift `mu`, warm prompt/DiT/VAE VRAM caching, 128px linear-feathered tiled Flux2 VAE (`out/0404.png`, `1280×768` seamless), 2×2 register-blocked `Q8_0` GEMM, `heun` 2nd-order sampler, and `.safetensors` `--lora` loader.
- [x] **Per-model caps, `Low`/`Mid`/`High` step pills & UI reminders:**
  - Enforced `max_w`/`max_h`/`max_frames` in CLI (`--models` + fail-fast) and UI (`max WxH` header + auto-clamp toast + `Low`/`Mid`/`High` step pills).
- [x] **Eliminate `libvulkan.so.1` & `pw-play`/`aplay` (Pure-Omega Vulkan ICD Loader + Pure-Omega UI WAV Player):**
  - Replaced Khronos `libvulkan.so.1` (42 imports) with a Pure-Omega Vulkan ICD v5 loader (`vk_link.om` + `vk_rt.om`) importing only 2 ICD symbols directly from `libGLX_nvidia.so.0` (live-verified on both `flux3-klein` `out/0405.png` and `ltx25-22b` `out/0406.spv`/`0406.mp4`).
  - Replaced `/usr/bin/pw-play` & `/usr/bin/aplay` in `src/ui/08_canvas_gallery.om` with a Pure-Omega PipeWire/Pulse native UNIX-socket WAV player (0 external binaries, 0 shared libs across `omegapulsar`, `omegapulsar-ui`, and `spv2mp4`).
- [ ] **Next-phase GPU performance (3–5× faster compute on RTX 4090):**
  - Add optional **Vulkan Tensor Core** path (`VK_KHR_cooperative_matrix`) for `Q8_0`/`Q6_K`/`BF16` GEMM.
  - Upgrade `emit_dit_attn_hd128` to **tiled `Br×Bc` shared-memory FlashAttention** to cut `1280×768`–`2048×2048` attention latency.
  - Add dynamic Vulkan arena sizing so `flux3-klein` can also fit 12 GB GPUs.
- [ ] **Future quality & zero-userspace roadmap:**
  - True latent-space I2V on `ltx25-22b` if/when an encoder-equipped LTX-2.5 video VAE checkpoint is used.
  - Direct `sm_89` SASS + NVRM/UVM runner (`devctl`/`uvmctl`) if/when `omc` adds an Ada `sm_89` backend (matching `omc`'s existing Blackwell `sm_121` direct-to-silicon path).
