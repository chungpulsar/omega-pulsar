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

    subgraph OM_WORKERS["100% Pure Omega Code — Dynamic ELF (Only 1 Link: libvulkan.so.1)"]
        F3["bin/omega-flux3-worker<br/>FLUX.3 Klein + Qwen3-VL-4B + FLUX.2 VAE"]
        MOSS["bin/omega-moss-worker<br/>MOSS-Image-SFT + Qwen3.5-9B + FLUX.2 VAE"]
        LTX["bin/omega-ltx25-worker<br/>LTX-2.5 22B Distilled + Gemma-4 + LTX VAEs"]
        CORE["Shared Pure-Omega Core<br/>gguf.om · st_read.om · qwen_bpe.om · moss_tok.om<br/>SPIR-V 1.3 Emitters: spv_asm, spv_diff_a/b, spv_gguf, spv_dit, spv_conv3d<br/>ELF Linker Boundary: vk_slot.om + vk_link.om + vk_rt.om"]
        F3 --> CORE
        MOSS --> CORE
        LTX --> CORE
    end

    subgraph NON_OM_USER["Non-Omega User Space (System + NVIDIA Driver)"]
        AUD["/usr/bin/pw-play or /usr/bin/aplay<br/>(spawned by UI audio playback)"]
        VKL["libvulkan.so.1<br/>(Khronos Vulkan ICD Loader via ld-linux-x86-64.so.2)"]
        NVICD["libGLX_nvidia.so / libnvidia-glcore.so<br/>Compiles Pure-OM SPIR-V 1.3 → RTX 4090 SM_89 SASS<br/>Packs NVRM / UVM / GPFIFO / QMD packets"]
        VKL --> NVICD
    end

    subgraph KERNEL["Linux Kernel Space (Non-Omega)"]
        DEV["/dev/nvidiactl · /dev/nvidia0 · /dev/nvidia-uvm · /dev/dri/renderD128<br/>nvidia.ko · nvidia-uvm.ko · nvidia-modeset.ko · nvidia-drm.ko"]
    end

    subgraph HW["Hardware"]
        GPU["NVIDIA GeForce RTX 4090 (Ada Lovelace SM_89, 24 GiB VRAM + GSP)"]
    end

    CLI -->|"stdin/stdout TSV pipe (syscalls)"| F3
    CLI -->|"stdin/stdout TSV pipe (syscalls)"| MOSS
    CLI -->|"stdin/stdout TSV pipe (syscalls)"| LTX
    UI -->|"Wayland UNIX socket (syscalls)"| DEV
    UI -->|"execve() (non-OM)"| AUD
    MP4 -->|"direct file syscalls"| DEV
    CORE -->|"INTERP: ld-linux · NEEDED: libvulkan.so.1"| VKL
    NVICD -->|"Linux ioctl() + mmap() syscalls"| DEV
    DEV -->|"PCIe / GSP RPC"| GPU
```

## ASCII Wireframe

```text
================================================================================
                        OMEGAPULSAR (0.7.0) STACK MAP
================================================================================

  [ 100% PURE OMEGA — STATIC ELF (ZERO SHARED LIBS, ZERO LIBC) ]
  +----------------------+    +-----------------------+    +------------------+
  | ./omegapulsar        |    | ./omegapulsar-ui      |    | ./bin/spv2mp4    |
  | CLI / --agent /      |    | Native Wayland wl_shm |    | Pure-OM H.264 +  |
  | --pipe / --pull      |    | TTF / PNG / QOI / UI  |    | FLAC + MP4 mux   |
  +----------+-----------+    +-----+-----------+-----+    +--------+---------+
             |                      |           |                   |
             | stdin/stdout TSV     | Wayland   | execve()          | direct
             | pipe (syscalls)      | UNIX sock | [NON-OM]          | syscalls
             |                      |           v                   |
             |                      |    /usr/bin/pw-play           |
             |                      |    or /usr/bin/aplay          |
             v                      |                               |
  +---------------------------------+-------------------------------+---------+
  | [ 100% PURE OMEGA CODE — DYNAMIC ELF: ONLY 1 LINK (libvulkan.so.1) ]      |
  |                                                                           |
  |  +------------------------+  +------------------------+  +--------------+ |
  |  | omega-flux3-worker     |  | omega-moss-worker      |  | omega-ltx25  | |
  |  |  - FLUX.3 Klein (Q8_0) |  |  - MOSS-Image-SFT(Q4_K)|  |  - LTX-2.5   | |
  |  |  - Qwen3-VL-4B (Q4_K)  |  |  - Qwen3.5-9B (Q4_K_M) |  |    22B Dist. | |
  |  |  - FLUX.2 VAE          |  |  - FLUX.2 VAE          |  |  - Gemma-4   | |
  |  |  [VISUALLY_VERIFIED]   |  |  [VISUALLY_VERIFIED]   |  |  - LTX VAEs  | |
  |  +-----------+------------+  +-----------+------------+  +------+-------+ |
  |              |                           |                      |         |
  |              +-------------+-------------+----------------------+         |
  |                            v                                              |
  |  Shared Pure-Omega Core:                                                  |
  |   - Loaders & Tokenizers: gguf.om, st_read.om, qwen_bpe.om, moss_tok.om   |
  |   - SPIR-V 1.3 Emitters:  spv_asm, spv_diff_a/b, spv_gguf, spv_dit,       |
  |                           spv_conv3d (all compute shaders emitted in .om) |
  |   - ELF Linker Boundary:  vk_slot.om + vk_link.om + vk_rt.om              |
  +-------------------------------------+-------------------------------------+
                                        |
========= OMEGA / NON-OMEGA BOUNDARY ===|======================================
                                        | INTERP: /lib64/ld-linux-x86-64.so.2
                                        | NEEDED: libvulkan.so.1
                                        v
  [ NON-OMEGA USER SPACE (SYSTEM + NVIDIA DRIVER) ]
  +---------------------------------------------------------------------------+
  |  libvulkan.so.1 (Khronos Vulkan ICD Loader)                               |
  |        |                                                                  |
  |        v                                                                  |
  |  libGLX_nvidia.so / libnvidia-glcore.so  (pulls in libc, libpthread, ...) |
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
| CLI, Wayland UI, `.mp4`/H.264/FLAC/PNG codecs | **Yes (100%)** | Static ELFs, direct Linux syscalls, 0 shared libs |
| Model loaders, tokenizers, DiT/LLM/VAE logic, SPIR-V kernels | **Yes (100%)** | All `.om` compiled by `omc 2.1.0` |
| UI audio playback (`pw-play` / `aplay`) | **No** | External binary spawned by `src/ui/08_canvas_gallery.om` |
| SPIR-V → `SM_89` SASS compiler & NVRM `ioctl` submission | **No** | Handled by `libvulkan.so.1` → NVIDIA Vulkan ICD |
| OS kernel, NVIDIA `.ko` drivers, GSP firmware | **No** | Standard Linux + NVIDIA kernel space |
