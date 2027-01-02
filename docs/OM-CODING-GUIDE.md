# OmegaPulsar Omega (`.om`) Coding Guide

Complete, practical coding reference for writing clean, minimal, high-performance, bug-free **Pure Omega 2.1.7 (`x86linux`)** in OmegaPulsar — distilled from Omega's normative specs (`OMEGESE.md`, `omegese-om2.md`, `omegese-om2-errata.md`, `X86-LINUX.md`, `OM2-TUTORIAL.md`, and `docs/handbook/`).

---

## 1. Unit Headers, Profiles & Modes

Directives must appear at the top of the unit (after any leading blank lines or `note` comments):

| Header | Meaning |
|---|---|
| `target x86linux` | **Must be exact line 1 (byte 0, no extra whitespace)** when targeting x86-64 Linux. |
| `om2` | Opts into the frozen **OM-2** profile (`view T *`, `part`, `layout`, `abstract`/`seal`, `fresh`, `unroll`, `inline`, `rotr`/`rotl`, `requires`/`ensures`/`invariant`). |
| `om2 diag` | Emits machine-readable diagnostics (`omc-diag`, `omc-site`, `omc-check erased\|kept`) to stderr. |
| `om2 release` | Type- and purity-checks `requires`/`ensures`/`invariant` contracts, then erases their runtime checks in the emitted binary. |
| `om2 fmt` | Lexical formatter (must be at byte 0). Guarantees `compile(fmt(x)) == compile(x)`, preserves `note` and `text` lines byte-for-byte, refuses CR or trailing blank lines (`error 6`). |
| `usage` | Prints `omc-use 1 arena=... top=... waste=... full=...` to audit compiler table/arena usage without emitting a binary. |

> **Never execute the output of a non-zero compile:** A compiler refusal may still leave partial bytes on stdout if not gated on `omc` exit code `0`.

---

## 2. Core Syntax, Types & Hygiene

### 2.1 Prefix Expressions & Statement Structure
- **One statement per line, whitespace-delimited, `end` closes every block** (no semicolons, no commas, no braces, no operator-precedence tables).
- **Prefix operators:** The operator comes *before* its operands:
  - `add mul r r 4` always means `(r * r) + 4`.
  - Optional grouping parentheses `(expr)` are allowed for readability and emit zero extra code.
- **Comments:** `note ...` comments out the rest of the line.
- **No short-circuiting on prefix `and` / `or`:** Both operands of `and`/`or` on `bool` **always evaluate eagerly**.
  ```omega
  note WRONG: if i == n, get a i traps 103 even though lt i n is false!
  if and lt i n eq get a i 0

  note RIGHT: nest two ifs so the bounds check guards the read
  if lt i n
    if eq get a i 0
      ...
    end
  end
  ```
  *(Inside opt-in `short { ... }` blocks, `and`/`or`/`&&` DO short-circuit.)*

### 2.2 Built-In Scalar Types (Zero Implicit Casts)

| Omega Type | Width | Semantics |
|---|---:|---|
| `bool` | 1 B | `true` / `false`; never converts implicitly to/from integers |
| `uchar`, `ushort`, `uint`, `ulong` | 1 / 2 / 4 / 8 B | Unsigned integers; wrap modulo 2^w |
| `byte`, `short`, `int`, `long` | 1 / 2 / 4 / 8 B | Signed integers; **trap (`101`) on overflow** |
| `f32`, `f64` | 4 / 8 B | IEEE-754 binary32 / binary64 (exact decimal literal conversion; no implicit FMA) |
| `void` | - | Return type only |

- Mixing types in an expression is `error 7`; every conversion is explicit (`ulong x`, `f32 n`, `int v`).
- **No bare ambiguous literals (`error 11`):** `x = 5` (new local) or `add 1 2` is refused; write `x = ulong 5` or `add ulong 1 2`.
- **Hex literals (OM-2):** `0x` followed by 1..16 **lowercase** `0-9a-f` digits only (`0X`, uppercase `A-F`, `_`, or `-0x...` is `error 6`; out-of-range like `int 0xffffffff` is `error 8` — no two's-complement reinterpretation).

### 2.3 Compile-Time Hygiene Rules
- **Definite use:** Every local variable written in a scope **must be read** before that scope closes (catches typos like `rte a`).
- **No shadowing:** Re-declaring a name visible in an outer scope is `error 10`.
- **No dead code:** Statements after `ret`, `break`, `continue`, `trap`, or `exit` in the same block are `error 17`.
- **No falling off non-`void` functions:** Missing `ret` is `error 18`.

---

## 3. The Four Memory Laws & Run-Time Pools

Omega achieves memory safety with **zero garbage collection, zero borrow-checker lifetimes, and zero raw pointers**:

1. **No raw pointers / no pointer arithmetic:** Every memory access goes through a named array, `struct`, `layout`, or owned handle.
2. **No heap / no `free`:**
   - Local arrays (`arr = new T N init`) live on the fixed **8 MiB** call stack (max **4 MiB** of local arrays per function, `error 23`) and are allowed **only in the function's outermost block** (`error 9` inside `if`/`while`/`for`).
   - Fixed globals (`global NAME T N`) live in static storage (max **16,777,216** elements per array, **1 GiB** total, `error 23`).
3. **No aliasing (`error 19`):**
   - A `global` array can **never** be passed as a function argument.
   - The same array can **never** be passed twice in a single function call (including via `part`).
   - Inside any function, two array parameters (`view`/`edit`) are guaranteed non-overlapping.
4. **Explicit lengths everywhere (`len A`):**
   - No NUL-terminated strings. Every array, `text`, slice, and pool carries its exact element count.
   - Constant indices `0..4095` into fixed-size arrays are checked at compile time (`error 21`) and lower to zero-overhead immediate offsets.
   - All dynamic indices and all indices into unsized views (`view T *`) or pools are checked at runtime (`trap 3` -> exit `103`).

### Run-Time Pools (`global NAME T *` and `enlarge`)
For workloads whose size depends on input (such as 9.4 MP PNGs or dynamic arenas):

```omega
global arena uchar *

fn ensure_cap need ulong to int
  if gt need len arena
    rc = enlarge arena need
    if lt rc 0
      ret -1
    end
  end
  ret 0
end
```
- Starts at length `0`; `rc = enlarge P n` (`n` `ulong`, `rc` `long`, must be the entire RHS of an assignment) grows monotonically via Linux `mmap(9)`/`mremap(25)`, zero-filling new pages. Never shrinks; no `free`.
- Returns `0` on success, `-22` (`-EINVAL`) on byte-size `>= 2^63`, `-12` (`-ENOMEM`) on host refusal (pool stays intact).
- Never pass a pool as an argument or to `part` (`error 19`).
- **High-water-mark pattern:** Long-lived workers track their own logical `used` length and reuse the pool across requests instead of enlarging repeatedly.

---

## 4. High-Leverage OM-2 & Omega 2.1.7 Idioms

### 4.1 Unsized Views (`view T *`, `edit T *`) & Overflow-Free Slicing (`part A o k`)
```omega
om2
fn sum_slice a view uchar * to ulong
  acc = ulong 0
  for i ulong len a bound 1048576
    acc = add acc ulong get a i
  end
  ret acc
end

fn caller buf view uchar * off ulong n ulong to ulong
  ret sum_slice part buf off n
end
```
- Sized arrays can be passed directly to unsized `view T *` / `edit T *` parameters on any function (erratum E2).
- `part A o k` is valid **only** as a call argument to an unsized parameter. It checks `o <= len A` then `k <= len A - o` without ever forming a wrapping `o + k` sum.

### 4.2 Wire-Format `layout` vs. Stack `struct`
Use `layout` for exact binary headers (PNG, QOI, SPV1, WAV, MP4, GGUF, safetensors) and `struct` for grouping stack values (and staying under the 6-parameter-slot ceiling):

```omega
om2
layout spv_hdr 16
  field magic uint at 0 little
  field w     uint at 4 little
  field h     uint at 8 little
  field fps   uint at 12 little
end

fn read_w hdr view spv_hdr to uint
  ret get hdr w
end
```
- `layout L SIZE` (`SIZE 1..4096`, before first `fn`, 8-byte max names for layout/fields): overlapping or past-`SIZE` fields fail at compile time (`error 29`).
- Omitted `COUNT` = scalar (`get c F`); explicit `COUNT` (even `1`) = array (`get c F i`) (erratum E5).
- `struct S f1 T [N] ... end` (before first `fn`, 1..16 fields, max 64 8-byte cells): stack-allocated (`p = new S v1 .. vn` in outermost block), `sizeof S` / `offsetof S f` compile-time `ulong`. Passes in **1 parameter slot**. Never C-compatible.

### 4.3 Sealed Nominal Types (`abstract` / `holds` / `seal`)
```omega
om2
abstract v32 ulong
holds v32 dup32
fn v32mk x uint to v32
  ret seal v32 or shl ulong x 32 ulong x
end
```
- Only `v32mk` (`<NAME>mk`) may call `seal v32 ...` (`error 28` anywhere else).
- When the constructor body proves the invariant (exact body shape, no `note` inside), `omc` erases the runtime check and logs `omc-check 1 erased` under `om2 diag`.

### 4.4 Definite-Write Scratch (`fresh`)
```omega
om2
fn fill_scratch s edit uint 8 fresh to uint
  for i uint 8 unroll
    put s i add i 1
  end
  ret get s 7
end
```
- `N <= 64`. Reading any element before definite assignment, or passing `s` to a non-inline call/IO before initialization, is a compile-time error (`error 27`).

### 4.5 Executable Contracts (`requires` / `ensures` / `invariant`)
```omega
om2
fn clamp_dim w ulong to ulong
  requires ge w 64
  requires le w 4096
  ensures ge result 64
  ensures le result 4096
  ret and w not ulong 63
end
```
- `requires` / `ensures` (with read-only `result`) at function head (max 64); `invariant` at `while`/`for` head (checked on entry, backedge, and final false head; bypassed by `break`).
- Pure integer/bool/array/struct/layout reads only (no calls, floats, host words, or writes — `error 30`).
- False `requires` -> exit `109`; false `ensures`/`invariant` -> exit `110`. Erased cleanly under `om2 release`.

### 4.6 Bounded `unroll`, `inline`, `rotr`/`rotl` & `match` Jump Tables
- `for i T K unroll`: `K` in `1..64`, no `break`/`continue` targeting the unrolled loop. Enables constant folding and sized-array bounds-check elimination (`idx <= 4095`).
- `fn ... to T inline`: no `new`, non-recursive, max depth `4`, max `65,536` expansion fuel per function (`error 14`).
- `rotr x n` / `rotl x n`: unsigned only, `x` and `n` **must have the same type** (erratum E7). Lowers to single `ROR`/`ROL` instruction.
- `match k` / `case 0` / `case 1` / `else` / `end`: emits dense 2-byte offset jump tables on `x86linux`.

### 4.7 Compact `short { ... }` Blocks & Zero-Copy `argview(i)` (Omega 1.6+)
- **Opt-in `short { ... }`** lowers infix expressions, short-circuit `and`/`or`/`&&`/`!`, `to`, `in`, `min`/`max`/`abs`, `min=`/`max=`, direct slice iteration (`for x in s`, `for i, x in s`), `#s` length, and checked reductions (`sum`, `count`, `max`, `all`, `any`) to the same bounds-checked Pure Omega.
- **Zero-copy `argview(i)`:** Returns a bounds-checked read-only view of `argv[i]` on `x86linux` without copying into a fixed buffer (max `1,048,575` non-NUL bytes; traps exit `103` when missing or `>= 1 MiB`; refused as `edit` with `error 20`).

---

## 5. Exact Limits, `x86linux` Rules & Performance Patterns

### 5.1 Hard Compiler Limits

| Limit | Ceiling | Failure |
|---|---:|---|
| Parameter slots per `fn` | **6 slots** (scalar/sized/layout/struct/out = 1, `view T *`/`edit T *` = 2) | `error 9` |
| Live operand registers per `fn` | **16** (no general spilling) | `error 12` |
| Program stack | **8 MiB** | `trap 6` (exit `106`) |
| Local `new` arrays per `fn` | **4 MiB** (outermost block only) | `error 23` / `error 9` |
| Fixed `global` arrays | **16,777,216** elements/array, **1 GiB** total | `error 23` |
| Default loop `bound` (`while`, dynamic `for`) | **1,000,000** (explicit `bound N` up to `2^63 - 1`) | `trap 4` (exit `104`) |
| Identifier length | **63 bytes** (8 bytes for `abstract`, `layout`, layout fields, IR names) | `error 13` |
| `unroll` / `inline` / fuel | `K <= 64` / depth `<= 4` / `65,536` fuel | `error 14` |
| `struct` / `layout` / `abstract` / `fresh` / `export` | 16 / 16 (256 fields) / 16 / 16 per fn / 32 exports | `error 14` |

### 5.2 `x86linux` Backend Specifics
- **No `fma`** on `x86linux` (`error 9`, baseline SSE2 — no unfused fallback).
- **No `dit`, `scrub`, or `execpure`** on `x86linux` (`error 25`, AArch64-only).
- **`fopen` flags:** Pass Linux `asm-generic` flag constants; `xoflags` automatically remaps `O_DIRECTORY`, `O_NOFOLLOW`, `O_DIRECT`, and `O_LARGEFILE` for x86-64.
- **CPU worker affinity:** `cpuset`, `cpuget`, `cpunow`, `setprio`, `getprio` are built-in `x86linux` host words.

### 5.3 Hot-Loop Performance Idioms (`x86linux`)
1. **Prefer `for i ulong k bound N` over `while` (`xforval`):** When `i` and `k` are unmodified in the loop body, `x86linux` clamps `lim = min(k, N)` once with `cmov` and emits a tight `rel8` latch branch instead of decrementing a fuel counter in memory every iteration.
2. **Keep hot leaf helpers `<= 7` live values (`x_nofrm`):** Pure leaf functions using `<= 7` physical slots emit **zero prologue/epilogue** on `x86linux`.
3. **Self-tail calls (`s_tco`):** 1..6-arg scalar self-tail calls optimize to direct jumps.
4. **Unroll small fixed rounds (`for i uint K unroll`):** Eliminates loop branches and folds constant indices `<= 4095` into unchecked immediate offsets (Omega's OM-2 SHA-256 achieved 1.38x bulk speedup and 2.3x small-update speedup via `layout` + `rotr` + `unroll`).

---

## 6. Complete Error Code & Runtime Trap Reference

### 6.1 Compiler Error Codes (`omc: line N: error K`, exit `K`)

| Code | Meaning | Common Cause / Fix |
|---:|---|---|
| `3` | Unknown name or field | Typo, or using OM-2 word (`rotr`) without `om2` header |
| `4` | Premature end of line | Missing operand in prefix expression |
| `5` | Trailing tokens on line | Extra argument after complete expression |
| `6` | Malformed literal / CR / trailing blank | Uppercase `0X`/`A-F` hex, CR (`\r`), or blank lines in `om2 fmt` |
| `7` | Type mismatch | Mixing `int`/`ulong`/`f32` without explicit cast |
| `8` | Literal out of range | `uint 0x100000000`, `int 0xffffffff`, or `unroll` `K == 0` / `K > 64` |
| `9` | Word in disallowed place | `> 6` param slots, `new` inside `if`/`while`, `part` outside call, `fma` on `x86linux` |
| `10` | Duplicate / shadowed name | Re-declaring an outer local or duplicate `fn`/field name |
| `11` | Ambiguous bare literal | `x = 5` (new var) or `add 1 2` — add explicit type (`ulong 5`) |
| `12` | Out of registers (`> 16` live) | Split expression into helper or reduce simultaneously live locals |
| `13` | Name too long | `> 63` bytes (`> 8` bytes for `layout`/`abstract`/layout field) |
| `14` | Capacity / expansion fuel exceeded | Deep `inline`/`unroll` (`> 65,536` fuel) or `> 32` exports |
| `15` | Missing `end` | Unclosed `if` / `while` / `for` / `fn` / `struct` / `layout` |
| `16` | Syntax error / reserved word | Missing `om2` before `view T *`, or naming a `fn` after a reserved word |
| `17` | Unreachable code | Statement after `ret` / `break` / `continue` / `trap` / `exit` |
| `18` | Missing `ret` | Non-`void` function can fall off the end |
| `19` | Aliasing violation | Passing a `global` array as an argument, or same array twice in one call |
| `20` | Write to read-only buffer | `put` into `view`, `text`, or `argview(i)` |
| `21` | Constant index out of bounds | Compile-time OOB on a fixed-size array |
| `23` | Array / global size limit exceeded | Local `new` `> 4 MiB`, fixed global `> 16M` elems or `> 1 GiB` total |
| `25` | Unsupported on target | AArch64-only word (`dit`/`scrub`/`execpure`) on `x86linux` |
| `27` | Unwritten `fresh` element read | Element not definitely assigned before read/call |
| `28` | Constructor discipline (`seal`) | Calling `seal` outside `<NAME>mk` or bad `holds` rule |
| `29` | Invalid `layout` | Field overlaps another field or extends past `SIZE` |
| `30` | Invalid contract | Impure expression (call, float, host word, write) in `requires`/`ensures`/`invariant` |

### 6.2 Runtime Trap Codes (Exit `100 + code` in Program Mode)

| Code | Exit | Condition |
|---:|---:|---|
| `1` | `101` | Signed integer overflow (`add`/`sub`/`mul`/`neg`/`shl`/`INT_MIN / -1`) |
| `2` | `102` | Division or remainder by zero |
| `3` | `103` | Array / slice / `part` / `argview` / host-buffer out-of-bounds |
| `4` | `104` | Loop `bound N` exhaustion |
| `5` | `105` | Checked integer narrowing / unsigned-to-signed MSB conversion trap |
| `6` | `106` | Call stack / local-array stack overflow (8 MiB owned stack) |
| `7` | `107` | Shift or rotate count `>=` bit width |
| `8` | `108` | Checked assertion / invariant trap |
| `9` | `109` | Contract `requires` failure |
| `10` | `110` | Contract `ensures` / `invariant` failure, or kept `holds`/`seal` failure |
| `11..14` | `111..114` | Explicit `trap N` |

---

## 7. Operational Debugging, Testing & Harness Rules (From `omega-compiler` Skills)

1. **Verify the compiler SHA-256 before every task:** Match `omc-x86_64`'s actual SHA-256 against `release/CURRENT.tsv` (and live `https://omegese.com/CURRENT.tsv` when online; if offline, state freshness as unverified). Never execute an artifact with a failed checksum, and keep explicit historical pins for reproductions.
2. **Never blindly raise `bound N` to silence `trap 4` (`104`):** Derive `N` from the input contract, verify loop progress, and test the exact boundary.
3. **Always test 3 cases per change:** (a) an ordinary input, (b) the smallest permitted input, and (c) one invalid input — comparing exact stdout bytes AND process exit status. Keep a reduced failing example for regressions.
4. **Always check process exit status even when stdout looks right:** A program can print valid output and still trap `103` or `104` afterward.
5. **Keep compile vs. run streams strictly separate:** Separate compiler stderr/exit from executable stdout/stderr/exit, and never execute output unless compile `rc == 0`.
6. **Count `omc: line N: error K` in the exact concatenated input:** Prepending `target x86linux` or `om2` shifts line numbers by +1 per header line.
7. **Handle partial `read`/`write` cleanly:** Check signed return values (`< 0`) before converting to an unsigned offset, advance by the returned byte count, and stop on short/failed writes.
8. **Watch out for `return`:** `return` is not a keyword — it parses as a local variable! Always use `ret`.
9. **Post-repair dual re-check:** After fixing a bug, run **both** the formerly failing case and a nearby success case; leave intentional rejection fixtures untouched.
10. **`.expect` fixture pattern:** Pair standalone examples with a tiny `.expect` file (`compile` rc, `exit` rc, optional `.stdout` exact bytes, or expected `stderr` line).

---

## 8. Multi-File Composition & OmegaPulsar Adoption Checklist

- **Ordered concatenation (no hidden imports):** Units compose in explicit source order (tracked in `build.om` and `src/UNITS.tsv`), prefixed once with `target x86linux\nom2\n`. Forward function calls are automatic, but `const`, `struct`, `layout`, and `abstract` must precede the first `fn`.
- **Mandatory release gate:** Before packaging or tagging any release, run `./build check` (static `omc` type/contract check across all units) and `./build receipts` (verifying pinned `omc 2.1.7` deterministic compile receipts with `OMC_RECEIPT=1`) via `./build release-gate`.
- **High-value Omega 2.1.7 upgrades available for OmegaPulsar:**
  1. `src/img/08_sha256.om`: switch manual `sh_rotr` + rolled loops to native `rotr` + `unroll` + `layout`.
  2. Binary codecs (`03_png`, `07_spv`, `09_wav`, `10_mp4_av`, `gguf`, `st_read`): adopt `layout` for compile-time offset/endianness verification (`error 29`).
  3. CLI/build arg parsing (`build.om`, `src/03_config.om`): adopt zero-copy `argview(i)`.
  4. Buffer slicing (`worker_io.om`, `04_recipes.om`, `07_repl.om`): adopt `part A o k`.
  5. Dispatch tables (`02_deflate.om`, `12_mp4_read.om`, `spv_asm.om`, `src/ui/`): adopt `match` jump tables.
  6. Core invariants (`mask_edit.om`, `worker_io.om`, `02_deflate.om`): add `requires`/`ensures`/`invariant` with exit `109`/`110` negative controls.
  7. Hot pixel/VAE/mask loops: prefer `for i ulong k bound N` (`xforval`) and `<= 7`-slot leaf helpers (`x_nofrm`).
