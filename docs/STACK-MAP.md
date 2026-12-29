# OmegaPulsar Stack Map (App → User Space → Kernel Space)

Verified on `omega-pulsar` (`0.7.0`) via `file` and `readelf -d`.

## Architecture Diagram (Mermaid)

```mermaid
flowchart TD
    subgraph OM_STATIC["100% Pure Omega — Static ELF (0 Shared Libs, 0 libc)"]
        CLI["./omegapulsar<br/>CLI / --agent / --pipe / --pull"]
        UI["./omegapulsar-ui<br/>Native Wayland wl_shm, TTF, PNG/QOI"]
        MP4["./bin/spv2mp4<br/>Pure-OM H.264 + FLAC + MP4 mux"]
    end

    subgraph OM_WORKERS["100% Pure Omega Code — Dynamic ELF (0 libvulkan.so.1; 2 ICD symbols from libGLX_nvidia.so.0)"]
        F3["bin/omega-flux3-worker<br/>FLUX.3 Klein + Qwen3-VL-4B (Q8_0) + FLUX.2 VAE"]
        LTX["bin/omega-ltx25-worker<br/>LTX-2.5 22B Distilled (Q6_K) + Gemma-4 + LTX VAEs"]
        CORE["Shared Pure-Omega Core<br/>gguf.om · st_read.om · qwen_bpe.om · gguf_tok.om<br/>SPIR-V 1.3 Emitters: spv_asm, spv_diff_a/b, spv_gguf, spv_dit, spv_conv3d<br/>Pure-Omega Vulkan ICD Loader: vk_slot.om + vk_link.om + vk_rt.om"]
        F3 --> CORE
        LTX --> CORE
    end

    subgraph NON_OM_USER["Non-Omega User Space (NVIDIA Vendor ICD Only)"]
        NVICD["libGLX_nvidia.so.0 / libnvidia-glcore.so<br/>Compiles Pure-OM SPIR-V 1.3 → RTX 4090 SM_89 SASS<br/>Packs NVRM / UVM / GPFIFO / QMD packets"]
    end

    subgraph KERNEL["Linux Kernel Space (Non-Omega)"]
        DEV["/dev/nvidiactl · /dev/nvidia0 · /dev/nvidia-uvm · /dev/dri/renderD128<br/>nvidia.ko · nvidia-uvm.ko · nvidia-modeset.ko · nvidia-drm.ko"]
    end

    subgraph HW["Hardware"]
        GPU["NVIDIA GeForce RTX 4090 (Ada Lovelace SM_89, 24 GiB VRAM + GSP)"]
    end

    CLI -->|"stdin/stdout TSV pipe (syscalls)"| F3
    CLI -->|"stdin/stdout TSV pipe (syscalls)"| LTX
    UI -->|"Wayland & PipeWire/Pulse UNIX sockets (syscalls)"| DEV
    MP4 -->|"direct file syscalls"| DEV
    CORE -->|"INTERP: ld-linux · NEEDED: libGLX_nvidia.so.0 (2 ICD syms)"| NVICD
    NVICD -->|"Linux ioctl() + mmap() syscalls"| DEV
    DEV -->|"PCIe / GSP RPC"| GPU
```

## ASCII Wireframe

```text
================================================================================
                        OMEGAPULSAR (0.7.0) STACK MAP
================================================================================

  [ 100% PURE OMEGA — STATIC ELF (ZERO SHARED LIBS, ZERO LIBC, ZERO EXTERNAL BINS) ]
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
  | [ 100% PURE OMEGA CODE — DYNAMIC ELF: ZERO libvulkan.so.1 ]               |
  |                                                                           |
  |  +----------------------------------+  +--------------------------------+ |
  |  | omega-flux3-worker               |  | omega-ltx25-worker             | |
  |  |  - FLUX.3 Klein (Q8_0)           |  |  - LTX-2.5 22B Distilled (Q6_K)| |
  |  |  - Qwen3-VL-4B (Q8_0)            |  |  - Gemma-4 12B (Q8_0)          | |
  |  |  - FLUX.2 VAE                    |  |  - LTX 3D Video & Audio VAEs   | |
  |  |  [VISUALLY_VERIFIED]             |  |  [VISUALLY_VERIFIED]           | |
  |  +----------------+-----------------+  +---------------+----------------+ |
  |                   |                                    |                  |
  |                   +------------------+-----------------+                  |
  |                                      v                                    |
  |  Shared Pure-Omega Core:                                                  |
  |   - Loaders & Tokenizers: gguf.om, st_read.om, qwen_bpe.om, gguf_tok.om   |
  |   - SPIR-V 1.3 Emitters:  spv_asm, spv_diff_a/b, spv_gguf, spv_dit,       |
  |                           spv_conv3d (all compute shaders emitted in .om) |
  |   - Pure-OM ICD Loader:   vk_slot.om + vk_link.om + vk_rt.om              |
  |                           (bypasses libvulkan.so.1; 2 ICD symbols only)   |
  +-------------------------------------+-------------------------------------+
                                        |
========= OMEGA / NON-OMEGA BOUNDARY ===|======================================
                                        | INTERP: /lib64/ld-linux-x86-64.so.2
                                        | NEEDED: libGLX_nvidia.so.0 (2 syms)
                                        v
  [ NON-OMEGA USER SPACE (NVIDIA VENDOR ICD ONLY) ]
  +---------------------------------------------------------------------------+
  |  libGLX_nvidia.so.0 / libnvidia-glcore.so  (pulls in libc, libpthread)    |
  |   - Compiles our Pure-OM SPIR-V 1.3 -> RTX 4090 SM_89 SASS machine code   |
  |   - Packs NVRM / UVM / GPFIFO / QMD GPU command buffers                   |
  +-------------------------------------+-------------------------------------+
                                        |
========= USER SPACE / KERNEL SPACE ====|======================================
                                        | Linux ioctl() + mmap() syscalls
                                        v
  [ LINUX KERNEL SPACE (NON-OMEGA) ]
  +---------------------------------------------------------------------------+
  |  Device Nodes: /dev/nvidiactl  /dev/nvidia0  /dev/nvidia-uvm              |
  |                /dev/dri/renderD128                                        |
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
| CLI, Wayland UI, WAV audio, `.mp4`/H.264/FLAC/PNG codecs | **Yes (100%)** | Static ELFs, direct Linux syscalls & UNIX sockets, 0 shared libs, 0 external binaries |
| Model loaders, tokenizers, DiT/LLM/VAE logic, SPIR-V kernels | **Yes (100%)** | All `.om` compiled by `omc` |
| Vulkan ICD Loader (`vk_link.om` + `vk_rt.om`) | **Yes (100%)** | Bypasses `libvulkan.so.1` completely; imports only 2 ICD bootstrap symbols from `libGLX_nvidia.so.0` and resolves all 42 Vulkan 1.1 function pointers into GOT slots |
| SPIR-V → `SM_89` SASS compiler & NVRM `ioctl` submission | **No** | Handled by `libGLX_nvidia.so.0` / `libnvidia-glcore.so` (Note: `omc-2.0.3`'s direct NVRM/SASS backend targets `sm_121` Blackwell GB10 ABI `580.173.02`, not Ada `sm_89` ABI `620.85.02`) |
| OS kernel, NVIDIA `.ko` drivers, GSP firmware | **No** | Standard Linux + NVIDIA kernel space |
