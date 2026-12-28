#!/bin/sh
# SPDX-License-Identifier: MIT
# Commit-bound 4-model GPU qualification harness + Pure-Omega pixel verifier + append-only receipt & failure ledger.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
cd "$ROOT"

SUITE="full"
if [ "${1:-}" = "--stills" ]; then
  SUITE="stills"
elif [ "${1:-}" = "--wan22" ]; then
  SUITE="wan22"
fi

OMC="${OMC:-}"
if [ -z "$OMC" ] || [ ! -x "$OMC" ]; then
  for cand in "$ROOT/omc-x86_64" "${HOME:-}/lab/omega-mv/seed/out/omc-x86_64" "$(command -v omc-x86_64 2>/dev/null || true)" "$(command -v omc 2>/dev/null || true)"; do
    if [ -n "$cand" ] && [ -x "$cand" ]; then
      OMC="$cand"
      break
    fi
  done
fi

HEAD_SHA=$(git rev-parse --short HEAD 2>/dev/null || echo "unknown")
DIRTY=$(git status --porcelain 2>/dev/null | wc -l | tr -d ' ')
NOW_UTC=$(TZ=UTC date '+%Y-%m-%dT%H:%M:%SZ')
D="/tmp/sp_visual_gate"
rm -rf "$D" && mkdir -p "$D"

# Build Pure-Omega pixel verifier
{
  printf 'target x86linux\nom2\n'
  tail -n +3 "$ROOT/src/img/01_io.om"
  cat "$ROOT/src/img/02_deflate.om" "$ROOT/src/img/03_png.om" "$ROOT/tests/pixel_verify.om"
} | "$OMC" > "$D/pixel_verify"
chmod 755 "$D/pixel_verify"
"$D/pixel_verify" --self-test

REC="$D/gpu-gate-${HEAD_SHA}.tsv"
{
  printf 'git_head\t%s\n' "$HEAD_SHA"
  printf 'dirty\t%s\n' "$DIRTY"
  printf 'suite\t%s\n' "$SUITE"
  printf 'timestamp_utc\t%s\n' "$NOW_UTC"
  printf 'record_type\tid\tverdict\tbytes\tsha256\tartifact\n'
} > "$REC"

FAILS=0
log_case() {
  cid="$1"
  verdict="$2"
  fpath="$3"
  if [ "$verdict" = "FAIL" ]; then
    FAILS=$((FAILS + 1))
  fi
  if [ -f "$fpath" ]; then
    sz=$(wc -c < "$fpath" | tr -d ' ')
    h=$(sha256sum "$fpath" | awk '{print $1}')
  else
    sz=0
    h="none"
  fi
  printf 'case\t%s\t%s\t%s\t%s\t%s\n' "$cid" "$verdict" "$sz" "$h" "$(basename "$fpath")" >> "$REC"
}

log_bench() {
  if [ "$DIRTY" = "0" ]; then
    printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$NOW_UTC" "$HEAD_SHA" "$1" "$2" "${3:-0}" "$4" >> "$ROOT/bench/HISTORY.tsv"
  fi
}

run_agent_case() {
  out=$(./omegapulsar --agent "$@")
  LAST_PATH=$(printf '%s\n' "$out" | awk '/^path /{print $2}')
  LAST_MS=$(printf '%s\n' "$out" | awk '/^ms /{print $2}')
}

check_nonflat() {
  if "$D/pixel_verify" --nonflat "$1" >/dev/null 2>&1; then echo "PASS"; else echo "FAIL"; fi
}
check_mask() {
  if "$D/pixel_verify" --mask "$1" "$2" "$3" "$4" "$5" "$6" >/dev/null 2>&1; then echo "PASS"; else echo "FAIL"; fi
}
check_up() {
  if "$D/pixel_verify" --upscale "$1" "$2" >/dev/null 2>&1; then echo "PASS"; else echo "FAIL"; fi
}

run_agent_case --model flux3-klein --size 512x512 --steps 12 --seed 42 'a red fox sitting in fresh white snow, natural daylight, sharp wildlife photography'
F3B="$LAST_PATH"
cp "$F3B" "$D/01_f3_base.png"
v=$(check_nonflat "$D/01_f3_base.png")
log_case "01_f3_base" "$v" "$D/01_f3_base.png"
log_bench "flux3-klein" "01_f3_base" "$LAST_MS" "$v"

run_agent_case --model flux3-klein --size 512x512 --ref "$F3B" --steps 12 --seed 43 'the same red fox wearing a blue scarf on a sunny beach'
F3R="$LAST_PATH"
cp "$F3R" "$D/02_f3_ref.png"
v=$(check_nonflat "$D/02_f3_ref.png")
log_case "02_f3_ref" "$v" "$D/02_f3_ref.png"
log_bench "flux3-klein" "02_f3_ref" "$LAST_MS" "$v"

run_agent_case --model flux3-klein --init "$F3B" --region 140,40,232,160 --strength 0.95 --steps 12 --seed 44 'wearing a bright green wool beanie hat'
F3M="$LAST_PATH"
cp "$F3M" "$D/03_f3_mask.png"
v=$(check_mask "$D/01_f3_base.png" "$D/03_f3_mask.png" 140 40 232 160)
log_case "03_f3_mask" "$v" "$D/03_f3_mask.png"
log_bench "flux3-klein" "03_f3_mask" "$LAST_MS" "$v"

run_agent_case --model flux3-klein --init "$F3B" --region 140,40,232,160 --ref "$F3R" --strength 0.90 --steps 12 --seed 45 'blue scarf wrapped on head'
F3MR="$LAST_PATH"
cp "$F3MR" "$D/04_f3_mask_ref.png"
v=$(check_mask "$D/01_f3_base.png" "$D/04_f3_mask_ref.png" 140 40 232 160)
log_case "04_f3_mask_ref" "$v" "$D/04_f3_mask_ref.png"
log_bench "flux3-klein" "04_f3_mask_ref" "$LAST_MS" "$v"

run_agent_case --model flux3-klein --init "$F3B" --size 1024x1024 --strength 0.35 --steps 4 --seed 46 'crisp details'
F3U="$LAST_PATH"
cp "$F3U" "$D/05_f3_up2x.png"
v=$(check_up "$D/01_f3_base.png" "$D/05_f3_up2x.png")
log_case "05_f3_up2x" "$v" "$D/05_f3_up2x.png"
log_bench "flux3-klein" "05_f3_up2x" "$LAST_MS" "$v"

run_agent_case --model sdxl-turbo --size 512x512 --steps 4 --seed 42 'a red fox sitting in fresh white snow, sharp photo'
SXB="$LAST_PATH"
cp "$SXB" "$D/06_sdxl_base.png"
v=$(check_nonflat "$D/06_sdxl_base.png")
log_case "06_sdxl_base" "$v" "$D/06_sdxl_base.png"
log_bench "sdxl-turbo" "06_sdxl_base" "$LAST_MS" "$v"

run_agent_case --model sdxl-turbo --init "$SXB" --region 128,128,256,256 --strength 0.95 --steps 4 --seed 43 'a blue lake'
SXM="$LAST_PATH"
cp "$SXM" "$D/07_sdxl_mask.png"
v=$(check_mask "$D/06_sdxl_base.png" "$D/07_sdxl_mask.png" 128 128 256 256)
log_case "07_sdxl_mask" "$v" "$D/07_sdxl_mask.png"
log_bench "sdxl-turbo" "07_sdxl_mask" "$LAST_MS" "$v"

run_agent_case --model sdxl-turbo --init "$SXB" --size 1024x1024 --strength 0.35 --steps 4 --seed 44 'sharp'
SXU="$LAST_PATH"
cp "$SXU" "$D/08_sdxl_up2x.png"
v=$(check_up "$D/06_sdxl_base.png" "$D/08_sdxl_up2x.png")
log_case "08_sdxl_up2x" "$v" "$D/08_sdxl_up2x.png"
log_bench "sdxl-turbo" "08_sdxl_up2x" "$LAST_MS" "$v"

if [ "$SUITE" = "stills" ]; then
  log_case "09_wan_t2v" "NOT_RUN" "$D/09_wan_t2v.mp4"
  log_case "10_wan_i2v" "NOT_RUN" "$D/10_wan_i2v.mp4"
  log_case "11_ltx_t2v" "NOT_RUN" "$D/11_ltx_t2v.mp4"
  log_case "12_ltx_i2v" "NOT_RUN" "$D/12_ltx_i2v.mp4"
else
if [ -f models/wan2.2/Wan2.2-TI2V-5B-Q8_0.gguf ]; then
  run_agent_case --model wan22-ti2v-5b --size 384x256 --steps 12 --seed 47 'red fox walking in fresh white snow, natural daylight, sharp wildlife photography'
  W1="$LAST_PATH"
  if ./bin/spv2mp4 "$W1" "$D/09_wan_t2v.mp4" && ./bin/spv2mp4 --verify "$D/09_wan_t2v.mp4"; then v="PASS"; else v="FAIL"; fi
  log_case "09_wan_t2v" "$v" "$D/09_wan_t2v.mp4"
  log_bench "wan22-ti2v-5b" "09_wan_t2v" "$LAST_MS" "$v"
  run_agent_case --model wan22-ti2v-5b --init "$F3B" --size 384x256 --steps 12 --seed 48 'gentle falling snow, a red fox sitting in fresh white snow'
  W2="$LAST_PATH"
  if ./bin/spv2mp4 "$W2" "$D/10_wan_i2v.mp4" && ./bin/spv2mp4 --verify "$D/10_wan_i2v.mp4"; then v="PASS"; else v="FAIL"; fi
  log_case "10_wan_i2v" "$v" "$D/10_wan_i2v.mp4"
  log_bench "wan22-ti2v-5b" "10_wan_i2v" "$LAST_MS" "$v"
else
  log_case "09_wan_t2v" "BLOCKED_HARDWARE" "$D/09_wan_t2v.mp4"
  log_case "10_wan_i2v" "BLOCKED_HARDWARE" "$D/10_wan_i2v.mp4"
fi

if [ "$SUITE" = "wan22" ]; then
  log_case "11_ltx_t2v" "NOT_RUN" "$D/11_ltx_t2v.mp4"
  log_case "12_ltx_i2v" "NOT_RUN" "$D/12_ltx_i2v.mp4"
elif [ -f models/ltx2.5/ltx-2.5-22b-dev-Q4_K_M.gguf ]; then
  run_agent_case --model ltx25-22b --size 384x256 --steps 4 --audio --seed 49 'red fox in winter wind'
  L1="$LAST_PATH"
  L1W="${L1%.spv}.wav"
  if ./bin/spv2mp4 "$L1" "$D/11_ltx_t2v.mp4" && ./bin/spv2mp4 --verify "$D/11_ltx_t2v.mp4" && [ -f "$L1W" ] && [ "$(wc -c < "$L1W")" -gt 44 ]; then v="PASS"; else v="FAIL"; fi
  log_case "11_ltx_t2v" "$v" "$D/11_ltx_t2v.mp4"
  log_bench "ltx25-22b" "11_ltx_t2v" "$LAST_MS" "$v"
  run_agent_case --model ltx25-22b --init "$F3B" --size 384x256 --steps 4 --audio --seed 50 'fox looking around in wind'
  L2="$LAST_PATH"
  L2W="${L2%.spv}.wav"
  if ./bin/spv2mp4 "$L2" "$D/12_ltx_i2v.mp4" && ./bin/spv2mp4 --verify "$D/12_ltx_i2v.mp4" && [ -f "$L2W" ] && [ "$(wc -c < "$L2W")" -gt 44 ]; then v="PASS"; else v="FAIL"; fi
  log_case "12_ltx_i2v" "$v" "$D/12_ltx_i2v.mp4"
  log_bench "ltx25-22b" "12_ltx_i2v" "$LAST_MS" "$v"
else
  log_case "11_ltx_t2v" "BLOCKED_HARDWARE" "$D/11_ltx_t2v.mp4"
  log_case "12_ltx_i2v" "BLOCKED_HARDWARE" "$D/12_ltx_i2v.mp4"
fi
fi

if [ "$DIRTY" = "0" ]; then
  mkdir -p "$ROOT/evidence"
  RSHA=$(sha256sum "$REC" | awk '{print substr($1,1,12)}')
  DEST="$ROOT/evidence/gpu-gate-${HEAD_SHA}.${RSHA}.tsv"
  if [ ! -e "$DEST" ]; then
    cp "$REC" "$DEST"
    echo "RECEIPT WRITTEN $DEST"
  fi
  LEDGER="$ROOT/evidence/FAILURE_LEDGER.tsv"
  if [ ! -f "$LEDGER" ]; then
    printf 'timestamp_utc\tgit_head\tverdict\tfails\treceipt\n' > "$LEDGER"
  fi
  OV="ADMIT"
  if [ "$FAILS" -gt 0 ]; then OV="REJECT"; fi
  printf '%s\t%s\t%s\t%s\t%s\n' "$NOW_UTC" "$HEAD_SHA" "$OV" "$FAILS" "$(basename "$DEST")" >> "$LEDGER"
else
  echo "NOTE: dirty tree (dirty=$DIRTY); receipt kept in $REC (not written to immutable evidence/)"
fi

ls -lh "$D"
if [ "$FAILS" -gt 0 ]; then
  echo "GPU_FEATURE_MATRIX_TEST FAIL fails=$FAILS" >&2
  exit 1
fi
