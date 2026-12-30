# OmegaPulsar

[chungpulsar.com](https://chungpulsar.com/) · [X (@chungpulsar)](https://x.com/chungpulsar)

**Local AI image & video generation studio written in 100% Pure Omega `2.1.4`.**

**Ω** Powered by [Omega](https://omegese.com/) · [`omega-compiler`](https://github.com/drakestapleton/omega-compiler) by [Drake Stapleton](https://x.com/drakestapleton)

Fast, private, offline generation on Linux. No node graphs, no config or UI maze — no runtime, container, or internet needed. Self-contained, zero telemetry, zero ads. Open Source. Free.

> **Current status (`0.8.0` — build from source):**
> The `main` branch is pinned to **2 distilled Pure-Omega prompt-generation models** per [ADR-0006](docs/adr/0006-two-model-prompt-only-reset.md) — both are **`VISUALLY_VERIFIED`** on RTX 4090 (24 GB) running as **100% statically linked Pure-Omega ELFs with zero userspace shared libraries** (`not a dynamic executable`, direct-to-silicon Ada `sm_89` NVRM/UVM/QMDv3.00 + SPIR-V 1.3 → `SM_89` SASS). `0.5.0` on [GitHub Releases](https://github.com/chungpulsar/omega-pulsar/releases) remains the last legacy pre-rename binary until the `0.8.0` release tarball is cut.
>
> | Preset | Worker | Status on RTX 4090 (24 GB) |
> |---|---|---|
> | `flux3-klein` (FLUX.3 Image Klein `Q8_0` + Qwen3-VL-4B `Q8_0` + FLUX.2 VAE) | `bin/omega-flux3-worker` | **VISUALLY_VERIFIED** |
> | `ltx25-22b` (LTX-2.5 22B Distilled `Q6_K` + Gemma-4 12B `Q8_0`) | `bin/omega-ltx25-worker` | **VISUALLY_VERIFIED** |

**Documentation:** [SM_89 Benchmarks & Postmortem (`docs/SM89-BENCHMARKS-AND-POSTMORTEM.md`)](docs/SM89-BENCHMARKS-AND-POSTMORTEM.md) · [Project & Codebase Guide (`docs/PROJECT-GUIDE.md`)](docs/PROJECT-GUIDE.md) · [App-to-Kernel Stack Map (`docs/STACK-MAP.md`)](docs/STACK-MAP.md) · [Compatibility Matrix (`docs/COMPATIBILITY.md`)](docs/COMPATIBILITY.md)

![OmegaPulsar desktop UI — Mask Editing & Options](docs/ui-main.png)

![OmegaPulsar desktop UI — Video Player & Options](docs/ui-options.png)

- **100% Pure-Omega MIT studio (zero userspace libraries, zero `make`)** — all binaries (`./build`, `./omegapulsar`, `./omegapulsar-ui`, `./bin/spv2mp4`, `./bin/omega-flux3-worker`, `./bin/omega-ltx25-worker`) are statically linked Pure-Omega ELFs (`not a dynamic executable`). Native Wayland UI, PipeWire/Pulse WAV playback, H.264 + FLAC `.mp4` codec, and direct-to-silicon Ada Lovelace (`sm_89`) NVRM/UVM/GPFIFO/QMDv3.00/DMA + SPIR-V 1.3 → `SM_89` Tensor-Core SASS compiler (`HMMA.16816.F32.BF16`, `LDSM.16.{M88,MT88}.4`, Tiled FlashAttention-2, up to **`143.2 TFLOPs`** — `flux3-klein` `1.02s` warm `512²` / `3.06s` warm `1024²`, `ltx25-22b` `29.6s` cold 9f I2V on RTX 4090; see [postmortem](docs/SM89-BENCHMARKS-AND-POSTMORTEM.md)). Zero `libc`, zero `libvulkan.so.1`, zero `libGLX_nvidia.so.0`, zero `ld-linux`, zero `make`, zero C/C++/Python/Node.
- **Warm-VRAM workers over pipes** — Pure-Omega static GPU workers (`omega-flux3-worker`, `omega-ltx25-worker`) over stdin/stdout; zero HTTP ports or daemons, instant VRAM release on exit.
- **Self-contained** — models, outputs, and `recipes.tsv` live in one folder with no dotfiles or scattered state.

## Build from source (Linux x86-64)

Everything builds with a single `omc-x86_64` (`v2.1.4`) binary into 6 statically linked ELFs with zero userspace shared libraries and zero `make` (talks directly to `/dev/nvidiactl`, `/dev/nvidia0`, `/dev/nvidia-uvm` on Ada Lovelace `sm_89`; `./omegapulsar-ui` requires a Wayland session):

```bash
git clone https://github.com/chungpulsar/omega-pulsar.git && cd omega-pulsar
curl -fsSLO https://github.com/drakestapleton/omega-mv/releases/download/v2.1.4/omc-x86_64
echo "8920a077fe444ae0212c4a32b6e7468daf83d53d6fd39c42ae873fd3cc63721b  omc-x86_64" | sha256sum -c
chmod +x omc-x86_64
./omc-x86_64 --out build < build.om
OMC=./omc-x86_64 ./build all
OMC=./omc-x86_64 ./build gpu-workers
OMC=./omc-x86_64 ./build test
```

**Pure-Omega GPU workers (`src/gpu/`):**
- `bin/omega-flux3-worker` — FLUX.3 Image Klein (`flux3-klein`)
- `bin/omega-ltx25-worker` — LTX-2.5 22B Distilled video + audio (`ltx25-22b`)

## Quick Start

Run from the repo root after building and pulling weights:

```bash
./omegapulsar --pull flux3-klein                                              # opt-in weight download (or ltx25-22b)
./omegapulsar-ui                                                              # desktop UI (Wayland)
./omegapulsar --model flux3-klein --size 1024x576 "a red fox in snow"         # one-shot image
./omegapulsar --model flux3-klein                                             # interactive warm-VRAM session
```

## Models

Layout: `models/{diffusion,llm,vae,ltx2.5}` for split weights, plus `.tsv` presets in `models/`. `--model` takes a preset name (`flux3-klein` or `ltx25-22b`).

| Preset | Weights | Defaults | 4090 Max | Status |
|---|---|---|---|---|
| `models/flux3-klein.tsv` | `flux3-image-klein-Q8_0.gguf`, `Qwen3VL-4B-Instruct-Q8_0.gguf`, `flux2-vae.safetensors` | `512x512`, `16 steps`, `cfg 1.0`, `euler` | `2048x2048` | **VISUALLY_VERIFIED** |
| `models/ltx25-22b.tsv` | `models/ltx2.5/` (`ltx-2.5-22b-distilled-Q6_K.gguf`, `gemma4-12b-with-proj-ltx-2.5-Q8_0.gguf`, video + audio VAEs) | `512x512`, `8 steps`, `cfg 1.0`, `24 fps` | `832x512`, `49 frames` | **VISUALLY_VERIFIED** |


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

UI shortcuts: `Ctrl+L` or `/` focuses the prompt, `Ctrl+Enter` generates, `Ctrl+B` toggles `Options`, `Tab` cycles fields or toggles full-screen canvas, hover-scroll / drag / type on dials, `Esc` closes one layer per press, `Left`/`Right` browses the filmstrip, scroll zooms (`1x–8x`), drag pans when zoomed, `0` or double-click resets zoom, right-click filmstrip thumbnails to delete.

<details>
<summary>CLI options and interactive commands</summary>

```
Usage: ./omegapulsar [--model <name-or-path>] [--worker <path>] [--pull <preset>] [--cfg <float>] [--size WxH] [--steps N] [--seed N] [--n N] [--neg <text>] [--lora <name[:weight]>] [--ref <image>] [--agent] [--version] ["<prompt>"]
```
With a prompt, OmegaPulsar makes one image, prints `out/NNNN.png (X.XXs)`, and exits `0`. Without a prompt, it starts interactive mode.
| Option | Meaning |
|---|---|
| `--model <name-or-path>` | Preset (`flux3-klein`, `ltx25-22b`) or checkpoint path. |
| `--worker <path>` | Override the worker binary path (default auto-selects `./bin/omega-{flux3,ltx25}-worker`). |
| `--size WxH` | Width and height, each 64 to 4096 (multiple of 64), max 9,437,184 px (default `512x512`). |
| `--steps N` | Sampling steps, 1 to 100 (or preset default). |
| `--cfg <float>` | Guidance scale, 0.0 to 30.0 (or preset default). |
| `--seed N` | Fixed seed, 0 to 2147483647 (random from `/dev/urandom` if omitted). |
| `--n N` | Images per prompt, 1 to 16 (default `1`). |
| `--models` | List available presets and exit. |
| `--pull <preset>` | Opt-in download of model weights for `flux3-klein` or `ltx25-22b`. |
| `--version` / `-V` | Print version (`omegapulsar 0.8.0`) and exit. |
| `--recipe <id>` | Print a saved recipe from `recipes.tsv` (`last` for latest). |
| `--agent` | Emit plain-text key-value blocks for agent tooling (see `AGENTS.md`). |
| `--pipe` | Machine-readable stdin/stdout mode used by `./omegapulsar-ui`. |

Interactive commands: `:size WxH`, `:steps N`, `:cfg F`, `:seed N|random`, `:n N`, `:model <preset>`, `:replay <id>`, `:history`, `:open`, `:help`, `:quit`.

</details>

<details>
<summary>Folder layout & wire protocol</summary>

```
omega-pulsar/
  build.om              Pure-Omega build, test, and release coordinator
  AGENTS.md             Agent-first CLI workflow
  docs/PROJECT-GUIDE.md Full codebase map, om2 crash course, glossary & backlog
  docs/STACK-MAP.md     App-to-kernel linkage & Vulkan stack wireframe
  src/*.om              Pure-Omega CLI source modules
  src/gpu/              Pure-Omega Direct-to-Silicon Ada SM_89 NVRM/SASS runtime & SPIR-V 1.3 kernels
  src/img/              Pure-Omega PNG/QOI/SPV1/MP4 image & video codecs
  src/ui/               Pure-Omega native Wayland UI and window icon (icon.png)
  tests/                Pure-Omega CLI, UI, codec, and GPU tests
  bin/omega-*-worker    Static Pure-Omega direct SM_89 GPU workers (flux3, ltx25)
  bin/spv2mp4           Pure-Omega SPV1 (+ WAV) to MP4 (H.264 + FLAC) exporter
  models/               .tsv presets + diffusion/, llm/, vae/, ltx2.5/
  out/                  Generated PNG/SPV/MP4 outputs
  recipes.tsv           One tab-separated row per successful run
```

</details>

## Milestones

- **`0.1.0`** — Pure-Omega CLI, warm Vulkan GPU & CPU workers over pipes, interactive REPL, `recipes.tsv`, FLUX.3 Klein & SDXL Turbo presets, `--ref` / `:edit`, `--lora`, `--neg`, and inline terminal previews.
- **`0.2.0`** — Desktop UI (`./omegapulsar-ui`) with live step progress, keyboard-driven `Options` panel, filmstrip browsing, and reference editing.
- **`0.3.0`** — Masked editing (`--init`, `--mask`, `--region`, `--strength`, feathered blend, UI `Brush` / `Box` mask bar), agent-first plain-text CLI (`--agent`, `--models`, `--recipe`, `--notes`, `AGENTS.md`), cancel + error banner, and `4096` size cap.
- **`0.3.1`** — Portable Linux x86-64 tarball, automatic VAE tiling above 4 MP, `9,437,184` pixel cap, default masked strength `0.95`, UI zoom/pan, `Edit Masked`, filmstrip delete, and `Unload VRAM`.
- **`0.4.0`** — Pure-Omega native Wayland UI and PNG/QOI codec replacing SDL3/Dear ImGui, zero UI runtime deps, partial redraws + lazy gallery thumbnails, and crop-to-mask inpainting.
- **`0.5.0`** *(last legacy pre-rename `SigmaPulsar` binary release)* — Video + audio generation, native Pure-Omega `.mp4` playback/scrubbing & H.264+FLAC exporter (`bin/spv2mp4` + `oMGa` verify), Omega `2.0.3` toolchain, and zero-`make` `build.om`.
- **`0.6.0`** — **100% Pure-Omega `2.1.0` MIT** across the entire codebase (zero C/C++/CUDA), 5-pillar verification & release governance, and opt-in `./omegapulsar --pull <preset>`.
- **`0.7.0`** *(per [ADR-0006](docs/adr/0006-two-model-prompt-only-reset.md))* — `omega-pulsar` rename, tri-target cross-compile shims (`x86linux`, `a64linux`, `a64macos`), and 2-model distilled Pure-Omega prompt-generation roster both **`VISUALLY_VERIFIED`** on RTX 4090: **`flux3-klein`** (33-block DiT + Qwen3-VL-4B + FLUX.2 VAE) and **`ltx25-22b`** Distilled (48-layer DiT + 48-layer Gemma-4 12B + 3D Video VAE).
- **`0.8.0`** — **Zero userspace libraries across all 5 binaries**: Pure-Omega direct-to-silicon Ada Lovelace (`sm_89`) NVRM/UVM/GPFIFO/QMDv3.00/DMA runtime + SPIR-V 1.3 → `SM_89` 128-bit SASS compiler (`src/gpu/vk_rt.om`), Pure-Omega PipeWire/Pulse UNIX-socket WAV audio (`src/ui/08_canvas_gallery.om`), feathered 128 px tiled Flux2 VAE up to `2048×2048`, 2×2 register-blocked `Q8_0` GEMM, and `Q8_0`/`Q6_K` precision upgrades (`flux3-klein` & `ltx25-22b` both **`VISUALLY_VERIFIED`** on RTX 4090 as 100% static ELFs).

## License

OmegaPulsar's entire source tree (`src/`, `build.om`, `tests/`) is licensed under the MIT License. See [LICENSE](LICENSE).

The only build dependency is the `omc` (`2.1.0+`) compiler binary. Downloaded model weights are governed by their own licenses.

## Contact

- X: [@chungpulsar](https://x.com/chungpulsar)
- Website: [chungpulsar.com](https://chungpulsar.com/)
