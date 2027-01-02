# OmegaPulsar for Coding Agents (Local Zero-Cost Media Studio)

OmegaPulsar gives local coding agents (Claude Code, Cursor, Antigravity, Codex, etc.) a **sub-second, 100% offline, zero-API-cost** image, video, audio, and vector graphics studio over plain-text CLI and warm-VRAM daemons.

---

## 1. Fast Warm-VRAM Image Generation (`0.66 s` per Image)

Start the warm-VRAM daemon once, then fire one-shot `--agent` calls from any tool or script:

```bash
# Start warm-VRAM background daemon (keeps FLUX.3 Klein loaded in VRAM)
./omegapulsar --daemon --model flux3-klein &

# Subsequent generations complete in ~0.66 s (512x512, 4 steps) or ~2.2 s (1024x1024, 16 steps)
./omegapulsar --agent --model flux3-klein --size 1024x1024 --steps 16 "minimalist dark glass dashboard icon, teal rim light"
```

Output is zero-punctuation plain text for trivial parsing:

```text
image 0001
path out/0001.png
seed 123456789
ms 660
```

---

## 2. Persistent Pipe Session (`--pipe`)

For batch asset generation (icons, sprites, storyboards, UI mockups) without spawning a process per frame:

```bash
./omegapulsar --pipe --model flux3-klein
```

Send one command or prompt per line on stdin after `READY`:

```text
:size 1024x1024
:steps 16
:seed 42
isometric ceramic teacup on dark slate, studio lighting
:region 256,256,512,512
:init out/0001.png
:strength 0.90
add rising wisps of glowing steam
quit
```

---

## 3. Targeted Masked Edits & UI Fix Notes

When a human highlights a region in `omegapulsar-ui` and clicks **Save note**, agents pick it up directly:

```bash
# Read pending fix notes from notes.txt
./omegapulsar --notes

# Apply masked edit using the saved mask PNG (or --region x,y,w,h)
./omegapulsar --agent --model flux3-klein --init out/0001.png --mask out/0001_mask.png --strength 0.95 "replace sign text with OMEGAPULSAR"

# Clear handled note
./omegapulsar --note-done 0001
```

---

## 4. Video + Synchronized Audio (`ltx25-22b`)

```bash
# Generate 5 s (121 frames @ 24 fps) video + stereo audio
./omegapulsar --agent --model ltx25-22b --size 768x512 --frames 121 --fps 24 --steps 8 \
  "cinematic slow dolly through a sunlit botanical conservatory, gentle solo grand piano"

# Encode universal CAVLC H.264 + AAC-LC MP4 (plays in VLC, QuickTime, browsers, Discord, X, YouTube)
./bin/om-media encode out/0002.spv --out out/0002.mp4 --audio auto
./bin/spv2mp4 --verify out/0002.mp4
```

---

## 5. Pure-Omega Media & Vector Post-Processing (`bin/om-media`)

Zero `ffmpeg`, zero `ImageMagick`, zero `librsvg` — one `467 KB` static ELF:

```bash
# Render SVG brand assets / diagrams / icons directly to RGBA PNG
./bin/om-media svg2png docs/banner-dark.svg out/banner.png --size 1760x384

# Resize/crop/pad for social or store thumbnails (cover or contain)
./bin/om-media fit out/0001.png out/thumb.png --size 1280x720 --mode cover

# Alpha-composite a logo or watermark onto an image
./bin/om-media overlay out/thumb.png out/logo.png out/thumb_wm.png --x 48 --y 48

# Burn crisp TrueType titles onto an image
./bin/om-media drawtext out/thumb_wm.png out/final.png --text "OmegaPulsar 1.2" --x 64 --y 600 --size 48 --shadow

# Convert PNG -> SPV1, trim/speed/concat video clips, then encode MP4
./bin/om-media png2spv out/final.png out/title.spv --frames 48 --fps 24
./bin/om-media encode out/title.spv out/0002.spv --out out/full.mp4 --audio auto
```

---

## 6. Low-VRAM & Offline Preflight

```bash
# Check GPU devices, static binaries, and model weights offline
./omegapulsar --check

# Cap VRAM explicitly when sharing a GPU with other local models (e.g. local LLM)
OMEGAPULSAR_VRAM_MB=8192 ./omegapulsar --agent --model flux3-klein "clean vector badge"
```
