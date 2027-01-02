> [!NOTE] Historical snapshot of the `0.8.0` stack map. See [ARCHITECTURE.md](ARCHITECTURE.md) for the current `1.2.0+` 4-layer architecture and contributor map.

# OmegaPulsar Stack Map (App → Kernel Space → Silicon)

Verified on `omega-pulsar` (`0.8.0`+) via `file` and `ldd` — **all 6 binaries (`./build`, `./omegapulsar`, `./omegapulsar-ui`, `./bin/spv2mp4`, `./bin/omega-flux3-worker`, `./bin/omega-ltx25-worker`) are 100% statically linked Pure-Omega ELFs (`not a dynamic executable`, 0 shared libraries, 0 `libc`, 0 `ld-linux`, 0 `make`, 0 non-Omega user space)**.

## Architecture Diagram (Mermaid)

```mermaid
flowchart TD
    subgraph OM_STATIC["100% Pure Omega — All 5 Static ELFs (0 Shared Libs, 0 libc, 0 Dynamic Linker)"]
        CLI["./omegapulsar<br/>CLI / --agent / --pipe / --pull"]
        UI["./omegapulsar-ui<br/>Native Wayland wl_shm, TTF, PNG/QOI, WAV"]
        MP4["./bin/spv2mp4<br/>Pure-OM H.264 + FLAC + MP4 mux"]
        F3["./bin/omega-flux3-worker<br/>FLUX.3 Klein (Q8_0) + Qwen3-VL-4B (Q8_0) + FLUX.2 VAE"]
        LTX["./bin/omega-ltx25-worker<br/>LTX-2.5 22B Distilled (Q6_K) + Gemma-4 + LTX VAEs"]
        CORE["Shared Pure-Omega GPU Stack (src/gpu/)<br/>Loaders & Tokenizers: gguf.om · st_read.om · qwen_bpe.om · gguf_tok.om<br/>SPIR-V 1.3 Emitters: spv_asm, spv_diff_a/b, spv_gguf, spv_dit, spv_conv3d<br/>Direct-to-Silicon Ada SM_89 Runtime & SASS Compiler: vk_rt.om<br/>(SPIR-V 1.3 → SM_89 128-bit SASS · NVRM/UVM · GPFIFO · QMDv3.00 · DMA)"]
        F3 --> CORE
        LTX --> CORE
    end

    subgraph KERNEL["Linux Kernel Space (Non-Omega)"]
        DEV["/dev/nvidiactl · /dev/nvidia0 · /dev/nvidia-uvm<br/>nvidia.ko · nvidia-uvm.ko · nvidia-modeset.ko · nvidia-drm.ko"]
    end

    subgraph HW["Hardware"]
        GPU["NVIDIA GeForce RTX 4090 (Ada Lovelace SM_89, 24 GiB VRAM + GSP)"]
    end

    CLI -->|"stdin/stdout TSV pipe (syscalls)"| F3
    CLI -->|"stdin/stdout TSV pipe (syscalls)"| LTX
    UI -->|"Wayland & PipeWire/Pulse UNIX sockets (syscalls)"| DEV
    MP4 -->|"direct file syscalls"| DEV
    CORE -->|"Direct NVRM/UVM ioctl() + mmap() + GPFIFO doorbell (syscalls)"| DEV
    DEV -->|"PCIe / GSP RPC"| GPU
```

## ASCII Wireframe

```text
================================================================================
                        OMEGAPULSAR (0.8.0) STACK MAP
================================================================================

  [ 100% PURE OMEGA — ALL 5 STATIC ELFS (ZERO SHARED LIBS, ZERO LIBC, ZERO LD) ]
  +----------------------+    +-----------------------+    +------------------+
  | ./omegapulsar        |    | ./omegapulsar-ui      |    | ./bin/spv2mp4    |
  | CLI / --agent /      |    | Native Wayland wl_shm |    | Pure-OM H.264 +  |
  | --pipe / --pull      |    | TTF / PNG / QOI / WAV |    | FLAC + MP4 mux   |
  +----------+-----------+    +-----------+-----------+    +--------+---------+
             |                            |                         |
             | stdin/stdout TSV           | Wayland & Pulse/PW      | direct
             | pipe (syscalls)            | UNIX sockets (syscalls) | syscalls
             v                            |                         |
  +---------------------------------------+-------------------------+---------+
  |  +----------------------------------+  +--------------------------------+ |
  |  | ./bin/omega-flux3-worker         |  | ./bin/omega-ltx25-worker       | |
  |  |  - FLUX.3 Klein (Q8_0)           |  |  - LTX-2.5 22B Distilled (Q6_K)| |
  |  |  - Qwen3-VL-4B (Q8_0)            |  |  - Gemma-4 12B (Q8_0)          | |
  |  |  - FLUX.2 VAE                    |  |  - LTX 3D Video & Audio VAEs   | |
  |  |  [VISUALLY_VERIFIED · STATIC]    |  |  [VISUALLY_VERIFIED · STATIC]  | |
  |  +----------------+-----------------+  +---------------+----------------+ |
  |                   |                                    |                  |
  |                   +------------------+-----------------+                  |
  |                                      v                                    |
  |  Shared Pure-Omega Direct-to-Silicon Core (src/gpu/):                     |
  |   - Loaders & Tokenizers: gguf.om, st_read.om, qwen_bpe.om, gguf_tok.om   |
  |   - SPIR-V 1.3 Emitters:  spv_asm, spv_diff_a/b, spv_gguf, spv_dit,       |
  |                           spv_conv3d (all compute shaders emitted in .om) |
  |   - Direct SM_89 Backend: vk_rt.om                                        |
  |       * Pure-OM SPIR-V 1.3 -> Ada Lovelace SM_89 128-bit SASS compiler    |
  |         (critical-path DAG list sched, live-range + buddy-quad regalloc,  |
  |          BSSY/BSYNC reconvergence, 6-bar scoreboard, SHFL.BFLY,           |
  |          LDG/LDS/STS.128, HMMA.16816.F32.BF16 + LDSM.16.{M88,MT88}.4 TC,  |
  |          Tiled FlashAttention-2, dynamic sm_cfg=9/17/26 SMEM carveout)    |
  |       * Direct NVRM / UVM ioctls, AMPERE_CHANNEL_GPFIFO_A (0xc56f),       |
  |         ADA_COMPUTE_A (0xc9c0) QMDv3.00 hardware chaining + RELEASE0,     |
  |         AMPERE_DMA_COPY_B (0xc7b5) async PCIe DMA, VOLTA_USERMODE_A       |
  +-------------------------------------+-------------------------------------+
                                        |
========= ZERO NON-OMEGA USER SPACE ====|======================================
                                        | Direct Linux ioctl() + mmap() syscalls
                                        v
  [ LINUX KERNEL SPACE (NON-OMEGA) ]
  +---------------------------------------------------------------------------+
  |  Device Nodes: /dev/nvidiactl  /dev/nvidia0  /dev/nvidia-uvm              |
  |  Kernel Mods:  nvidia.ko  nvidia-uvm.ko  nvidia-modeset.ko  nvidia-drm.ko |
  +-------------------------------------+-------------------------------------+
                                        | PCIe / GSP RPC
                                        v
  [ HARDWARE ]
  +---------------------------------------------------------------------------+
  |  NVIDIA GeForce RTX 4090 (Ada Lovelace SM_89, 24 GiB VRAM + GSP firmware) |
  +---------------------------------------------------------------------------+
```

## Summary: What Is Omega vs Non-Omega

| Layer | 100% Pure Omega? | Notes |
|---|---|---|
| CLI, Wayland/DRM UI, WAV/ALSA audio, `.mp4`/H.264/AAC-LC/FLAC/PNG/SVG/SPV1 codecs (`bin/om-media`, `src/img/01..14_*.om`) | **Yes (100%)** | Static ELFs, direct Linux syscalls & UNIX sockets, 0 shared libs, 0 FFmpeg, 0 ImageMagick, 0 librsvg |
| Model loaders, tokenizers, DiT/LLM/VAE logic, SPIR-V kernels | **Yes (100%)** | All `.om` compiled by `omc` |
| SPIR-V 1.3 → `SM_89` 128-bit SASS compiler (`vk_rt.om`) | **Yes (100%)** | Compiles all ~35 SPIR-V 1.3 kernels directly to RTX 4090 `SM_89` SASS in `~4 ms` (critical-path list scheduling, live-range/buddy-quad regalloc, `BSSY`/`BSYNC`, 6-bar scoreboards, `SHFL.BFLY`, `LDG/LDS/STS.128`, direct `HMMA.16816.F32.BF16` + `LDSM.16.{M88,MT88}.4` Tensor Cores, Tiled FlashAttention-2) |
| NVRM / UVM / GPFIFO / QMDv3.00 / DMA GPU runtime (`vk_rt.om`) | **Yes (100%)** | Static ELFs talking directly to `/dev/nvidiactl`, `/dev/nvidia0`, `/dev/nvidia-uvm` — zero `libvulkan.so.1`, zero `libGLX_nvidia.so.0`, zero `libnvidia-glcore.so`, zero `libc`, zero `ld-linux` |
| OS kernel, NVIDIA `.ko` drivers, GSP firmware | **No** | Standard Linux + NVIDIA kernel space |
