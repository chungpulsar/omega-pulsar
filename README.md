# OmegaPulsar

[chungpulsar.com](https://chungpulsar.com/) · [X (@chungpulsar)](https://x.com/chungpulsar)

**Local AI image & video generation studio written in 100% Pure [Omega `2.1.0` (`omega-compiler`)](https://github.com/drakestapleton/omega-compiler).**

Fast, private, offline generation, masked editing, and image-to-video on Linux. No node graphs, no config or UI maze — no runtime, container, or internet needed. Self-contained, zero telemetry, zero ads. Open Source. Free.

![OmegaPulsar desktop UI — Mask Editing & Options](docs/ui-main.png)

![OmegaPulsar desktop UI — Video Player & Options](docs/ui-options.png)

- **100% Pure-Omega MIT studio** — static CLI, native Wayland UI, Vulkan 1.1 + SPIR-V 1.3 GPU workers (`src/gpu/`), `build.om`, and clean-room `.mp4` / H.264 + FLAC codec (`src/img/`).
- **Warm-VRAM workers over pipes** — Pure-Omega Vulkan GPU workers (`omega-vk-worker`, `omega-flux3-worker`, `omega-wan22-worker`, `omega-ltx25-worker`) and CPU fallback (`omega-sd-worker`) over stdin/stdout; zero HTTP ports or daemons, instant VRAM release on exit.
- **Studio editing & agent collaboration** — masked inpainting with Hold-`C` / `Compare` Before/After swap, filmstrip edit-lineage badges, 1-click `Upscale 2×`, scrub-synced video audio, opt-in `--pull <preset>` setup, and a built-in left Agent chat panel (`bin/agent-worker` or `agent.txt`) + plain-text `--agent` / `--pipe` CLI.
- **Self-contained** — models, outputs, and `recipes.tsv` live in one folder with no dotfiles or scattered state.

## Image → Mask Edit → Video Showcase

End-to-end offline workflow on a single 24 GB Vulkan GPU — **base still → masked afterburner ignition → 24 fps straight-runway launch video**, saved directly as a verified Pure-Omega `.mp4` (100% `omegapulsar`, zero external editing):

| 1. Base Image (`flux3-klein` · `1280×704` · `5.9 s`) | 2. Masked Edit (`Edit Masked` · `6.0 s`) |
| :---: | :---: |
| ![Mojave dawn stealth jet base image](docs/demo-05-step1-base.webp) | ![Masked incandescent afterburner ignition edit](docs/demo-05-step2-masked.webp) |

![3. Animated runway launch from LTX-2.5 22B (832x480, 73 frames @ 24 fps, 36.2 s)](docs/demo-05-launch.webp)

> **1. Base (`#0224`):** `flux3-klein` · `1280×704` · `20 steps` · `cfg 1.0` · `seed 957248504` (`5.9 s` warm)<br>
> **2. Mask Edit (`#0237`):** `--init out/0224.png --region 0,385,385,205 --strength 0.95` · `seed 1520138549` (`6.0 s` warm)<br>
> **3. Animate (`#0238`):** `ltx25-22b` *(experimental / `NOT_RUN` in `0.7.0` per [ADR-0005](docs/adr/0005-video-scope-wan22-first.md))* · `832×480` · `73 frames @ 24 fps` · `8 steps` · `cfg 3.0` · `seed 42420231` (`36.2 s` warm, Pure-Omega `bin/spv2mp4` `VERIFY PASS`)

## Download (Linux x86-64)

Get `omegapulsar-0.7.0-linux-x86_64.tar.gz` (on [GitHub Releases](https://github.com/chungpulsar/omega-pulsar/releases/latest)), or build from source:

```bash
tar -xzf omegapulsar-0.7.0-linux-x86_64.tar.gz
cd omegapulsar
```

Requires any Linux x86-64 system (`./omegapulsar-ui` needs a Wayland session; Vulkan GPU workers need `libvulkan.so.1`). Includes `./omegapulsar`, `./omegapulsar-ui`, `bin/spv2mp4`, the Pure-Omega Vulkan GPU workers (`bin/omega-*-worker`), `bin/omega-sd-worker` (CPU fallback), and `models/*.tsv`.

**Verified**

| | Tested |
|---|---|
| Distros & Hardware | Linux x86-64 host CI (`Ubuntu 24.04`, `Debian 12`, `Rocky Linux 9`, `Alpine 3.20`); single tested Vulkan GPU target: `NVIDIA GeForce RTX 4090` (24 GB) — see [docs/COMPATIBILITY.md](docs/COMPATIBILITY.md) |
| Models | `0.7.0` qualified (`10/10 VISUALLY_VERIFIED` on RTX 4090): `flux3-klein`, `sdxl-turbo`, `wan22-ti2v-5b` (T2V & I2V); `experimental` / `NOT_RUN` in `0.7.0`: `ltx25-22b` (per [ADR-0005](docs/adr/0005-video-scope-wan22-first.md)) — see [docs/COMPATIBILITY.md](docs/COMPATIBILITY.md) |

## Quick Start

Run from the studio folder, after [downloading](#download-linux-x86-64) or [building](#build-from-source) and adding [models](#models).

```bash
./omegapulsar --pull flux3-klein                          # opt-in model download (or sdxl-turbo / wan22-ti2v-5b / ltx25-22b)
./omegapulsar-ui                                          # desktop UI
./omegapulsar --model sdxl-turbo "a lighthouse on a rocky coast at dusk"   # one-shot
./omegapulsar --model flux3-klein --size 1024x576          # interactive session
:edit out/0001.png make the sky purple                    # inside the interactive session
```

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

<details>
<summary>Build from source (Linux)</summary>

## Build from source

Everything builds with a single `omc-x86_64` (`v2.1.0`) binary:

```bash
git clone https://github.com/chungpulsar/omegapulsar.git && cd omegapulsar
curl -fsSLO https://github.com/drakestapleton/omega-mv/releases/download/v2.1.0/omc-x86_64
echo "655f9131e8754cd8f59316f3570e3443588b79bec077e483abd91594012a47a2  omc-x86_64" | sha256sum -c
chmod +x omc-x86_64
./omc-x86_64 --out build < build.om
OMC=./omc-x86_64 ./build all
OMC=./omc-x86_64 ./build gpu-workers
OMC=./omc-x86_64 ./build cpu-worker
OMC=./omc-x86_64 ./build test
```

**Pure-Omega GPU workers (`src/gpu/`):**
- `bin/omega-vk-worker` — SDXL Turbo (`sdxl-turbo`)
- `bin/omega-flux3-worker` — FLUX.3 Klein (`flux3-klein`)
- `bin/omega-wan22-worker` — Wan 2.2 TI2V-5B video (`wan22-ti2v-5b`)
- `bin/omega-ltx25-worker` — LTX-2.5 22B video + audio (`ltx25-22b`)

**CPU worker `bin/omega-sd-worker`** (optional fallback when no GPU worker is present or via `--worker`): built with `OMC=./omc-x86_64 ./build cpu-worker`. Needs `models/clip_bpe.bin`.

**Desktop UI `./omegapulsar-ui`** (native Wayland): built by `./build all` above.

UI shortcuts: `Ctrl+L` or `/` focuses the prompt, `Ctrl+Enter` generates, `Ctrl+B` toggles `Options`, `Ctrl+E` toggles `Edit` (mask / reference image), `Hold C` (or topbar `Compare`) flashes the original `init` image before/after on masked edits, `Tab` cycles `Options` fields when focused or toggles full-screen canvas elsewhere, hover-scroll / drag / type on dials (or `Up`/`Down`/`+`/`-` when focused), `Esc` closes one layer per press (popup, field edit, generation, mask, or `Options`), `Left`/`Right` browses the filmstrip (cyan dot marks edited/animated lineage), scroll zooms (`1x–8x`), drag pans when zoomed (middle-drag in Mask mode), `0` or double-click resets zoom, right-click filmstrip thumbnails to delete, and dropping an image sets the reference.

## Models

Layout: `models/{diffusion,llm,vae,lora}` for split weights and LoRAs, plus `.tsv` presets in `models/`. `--model` takes a preset or checkpoint name: a bare `<name>` loads `models/<name>.tsv` if it exists, otherwise `models/<name>`; a value ending in `.tsv` is a preset; a value containing `/` is used as given. The default is SDXL Turbo 1.0 fp16, `models/sd_xl_turbo_1.0_fp16.safetensors`.

| Preset | Files |
|---|---|
| `models/sdxl-turbo.tsv` | `models/sd_xl_turbo_1.0_fp16.safetensors` (steps 4, cfg 1.0, sampler `euler_a`) |
| `models/flux3-klein.tsv` | [`flux3-image-klein-Q8_0.gguf`](https://huggingface.co/leejet/flux-3-image-klein-GGUF) → `models/diffusion/`, [`Qwen3VL-4B-Instruct-Q4_K_M.gguf`](https://huggingface.co/Qwen/Qwen3-VL-4B-Instruct-GGUF) → `models/llm/`, [`flux2-vae.safetensors`](https://huggingface.co/Comfy-Org/Flux-2-Klein-4B) → `models/vae/` (steps 16, cfg 1.0, sampler `euler`) |
| `models/ltx25-22b.tsv` | `models/ltx2.5/` (`ltx-2.5-22b-dev-Q4_K_M.gguf`, `gemma4-12b-with-proj-ltx-2.5-Q8_0.gguf`, video + audio VAEs; 24 fps video + 24 kHz stereo audio, steps 8, cfg 3.0 — *experimental / `NOT_RUN` in `0.7.0` per ADR-0005*) |
| `models/wan22-ti2v-5b.tsv` | `models/wan2.2/` (`Wan2.2-TI2V-5B-Q8_0.gguf`, `umt5-xxl-encoder-Q8_0.gguf`, `wan2.2_vae.safetensors`; 16 fps silent T2V & I2V, steps 16, cfg 5.0) |

Model page: [Black Forest Labs FLUX.3 Image Klein](https://huggingface.co/black-forest-labs/flux-3-image-klein).

## Editing (Mask & Image Ref)

- **Mask only** (leave **Image Ref** empty): Select an image in the filmstrip, turn on mask mode with **Edit** (`Ctrl+E`) → **Mask area** or `H`, paint with **Brush** or **Box**, and prompt what should go inside the mask. Pixels outside the mask stay untouched, size locks to the selected image, default strength is `0.95`, and the mask clears when done. To remove an object, mask slightly past its edges and describe the replacement background (not *"remove X"*).
- **Image Ref only** (no mask): Set a reference from **Edit** (`Ctrl+E`) with **Use current as reference** or **Choose reference image...**, or drop an image onto the window, to guide a new generation's subject, character, or style — or run whole-image instruction edits on models that support them (such as FLUX.3 Klein). Uses your current Options `Width` and `Height`.
- **Both (Mask + Image Ref)**: Edit only the masked region using the reference image for what goes inside the mask.
- **Before/After & Lineage**: Hold **`C`** (or click **`Compare`**) on any masked edit to flash between the original `init` image and the edited result. Edited and animated thumbnails carry a cyan lineage dot in the filmstrip so you can branch from any step.
- **Video & Scrub-Synced Audio**: Click **`Animate`** to run I2V (`wan22-ti2v-5b` qualified in `0.7.0`, or `ltx25-22b` with 24 kHz stereo audio — *experimental / `NOT_RUN` in `0.7.0`*), scrub frame-by-frame with synced `.wav` playback, and export verified `.mp4` (H.264 + FLAC) with 1 click.
- **Options persistence**: All Options (`steps`, `cfg`, `seed`, `batch`, `neg`, `lora`, `Image Ref`) apply to every run until you change or clear them. Zoom with the mouse wheel (`1x–8x`), pan with left-drag (or middle-drag while masking), and reset with `0` or double-click.

## Reference

<details>
<summary>CLI options and interactive commands</summary>

```
Usage: ./omegapulsar [--model <name-or-path>] [--worker <path>] [--pull <preset>] [--cfg <float>] [--size WxH] [--steps N] [--seed N] [--n N] [--neg <text>] [--lora <name[:weight]>] [--ref <image>] [--init <image> --mask <png>|--region x,y,w,h [--strength F]] [--agent] [--version] ["<prompt>"]
```
With a prompt, OmegaPulsar makes one image, prints `out/NNNN.png (X.XXs)`, and exits `0`. Without a prompt, it starts interactive mode. An invalid option or value prints an error and exits `1`.
| Option | Meaning |
|---|---|
| `--model <name-or-path>` | Checkpoint or preset (see [Models](#models)). |
| `--worker <path>` | Override the worker binary path. When omitted, OmegaPulsar auto-selects the matching Pure-Omega Vulkan GPU worker (`./bin/omega-{vk,flux3,wan22,ltx25}-worker`), falling back to `./bin/omega-sd-worker`. |
| `--size WxH` | Width and height, each 64 to 4096 (multiple of 64), max 9,437,184 px (default `512x512`; VAE tiling auto-enables above 4 MP). |
| `--steps N` | Sampling steps, 1 to 100 (default `4`, or the preset default). |
| `--cfg <float>` | Guidance scale, 0.0 to 30.0 (default `1.0`, or the preset default). |
| `--seed N` | Fixed seed, 0 to 2147483647. Without it, each image gets a new random seed from `/dev/urandom`. |
| `--n N` | Images per prompt, 1 to 16 (default `1`; sequential seeds if `--seed` is set). |
| `--neg <text>` | Negative prompt (takes effect when `--cfg` > `1.0`). |
| `--lora <name[:weight]>` | Apply one LoRA (weight defaults to `1.0`). A bare name loads `models/lora/<name>`, trying `.safetensors` then `.gguf` if needed; a path with `/` is used as given. |
| `--ref <image>` | One-shot only: edit this image, with the prompt as the instruction. Needs a model with native image editing, such as FLUX.3 Klein. In interactive mode use `:edit`. |
| `--init <image>` | Base image for masked inpainting (paired with `--mask` or `--region`). |
| `--mask <png>` | Grayscale mask PNG (white = edit, black = keep) for masked editing. |
| `--region x,y,w,h` | Rectangular mask region in pixels for masked editing. |
| `--strength F` | Edit strength, 0.0 to 1.0 (default `0.95` for masked edits, `0.75` for img2img). |
| `--models` | List available presets and checkpoints and exit. |
| `--pull <preset>` | Opt-in download of model weights for `sdxl-turbo`, `flux3-klein`, `wan22-ti2v-5b`, or `ltx25-22b` (zero automatic network calls; skips existing files). |
| `--version` / `-V` | Print version (`omegapulsar 0.7.0`) and exit. |
| `--recipe <id>` | Print a saved recipe from `recipes.tsv` (`last` for latest). |
| `--notes` / `--note-done <id>` | List open UI correction notes from `notes.txt`, or mark one done. |
| `--agent` | Emit plain-text key-value blocks for agent tooling (see `AGENTS.md`). |
| `--pipe` | Machine-readable stdin/stdout mode used by `./omegapulsar-ui` (`READY`, `OK\t<id>\t<path>\t<ms>\t<seed>`, `ERR <msg>`). |
Interactive mode prints a hint line, then a status bar (e.g. `omegapulsar · flux3-klein · 1024x576 · 16 steps · cfg 1.0 · seed random`) and a `> ` prompt before each input. Empty lines are ignored. `quit`, `exit`, or Ctrl+D ends the session. Each success prints `  out/NNNN.png (X.XXs · seed N)`, followed by an inline preview in Konsole, Kitty, Ghostty, or WezTerm.
| Command | Effect |
|---|---|
| `:size WxH` | Change the size (same rules as `--size`). |
| `:steps N` | Change the steps (1 to 100). |
| `:cfg F` | Change the cfg (same rules as `--cfg`). |
| `:seed N` / `:seed random` | Lock a seed, or go back to a new random seed per image. |
| `:n N` | Images per prompt (1 to 16; sequential seeds if locked). |
| `:neg [text]` | Set negative prompt (omit text to clear; takes effect when `cfg` > `1.0`). |
| `:lora [name[:weight]]` | Set the LoRA (same lookup as `--lora`); omit the name to clear it. `:replay` restores it. |
| `:model <name-or-path>` | Switch model or preset. An invalid model is rejected and the current warm worker stays loaded. |
| `:edit <path\|last> <instruction>` | Edit an image with the current model. `last` is the last image made in this session. |
| `:replay <id>` | Re-run a recipe from `recipes.tsv` with its exact settings (model, size, steps, cfg, seed, ref, prompt). |
| `:history` | Show the last 10 rows of `recipes.tsv`. |
| `:open` | Open the last image in the desktop viewer with `xdg-open`. |
| `:help` | List these commands. |
| `:quit` / `:q` | Unload the model and exit. |

</details>

<details>
<summary>Preset keys</summary>

A preset is a list of `key<TAB>value` lines. Path keys: `model`, `diffusion`, `llm`, `llm_vision`, `clip_l`, `clip_g`, `t5xxl`, `vae`, `taesd`. Optional defaults: `steps`, `cfg`, `sampler` (default `euler_a`). `--steps` and `--cfg` override preset defaults.
```
diffusion	models/diffusion/flux3-image-klein-Q8_0.gguf
llm	models/llm/Qwen3VL-4B-Instruct-Q4_K_M.gguf
vae	models/vae/flux2-vae.safetensors
steps	16
cfg	1.0
sampler	euler
```

</details>

<details>
<summary>Wire protocol, <code>recipes.tsv</code>, and folder layout</summary>

For each image, the CLI sends the worker one tab-separated line:
```
out/<NNNN>.png	<width>	<height>	<steps>	<cfg>	<seed>	<sampler>	<ref_path>	<prompt>
out/<NNNN>.png	<width>	<height>	<steps>	<cfg>	<seed>	<sampler>	<ref_path>	<neg>	<prompt>	<lora>
```
`<ref_path>` is empty for text-to-image. During sampling the worker may report `PROG <step> <steps>`; it finishes with `OK` or `ERR <reason>`. Each successful run appends one 15-column row to `recipes.tsv` (18 columns when `--init` is used, appending `init`, `mask`, `strength`) and `fsync`s it (`<model>` is the preset name without `.tsv`, or the checkpoint file name; unused fields are empty; `<ts>` is UTC ISO `YYYY-MM-DDTHH:MM:SSZ`):
```
<NNNN>	<model>	<width>	<height>	<steps>	<cfg>	<seed>	out/<NNNN>.png	<duration_ms>	<prompt>	<ref_path>	<sampler>	<neg>	<lora>	<ts>
```
```
omegapulsar/
  build.om              Pure-Omega build, test, and release coordinator (Makefile shim included)
  AGENTS.md             agent-first CLI and masked-edit workflow
  src/*.om              Pure-Omega CLI source modules
  src/gpu/              Pure-Omega Vulkan 1.1 + SPIR-V 1.3 GPU engine & workers
  src/img/              Pure-Omega PNG/QOI/SPV1/MP4 image & video codecs
  src/ui/               Pure-Omega native Wayland UI and window icon (icon.png)
  tests/                Pure-Omega CLI, UI, codec, and GPU tests (`tests/gpu/`)
  bin/omega-*-worker    Pure-Omega Vulkan GPU workers (vk, flux3, wan22, ltx25)
  bin/omega-sd-worker   Pure-Omega CPU worker (fallback or via --worker)
  bin/spv2mp4           Pure-Omega SPV1 (+ WAV) to MP4 (H.264 + FLAC) exporter
  bin/omav-tool         optional Pure-Omega OMAV01 / 60 fps optical-flow tool (make omav-tool)
  models/               checkpoints, .tsv presets, diffusion/, llm/, vae/, lora/
  out/                  generated PNG files (out/0001.png, …)
  cache/                local Vulkan shader cache
  recipes.tsv           one tab-separated row per successful run
```

</details>

<details>
<summary>CPU worker build (<code>bin/omega-sd-worker</code>)</summary>

```bash
# Built directly from omc-x86_64 (v2.1.0+, no omega-mv checkout needed):
mkdir -p bin
./omc-x86_64 --build-app diffusion-cpu --target x86linux --out bin/omega-sd-worker && chmod +x bin/omega-sd-worker
# Or via Makefile:
make cpu-worker OMC=./omc-x86_64
```

</details>

</details>

## Milestones

- **`0.1.0`** — Pure-Omega CLI, warm Vulkan GPU (`sd-worker`) and CPU (`omega-sd-worker`) workers over pipes, interactive REPL, `recipes.tsv`, FLUX.3 Klein & SDXL Turbo presets, `--ref` / `:edit`, `--lora`, `--neg`, and inline terminal previews.
- **`0.2.0`** — Optional SDL3 + Dear ImGui desktop UI (`./omegapulsar-ui`) with live step progress, keyboard-driven `Options` panel, filmstrip browsing, and reference editing.
- **`0.3.0`** — Masked editing (`--init`, `--mask`, `--region`, `--strength`, feathered blend, UI `Brush` / `Box` mask bar), agent-first plain-text block CLI (`--agent`, `--models`, `--recipe`, `--notes`, `AGENTS.md`), cancel + error banner, `4096` size cap, ratio frame preview, and UI polish.
- **`0.3.1`** — Portable Linux x86-64 tarball, automatic VAE tiling above 4 MP, `9,437,184` pixel cap, default masked strength `0.95`, edit fields in `recipes.tsv`, `--help` exit `0`, UI zoom/pan, `Edit Masked` button, filmstrip delete, and `Unload VRAM`.
- **`0.4.0`** — Pure-Omega native Wayland UI and PNG/QOI codec replacing SDL3/Dear ImGui, zero UI runtime deps, partial redraws + lazy gallery thumbnails, hover-scroll/drag/type dials, area-preserving aspect presets, `Ctrl+B`/`Ctrl+E`/single-layer `Esc`, and crop-to-mask inpainting with seam color matching.
- **`0.5.0`** — Video + 48 kHz stereo audio generation (`ltx25-22b`, `wan22-ti2v-5b`, one-click `Animate` I2V), native Pure-Omega `.mp4` playback/scrubbing & H.264+FLAC exporter (`bin/spv2mp4` + `oMGa` verify), Omega `2.0.3` toolchain + zero-`make` `build.om` coordinator & test suite, live gallery auto-refresh, and sharper TTF anti-aliased text.
- **`0.6.0`** *(Still Image Studio qualified on `omega-pulsar-dev`, receipt `evidence/gpu-gate-61820b4.ab577a813f44.tsv`)* — **100% Pure-Omega `2.1.0` MIT** across the entire codebase (zero C/C++/CUDA, zero third-party `SRCL` sources), 5-pillar verification & release governance, **8/8 `VISUALLY_VERIFIED`** still-image workflows (`flux3-klein` incl. 3-stream `image_cond` `--ref` & `mask+ref`, `sdxl-turbo`, masked edit, `2× Crisp` upscale), Hold-`C` / `Compare` Before/After swap, filmstrip edit-lineage badges, and opt-in `./omegapulsar --pull <preset>` (`wan22-ti2v-5b` & `ltx25-22b` remain experimental until `0.7.0`).
- **`0.7.0`** *(Video Studio — Wan 2.2, per [ADR-0005](docs/adr/0005-video-scope-wan22-first.md), receipt `evidence/gpu-gate-bccae14.2bab8b5381bb.tsv`)* — **10/10 `VISUALLY_VERIFIED`** on RTX 4090: adds Pure-Omega `wan22-ti2v-5b` Text-to-Video & separated-timestep Image-to-Video (UMT5-XXL GGUF SentencePiece tokenizer, 30-block Vulkan DiT, 3D Video VAE encoder & decoder, verified `bin/spv2mp4` export), `omega-pulsar` rename, tri-target cross-compile shims (`x86linux`, `a64linux`, `a64macos`), and `mask_edit.om` edge-crop fix (`ltx25-22b` explicitly deferred to `experimental` / `NOT_RUN` per ADR-0005).

## License

OmegaPulsar's entire source tree (`src/`, `build.om`, `tests/`) is licensed under the MIT License. See [LICENSE](LICENSE).

The only build dependency is the `omc` (`2.1.0+`) compiler binary. Optional CPU fallback `bin/omega-sd-worker` (when built via `omc --build-app`) and downloaded model weights are governed by their own licenses.

## Contact

- X: [@chungpulsar](https://x.com/chungpulsar)
- Website: [chungpulsar.com](https://chungpulsar.com/)
