# OmegaPulsar Agent Guide

OmegaPulsar is a local image generation studio with a plain-text CLI for coding and local agents.

## Studio layout

- `models/` — model weights and `.tsv` presets
- `out/` — generated PNGs (`0001.png`, ...) and masks (`0001_mask.png`, ...)
- `recipes.tsv` — append-only generation log (id, model, size, steps, cfg, seed, path, duration, prompt, ...)
- `notes.txt` — pending fix notes saved from the UI (`Highlight` + `Save note`)

## Output format

`--models`, `--recipe`, `--notes`, and `--agent` emit 0-space, zero-punctuation plain-text blocks separated by one blank line:

```text
<type> [id]
<key> <value>
```

Errors under `--agent` are printed to stdout as:

```text
error
message <reason>
```

## Commands

```bash
# List available model presets
./omegapulsar --models

# Print version
./omegapulsar --version

# Inspect a past generation
./omegapulsar --recipe <id>

# Read pending UI fix notes (empty stdout if none)
./omegapulsar --notes

# Remove a handled fix note (add --agent for error block on stdout)
./omegapulsar --note-done <id>

# One-shot generation (prompt is positional)
./omegapulsar --agent --model <id> [--size WxH] [--steps N] [--cfg F] [--seed N] [--n N] "<prompt>"

# Masked edit with a PNG mask (white = edit, black = keep; default strength 0.95)
./omegapulsar --agent --model <id> --init out/0001.png --mask out/0001_mask.png --strength 0.95 "<prompt>"

# Masked edit with a rectangle (x,y,w,h)
./omegapulsar --agent --model <id> --init out/0001.png --region 64,64,256,256 --strength 0.95 "<prompt>"
```

Notes:
- `--mask` also accepts `region:x,y,w,h`.
- `--size` and `--init` allow dimensions `64..4096` (multiples of 64) up to `9437184` total pixels (e.g. `3840x2176`, `3072x3072`); VAE tiling auto-enables above 4 MP.
- Masked edits default to `--strength 0.95` (`0.75` for unmasked `--init`), use a 12 px feathered blend, and record `init`, `mask`, and `strength` in `recipes.tsv` (printed by `--recipe <id>`).
- `ms` reports generation compute time in milliseconds (excluding model load).

## Warm-VRAM sessions (`--pipe`)

Keep the model loaded across multiple generations:

```bash
./omegapulsar --pipe --model <id>
```

1. Wait for `READY` on stdout.
2. Send one command or prompt per line on stdin.
3. Read responses: `PROG <step> <steps>`, `OK\t<id>\t<path>\t<ms>\t<seed>`, or `ERR <message>`.

Pipe commands (send with no argument to clear `ref`, `init`, `mask`, `strength`, `neg`, or `lora`):
- `:model <id>` `:size WxH` `:steps N` `:cfg F` `:seed <N|random>` `:n N`
- `:neg <text>` `:lora <name[:weight]>` `:ref <path>`
- `:init <path>` `:mask <path|region:x,y,w,h>` `:strength <0.0-1.0>`
- `quit`

## Handling UI fix notes

1. Run `./omegapulsar --notes`.
2. For each `note <id>`, inspect `image`, `mask`, `region`, and `text` (and optionally `./omegapulsar --recipe <id>` for original model/seed/prompt).
3. Run a masked edit with `--init <image> --mask <mask>` (or via `--pipe`).
4. Run `./omegapulsar --note-done <id>` when finished.

## Toolchain & Omega 2.1.7 libraries

- Always list the exact files/directories and ask for user confirmation before deleting anything.
- **Verification discipline & verdict words:** Only use the 6 strict verdict words: `PASS`, `FAIL`, `NOT_RUN`, `BLOCKED_HARDWARE`, `BLOCKED_OPERATOR`, `MISSING_IMPLEMENTATION` (plus `VISUALLY_VERIFIED` only after inspecting rendered PNG/MP4 outputs directly). Host passes (`./build test`) are never reported as GPU qualification (`./build test-gpu`). Every new gate must include a negative-control mutant that fails it.
- **Immutable receipts (`evidence/`):** Receipts under `evidence/` are append-only, name the exact clean commit (`dirty=0`), and are never modified, renamed, or deleted. Never hand-type status metrics — generate them via `./build report`.
- **Git commit discipline:** Use small, atomic, single-concern commits (`<type>(<scope>): <summary>`) with a body naming the gates verified and unchanged trust anchors (`LICENSE`, `omc` pin); `git diff --cached --check` must pass with zero whitespace errors.
- Privacy & release hygiene: always commit and tag with `TZ=UTC` (no local timezone offset) using the repo's noreply GitHub identity; always push to `origin` (`omega-pulsar-dev`) first and never push to `public` without explicit user confirmation; run `./build release-gate` before packaging; pack release tarballs with Pure-Omega static binaries only (`--sort=name --owner=0 --group=0 --numeric-owner --mtime='UTC 2026-01-01' | gzip -n -9`) and verify zero local home-directory paths or local usernames in staged artifacts.
- Always build with **Omega `2.1.7`** (`omc-x86_64`, `sha256 e0589639a33a7f3abefa8d7de56f1b1ae548695a33b21530be8d82e488907ec9`) via `./build` (`build.om`) and verify changes with `./build test`.
- Keep OmegaPulsar **100% clean-room MIT Pure Omega** (`0` `.sh` scripts, `0` `Makefile`, `0` Python; only build dependency is `omc` `2.1.7+`):
  - Clean-room MIT media modules `src/img/{08_sha256,09_wav,10_mp4_av,10b_h264_enc,10c_aac_enc,13_om_media}.om` power `bin/spv2mp4` (`./bin/spv2mp4 <clip.spv> [out.mp4]` and `--verify <file.mp4>`) and `bin/om-media` (`./bin/om-media audio <in.wav> --out <out.m4a>`, `encode`, `drawtext`, `svg2png`).
  - Clean-room MIT tools (`tools/install_hooks.om` -> `bin/install-hooks`, `tools/render_release_media.om` -> `bin/render-release-media`, `tools/agent_worker.om` -> `bin/agent-worker`) replace all shell/Makefile/Python helpers.
  - Clean-room MIT direct-to-silicon Ada Lovelace (`sm_89`) GPU workers (`./build gpu-workers`) build static ELFs `bin/omega-{flux3,ltx25}-worker` (zero `libvulkan.so.1`, zero `libc`).
  - Optional CPU fallback: `./build cpu-worker` builds `bin/omega-sd-worker` via `omc --build-app diffusion-cpu --target x86linux`.

## Multi-Agent Orchestration (Constant-Goal Mode)

- **Topology:** 1 Lead Orchestrator + 2–3 parallel Specialist Engineers (max 3–4 concurrent to prevent shared-manifest thrash) + 1 read-only Cold Reviewer (`research`) before release tags.
- **Strict Disjoint File Ownership:** Every engineer receives an explicit write-file allowlist; **only the Lead** edits shared manifests (`src/UNITS.tsv`, `build_targets.tsv`, `build_tests.tsv`, `build.om`) and runs `git commit` / `git push`.
- **Hard Engineer Exit Contract:** Every engineer returns exact files changed, positive test verdict, `>= 1` negative-control mutant that fails closed, zero local home-directory path leaks, `0` `.sh` / `0` `Makefile` / `0` Python, and `git diff --check` clean.
- **Constant-Goal Loop:** Read `docs/PROJECT-PLAN.md` -> pick 2–3 disjoint milestone slices -> launch engineers in parallel -> wait reactively -> Lead wires manifests and runs `./build release-gate && ./build test` -> atomic `TZ=UTC` commit & push to `origin` -> update `docs/PROJECT-PLAN.md` -> next wave.
- **Human-Gated Stops:** Pause only for operator-gated actions — pushing to `public`, deleting files/directories, or `BLOCKED_HARDWARE` silicon runs (full protocol in `docs/ENGINEERING-HANDBOOK.md` Section 9).

