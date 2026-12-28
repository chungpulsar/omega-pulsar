# ADR-0004: Cross-Platform Portability (`x86linux` / `a64linux` / `a64macos`) & `omega-pulsar` `--pipe` Bridge

- **Status:** Accepted (2026-12-28)
- **Owner:** OmegaPulsar maintainer
- **Location:** `docs/adr/0004-cross-platform-and-bridge.md`
- **Relation to settled records:** Follows ADR-0001 (worker IPC & gates), ADR-0002 (staged release & hardware contract), and ADR-0003 (hardening & RC milestones).

## Context

OmegaPulsar's primary GPU studio targets Linux Vulkan 1.1 (`x86linux`, qualified on NVIDIA RTX 4090). However, coding agents, `omega-pulsar` orchestrators, and developers routinely run on Linux ARM64 servers (`a64linux`), Apple Silicon MacBooks (`a64macos`), and non-Wayland hosts (macOS, Windows, BSD, and mobile browsers). Previously:

1. `src/01_rt.om` and `src/img/01_io.om` hardcoded `target x86linux` on line 1, causing `omc --target a64linux` / `--target a64macos` to emit x86-64 binaries silently.
2. Ten Linux-only host words (`cwd`, `waitpid`, `dupfd`, `pipefds`, `fork`, `execprog`, `execenv`, `faccess`, `prlimit`, `getdnts`) were called directly inside `src/04..08`, blocking `a64macos` Mach-O compilation under pinned `omc 2.1.0`.
3. Invalid `--pipe` colon commands (such as empty `:model`, invalid `:size`/`:steps`/`:cfg`/`:seed`/`:n`, malformed `:mask region:...`, or unknown `:cmd`) wrote diagnostics to stderr or plain text instead of fail-closed `ERR <reason>\n` responses on stdout.

## Decision

1. **Tri-Target `omc 2.1.0` Portability (`x86linux`, `a64linux`, `a64macos`):**
   - `omegapulsar` (CLI) and `bin/spv2mp4` (media muxer/verifier) MUST compile cleanly from the same 100% clean-room MIT Pure-Omega sources using pinned `omc-x86_64` (`2.1.0`) for all three targets:
     - `x86linux` (`ELF 64-bit LSB executable, x86-64`)
     - `a64linux` (`ELF 64-bit LSB executable, ARM aarch64`)
     - `a64macos` (`Mach-O 64-bit arm64 executable`)
   - OS-specific host calls in `omegapulsar` live exclusively behind thin shims in `src/os/00_linux.om` (Linux `x86linux` / `a64linux`) and `src/os/00_macos.om` (`a64macos`, using `fopen`/`fclose`/`envread` where available and failing closed with `-38` (`-ENOSYS`) for Linux-only process/directory host words until `omc` adds native Darwin syscalls).
   - Every file under `src/os/` is registered in `src/UNITS.tsv` and gated by `OS_CROSS_COMPILE_TEST` (`tests/test_cross_compile.sh`, wired into `./build test`).
   - For non-Wayland desktops and mobile devices (macOS, Windows, BSD, iPad/Mobile), `omegapulsar-ui` provides an **opt-in** `--serve [port]` RGBA framebuffer display transport (`src/ui/05_plat_web.om`); normal invocation opens zero listening sockets and retains native Linux Wayland (`src/ui/06_plat_wayland.om`) as the default.

2. **Hardware-Tiered Inference:**
   - **Tier 1 (GPU Qualified):** Linux Vulkan 1.1 + SPIR-V 1.3 workers (`bin/omega-{vk,flux3,wan22,ltx25}-worker`), qualified on NVIDIA RTX 4090 (`24564 MiB`).
   - **Tier 2 (Offline CPU Fallback):** Pure-Omega CPU worker (`bin/omega-sd-worker`, built via `./build cpu-worker`) for GPU-less Linux hosts. Never silently substituted for a requested GPU worker without explicit fallback configuration.
   - **Tier 3 (Remote SSH `--pipe` Bridge):** Low-spec hosts, Apple Silicon MacBooks, and `omega-pulsar` orchestrators drive a warm-VRAM Tier-1 Linux GPU studio over SSH stdio (`ssh <gpu-host> './omegapulsar --pipe --model <id>'`) with zero HTTP/REST daemon exposure.

3. **Frozen `--pipe` Contract for `omega-pulsar`:**
   - Startup prints `READY\n` on stdout once the worker is warm and ready.
   - One command or prompt per line on stdin; responses on stdout are strictly line-delimited:
     - `PROG <step> <steps>\n`
     - `OK\t<id>\t<path>\t<ms>\t<seed>\n`
     - `ERR <reason>\n`
   - Warm-VRAM session commands (sending with no argument clears optional state for `:ref`, `:init`, `:mask`, `:strength`, `:neg`, `:lora`):
     - `:model <id>` (switches worker/model in-session; preserves current warm worker if invalid and emits `ERR model not found or invalid\n`)
     - `:size WxH`, `:steps N`, `:cfg F`, `:seed <N|random>`, `:n N`
     - `:neg [text]`, `:lora [name[:weight]]`, `:ref [path]`
     - `:init [path]`, `:mask [path|region:x,y,w,h]`, `:strength [0.0..1.0]`
     - `quit` (cleanly stops worker and exits `0`)
   - **Fail-Closed Rule:** Every invalid `--pipe` command MUST emit `ERR <reason>\n` on stdout, leave prior valid model/settings intact (or clear the rejected optional field), and write zero corrupt output files.

## Ordering Rules

- `OS_CROSS_COMPILE_TEST` (including `x86linux` positive + negative controls, `a64linux` ELF magic, `a64macos` Mach-O magic, and an invalid-target negative control) MUST pass inside `./build test` before any cross-platform release artifact is packaged.
- `AGENT_PIPE_TEST` MUST verify both the UI right-panel agent protocol and the `--pipe` fail-closed `ERR` + state-clear contract without requiring GPU hardware or multi-GB model weights.

## Consequences

- `omegapulsar` and `bin/spv2mp4` remain 100% clean-room MIT Pure-Omega with zero external toolchains (`omc-x86_64` 2.1.0 only).
- `src/UNITS.tsv` tracks `src/os/00_linux.om` and `src/os/00_macos.om` under `OS_CROSS_COMPILE_TEST`.
- No `evidence/` files or `0.7.0` video workers (`wan22_*`, `ltx25_*`) are modified by this foundation slice.
