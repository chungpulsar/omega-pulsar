# Review Lessons

Complete Day-0 to Today corrective-action ledger following the `omega-mv` 4-column discipline.
Before tagging or pushing any release, run `./build release-gate`, `./build test`, and (for GPU/model changes) `./build test-gpu` + direct visual inspection. Interrupted commands have no passing result. Never substitute a targeted check for the full suite.

---

## Era 1: Studio Foundations (`cb7dac5 -> addee49`, `v0.0.1 -> 0.3.1`)

| Round / Commit | Finding kind | Why author or checks missed it | Corrective action |
|---|---|---|---|
| `9719e4a`, `d7a6130` | Silent read failure & `O(N)` `:history` / ID lookup on large `recipes.tsv`. | Full-file reads ignored short/error returns and scaled linearly with history length. | Tail-read last 128 KiB via `fseek` (`O(1)` next-ID) and check signed `read()` errors explicitly. |
| `f17b8a8` | Vulkan shader cache leaked into `~/.cache`. | Driver defaulted to host user cache, breaking workspace self-containment. | Isolated Vulkan shader cache inside `./cache`. |
| `8f0e708` | Blurry UI on HiDPI displays. | Window creation omitted HiDPI scaling flag. | Enabled HiDPI scaling and embedded `0079` window icon. |
| `ecf2daf` | Startup `steps`/`cfg` desync between inspector and active preset. | UI initialized hardcoded defaults instead of reading `models/*.tsv` on launch. | Synced startup inspector values from active `.tsv` preset. |
| `d8cbe73`, `3380af7` | High-res OOM and hard seams on masked edits. | No automatic VAE tiling > 4 MP, no 9.44 MP cap, and raw rectangular paste left visible borders. | Auto-enabled VAE tiling > 4 MP, enforced `9,437,184` px cap, added crop-to-mask + 12 px feathered blend + seam color matching. |

---

## Era 2: Pure-Omega Wayland UI, Video & CI (`da60d94 -> 16bbc30`, `0.4.0 -> 0.5.0`)

| Round / Commit | Finding kind | Why author or checks missed it | Corrective action |
|---|---|---|---|
| `f6c7b43` | Corrupt model files crashed workers, dumped huge core files, and leaked absolute paths into `recipes.tsv`. | Unchecked model headers, unlimited core dumps, and raw absolute path logging. | Added model header guard, core dump `rlimit`, and relative recipe paths. |
| `14eb478`, `16bbc30` | Release CI failed on SemVer tag push and fresh `git clone` had zero model presets. | Workflow tag glob missed `0.5.0`, and `models/*.tsv` presets were untracked in git. | Fixed tag glob + `workflow_dispatch`; tracked lightweight `models/*.tsv` presets and verified in `release_gate.om`. |

---

## Era 3: 100% Pure-Omega Vulkan 1.1 / SPIR-V 1.3 Rewrite (`e0033dd -> 82c4fd6`)

| Round / Commit | Finding kind | Why author or checks missed it | Corrective action |
|---|---|---|---|
| `e0033dd`, `2e7742a` | **GPU hang** in `sdxl_vk.om` GroupNorm (`sx_gn_silu`). | Dispatched with mismatched push-constant count and workgroup size (`gx`) without pre-dispatch validation. | Unified GroupNorm into 8-PC `vko_groupnorm` (`gx=32`) and added fail-fast dispatch guards in `vk_rt.om` / `vk_ops.om`. |
| `2e7742a` | 6-PC vs 10-PC `im2col3x3` push-constant mismatch across workers. | `wan22_vae.om`, `ltx25_audio.om`, and `sdxl_vk.om` duplicated incompatible push-constant layouts. | Consolidated into one shared 10-PC `vko_im2col3x3` in `vk_ops.om`. |
| `2e7742a` | `sdxl_vk.om` `exit 104` on 1D bias `[10240]` and `SIGSEGV` during weight upload. | Loop used `bound 8192`; `dm_upload_f32` uploaded while a Vulkan command buffer was still open. | Bumped to `bound 12288`, added `vko_flush` before uploads, 16 MiB staging + 65,536-entry `F16->BF16` LUT. |
| `2e7742a` | CLIP BPE hash table hit `bound 64` (`exit 104`). | Linear probing clustered densely across 48,894 merges. | Switched to top-bit Knuth hash (`shr mul key 2654435761 15`) + `bound 1024`. |
| `62c0d70` | Minimal Linux containers crashed UI with `exit 103` when `g_ttf_ok == 0`. | Fallback bitmap font `t_font` had 89 glyphs (`1424 B`), while `fb_char8` indexed up to 90 (`'y'`/`'z'`). | Added bounds guard in `02_font_raster.om` and 4-distro minimal container CI (`ubuntu`, `debian`, `rockylinux`, `alpine`). |
| `2e7742a` | Non-MIT (`LicenseRef-SRCL-1.3`) license contamination from unused `src/gpu/sdxl/`. | Leftover third-party files remained in tree without an automated license gate. | Deleted unused `src/gpu/sdxl/`; added `LicenseRef-SRCL` detection + `LICENSE` SHA-256 check + negative-control mutant in `release_gate.om`. |
| `82c4fd6` rollback | Premature `1.0.0` public release before visual verification. | Relied on `RC=0` and file size without pixel invariants, negative-control mutants, or visual inspection. | Rolled `public` (`16bbc30`) and `omegapulsar.com` (`0188e2a`) back to `0.5.0`; built 5-pillar governance + `./build test-gpu` + mandatory visual gate. |

---

## Era 4: Post-1.0.0 Visual Verification & Studio Controls (`82c4fd6 -> 17238f5`)

| Round / Commit | Finding kind | Why author or checks missed it | Corrective action |
|---|---|---|---|
| `17238f5` | Plain `txt2img` ran silently on empty prompt (`""`) on `sdxl-turbo`, `wan22`, and `ltx25`. | `05_worker.om` put `prompt` in col 8 when `ext_f == 0`, while `worker_io.om` only read col 9 and never rejected `""`. | Fixed col 8/9 parsing + added fail-closed `wio_validate_req` + `WORKER_IPC_TEST` (9-col, 10-col, empty-prompt refusal, warm-VRAM state-bleed check). |
| `17238f5` | `Upscale 2x` failed in UI with *"Paint a mask on the image first"*. | Overloaded boolean `is_edit` (`1`) for both masked edit and unmasked upscale; no offscreen UI test clicked `Upscale 2x` with 0 strokes. | Split `is_edit` into 3-state enum (`0/1/2`); added positive (`Upscale 2x` 0 strokes) + negative (`Masked Edit` 0 strokes) checks in `UI_OFFSCREEN_TEST`. |
| `17238f5` | `2x` Upscale looked ghosted, then darkened with stripes, and capped at 2048. | Old path alpha-blended 35% of an unrelated random-noise gen; `me_catmull` had a prefix `add`/`sub` sign slip; fixed PNG buffer capped at 2048. | Pure-Omega Catmull-Rom bicubic + 3×3 unsharp mask up to 9.4 MP (`4096×4096`) with dynamic `enlarge` PNG buffers; added `MASK_EDIT_TEST` + `PIXEL_VERIFY_TEST`. |
| `17238f5` | Flux2 VAE Encoder inverted green to purple. | Paired-BF16 `im2col3x3` computed `Cin >> 1`; odd `Cin = 3` truncated to 2 channels, dropping Blue. | Padded `encoder.conv_in` `Cin: 3 -> 4` with zero 4th channel; added RGB checks in `PIXEL_VERIFY_TEST`. |
| `17238f5` | `flux3-klein` failed at `1024×1024` and lacked step progress. | `bound 64` hit on `524288/8192 = 64`; `F3_M_EIMG..FINAL` overlapped `F3_W_UPD`; worker omitted `PROG`. | Bumped to `bound 256`, moved `F3_M_*` to `0x50800000..0x50860000`, added `fw_emit_prog`. |
| `17238f5` | `flux3-klein` `--ref` copied reference verbatim with a grey border. | Clean reference tokens (`nRef`) were modulated with noisy `t = sCur` instead of `t = 0`. | Added zero-timestep `F3_M_EIMG0`/`SIMG0` and 3-segment AdaLN (`target`, `ref`, `txt`). |
| `17238f5` | `sdxl-turbo` produced harsh cartoon outlines and off-prompt output. | Hand-typed sigmas 40–62% too high; CLIP-G padded with `49407` instead of `0`, skipped layer 31, `text_projection`, BPE punctuation, and VAE `mid.attn_1`; `1024×1024` `sxDec` OOB. | Derived exact `scaled_linear` trailing sigmas (`14.61->4.08->1.61->0.69->0`), wired CLIP-G `<pad>=0`, layer 31, `text_projection`, BPE punctuation, VAE `mid.attn_1`, and `<= 512` internal decode. |
| `17238f5` | Video I2V (`wan22`, `ltx25`) ignored `--init`. | Video workers did not parse `init=<png>` or anchor frame 0. | Added `init=` parsing in `worker_io.om` and `spvo_load_init` frame-0 anchoring in `spv_out.om`. |
| `17238f5` | LTX-2.5 3D VAE produced a 4×4 RGB rainbow checkerboard & overflowed 512 MiB WORK. | Used nearest-neighbor `upsample2x` instead of 3D/2D/1D Depth-to-Space (`4096 -> 512`), transposed `unpatchify`, causal padding on non-causal decoder, full-volume `im2col`, missing per-channel stats. | Added `emit_vid_depth_to_space`, non-causal symmetric replicate padding, single-frame chunked `im2col3d`, `px*4+py` unpatchify, and `per_channel_statistics` denorm. |
| `17238f5` | `Text file busy` rebuilding workers while UI open. | `build.om` overwrote `bin/omega-*-worker` in place. | Atomic `.new -> chmod 0755 -> mv -f` worker installation in `build.om`. |

---

## Era 5: Strict Governance & Self-Audits (`4d19f11 -> HEAD`)

| Round / Commit | Finding kind | Why author or checks missed it | Corrective action |
|---|---|---|---|
| `4d19f11` | Local path link leaked into `docs/adr/0001-worker-ipc-and-gates.md` during drafting. | ADR was not initially scanned by `release_gate.om`. | Replaced with relative path; added ADR + Handbook local-path checks and mutants M12/M14 in `test_release_gate.sh`. |
| Post-`4d19f11` | `pixel_verify.om` hit `error 19` (passing global array as arg) and `RC=103` (writing `g_rgba` pool before `enlarge`). | Global pools cannot be passed as args (`error 19`) and start at length `0`. | Accessed globals directly, called `enlarge g_rgba 65536` in self-test, and documented both rules in `docs/OM-CODING-GUIDE.md`. |
| `SM4-A` | `flux3-klein` `--ref` and `mask+ref` rendered washed-out white haze stuck in the original snow layout. | `flux3_vk.om` reused `emb_in.image`, `content_mode_blocks.image.0..4`, and `early/single_stream_modulations.image` for ref tokens instead of inspecting the GGUF `image_cond` stream tensors; automated `pixel_verify --nonflat` passed on hazy output. | Inspected GGUF header, wired 3-stream `emb_in.image_cond`, `content_mode_blocks.image_cond.0..4`, and `early/single_stream_modulations.image_cond` with fail-closed tensor lookups; visually verified `02_f3_ref` and `04_f3_mask_ref` (`8/8` stills `VISUALLY_VERIFIED`). |
| `SM4-B` | GPU debugging agent burned ~549 steps and hung for 1 hour with zero shipped output. | Uncapped open-ended debugging prompt with no checkpoint budget, plus invoking stdin-reading `sp_vk_link` with positional args instead of `< in > out` and no command timeout (`NotificationTimeoutSeconds` / `timeout 120s`). | Enforce hard timeouts (`timeout 120s` + `NotificationTimeoutSeconds`) and explicit `< in > out` or `</dev/null` on every probe/build command; cap debugging subagents to ~20-tool-call checkpoints requiring a root-cause report before implementing new subsystems. |
| `SM4-B` | Interactive `--serve` UI felt slow and visually rough despite passing all offscreen hash gates. | Offscreen `UI_OFFSCREEN_TEST` verified deterministic pixel hashes (`RC=0`) without measuring real frame latency (`ms/frame`) or interactive visual craft (streaming uncompressed multi-MB RGBA over `Connection: close` HTTP + 5x7 bitmap text). | Never treat offscreen `RC=0` as UX qualification; require measured interactive frame latency (`<33 ms` / `>=30 FPS`), real TTF/HiDPI typography or client GPU (WebGL2/Wayland `wl_shm`) rendering, and avoid duplicating studio repos when a native tab/module fits cleanly. |
