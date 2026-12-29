#!/bin/sh
# SPDX-License-Identifier: MIT
# Self-testing Release Governance Gate (positive check + 16 shadow-copy negative-control mutants).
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

# 1. Positive test on live repo + UNITS.tsv completeness + LESSONS.tsv gate-name audit
"$W/release_gate" "$ROOT"

# Audit A: every src/**/*.om file on disk must be registered in src/UNITS.tsv
for f in $(cd "$ROOT" && find src -name "*.om" | sort); do
  if ! awk -F'\t' -v u="$f" '$1==u{found=1} END{exit !found}' "$ROOT/src/UNITS.tsv"; then
    echo "RELEASE_GATE FAIL unregistered module in src/UNITS.tsv: $f" >&2
    exit 1
  fi
done

# Audit E: every positive_gate named in docs/LESSONS.tsv must exist in build.om, tests/, or .github/workflows/
for g in $(awk -F'\t' 'NR>1 && $3!=""{print $3}' "$ROOT/docs/LESSONS.tsv" | sort -u); do
  if [ "$g" = "PRE_COMMIT_AND_CI" ]; then continue; fi
  if ! grep -rq "$g" "$ROOT/build.om" "$ROOT/tests/" "$ROOT/.github/workflows/"; then
    echo "RELEASE_GATE FAIL docs/LESSONS.tsv references unknown gate: $g" >&2
    exit 1
  fi
done

# Helper: create lightweight shadow copy of mutable governance files
make_shadow() {
  dst="$1"
  rm -rf "$dst"
  mkdir -p "$dst/release" "$dst/models" "$dst/docs/adr" "$dst/src"
  cp "$ROOT/LICENSE" "$ROOT/README.md" "$ROOT/AGENTS.md" "$ROOT/build.om" "$ROOT/REVIEW-LESSONS.md" "$dst/"
  cp "$ROOT/release/CURRENT.tsv" "$dst/release/"
  cp "$ROOT/models/"*.tsv "$dst/models/"
  cp "$ROOT/docs/ROADMAP-1.0.md" "$ROOT/docs/LESSONS.tsv" "$ROOT/docs/COMPATIBILITY.md" "$ROOT/docs/ENGINEERING-HANDBOOK.md" "$dst/docs/"
  cp "$ROOT/docs/adr/0001-worker-ipc-and-gates.md" "$ROOT/docs/adr/0002-staged-release-and-hardware-contract.md" "$ROOT/docs/adr/0003-hardening-and-rc-milestones.md" "$dst/docs/adr/"
  cp "$ROOT/src/UNITS.tsv" "$ROOT/src/01_rt.om" "$dst/src/"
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
CUR_OMC=$(awk -F'\t' '$1=="omc_sha256"{print $2}' "$ROOT/release/CURRENT.tsv")
sed -i "s|${CUR_OMC}|0000000000000000000000000000000000000000000000000000000000000000|g" "$W/m3/AGENTS.md"
expect_fail "drifted_omc_sha256" "$W/m3" "AGENTS.md omc_sha256 drift"

# Mutant 4: missing model preset
make_shadow "$W/m4"
rm -f "$W/m4/models/moss-image-sft.tsv"
expect_fail "missing_preset" "$W/m4" "missing model preset"

# Mutant 5: injected LicenseRef-SRCL header in README.md
make_shadow "$W/m5"
printf '\n<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->\n' >> "$W/m5/README.md"
expect_fail "injected_srcl" "$W/m5" "SRCL license string detected"

# Mutant 6: leaked /home/ path in README.md
make_shadow "$W/m6"
printf '\n/home/dev/secret\n' >> "$W/m6/README.md"
expect_fail "leaked_home_path" "$W/m6" "/home/ path leak detected"

# Mutant 7: missing docs/LESSONS.tsv
make_shadow "$W/m7"
rm -f "$W/m7/docs/LESSONS.tsv"
expect_fail "missing_lessons_tsv" "$W/m7" "missing governance doc"

# Mutant 8: malformed docs/LESSONS.tsv (missing negative_mutant column)
make_shadow "$W/m8"
printf 'L99\tbroken_row\tSOME_GATE\n' >> "$W/m8/docs/LESSONS.tsv"
expect_fail "malformed_lessons_tsv" "$W/m8" "malformed docs/LESSONS.tsv"

# Mutant 9: missing docs/COMPATIBILITY.md
make_shadow "$W/m9"
rm -f "$W/m9/docs/COMPATIBILITY.md"
expect_fail "missing_compatibility" "$W/m9" "missing governance doc"

# Mutant 10: missing src/UNITS.tsv
make_shadow "$W/m10"
rm -f "$W/m10/src/UNITS.tsv"
expect_fail "missing_units_tsv" "$W/m10" "missing governance doc"

# Mutant 11: drifted release_version in README.md
make_shadow "$W/m11"
CUR_VER=$(awk -F'\t' '$1=="release_version"{print $2}' "$ROOT/release/CURRENT.tsv")
sed -i "s|${CUR_VER}|0.0.0-bad|g" "$W/m11/README.md"
expect_fail "drifted_readme_version" "$W/m11" "README.md release_version drift"

# Mutant 12: leaked /home/ path in ADR
make_shadow "$W/m12"
printf '\n/home/dev/leak\n' >> "$W/m12/docs/adr/0001-worker-ipc-and-gates.md"
expect_fail "leaked_home_adr" "$W/m12" "/home/ path leak detected"

# Mutant 13: missing docs/ENGINEERING-HANDBOOK.md
make_shadow "$W/m13"
rm -f "$W/m13/docs/ENGINEERING-HANDBOOK.md"
expect_fail "missing_handbook" "$W/m13" "missing governance doc"

# Mutant 14: leaked /home/ path in ENGINEERING-HANDBOOK.md
make_shadow "$W/m14"
printf '\n/home/dev/leak\n' >> "$W/m14/docs/ENGINEERING-HANDBOOK.md"
expect_fail "leaked_home_handbook" "$W/m14" "/home/ path leak detected"

# Mutant 15: plaintext .env secret file present (zero-disk-secrets)
make_shadow "$W/m15"
printf 'API_KEY=secret\n' > "$W/m15/.env"
expect_fail "plaintext_dotenv" "$W/m15" "plaintext .env secret file detected"

# Mutant 16: drifted cli_version_line in src/01_rt.om
make_shadow "$W/m16"
CUR_CLI=$(awk -F'\t' '$1=="cli_version_line"{print $2}' "$ROOT/release/CURRENT.tsv")
sed -i "s|${CUR_CLI}|omegapulsar 0.0.0-bad|g" "$W/m16/src/01_rt.om"
expect_fail "drifted_cli_version" "$W/m16" "src/01_rt.om cli_version_line drift"

echo "RELEASE_GATE_SELFTEST PASS positive=1 mutants=16/16"
