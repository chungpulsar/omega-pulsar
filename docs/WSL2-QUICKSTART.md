# Windows 11 + WSL2 Quickstart

> **Status: `NOT_RUN` / `BLOCKED_HARDWARE`** — community testing welcome!
> Windows WSL2 exposes `/dev/dxg` (WDDM paravirtualization) rather than native Linux `/dev/nvidia*` device nodes, so direct `sm_89` NVRM ioctls (`--backend ada`) do **not** work inside WSL2. WSL2 users should test **`--backend vk`** (via `./build vk-workers` with the NVIDIA WSL2 Vulkan ICD or Mesa Dozen) or the CPU fallback (`./build cpu-worker`).

This 1-page guide lets **Windows 11 + NVIDIA RTX 30/40/50** users test OmegaPulsar's static Linux x86-64 binaries without dual-booting.

---

## 1. Install WSL2 (Ubuntu) & Windows NVIDIA Driver

1. In an elevated PowerShell window on Windows 11:
   ```powershell
   wsl --install -d Ubuntu
   ```
   Reboot if prompted and finish creating your Ubuntu user.
2. Install a current **NVIDIA Game Ready or Studio driver** on **Windows** (do **not** install a Linux NVIDIA kernel driver inside WSL2 — the Windows driver automatically exposes your GPU to WSL2 via `/dev/dxg`).
3. Inside Ubuntu (WSL2), confirm the GPU device node is present:
   ```bash
   ls -l /dev/dxg
   ```

---

## 2. Download `v1.2.0` Release or Build Vulkan Workers

**Option A — Prebuilt `v1.2.0` static tarball:**
```bash
tar -xzf omegapulsar-linux-x86_64.tar.gz
cd omegapulsar
```

**Option B — Build from source (requires only the pinned `omc-x86_64` `2.1.7` compiler):**
```bash
git clone https://github.com/chungpulsar/omega-pulsar.git && cd omega-pulsar
./omc-x86_64 --target x86linux --out build < build.om
./build all && ./build vk-workers && ./build test
```

> **Vulkan ICD in WSL2:** `--backend vk` loads `libvulkan.so.1` at runtime (via NVIDIA's WSL2 Vulkan ICD or Mesa `dzn`/Dozen). If no Vulkan ICD is available yet in your WSL2 distro, you can still test CPU fallback with `./build cpu-worker`.

---

## 3. Place Local Model Weights

OmegaPulsar is 100% air-gapped and reads local weights from `models/*.tsv`. Place your GGUF / Safetensors files at the paths listed in [GETTING-STARTED.md](GETTING-STARTED.md#2-place-local-model-weights).

---

## 4. Run Preflight & Vulkan Test

```bash
# 1. Inspect device nodes, binaries, and model presets
./omegapulsar --check

# 2. Test FLUX.3 Klein via the Vulkan backend with an 8 GB VRAM cap
./omegapulsar --backend vk --vram 8192 --agent --model flux3-klein --size 512x512 "golden hour Kyoto garden"

# 3. Optional: test LTX-2.5 video + audio via Vulkan
./omegapulsar --backend vk --vram 8192 --agent --model ltx25-22b --size 512x320 --frames 9 --audio "rain on neon asphalt"
```

Note: `./omegapulsar --check` will report `/dev/nvidia*` as absent inside WSL2 — that is expected because WSL2 uses `/dev/dxg`.

---

## 5. Submit a Hardware Test Report

Whether your run ends in `PASS`, `FAIL`, or `BLOCKED_HARDWARE`, please share your results using the **[Hardware Test Report](https://github.com/chungpulsar/omega-pulsar/issues/new?template=hardware-report.yml)** issue form (strip any personal usernames or local paths first) with:
- **Backend tested:** `vk` (or `auto`)
- **VRAM / Unified RAM & OS:** e.g. `12 GB VRAM | Windows 11 WSL2 (Ubuntu 24.04) | NVIDIA Windows Driver 572.x`
- Full `./omegapulsar --check` output, command, timing, and any Vulkan ICD / `dzn` diagnostics.
