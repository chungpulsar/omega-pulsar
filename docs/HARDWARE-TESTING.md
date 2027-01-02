# Test Your GPU in 3 Minutes

Own an **RTX 3060–3090 (`sm_86`)**, **RTX 4060/4070/4080 (8–16 GB `sm_89`)**, **RTX 5070–5090 (`sm_120`)**, **AMD RX 7000/9000 (RDNA 3/4)**, **Intel Arc (Alchemist / Battlemage)**, or **Apple Silicon (`G13–G16` M1/M2/M3/M4)**? Thank you for helping verify OmegaPulsar on real silicon!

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

Optional: build and test the opt-in Vulkan 1.1 bridge workers (`bin/omega-flux3-vk-worker` and `bin/omega-ltx25-vk-worker`, verified live on RTX 4090 Vulkan ICD with `flux3-klein` 8 GB bit-exact and `ltx25-22b` 25f + stereo audio; AMD RADV / Intel ANV / RTX 3000 / RTX 5000 hardware `BLOCKED_HARDWARE`). With `--backend auto` (default), OmegaPulsar automatically uses `./bin/omega-*-vk-worker` on AMD/Intel or when direct Ada is absent:

```bash
./build vk-workers
./omegapulsar --backend vk --model flux3-klein --size 512x512 "a red fox in snow"
./omegapulsar --backend vk --model ltx25-22b --size 512x320 --frames 25 --audio "rain on neon asphalt"
```

> Safety note: automatic GGUF file-bounds validation is active on load, and preset `worker=` entries are strictly restricted to `bin/omega-*` (no absolute paths or `..` traversal).

---

## Apple Silicon (M1/M2/M3/M4 — macOS / Asahi Linux)

Apple Silicon bare-metal AGX (`G13–G16`: `src/gpu/agx_arch.om`, `src/gpu/agx_enc.om`, `tests/agx_test.om`) and `omc --target a64macos` / `a64linux` cross-compilation are host-`PASS`, while live Apple Silicon execution is currently **`BLOCKED_HARDWARE`** (no M1–M4 qualification host in CI yet). Unified memory (`16–192 GB`) is especially well-suited for full-resident `flux3-klein` and `ltx25-22b` once live AGX dispatch and `a64macos` process/Cocoa adapters land.

If you have an **M1/M2/M3/M4 Mac (macOS or Asahi Linux)** and want to help qualify `agx`:
- Open a GitHub Issue using the template below with **Backend tested: `agx`** and **Overall verdict: `BLOCKED_HARDWARE`** (or `NOT_RUN`).
- Include your exact SoC & GPU core count (e.g., `M2 Max / G14C / 38-core GPU`), unified RAM size (`16–192 GB`), OS & kernel version (`sw_vers` + `uname -a` on macOS, or `uname -r` + `ls -l /dev/dri/` on Asahi Linux), and whether you can run native `a64macos` or Asahi `a64linux` test binaries.

---

## 3. Open a GitHub Issue With Your Report

Copy and paste the template below into a new GitHub Issue (please strip any personal usernames or local paths first):

````markdown
### Hardware Test Report
- **GPU model & architecture:** (e.g., RTX 3080 / sm_86, RTX 4070 / sm_89, RTX 5080 / sm_120, RX 7900 XTX / RDNA3, Arc B580 / Xe2, Apple M2 Max / G14C)
- **VRAM / Unified RAM:** (e.g., 8 GB / 12 GB / 16 GB / 24 GB / 64 GB unified)
- **CPU / RAM:** (e.g., AMD Ryzen 7 7800X3D / 32 GB, or Apple M3 Max / 64 GB)
- **OS / kernel & GPU driver:** (`uname -r` + driver version, or `sw_vers` on macOS / Asahi kernel)
- **Git commit:** (`git rev-parse --short HEAD`)
- **Backend tested:** (`ada` / `vk` / `agx` / other)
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
