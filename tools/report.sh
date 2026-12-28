#!/bin/sh
# SPDX-License-Identifier: MIT
# Machine-generated OmegaPulsar readiness report (zero hand-typed metrics).
# Reads release/CURRENT.tsv, git HEAD/dirty state, and immutable evidence/*.tsv receipts.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
CUR="$ROOT/release/CURRENT.tsv"
tsv_get() { awk -F'\t' -v k="$1" '$1==k{print $2; exit}' "$CUR"; }

VER=$(tsv_get release_version)
OMC_VER=$(tsv_get omc_version)
OMC_SHA=$(tsv_get omc_sha256)
LIC_SHA=$(tsv_get license_sha256)
HEAD_SHA=$(git -C "$ROOT" rev-parse --short HEAD 2>/dev/null || echo "unknown")
DIRTY=$(git -C "$ROOT" status --porcelain 2>/dev/null | wc -l | tr -d ' ')
NOW_UTC=$(TZ=UTC date '+%Y-%m-%dT%H:%M:%SZ')

printf '# OmegaPulsar Machine-Generated Status Report\n\n'
printf -- '- **Generated (UTC):** `%s`\n' "$NOW_UTC"
printf -- '- **Git HEAD:** `%s` (`dirty=%s`)\n' "$HEAD_SHA" "$DIRTY"
printf -- '- **Target Release (`release/CURRENT.tsv`):** `%s`\n' "$VER"
printf -- '- **Compiler Pin:** Omega `%s` (`%s`)\n' "$OMC_VER" "$OMC_SHA"
printf -- '- **License SHA-256:** `%s`\n\n' "$LIC_SHA"

printf '## Immutable Qualification Receipts (`evidence/`)\n\n'
if [ -d "$ROOT/evidence" ] && ls "$ROOT/evidence/gpu-gate-"*.tsv >/dev/null 2>&1; then
  printf '| Receipt File | Commit | Dirty | Pass | Fail | Not Run | Visually Verified |\n'
  printf '|---|---|---|---:|---:|---:|---:|\n'
  for f in "$ROOT/evidence/gpu-gate-"*.tsv; do
    bn=$(basename "$f")
    csha=$(awk -F'\t' '$1=="git_head"{print $2; exit}' "$f")
    cdty=$(awk -F'\t' '$1=="dirty"{print $2; exit}' "$f")
    np=$(awk -F'\t' '$1=="case" && ($3=="PASS" || $3=="VISUALLY_VERIFIED"){n++} END{print n+0}' "$f")
    nf=$(awk -F'\t' '$1=="case" && $3=="FAIL"{n++} END{print n+0}' "$f")
    nn=$(awk -F'\t' '$1=="case" && $3=="NOT_RUN"{n++} END{print n+0}' "$f")
    nv=$(awk -F'\t' '$1=="case" && $3=="VISUALLY_VERIFIED"{n++} END{print n+0}' "$f")
    printf '| `%s` | `%s` | `%s` | %s | %s | %s | %s |\n' "$bn" "${csha:-unknown}" "${cdty:-?}" "$np" "$nf" "$nn" "$nv"
  done
else
  printf '_No GPU qualification receipts recorded yet under `evidence/`. Run `./build test-gpu` on a clean tree (`dirty=0`) to generate one._\n'
fi
