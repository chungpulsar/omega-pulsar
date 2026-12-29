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
    subgraph GPU_SRC["src/gpu/ (Shared Core + 3 Models)"]
        G_CORE["Shared: vk_* · spv_* · gguf · st_read · flux2_vae"]
        G_F3["FLUX.3: qwen3_vk + flux3_vk + flux3_worker"]
        G_MS["MOSS: moss_tok + qwen35_vk + moss_vk + moss_worker"]
        G_LX["LTX-2.5: gguf_tok + ltx25_vk + ltx25_vae + ltx25_audio + ltx25_worker"]
    end

    S1 --> BIN_CLI["./omegapulsar (CLI)"]
    S2 --> BIN_MP4["./bin/spv2mp4 (Video Exporter)"]
    S2 --> BIN_UI["./omegapulsar-ui (Desktop UI)"]
    S3 --> BIN_UI
    G_CORE --> BIN_F3["./bin/omega-flux3-worker"]
    G_F3 --> BIN_F3
    G_CORE --> BIN_MS["./bin/omega-moss-worker"]
    G_MS --> BIN_MS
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
    participant GPU as Vulkan SPIR-V 1.3 → RTX 4090
    participant Out as out/NNNN.png or .spv

    You->>CLI: ./omegapulsar --model moss-image-sft "a red fox..."
    CLI->>Preset: Read models/moss-image-sft.tsv (paths, steps, cfg)
    Preset-->>CLI: Pick ./bin/omega-moss-worker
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
| Change default steps, CFG, or weight file paths | `models/flux3-klein.tsv`, `models/moss-image-sft.tsv`, `models/ltx25-22b.tsv` | Plain tab-separated preset configs |
| Change version number (`0.7.0`) | `release/CURRENT.tsv`, `src/01_rt.om`, `README.md`, `tests/cli_contract_test.om` | All 4 are cross-checked by `./build release-gate` |
| Change `--pull` download URLs | `src/08_agent.om` | Holds Hugging Face URLs and local target paths |
| Change which worker binary a preset spawns | `src/06_presets.om` (CLI) and `src/ui/09_sd_worker.om` (UI) | Maps preset slots/name → `bin/omega-*-worker` |
| Change CLI flags or help text | `src/01_rt.om` & `src/03_config.om` | Argument parsing, validation (`--size`, `--steps`, etc.) |
| Change desktop UI layout / buttons | `src/ui/10_studio_ui.om` & `src/ui/08_canvas_gallery.om` | Main window, prompt bar, gallery, video/audio playback |
| Change FLUX.3 Klein inference | `src/gpu/flux3_worker.om`, `flux3_vk.om`, `qwen3_vk.om` | Loop, DiT blocks, Qwen3-VL-4B encoder |
| Change MOSS-Image-SFT inference | `src/gpu/moss_worker.om`, `moss_vk.om`, `qwen35_vk.om`, `moss_tok.om` | Loop, 42-layer SiTU DiT, Qwen3.5-9B GDN/GQA encoder |
| Change LTX-2.5 Distilled inference | `src/gpu/ltx25_worker.om`, `ltx25_vk.om`, `ltx25_vae.om`, `ltx25_audio.om` | Loop, 48-layer DiT + Gemma-4, 3D video & audio VAEs |
| Change how binaries are built / tested | `build.om` | Recompile after editing: `./omc-x86_64 < build.om > build` |

---

## 4. Whole-Repo Annotated Map (Every Folder & Root File)

```text
omega-pulsar/
├── omc-x86_64              # Pinned Pure-Omega 2.1.0 compiler binary (only build tool)
├── build.om  →  ./build    # Pure-Omega build, test, report, and release coordinator
├── Makefile                # Thin convenience wrapper calling ./build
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
│   └── gpu/                      # Vulkan runtime, SPIR-V 1.3 kernels, & 3 model workers
│
├── bin/                    # Built helper & GPU worker binaries
│   ├── spv2mp4                   # Static .spv → .mp4 + --verify exporter
│   ├── omega-flux3-worker        # FLUX.3 Klein GPU worker (links libvulkan.so.1)
│   ├── omega-moss-worker         # MOSS-Image-SFT GPU worker (links libvulkan.so.1)
│   └── omega-ltx25-worker        # LTX-2.5 22B Distilled GPU worker (links libvulkan.so.1)
│
├── models/                 # Pinned model presets (.tsv, tracked) + downloaded weights (gitignored)
│   ├── flux3-klein.tsv           # Preset 1: FLUX.3 Klein Q8_0 + Qwen3-VL-4B + FLUX.2 VAE
│   ├── moss-image-sft.tsv        # Preset 2: MOSS-Image-SFT Q4_K + Qwen3.5-9B + FLUX.2 VAE
│   ├── ltx25-22b.tsv             # Preset 3: LTX-2.5 22B Distilled Q4_K_M + Gemma-4 + VAEs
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
│   └── CURRENT.tsv               # Version (0.7.0), omc SHA-256, LICENSE SHA-256, pinned presets
│
├── evidence/               # APPEND-ONLY immutable GPU qualification receipts (never edit/delete)
│   ├── gpu-gate-*.tsv            # Commit-bound SHA-256 receipts from clean GPU runs
│   └── FAILURE_LEDGER.tsv        # Append-only ADMIT / REJECT audit ledger
│
├── docs/                   # Governance, roadmaps, architecture diagrams & screenshots
│   ├── PROJECT-GUIDE.md          # This guide (whole-repo map & om2 cheat sheet)
│   ├── STACK-MAP.md              # App → Vulkan → Kernel Space linking map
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

### `src/gpu/` — The 3 GPU Workers
- **Vulkan & ELF Plumbing (shared):** `vk_slot.om` + `vk_link.om` (adds `libvulkan.so.1` link), `vk_rt.om` (Vulkan init/alloc/submit), `vk_ops.om` & `vk_diff_rt.om` (dispatch helpers)
- **SPIR-V 1.3 Compute Kernels (shared):** `spv_asm.om` (assembler), `spv_diff_a.om` / `spv_diff_b.om` (BF16 GEMM, GroupNorm, LayerNorm, Attention, Conv), `spv_gguf.om` (Q8_0 & Q4_K GEMM), `spv_dit.om` (RMSNorm, SwiGLU, RoPE, FlashAttn, Q6_K GEMM, AdaLN), `spv_conv3d.om` (3D video convolutions)
- **File Loaders & Output (shared):** `gguf.om` (GGUF v2/v3 parser), `st_read.om` (safetensors parser), `png_out.om`, `spv_out.om`, `worker_io.om`, `dit_math.om`, `flux2_vae.om` (shared by FLUX.3 & MOSS!)
- **Model-Specific:**
  - `flux3-klein`: `qwen_bpe.om` + `qwen3_vk.om` + `flux3_vk.om` + `flux3_worker.om`
  - `moss-image-sft`: `qwen_bpe.om` + `moss_tok.om` + `qwen35_vk.om` + `moss_vk.om` + `moss_worker.om`
  - `ltx25-22b`: `gguf_tok.om` + `ltx25_vk.om` + `ltx25_vae.om` + `ltx25_audio.om` + `ltx25_worker.om`

### `src/img/` — Pure-Omega Media Codecs (`./bin/spv2mp4` + UI)
- `01_io.om`..`05_raw.om` — Deflate, PNG, QOI, raw RGBA
- `07_spv.om` — `.spv` (`SPV1`) lossless raw video container
- `08_sha256.om` — FIPS 180-4 SHA-256 (used by governance gates & receipts)
- `09_wav.om`, `10_mp4_av.om`, `11_spv2mp4.om`, `12_mp4_read.om` — WAV, H.264 + FLAC + ISO BMFF `.mp4` muxer & verifier

### `src/ui/` — Desktop Studio (`./omegapulsar-ui`)
- `01_ui_core.om`..`04_editor_picker.om` — 2D drawing primitives, anti-aliased TTF text, text input & file picker
- `05_plat_web.om`, `06_plat_wayland.om` — Opt-in `--serve` HTTP framebuffer + native Wayland `wl_shm` window
- `08_canvas_gallery.om` — Zoom/pan canvas, filmstrip thumbnails, video playback (`pw-play`/`aplay`)
- `09_sd_worker.om` — Persistent background worker pipe manager
- `10_studio_ui.om` — Top-level UI layout, controls, and event loop

---

## 5. 60-Second Omega (`om2`) Reading Cheat Sheet

Omega uses **prefix notation** (operator comes *before* its arguments, like Lisp without parentheses):

| Omega (`om2`) | Familiar C / Python / JS equivalent |
|---|---|
| `x = add a b` | `x = a + b` |
| `x = add mul a b c` | `x = (a * b) + c` |
| `v = get arr i` | `v = arr[i]` |
| `put arr i val` | `arr[i] = val` |
| `if eq x 0 ... end` | `if (x == 0) { ... }` |
| `if and ge a 0 lt a n` | `if (a >= 0 && a < n)` |
| `for i ulong N bound 1024` | `for (uint64_t i = 0; i < N; i++)` *(max 1024)* |
| `while lt i N bound 64` | `while (i < N)` *(proven bounded by 64)* |
| `fn foo a ulong b f32 to bool` | `bool foo(uint64_t a, float b)` |
| `ret false` | `return false;` |
| `note some comment` | `// some comment` |
| `global buf f32 4096` | `static float buf[4096];` |
| `text msg "hello\n"` | `static const char msg[] = "hello\n";` |

**Tip for reading any `.om` file fast:** Start at the bottom (`fn main` or `fn *_generate` / `fn *_forward_*`) and read upward — helper functions always appear above their callers.
