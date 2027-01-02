# OmegaPulsar Engineering Handbook

Complete, self-contained operational handbook for OmegaPulsar's planning, architecture, implementation, hostile review, mutation testing, immutable receipts, automated reporting, and release governance.

This handbook adapts **100% of the engineering and verification disciplines** from the Pure-Omega `omega-mv` system to OmegaPulsar (100% clean-room MIT Pure Omega, `omc 2.1.7+`). Disciplines that belong to the compiler/OS repo or post-1.0.0 hardening are **never omitted** — they are documented in full in **Section 12 (Out-of-Scope & Inherited Disciplines)** with their exact mechanisms and dispositions.

---

## 0. Visual Engineering Lifecycle (Drake's Approach)

OmegaPulsar treats software engineering as a **closed-loop, non-self-certifying systems pipeline**. Intelligence proposes changes; only independent, deterministic, negative-controlled gates and immutable clean-commit receipts confer authority to ship.

### 0.1 End-to-End Pipeline: Local Pure-Omega Execution vs Git / GitHub Chain

```mermaid
flowchart TD
    subgraph LOCAL["LOCAL PURE-OMEGA EXECUTION (Exact .om Modules and Static ELFs)"]
        subgraph P1["1. Design and Contract Freeze"]
            D1["Audit exact HEAD and docs/PROJECT-PLAN.md"]
            D2["Freeze ADR in docs/adr/NNNN-*.md and bounded scope"]
            D3["Assign disjoint file allowlists (SMART != TRUSTED, INTELLIGENCE != AUTHORITY)"]
            D1 --> D2 --> D3
        end

        subgraph P2["2. Parallel Pure-Omega Build and Development"]
            DEV1["Lead Orchestrator + 2-3 Disjoint Specialist Engineers"]
            DEV2["build.om (./build + build_targets.tsv + build_tests.tsv) — 0 .sh, 0 Makefile, 0 Python"]
            DEV3["Positive test + >= 1 killed negative-control mutant"]
            DEV1 --> DEV2 --> DEV3
        end

        subgraph P3["3. Mechanical Host Gate (HOST_VERIFIED)"]
            HG1["tests/release_gate.om + tests/release_gate_test.om (./build release-gate: 18/18 checks incl. 2-build byte-identity + 17/17 mutants)"]
            HG2["tests/*.om (./build test: SM89_CODEGEN_DIGEST_TEST, UB_AUDIT_TEST 127/127, AGX/KFD/XE/SM86/SM120, AUTO_TUNE_TEST, MP4_READ_TEST, UI_OFFSCREEN_TEST, CLI_CONTRACT_TEST)"]
            HG_DEC{"Host Gate PASS?"}
            HG1 --> HG2 --> HG_DEC
        end

        subgraph P4["4. Silicon Qualification and Local Packaging"]
            SG1["tests/gpu_receipt.om (./build test-gpu: live silicon O_CREAT|O_EXCL evidence/ receipt + direct VISUALLY_VERIFIED check)"]
            SG2["tools/report.om (./build report) + tools/release_lock.om (./build release + unshare --net air-gap smoke)"]
            SG_DEC{"Silicon PASS?"}
            SG1 --> SG_DEC
            SG_DEC -->|"PASS or BLOCKED_HARDWARE (host-only track)"| SG2
        end
    end

    subgraph GITCI["GIT / GITHUB CHAIN (CI/CD, Cold Audit and Remotes)"]
        G1["tools/install_hooks.om -> static ELF .git/hooks/pre-commit (whitespace, append-only evidence/, release-gate, test)"]
        G2["TZ=UTC atomic commit -> push to origin (omega-pulsar-dev) first"]
        G3["GitHub Actions (40-char SHA-pinned, advisory): .github/workflows/ci.yml, evidence-immutable.yml, sbom.yml, release.yml"]
        G4["Cold Hostile Review (read-only research reviewer at dirty=0, non_self_cert=1)"]
        G_DEC{"BLOCKER 0 and MAJOR 0?"}
        G_ESC["Record escape in REVIEW-LESSONS.md + docs/LESSONS.tsv as permanent gate + mutant"]
        G5["Explicit operator confirmation (BLOCKED_OPERATOR)"]
        G6["Human-gated push to public (chungpulsar/omega-pulsar) and tag GitHub Release"]
        G1 --> G2 --> G3 --> G4 --> G_DEC
        G_DEC -->|"No (Escape Found)"| G_ESC
        G_DEC -->|"Yes (0 BLOCKER, 0 MAJOR)"| G5 --> G6
    end

    FAIL_LEDGER["Append REJECT to evidence/FAILURE_LEDGER.tsv and fix in new commit"]

    D3 --> DEV1
    DEV3 --> HG1
    HG_DEC -->|"FAIL"| DEV2
    HG_DEC -->|"PASS"| SG1
    SG_DEC -->|"FAIL"| FAIL_LEDGER
    FAIL_LEDGER --> DEV2
    SG2 --> G1
    G_ESC --> DEV2
```

### 0.2 Multi-Agent Constant-Goal Control Loop

Strict separation of authority prevents shared-manifest thrash, self-certification, and unauthorized public releases:

```mermaid
sequenceDiagram
    actor User as Operator (Human Authority)
    participant Lead as Lead Orchestrator
    participant Eng as Disjoint Engineers (2-3)
    participant Rev as Cold Reviewer (Read-Only)
    participant Origin as origin (omega-pulsar-dev + SHA-Pinned CI)
    participant Public as public (chungpulsar/omega-pulsar)

    User->>Lead: Approve milestone goal in docs/PROJECT-PLAN.md
    loop Constant-Goal Wave
        Lead->>Eng: Assign disjoint write-file allowlist + hard exit contract
        activate Eng
        Eng-->>Eng: Implement Pure-Omega slice + positive test + >=1 killed mutant
        Eng->>Lead: Return changed files, PASS verdict, killed mutant, git diff --check clean
        deactivate Eng
        Lead->>Lead: Wire shared manifests (UNITS.tsv, build_targets.tsv, build_tests.tsv, build.om)
        Lead->>Lead: Run ./build release-gate (18/18, 17/17 mutants) and ./build test
        Lead->>Origin: Local static ELF pre-commit -> TZ=UTC commit -> push to origin
        Origin-->>Lead: SHA-pinned CI (ci.yml, evidence-immutable.yml, sbom.yml, release.yml) green
    end

    Note over Lead,Rev: Pre-Release Qualification and Cold Audit (dirty=0)
    Lead->>Lead: Run tests/gpu_receipt.om (./build test-gpu) -> O_CREAT|O_EXCL evidence/ receipt + VISUALLY_VERIFIED
    Lead->>Rev: Request independent hostile review at pinned clean HEAD
    activate Rev
    Rev-->>Rev: Adversarial audit + clean-room recompute + doc claim audit
    Rev->>Lead: Verdict (BLOCKER 0, MAJOR 0) or Findings -> REVIEW-LESSONS.md
    deactivate Rev

    Lead->>User: Present tools/report.om + RECEIPT.md + tools/release_lock.om + unshare --net smoke (BLOCKED_OPERATOR)
    User->>Lead: Explicit operator confirmation to publish
    Lead->>Public: Push verified tag + deterministic tarball to public (chungpulsar/omega-pulsar)
```

### 0.3 Step-by-Step Gate Chain (30-Second Trace)

| Step | Where (Local `.om` vs Git/CI) | Exact Module / File | Pass Criteria | Fail-Closed Action |
|---:|---|---|---|---|
| **1** | Local `.om` | `build.om` + `build_targets.tsv` + `build_tests.tsv` (`./build`) | All Pure-Omega static ELFs compile cleanly with pinned `omc 2.1.7` (`0` `.sh` / `0` `Makefile` / `0` Python) | Non-zero exit; atomic `.new -> mv` preserves previous binary; zero partial installs |
| **2** | Local `.om` | `tests/release_gate.om` + `tests/release_gate_test.om` (`./build release-gate`) | `checks=18` (incl. 2-build ELF byte-identity, `UNITS.tsv` 1:1, `LESSONS.tsv`, `LICENSE`/`omc_sha256`, zero leaks) + `mutants=17/17` killed | Immediate `RELEASE_GATE FAIL` / `RELEASE_GATE_SELFTEST FAIL`; blocks commit & release |
| **3** | Local `.om` | `tests/*.om` (`./build test`) | `PASS` across `SM89_CODEGEN_DIGEST_TEST`, `UB_AUDIT_TEST` (`127/127`), `AGX`/`KFD`/`XE`/`SM86`/`SM120`, `AUTO_TUNE_TEST`, `MP4_READ_TEST`, `UI_OFFSCREEN_TEST`, `CLI_CONTRACT_TEST`, `WORKER_IPC_TEST`, `PIXEL_VERIFY_TEST` | Non-zero exit (or trap `101..114`); blocks commit; zero corrupt output bytes |
| **4** | Local `.om` | `tests/gpu_receipt.om` (`./build test-gpu`) + `tests/pixel_verify.om` | `dirty=0`, `0 FAIL` on target silicon, `O_CREAT \| O_EXCL` receipt written to `evidence/gpu-gate-<HEAD>.<RUNID>.tsv`, direct `VISUALLY_VERIFIED` pixel/frame check | Appends `REJECT` to `evidence/FAILURE_LEDGER.tsv`; refuses to overwrite existing receipt; reports `BLOCKED_HARDWARE` if silicon absent |
| **5** | Local `.om` | `tools/report.om` (`./build report`) + `tools/release_lock.om` (`./build release` + `unshare --net`) | Clean-commit receipt verified, deterministic tarball packed, `ldd` `0` shared libs, zero local path leaks, `unshare --net` smoke `PASS` | `RELEASE_LOCK` refuses dirty tree or missing clean-commit receipt; aborts tarball packaging |
| **6** | Git / Local Hook | `tools/install_hooks.om` → static ELF `.git/hooks/pre-commit` | `git diff --cached --check` clean, append-only `evidence/`, `./build release-gate` `PASS`, `./build test` `PASS` | Aborts `git commit` with non-zero exit before bad state enters history |
| **7** | Git / `origin` | `TZ=UTC` atomic commit → `git push origin main` (`omega-pulsar-dev`) | Single-concern commit body naming verified gates & unchanged trust anchors (`LICENSE`, `omc` pin); pushed to `origin` first | Never pushes directly to `public`; rejects non-atomic or dirty-tree state |
| **8** | GitHub CI (Advisory) | `.github/workflows/{ci,evidence-immutable,sbom,release}.yml` (40-char SHA-pinned) | 4-distro matrix green (`ci.yml`), zero edits/deletes in `evidence/` (`evidence-immutable.yml`), SPDX SBOM emitted (`sbom.yml`), reproducible tarball & path scan (`release.yml`) | Red CI check blocks promotion; `evidence-immutable.yml` rejects history tampering |
| **9** | Cold Audit | Read-only `research` Cold Reviewer (`dirty=0`, `non_self_cert=1`) | `BLOCKER 0, MAJOR 0` + independent clean-room recompute + claim-by-claim doc audit | Any `BLOCKER`/`MAJOR` blocks release; escape recorded in `REVIEW-LESSONS.md` + `docs/LESSONS.tsv` as permanent gate + mutant |
| **10** | Git / `public` | Operator sign-off → `git push public` (`chungpulsar/omega-pulsar`) & tag release | Explicit human operator confirmation received (`BLOCKED_OPERATOR` cleared) | Hard stop until explicit user approval; never auto-pushes to `public` |

### 0.4 Drake's 6 Pillars × Mechanical Enforcement Map

Every architectural pillar is bound to an executable Pure-Omega gate, CI/hook guard, and at least one negative-control mutant that fails closed:

| # | Pillar | Core Principle | Pure-Omega Mechanical Gate | GitHub Workflow / Hook | Negative-Control Mutant(s) (Killed) |
|---:|---|---|---|---|---|
| **1** | **One inspectable chain** | Pinned `omc 2.1.7` SHA-256; 100% static ELFs (`0` shared libs); zero hidden daemons/HTTP/TCP; byte-identical rebuilds. | `./build release-gate` (Checks 1–3, 18: `omc_sha256`, `LICENSE`, 2-build ELF byte-identity), `ldd` static check, `unshare --net` smoke. | `.git/hooks/pre-commit`, `ci.yml`, `sbom.yml` (SPDX SBOM), `release.yml` (deterministic tarball + path scan). | `missing_current_tsv` (#1), `tampered_license` (#2), `drifted_omc_sha256` (#3), `repro_tamper_1byte` (#17: `2-build byte-identity mismatch`). |
| **2** | **Pure `.om` forward** | `0` `.sh` scripts, `0` `Makefile`, `0` Python, `0` C/C++/CUDA; 100% clean-room MIT Pure Omega (`build.om`, `tools/*.om`, `tests/*.om`). | `./build release-gate` (SRCL + purity scan), `./build all`, `./build test`, `tools/install_hooks.om` static ELF hook. | `ci.yml` (4-distro matrix: Ubuntu, Debian, Rocky, Alpine), `sbom.yml`. | `injected_srcl` (#5: `SRCL license string detected`), `plaintext_dotenv` (#15), `missing_units_tsv` (#10). |
| **3** | **No undefined behavior** | Every invalid input is a compile-time refusal or deterministic fail-closed trap (`101..114`); zero silent fallback or corrupt bytes. | `UB_AUDIT_TEST` (`127/127` checks across CLI, UI/DRM, IPC, GGUF/Safetensors, codecs, QMDv3), `CLI_CONTRACT_TEST`, `WORKER_IPC_TEST`, `SM89_CODEGEN_DIGEST_TEST`. | `ci.yml`, `.git/hooks/pre-commit` (`./build test`). | Out-of-range `--size`/`--steps`/`--vram`, empty prompt, 0-stroke mask, truncated IPC/GGUF, 1-bit MP4 tamper (`spv2mp4 --verify`), `drifted_cli_version` (#16). |
| **4** | **Trust is earned by checks** | `SMART != TRUSTED`, `INTELLIGENCE != AUTHORITY`, `non_self_cert=1`; strict split `HOST_VERIFIED != GPU_QUALIFIED != VISUALLY_VERIFIED`. | `./build release-gate` (`18/18` checks + `17/17` mutants), `tests/pixel_verify.om`, `bin/spv2mp4 --verify`, `./build test-gpu`, Cold Hostile Review (`BLOCKER 0, MAJOR 0`). | `ci.yml` (SHA-pinned actions), `release.yml`, `tools/release_lock.om` (`RELEASE_LOCK`). | All 17 shadow-copy mutants in `tests/release_gate_test.om`, flat/inverted/outside-mask pixel mutants in `PIXEL_VERIFY_TEST`, `malformed_lessons_tsv` (#8). |
| **5** | **Immutable evidence** | Append-only `evidence/` receipts pinned to exact `git HEAD`, `dirty=0`, `omc_sha256`, and artifact SHA-256s; failed runs logged in `FAILURE_LEDGER.tsv`. | `tests/gpu_receipt.om` (`O_CREAT \| O_EXCL` exclusive create at `dirty=0`), `tools/release_lock.om`, `./build report` (never hand-typed). | `.github/workflows/evidence-immutable.yml` (blocks modify/rename/delete under `evidence/`), `.git/hooks/pre-commit`. | Dirty-tree refusal (`dirty != 0`), missing clean-commit receipt refusal in `RELEASE_LOCK`, `evidence-immutable.yml` tamper check. |
| **6** | **Honest scope labels** | Zero aspirational docs; `src/UNITS.tsv` 1:1 with `src/**/*.om`; strict 6-word verdict vocabulary (`PASS`, `FAIL`, `NOT_RUN`, `BLOCKED_HARDWARE`, `BLOCKED_OPERATOR`, `MISSING_IMPLEMENTATION`). | `./build release-gate` (`UNITS.tsv` 1:1 audit, `README.md` version sync, `docs/LESSONS.tsv` gate-existence audit, zero local home-directory path leaks), `./build report`. | `ci.yml`, `.git/hooks/pre-commit`, `release.yml` (`strings` path-leak check). | `missing_preset` (#4), `leaked_home_path` (#6), `missing_lessons_tsv` (#7), `missing_compatibility` (#9), `drifted_readme_version` (#11), `leaked_home_adr` (#12), `missing_handbook` (#13), `leaked_home_handbook` (#14). |

---

## 1. Core Trust Doctrine & Non-Negotiable Invariants

1. **SMART != TRUSTED; INTELLIGENCE != AUTHORITY:**
   - Trust comes exclusively from deterministic, external, executable invariants and observed outputs — never from capability, intuition, `RC=0`, or file size alone.
   - **Non-self-certification (`non_self_cert=1`):** No generator, heuristic, model, or candidate may certify its own output. Validation must be performed by an independent deterministic verifier (`tests/pixel_verify.om`, `bin/spv2mp4 --verify`, `tests/release_gate.om`, and direct visual inspection).
2. **Meaning Is Permanent; Representation Is Disposable:**
   - Separate canonical contracts/schemas (`release/CURRENT.tsv`, `docs/adr/`, `models/*.tsv`, `evidence/*.tsv`) from backend codegen (`src/gpu/*.om`).
   - Breaking a wire format, schema, or identity requires an explicit version bump and fail-closed refusal — never silent reinterpretation of old records.
3. **Fail Closed — Never Fall Back Silently:**
   - Every invalid or unsupported input (`--size`, `--steps`, missing prompt, 0 mask strokes in Masked Edit, unsupported model feature, VRAM/Vulkan dispatch mismatch, oversized env/arg entry) must exit non-zero with a located diagnostic naming the offending construct, write **zero corrupt bytes** to stdout/output, and leave any existing `--out` path byte- and permission-untouched.
   - Never silently fall back from one promised mode to another (e.g., never silently drop from GPU to CPU, silently run on an empty prompt `""`, or silently clamp/alter strength or resolution without declaring it).
4. **Strict Separation of Evidence Classes:**
   - `MODELED` (analytical/design check) != `HOST_VERIFIED` (`./build test`) != `EMULATOR_VERIFIED` != `GPU_QUALIFIED` (`./build test-gpu`) != `VISUALLY_VERIFIED` (direct human/agent inspection of rendered PNG pixels or video frames at native FPS).
   - Host and emulator passes are **never** reported as hardware/GPU qualification.
5. **Zero Aspirational Documentation:**
   - `README.md`, `--help`, and `docs/COMPATIBILITY.md` may claim **only** what a passing executable gate or recorded clean-commit receipt actually proves, and must name which one.
6. **Never Hand-Type Status Metrics:**
   - Counts, digests, sizes, pass/fail tallies, and readiness reports are generated directly from `release/CURRENT.tsv` and `evidence/*.tsv` via `./build report` and `./build release-gate`. Never type figures from memory.
7. **Interrupted Commands Have No Passing Result:**
   - A timed-out, killed, or interrupted command is never a pass. Preserve its logs and rerun cleanly from scratch.
8. **Never Substitute a Targeted Pass for the Full Gate:**
   - Running one targeted unit test or lowering check does not replace `./build test`, `./build release-gate`, or `./build test-gpu`.
9. **100% Clean-Room MIT Pure Omega:**
   - Only build dependency is `omc 2.1.7+` (pinned by exact 64-hex SHA-256 in `release/CURRENT.tsv`). Zero C, C++, CUDA, Python runtime deps, `.sh` scripts, `Makefile`, or `LicenseRef-SRCL` sources (`0` `.sh` / `0` `Makefile` / `0` Python).

---

## 2. Planning, Scoping & Architecture Freeze Protocol

Every milestone and feature follows a strict forward sequence — never code before freezing the contract:

```text
1. Audit at exact HEAD (never trust stale READMEs)
2. Bounded Scope Contract (ROADMAP: includes vs excludes)
3. Hard Semantics / Interface Freeze (ADR in docs/adr/)
4. Executable Reference Gate + Negative-Control Mutants
5. Atomic Implementation Slices (1 concern per commit)
6. Clean-Tree Qualification Receipt (dirty=0) + Visual Inspection
```

### 2.1 Bounded Release Scope (`docs/ROADMAP-1.0.md`)
- Every major release freezes a 2-column scope table before implementation:
  - **What this release includes** (each row paired with an executable gate).
  - **What this release explicitly excludes** unless a recorded decision adds it.
- A release is reached **only** when every named milestone gate (`SM1..SMn`) records `PASS` (and GPU visual cases record `VISUALLY_VERIFIED`) at **one clean commit**, or when a gate is removed by an explicit recorded decision.

### 2.2 Architecture Decision Record (ADR) Template (`docs/adr/NNNN-title.md`)
Once accepted, an ADR is frozen; later changes add a new ADR that explicitly states `Amends` or `Supersedes`.

```markdown
# ADR-NNNN: <Short Imperative Title>

- **Status:** Proposed | Accepted (YYYY-MM-DD) | Superseded by ADR-MMMM
- **Owner:** <maintainer>
- **Location:** `docs/adr/NNNN-title.md` (lives next to what it governs; never duplicate cross-repo doctrine)
- **Relation to settled records:** Follows ADR-XXXX / Amends ADR-YYYY / Records <incident>

## Context
<Concrete failure, constraint, or architectural boundary forcing this decision.>

## Decision
1. <Numbered, testable invariant #1>
2. <Numbered, testable invariant #2>

## Ordering Rules
- <What gate or differential check MUST pass before any consumer switch or code deletion.>

## Consequences
- <Version/identity bump rules, fail-closed refusal behavior on old/invalid inputs, migration impact.>
```

### 2.3 Six-Stage Evidence Ladder (Never Skip a Rung)

| Stage | Exact Definition | Permitted Claim |
|---|---|---|
| `PROPOSED` | Design/scope written in `ROADMAP` or ADR | Plan exists |
| `IMPLEMENTED` | Code compiles cleanly in tree | Code exists (**never** "working") |
| `EXERCISED` | Changed path ran with expected vs observed output **plus a killed negative control** | Path exercised locally |
| `QUALIFIED` | Full repo gate passed at an exact clean commit (`dirty=0`) with immutable receipt | Gate qualified at `<sha>` |
| `MERGED` | Landed on `origin/main` (`omega-pulsar-dev`) with CI green | Merged to dev |
| `DEPLOYED` | Operator-approved release published to `public` (`omegapulsar`) | Released |

### 2.4 Strict Verdict Vocabulary
Use **only** these 6 verdict words everywhere (receipts, `COMPATIBILITY.md`, commit bodies, reports):

| Verdict | Exact Meaning |
|---|---|
| `PASS` | Gate/check executed and satisfied all assertions |
| `FAIL` | Gate/check executed and violated an assertion |
| `NOT_RUN` | Check was not executed (never promoted to `PASS`; missing probe/oracle is `NOT_RUN` or `FAIL`, never `PASS`) |
| `BLOCKED_HARDWARE` | Required GPU or model weights unavailable on this host |
| `BLOCKED_OPERATOR` | Requires explicit operator/user approval (e.g., pushing to `public`, modifying trust paths) |
| `MISSING_IMPLEMENTATION` | Feature is intentionally unimplemented for this model/target |

Plus **`VISUALLY_VERIFIED`** — permitted **only** after directly inspecting the rendered PNG pixels or video frames (at native FPS).

### 2.5 Pre-Freeze Protocol (Before Held-Out / Hardware Evaluation)
Before running a qualification sweep:
1. Commit all code, specs, and test scripts (`dirty=0`).
2. Pin exact `git HEAD`, `omc_sha256`, and `models/*.tsv` presets.
3. Lock any once-only qualification output with exclusive create (`O_CREAT | O_EXCL` / `"wx"`) and content-SHA guards (never argv substring checks) so recorded runs cannot be forged, bypassed, or overwritten.
4. Run without editing code mid-run; if a run fails, record `REJECT` in `evidence/FAILURE_LEDGER.tsv` and fix in a new commit.

---

## 3. Implementation & Pure-Omega Static Hygiene

### 3.1 Compiler Pinning & Zero-Orphan Module Ledger
- Pin `omc-x86_64` by exact 64-hex SHA-256 in `release/CURRENT.tsv` (`e0589639a33a7f3abefa8d7de56f1b1ae548695a33b21530be8d82e488907ec9` for Omega `2.1.7`).
- Register **every** `.om` source file under `src/` in `src/UNITS.tsv` (`unit | role | owning_gate`). `tests/release_gate_test.om` audits `src/**/*.om` 1:1 against `src/UNITS.tsv` and fails if any module is unregistered or missing (*"merged but runs nowhere"*).
- Separate declarative model presets (`models/*.tsv`) from backend GPU worker codegen (`src/gpu/*.om`).
- Install binaries atomically (`compile -> .new -> chmod 0755 -> mv -f`) so running UI sessions never fail with `Text file busy`.

### 3.2 Always-On Omega Runtime Trap Codes (`101..114`)
Never disable safety checks. Keep all traps intact and decode them accurately when diagnosing failures:

| Exit Code | Runtime Trap Condition |
|---:|---|
| `101` | Checked signed integer overflow |
| `102` | Divide or remainder by zero |
| `103` | Array / slice / view / `argview` out-of-bounds |
| `104` | Loop-fuel (`bound N`) exhaustion |
| `105` | Unsigned-to-signed MSB conversion trap |
| `106` | Checked call stack overflow |
| `107` | Checked shift / domain trap |
| `108` | Checked assertion / invariant trap |
| `109` | Contract `requires` failure |
| `110` | Contract `ensures` failure |
| `111..114` | Extended runtime / allocation / host-effect safety traps |

### 3.3 GPU Kernel, Shader & Memory Safety Rules
- **Verify exact tensor shapes & metadata before coding:** Always inspect `safetensors` / `GGUF` headers (`shape`, `dtype`, `causal_decoder`, `per_channel_statistics`) and derive diffusion schedules analytically from model hyperparameters (`beta_start`, `beta_end`, `N`) — never hand-guess sigmas or layouts.
- **Assert vectorization/alignment preconditions:** If a paired-BF16 kernel assumes even channels (`Cin >> 1`), either zero-pad odd `Cin` explicitly (`3 -> 4`) or fail closed — never silently truncate a color channel.
- **Validate VRAM arena bounds at max supported resolution:** Check worst-case tensor byte sizes against `VK_BUF_WORK` offsets (and chunk per-frame when needed) so activations never overlap scratch or modulation slots.
- **Flush command buffers before host staging uploads:** Never call `vk_upload` / `dm_upload_f32` while a Vulkan command buffer is mid-recording.
- **Validate push-constant counts and workgroup dispatch bounds** before every `vkCmdDispatch` (`vk_rt.om` / `vk_ops.om` fail-fast guards) to prevent GPU hangs.
- **Boundary & overflow testing:** Test real maximum limits (`4096×4096` / 9.4 MP, max prompt lengths, oversized fields, 0-stroke masks, empty prompts) — not only small happy-path sizes like `512×512`.

---

## 4. Verification, Mutation Testing & Negative-Control Discipline

### 4.1 Test the Composed Binary, Not Only Helpers
- Testing only isolated helper functions misses wiring bugs (e.g., a UI button passing the wrong mode enum, or a producer/consumer column shift).
- Every subsystem must be tested through its **real composed entry point** (`./omegapulsar`, `UI_OFFSCREEN_TEST`, `WORKER_IPC_TEST`, `PIXEL_VERIFY_TEST`, `./bin/spv2mp4 --verify`).

### 4.2 Mutation Testing of the Test Suite Itself (Negative Controls)
- `omega-mv` hostile review (`est23`) demonstrated that **7 of 9 injected bugs still passed normal unit tests**.
- **Rule:** Every gate or assertion must be paired with at least one **negative-control mutant** (a deliberately broken input, state, or shadow copy) that **must fail with the exact expected exit code and exact first-line failure string**. An assertion that cannot fail on a known broken mutant does not count as coverage.
- **Shadow-Copy Mutant Isolation (`tests/release_gate_test.om`):**
  1. Run the positive gate on the live repo (`release_gate <ROOT>`).
  2. For each mutant, build a fast temporary shadow copy (`gt_make_shadow`, copying mutable docs/manifests in Pure Omega).
  3. Inject **exactly one defect** per mutant (and re-sign any outer checksum file if needed so the *specific* downstream check is isolated rather than masked by an earlier checksum failure).
  4. Assert **both** `rc != 0` AND exact match against the expected `FAIL <reason>` message.

#### Current 17 Isolated Mutants in `tests/release_gate_test.om`

| # | Mutant Name | Injected Defect | Required Failure String |
|---:|---|---|---|
| 1 | `missing_current_tsv` | Delete `release/CURRENT.tsv` | `missing or invalid release/CURRENT.tsv` |
| 2 | `tampered_license` | Append byte to `LICENSE` | `LICENSE sha256 mismatch` |
| 3 | `drifted_omc_sha256` | Corrupt `omc_sha256` in `AGENTS.md` | `AGENTS.md omc_sha256 drift` |
| 4 | `missing_preset` | Delete `models/flux3-klein.tsv` | `missing model preset` |
| 5 | `injected_srcl` | Append `LicenseRef-SRCL` header to `README.md` | `SRCL license string detected` |
| 6 | `leaked_home_path` | Append local home path to `README.md` | `path leak detected` |
| 7 | `missing_lessons_tsv` | Delete `docs/LESSONS.tsv` | `missing governance doc` |
| 8 | `malformed_lessons_tsv` | Append 3-column row (missing mutant col) | `malformed docs/LESSONS.tsv` |
| 9 | `missing_compatibility` | Delete `docs/COMPATIBILITY.md` | `missing governance doc` |
| 10 | `missing_units_tsv` | Delete `src/UNITS.tsv` | `missing governance doc` |
| 11 | `drifted_readme_version` | Replace `1.0.0` with `0.0.0` in `README.md` | `README.md release_version drift` |
| 12 | `leaked_home_adr` | Append local home path to ADR | `path leak detected` |
| 13 | `missing_handbook` | Delete `docs/ENGINEERING-HANDBOOK.md` | `missing governance doc` |
| 14 | `leaked_home_handbook` | Append local home path to Handbook | `path leak detected` |
| 15 | `plaintext_dotenv` | Create plaintext `.env` at repo root | `plaintext .env secret file detected` |
| 16 | `drifted_cli_version` | Replace `cli_version_line` in `src/01_rt.om` | `src/01_rt.om cli_version_line drift` |
| 17 | `repro_tamper_1byte` | Flip 1 byte in 2-build reproducibility check (`--mutant-repro-tamper`) | `2-build byte-identity mismatch` |

### 4.3 Lesson-Driven Invariant Coverage (`REVIEW-LESSONS.md` + `docs/LESSONS.tsv`)
- Every defect caught in review or visual inspection is recorded in:
  1. `REVIEW-LESSONS.md`: 4-column human post-mortem (`Round | Finding kind | Why author or checks missed it | Corrective action`).
  2. `docs/LESSONS.tsv`: machine-checked 4-column table (`lesson_id | defect_class | positive_gate | negative_mutant`).
- `tests/release_gate_test.om` verifies both schema integrity (4 non-empty fields per row) and that every `positive_gate` named in `docs/LESSONS.tsv` actually exists in `build.om`, `tests/`, `tools/`, or `.github/workflows/`.
- **Post-run state invariant:** Prefer checking *what is actually on disk* (`out/*.png` dimensions/pixels, `recipes.tsv` row, `.wav` bytes, `--verify` exit) against *what stdout/README claimed*, rather than trusting internal helper return values alone.
- **No pre-exemptions:** Never exempt a pending fixture or broken case ahead of time; add or fix it in its own commit.

### 4.4 Anti-Aggregate-Cheat & Differential Oracles
- **Anti-aggregate-cheat:** Never let an improved average mask a single-case regression. Every one of the 12 cases in `./build test-gpu` is judged individually (`0 FAIL` required).
- **Differential reference oracles:** Compare every new GPU compute kernel against an exact CPU float/double reference (`max_err_u32_ulp=0` in `PURE_OMEGA_VK_GEMM`, `Q8_0`/`Q4_K` in `PURE_OMEGA_VK_GGUF`) plus a broken mutant that must fail.
- **Bounded subprocess execution:** Long-running tests and repro commands use explicit timeouts (`timeout --kill-after=10s`) and leave zero orphan processes.

---

## 5. Hostile Review Protocol (Before Any Major Release Tag)

Before tagging a public release (e.g., `1.0.0`), run a **read-only hostile review** against a pinned clean commit (`dirty=0`) in an isolated scratch directory using this exact template:

```markdown
# Hostile Review: <Release / Component> at <exact_commit_sha>

- **Commit:** `<full_sha>` (`dirty=0`)
- **Compiler:** `omc-x86_64` (`<sha256>`)
- **Counts:** `BLOCKER 0, MAJOR 0, MINOR 0, NIT 0`

## Findings
### [BLOCKER|MAJOR|MINOR|NIT] F1: <Title>
- **Location:** `<file>:<line>`
- **Minimal Repro:** `<exact command + observed stdout/stderr + rc>`
- **Impact:** `<Which ADR, scope invariant, or user promise breaks>`
- **Concrete Fix:** `<Exact code/gate fix + negative-control mutant>`

## Tried and HELD UP (Adversarial Attacks Survived)
- <Boundary / truncation / malformed TSV / 0-stroke mask / 1-bit MP4 tamper / dirty-tree release lock / minimal-container font fallback ...>

## Independent Clean-Room Recompute
- <Independent recomputation of critical math/invariants: e.g. SDXL scaled_linear sigmas, mask outside-region diff, 2x downsample MAE, SHA-256 digests.>

## Claim-by-Claim Doc Audit (`README.md`, `AGENTS.md`, `--help`)
| Claim | Owning Gate / Receipt | Mutant That Would Make It False | Status |
|---|---|---|---|
```

Any `BLOCKER` or `MAJOR` blocks the release until fixed and re-verified at a new clean commit.

---

## 6. Immutable Receipts, Strict JSON (`est-json-1`), Failure Ledgers & Benchmarks

### 6.1 Append-Only `evidence/` Rules
- Receipts under `evidence/` are **strictly append-only**: never modify, rename, or delete an existing file under `evidence/` (enforced by `.git/hooks/pre-commit` and `.github/workflows/evidence-immutable.yml`).
- Receipts are **content-addressed** (`evidence/gpu-gate-<shortsha>.<12hex>.tsv`) and written **only when `dirty=0`**. A rerun adds a new file; it never overwrites an existing one.
- **No heavy binaries in git:** `evidence/` stores tiny plain-text `.tsv`/`.json` receipts (`< 2 KB`) containing exact 64-hex SHA-256s of each rendered PNG/MP4, while the rendered media stays in `/tmp/sp_visual_gate/`.

### 6.2 Exact TSV Schemas

- **`release/CURRENT.tsv`:** `key\tvalue` (`release_version`, `omc_version`, `omc_sha256`, `cli_version_line`, `license_sha256`, `presets`, `required_gates`).
- **`docs/LESSONS.tsv`:** `lesson_id\tdefect_class\tpositive_gate\tnegative_mutant`.
- **`src/UNITS.tsv`:** `unit\trole\towning_gate`.
- **`evidence/gpu-gate-<sha>.<hash>.tsv`:** Header lines (`git_head`, `dirty`, `timestamp_utc`), then `case\t<id>\t<verdict>\t<bytes>\t<sha256>\t<artifact>`.
- **`evidence/FAILURE_LEDGER.tsv`:** `timestamp_utc\tgit_head\tverdict\tfails\treceipt` — logs **both** `ADMIT` (`fails=0`) and `REJECT` (`fails>0`) runs; failed experiments are never hidden or erased.
- **`bench/HISTORY.tsv`:** `timestamp_utc\tgit_head\tmodel\tcase_id\tms\tverdict` — tracks measured generation latency across commits so performance regressions are caught early.

### 6.3 Strict JSON Receipt Standard (`est-json-1`)
Whenever emitting JSON receipts:
1. **Strict RFC 8259:** Zero `inf`, `-inf`, or `nan` literals. Do not rely on `jq` as a validator (it silently coerces non-finite values); validate strictly.
2. **Unbounded thresholds:** Encode as `"lo": null, "lo_unbounded": true` (or `"hi"`).
3. **Three explicit null states:**
   - Not applicable → `"value": null, "value_status": "unavailable"`
   - Insufficient samples → `"value": null, "value_status": "unmeasured"`
   - Unexpected non-finite / corrupted → `"value": null, "value_status": "invalid"`, name added to `"invalid_fields"`, increment `"invalid_measurements"`. **Fail-closed:** `invalid_measurements > 0` forces verdict `FAIL` (can never pass).
4. **Exclusive creation:** Open new receipt files with `O_CREAT | O_EXCL` (`"wx"`) so existing receipts cannot be overwritten.
5. **Non-forgeable provenance:** Embed `git_head`, `dirty=0`, `timestamp_utc`, `omc_sha256`, binary SHA-256, and input/output SHA-256s; escape all JSON strings.

### 6.4 Standard `RECEIPT.md` 6-Section Template (For Major Milestone / Release Receipts)
1. **Scope & Verdicts:** UTC date, exact `git HEAD`, `dirty=0`, language/purity, per-platform hardware table (`HOST_VERIFIED`, `GPU_QUALIFIED`, `VISUALLY_VERIFIED`, `NOT_RUN`).
2. **What Was Built / Changed:** Concrete capabilities tied to exact files and symbols.
3. **Static & Trust Anchor Integrity:** `omc_sha256`, `LICENSE` SHA-256, `release_gate` result, `git diff --check`.
4. **Verified Artifact Digests Table:** `Artifact | Size (B) | SHA-256` (plus companion `SHA256SUMS.txt`).
5. **Positive & Negative Control Matrix:** `Control | Input / Mutant | Expected Exit | Observed Exit | Outcome`.
6. **Reproduction Commands:** Copy-pasteable commands with `timeout --kill-after=10s` and `sha256sum -c`.

### 6.5 Automated Pixel & Media Invariants (`tests/pixel_verify.om` + `bin/spv2mp4 --verify`)
- `--nonflat <png>`: requires `W >= 8, H >= 8` and RGB dynamic range `max - min >= 20` on `>= 2` channels (rejects black, white, flat, or NaN-collapsed images).
- `--mask <init> <out> <x> <y> <w> <h>`: requires identical dimensions, **outside-mask max pixel diff `== 0`** (beyond 16 px feather margin), and **inside-mask mean diff `> 5`**.
- `--upscale <init> <up2x>`: requires exact `2×` dimensions and downsample MAE `< 25` (rejects ghosting, darkening, and color inversion).
- `bin/spv2mp4 --verify <file.mp4>`: rejects 1-bit structural/payload tampering in muxed MP4+WAV.
- `bin/om-media audio <in.wav> --out <out.m4a>`: clean-room Pure-Omega AAC-LC `.m4a` audio encoding (alongside `encode`, `drawtext`, `png2spv`, `spv-edit`, `fit`, `overlay`, `svg2png`), failing closed on invalid 16-bit PCM WAV input.
- Companion `.wav` check in `tests/gpu_receipt.om`: requires `.wav` file present and `> 44` bytes (non-empty PCM payload) for `ltx25-22b --audio`.
- `--metrics <png>` (Perceptual Visual Baseline): emits `w h r_mean g_mean b_mean r_span g_span b_span` so receipts capture perceptual RGB statistics alongside SHA-256s.

### 6.6 Studio-Specific Governance Extensions (Beyond Compiler Repos)
1. **Perceptual Visual-Baseline Metrics (`pixel_verify --metrics`):** Records per-channel RGB mean & dynamic-range span alongside SHA-256 digests so silent quality collapse (monochrome, flat, inverted) is caught automatically even when GPU FP rounding differs by 1 ULP across drivers.
2. **Multi-Job Warm-VRAM State-Bleed Guard (`WORKER_IPC_TEST` Check 6):** Verifies that parsing a video/I2V job (`init=`, `frames=`, `audio=`) followed by a plain 9-column txt2img job cleanly resets all optional state (`wioInitLen == 0`, `wioReqFr == 1`, `wioReqAud == 0`).
3. **Model Weight Supply-Chain Verification (Planned for `--pull`):** Extend `models/*.tsv` with expected `.gguf`/`.safetensors` SHA-256 pins so `--pull` refuses corrupt or tampered multi-GB model downloads before loading them into VRAM.

---

## 7. Single-Source Release Governance Gate

### 7.1 Single Source of Truth (`release/CURRENT.tsv`)
One tab-separated file owns the active release truth. No doc or script may invent a competing version or digest.

### 7.2 Pure-Omega `tests/release_gate.om` (`./build release-gate`)
Compiles with `omc` + `src/img/08_sha256.om` into a standalone static binary and enforces:
1. `release/CURRENT.tsv` schema and required keys.
2. `LICENSE` exact SHA-256 match (prevents accidental license drift).
3. `AGENTS.md` exact `omc_sha256` alignment.
4. `README.md` exact `release_version` alignment.
5. All active `models/*.tsv` presets listed in `release/CURRENT.tsv` present and non-empty.
6. All governance docs present (`docs/ROADMAP-1.0.md`, `docs/adr/0001-worker-ipc-and-gates.md`, `REVIEW-LESSONS.md`, `docs/COMPATIBILITY.md`, `docs/ENGINEERING-HANDBOOK.md`, `src/UNITS.tsv`).
7. `docs/LESSONS.tsv` has `>= 1` data row, every row has 4 non-empty tab fields, and every `positive_gate` exists in `build.om` / `tests/` / `.github/workflows/`.
8. `src/UNITS.tsv` completeness: every `src/**/*.om` file on disk is registered (zero orphaned modules).
9. **Zero-disk-secrets:** refuses any plaintext `.env` file at repo root.
10. Zero `LicenseRef-SRCL` strings and zero local home-directory path leaks across tracked docs/build files.
11. Two-build deterministic ELF byte-identity check (`checks=18`).
12. All **17 isolated shadow-copy mutants** in `tests/release_gate_test.om` must fail with their exact expected error strings (`mutants=17/17`).

### 7.3 Doc Hygiene & Single-Authoritative-Row Rule (For Release Tarballs & Digests)
When publishing a frozen release manifest (`release/<ver>/SHA256SUMS.txt` + `docs/releases/v<ver>.md`):
- Each release artifact appears in a **single authoritative table row** with its primary byte count, derived MiB/KiB, and exact 64-hex SHA-256 together on the same row (no duplicate rows, no stale `"(formerly ...)"` hashes, no mismatched version tokens like `1.0.01` or `1.0.0+test`).
- Avoid defensive marketing phrases in `.om` source comments (keep comments technical and factual).

### 7.4 Hard Release Lock (`./build release`)
- `./build release` runs `./build release-gate` **and** checks `RELEASE_LOCK`:
  - Refuses a dirty git tree (`dirty != 0`).
  - Refuses to package unless `evidence/gpu-gate-<HEAD>.*.tsv` exists for the exact current `HEAD` with `0 FAIL` and `0 NOT_RUN` (GPU-less CI runners may pass `ALLOW_HOST_ONLY_RELEASE=1`, which explicitly labels the build `HOST_VERIFIED` rather than `GPU_QUALIFIED`).
- Tarballs are packed deterministically (`--sort=name --owner=0 --group=0 --numeric-owner --mtime='UTC 2026-01-01' | gzip -n -9`) with zero local home-directory paths or usernames verified via `strings`.

---

## 8. Git Commit, Pre-Commit, CI & Operator Handoff Discipline

### 8.1 Atomic Git Commits
- **One concern per commit:** Never mix governance/test infrastructure, UI polish, and GPU math in one commit.
- **Subject format:** `<type>(<scope>): <imperative summary>` (e.g., `fix(gpu): ...`, `test(ipc): ...`, `chore(gov): ...`, `docs(handbook): ...`).
- **Commit body template:**
  ```text
  <type>(<scope>): <imperative summary>

  <1-2 sentences explaining why the change was made and what invariant it enforces.>
  Verified: ./build release-gate (checks=18, mutants=17/17), ./build test (all suites PASS),
  git diff --cached --check clean.
  Unchanged trust anchors: LICENSE and omc-x86_64 SHA-256 pin untouched byte-for-byte.
  ```
- **Whitespace cleanliness:** `git diff --cached --check` must pass with zero trailing whitespace or EOF blank-line warnings.
- **Privacy & Remotes:**
  - Always commit and tag with `TZ=UTC` (zero local timezone offset) using the repo's noreply GitHub identity.
  - Always push to `origin` (`omega-pulsar-dev`) first. **Never** push to `public` (`omegapulsar`) or delete files/directories without explicit user confirmation.

### 8.2 Automated Enforcement
- **Local hook (`tools/install_hooks.om` -> `bin/install-hooks`):** `.git/hooks/pre-commit` (Pure-Omega static ELF) enforces (1) `git diff --cached --check`, (2) append-only `evidence/`, (3) `./build release-gate` (`18` checks incl. 2-build byte-identity + `17/17` mutants + `UNITS.tsv` + `LESSONS.tsv` + `.env`), and (4) `./build test`.
- **GitHub Actions CI (SHA-pinned actions):**
  - `.github/workflows/ci.yml`: 4-distro container matrix (`ubuntu:24.04`, `debian:12-slim`, `rockylinux:9`, `alpine:3.20`) running `git diff --check`, `./build all`, `./build cpu-worker`, `./build gpu-workers`, `./build release-gate`, and `./build test`.
  - `.github/workflows/evidence-immutable.yml`: fails any PR/push that modifies, renames, or deletes an existing file under `evidence/`.
  - `.github/workflows/sbom.yml`: emits an SPDX SBOM artifact for the Pure-Omega release tree.
  - `.github/workflows/release.yml`: reproducible tarball + SHA-256 + `unshare --net` smoke + local-path binary scan.

### 8.3 Operator Handoff Checklist (Public Release)
1. Verify `sha256sum -c` on `omc-x86_64` against `release/CURRENT.tsv`.
2. Confirm clean tree (`dirty=0`), `./build release-gate` (`checks=18`, `mutants=17/17`), `./build test` (all suites `PASS`), and `./build test-gpu` (`0 FAIL`, `12/12 VISUALLY_VERIFIED`).
3. Run `./build report` to verify live status directly from `evidence/`.
4. Stop immediately on any `FAIL` or `BLOCKED_HARDWARE` — never force or bypass a gate.
5. Push to `origin` (`omega-pulsar-dev`) first; wait for explicit user confirmation before pushing to `public` (`omega-pulsar`) or updating `chungpulsar.com`.

---

## 9. Multi-Agent Orchestration & Constant-Goal Loop

OmegaPulsar uses a **Lead + Non-Conflicting Specialist Engineers (Constant-Goal Mode)** operating protocol to ship parallel Pure-Omega slices rapidly without merge conflicts, manifest thrash, or weakened verification.

### 9.1 Topology
- **1 Lead Orchestrator:** Owns architecture alignment, milestone selection, shared-manifest wiring, full-gate verification, and all git operations (`commit` / `push`).
- **2–3 Parallel Specialist Engineers:** Work concurrently on strictly disjoint vertical slices (hard cap of **3–4 concurrent engineers** to avoid shared-manifest thrash and review bottlenecks).
- **1 Read-Only Cold Reviewer (`research`):** Runs an independent hostile review (Section 5) on a clean commit (`dirty=0`) before any release tag.

### 9.2 Strict Disjoint File Ownership
- Every Specialist Engineer receives an **explicit write-file allowlist** in its assignment and must never modify files outside that allowlist.
- **Lead-Only Shared Manifests:** Only the Lead edits shared build/governance manifests (`src/UNITS.tsv`, `build_targets.tsv`, `build_tests.tsv`, `build.om`) and runs `git commit` or `git push`.
- Engineers never edit another active engineer's files or run concurrent `git` write operations against the working tree.

### 9.3 Hard Engineer Exit Contract
Before reporting completion to the Lead, every Specialist Engineer **must** satisfy and report all six items:
1. **Exact files changed:** Complete list of created/modified paths (strictly within the assigned allowlist).
2. **Positive test verdict:** Exact command run and observed `PASS` result (using Section 2.4 strict verdicts).
3. **Negative-control mutant:** At least **1 negative-control mutant** that fails closed with the expected non-zero exit code / diagnostic.
4. **Zero local home-directory path leaks:** Verified zero local home-directory paths or local usernames in edited files.
5. **Pure-Omega hygiene:** `0` `.sh` scripts, `0` `Makefile`, `0` Python introduced.
6. **Whitespace cleanliness:** `git diff --check` clean on all owned files.

### 9.4 Constant-Goal Loop
1. **Read plan:** Inspect `docs/PROJECT-PLAN.md` at exact `HEAD`.
2. **Select wave:** Pick 2–3 strictly disjoint milestone slices with non-overlapping file allowlists.
3. **Launch in parallel:** Spawn Specialist Engineers with explicit write-file allowlists and exit contracts; **wait reactively** (never poll in a loop).
4. **Wire & verify (Lead):** Register new modules/targets/tests in `src/UNITS.tsv`, `build_targets.tsv`, `build_tests.tsv`, and `build.om` as needed, then run `./build release-gate && ./build test`.
5. **Commit & push (Lead):** Create an atomic `TZ=UTC` commit (`git diff --cached --check` clean) and push to `origin` (`omega-pulsar-dev`).
6. **Advance plan:** Update `docs/PROJECT-PLAN.md` and start the next wave.
7. **Human-gated stops only:** Pause only when an action requires operator authority — pushing to `public`, deleting files/directories, or `BLOCKED_HARDWARE` silicon runs.

---

## 10. Quick Command & Governance File Index

| Command | Purpose |
|---|---|
| `./build test` | Run all Pure-Omega host & composed-binary test suites defined in `build_tests.tsv` |
| `./build release-gate` | Run Pure-Omega `release_gate.om` (`checks=18` incl. 2-build byte-identity) + `UNITS.tsv` + `LESSONS.tsv` + 17 shadow-copy mutants |
| `./build test-gpu` | Run 12-case GPU matrix + `pixel_verify` + `.wav` check + write `evidence/` receipt (on `dirty=0`) |
| `./build report` | Machine-generate live Markdown status from `CURRENT.tsv` + `evidence/*.tsv` |
| `./build release` | Gate-locked deterministic tarball build (requires clean-commit GPU receipt) |
| `./bin/om-media audio <in.wav> --out <out.m4a>` | Encode 16-bit PCM WAV to AAC-LC `.m4a` (plus `encode`, `drawtext`, `svg2png`) |
| `./bin/install-hooks` (`tools/install_hooks.om`) | Install Pure-Omega local `.git/hooks/pre-commit` enforcement hook |
| `./bin/render-release-media` (`tools/render_release_media.om`) | Render Pure-Omega release poster & banner PNGs (zero `.sh`/Python) |
| `./bin/agent-worker` (`tools/agent_worker.om`) | Run Pure-Omega Studio Agent worker over tab-separated stdin/stdout |

| File | Role |
|---|---|
| `release/CURRENT.tsv` | Single source of truth for version, `omc` SHA-256, `LICENSE` SHA-256, presets, gates |
| `docs/ENGINEERING-HANDBOOK.md` | This complete standalone engineering & verification handbook |
| `docs/PROJECT-PLAN.md` | Active milestone plan & wave queue for Constant-Goal execution |
| `docs/ROADMAP-1.0.md` | Bounded `1.0.0` includes/excludes contract & milestones `SM1..SM4` |
| `docs/COMPATIBILITY.md` | Supported vs fail-closed rejected matrix & per-model verdicts |
| `docs/LESSONS.tsv` | Machine-checked defect-class -> positive gate -> negative mutant ledger |
| `docs/adr/0001-worker-ipc-and-gates.md` | Frozen ADR for worker IPC, negative controls & immutable receipts |
| `src/UNITS.tsv` | Complete module ledger mapping every `src/**/*.om` file to its owning gate |
| `bench/HISTORY.tsv` | Performance regression baseline (`ms` per model/case across commits) |
| `REVIEW-LESSONS.md` | 4-column human post-mortem & corrective-action ledger |
| `AGENTS.md` | CLI/pipe usage, studio layout, strict verdicts, orchestration & git/privacy rules |
| `evidence/` | Append-only commit-bound qualification receipts & `FAILURE_LEDGER.tsv` |

---

## 11. C-to-OM Migration & Parity Rules (Historical Reference From `omega-mv` Waves 29–36)

Preserved here in full because OmegaPulsar has already completed its 100% Pure-Omega MIT retirement (`0` `.c`/`.cpp`/`.h`/`.cu`/`.py`/`.sh`/`Makefile` files), and any future port of an external reference algorithm must respect these 5 lessons (`K1..K5`):

- **K1 (Differential Before Switch):** Never switch a consumer from a reference implementation to an `.om` replacement until a real differential test compares both on a shared corpus and its negative controls fail.
- **K2 (Update Checks When Retiring Code):** Any check whose input was an old file/format must be updated to scan the `.om` replacement, or it will keep passing while covering nothing.
- **K3 (Derive Counts From Probe Output):** Never type counts or `NOT_APPLICABLE` statuses from memory; always check the probe's exit code — a failing probe is an error, not evidence.
- **K4 (Clean Golden References):** Parity goldens must be generated from a committed `main` revision (recording commit, command, blob, and SHA-256), with temporary dumper scripts removed in the next commit.
- **K5 (Whole-Tree Reference Sweep):** After deleting any retired module, grep the entire repository for its path and stem (`build.om`, `src/`, `tests/`, `tools/`, `docs/`) and fix or annotate every hit.

---

## 12. Out-of-Scope & Inherited Disciplines (Complete `omega-mv` Reference)

Every engineering and verification discipline practiced in `omega-mv` that is **outside OmegaPulsar's direct scope** is explicitly documented here (never silently ignored), with its exact mechanism and disposition:

| # | `omega-mv` Discipline | Exact Mechanism in `omega-mv` | Disposition in OmegaPulsar |
|---|---|---|---|
| **1** | **Cold-Seed Bootstrap Fixpoint & Diverse Double Compilation (`seed0 -> omc`, `ddc650`)** | Cold-bootstraps `omc` from a 408-byte hand-written hex seed (`seed0 -> hex1 -> asm2 -> om4 -> omc`), rebuilds itself twice to byte-identical ELF/Mach-O (`omega-from-seed.sh`), and cross-checks via an independent spec-interpreter route (`ddc650`). | **OUT OF SCOPE (INHERITED)** — Owned by `omega-mv`; OmegaPulsar inherits the verified compiler chain by pinning `omc-x86_64`'s exact 64-hex SHA-256 in `release/CURRENT.tsv`. |
| **2** | **Formal Machine-Checked Proofs (`Evidentia OMEV02`, `.evp`/`.omev2`)** | Writes formal mathematical proofs (e.g., loop-clamp interval soundness `decls=20`, `axiom_mask=0`) independently replayed by `evidentia_kernel_v2` with weakened-premise negative controls (`rc=76`), plus mandatory historical Lean 4 replay. | **OUT OF SCOPE (COMPILER-REPO)** — Compiler/kernel soundness proofs live in `omega-mv`; OmegaPulsar uses executable differential, pixel, and media invariants. |
| **3** | **Agent-First Compiler Diagnostics & Counterexample Shrinker (`apps/om-agent-check`)** | Emits `om2.agent.check.v1` JSON with exact byte spans, maps runtime traps `101..114`, deterministically binary-searches failing scalar integer inputs toward `0` to isolate minimal counterexamples, and benchmarks frozen-model repair loops (`om-repair`, `tokens_to_green`, `attempts_to_green`). | **OUT OF SCOPE (COMPILER-REPO)** — Compiler diagnostics live in `omega-mv`; OmegaPulsar uses `omc` directly plus composed-binary negative controls. |
| **4** | **Static Purity Scanner (`omega-inspector scan --strict --json`) & Symbol Allowlists (`nm -u`)** | Scans every `.om` file requiring `verdict: "CLEAN"`, `rc: 0`, `0` unbounded loops, `0` spill/register overruns, `0` call cycles, and enforces symbol allowlists over denylists. | **OUT OF SCOPE (FUTURE TOOLING)** — OmegaPulsar enforces static `omc` compilation + `bound N` ceilings + zero `LicenseRef-SRCL`/C/C++ audit; `omega-inspector` can be wired in once distributed standalone. |
| **5** | **Silicon Scoreboard Hazard Checker (`test-bw-hazard`) & Exclusive GB10 Chip Qualification** | Static SASS scoreboard wait verification (`omega-mv#554`), exclusive DGX Spark GB10 hardware windows (`XID_DELTA=0`, `gpu_util_mean`, `gpu_W_mean`), and `rx_quiet_reps` undisturbed median schedstat repetitions + `cost_ns` thread CPU cost on noisy hosts. | **OUT OF SCOPE (HARDWARE-SPECIFIC)** — Specific to NVIDIA GB10/SM121 bare-metal SASS; OmegaPulsar targets portable Vulkan 1.1 / SPIR-V 1.3 Linux GPUs with `vk_rt.om` dispatch guards. |
| **6** | **Signed Multi-Repo Judge Bundles & `BLOCKED_OPERATOR` Trust Paths (`.aien/verify.pub`, `aien-receipts`)** | Dedicated Spark judge signs bundles across 10+ repos into `aien-receipts`; heads touching `.aien/`, `tests/gates/`, or `.github/workflows/` are `BLOCKED_OPERATOR` and require `aien-local-ci --operator`. | **OUT OF SCOPE (MULTI-REPO INFRA)** — OmegaPulsar is a single repo using in-repo append-only `evidence/`, GitHub Actions `evidence-immutable.yml`, and explicit user approval before any `public` push. |
| **7** | **Pinned CI Action Commit SHAs & SPDX SBOM (`sbom.yml`)** | Pins every GitHub Action (`actions/checkout`, etc.) to a 40-hex commit SHA instead of `@v4` tags and emits an SPDX SBOM artifact on build. | **IMPLEMENTED** — Active in `.github/workflows/{ci,evidence-immutable,release,sbom}.yml` with 40-hex SHA-pinned actions and SPDX SBOM generation. |
| **8** | **Embedded Media `oMGa` Provenance Chunks & OS-Isolated Blind Breaker (`monons`/`WNOHANG`/`SIGKILL`)** | Embeds cryptographic `oMGa` ancillary chunks inside PNG/MP4 files and evaluates untrusted candidates in OS-isolated subprocesses under a hard `SIGKILL` watchdog (`rc=78`, zero orphans, `REJECT_AGGREGATE_CHEAT` `rc=75`, `REJECT_SEALED_CASE_FAIL`). | **OUT OF SCOPE FOR 1.0.0 (POST-1.0.0)** — OmegaPulsar currently enforces SHA-256 receipts in `evidence/`, `pixel_verify.om`, and `bin/spv2mp4 --verify` 1-bit tamper rejection. |
| **9** | **Turing Calibration Blinding & Preregistration (`calibration/`)** | Formal preregistration and blinding protocols for statistical model/hardware calibration experiments. | **OUT OF SCOPE (RESEARCH-ONLY)** — Belongs to `omega-mv` research experiments, not local image/video studio execution. |
| **10** | **Multi-Layer `FOLDERS.md`, `CONTRIBUTORS.md` & Standalone `OMEGA-SYSTEM-PROMPT.md`** | Maintains per-folder rule ledgers across 1,575 units, per-commit contributor credit files, and a dedicated compiler prompt pack checked by CI. | **OUT OF SCOPE (SCALE-SPECIFIC)** — Covered cleanly at OmegaPulsar's current module scale by `AGENTS.md`, `src/UNITS.tsv`, and this Handbook. |
