#!/bin/sh
# SPDX-License-Identifier: MIT
# Cross-platform compilation & binary-format gate for x86linux, a64linux, and a64macos.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
OMC="${OMC:-}"
if [ -z "$OMC" ] || [ ! -x "$OMC" ]; then
  for cand in "$ROOT/omc-x86_64" "${HOME:-}/lab/omega-mv/seed/out/omc-x86_64" "$(command -v omc-x86_64 2>/dev/null || true)" "$(command -v omc 2>/dev/null || true)"; do
    if [ -n "$cand" ] && [ -x "$cand" ]; then
      OMC="$cand"
      break
    fi
  done
fi
if [ -z "$OMC" ] || [ ! -x "$OMC" ]; then
  echo "OS_CROSS_COMPILE_TEST FAIL missing omc compiler" >&2
  exit 1
fi

W=$(mktemp -d "${TMPDIR:-/tmp}/sp_xcompile.XXXXXX")
trap 'rm -rf "$W"' EXIT INT TERM

compile_cli() {
  tgt="$1"
  shim="$2"
  out="$3"
  {
    printf 'target %s\nom2\n' "$tgt"
    tail -n +3 "$ROOT/src/01_rt.om"
    cat "$ROOT/$shim" \
        "$ROOT/src/02_buf.om" \
        "$ROOT/src/03_config.om" \
        "$ROOT/src/04_recipes.om" \
        "$ROOT/src/05_worker.om" \
        "$ROOT/src/06_presets.om" \
        "$ROOT/src/07_repl.om" \
        "$ROOT/src/08_agent.om"
  } | "$OMC" --target "$tgt" --out "$out"
  chmod 0755 "$out"
}

compile_spv2mp4() {
  tgt="$1"
  out="$2"
  {
    printf 'target %s\nom2\n' "$tgt"
    tail -n +3 "$ROOT/src/img/01_io.om"
    cat "$ROOT/src/img/02_deflate.om" \
        "$ROOT/src/img/03_png.om" \
        "$ROOT/src/img/04_qoi.om" \
        "$ROOT/src/img/05_raw.om" \
        "$ROOT/src/img/07_spv.om" \
        "$ROOT/src/img/08_sha256.om" \
        "$ROOT/src/img/09_wav.om" \
        "$ROOT/src/img/10_mp4_av.om" \
        "$ROOT/src/img/11_spv2mp4.om"
  } | "$OMC" --target "$tgt" --out "$out"
  chmod 0755 "$out"
}

check_file_magic() {
  path="$1"
  want="$2"
  got=$(file -b "$path")
  case "$got" in
    *"$want"*) ;;
    *)
      echo "OS_CROSS_COMPILE_TEST FAIL magic mismatch for $path: got='$got' want='$want'" >&2
      exit 1
      ;;
  esac
}

# 1. x86linux: compile, verify ELF x86-64 magic, positive run + negative controls
compile_cli x86linux src/os/00_linux.om "$W/sigmapulsar-x86linux"
compile_spv2mp4 x86linux "$W/spv2mp4-x86linux"
check_file_magic "$W/sigmapulsar-x86linux" "ELF 64-bit LSB executable, x86-64"
check_file_magic "$W/spv2mp4-x86linux" "ELF 64-bit LSB executable, x86-64"

"$W/sigmapulsar-x86linux" --version >/dev/null
"$W/sigmapulsar-x86linux" --help >/dev/null

set +e
"$W/sigmapulsar-x86linux" --bogus-flag >/dev/null 2>&1
rc_bad_cli=$?
printf 'BAD!' > "$W/bad.mp4"
"$W/spv2mp4-x86linux" --verify "$W/bad.mp4" >/dev/null 2>&1
rc_bad_mp4=$?
set -e
if [ "$rc_bad_cli" -eq 0 ]; then
  echo "OS_CROSS_COMPILE_TEST FAIL x86linux CLI negative control unexpectedly passed" >&2
  exit 1
fi
if [ "$rc_bad_mp4" -eq 0 ]; then
  echo "OS_CROSS_COMPILE_TEST FAIL x86linux spv2mp4 --verify negative control unexpectedly passed" >&2
  exit 1
fi

# 2. a64linux: compile and verify ARM64 ELF magic
compile_cli a64linux src/os/00_linux.om "$W/sigmapulsar-a64linux"
compile_spv2mp4 a64linux "$W/spv2mp4-a64linux"
check_file_magic "$W/sigmapulsar-a64linux" "ELF 64-bit LSB executable, ARM aarch64"
check_file_magic "$W/spv2mp4-a64linux" "ELF 64-bit LSB executable, ARM aarch64"

# 3. a64macos: compile and verify Apple Silicon Mach-O arm64 magic
compile_cli a64macos src/os/00_macos.om "$W/sigmapulsar-a64macos"
compile_spv2mp4 a64macos "$W/spv2mp4-a64macos"
check_file_magic "$W/sigmapulsar-a64macos" "Mach-O 64-bit arm64 executable"
check_file_magic "$W/spv2mp4-a64macos" "Mach-O 64-bit arm64 executable"

# 4. Negative control: invalid target must fail compilation
set +e
printf 'target bogustarget\nom2\nfn main to int\nret 0\nend\n' | "$OMC" --out "$W/bad_tgt" >/dev/null 2>&1
rc_bad_tgt=$?
set -e
if [ "$rc_bad_tgt" -eq 0 ]; then
  echo "OS_CROSS_COMPILE_TEST FAIL invalid target negative control unexpectedly passed" >&2
  exit 1
fi

echo "OS_CROSS_COMPILE_TEST PASS targets=3/3 (x86linux,a64linux,a64macos)"
