# OmegaPulsar Master Project Plan (Drake's Six Pillars)

- **Status:** ACTIVE operational plan on `omega-pulsar-dev` (`main`)
- **Authority:** Repo-docs-only governance (zero external skills). Authoritative sources are this plan, [ENGINEERING-HANDBOOK.md](ENGINEERING-HANDBOOK.md), [ROADMAP-1.0.md](ROADMAP-1.0.md), [DIRECT-KERNEL-IO.md](DIRECT-KERNEL-IO.md), [LAWS-STATUS.tsv](LAWS-STATUS.tsv), [release/CURRENT.tsv](../release/CURRENT.tsv), and [docs/adr/](adr/).
- **Target Hardware Contract:** Single qualified target — Linux x86-64 on `NVIDIA GeForce RTX 4090` (`24564 MiB` VRAM, Ada Lovelace `sm_89` direct-to-silicon NVRM/UVM/QMDv3.00 + Pure-Omega SASS). All other GPUs/OSes are explicitly `NOT_RUN` until qualified by an immutable receipt.

---

## 1. Drake's Six Pillars — Current Standing & `1.0.0` Exit Criteria

Every commit, milestone, and release is audited against the Six Laws tracked in [LAWS-STATUS.tsv](LAWS-STATUS.tsv):

| Law | Principle | Current Standing (`1.0.0` prep) | `1.0.0` Exit Gate (`PASS` Required) |
|---|---|---|---|
| **1. One inspectable chain** | Pinned `omc 2.1.4` SHA-256; 100% static ELFs (`0` shared libs); zero hidden daemons/HTTP/TCP. | **`PASS`** — `8/8` static ELFs (`./build` + `7/7` shipped binaries, `not a dynamic executable`), zero `AF_INET`/HTTP/URLs (`05_plat_web.om` & `--pull` removed; `omegapulsar-drm` 0 sockets), synced in `LAWS-STATUS.tsv`. | `ldd` reports `not a dynamic executable` on all shipped binaries; `omc` & `LICENSE` SHA-256 match `release/CURRENT.tsv`; `unshare --net` passes. |
| **2. Pure `.om` forward (Zero `make`)** | Zero C, C++, CUDA, Python, Rust, `make`/`Makefile`/`cmake`/`ninja` in product or build; 100% self-hosted Pure-Omega `./build` (`build.om`); migrate remaining test/report glue to Pure `.om`. | **`PASS`** — Product, `build.om`, `tools/report.om`, `tools/release_lock.om`, and all core/host gates (`release_gate_test.om`, `cross_compile_test.om`, `ub_audit_test.om`) run 100% Pure `.om` (`0` `/bin/sh` calls); remaining external-OS `sh` harnesses explicitly scoped in `LAWS-STATUS.tsv`. | Zero `Makefile`/`make`; all core gates (`release_gate`, `ui_offscreen`, `cli_contract`, `pixel_verify`, `pure_omega`) in Pure `.om`; any remaining POSIX `sh` harness explicitly scoped in `LAWS-STATUS.tsv`. |
| **3. No undefined behavior** | Every invalid input is a compile-time refusal or deterministic fail-closed trap; zero silent fallback. | **`PASS`** — Formal UB & fail-closed audit landed (`ISS-06`): `UB_AUDIT_TEST` (`127/127` checks) + `16/16` release-gate mutants verify non-zero refusal + zero corrupt output bytes across CLI, UI/DRM/Rec, IPC, GGUF/Safetensors, media codecs, and QMDv3 dispatch guards. | Full negative-control matrix (`FAIL` on bad dims/steps/empty prompt/0-stroke mask/bad weights/IPC truncation) + zero corrupt output bytes on refusal. |
| **4. Trust is earned by checks** | Non-self-certification (`non_self_cert=1`); hard split `HOST_VERIFIED != GPU_QUALIFIED != VISUALLY_VERIFIED`. | **Phase 2 Step 5 `PASS` (`VISUALLY_VERIFIED`)** — `G-01..G-05`, `G-07..G-09` verified on RTX 4090 (`G-06` `BLOCKED_HARDWARE`); ready for Cold Hostile Review + final `dirty=0` `1.0.0` `evidence/` receipt. | Clean-commit (`dirty=0`) `./build release-gate`, `./build test`, and live GPU receipt with **100% in-scope `VISUALLY_VERIFIED`** + independent Hostile Review (`BLOCKER 0, MAJOR 0`). |
| **5. Immutable evidence** | Append-only `evidence/` receipts pinned to exact `git HEAD`, `omc_sha256`, and model digests. | `PASS` — append-only receipts & `evidence/FAILURE_LEDGER.tsv` enforced by `RELEASE_GATE`. | Every release has an immutable `evidence/gpu-gate-<sha>.tsv`, `RECEIPT.md`, and `SHA256SUMS.txt` created with `O_CREAT\|O_EXCL` at `dirty=0`. |
| **6. Honest scope labels** | Zero aspirational docs; `src/UNITS.tsv` 1:1 with `src/**/*.om`; strict 6-word verdict vocabulary. | `PASS` — `src/UNITS.tsv` enforced by `RELEASE_GATE`; `README.md` & `COMPATIBILITY.md` synced per release. | Zero unregistered `.om` units, zero unverified claims, and `docs/COMPATIBILITY.md` + `docs/LAWS-STATUS.tsv` updated at the exact release commit. |

---

## 2. Project Goals

1. **Zero-Dependency Local Studio:** 100% clean-room MIT Pure Omega (`omc 2.1.4`), self-hosted `./build` (`build.om`, **zero `make`/`Makefile`/`cmake`**), static ELFs, zero HTTP/TCP/cloud telemetry, `0.0%` GPU / `0 MiB` VRAM UI overhead on `wl_shm`.
2. **Direct-to-Silicon `sm_89` Performance:** Maximize RTX 4090 throughput for `flux3-klein` (`Q8_0`, `~1.0s` warm) and `ltx25-22b` (`Q6_K`, full-VRAM DiT residency + async DMA overlap).
3. **Production-Grade Studio Ergonomics:** Color-accurate neutral smoked-obsidian UI (`Lunar Bokeh` + `Darkroom`), frameless CSD, `120+ FPS` tight dirty-rect brush, draggable Split-Curtain Compare, live 5-metric zero-tax telemetry, and clean default keymap (`Ctrl+/` cheatsheet).
4. **Auditable Release Discipline:** Every claim backed by an executable gate, negative-control mutant, and clean-commit immutable receipt.

---

## 3. Build-First → Single-Final-Qualification Order

To avoid minting throwaway receipts while code is still moving, all real performance, UI, and direct-kernel changes land first (guarded by fast `./build test` + targeted timing checks), followed by **one single frozen qualification pass** at final `HEAD`:

### Phase 1 — Real Changes First *(fast `./build test` + targeted timing checks only)*

1. **GPU Speed Tuning (`ISS-04`)** *(`Gemini Carbon High`)*
   - Rebase & merge `io-async-stage` (`e1a1ed3`: double-buffered async `STAGE` DMA, 256 KiB streaming, lazy Flux2 VAE encoder).
   - `ltx25-22b` full-VRAM DiT residency + `sm_89` kernel fusion (before/after wall-clock receipts, `ZERO_XID`).
2. **Final UI & Air-Gap Polish (`ISS-03`, `ISS-07`)** *(`Gemini Neon Medium`)*
   - Align Left Agent panel (`Ctrl+I`, `sp_emit_agent_left`) with Lunar Bokeh & dock at `y=52`.
   - Finalize CLI `--pull` / `/usr/bin/curl` air-gap removal so every compiled binary is 100% URL-free.
3. **Direct-to-Kernel Display & Audio Rewrite (`ISS-08a`)** *(`Gemini Carbon High`)*
   - Implement **`src/ui/07_plat_drm.om`** (`/dev/dri/card*` DRM/KMS double-buffered `PAGE_FLIP` + `/dev/input/event*` evdev + VT restore — zero Wayland, zero sockets) per [DIRECT-KERNEL-IO.md §2](DIRECT-KERNEL-IO.md#2-display--input-direct-drmkms--evdev-07_plat_drmom).
   - Implement **`src/ui/08_audio_alsa.om`** (`/dev/snd/pcmC*D*p` direct ALSA kernel PCM — zero PipeWire/PulseAudio, zero sockets) per [DIRECT-KERNEL-IO.md §3](DIRECT-KERNEL-IO.md#3-audio-direct-alsa-kernel-pcm-08_audio_alsaom).
   - Add `./build ui-drm` → `./omegapulsar-drm` (zero sockets of any kind), keeping `./omegapulsar-ui` (Wayland) intact for desktop windowed use.
4. **Pure `.om` & Fail-Closed Hardening (`ISS-05`, `ISS-06`)** *(`Gemini Neon Medium` → `Carbon High`)*
   - Migrate remaining `tests/*.sh` / `tools/report.sh` wrappers to Pure `.om` (zero `make`/`Makefile`).
   - Complete fail-closed UB negative-control audit across CLI, UI, IPC, and GPU entrypoints.
   - Freeze CLI flags, `--agent`, `--pipe`, `recipes.tsv`, and `models/*.tsv` schemas via ADR.

### Phase 2 — Strict Feature Freeze & Single Final Qualification (`0.9.0` RC → `1.0.0`)

**Strict Rule:** Zero new features, zero new UI controls, zero model changes — only `BLOCKER`/`MAJOR` fixes.

5. **Full Qualification Sweep (`G-01..G-09`, `ISS-01`)** *(`Gemini Neon Medium`)*
   - Live RTX 4090 qualification (`flux3-klein` `t2i`, `ref`, `mask`, `mask+ref`, `neg+Auto-CFG`, `lora` + `ltx25-22b` `i2v` + `spv2mp4 --verify`) — all `VISUALLY_VERIFIED`.
   - Warm-VRAM multi-job soak (`G-08`, zero VRAM drift, `ZERO_XID`).
   - Deterministic static tarball (`--sort=name --owner=0 --group=0 --numeric-owner --mtime='UTC 2026-01-01' | gzip -n -9`), `ldd` 0 shared libs, zero `/home/` paths, and `unshare --net` air-gap smoke (`G-09`).
6. **Cold Independent Hostile Review** *(`Gemini Carbon High`, fresh read-only audit)*
   - `non_self_cert=1`; must close at **`BLOCKER 0, MAJOR 0`**.
7. **Final Receipt & `1.0.0` Promotion** *(`Gemini Neon Medium`)*
   - Mint clean-commit (`dirty=0`) `evidence/gpu-gate-<sha>.tsv`, `RECEIPT.md`, `SHA256SUMS.txt`.
   - Update `release/CURRENT.tsv` → `1.0.0`, `docs/LAWS-STATUS.tsv` (`6/6 PASS`), `docs/ROADMAP-1.0.md`.
   - Wait for explicit operator sign-off (`BLOCKED_OPERATOR`) before pushing to `public`.

### Post-`1.0.0` (`1.1.0+`, Explicitly Excluded from `1.0.0`)
- Standalone **`omega-ui`** repo extraction & upstream PR to `omega-mv/ui/` + macOS (`cocoa.om` + `audio_ca.om`) & Windows (`win32.om` + `audio_wasapi.om`) adapters ([DIRECT-KERNEL-IO.md §6](DIRECT-KERNEL-IO.md#6-cross-platform-extraction-blueprint-omega-ui--omega-mvui)).
- Pure-Omega local offline VLM/chat agent worker (`0 MiB` VRAM CPU-RAM resident, reusing local weights in `models/`).
- Dynamic VRAM arena sizing for smaller GPUs (e.g. 12 GB tier) and latent-space I2V on `ltx25-22b` if an encoder-equipped VAE checkpoint is adopted.

---

## 4. Logging, Status Tracking & Evidence Protocol

### 4.1 Single-Source Ledgers (Never Hand-Type Metrics)

| File | Role | Update Rule |
|---|---|---|
| [release/CURRENT.tsv](../release/CURRENT.tsv) | Pinned `release_version`, `omc_version`, `omc_sha256`, `license_sha256`, `presets`, `required_gates` | Updated only on milestone bump with matching clean commit |
| [src/UNITS.tsv](../src/UNITS.tsv) | 1:1 registry of every `src/**/*.om` module + owning gate | Updated in the same commit whenever any `.om` file is added/split/removed |
| [docs/LAWS-STATUS.tsv](LAWS-STATUS.tsv) | Timestamped standing of Drake's 6 Laws at an exact `git_head` | Updated after each milestone qualification sweep |
| [docs/LESSONS.tsv](LESSONS.tsv) | Permanent root-cause & prevention log for bugs/incidents | Append-only whenever a non-trivial defect is fixed |
| `evidence/gpu-gate-<sha>.tsv` | Immutable clean-commit (`dirty=0`) GPU qualification receipt | Append-only (`O_CREAT\|O_EXCL`); never edited, renamed, or deleted |
| `evidence/FAILURE_LEDGER.tsv` | Append-only ledger of rejected/failed qualification runs | Append-only on any failed gate or soak |
| `recipes.tsv` | Runtime studio generation log (`id`, model, params, duration, prompt) | Append-only by `omegapulsar` / `omegapulsar-ui` |

### 4.2 Strict Evidence Ladder & Verdict Words

- **Lifecycle Ladder (never skip a rung):**
  `PROPOSED` → `IMPLEMENTED` → `EXERCISED` → `QUALIFIED` → `MERGED` → `DEPLOYED`
- **Permitted Verdicts (exact 6 words + visual tag):**
  `PASS` | `FAIL` | `NOT_RUN` | `BLOCKED_HARDWARE` | `BLOCKED_OPERATOR` | `MISSING_IMPLEMENTATION` (plus `VISUALLY_VERIFIED` only after direct pixel/frame inspection).
- **Status Generation Commands:**
  - Host gate: `./build && ./build test`
  - Governance & mutation gate: `./build release-gate` (`17` checks + `16/16` mutants)
  - Machine-generated status report: `./build report`
  - Hardware qualification receipt: `tests/gpu_receipt.sh` (only on `dirty=0`)

### 4.3 Commit, Privacy & Handoff Discipline

- **Atomic commits:** Single concern per commit (`<type>(<scope>): <summary>`), `TZ=UTC`, `git diff --check` clean, pre-commit hook passing (`RELEASE_GATE` + `./build test`).
- **Privacy invariant:** Zero `/home/` paths, local usernames, or hardware serials in tracked files or compiled binaries (`CLI_CONTRACT_TEST` scan).
- **Remote safety:** Push to `origin` (`omega-pulsar-dev`) first; **never** push to `public` (`omega-pulsar`) without explicit operator instruction.
- **Session handoff (zero skills required):** Any new session/account resumes strictly from `git log -n 15`, `docs/PROJECT-PLAN.md`, `docs/ROADMAP-1.0.md`, `docs/LAWS-STATUS.tsv`, and `release/CURRENT.tsv`.

### 4.4 Execution & Findings Log (Phase 1+)

Append-only milestone log tracking landed commits, measured deltas, and engineering findings across sessions:

| Date (UTC) | Phase / Step | Commit | Issues | Key Findings & Verified Metrics |
|---|---|---|---|---|
| `2026-12-30` | `P1 Step 2` | `63bb08a` | `ISS-03`, `ISS-07` | Left Agent panel aligned with Lunar Bokeh & docked at `y=52` + `FOC_AGENT` clipboard; removed `--pull`, `/usr/bin/curl`, and all `https://` URLs (`0` network strings in `src/`). |
| `2026-12-30` | `P1 Step 1a` | `f4236b4` | `ISS-04` | Ported `2×16 MiB` (`32 MiB`) double-buffered async `STAGE` DMA + `256 KiB` `pread` + lazy Flux2 VAE encoder onto 4-file `sm_89` stack; RTX 4090 `flux3-klein` `512²` cold `4.56s → 3.015s`, warm `1.002s`, `ZERO_XID`. |
| `2026-12-30` | `P1 Step 1b` | `e30f7f9` | `ISS-04` | Full-VRAM `ltx25-22b` residency (`WT=13664 MiB`: 48 `Q6_K` DiT blocks + Video/Audio VAEs; `LORA=2048 MiB` Gemma-4 streaming scratch; `>5.1 GiB` VRAM free): I2V cold `28.56s → 10.62s` (`2.69×`), 8 DiT steps `22.45s → 2.85s` (`7.88×`), warm new prompt `7.12s`, warm same prompt `3.32s`, warm `--audio` `3.82s`, bit-exact `0 ULP` `.spv` SHA-256, `ZERO_XID`. |
| `2026-12-30` | `P1 Step 3` | `b1eab56` | `ISS-08a` | Landed zero-socket direct Linux kernel display (`src/ui/07_plat_drm.om`: DRM/KMS double-buffered `PAGE_FLIP`, software cursor, `/dev/input/event*` evdev HID, `pollfds` `0%` idle CPU, VT `KD_GRAPHICS`/`KD_TEXT` + CRTC restore) and direct ALSA kernel PCM (`src/ui/08_audio_alsa.om`: `/dev/snd/pcmC*D*p` `HW_PARAMS`/`WRITEI_FRAMES` + xrun recovery + Q16 resampler; desktop PipeWire split cleanly to `src/ui/08_audio_pulse.om`); `./build ui-drm` → static ELF `./omegapulsar-drm` (`0` socket syscalls, `HOST_VERIFIED`), Wayland `./omegapulsar-ui` preserved 100%. |
| `2026-12-30` | `P1 Step 3b` | `ea4ae98` | — | Added Pure-Omega ITU-T H.264 Constrained Baseline (`10b_h264_enc.om`, `I_16x16` + CAVLC + `P_Skip`) + ISO/IEC 14496-3 AAC-LC stereo 48 kHz encoder (`10c_aac_enc.om`, `51.77 dB` sine SNR, `27.31 dB` LTX-2.5 WAV SNR) + scripted offscreen recorder (`07_plat_record.om`, `./build ui-rec` → `./omegapulsar-rec`, `619 KB`, `not a dynamic executable`, `EXEC` terminal proof scene, `0` `ffmpeg` decode errors). |
| `2026-12-30` | `P1 Step 4` | `cedffa3` | `ISS-05`, `ISS-06` | Completed Phase 1: migrated `tools/report.om`, `tools/release_lock.om`, `tests/release_gate_test.om`, `tests/cross_compile_test.om`, and `tests/mock_pipe_worker.om` to 100% Pure Omega (removed `tools/report.sh`, `tests/test_release_gate.sh`, `tests/test_cross_compile.sh`; `0` `/bin/sh` calls across `./build`, `./build report`, `./build release-gate`, `./build test`); audited & hardened fail-closed boundaries across CLI, UI/DRM/Rec, IPC, GGUF/Safetensors, SPV1/MP4/H.264/AAC, and QMDv3 dispatch guards with `tests/ub_audit_test.om` (`UB_AUDIT_TEST PASS checks=127`, zero corrupt output bytes); froze `1.0.0` CLI/IPC/TSV schemas in [ADR-0007](adr/0007-v1-schema-and-cli-contract-freeze.md); Laws 2 & 3 → `PASS` (`5/6` Laws `PASS`, ready for Phase 2 single final qualification). |
| `2026-12-30` | `P2 Step 5` | `19a96f8` | `ISS-01` | Aligned `tests/gpu_receipt.sh` to frozen `1.0.0` 2-preset matrix (`flux3-klein` + `ltx25-22b`) and packaged all `7/7` static ELFs in `./build release`; completed RTX 4090 qualification sweep (`143.24 TFLOPs` SASS, `G-01` `flux3-klein` `512²` **`0.94s`** warm / `3.02s` cold & `1024²` **`2.99s`** warm; `G-02` `--ref`; `G-03` masked edit; `G-04` mask+ref; `G-05` `--neg` Auto-CFG `1.0→2.5` A/B; `2x` upscale; `G-07` `ltx25-22b` T2V & I2V + 24 kHz stereo `.wav` **`3.41s`** warm / `10.75s` cold + `spv2mp4 --verify PASS`; `G-08` warm-VRAM multi-job soak `0` VRAM drift & `ZERO_XID`; `G-09` deterministic 7-binary static tarball `not a dynamic executable`, `0` local home-directory leaks, `unshare --net` air-gap smoke `PASS` — all `VISUALLY_VERIFIED`; `G-06` LoRA `BLOCKED_HARDWARE` with empty `models/lora/`). |

| `2026-12-31` | `P2 Step 6-7` | `a54806b` | `ISS-01` | Bumped release to `1.0.0`, refreshed Lunar Bokeh `docs/ui-main.png` & `docs/ui-options.png`, synced `README.md`/`COMPATIBILITY.md`/`ROADMAP-1.0.md`, passed Hostile Audit (`BLOCKER 0, MAJOR 0`), minted immutable clean-commit GPU receipt `evidence/gpu-gate-a54806b.43cc17d33641.tsv` (`9/9` runnable `PASS`, `ZERO_XID`), and achieved **`6/6` Drake's Laws `PASS`** for `1.0.0` release. |
| `2027-01-02` | `1.1.0` | `88215a1`..`HEAD` | `L22`, `L23` | Upgraded to Omega `2.1.7`, achieved `0.66s` warm `flux3-klein` (`--daemon`) & `2.21s` warm `ltx25-22b` video, fixed all 3 LTX-2.5 audio bugs (`65536` BF16 threshold, `L2A_W_IM` >6 s scratch overlap, RFC 9639 24 kHz FLAC rate; minted clean receipt `evidence/gpu-gate-88215a1.26781bfec6f4.tsv` `9/9 PASS`), added `THEME_PULSAR (3)` cosmic UI theme, locked V1b 8-asset SVG brand kit (`docs/BRAND-AND-LOGO.md`), and expanded `bin/om-media` into a full Pure-Omega media & vector suite (`fit`, `overlay`, `svg2png` via `src/img/14_svg.om`, `png2spv`, `spv-edit`, `encode`) + `omegapulsar-rec --spv`. |

---

## 5. Qualification Test Cases Matrix & Issue / Risk Register

### 5.1 Host & Static Gate Cases (`./build release-gate` + `./build test`)

| Case ID | Gate / Suite | What It Proves | Negative Control | Current Status |
|---|---|---|---|---|
| `H-01` | `RELEASE_GATE` | 17 governance checks (`omc` SHA, `LICENSE` SHA, `UNITS.tsv` 1:1, immutability, zero `/home/`) | 16/16 shadow-copy mutants must `FAIL` | `PASS` |
| `H-02` | `SPV_CODEC_TEST` + `MP4_READ_TEST` | Lossless SPV1 encode/decode + MP4 mux/verify round-trip | Corrupt/unreadable SPV1 exits non-zero (`VERIFY FAIL`) | `PASS` |
| `H-03` | `UI_OFFSCREEN_TEST` | 14 UI states (idle, Lunar/Darkroom themes, popups, Pro drawer, video, mask, step pills, I2V) | 0-stroke Masked Edit must refuse (`sd_build_req` fail) | `PASS` |
| `H-04` | `CLI_CONTRACT_TEST` | Arg validation (`--size`, `--steps`, `--pull`), zero `/home/` paths in all compiled binaries | Invalid `--size`/`--steps`/`--pull` exit non-zero | `PASS` |
| `H-05` | `AGENT_PIPE_TEST` + `MASK_EDIT_TEST` + `WORKER_IPC_TEST` | Local pipe IPC, feathered mask blend, worker TSV protocol | Missing model fails closed (`8/8` IPC checks) | `PASS` |
| `H-06` | `PIXEL_VERIFY_TEST` + `WEIGHT_SHA_TEST` | Pixel oracle bounds + weight SHA-256 verification | Corrupt/flat outputs & bad hashes rejected | `PASS` |
| `H-07` | `OS_CROSS_COMPILE_TEST` | Pure-Omega cross-compile & binary-magic check (`x86linux`, `a64linux`, `a64macos`) | Non-zero on invalid target (`3/3`) | `PASS` |
| `H-08` | `PURE_OMEGA_TEST` | Direct `sm_89` GPU GEMM (`0 ULP` error) + `Q8_0`/`Q4_K` GGUF matmul on RTX 4090 | Exact `max_err_u32_ulp=0` check | `PASS` |
| `H-09` | `UB_AUDIT_TEST` | 127 fail-closed boundary checks across CLI, UI/DRM/Rec, IPC, GGUF/Safetensors, media, QMDv3 | Every invalid input exits non-zero + writes 0 corrupt bytes | `PASS` |

### 5.2 Live GPU Qualification Cases (RTX 4090 — Phase 2 Step 5 Verified for `1.0.0`)

| Case ID | Model | Mode / Scenario | Verification Criterion | `1.0.0` Status |
|---|---|---|---|---|
| `G-01` | `flux3-klein` | Base `t2i` (`512²` & `1024²`, 4 steps, `cfg=1.0`) | Crisp output, `512²` `0.94s` warm / `3.02s` cold, `1024²` `2.99s` warm, `ZERO_XID`, `VISUALLY_VERIFIED` | `PASS` (`VISUALLY_VERIFIED`) |
| `G-02` | `flux3-klein` | `--ref` style/subject reference | Subject/style adherence, `ZERO_XID`, `VISUALLY_VERIFIED` | `PASS` (`VISUALLY_VERIFIED`) |
| `G-03` | `flux3-klein` | Masked Edit (`--init` + `--region`, feathered blend) | Unmasked region preserved (`pixel_verify --mask PASS`), masked region edited, `VISUALLY_VERIFIED` | `PASS` (`VISUALLY_VERIFIED`) |
| `G-04` | `flux3-klein` | Masked + Ref combined | Ref blended into mask cleanly (`pixel_verify --mask PASS`), `VISUALLY_VERIFIED` | `PASS` (`VISUALLY_VERIFIED`) |
| `G-05` | `flux3-klein` | Negative prompt + Auto-CFG (`1.0 → 2.5`) | A/B diff removes avoided concept, `VISUALLY_VERIFIED` | `PASS` (`VISUALLY_VERIFIED`) |
| `G-06` | `flux3-klein` | LoRA discovery + application (`models/lora/`) | Filtered `.safetensors`/`.gguf`, visible LoRA effect (`--lora` fail-closed parser `PASS` in `UB_AUDIT_TEST`) | `BLOCKED_HARDWARE` *(empty `models/lora/`)* |
| `G-07` | `ltx25-22b` | T2V & I2V (`spv` → `spv2mp4 --verify`) + 24 kHz stereo `.wav` | Temporal coherence, `3.41s` warm / `10.75s` cold, `VERIFY PASS`, `ZERO_XID`, `VISUALLY_VERIFIED` | `PASS` (`VISUALLY_VERIFIED`) |
| `G-08` | Mixed | Warm-VRAM multi-job soak (`flux3` ↔ `ltx25`, 10+ jobs) | Zero VRAM leak/drift, `ZERO_XID`, clean model reload & UI telemetry | `PASS` (`VISUALLY_VERIFIED`) |
| `G-09` | Static Tarball | Clean-host + `unshare --net` air-gap smoke (`7/7` binaries) | `ldd` 0 shared libs (`not a dynamic executable`), `0` local home-directory paths, zero network, UI `--offscreen` renders | `PASS` (`VISUALLY_VERIFIED`) |

### 5.3 Active Issue & Risk Register

Log every open defect or architectural debt here (and mirror permanent root causes into [docs/LESSONS.tsv](LESSONS.tsv) and failed runs into `evidence/FAILURE_LEDGER.tsv`):

| ID | Severity | Area | Description | Target Milestone | Status |
|---|---|---|---|---|---|
| `ISS-01` | `MAJOR` | Law 4 / GPU | Clean-commit `1.0.0` GPU qualification receipt `evidence/gpu-gate-a54806b.43cc17d33641.tsv` minted (`9/9` runnable `PASS` + `VISUALLY_VERIFIED`, `G-06` LoRA `BLOCKED_HARDWARE`, `G-08` 16-job soak `ZERO_XID`, `G-09` air-gap `PASS`, `6/6` Laws `PASS`) | `P2 Step 7 (1.0.0)` | `CLOSED` |
| `ISS-02` | `MAJOR` | Law 1 | Refresh `docs/LAWS-STATUS.tsv` (stale `0.8.0` rows still list old `libvulkan` link & pre-split SHA) | `M1 (0.8.1)` | `CLOSED` |
| `ISS-03` | `MINOR` | UI / Agent | Left Agent panel (`Ctrl+I`, `sp_emit_agent_left`) aligned with Lunar Bokeh, docked at `y=52`, + `FOC_AGENT` copy/paste | `Phase 1 (Step 2)` | `CLOSED` |
| `ISS-04` | `MAJOR` | Perf (`ltx25`) | `io-async-stage` + full-VRAM `ltx25-22b` DiT/VAE residency landed: cold `28.56s -> 10.62s` (`2.69x`), warm new-prompt `7.12s` (`4.01x`), warm same-prompt `3.32s` (`8.59x`), bit-exact SHA-256, `ZERO_XID` | `Phase 1 (Step 1)` | `CLOSED` |
| `ISS-05` | `MINOR` | Law 2 | Migrated `tools/report.om`, `tools/release_lock.om`, `tests/release_gate_test.om`, `tests/cross_compile_test.om`, and `tests/mock_pipe_worker.om` to 100% Pure `.om` (removed obsolete `.sh` wrappers; remaining external-OS `sh` harnesses explicitly scoped in `LAWS-STATUS.tsv`) | `Phase 1 (Step 4)` | `CLOSED` |
| `ISS-06` | `MINOR` | Law 3 | Completed formal fail-closed UB & negative-control audit across CLI/UI/DRM/Rec/IPC/GGUF/Safetensors/media/QMDv3 boundaries (`UB_AUDIT_TEST` `127/127` checks, zero corrupt output bytes) + froze `1.0.0` schemas in `ADR-0007` | `Phase 1 (Step 4)` | `CLOSED` |
| `ISS-07` | `INFO` | Air-Gap | Removed CLI `--pull`, `/usr/bin/curl`, and all `https://` URLs from compiled binaries (100% air-gapped) | `Phase 1 (Step 2)` | `CLOSED` |
| `ISS-08a` | `MAJOR` | Direct I/O | Direct zero-socket Linux display (`07_plat_drm.om`) + direct ALSA audio (`08_audio_alsa.om`, desktop PipeWire split to `08_audio_pulse.om`) + `./build ui-drm` (`./omegapulsar-drm` static ELF, `0` socket syscalls) | `Phase 1 (Step 3)` | `CLOSED` |
| `ISS-08b` | `INFO` | Post-1.0 | Standalone `omega-ui` extraction & macOS/Windows `plat/<os>/` + upstream PR to `omega-mv/ui/` | `Post-1.0 (1.1.0+)` | `DEFERRED` |
