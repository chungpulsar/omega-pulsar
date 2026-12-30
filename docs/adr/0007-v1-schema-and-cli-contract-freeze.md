# ADR-0007: `1.0.0` CLI, IPC & TSV Schema Contract Freeze

- **Status:** Accepted (2026-12-30 — frozen for `1.0.0`)
- **Owner:** OmegaPulsar maintainer
- **Location:** `docs/adr/0007-v1-schema-and-cli-contract-freeze.md`
- **Relation to settled records:** Follows [ADR-0001](0001-worker-ipc-and-gates.md) and [ADR-0003](0003-hardening-and-rc-milestones.md); amends [ADR-0004](0004-cross-platform-and-bridge.md) and [ADR-0006](0006-two-model-prompt-only-reset.md) (`tests/cross_compile_test.om`, `tests/release_gate_test.om`, `tools/report.om`, `tools/release_lock.om` migrated to 100% Pure Omega under `ISS-05`; fail-closed boundary audit completed under `ISS-06`).

## Context

Phase 1 of the `1.0.0` plan is complete:
1. Async `STAGE` DMA + full-VRAM `ltx25-22b` residency (`ISS-04`),
2. Air-gapped CLI (`--pull` and all network URLs removed, `ISS-07`) and Lunar Bokeh Agent dock (`ISS-03`),
3. Direct-to-kernel zero-socket Linux DRM/KMS + evdev + ALSA studio (`omegapulsar-drm`, `ISS-08a`) and Pure-Omega H.264 + AAC-LC scripted recorder (`omegapulsar-rec`),
4. 100% Pure-Omega core build/report/gate toolchain (`ISS-05`) and formal fail-closed UB boundary audit (`ISS-06`, `UB_AUDIT_TEST` `127` negative-control checks).

Before entering Phase 2 strict feature freeze and single final hardware qualification (`0.9.0` RC -> `1.0.0`), all public CLI flags, exit codes, line-delimited IPC wire protocols, and on-disk TSV schemas must be frozen so downstream local agents, scripts, and receipts have a permanent, non-breaking `1.0.0` contract.

## Decision

### 1. Frozen Binary CLI Contracts & Exit Codes

Every shipped binary is a 100% statically linked Pure-Omega ELF (`omc 2.1.4`, zero shared libraries, zero network sockets/URLs, zero local home-directory paths). Every invalid flag, missing option argument, out-of-range numeric parameter, or malformed input file **must fail closed** with a non-zero exit code and write **zero corrupt output bytes**.

#### 1.1 `omegapulsar` (Core Studio CLI, `--agent`, REPL & `--pipe`)
- **Flags:**
  - `--model <preset-or-path>` — Preset stem (`flux3-klein`, `ltx25-22b`), `.tsv` path, or `.gguf`/`.safetensors` file (magic-verified).
  - `--worker <path>` — Override GPU worker executable path.
  - `--size <WxH>` — `W` and `H` each `64..4096`, multiples of `64`, `W * H <= 9,437,184` px (default `512x512`).
  - `--steps <N>` — Integer `1..100`.
  - `--cfg <float>` — Decimal `0.0..30.0` (strict digits around optional `.`).
  - `--seed <N>` — Integer `0..2147483647` (random from `/dev/urandom` if omitted).
  - `--n <N>` — Batch count `1..16` (default `1`).
  - `--neg <text>` — Negative prompt text (tabs/newlines sanitized to spaces).
  - `--lora <name-or-path[:weight]>` — Resolves readable `.safetensors`/`.gguf` file directly or under `models/lora/`; optional `:weight` strictly in `-10.0..10.0`.
  - `--ref <png>` — Reference PNG image (`>= 57` bytes, verified 8-byte PNG signature + `IHDR`; one-shot mode).
  - `--init <png>` — Source PNG image for img2img, 2x upscale, masked edit, or I2V (`>= 57` bytes, verified PNG signature + `IHDR`).
  - `--mask <png|region:x,y,w,h>` — Mask PNG file or rectangle (`x,y` in `0..4096`, `w,h` in `1..4096`; requires `--init`; mutually exclusive with `--region`).
  - `--region <x,y,w,h>` — Shorthand for `--mask region:x,y,w,h` (`w >= 1`, `h >= 1`; requires `--init`).
  - `--strength <float>` — Decimal `0.0..1.0` (requires `--init`; defaults to `0.95` masked, `0.75` unmasked).
  - `--video`, `--frames <1..256>`, `--fps <1..60>`, `--audio` — Video & stereo 24 kHz WAV generation controls.
  - `--models` — Emit sorted plain-text `model <id>` blocks from `models/*.tsv` and exit `0`.
  - `--recipe <id|last>` — Emit saved recipe block from `recipes.tsv` and exit `0` (`1` if not found).
  - `--notes`, `--note-done <id>` — Read or clear pending UI fix notes in `notes.txt`.
  - `--agent` — Machine-readable plain-text key-value stdout blocks (`error\nmessage <reason>` on refusal).
  - `--pipe` — Warm-VRAM line-delimited stdin/stdout session protocol.
  - `--debug` — Emit UTC microsecond worker stage timestamps on `stderr` (also enabled via `OMEGAPULSAR_DEBUG=1`).
  - `--version` / `-V`, `--help` / `-h`, `--` (end-of-options separator), `["<prompt>"]` (non-empty, non-whitespace in one-shot mode).
  - **Permanently removed:** `--pull` (100% air-gapped binary; unknown single- or double-dash flags fail closed).
- **Exit Codes:** `0` success; `1` validation, preset, I/O, or worker refusal; `101..114` Omega runtime safety traps.

#### 1.2 `omegapulsar-ui` (Desktop Wayland Studio UI)
- **Flags:** `--version` / `-V`, `--help` / `-h`, `--font <ttf>`, `--dir <studio_dir>`, `[path]`.
- **Exit Codes:** `0` clean exit / `--version` / `--help`; `1` Wayland display or runtime error; `2` unknown/incomplete CLI option or invalid `--font`/`--dir`.

#### 1.3 `omegapulsar-drm` (Zero-Socket Direct Linux DRM/KMS + evdev + ALSA Studio UI)
- **Flags:** `--version` / `-V`, `--help` / `-h`, `--offscreen`, `--font <ttf>`, `--dir <studio_dir>`, `[path]`.
- **Exit Codes:** `0` clean exit / `--offscreen` self-test pass / `--version` / `--help`; `1` DRM/KMS master or scanout error; `2` unknown/incomplete CLI option or invalid `--font`/`--dir`.
- **Invariant:** Zero `SYS_SOCKET` (`41`) and zero `SYS_CONNECT` (`42`) machine instructions in the compiled ELF (`CLI_CONTRACT_TEST`).

#### 1.4 `omegapulsar-rec` (Scripted Offscreen H.264 + AAC-LC MP4 Recorder)
- **Flags:** `--version` / `-V`, `--help` / `-h`, `--script <demo.tsv>`, `--out <clip.mp4>`, `--size <WxH>` (`320..1920 x 240..1080`, even `W` and even `H`), `--fps <1..60>`, `--dir <studio_dir>`, `--font <ttf>`.
- **Script Commands:** `BANNER <text>`, `EXEC [ms] <cmd>`, `TERM_CLEAR`, `MODEL <preset>`, `PROMPT <text>`, `TYPE <text>`, `OPEN <path>`, `AUDIO <wav>`, `GEN`, `HOLD <0..300000>`, `PLAY <0..300000>`, `QUIT` (`#` comments and blank lines ignored; unknown commands fail closed).
- **Exit Codes:** `0` MP4 written / `--version` / `--help`; `1` script, audio, frame, or MP4 write failure (zero corrupt output bytes); `2` unknown/invalid CLI option.

#### 1.5 `bin/spv2mp4` (SPV1 + WAV -> ISO BMFF H.264 + FLAC Muxer & `oMGa` Verifier)
- **Flags:** `--version` / `-V`, `--help` / `-h`, `<input.spv> [output.mp4]`, `--verify <file.mp4>`.
- **Exit Codes:** `0` muxed MP4 written or `VERIFY PASS` / `--version` / `--help`; `1` unreadable/corrupt SPV1 or companion WAV, or `VERIFY FAIL` on 1-bit `mdat`/`oMGa` mismatch (zero corrupt output bytes); `2` usage or unknown CLI option.

---

### 2. Frozen Line-Delimited IPC Wire Protocols

#### 2.1 CLI `--agent` Plain-Text Output Blocks (`stdout`)
- Zero-punctuation `<key> <value>\n` lines grouped into blocks separated by `\n\n`:
  - `--models`: `model <id>\n[steps <N>\n][cfg <F>\n][sampler <S>\n][max_w <W>\n][max_h <H>\n][max_frames <F>\n]`
  - `--recipe <id>`: `recipe <id>\nmodel <m>\nsize <WxH>\nsteps <N>\ncfg <F>\nsampler <S>\nseed <Z>\nms <T>\npath <rel_path>\n[ref ...][neg ...][lora ...][ts ...][init ...][mask ...][strength ...]prompt <text>\n`
  - Generation success: `result <id>\npath <out/NNNN.ext>\nseed <Z>\nms <T>\n`
  - Any error under `--agent`: `error\nmessage <reason>\n` on `stdout` with exit code `1`.

#### 2.2 CLI `--pipe` Warm-VRAM Session Protocol (`stdin` / `stdout`)
1. Startup handshake: emits `READY\n` on `stdout` once the worker is live.
2. Input (`stdin`, one line per command or prompt):
   - `:model <preset-or-path>`, `:size <WxH>`, `:steps <1..100>`, `:cfg <0.0..30.0>`, `:seed <N|random>`, `:n <1..16>`
   - `:neg [text]`, `:lora [spec]`, `:ref [png]`, `:init [png]`, `:mask [png|region:x,y,w,h]`, `:strength [0.0..1.0]` (empty argument clears optional state)
   - `quit` / `exit` (clean worker shutdown and exit `0`)
   - Any non-blank line not starting with `:` executes one generation job (or batch `1..n`).
3. Output (`stdout`):
   - Optional telemetry/progress lines: `VRAM <alloc_mib> <total_mib>\n`, `PROG <step> <steps>\n`
   - Job completion: `OK\t<id4>\t<out/NNNN.ext>\t<ms>\t<seed>\n`
   - Recoverable command/job refusal: `ERR <reason>\n`

#### 2.3 GPU Worker TSV Protocol (`bin/omega-flux3-worker`, `bin/omega-ltx25-worker`)
- **Startup argv (`key=value`):** `diffusion_model_path=<gguf>`, `llm_path=<gguf>`, `vae_path=<safetensors>`, optional `audio_vae_path=<safetensors>`, `model_path=`, `t5xxl_path=`, `debug=1`.
- **Handshake:** `READY\n` on `stdout`.
- **Request line (`stdin`, `\t`-delimited, single `\n`-terminated):**
  - 9-column base request (`>= 8` tabs):
    `out_path\tw\th\tsteps\tcfg\tseed\tsampler\tref_path\tprompt\n`
  - 10+-column extended request:
    `out_path\tw\th\tsteps\tcfg\tseed\tsampler\tref_path\tneg_prompt\tprompt\tlora_spec[\tinit_path\tmask_spec\tstrength | \tkind=vid\tframes=<1..256>\tfps=<1..60>\taudio=<0|1>[\tinit=<png>]]\n`
  - Shutdown: `quit\n` (or `EOF`).
- **Validation (`src/gpu/worker_io.om`):** `w,h` in `64..4096` (multiples of `16`, `w*h <= 9,437,184`), `steps` in `1..100`, `cfg` in `0.0..30.0`, `seed <= 2147483647`, non-empty `out_path` (`<= 510` B), and non-whitespace `prompt` unless `init` is present; optional per-job state resets cleanly on every line (`WORKER_IPC_TEST`).
- **Response lines (`stdout`):** `VRAM <alloc_mib> <total_mib>\n`, `PROG <cur> <tot>\n`, terminal `OK\n` or `ERR <reason>\n`.

#### 2.4 Local UI Agent Pipe Protocol (`bin/agent-worker`)
- **UI -> Agent (`stdin`):** `CTX\tmode=<img|vid>\tmask=<0|1>\nUSER\t<user_text>\n`
- **Agent -> UI (`stdout`):** Zero or more `TEXT\t<reply_line>\n`, optional `ACT\t<gen|edit|animate>\t<prompt>\n`, terminated by `DONE\n`. EOF/crash closes pipe FDs and clears `g_ag_busy` without spinning.

---

### 3. Frozen TSV Schemas (`1.0.0`)

| File / Glob | Delimiter & Header | Exact Frozen Columns / Keys | Owning Gate |
|---|---|---|---|
| `recipes.tsv` | `\t`, header row on creation | `id` (`0001..9999`), `model`, `width`, `height`, `steps`, `cfg`, `seed`, `path` (`out/NNNN.ext`), `duration_ms`, `prompt`, `ref_path`, `sampler`, `neg`, `lora`, `ts` (UTC ISO-8601 `YYYY-MM-DDTHH:MM:SSZ`), plus optional edit triad `init`, `mask`, `strength`. Paths are strictly studio-relative (no leading `/` or `..`). | `CLI_CONTRACT_TEST` |
| `models/*.tsv` | `key\tvalue` (`#` comments) | `kind` (`img`\|`vid`), `model`, `diffusion` (`diffusion_model`), `llm`, `llm_vision`, `clip_l`, `clip_g`, `t5xxl`, `vae`, `taesd`, `audio_vae`, `steps` (`1..100`), `cfg` (`0.0..30.0`), `sampler`, `max_w` (`64..4096`), `max_h` (`64..4096`), `max_frames` (`1..256`), `note`. | `RELEASE_GATE` + `CLI_CONTRACT_TEST` |
| `src/UNITS.tsv` | `\t`, header `unit\trole\towning_gate` | 3 non-empty columns; strict 1:1 bijection with every `src/**/*.om` file on disk (forward & reverse audited). | `RELEASE_GATE` |
| `release/CURRENT.tsv` | `key\tvalue`, header `key\tvalue` | Required keys: `release_version`, `omc_version`, `omc_sha256` (64-hex), `cli_version_line`, `license_sha256` (64-hex), `presets`, `required_gates`. | `RELEASE_GATE` |
| `evidence/gpu-gate-<sha>.<12hex>.tsv` | `\t`, append-only (`dirty=0`) | Metadata rows (`git_head`, `dirty`, `suite`, `timestamp_utc`), column header `record_type\tid\tverdict\tbytes\tsha256\tartifact`, case rows `case\t<id>\t<PASS\|FAIL\|NOT_RUN\|BLOCKED_HARDWARE\|BLOCKED_OPERATOR\|MISSING_IMPLEMENTATION\|VISUALLY_VERIFIED>\t<bytes>\t<64hex\|none>\t<filename>`. | `RELEASE_LOCK` + `tools/report.om` |
| `evidence/FAILURE_LEDGER.tsv` | `\t`, append-only | Header `timestamp_utc\tgit_head\tverdict\tfails\treceipt`; rows record `ADMIT` (`fails=0`) or `REJECT` (`fails>0`). | `PRE_COMMIT_AND_CI` |
| `docs/LESSONS.tsv` | `\t`, header row | 4 non-empty columns: `lesson_id\tdefect_class\tpositive_gate\tnegative_mutant`; every `positive_gate` verified to exist in `build.om`, `tests/`, `tools/`, or `.github/workflows/`. | `RELEASE_GATE` |
| `docs/LAWS-STATUS.tsv` | `\t`, header row | 5 non-empty columns: `timestamp_utc\tgit_head\tlaw\tstatus\treason` tracking Drake's Six Pillars. | `RELEASE_GATE` |

## Ordering Rules

- Any post-`1.0.0` (`1.1.0+`) addition to CLI flags or TSV columns must be strictly backward-compatible (append-only optional columns/flags) or accompanied by a superseding ADR and major schema version bump.
- Breaking changes to any contract frozen in this ADR are prohibited during Phase 2 (`0.9.0` RC -> `1.0.0`).

## Consequences

- `RELEASE_GATE` (`tests/release_gate.om` + `tests/release_gate_test.om`), `CLI_CONTRACT_TEST` (`tests/cli_contract_test.om`), `AGENT_PIPE_TEST` (`tests/agent_pipe_test.om`), `WORKER_IPC_TEST` (`tests/worker_ipc_test.om`), and `UB_AUDIT_TEST` (`tests/ub_audit_test.om`, `127` negative-control checks) enforce these frozen boundaries in 100% Pure Omega on every `./build release-gate` and `./build test` run.
