# Getting Started with OmegaPulsar (60-Second Setup)

OmegaPulsar ships as a `~1.2 MB` bundle of **8 static Linux x86-64 binaries** (`0` Python, `0` CUDA, `0` Vulkan, `0` `libc`). Because OmegaPulsar is 100% air-gapped and never phones home, you place model weights locally under `models/`.

---

## 1. Extract the Release (or Build from Source)

```bash
tar -xzf omegapulsar-linux-x86_64.tar.gz
cd omegapulsar
```

To build from source instead (only dependency is `omc` `2.1.7`):

```bash
./omc-x86_64 --out build < build.om
./build all && ./build ui-drm && ./build ui-rec && ./build gpu-workers
./build test
```

---

## 2. Place Local Model Weights

OmegaPulsar reads preset files in `models/*.tsv`. Place weights at the exact paths below (or edit the `.tsv` preset to point to your existing local files):

### Image Generation — `flux3-klein` (`models/flux3-klein.tsv`)
| Role | Preset Key | Exact Local Path | Approx. Size |
| :--- | :--- | :--- | ---: |
| DiT | `diffusion` | `models/diffusion/flux3-image-klein-Q8_0.gguf` | `5.8 GB` |
| Text Encoder | `llm` | `models/llm/Qwen3VL-4B-Instruct-Q8_0.gguf` | `4.0 GB` |
| VAE | `vae` | `models/vae/flux2-vae.safetensors` | `321 MB` |

### Video + Synchronized Audio — `ltx25-22b` (`models/ltx25-22b.tsv`)
| Role | Preset Key | Exact Local Path | Approx. Size |
| :--- | :--- | :--- | ---: |
| Dual-Stream DiT | `diffusion` | `models/ltx2.5/ltx-2.5-22b-distilled-Q6_K.gguf` | `15.1 GB` |
| Text Encoder | `llm` | `models/ltx2.5/gemma4-12b-with-proj-ltx-2.5-Q8_0.gguf` | `13.4 GB` |
| 3D Video VAE | `vae` | `models/ltx2.5/ltx-2.5-video-vae-conv-bf16.safetensors` | `2.4 GB` |
| Audio VAE + Vocoder | `audio_vae` | `models/ltx2.5/ltx-2.5-audio-vae-bf16.safetensors` | `204 MB` |

---

## 3. Run the Offline Preflight Check

```bash
./omegapulsar --check
```

This checks GPU device nodes (`/dev/nvidia0`, `/dev/nvidia-uvm`), compiled Pure-Omega binaries (`bin/*`), and every preset in `models/*.tsv` so you immediately know what is ready or missing.

---

## 4. Supported GPUs & VRAM Tiers

OmegaPulsar auto-detects your NVIDIA Ada Lovelace (`sm_89`) GPU's real VRAM via NVRM and automatically chooses the fastest execution tier:

| GPU Tier | Examples | `flux3-klein` Mode | `ltx25-22b` Mode |
| :--- | :--- | :--- | :--- |
| **24 GB+** | RTX 4090 | Full-resident (`0.66 s` warm) | Full-resident (`2.21 s` warm) |
| **16 GB** | RTX 4080 / 4070 Ti Super / 4060 Ti 16 GB | Full-resident | Partial resident + async block streaming |
| **12 GB** | RTX 4070 / 4070 Super / 4070 Ti | Full-resident (`9.78 GiB`) | Partial resident + async block streaming |
| **8 GB** | RTX 4060 / 4060 Ti 8 GB / Laptop 4070 | Streamed Qwen3 + DiT (`6.53 GiB`) | Streamed Gemma-4 + DiT (`5.6 GiB`) |

You can also cap VRAM manually (e.g., to share your GPU with other workloads):

```bash
OMEGAPULSAR_VRAM_MB=8192 ./omegapulsar --agent --model flux3-klein "golden hour Kyoto garden"
```

---

## 5. Generate Your First Image or Video

```bash
# Launch the desktop Studio UI (Wayland)
./omegapulsar-ui

# Or zero-socket Linux console UI (Direct DRM/KMS + ALSA)
./omegapulsar-drm

# CLI one-shot image generation
./omegapulsar --agent --model flux3-klein --size 1024x1024 --steps 16 "sunlit botanical conservatory, 35mm film"

# Warm-VRAM daemon (0.66 s per subsequent image)
./omegapulsar --daemon --model flux3-klein &
./omegapulsar --agent --model flux3-klein "misty mountain temple at dawn"

# Video + synchronized stereo audio (SPV1 + universal H.264/AAC MP4)
./omegapulsar --agent --model ltx25-22b --size 768x512 --frames 121 --fps 24 --steps 8 "cinematic gliding shot through Kyoto maple garden, gentle solo piano"
./bin/om-media encode out/0002.spv --out out/0002.mp4 --audio auto
```

---

## 6. Custom / Community Workers (`worker=` in `models/*.tsv`)

Any Pure-Omega worker implementing the OmegaPulsar TSV pipe protocol can be plugged into a preset without editing core CLI code by adding a `worker` key to `models/<name>.tsv`:

```tsv
kind	img
worker	bin/omega-my-worker
diffusion	models/diffusion/my-model.gguf
steps	20
cfg	4.0
```
