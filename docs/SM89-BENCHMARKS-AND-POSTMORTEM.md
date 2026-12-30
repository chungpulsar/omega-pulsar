# From Clean Userspace to Direct-to-Silicon `SM_89` in 100% Pure Omega

### Engineering Postmortem, 2×2 Ablation Study, Roofline Analysis & Verified Benchmarks

> [!NOTE]
> **Scope:** Complete chronological engineering record from clean working userspace baseline (`8541b09`) → zero `libvulkan.so.1` & audio daemons (`eafab26`) → zero userspace direct-to-silicon Ada `sm_89` static ELFs (`105686a` / `7174a55`, `0.8.0`) → tuned `SM_89` SASS compiler & zero-bank-conflict GEMM (`d1b7aaf`).
>
> **Hardware Contract:** Single qualified target — Linux x86-64 on one `NVIDIA GeForce RTX 4090` (`24564 MiB` GDDR6X, Ada Lovelace `sm_89`). All other GPUs and architectures remain explicitly `NOT_RUN`.

---

## 1. Executive Summary

Starting from a clean two-model studio (`flux3-klein` `Q8_0` + `ltx25-22b` `Q6_K`) linked against standard Linux userspace libraries (`libvulkan.so.1`, NVIDIA Vulkan ICD `libGLX_nvidia.so`/`libnvidia-glcore.so`, transitive `libc`/`libm`/`libpthread`/`libX11`/`libxcb`/`ld-linux-x86-64.so.2`, and external audio binaries `pw-play`/`aplay`), we eliminated **100% of userspace dependencies** across all 5 shipping binaries (`146 KiB – 767 KiB` statically linked Pure-Omega ELFs) and wrote a direct-to-silicon Ada Lovelace (`sm_89`) NVRM/UVM/GPFIFO/QMDv3.00 runtime plus an optimizing SPIR-V 1.3 → 128-bit `SM_89` SASS compiler entirely in Pure Omega `2.1.0` ([src/gpu/vk_rt.om](../src/gpu/vk_rt.om), `3,649` LOC).

### Headline Verified Results (RTX 4090, `d1b7aaf`)

| Metric | Stage 1: NVIDIA Vulkan ICD (`eafab26`, unpadded) | Stage 2: Untuned Static `sm_89` (`0.8.0`, unpadded) | Stage 2b: Untuned Static `sm_89` + Padded Strides | **Stage 3: Tuned Static `sm_89` (`d1b7aaf`)** |
|---|---:|---:|---:|---:|
| **`flux3-klein` `512×512` 4-step (cold)** | `18,426 ms` (`18.43s`) | `27,333 ms` (`27.33s`) | `17,416 ms` (`17.42s`) | **`10,859 ms` (`10.86s`)** |
| **`flux3-klein` `512×512` 4-step (warm VRAM, `n=3`)** | — | `22.61s` *(Phase 1)* | — | **`6.839s ± 0.044s`** (`CV = 0.64%`) |
| **`flux3-klein` DiT steady-state step time** | `~3.40s/step` | `5.60s/step` | `3.19s/step` | **`1.543s ± 0.010s/step`** |
| **`ltx25-22b` I2V `512×512` 9f 8-step (cold)** | `155,875 ms` (`155.88s`) | `172,188 ms` (`172.19s`) | — | **`92,718 ms` (`92.72s`)** |
| **Pixel parity vs NVIDIA ICD (`0405.png`)** | Reference | `PSNR 59.79 dB` (`MAE 0.0673`) | — | **`PSNR 59.99 dB`** (`MAE 0.0645`, `max 4/255`) |
| **GPU Power Draw (DiT compute)** | — | `~182 W` (`P0 2745 MHz`) | — | **`340.9 – 344.6 W`** (`P0 2715–2730 MHz`) |
| **Userspace `.so` / dynamic linker across 5 bins** | 2 workers dynamic (`libGLX_nvidia` + transitive C/X11) | **0** (`5/5` static ELFs) | **0** (`5/5` static ELFs) | **0** (`5/5` static ELFs) |

> [!IMPORTANT]
> **Fair Attribution Note:** The combined `1.70×` end-to-end speedup over the Stage 1 NVIDIA Vulkan ICD baseline (`18.43s → 10.86s`) and `1.68×` on `ltx25-22b` (`155.88s → 92.72s`) reflects **both** our Pure-Omega `SM_89` compiler optimizations **and** eliminating 16-way shared-memory bank conflicts (`+1` row stride padding) in our SPIR-V shaders. The 2×2 factorial ablation in **Section 7.1** isolates each factor cleanly: on **identical padded shaders**, our `SM_89` compiler optimizations alone deliver **`2.06×` faster DiT steps (`3.19s → 1.54s/step`)**, **`1.60×` faster cold end-to-end (`17.42s → 10.86s`)**, **`2.36×` faster `Q8_0` (`151 ms → 64 ms`)**, and **`2.82×` faster `AttnHd128` (`1411 ms → 500 ms`)**.

---

## 2. Environment, Hardware & Model Inventory

| Component | Specification |
|---|---|
| **OS / Kernel** | Linux x86-64 (`7.3`, `SMP PREEMPT_DYNAMIC`) |
| **CPU / Host RAM** | 24-thread x86-64 desktop CPU (`PL1 125 W / PL2 156 W`) · `64 GiB` DDR5 RAM |
| **GPU** | `NVIDIA GeForce RTX 4090` (`24 GiB` GDDR6X, `450.00 W` stock TDP, 128 SMs, 82.6 TFLOPs FP32 peak) |
| **Kernel GPU Driver** | NVIDIA Open Kernel Module `620.85.02` (`/dev/nvidiactl`, `/dev/nvidia0`, `/dev/nvidia-uvm`) |
| **Compiler** | Pure Omega `omc` `2.1.0` (`--target x86linux`, static ELF output, zero libc) |
| **FLUX.3 Klein Weights** | `models/diffusion/flux3-image-klein-Q8_0.gguf` (`5.8 GiB`) · `models/llm/Qwen3VL-4B-Instruct-Q8_0.gguf` (`4.0 GiB`) · `models/vae/flux2-vae.safetensors` (`321 MiB`) |
| **LTX-2.5 22B Weights** | `models/ltx2.5/ltx-2.5-22b-distilled-Q6_K.gguf` (`17 GiB`) · `models/ltx2.5/gemma4-12b-with-proj-ltx-2.5-Q8_0.gguf` (`15 GiB`) · `models/ltx2.5/ltx-2.5-video-vae-conv-bf16.safetensors` (`1.4 GiB`) · `models/ltx2.5/ltx-2.5-audio-vae-bf16.safetensors` (`348 MiB`) |

### Exact Reproduction Commands (at `d1b7aaf`)

```bash
# 1. Build all 5 static Pure-Omega binaries & verify release gate + parity tests
./build all && ./build gpu-workers && ./build release-gate && ./build test

# 2. Verify zero userspace shared libraries across all 5 binaries
for b in omegapulsar omegapulsar-ui bin/spv2mp4 bin/omega-flux3-worker bin/omega-ltx25-worker; do ldd "$b"; done

# 3. Cold FLUX.3 Klein 512x512 4-step benchmark
./omegapulsar --model flux3-klein --size 512x512 --steps 4 --seed 42 \
  "a glowing crystal prism on dark obsidian, studio lighting"

# 4. Cold LTX-2.5 22B 512x512 9-frame I2V 8-step benchmark + MP4 verification
./omegapulsar --model ltx25-22b --init out/0409.png --size 512x512 --frames 9 --steps 8 --seed 42 \
  "slow cinematic orbit around a glowing crystal prism on dark obsidian, subtle light refractions, studio lighting"
./bin/spv2mp4 out/0415.spv out/0415.mp4 && ./bin/spv2mp4 --verify out/0415.mp4
```

---

## 3. Chronological Userspace Elimination Ladder (Stage 0 → Stage 3)

```mermaid
flowchart LR
    S0["Stage 0: Clean Userspace<br/>(8541b09)<br/>pw-play/aplay + libvulkan.so.1 +<br/>NVIDIA ICD + transitive C/X11"]
    S1["Stage 1: Zero Loader &amp; Audio<br/>(eafab26)<br/>Pure-Omega ALSA/Pulse WAV +<br/>Direct 2-sym ICD loader"]
    S2["Stage 2: Zero Userspace<br/>(105686a / 7174a55 · 0.8.0)<br/>Pure-Omega NVRM/UVM/QMDv3 +<br/>SPIR-V 1.3 -&gt; SM_89 SASS<br/>5/5 Static ELFs"]
    S3["Stage 3: Tuned SM_89<br/>(d1b7aaf)<br/>6-Bar Scoreboard + List Sched +<br/>4x Unroll + 0 Bank Conflicts"]

    S0 --> S1 --> S2 --> S3
```

### Per-Binary Dependency Audit Across Stages

| Binary | Stage 0 (`8541b09`) | Stage 1 (`eafab26`) | Stage 2 (`105686a` / `0.8.0`) & Stage 3 (`d1b7aaf`) | Final Size |
|---|---|---|---|---:|
| **`omegapulsar`** (CLI) | Static ELF (0 libs) | Static ELF (0 libs) | **Static ELF (`not a dynamic executable`)** | `154 KiB` |
| **`omegapulsar-ui`** (Wayland Studio) | Static ELF + `execve("/usr/bin/pw-play")` / `aplay` | **Static ELF** — Pure-Omega ALSA `/dev/snd/pcmC*D*p` ioctl + PipeWire/Pulse UNIX socket WAV player ([src/ui/08_canvas_gallery.om](../src/ui/08_canvas_gallery.om)) | **Static ELF (`not a dynamic executable`, 0 external bins)** | `645 KiB` |
| **`bin/spv2mp4`** (H.264/FLAC/MP4) | Static ELF (0 libs) | Static ELF (0 libs) | **Static ELF (`not a dynamic executable`)** | `146 KiB` |
| **`bin/omega-flux3-worker`** | Dynamic ELF (`ld-linux`, `libvulkan.so.1` → `libGLX_nvidia.so` → `libnvidia-glcore`, `libc`, `libm`, `libpthread`, `libX11`, `libxcb`) | Dynamic ELF (`ld-linux`, 2 ICD syms from `libGLX_nvidia.so.0` + transitive C/X11; **0 `libvulkan.so.1`**) | **Static ELF (`not a dynamic executable`)** — direct `/dev/nvidia*` ioctls + Pure-Omega `SM_89` SASS compiler | `767 KiB` |
| **`bin/omega-ltx25-worker`** | Dynamic ELF (same as above) | Dynamic ELF (same as above; **0 `libvulkan.so.1`**) | **Static ELF (`not a dynamic executable`)** — direct `/dev/nvidia*` ioctls + Pure-Omega `SM_89` SASS compiler | `752 KiB` |

> [!NOTE]
> **Why `libc`, `libm`, `libpthread`, `libX11`, `libxcb`, and `/lib64/ld-linux-x86-64.so.2` disappeared in one stroke at Stage 2:** `omegapulsar`, `omegapulsar-ui` (native Pure-Omega Wayland `wl_shm` + UNIX socket client), and `bin/spv2mp4` were **already** static zero-libc ELFs. Standard C/X11 libraries and the dynamic linker only entered the process tree transitively through `libGLX_nvidia.so.0` on the two GPU workers. Replacing the NVIDIA Vulkan ICD with our Pure-Omega direct-to-silicon `sm_89` runtime in [src/gpu/vk_rt.om](../src/gpu/vk_rt.om) removed the entire dynamic-linking boundary (`PT_INTERP` + `DT_NEEDED`) from all 5 binaries simultaneously.

---

## 4. Direct-to-Silicon Ada `SM_89` Architecture ([src/gpu/vk_rt.om](../src/gpu/vk_rt.om))

```mermaid
flowchart LR
    SPV["Pure-Omega SPIR-V 1.3 Shaders<br/>(spv_gguf, spv_dit, spv_diff_a/b, spv_conv3d)"]
    P1["Pass 1: Header, Var/SMEM<br/>&amp; IR Indexing"]
    P15["Pass 1.5: Critical-Path<br/>Basic-Block List Scheduler"]
    P2["Pass 2: Liveness &amp;<br/>Jump-Target Counts"]
    P4["Pass 4: 4x Unroll + FFMA Fusion +<br/>6-Barrier Scoreboard + Delay Sched"]
    P5["Pass 5: BRA/BSSY Offset Fixup"]
    QMD["NVC9C0 QMDv3.00 Chain<br/>(DEPENDENT_QMD0 + RELEASE0)"]
    NV["Raw Linux IOCTLs<br/>/dev/nvidiactl · /dev/nvidia0 · /dev/nvidia-uvm"]
    GPU["RTX 4090 Silicon<br/>(Ada SM_89 · 128 SMs · 2730 MHz)"]

    SPV --> P1 --> P15 --> P2 --> P4 --> P5 --> QMD --> NV --> GPU
```

1. **NVRM & UVM Bootstrap (`vk_init`):** Opens `/dev/nvidiactl`, `/dev/nvidia0`, and `/dev/nvidia-uvm` directly; allocates root client, device, subdevice, UVM VA space, `USERD` doorbell BAR, channel group, and GPFIFO; initializes compute subchannel 1 (`ADA_COMPUTE_A = 0xC9C0`) and copy subchannel 4 (`AMPERE_DMA_COPY_B = 0xC7B5`).
2. **VRAM & Staging Memory (`ada_alloc_mem`):** Allocates GDDR6X VRAM arenas (`WORK`, `WT`, `LORA`) with **2 MiB huge pages** (`pg = 2097152`); maps `STAGE` as **CPU-cached coherent SYSMEM** (`NVOS32_ATTR_COHERENCY_CACHED = 0x3a000000`, `mode = 2`); keeps command, QMD, CB0, code, and semaphore rings uncached (`mode = 0`) for strict device visibility.
3. **Hardware QMDv3.00 Chaining (`vk_cmd_dispatch` / `vk_cmd_submit_wait`):** Packs 512 B CB0 and 256 B `NVC9C0_QMDV03_00` descriptors via 2 contiguous `mapwrite` calls, chains `QMD[0..N-2]` via `DEPENDENT_QMD0` (`0x13` at byte 64 with `CWD_MEMBAR_TYPE=L1_SYSMEMBAR` + `INVALIDATE_SHADER_DATA_CACHE`), and attaches `RELEASE0` (`FE_SYSMEMBAR`) 1-word semaphore signaling to `QMD[N-1]`.
4. **Pure-Omega 5-Pass SPIR-V 1.3 → 128-Bit `SM_89` SASS Compiler (`ada_compile_spv`):** Compiles every kernel (`Q8_0`, `Q4_K`, `Q6_K`, `BF16`, `AttnHd128`, `AdaLN`, `RMSNorm`, `SwiGLU`, `RoPE128`, `Conv3D`, 15 diffusion ops) directly in memory with zero external tools.

---

## 5. Engineering Postmortem — All 10 Problems Faced & Pure-Omega Solutions

### Part A — Direct-to-Silicon `sm_89` Bring-Up Challenges (Stage 2 · `105686a`)

| # | Symptom / Failure | Hardware Root Cause (`sm_89`) | Pure-Omega Fix |
|---|---|---|---|
| **1** | Non-deterministic `Q8_0` mismatches in `vk_gguf_test` | `LDS` set a write barrier (`wr=0`) for its destination but no read barrier (`rd`) for its address reg `R0`. The next `SHF.L R0` overwrote `R0` while `LDS` stalled on SMEM banks. | Tracked read barriers (`rd_bar`) for source GPRs on every decoupled op (`LDS`, `LDG`, `STS`, `STG`, `MUFU`, `I2F`, `F2I`, `F2F`) so writers stall until source consumption completes. |
| **2** | `Q4_K` GPU hang + `Xid 13: Out Of Range Register` | Volta/Ampere/Ada reserves **2 extra GPRs** per thread for hardware PC (`hw_reserved_gprs = 2`). `round_up(scMaxReg + 1, 8)` faulted `R54` when `REGISTER_COUNT_V = 56`. | Updated `vk_create_pipeline` to `round_up(scMaxReg + 3, 8)`. |
| **3** | `vk_dit_test` `AttnHd128` failed at `step=31` | Volta+ Independent Thread Scheduling (ITS) allowed divergent `if (d < st)` warps to reach `BAR.SYNC` split across paths, racing shared-memory tree reductions. | Emitted structured `BSSY B<b>, %merge` (`0x7945`, `yld=0x2000`) on `OpSelectionMerge` (`247`) and `BSYNC B<b>` (`0x7941`) on the merge `OpLabel` (`248`). |
| **4** | `Qwen3-VL` weight upload crawled at `17 MB/s` | `STAGE` SYSMEM used uncached coherency (`0x1a000000`), penalizing every CPU write before DMA. | Switched `STAGE` (`mode = 2`) to `NVOS32_ATTR_COHERENCY_CACHED` (`0x3a000000`), lifting uploads ~300× to `~5 GB/s` (`load_ms = 712`). |
| **5** | `flux3-klein` output pure noise (`F3_W_OUT = 0.0`) | **Two bugs:** (a) unchained `SEND_PCAS_A` lacked L1/L2 serialization across dispatches; (b) `single_blocks.6` `SwiGLU` hit `exp(-g) = +Inf` (`g < -88.7`), turning `OpFDiv` Newton-Raphson (`1.0 - Inf * 0.0`) into `NaN`. | (a) Hardware `DEPENDENT_QMD0` chaining + `RELEASE0` on tail QMD; (b) guarded `OpFDiv` refinement with finite-exponent predicate `((|rb| - 0x00800000) < 0x7f000000)` + `SEL`, cleanly returning `0.0` for `±Inf`. |

---

### Part B — Fine-Tuning Puzzles & Hardware Traps (Stage 3 · `d1b7aaf`)

| # | Puzzle / Regression | Silicon Diagnostic Method | Root Cause & Pure-Omega Fix |
|---|---|---|---|
| **6** | **Phase 1 SASS tuning saved only `0.83s`** (`27.33s → 26.50s`) despite cutting ~60% of ALU stalls | Per-`PROG` cold+warm worker profiling + `nvidia-smi` + standalone `Q8_0`/`Attn` microbenchmark. | GPU was already at P0 (`2745 MHz`), drawing only **`182 W / 450 W`**; **96.2%** of warm time (`21.75s / 22.61s`) sat in 4 DiT steps (`5.43s/step`). Microbench proved `Q8_0 1024×9216×3072` (`269 ms`) and `AttnHd128` (`1407 ms`) were stalled on non-ALU walls. |
| **7** | **`AttnHd128` burned `1,408 ms` (1.41s/step)** | Inspected `emit_dit_attn_hd128` (`src/gpu/spv_dit.om`): 9 `spv_wg_barrier` calls × 1,056 KV tokens = **9,504 barriers/workgroup**. | `sc_bar` emitted 6 instructions (`MEMBAR.CTA + NOP + BAR.SYNC + NOP + MEMBAR.CTA + NOP`). Collapsing to a single `BAR.SYNC` (`0x7b1d`, `wt = sc_clear_bars`) dropped `AttnHd128` **`1408 ms → 500 ms` (`2.82×`)**, cutting `flux3-klein` from `26.51s → 22.75s`. |
| **8** | **False leads falsified directly on silicon** | 3-second A/B microbenchmarks + `journalctl -k` Xid audit. | Rejected global `0x2000` yield bit (`Xid 13`), unverified `0x780c` `ISETP.imm` (hang), QMD bit 198 (`355 ms` regression — `SM_GLOBAL_CACHING_ENABLE` is already bit `640`), and `LDG 0x000e0900` (`591 ms` vs `497 ms` — `0x001e0900` already enables L1+L2 caching). |
| **9** | **Two cross-pipe `SM_89` latency traps** | `vk_gemm_test` infinite-loop hang (3-way bisect in 3s); `vk_dit_test` RMSNorm failure at `step=12`. | On Ada `SM_89`, both `INT/MOV → ISETP` and `FP32 FFMA → INT SEL` (inside `OpFDiv`) require **5 cycles**, not 4. Keeping `lat = 5` passed all parity suites at **0 extra cycles** in our unrolled `Q8_0` loop (7 instructions separate consecutive accumulator updates). |
| **10** | **The `260 ms` wall:** 4× unrolled software-pipelined `Q8_0` loop (`672 → 360` insns) still took **exactly `260 ms`** | Set `Q8_0` inner loop trip count `32 → 0` in a 3s test: outer loop = **`93 ms`**, full kernel = **`260 ms`** → inner loop frozen at **`167 ms` (64%)** invariant to SASS! | **16-way shared-memory bank conflict:** `shB[lx * 32 + kk]` (`32 % 32 == 0`) sent all 16 lanes `lx = 0..15` to the same SMEM bank on every `LDS`. Padding row strides by `+1` float (`Q8_0`: `32→33`, `Q4_K`: `64→65`, `Q6_K`: `128→129`, `BF16`: `16→17`) collapsed the inner loop **`167 ms → 3 ms` (`55×` faster!)**, dropping `Q8_0` `322 ms → 64 ms` and `flux3-klein` `22.75s → 10.86s`. |

---

### Part C — Pure Omega (`omc 2.1.0`) Implementation Discipline

- **Zero heap allocations in compiler loops:** All pass scratch tables (`scRegRdy[256]`, `scBarWr[256]`, `scBarRd[256]`, `scBbDep[64]`, `scUrTag[512]`, `scSkipIdx[2048]`, `adaCbBuf[512]`, `adaQmdBuf[256]`) are statically allocated `global` arrays with explicit `bound N` loop ceilings.
- **Bitmask DAG scheduling (`ulong`):** Basic-block dependency graphs up to 64 instructions pack into one 64-bit `ulong` per node (`scBbDep[j]`), reducing readiness tests to `and dep not done_mask == 0`.
- **Static language rules:** Avoided reserved keywords (`rem` → `rem_d`, `own`), chained strictly binary `and`/`or`, and used `bitcast ulong` on signed negative backward branch offsets (`sub long tip long ip`) to prevent `omc` runtime trap `105`.

---

## 6. Fine-Tuning Passes (`d1b7aaf`) & Emitted SASS

| Pass | File(s) | Mechanism |
|---|---|---|
| **1. Dependency-Aware Delay Scheduler** | [src/gpu/vk_rt.om](../src/gpu/vk_rt.om) | Issues independent ops at `delay=1`; back-patches `w3[9..12]` to exact `SM_89` latencies (`5` ALU/FMA, `6` CB, `8` `IMAD.WIDE`, `13` `ISETP`) only on true RAW/WAW/predicate hazards. |
| **2. 6-Barrier Hardware Scoreboard** | [src/gpu/vk_rt.om](../src/gpu/vk_rt.om) | Rotates `bar0..3` for decoupled writes and `bar4..5` for decoupled reads, paired with disjoint rotating address registers (`R0:R1`/`R6:R7` global, `R4`/`R5`/`R0`/`R1` shared). |
| **3. Instruction Fusion & Zero-Copy** | [src/gpu/vk_rt.om](../src/gpu/vk_rt.om) | `FFMA` fusion (`OpFMul` + `OpFAdd`/`OpFSub`), direct Function-var destination folding, Function-var `OpLoad` aliasing, zero-copy `OpBitcast` ownership transfer, compare-to-branch fusion, fallthrough-only `OpLabel` drain elision. |
| **4. Critical-Path List Scheduler (`ada_sched_bb`)** | [src/gpu/vk_rt.om](../src/gpu/vk_rt.om) | Pass 1.5 per-address-space DAG scheduler: hoists `LDG` (`lat=200`), `MUFU`/`FDiv` (`lat=30`), `I2F`/`F2F` (`lat=20`); sinks `STS`/`STG` (`lat=1`); preserves `FFMA`/direct-store adjacency via affinity bonus. |
| **5. 4× Unrolled Software-Pipelined Dot Loops** | [src/gpu/vk_rt.om](../src/gpu/vk_rt.om) | Recognizes canonical `N % 4 == 0` shared-memory dot loops (`Q8_0`, `Q4_K`, `Q6_K`); hoists `SHF.L` pre-loop; double-buffers `LDS` (`+0/+4/+8/+12`) overlapped with `FFMA`s; interleaves `k += 4`, `ISETP`, `ar += 16` into bottom-tested `@P0 BRA` (`regs=64`, zero occupancy loss). |
| **6. Streamlined `BAR.SYNC` + Contiguous `mapwrite`** | [src/gpu/vk_rt.om](../src/gpu/vk_rt.om) | Single `BAR.SYNC` (`0x7b1d`, `wt = sc_clear_bars`); packs CB0 (`512 B`) and QMD (`256 B`) into 2 contiguous `mapwrite` calls instead of 192 `mapset` calls. |
| **7. Zero-Bank-Conflict Stride Padding** | [src/gpu/spv_gguf.om](../src/gpu/spv_gguf.om), [src/gpu/spv_dit.om](../src/gpu/spv_dit.om), [src/gpu/spv_diff_a.om](../src/gpu/spv_diff_a.om) | Pads shared-memory row strides to odd lengths (`33`, `65`, `129`, `17`) across `Q8_0`, `Q4_K`, `Q6_K`, and `BF16`. |

### Actual Emitted `Q8_0` Inner-Loop `SM_89` SASS (Before vs After)

**Stage 2 (`0.8.0` untuned — 1 iter = 4 FMAs, ~215 stall cyc, 16-way SMEM bank conflicts):**
```text
MOV   R_k, R_var_k          (delay=6)
MOV   R3, 32                (delay=6)
ISETP.LT P0, R_k, R3        (delay=13)
MOV   R4, 1                 (delay=6)
SEL   R_cmp, R4, RZ, P0     (delay=6)
ISETP.NE P0, R_cmp, RZ      (delay=13)
@!P0 BRA %exit              (delay=5)
; 4x sequential IADD3(6) + SHF.L R0(6, bar1 stall!) + LDS(bar0)
; 4x MOV acc(6) + FMUL(6) + FADD(6) + MOV acc(6) = 96 cycles
IADD3 R_k2, R_k, 1          (delay=6)
MOV   R_var_k, R_k2         (delay=6)
BRA   %loop                 (delay=5)
--> 32 iters/block = 672+ insns, ~6,880 cycles + 16-way SMEM bank conflicts (167 ms inner)
```

**Stage 3 (`d1b7aaf` tuned — 4 unrolled iters = 16 FMAs, ~50 cycles, 0 bank conflicts):**
```text
; Pre-loop ONCE: SHF.L R4/R5/R0/R1 = base[0..3] << 2
LDS  R50..R53, [R4/R5/R0/R1 + 0]    (delay=1, wr=bar0, rd=bar4)
LDS  R54..R57, [R4/R5/R0/R1 + 4]    (delay=1, wr=bar1, rd=bar5) ; prefetch u=1
FFMA R14..R17, R50..51, R52..53     (delay=1, wt=bar0)          ; overlaps u=1 LDS
LDS  R50..R53, [R4/R5/R0/R1 + 8]    (delay=1, wr=bar2, rd=bar4) ; prefetch u=2
FFMA R14..R17, R54..55, R56..57     (delay=1, wt=bar1)          ; overlaps u=2 LDS
LDS  R54..R57, [R4/R5/R0/R1 + 12]   (delay=1, wr=bar3, rd=bar5) ; prefetch u=3
FFMA R14..R17, R50..51, R52..53     (delay=1, wt=bar2)          ; overlaps u=3 LDS
IADD3 R19, R19, 4                   (delay=1)                   ; interleaved
MOV   R3, 32                        (delay=1)
FFMA R14..R17, R54..55, R56..57     (delay=1, wt=bar3)
ISETP.LT P0, R19, R3                (delay=1)                   ; 13-cyc pred starts
IADD3 R4/R5/R0/R1 += 16             (delay=1,1,1,9, wt=bar4|5)  ; fills pred latency
@P0 BRA %loop                       (delay=1)                   ; 1 branch / 4 iters
--> 8 iters/block = 360 insns, ~400 cycles, 0 bank conflicts (3 ms inner — 55x faster!)
```

---

## 7. Benchmark Suite, 2×2 Ablation & Quantitative Parity

### 7.1 2×2 Factorial Ablation — Pure `SM_89` Compiler vs Shared-Memory Stride Padding

#### End-to-End `flux3-klein` (`512×512`, 4 Steps, Seed 42, Cold Start)

| Compiler \ Shader Strides | **Unpadded (`32/64/128/16`)** | **Padded (`33/65/129/17`)** | **Padding Gain Alone** |
|---|---:|---:|---:|
| **`0.8.0` Untuned `SM_89` Compiler (`7174a55`)** | `27.33s` (`5.60s/step` DiT) | `17.42s` (`3.19s/step` DiT) | **`1.57×`** (`-9.91s`) |
| **`d1b7aaf` Tuned `SM_89` Compiler** | `22.75s` (`4.52s/step` DiT) | **`10.86s` (`1.54s/step` DiT)** | **`2.09×`** (`-11.89s`) |
| **Pure Compiler Gain Alone** | **`1.20×`** (`-4.58s`) | **`1.60×` E2E · `2.06×` DiT** (`-6.56s`) | **Combined: `2.52×`** (`-16.47s`) |

#### Kernel Microbenchmark 2×2 Ablation (Direct GPU Kernel Timing)

| Microbenchmark | Unpadded + `0.8.0` | Unpadded + `d1b7aaf` | Padded + `0.8.0` | **Padded + `d1b7aaf`** | Pure Compiler Gain (Padded) | Combined Gain |
|---|---:|---:|---:|---:|---:|---:|
| **`Q8_0` `1024×3072×3072`** (×20) | `322 ms` | `173 ms` | `151 ms` | **`64 ms`** (`6.04 TFLOPs`) | **`2.36×`** | **`5.03×`** |
| **`Q8_0` `1024×9216×3072`** (×10) | `266 ms` | `260 ms` | `129 ms` | **`96 ms`** (`6.04 TFLOPs`) | **`1.34×`** (inner: **`12×`**) | **`2.77×`** |
| **`AttnHd128` `1056×24×128`** (×33) | `1,408 ms` | `500 ms` | `1,411 ms` | **`500 ms`** | **`2.82×`** | **`2.82×`** |

**Key Ablation Finding:** On unpadded shaders, 16-way shared-memory bank conflicts masked the 4× unrolled software-pipelined inner loop (`266 ms → 260 ms`). Once bank conflicts were removed, the `0.8.0` compiler was still instruction-bound (`151 ms` / `17.42s` / `3.19s/step`), and our tuned `SM_89` compiler cut DiT step time in half (`3.19s → 1.54s/step`, **`2.06×`**) and `Q8_0` `1024×3072×3072` by **`2.36×`**.

---

### 7.2 Cold vs Warm-VRAM Steady-State Benchmark (`flux3-klein` `512×512`, 4 Steps, `d1b7aaf`)

Measured directly on persistent `./bin/omega-flux3-worker` (1 cold run + 3 consecutive warm runs, seeds `42..45`):

| Run | Mode | DiT Steps 1–4 (`s/step`) | Flux2 VAE Decode + PNG | **Total Wall Time** |
|---|---|---|---:|---:|
| **Run 0** (seed 42) | **Cold** (init `0.28s` + Qwen/DiT load `2.29s` + VAE load `1.54s`) | `1.552s` avg (`6.21s` total) | `0.599s` | **`10.910s`** |
| **Run 1** (seed 43) | **Warm VRAM** (`13.5 GiB` resident) | `1.594 / 1.535 / 1.549 / 1.531s` | `0.610s` | **`6.819s`** |
| **Run 2** (seed 44) | **Warm VRAM** (`13.5 GiB` resident) | `1.599 / 1.557 / 1.551 / 1.551s` | `0.631s` | **`6.889s`** |
| **Run 3** (seed 45) | **Warm VRAM** (`13.5 GiB` resident) | `1.587 / 1.535 / 1.531 / 1.549s` | `0.606s` | **`6.808s`** |
| **Warm Steady-State (`n=3`)** | **Mean ± StdDev (Min–Max)** | **`1.543s ± 0.010s/step`** *(steps 2–4)* | **`0.616s ± 0.013s`** | **`6.839s ± 0.044s`** (`CV = 0.64%`) |

- **Warm speedup (`d1b7aaf` vs Phase 1 `22.61s` warm):** **`3.31×` faster** (`22.61s → 6.84s`).
- **Flux2 VAE decode (`BF16` padded + tuned SASS):** **`1.39×` faster** (`0.859s → 0.616s`).
- **Live RTX 4090 Telemetry under `d1b7aaf` DiT Compute:** `P0 · 2715–2730 MHz core · 10501 MHz mem · 340.9–344.6 W · 93–97% GPU util · 13,495 MiB VRAM` (**`1.89×` higher silicon power utilization** vs `182 W` pre-tuning).

---

### 7.3 Full End-to-End Progression (`recipes.tsv` Millisecond Ledger)

```mermaid
xychart-beta
    title "FLUX.3 Klein 512x512 4-Step Runtime (Seconds — Lower is Better)"
    x-axis ["NVIDIA ICD", "0.8.0 Base", "0.8.0+Pad", "d1b7aaf Cold", "d1b7aaf Warm"]
    y-axis "Seconds" 0 --> 30
    bar [18.43, 27.33, 17.42, 10.86, 6.84]
```

```mermaid
xychart-beta
    title "LTX-2.5 22B I2V 512x512 9f 8-Step Cold Runtime (Seconds — Lower is Better)"
    x-axis ["NVIDIA ICD (0406)", "0.8.0 Base (0410)", "d1b7aaf Tuned (0415)"]
    y-axis "Seconds" 0 --> 180
    bar [155.88, 172.19, 92.72]
```

| Recipe Output | Model & Config | Stage / Commit | Exact Time | vs `0.8.0` | vs NVIDIA ICD |
|---|---|---|---:|---:|---:|
| `out/0405.png` | `flux3-klein` 512², 4s, seed 42 | Stage 1 · NVIDIA ICD (`eafab26`) | `18,426 ms` | `1.48×` | `1.00×` |
| `out/0409.png` | `flux3-klein` 512², 4s, seed 42 | Stage 2 · Static `sm_89` (`0.8.0`) | `27,333 ms` | `1.00×` | `0.67×` |
| `out/0411.png` | `flux3-klein` 512², 4s, seed 42 | Stage 3a · Delay + FFMA | `26,505 ms` | `1.03×` | `0.70×` |
| `out/0413.png` | `flux3-klein` 512², 4s, seed 42 | Stage 3b · `BAR.SYNC` + 6-Bar | `22,748 ms` | `1.20×` | `0.81×` |
| `out/0414.png` | `flux3-klein` 512², 4s, seed 42 | **Stage 3c · Final (`d1b7aaf`, cold)** | **`10,859 ms`** | **`2.52×`** | **`1.70×`** |
| Warm steady-state (`n=3`) | `flux3-klein` 512², 4s, seeds 43–45 | **Stage 3c · Final (`d1b7aaf`, warm)** | **`6,839 ± 44 ms`** | **`3.31×`** *(warm)* | — |
| `out/0406.spv` | `ltx25-22b` 512², 9f, 8s I2V, seed 42 | Stage 1 · NVIDIA ICD (`eafab26`) | `155,875 ms` | `1.10×` | `1.00×` |
| `out/0410.spv` | `ltx25-22b` 512², 9f, 8s I2V, seed 42 | Stage 2 · Static `sm_89` (`0.8.0`) | `172,188 ms` | `1.00×` | `0.91×` |
| `out/0415.spv` | `ltx25-22b` 512², 9f, 8s I2V, seed 42 | **Stage 3c · Final (`d1b7aaf`, cold)** | **`92,718 ms`** | **`1.86×`** | **`1.68×`** |

---

### 7.4 Quantitative Pixel & Numerical Parity Proof

Exact RGB channel comparison across all `512 × 512 × 3 = 786,432` channels (`flux3-klein`, seed `42`):

| Comparison Pair | MAE (`/255`) | RMSE (`/255`) | Max Channel Delta | Exact-Match Channels | **PSNR** |
|---|---:|---:|---:|---:|---:|
| **NVIDIA ICD (`0405.png`) vs `0.8.0` (`0409.png`)** | `0.0673` | `0.2613` | `6` | `93.31%` | `59.79 dB` |
| **NVIDIA ICD (`0405.png`) vs `d1b7aaf` (`0414.png`)** | **`0.0645`** | **`0.2552`** | **`4`** | **`93.58%`** | **`59.99 dB`** |
| **`0.8.0` (`0409.png`) vs `d1b7aaf` (`0414.png`)** | `0.0660` | `0.2584` | `6` | `93.44%` | `59.88 dB` |

> [!TIP]
> **`d1b7aaf` matches NVIDIA's proprietary Vulkan ICD *closer* than `0.8.0` did** (`59.99 dB` / `max_diff 4` vs `59.79 dB` / `max_diff 6`), because `d1b7aaf` fuses `OpFMul + OpFAdd` into single-rounding `FFMA` just like NVIDIA's own compiler, whereas `0.8.0` emitted separate double-rounding `FMUL + FADD`.

---

### 7.5 Release Gates, Parity & Zero-Xid Verification Matrix (`d1b7aaf`)

| Gate / Suite | Result | Details |
|---|---|---|
| `./build release-gate` | **`PASS`** | `17/17` checks + `16/16` shadow-copy mutants |
| `./build test` | **`PASS`** | `PURE_OMEGA_VK_GEMM` **`max_err_u32_ulp=0`**, `PURE_OMEGA_VK_GGUF` (`Q8_0`+`Q4_K` 5/5), `OS_CROSS_COMPILE_TEST` (`3/3`), `UI_OFFSCREEN_TEST`, `CLI_CONTRACT_TEST`, `WORKER_IPC_TEST` (`8/8`), `PIXEL_VERIFY_TEST` (`6/6`), `WEIGHT_SHA_TEST` (`4/4`) |
| `vk_dit_test` (live `ltx-2.5-22b-distilled-Q6_K.gguf`) | **`PASS`** | `RMSNorm`, `SwiGLU`, `RoPE128` (modes 0 & 1), `AttnHd128-GQA`, and `Q6_K` GEMM verified `< 0.0002` / `< 0.005` vs CPU |
| `vk_conv3d_test` | **`PASS`** | LTX causal-clamp + Wan causal-zero bit-exact on GPU |
| `./bin/spv2mp4 --verify out/0415.mp4` | **`VERIFY PASS`** | Audio + 9-frame H.264/SPV1 container verified + frames visually inspected |
| `journalctl -k` NVRM Xid audit | **`ZERO XID`** | Zero GPU exceptions across all final parity runs and live benchmarks |
| Static ELF check (`ldd`) | **`5/5` static** | Every binary prints `not a dynamic executable` |

---

### 7.6 Power Efficiency, Energy-per-Image & Hardware Safety Verification

Eliminating shared-memory bank conflicts and pipeline stalls increased instantaneous active GPU power draw during DiT compute from **`~182 W` → `340.9–344.6 W`**. Rather than stressing the GPU harder, this reflects healthy compute utilization (`76%` of the stock `450 W` TDP) and **reduces total energy and heat dissipated per render by ~43%**:

| Metric (`flux3-klein` 512×512, 4 Steps, Warm VRAM) | Pre-Tuning (Bank-Conflict Stalled) | **`d1b7aaf` Tuned `SM_89`** | Delta |
|---|---:|---:|---|
| **Active GPU Power Draw** | `~182 W` (`40%` TDP) | **`340.9 – 344.6 W`** (`76%` TDP) | `+89%` core utilization (`105 W` below `450 W` stock cap) |
| **Warm Render Time** | `22.61 s` | **`6.84 s`** | **`3.31×` faster** |
| **Total GPU Energy / Image** | **`~4.11 kJ`** (`1.14 Wh`) | **`~2.35 kJ`** (`0.65 Wh`) | **`-43%` total electricity & heat per image** |
| **Hardware Throttle Counters** | — | **`0 µs`** (`SW Power Cap`, `SW/HW Thermal`, `HW Power Brake`) | Zero throttling |

> [!IMPORTANT]
> **Direct `/dev/nvidia*` submission does NOT bypass hardware safety limits.** Power capping (`450.00 W` stock ceiling), voltage regulation, fan control, thermal slowdown (`86 °C`), and thermal shutdown (`91 °C`) are all enforced in silicon by the GPU's GSP firmware and `nvidia.ko`. Pure-Omega user code cannot override these limits. For quieter sustained video renders or smaller PSUs, operators can optionally apply a lower software cap (e.g., `sudo nvidia-smi -pl 350`) with minimal impact on `d1b7aaf` throughput; an 850 W+ ATX 3.0 PSU with properly seated 12VHPWR cabling is recommended if future Tensor Core tiers push sustained draw toward the full `450 W` stock ceiling.

---

## 8. Roofline Analysis, Occupancy & Remaining Headroom

### Achieved Hardware Utilization (`d1b7aaf` on RTX 4090 `SM_89`)

| Kernel | Registers / Thread | Shared Mem / CTA | CTAs / SM (`SM_89` Occupancy) | Achieved Throughput | Primary Remaining Bottleneck |
|---|---:|---:|---|---:|---|
| **`Q8_0` GEMM** (`16×16` CTA, `32×32` tile) | `64` (`scMaxReg=57 + 3 → 64`) | `8,448 B` (`32 KiB` carveout) | `4 CTAs/SM` (`1,024` threads = **`66.7%`**) | **`6.04 TFLOPs`** (`7.3%` FP32 peak) | **97% outer-loop bound** (`93 ms / 96 ms`): `shB` loads read `col0 = wgX*32 + lx` across adjacent lanes (`nBlk * 34 B` stride → **16× uncoalesced L1/L2 sectors**). Inner loop is only `3 ms` (`3%`). |
| **`AttnHd128`** (`128×1` CTA) | `40` | `1,024 B` | `12 CTAs/SM` (`1,536` threads = **`100%`**) | `15.2 ms/layer` (`33` layers = `500 ms`) | 7-step shared-memory reduction per KV token uses `BAR.SYNC` (`9,504` barriers/CTA) instead of warp-level `SHFL.SYNC` + tiled FlashAttention-2 `K/V` blocks. |

### 8.1 Compute-Kernel Fine-Tuning Tiers (`PROPOSED` — Projected)

All numbers below are engineering projections anchored to Section 7's measured `d1b7aaf` baseline (`flux3-klein` `6.84s` warm / `10.86s` cold; `ltx25-22b` `92.72s` cold).

| Tier | Optimization | Mechanism & Bottleneck Removed | Projected RTX 4090 Speed |
|---|---|---|---|
| **Tier 1** *(Best ROI · Medium)* | Coalesced `Q8_0`/`Q6_K` `shB` loader + warp-shuffle `SHFL.SYNC` (`0x7389`) in `AttnHd128`/`AdaLN`/`RMSNorm` | Transposes cooperative `shB` loads so adjacent warp lanes fetch contiguous `uint32` words of the same weight row (`93 ms → ~20–30 ms`, `15–20 TFLOPs`) and replaces intra-warp SMEM reductions (`st = 16..1`), removing 5 of every 7 `BAR.SYNC`s in `AttnHd128` (`500 ms → ~150–200 ms`). | `flux3-klein`: **warm `~2.5–3.5s`** (cold `~6.5–7.5s`) · `ltx25-22b` 9f I2V: **`~50–60s`** |
| **Tier 2** *(High Effort · FP32)* | `4×4` Register-Blocked GEMM (`64×64` tile) + `LDG.128` / `LDS.128` 16-byte vector loads | Doubles FMA-to-LDS arithmetic intensity (`16` FMAs per `8` `LDS`) and cuts load instruction count `4×` → `~25–35 TFLOPs` FP32. | `flux3-klein`: **warm `~1.8–2.5s`** · `ltx25-22b` 9f I2V: **`~40–50s`** |
| **Tier 3** *(Hardest · Tensor Cores)* | Direct `SM_89` `HMMA.16816.F32.BF16/F16` + `LDSM` SASS emitter | Unlocks Ada's `330 TFLOPs` Tensor Core pipe (`4×` FP32 peak) directly from Pure Omega. | `flux3-klein`: **warm `~1.0–1.5s`** · `ltx25-22b` 9f I2V: **`~25–35s`** |

> [!NOTE]
> On cold `flux3-klein` runs, `~4.11s` is fixed startup/weight loading (`0.28s` init + `2.29s` Qwen/DiT load + `1.54s` VAE load), so Tiers 1–3 show up most dramatically on warm VRAM, `1024×1024` / `2048×2048` stills, higher step counts, and `ltx25-22b` video. Attacking cold load and PCIe streaming requires the system-level levers in **Section 8.2**.

---

### 8.2 System, Memory, I/O, Fusion & Compiler Levers (`PROPOSED`)

Independent of Tiers 1–3 — these attack PCIe streaming, cold load, VRAM bandwidth, VAE decode, and global register pressure, and multiply directly with kernel gains:

1. **Full-VRAM `ltx25-22b` DiT Residency + Async DMA Overlap (Biggest Non-Kernel Win for Video):**
   - [src/gpu/ltx25_worker.om](../src/gpu/ltx25_worker.om) currently caps its `WT` arena at `3.5 GiB`, re-streaming all `17 GiB` of `Q6_K` DiT weights across PCIe on every denoising step (`8 × 17 GiB ≈ 136 GiB`). On a `24 GiB` RTX 4090 (`~21.8 GiB` free VRAM), keeping the entire `17 GiB` `Q6_K` DiT resident in VRAM after Gemma-4 finishes (and warm across renders) removes per-step PCIe transfer and sync stalls without downgrading quantization.
   - Double-buffering Copy Engine (`0xC7B5`) DMA uploads against Compute Engine (`0xC9C0`) execution hides streaming latency for `Gemma-4 12B` (`15 GiB`) and any streamed blocks.
2. **Cold-Start & Upload Pipeline (Attacks `4.11s` Fixed `flux3-klein` Cold Load):**
   - Widen `DF_STAGE_SZ` in [src/gpu/vk_diff_rt.om](../src/gpu/vk_diff_rt.om) from `16 MiB` → `128–256 MiB` (cutting `~630` chunked upload round-trips for `~10.1 GiB` of weights down by `8–16×`, targeting `~4.1s → ~1.5–2.0s` cold load).
   - Add an on-disk `SM_89` SASS binary cache keyed by SPIR-V hash to skip kernel compilation (`~0.28s`) on cold CLI launches.
3. **Operator Fusion & `BF16` Intermediate Activations / KV Cache:**
   - Fuse `QKV` (`3 → 1`) and `Gate+Up` (`2 → 1`) GEMM projections to read identical input activations once instead of 2–3×.
   - Fuse elementwise chains (`RMSNorm + RoPE`, `AdaLN + Residual`, `SwiGLU`) to cut full-tensor VRAM round-trips per DiT block.
   - Store intermediate DiT activations and KV caches in `BF16` (instead of `FP32`), halving activation bandwidth and expanding max frame count / resolution (`49–121` frames, `768×512`) inside VRAM.
4. **Non-DiT Kernels & Quadratic Attention Scaling:**
   - Tiled **FlashAttention-2** (`K/V` blocks in shared memory) — critical multiplier for `1024×1024` (`4,096` tokens) and longer `ltx25-22b` videos where attention scales as `O(N²)`.
   - Optimize **Flux2 VAE decode** (`0.616s` at `512×512`, scaling `4×–16×` at `1024²`/`2048²`) and **LTX `Conv3D` VAE** ([src/gpu/spv_conv3d.om](../src/gpu/spv_conv3d.om)).
5. **`SM_89` Compiler Upgrades (Automatic Speedup Across Every Kernel):**
   - Emit Ada **Uniform Datapath** instructions (`UR0..UR63`, `ULDC`, `UIADD3`) for loop counters, grid dimensions, and constant-buffer loads to offload the main warp pipe and reduce scalar `R` register usage.
   - Live-range / graph-coloring register allocation (`64 → 48` regs/thread) to raise `Q8_0` occupancy from `66.7%` (`4 CTAs/SM`) toward `83–100%` (`5–6 CTAs/SM`) with zero shader rewrites.

---

### 8.3 Master ROI-Ranked Optimization Backlog (1–15, `PROPOSED`)

Complete inventory of all **14 exact-parity** optimizations plus **1 optional approximate** lever, ranked from highest **Rate of Return (speedup ÷ effort & risk)** down to hardest silicon-ceiling work, anchored to `d1b7aaf` (`flux3-klein` `6.84s` warm / `10.86s` cold; `ltx25-22b` `92.72s` cold):

| Rank | Optimization | Layer / Files | Effort / Risk | Target Bottleneck | Projected Gain |
|---:|---|---|---|---|---|
| **1** | **Coalesced `Q8_0`/`Q6_K` `shB` loader** *(`DONE` · `f705ae0`)* | Shader ([spv_gguf.om](../src/gpu/spv_gguf.om), [spv_dit.om](../src/gpu/spv_dit.om)) | **Low–Med** *(0 new opcodes)* | `Q8_0` is **97% outer-loop bound** (`93/96 ms`) from 16× uncoalesced loads | **Verified (Sec. 9):** `Q8_3K` `68→46 ms` (`8.42 TF`), `Q6K_4K` `156→105 ms` (`3.27 TF`) |
| **2** | **Full-VRAM `ltx25-22b` `Q6_K` DiT residency** | Worker ([ltx25_worker.om](../src/gpu/ltx25_worker.om)) | **Low–Med** *(0 new opcodes)* | Re-streams `8 × 17 GiB ≈ 136 GiB` over PCIe due to `3.5 GiB` `WT` cap | **Huge video win:** **`-25 to -35s`** cold on `ltx25` + warm DiT across renders |
| **3** | **Wider `flux3` `STAGE` (`16 → 256 MiB`) + `mmap` upload** | Runtime ([vk_diff_rt.om](../src/gpu/vk_diff_rt.om)) | **Very Low** *(~20 LOC)* | `~630` small `16 MiB` upload round-trips in `4.11s` cold load | **Instant cold win:** `flux3` cold **`-1.5 to -2.2s`** *(parked on local branch `io-async-stage`)* |
| **4** | **Warp-shuffle `SHFL.SYNC` (`0x7f89`/`0x7389`) in `AttnHd128`/Norms** *(`DONE` · `7517cc8`)* | Compiler + Shader ([vk_rt.om](../src/gpu/vk_rt.om), [spv_dit.om](../src/gpu/spv_dit.om)) | **Low–Med** *(1 opcode)* | `9,504` `BAR.SYNC`s/CTA in `AttnHd128` (9 → 1 `BAR.SYNC`/KV token) | **Verified (Sec. 9):** `ATTN` `502→275 ms`, `512²` warm `→5.68s`, **`1024²` `47.2→34.2s`**, **`ltx25` `→72.4s`** |
| **5** | **Tighter register allocator (`64 → 40` regs)** *(`DONE` · `e770053`)* | Compiler ([vk_rt.om](../src/gpu/vk_rt.om) only) | **Low–Med** *(0 new opcodes)* | Dead `OpVariable`s never freed, `R0..R13` pinned (`66.7%` occupancy) | **Verified (Sec. 9):** `Q8`/`Q6K` **`64/56→40` regs (`100%` occ)**, `ATTN` `40→32` regs, `+24` free GPRs for Tier 2/3 |
| **6** | **On-disk `SM_89` SASS cache + persistent CLI worker** | Runtime + CLI | **Low** | `~0.28s` cold SASS compile + `~4.11s` cold reload on repeat CLI calls | **`-0.3s`** cold / **`-4.0s`** on repeat CLI invocations |
| **7** | **Fused `QKV` / `Gate+Up` GEMMs + fused elementwise** (`RMSNorm+RoPE`, `AdaLN+Res`, `SwiGLU`) | Shaders + Workers | **Medium** *(0 new opcodes)* | Reading identical activations `2–3×` + extra QMD launches & VRAM round-trips | **`~10–18%`** faster DiT steps on both models |
| **8** | **Async Copy (`0xC7B5`) + Compute (`0xC9C0`) double-buffering** | Runtime ([vk_rt.om](../src/gpu/vk_rt.om)) | **Medium** | Sequential wait while streaming `Gemma-4 12B` (`15 GiB`) layers | **`~30–45%`** faster Gemma-4 text encoding on `ltx25` |
| **9** | **Tiled FlashAttention-2 (`HMMA.16816` + `LDSM.M88/MT88.4`)** *(`DONE` · `b77ea9b`)* | Compiler + Shader ([spv_dit.om](../src/gpu/spv_dit.om), [vk_rt.om](../src/gpu/vk_rt.om), [spv_asm.om](../src/gpu/spv_asm.om), workers) | **Med–High** | Quadratic `O(N²)` KV VRAM traffic at `512²` / `1024²` / video | **Verified (Sec. 9):** `ATTN` **`271→6 ms` (`43×`, `80×` vs S0)**, `1024²` attn **`~3,950→68 ms` (`127 TF`)**, `512²` warm **`→1.52s`**, **`1024²` warm `21.86→5.31s` (`4.12×`!)**, `ltx25` **`→32.84s` (`4.75×` vs ICD!)** |
| **10** | **`BF16` intermediate activations & KV cache** | Shaders + Workers | **Med–High** | Full `FP32` activations double VRAM traffic & limit clip length | **`~10–15%`** speed + **`2×`** higher max frames/res in VRAM |
| **11** | **Flux2 VAE + LTX `Conv3D` tiling & multi-thread PNG/`spv2mp4`** | VAE ([spv_conv3d.om](../src/gpu/spv_conv3d.om)) + Export | **Med–High** | Untuned VAEs (`0.62s` at `512²`, scaling `4–16×` at `1024²`/`2048²`/long clips) | **`2–4×`** faster VAE & export on high-res stills and long videos |
| **12** | **Ada Uniform Datapath (`UR0..UR63`, `ULDC`, `UIADD3`)** | Compiler ([vk_rt.om](../src/gpu/vk_rt.om)) | **High** *(5–6 opcodes)* | Uniform loop/address/CB math burns warp `R` regs & issue slots | **`~10–20%`** global + frees `10–15` `R` regs (major Tier 2/3 enabler) |
| **13** | **`4×4` Register-Blocked GEMM (`64×64`) + `LDG.128`/`LDS.128`** *(Tier 2 · `DONE` · `e886a6a`)* | Shader + Compiler ([vk_rt.om](../src/gpu/vk_rt.om), [spv_gguf.om](../src/gpu/spv_gguf.om), [spv_dit.om](../src/gpu/spv_dit.om)) | **High** *(vec opcodes)* | `2×2` tile FMA:LDS ratio & scalar `32-bit` load count | **Verified (Sec. 9):** `Q8_9K` **`28.99 TF` (peak `30.52`)**, `Q6K_4K` **`26.43 TF` (`12×` vs S0)**, `flux3` warm **`3.48s`**, `ltx25` **`39.36s` (`3.96×` vs ICD!)** |
| **14** | **Direct `SM_89` Tensor Cores (`HMMA.16816` + `LDSM`)** *(Tier 3 · `DONE` · `50798c6`)* | Compiler + Shader ([vk_rt.om](../src/gpu/vk_rt.om), [spv_asm.om](../src/gpu/spv_asm.om), [spv_gguf.om](../src/gpu/spv_gguf.om), [spv_dit.om](../src/gpu/spv_dit.om)) | **Very High** *(warp-matrix ISA)* | FP32 CUDA pipe (`82.6 TFLOPs`) vs Tensor Core FP32-accum pipe (`165.15 TFLOPs` on consumer `AD102`) | **Verified (Sec. 9):** `Q8_3K` **`72.85 TF` (`12.8×`)**, `Q8_9K` **`80.58 TF` (`9.7×`)**, `Q6K_4K` **`61.84 TF` (`28.1×`)**, `flux3` warm **`2.55s`**, `ltx25` **`37.13s` (`4.20×` vs ICD!)** |
| **15** | **TeaCache / First-Block Residual Caching** *(Optional · Approximate)* | Worker ([ltx25_worker.om](../src/gpu/ltx25_worker.om)) | **Low–Med** *(non-bit-exact)* | Recomputing transformer blocks across low-delta denoising steps | **`~1.3–1.6×`** faster `ltx25` video DiT *(slight visual drift vs exact parity; opt-in)* |

> [!TIP]
> **Sweet-Spot Cutline (Ranks 1–5 Only):** Implementing just **Ranks 1–5** requires only **one** new GPU opcode (`SHFL.SYNC`) and captures most of the practical headroom: **`flux3-klein` `512×512` 4-step `→ ~2.5–3.2s` warm (`~4.5–5.5s` cold)** and **`ltx25-22b` `512×512` 9f I2V 8-step `→ ~30–42s` cold**. Ranks 9–14 target high-res/long-video scaling (`1024²`/`2048²`/`49–121f`) or pushing past `~3s` down toward the `~1s` Tensor Core limit.

---

### 8.4 Recommended 15-Step Recording & Ablation Study Order (`PROPOSED`)

For a clean, publishable waterfall study where **1 atomic commit = 1 unmasked, attributable bar**, execution order intentionally differs from pure ROI order: (1) eliminate host/cold-start/PCIe noise first so downstream GPU gains are unmasked, (2) land hardware prerequisites (`#5` regalloc and `#12` uniform datapath) *before* `4×4` register blocking (`#13`) and Tensor Cores (`#14`) to prevent spilling distortion, and (3) isolate approximate caching (`#15`) strictly last so `Steps 0–14` preserve uninterrupted exact numerical parity (`PSNR ~55–60 dB`) against NVIDIA's Vulkan ICD.

| Study Step | Backlog ID | Optimization | Measurement / Dependency Rationale | Primary Metric Moving |
|---:|:---:|---|---|---|
| **0** | *(Base)* | `d1b7aaf` baseline | Reference anchor (`6.84s` warm / `10.86s` cold / `92.72s` LTX) | Baseline |
| **Ch. 1** | | **Host, Cold-Start & PCIe Noise Elimination** | *Clears fixed non-GPU overhead first so later steps measure pure silicon.* | |
| **1** | **`#3`** | Wider `flux3` `STAGE` (`16 → 256 MiB`) + `mmap` upload | Cuts cold load while warm DiT stays flat (`6.84s`) — proves clean I/O isolation. | `flux3` Cold Load |
| **2** | **`#6`** | On-disk `SM_89` SASS cache + persistent CLI worker | Zeroes cold compile (`-0.28s`) and aligns repeat CLI timing with warm UI mode. | CLI Repeat Wall Time |
| **3** | **`#2`** | Full-VRAM `ltx25-22b` `Q6_K` DiT residency | Removes the `136 GiB` PCIe streaming shadow before modifying any GPU kernel. | `ltx25` Cold & Warm |
| **4** | **`#8`** | Async Copy (`0xC7B5`) + Compute (`0xC9C0`) overlap | Finishes the I/O chapter by hiding `Gemma-4 12B` layer-streaming latency. | `ltx25` Gemma-4 Stage |
| **Ch. 2** | | **Dominant GPU Silicon Walls** | *Tears down the 97% memory-stall & barrier walls so compiler gains register.* | |
| **5** | **`#1`** | Coalesced `Q8_0` / `Q6_K` `shB` global loader | Largest single compute cliff (`6 → ~18–25 TFLOPs`); unmasks compiler steps next. | `Q8_0`/`Q6_K` + Both DiTs |
| **6** | **`#4`** | Warp-shuffle `SHFL.SYNC` (`0x7389`) in `AttnHd128`/Norms | Slashes `9,504` `BAR.SYNC`s (`500 → ~150–200 ms`) & enables FlashAttn-2. | `AttnHd128` + Both DiTs |
| **Ch. 3** | | **Pure Compiler & Graph Efficiency** | *Two pure compiler commits (`0` shader changes), followed by fusion & `BF16`.* | |
| **7** | **`#5`** | Tighter register allocator (`64 → ≤48` regs) | Pure compiler commit (`66.7% → 83–100%` occupancy); builds headroom for Step 13. | Occupancy % + All Kernels |
| **8** | **`#12`** | Ada Uniform Datapath (`UR0..UR63`, `ULDC`, `UIADD3`) | Second pure compiler commit — isolates hardware `UR` gains vs software regalloc. | All Kernels + Free `R` Regs |
| **9** | **`#7`** | Fused `QKV` / `Gate+Up` GEMMs + fused elementwise | Cuts launch count and redundant activation reads across every DiT block. | DiT Step Time |
| **10** | **`#10`** | `BF16` intermediate activations & KV cache | Halves activation traffic and prepares native `BF16` tensors for Steps 11 & 14. | Bandwidth + Max Frames |
| **Ch. 4** | | **High-Res & Long-Video Scaling** | *With `512²` DiT at `~2s`, `1024²` Attention and VAE/Export become dominant.* | |
| **11** | **`#9`** | Tiled FlashAttention-2 (`K/V` blocks in SMEM) | Builds on `SHFL.SYNC` (Step 6) + `BF16` KV (Step 10); huge drop at `1024²` & `25–49f`. | `1024²` & Long-Video Attn |
| **12** | **`#11`** | Flux2 VAE + LTX `Conv3D` tiling & multi-thread export | Attacks exposed VAE decode & PNG/`spv2mp4` bars on `1024²`/`2048²` & long clips. | VAE Decode + Export |
| **Ch. 5** | | **Silicon Ceiling & Approximate Bonus Finale** | *All prerequisites (`#1`, `#5`, `#10`, `#12`) ready — zero spilling, pure peak math.* | |
| **13** | **`#13`** | `4×4` Register-Blocked GEMM (`64×64`) + `LDG/LDS.128` | Maxes Ada FP32 CUDA pipe (`~25–35 TFLOPs`) cleanly with Step 7–8 reg headroom. | FP32 Peak (`flux3`/`ltx25`) |
| **14** | **`#14`** | Direct `SM_89` Tensor Cores (`HMMA.16816` + `LDSM`) | **Climax of exact-parity curve** (`~1.0–1.5s` warm stills, `~18–25s` video, `330 TFLOPs`). | Ultimate Exact-Parity Peak |
| **15** | **`#15`** | TeaCache / First-Block Residual Caching *(opt-in flag)* | Strictly last so approximate speedup vs PSNR/SSIM plots separately from Steps `0–14`. | Speed-vs-Quality Frontier |

#### Fixed 4-Probe Recording Harness (1 Commit = 1 TSV Row)

Run the exact same 4 probes on every commit (`seed=42`, clean GPU, `n=3` warm mean ± stddev):
1. **`flux3-klein` `512×512` 4-step (cold + `n=3` warm):** Cold Load, DiT/step, VAE, Total, Power (`W`), Energy (`kJ`), **PSNR vs `0405.png`**.
2. **`flux3-klein` `1024×1024` 4-step (warm):** Isolates **Chapter 4** (`FlashAttention-2` + `Flux2 VAE`).
3. **`ltx25-22b` `512×512` 9f I2V 8-step (cold + warm):** Gemma-4 stage, DiT stage, Conv3D VAE, `spv2mp4` export & `--verify`.
4. **Microbench + Telemetry:** `Q8_0` / `Q6_K` `TFLOPs`, `AttnHd128` ms, regs/thread, occupancy `%`, and `0 Xid` check.

---

### 8.5 Known Architecture Scope

- Direct NVRM/UVM/QMDv3.00 + `SM_89` SASS emitter targets Ada Lovelace (`sm_89`) on single-GPU Linux x86-64 only (`sm_80`/`sm_86`/`sm_90`/`sm_120` require architecture-specific QMD/SASS tables and remain `NOT_RUN`).

---

## 9. Post-`d1b7aaf` Pure-Omega `SM_89` Kernel & Compiler Study (`Step 0 → Step 6`)

All measurements below were recorded on clean commits (`dirty=0`) rebuilt with `omc 2.1.2` (`db88a7b3...`) using a 100% Pure-Omega static ELF benchmark & PSNR runner (zero Python, zero C, zero libc), `0 Xid` verified via `journalctl -k`, and `5/5` static ELFs (`not a dynamic executable`). Steps `0–4` ran exclusively on Ada FP32 CUDA cores (`82.6 TF` pipe, `0%` Tensor Cores); **Step 5 (`50798c6`)** woke up all **512 fourth-gen Ada Tensor Cores** on `Q8_0`/`Q6_K` GEMMs via `HMMA.16816.F32.BF16` + `LDSM.16.M88.4`; **Step 6 (`b77ea9b`)** extends direct `SM_89` Tensor Cores + `LDSM.16.MT88.4` to **Tiled FlashAttention-2 (`AttnHd128`)**, reaching **`127.2 TFLOPs`** sustained (`77%` of consumer `AD102`'s FP32-accum Tensor Core ceiling!).

### 9.1 Verified Apples-to-Apples Progression (`Step 0 → Step 6`, RTX 4090)

| Step | Backlog ID | Commit | `Q8_3K` (`TF`) | `Q8_9K` (`TF`) | `Q6K_4K` (`TF`) | `ATTN` (`33×`) | `F3 512²` Cold | `F3 512²` Warm (`step` / `vae`) | `F3 1024²` Warm (`step` / `vae`) | `LTX 512² 9f` Cold | `PSNR` vs `0405.png` (`maxd`) | `Xid` |
|---:|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| **0** | `BASE` | `73d1d1e` | `68 ms` (`5.68`) | `70 ms` (`8.28`) | `156 ms` (`2.20`) | `500 ms` | `10,418 ms` | `6,851 ms` (`1,549` / `623`) | `47,999 ms` (`11,292` / `2,654`) | `93.97s` | `59.99 dB` (`4`) | `0` |
| **1** | `#1` | `f705ae0` | `46 ms` (`8.42`) | `62 ms` (`9.35`) | `105 ms` (`3.27`) | `502 ms` | `10,212 ms` | `6,612 ms` (`1,488` / `618`) | `47,202 ms` (`11,086` / `2,676`) | — | `59.99 dB` (`4`) | `0` |
| **2** | `#4` | `7517cc8` | `44 ms` (`8.79`) | `62 ms` (`9.35`) | `105 ms` (`3.27`) | `275 ms` | `9,415 ms` | `5,676 ms` (`1,252` / `611`) | `34,214 ms` (`7,839` / `2,709`) | `72.42s` *(`PASS`)* | `59.93 dB` (`3`) | `0` |
| **3** | `#5` | `e770053` | `43 ms` (`8.99`) | `62 ms` (`9.35`) | `101 ms` (`3.40`) | `276 ms` | `9,337 ms` | `5,779 ms` (`1,281` / `616`) | `34,064 ms` (`7,813` / `2,652`) | — | `59.93 dB` (`3`) | `0` |
| **4** | `#13` | `e886a6a` | `16 ms` (`24.16`) | `20 ms` (`28.99`) | `13 ms` (`26.43`) | `275 ms` | `7,033 ms` | `3,476 ms` (`704` / `624`) | `25,031 ms` (`5,556` / `2,653`) | `39.36s` *(`PASS`)* | `59.93 dB` (`3`) | `0` |
| **5** | `#14` | `50798c6` | `5 ms` (`72.85`) | `7 ms` (`80.58`) | `5 ms` (`61.84`) | `271 ms` | `6,823 ms` | `2,550 ms` (`474` / `606`) | `21,857 ms` (`4,769` / `2,634`) | `37.13s` *(`PASS`)* | `46.33 dB` (`49`) | `0` |
| **6** | **`#9`** | **`b77ea9b`** | **`5 ms` (`72.80`)** | **`7 ms` (`79.4`)** | **`5 ms` (`60.74`)** | **`6 ms` (`6.21`)** | **`5,540 ms`** | **`1,522 ms` (`222` / `611`)** | **`5,308 ms` (`621` / `2,657`)** | **`32.84s` *(`PASS`)*** | **`45.97 dB` (`45`)** | **`0`** |

- **Cumulative vs Stage 1 NVIDIA Vulkan ICD (`eafab26`):** `flux3-klein` `512²` cold `18.43s → 5.54s` (**`3.33×` faster**, warm **`1.52s`** = **`222 ms/step` = `15.3×` faster DiT step than NVIDIA's Vulkan ICD** and **`14.86×` faster than untuned `0.8.0` warm!**); `ltx25-22b` 9f I2V cold `155.88s → 32.84s` (**`4.75×` faster than NVIDIA's Vulkan ICD!**).
- **Cumulative vs `d1b7aaf` (`73d1d1e`) Base:** `AttnHd128` (`33× T=1056`) **`80.5×`** (`500 → 6.21 ms`, `43.6×` vs S5; `33× T=4608` `1024²` **`~57×`**, `~3,950 → 67.7–69.8 ms` = **`123.3–127.2 TFLOPs`** sustained!), `Q8_3K` **`12.8×`** (`5.68 → 72.80 TF`), `Q8_9K` **`9.6×`** (`70 → 7.30 ms`), `Q6K_4K` **`27.6×`** (`2.20 → 60.74 TF`), `flux3` `512²` warm **`4.50×`** (`6.85s → 1.52s`, DiT **`6.98×`** `1,549 → 222 ms/step`), **`flux3` `1024²` warm `9.04×`** (`48.00s → 5.31s`, DiT **`18.18×`** `11,292 → 621 ms/step`!), `ltx25-22b` cold **`2.86×`** (`93.97s → 32.84s`, `-61.13s`).
- **Peak Power & Telemetry (`b77ea9b`):** Live `150 ms` `nvidia-smi` sampling recorded **`403.51 W`** peak on `flux3` (`512²` + `1024²`, `67.5°C` max die temp, `2,715–2,745 MHz` boost clocks, `> 75%` lower GPU energy on `1024²` because all 4 DiT steps finish in `2.48s` instead of `19.1s`!) and **`373.37 W`** peak on `ltx25-22b` (`65.0°C`), with **`0` thermal throttling** and **`0 Xid`**.

### 9.2 Register, Occupancy & Tile Progression (`e770053` → `b77ea9b`)

In **Step 3 (`e770053`)**, editing only [src/gpu/vk_rt.om](../src/gpu/vk_rt.om) (`0` lines modified in `spv_*.om`) added dynamic scratch/CB0 base packing (`R14 → R10`), loop-aware `OpVariable` live-range recycling, Pass 1.75 shared-memory affine constant-offset folding + `sc_get_saddr` caching, loop-cold rematerialization, dying-source early release with occupancy-quantum anti-WAR selection (`sc_pick_free_reg`), and 3-way batched `IMAD.WIDE + LDG`. **Step 4 (`e886a6a`)** spent that freed GPR headroom on `4×4` FP32 register-blocked `64×64` tiles (`56r`/`64r`). **Step 5 (`50798c6`)** replaced `Q8_0`/`Q6_K` inner loops with double-buffered (`16 KiB`) `64×64` Tensor Core `HMMA.16816.F32.BF16` + `LDSM.16.M88.4`. **Step 6 (`b77ea9b`)** replaces `1-row/CTA` SIMT `AttnHd128` with **`Br=64, Bc=32, D=128` Tensor-Core Tiled FlashAttention-2** (`128` threads = `4` warps, `16×128`/warp, `128r` = `100.0%` SM register-file occupancy at `4 CTAs/SM` with `4 × 24 KiB = 96 KiB <= 99 KiB` SMEM under `sm_cfg=26`):

| Kernel | CTA Threads | Step 2 `regs` (`Occ`) | Step 3 `regs` (`Occ`) | Step 4 `regs` (`Occ` · `ip`) | Step 5 `regs` (`Occ` · `ip`) | **Step 6 `regs` (`Occ` · SMEM · `ip`)** |
|---|---:|---|---|---|---|---|
| **`Q8_0` GEMM** | `256` | `64` (`66.7%`, `4 CTAs/SM`) | `40` (`100.0%`, `6 CTAs/SM`) | `56` (`66.7%`, `4 CTAs/SM` · `488`) | `64` (`66.7%`, `4 CTAs/SM` · `636`) | **`64` (`66.7%`, `4 CTAs/SM` · `16 KiB` `cfg=26` · `636`)** |
| **`Q6_K` GEMM** | `256` | `56` (`66.7%`, `4 CTAs/SM`) | `40` (`100.0%`, `6 CTAs/SM`) | `64` (`66.7%`, `4 CTAs/SM` · `595`) | `72` (`50.0%`, `3 CTAs/SM` · `767`) | **`72` (`50.0%`, `3 CTAs/SM` · `16 KiB` `cfg=26` · `767`)** |
| **`K0_BF16` GEMM** (VAE) | `256` | `48` (`83.3%`, `5 CTAs/SM`) | `40` (`100.0%`, `6 CTAs/SM`) | `40` (`100.0%`, `6 CTAs/SM`) | `40` (`100.0%`, `6 CTAs/SM`) | `40` (`100.0%`, `6 CTAs/SM`) *(next target `#11`)* |
| **`Q4_K` GEMM** | `256` | `64` (`66.7%`, `4 CTAs/SM`) | `48` (`83.3%`, `5 CTAs/SM`) | `48` (`83.3%`, `5 CTAs/SM`) | `48` (`83.3%`, `5 CTAs/SM`) | `48` (`83.3%`, `5 CTAs/SM`) |
| **`AttnHd128`** | `128` | `40` (`100%`, `12 CTAs/SM`) | `32` (`100%`, `12 CTAs/SM`) | `32` (`100%`, `12 CTAs/SM` · `187`) | `32` (`100%`, `12 CTAs/SM` · `187`) | **`128` (`33.3%` warp / `100%` RF, `4 CTAs/SM` · `24 KiB` `cfg=26` · `1356`)** |
| **`RMSNorm` / `AdaLN`** | `256` | `40` (`100%`, `6 CTAs/SM`) | `32` (`100%`, `6 CTAs/SM`) | `32` (`100%`, `6 CTAs/SM`) | `32` (`100%`, `6 CTAs/SM`) | `32` (`100%`, `6 CTAs/SM`) |
| **`Conv3DIm2`** | `256` | `40` (`100%`, `6 CTAs/SM`) | `24` (`100%`, `6 CTAs/SM`) | `24` (`100%`, `6 CTAs/SM`) | `24` (`100%`, `6 CTAs/SM`) | `24` (`100%`, `6 CTAs/SM`) |

*(Note: A 2-quad `LDSM` `64r` / `4 CTAs/SM` schedule on `Q6_K` was also silicon-benchmarked at `6,206 us` / `55.37 TF`; the 3-quad `LDSM` `72r` / `3 CTAs/SM` schedule hides `~23`-cycle `LDSM` SMEM latency behind dual `HMMA`s and wins by `+11.7%` at `5,556 us` / `61.84 TF`. On `AttnHd128`, trimming 5 redundant loop-live scalars crossed the `136 → 128`-reg cliff to unlock `4 CTAs/SM` = `65,536/65,536` regs (`100.0%` RF), cutting `33× T=1056` by an extra `18.4%` (`7.61 → 6.21 ms`).)*

### 9.3 Silicon-Verified Ada `SM_89` Hardware Findings (Steps 1–6)

1. **`SHFL.BFLY` 128-Bit Encodings (`7517cc8`):** Verified both imm-imm (`0x7f89`, `w1 = ((c_imm & 0x1fff) << 8) | ((b_imm & 0x1f) << 21) | (3 << 26)`, `w2 = 0x000e0000`) and reg-reg (`0x7389`, `Rb` in `w1[0..7]`, `Rc` in `w2[0..7]`) on RTX 4090 (`0 Xid`), cutting barriers from **9 → 1 `BAR.SYNC`/KV token** in `AttnHd128` (ping-pong `sh[256]` = `1024 B`, 0 bank conflicts), **9 → 1** in `RMSNorm`, and **19 → 2** in `AdaLN`.
2. **`BAR.SYNC 0x0` (`0x7b1d`) 6-Cycle Activation Threshold (`7517cc8`):** Sweeping `delay = 0..15` with `yield = 0 / 0x2000` proved `BAR.SYNC` requires `delay = 6..11` with `yield = 0x2000` (`0x000fec00`) on Ada `SM_89` when `LDS [RZ+imm]` follows immediately (`d=1..5` failed `0/5`; `d=6..11` passed `20/20` up to `C=2080`). Updating `sc_bar` `delay 5 → 6` closed the race at 0 extra instructions.
3. **Ada `128 KiB` Unified L1/SMEM Carveout Trade-Off (`e770053`):** Raising `2×2` `Q8_0` from `4 → 6 CTAs/SM` (`66.7% → 100.0%` occupancy) improved `Q6_K` (`105 → 101 ms`), `Q8_3K` (`44 → 43 ms`), `flux3` cold (`9,415 → 9,337 ms`), and `1024²` warm (`34,214 → 34,064 ms`, `VAE 2,709 → 2,652 ms`), while `512²` warm moved `5,676 → 5,779 ms` (`+103 ms`) because `6 CTAs × 8,448 B = 50.7 KiB` SMEM carves `17 KiB/SM` out of unified L1 data cache (`94 → 77 KiB` remaining L1). This proved `2×2` `Q8_0` was arithmetic-intensity bound and unlocked **`+24` free GPRs/thread** before the `64-reg` cliff.
4. **Verified `SM_89` 128-Bit Vector ISA (`e886a6a`):** Silicon-verified `LDG.E.128` (`0x7381`, `w2=0x001e0d00`, honors signed 24-bit byte offsets `+0`/`+16` in `w1[31:8]`), `LDS.128` (`0x7984`, `w2=0x00000c00`), and `STS.128` (`0x7388`, `w2=0x00000c00`) with 4-aligned GPR quads (`Rd % 4 == 0`, 16-byte address alignment, `wr_bar`/`rd_bar` spanning `Rd..Rd+3`). Unpadded transposed `[K=32][N=64]` (`16,384 B`) achieves **zero `LDS.128` bank conflicts** (`8` FMAs/`LDS.128`, `82.1%` pure `FFMA` inner loop with hoisted `ISETP` hiding all 13 cycles of predicate latency).
5. **Hidden Ada `1 KiB` System Shared-Memory Reservation (`e886a6a`):** Ada `SM_89` reserves **`1,024 B` (`1 KiB`) of system SMEM per SM**, so QMD `sm_cfg = 17` (`64 KiB`) exposes only `63 KiB` (`64,512 B`) of user CTA SMEM — silently throttling `4 × 16,384 B = 65,536 B` down to `3 CTAs/SM` (and earlier hardcoded `sm_cfg = 9` / `32 KiB` had silently throttled `Q6_K`'s `16,512 B` to **1 CTA/SM**!). Selecting `sm_cfg = 26` (`100 KiB` = `99 KiB` usable user SMEM) dynamically when `sm * reg_max_ctas > 64,512` (while preserving `sm_cfg = 9` / `96 KiB` L1 for low-SMEM kernels like `AttnHd128`/`VAE`) unlocked all `4 CTAs/SM`, dropping `Q8_3K` `22 → 16 ms`, `Q8_9K` `30 → 20 ms`, and `Q6K_4K` `19 → 13 ms`.
6. **Silicon-Verified `HMMA.16816.F32.BF16` + `LDSM.16.M88.4` Tensor Core ISA (`50798c6`):**
   - **`HMMA.16816.F32.BF16 Rd, Ra, Rb, Rc`:** `w0 = 0x723c | (Rd << 16) | (Ra << 24)`, `w1 = Rb & 0xff`, `w2 = 0x00041800 | (Rc & 0xff)`, `w3 = sc_sched(delay, 7, 7, wt) | (reuse_a << 26)`. Measured RTX 4090 pipeline latencies: `HMMA → HMMA` same-accumulator (`Rc == Rd`) **`min_delay = 1` cycle** (hardware accumulator forwarding), `HMMA → ALU/STG` reading `Rd..Rd+3` **`min_delay = 14` cycles** (scheduled at `15` via `scHmmaOwn[r]`), `HMMA → Ra/Rb` WAR **`1` cycle**.
   - **Consumer `AD102` FP32-Accumulate Tensor Core Roof:** Sustained standalone `HMMA.16816.F32.BF16` microbench reached **`161.0 TFLOPs`** (`97.5%` of consumer RTX 4090 `AD102`'s **`165.15 TFLOPs`** FP32-accumulate Tensor Core ceiling; GeForce Ada runs FP32-accumulate `HMMA` at half the `330.3 TFLOPs` FP16-accumulate rate). Reaching **`80.58 TFLOPs`** (`Q8_9K`) and **`72.85 TFLOPs`** (`Q8_3K`) including full online `Q8_0` dequantization + `FP32 → BF16` packing + `SMEM` staging achieves **`49%` of consumer `AD102`'s entire FP32-accum Tensor Core roof** from Pure Omega!
   - **`LDSM.16.{M88,MT88}.{1,2,4}` (`0x783b`):** `w0 = 0x783b | (Rd << 16) | (Ra << 24)`, `w1 = (off24 & 0xffffff) << 8`, `w2 = (log2(cnt) << 8) | (trans << 14)`. Because GGUF `Q8_0`/`Q6_K` weights are stored `[N, K]` `K`-contiguously, staging `bf16×2` weights as `shB[n][k]` lets a single non-transposed `LDSM.16.M88.4` load **two** `16×8` `Rb` fragments back-to-back (`Ra.reuse`), with zero-padding XOR swizzle `c_phys(r, c) = c ^ ((r >> 1) & 3)` eliminating all SMEM bank conflicts across both `STS.128` and `LDSM.16.M88.4`.
   - **Zero-`I2F` Magic-Bias Dequant + Disjoint Scoreboards:** `PRMT` (`0x7816` / `0x7216`) injects bytes directly into `0x4B000000 | u` (`2^23 + u`) followed by Sterbenz-exact `FADD` (`-8388736.0f` for `Q8_0`; `-8388640.0f` for 4-wide SIMD-in-word `Q6_K`), bypassing Ada's narrow 16-wide `I2F` XU pipe completely. Partitioning hardware scoreboards (`bar0..1` global `LDG` vs `bar2..3` `LDSM`) lets `6× LDSM + 8× HMMA` on `tile - 1` execute with zero waits on in-flight `tile` `LDG`s.
   - **BF16 Input Precision (`46.33 dB` PSNR):** Quantizing `Qwen3-VL 4B` + `FLUX.3 Klein 4B` GEMM inputs to `BF16` (with full `FP32` Tensor Core accumulation) shifts average pixel intensity by only **`MAE = 0.514 / 255`** (`63.47%` exact RGB bytes, `46.33 dB` PSNR, zero FP16 overflow risk).
7. **Consumer `AD102` 2-Cycle `HMMA` Issue Queue, Zero-SMEM `C → Ra` & `LDSM.16.MT88.4` FlashAttention-2 (`b77ea9b`):**
   - **2-Cycle Tensor Core Issue Queue (`scTcRdy`):** Because consumer `AD102` executes FP32-accumulate `HMMA.16816.F32.BF16` at half rate (`1` insn / `2` cycles per warp scheduler), `N` back-to-back independent `HMMA`s issued at `delay=1` enter the pipe at `t = 0, 2, ..., 2(N-1)`, so the `N`-th `HMMA` completes `14 + N` cycles after issue rather than a fixed `15`. Modeling `tc_st = max(cyc, scTcRdy); scTcRdy = tc_st + 2; scRegRdy = tc_st + 15` in `sc_hmma_16816` closed a 1-cycle stale-accumulator hazard when online softmax immediately extracts `S_hi` after `Q·K_j^T` (leaving `Q8_0`/`Q6_K` SASS 100% bit-identical).
   - **Zero-SMEM `C → Ra` Packing + `LDSM.16.MT88.4` (`0x783b, w2=0x4200`):** Two adjacent `m16n8` `S_lo/S_hi` FP32 score quads match the exact thread/element layout of `HMMA.16816`'s `BF16×2` `Ra` operand — so online softmax (`MUFU.EX2` + `2× SHFL.BFLY` across 4 lanes) packs probabilities `P` directly in registers (`ext=212`, `8× IADD3 +0x8000` + `4× PRMT 0x7632`, **0 SMEM, 0 `BAR.SYNC`, 0 shuffles**), while `LDSM.16.MT88.4` transposes `V_j[32, 128]` on the fly with 8-bank XOR swizzle `c16_phys = c16 ^ (row & 7)` (**0 bank conflicts** across `STS.128`, `M88.4`, and `MT88.4`).
   - **Exact `128r` / `100%` Register File Occupancy:** At `128` regs and `24 KiB` SMEM (`sm_cfg=26`), Ada runs `4 CTAs/SM` (`512 × 128 = 65,536/65,536` regs, `4 × 24 KiB = 96 KiB <= 99 KiB`), sustaining **`123.3–127.2 TFLOPs`** (`75–77%` of consumer `AD102`'s FP32-accum Tensor Core ceiling) on `1024²` `AttnHd128` (`67.7–69.8 ms`) with **`max_bf16_err = 0.000000` (`0 NaN`)** across all 6 edge/extreme shapes (`T=1`, `1×99`, `65×1`, odd causal GQA 4:1 `T=73`, rectangular GQA 3:1 `67×101`, `±55` logits) and **`45.97 dB` PSNR** (`max_diff = 45`, `MAE = 0.549/255`) on `flux3-klein`.
8. **Remaining Post-Step 6 Bottlenecks:**
   - **`Flux2 VAE` Decoder (`K0_BF16` SIMT `16×16` GEMM — Backlog `#11`):** Now **`611 / 1,522 ms = 40.1%`** of warm `flux3 512²` and **`2,657 / 5,308 ms = 50.1%`** of warm `flux3 1024²` (slower than all 4 DiT steps + Qwen3-VL combined!). Upgrading `K0_BF16` to `HMMA.16816` Tensor Cores is now the #1 remaining compute win for both `flux3` VAE and `ltx25` Conv3D VAE (`~4.9s`).
   - **Non-GEMM DiT Overhead & I/O (`#2`, `#3`, `#8`, `#12`):** With `Q8_0` GEMMs + `AttnHd128` down to `~52 ms/step` at `512²` (`~240 ms/step` at `1024²`), per-op GPFIFO sync + elementwise passes account for `~170 ms/step` (`512²`), while cold host-to-VRAM streaming accounts for `~4.0s` on `flux3` cold (`5.54s` vs `1.52s` warm) and `> 20s` on `ltx25-22b` (`32.84s` cold).
