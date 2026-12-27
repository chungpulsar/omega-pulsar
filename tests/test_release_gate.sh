#!/bin/sh
# SPDX-License-Identifier: MIT
# Self-testing Release Governance Gate (positive check + 6 shadow-copy negative-control mutants).
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
OMC="${OMC:-}"
if [ -z "$OMC" ] || [ ! -x "$OMC" ]; then
  for cand in "$ROOT/omc-x86_64" "$HOME/lab/omega-mv/seed/out/omc-x86_64" "$(command -v omc-x86_64 2>/dev/null || true)" "$(command -v omc 2>/dev/null || true)"; do
    if [ -n "$cand" ] && [ -x "$cand" ]; then
      OMC="$cand"
      break
    fi
  done
fi
if [ -z "$OMC" ] || [ ! -x "$OMC" ]; then
  echo "RELEASE_GATE FAIL missing omc compiler" >&2
  exit 1
fi

W=$(mktemp -d "${TMPDIR:-/tmp}/sp_relgate.XXXXXX")
trap 'rm -rf "$W"' EXIT INT TERM

{
  printf 'target x86linux\nom2\n'
  cat "$ROOT/src/img/08_sha256.om" "$ROOT/tests/release_gate.om"
} | "$OMC" > "$W/release_gate"
chmod 755 "$W/release_gate"

# 1. Positive test on live repo
"$W/release_gate" "$ROOT"

# Helper: create lightweight shadow copy of mutable governance files
make_shadow() {
  dst="$1"
  rm -rf "$dst"
  mkdir -p "$dst/release" "$dst/models" "$dst/docs/adr"
  cp "$ROOT/LICENSE" "$ROOT/README.md" "$ROOT/AGENTS.md" "$ROOT/build.om" "$ROOT/REVIEW-LESSONS.md" "$dst/"
  cp "$ROOT/release/CURRENT.tsv" "$dst/release/"
  cp "$ROOT/models/"*.tsv "$dst/models/"
  cp "$ROOT/docs/ROADMAP-1.0.md" "$dst/docs/"
  cp "$ROOT/docs/adr/0001-worker-ipc-and-gates.md" "$dst/docs/adr/"
}

expect_fail() {
  name="$1"
  dir="$2"
  want="$3"
  set +e
  out=$("$W/release_gate" "$dir" 2>&1)
  rc=$?
  set -e
  if [ "$rc" -eq 0 ]; then
    echo "RELEASE_GATE_SELFTEST FAIL mutant '$name' unexpectedly PASSED" >&2
    exit 1
  fi
  case "$out" in
    *"$want"*) ;;
    *)
      echo "RELEASE_GATE_SELFTEST FAIL mutant '$name' wrong error: got='$out' want='$want'" >&2
      exit 1
      ;;
  esac
}

# Mutant 1: missing release/CURRENT.tsv
make_shadow "$W/m1"
rm -f "$W/m1/release/CURRENT.tsv"
expect_fail "missing_current_tsv" "$W/m1" "missing or invalid release/CURRENT.tsv"

# Mutant 2: tampered LICENSE
make_shadow "$W/m2"
printf '\ntampered\n' >> "$W/m2/LICENSE"
expect_fail "tampered_license" "$W/m2" "LICENSE sha256 mismatch"

# Mutant 3: drifted omc_sha256 in AGENTS.md
make_shadow "$W/m3"
sed -i 's/cc47de7a34216324f027cf91e2a12b1f0cda1e9f598622cd82c685b08f7cf819/0000000000000000000000000000000000000000000000000000000000000000/g' "$W/m3/AGENTS.md"
expect_fail "drifted_omc_sha256" "$W/m3" "AGENTS.md omc_sha256 drift"

# Mutant 4: missing model preset
make_shadow "$W/m4"
rm -f "$W/m4/models/flux3-klein.tsv"
expect_fail "missing_preset" "$W/m4" "missing model preset"

# Mutant 5: injected LicenseRef-SRCL header in README.md
make_shadow "$W/m5"
printf '\n<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->\n' >> "$W/m5/README.md"
expect_fail "injected_srcl" "$W/m5" "SRCL license string detected"

# Mutant 6: leaked /home/ path in README.md
make_shadow "$W/m6"
printf '\n/home/dev/secret\n' >> "$W/m6/README.md"
expect_fail "leaked_home_path" "$W/m6" "/home/ path leak detected"

echo "RELEASE_GATE_SELFTEST PASS positive=1 mutants=6/6"
