---
name: sigmapulsar
description: Generate images, run masked inpaint edits, upscale 2x, and animate 24 fps videos locally on Linux using SigmaPulsar's plain-text --agent and --pipe CLI (100% offline, zero HTTP server).
---

# SigmaPulsar Local Image & Video Studio

Use SigmaPulsar when the user asks to generate local images, perform masked edits, handle saved UI fix notes, or animate stills into verified `.mp4` videos offline.

## Quick Commands

```bash
# List available local model presets
./sigmapulsar --models

# One-shot image generation (plain-text block output)
./sigmapulsar --agent --model flux3-klein --size 1280x704 --steps 20 --cfg 1.0 "<prompt>"

# Masked edit with rectangle (x,y,w,h) or PNG mask (white = edit, black = keep)
./sigmapulsar --agent --model flux3-klein --init out/0001.png --region 0,385,385,205 --strength 0.95 "<prompt>"

# Inspect a past generation
./sigmapulsar --recipe 0001

# Read & complete UI fix notes
./sigmapulsar --notes
./sigmapulsar --note-done 0001
```

## Warm-VRAM Session (`--pipe`)

```bash
./sigmapulsar --pipe --model flux3-klein
```

Wait for `READY`, then send one command or prompt per line (`:size WxH`, `:steps N`, `:cfg F`, `:seed N`, `:init <path>`, `:mask <path|region:x,y,w,h>`, `:strength F`, `quit`).

## Right-Panel Agent Chat Protocol (`Options | Agent`, `Ctrl+G`)

`./sigmapulsar-ui` spawns `bin/agent-worker` (or the command in `agent.txt`) over plain stdin/stdout pipes:

- **UI → Agent (stdin):**
  ```text
  CTX	mode=img	mask=1
  USER	make the sky golden sunrise
  ```
- **Agent → UI (stdout):**
  ```text
  TEXT	Running a masked sky edit at strength 0.95.
  ACT	edit	golden sunrise sky with soft desert mist
  DONE
  ```

Supported `ACT` kinds: `gen`, `edit`, `animate`.
