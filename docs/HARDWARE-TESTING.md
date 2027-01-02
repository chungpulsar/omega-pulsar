# Test Your GPU in 3 Minutes

Own an **RTX 3060–3090 (`sm_86`)**, **RTX 4060/4070/4080 (8–16 GB `sm_89`)**, **RTX 5070–5090 (`sm_120`)**, **AMD RX 7000/9000 (RDNA 3/4)**, or **Intel Arc (Alchemist / Battlemage)**? Thank you for helping verify OmegaPulsar on real silicon!

No Python, PyTorch, CUDA toolkit, or FFmpeg needed — just Linux x86-64 and the single pinned `omc-x86_64` (`2.1.7`) compiler.

---

## 1. Build & Run Host Checks (~1 min)

```bash
git clone https://github.com/chungpulsar/omega-pulsar.git && cd omega-pulsar
./omc-x86_64 --target x86linux --out build < build.om
./build all && ./build gpu-workers && ./build test
```

> Host checks (`./build test`) only confirm the binaries build and enforce fail-closed rules on CPU. Step 2 tests your actual GPU.

---

## 2. Run Preflight & GPU Checks (~2 min)

```bash
# 1. Check GPU device nodes, compiled binaries, and model weights under models/*.tsv
./omegapulsar --check

# 2. Run GPU qualification (requires local weights matching models/*.tsv — see GETTING-STARTED.md)
./build test-gpu

# 3. Optional: test a specific VRAM cap (e.g., 8 GB, 12 GB, or 16 GB)
./omegapulsar --model flux3-klein --vram 8192 --size 1024x576 "misty cedar forest at sunrise"
./omegapulsar --model ltx25-22b --vram 8192 --size 512x320 --frames 9 --audio "rain on neon asphalt"
```

Optional: if you built the Vulkan 1.1 bridge workers, test them with `--backend vk`:

```bash
./omegapulsar --backend vk --model flux3-klein --size 512x512 "a red fox in snow"
```

---

## 3. Open a GitHub Issue With Your Report

Copy and paste the template below into a new GitHub Issue (please strip any personal usernames or local paths first):

````markdown
### Hardware Test Report
- **GPU model & architecture:** (e.g., RTX 3080 / sm_86, RTX 4070 / sm_89, RTX 5080 / sm_120, RX 7900 XTX / RDNA3, Arc B580 / Xe2)
- **VRAM:** (e.g., 8 GB / 12 GB / 16 GB / 24 GB)
- **CPU / RAM:** (e.g., AMD Ryzen 7 7800X3D / 32 GB)
- **Linux kernel & GPU driver:** (`uname -r`, driver version)
- **Git commit:** (`git rev-parse --short HEAD`)
- **Backend tested:** (`ada` / `vk` / other)
- **Overall verdict:** (`PASS` / `FAIL` / `NOT_RUN` / `BLOCKED_HARDWARE` / `VISUALLY_VERIFIED`)

#### `./omegapulsar --check` output
```text
(paste output here)
```

#### Test output / notes
- `./build test`: `PASS` / `FAIL`
- `./build test-gpu`: `PASS` / `FAIL` / `NOT_RUN`
- `--vram` tier tested (if any):
- Any errors, warnings, or visual notes:
````
