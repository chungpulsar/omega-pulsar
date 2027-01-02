# Contributing to OmegaPulsar

OmegaPulsar is a **100% clean-room MIT Pure Omega** local media studio. Every contribution must keep the repository zero-dependency, deterministic, air-gapped, and verifiable.

---

## Non-Negotiable Architecture Rules

1. **100% Pure Omega (`0 Python`, `0 C/C++`, `0 Rust`, `0 libc`, `0 CUDA`, `0 Vulkan`, `0 .sh`, `0 Makefile`):**
   - The only build dependency is the pinned Omega compiler (`omc 2.1.7`, `sha256: e0589639a33a7f3abefa8d7de56f1b1ae548695a33b21530be8d82e488907ec9`).
   - Do not add `.py`, `.c`, `.cpp`, `.rs`, `.sh`, `Makefile`, or external runtime scripts. Offline weight converters, hooks, and format tools belong in Pure Omega (or an external repo), never Python or shell scripts in this tree.
2. **Air-Gapped Static Binaries:**
   - Compiled binaries must never embed URLs, `/usr/bin/curl`, or network calls, and must never contain local `/home/` paths.
3. **Register Every New `.om` Module in `src/UNITS.tsv`:**
   - `./build release-gate` verifies that every `src/**/*.om` file is registered in `src/UNITS.tsv` with its clean-room MIT provenance.
4. **Keep `LICENSE`, `omc` Pin, and `evidence/` Receipts Immutable:**
   - Never edit, rename, or delete existing receipts under `evidence/`. New GPU receipts must be minted on a clean commit (`dirty=0`).
5. **Every New Gate Needs a Negative-Control Mutant:**
   - When adding a test or invariant, include a negative-control mutant that deterministically fails the gate so we know the check has real teeth.

---

## Local Verification Checklist (Required Before Opening a PR)

```bash
# 1. Governance & negative-control self-test (17 checks + 16 mutants)
./build release-gate

# 2. Build all binaries & run full host test suite
./build all && ./build ui-drm && ./build ui-rec && ./build gpu-workers
./build test

# 3. If you touched GPU code and have an NVIDIA Ada (sm_89) GPU:
./build test-gpu
```

### Reporting Verification Verdicts
Use only the strict verdict words in PR descriptions and comments:
- `PASS` / `FAIL` / `NOT_RUN` / `BLOCKED_HARDWARE` / `BLOCKED_OPERATOR` / `MISSING_IMPLEMENTATION`
- Use `VISUALLY_VERIFIED` only after directly inspecting rendered PNG/MP4 output.
- Never report host test passes (`./build test`) as GPU silicon qualification (`./build test-gpu`).

---

## Adding a New Model Worker

The cleanest way to add a new model architecture without touching core CLI or UI internals is:
1. Build a standalone static Pure-Omega worker binary (e.g. `bin/omega-<model>-worker`) implementing the OmegaPulsar TSV pipe protocol (`READY`, `PROG <cur> <tot>`, `VRAM <allocMb> <totMb>`, `OK`, `ERR <reason>`).
2. Add a preset file `models/<model>.tsv` setting `worker	bin/omega-<model>-worker`.
3. Register all new `.om` source modules in `src/UNITS.tsv` and add a host + mutant test target to `build.om`.

---

## Community Channels & Issue Forms

- **[GitHub Discussions](https://github.com/chungpulsar/omega-pulsar/discussions):** Ask questions, share renders, or coordinate GPU/OS bring-up before opening a large PR.
- **Hardware Test Report (`.github/ISSUE_TEMPLATE/hardware-report.yml`):** Use the [Hardware Test Report](https://github.com/chungpulsar/omega-pulsar/issues/new?template=hardware-report.yml) form to submit GPU, OS, or WSL2 test results.
- **Model / Music Preset Request (`.github/ISSUE_TEMPLATE/model-request.yml`):** Use the [Model / Music Preset Request](https://github.com/chungpulsar/omega-pulsar/issues/new?template=model-request.yml) form to propose new image, video, music/audio, or upscaler workers.

---

## Commit Hygiene

- Install the Pure-Omega static ELF pre-commit hook (`0` `.sh` scripts) via `tools/install_hooks.om`:
  ```bash
  ./omc-x86_64 --target x86linux --out /tmp/install_hooks < tools/install_hooks.om && /tmp/install_hooks
  ```
- Small, atomic, single-concern commits: `<type>(<scope>): <summary>` (e.g., `feat(gpu): add 8-16 GB streaming for FLUX.3`).
- Run `git diff --cached --check` (zero whitespace errors) and commit with `TZ=UTC`.
