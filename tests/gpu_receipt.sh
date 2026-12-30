#!/bin/sh
# SPDX-License-Identifier: MIT
# Commit-bound 2-preset (flux3-klein + ltx25-22b) GPU qualification harness + Pure-Omega pixel verifier + append-only receipt & failure ledger.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
cd "$ROOT"

SUITE="full"
if [ "${1:-}" = "--stills" ]; then
  SUITE="stills"
fi

OMC="${OMC:-}"
if [ -z "$OMC" ] || [ ! -x "$OMC" ]; then
  for cand in "$ROOT/omc-x86_64" "$(command -v omc-x86_64 2>/dev/null || true)" "$(command -v omc 2>/dev/null || true)"; do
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
W="$D/work"
rm -rf "$D" && mkdir -p "$W"
ln -s "$ROOT/models" "$W/models"
ln -s "$ROOT/bin" "$W/bin"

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
  out=$(cd "$W" && "$ROOT/omegapulsar" --agent "$@")
  rel=$(printf '%s\n' "$out" | awk '/^path /{print $2}')
  LAST_PATH="$W/$rel"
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

# G-01: flux3-klein base t2i (512x512 & 1024x1024, 4 steps, cfg=1.0)
run_agent_case --model flux3-klein --size 512x512 --steps 4 --cfg 1.0 --seed 42 'a red fox sitting upright in fresh white snow, natural daylight, sharp wildlife photography'
F3B="$LAST_PATH"
cp "$F3B" "$D/01_f3_base_512.png"
v=$(check_nonflat "$D/01_f3_base_512.png")
log_case "01_f3_base_512" "$v" "$D/01_f3_base_512.png"
log_bench "flux3-klein" "01_f3_base_512" "$LAST_MS" "$v"

run_agent_case --model flux3-klein --size 1024x1024 --steps 4 --cfg 1.0 --seed 42 'a sleek brass astronomical astrolabe on dark slate table, studio macro lighting, ultra crisp'
F3K="$LAST_PATH"
cp "$F3K" "$D/02_f3_base_1024.png"
v=$(check_nonflat "$D/02_f3_base_1024.png")
log_case "02_f3_base_1024" "$v" "$D/02_f3_base_1024.png"
log_bench "flux3-klein" "02_f3_base_1024" "$LAST_MS" "$v"

# G-02: flux3-klein --ref style/subject reference
run_agent_case --model flux3-klein --size 512x512 --ref "$F3B" --steps 4 --seed 102 'the same red fox wearing a royal blue knitted scarf on a sunny sandy beach'
F3R="$LAST_PATH"
cp "$F3R" "$D/03_f3_ref.png"
v=$(check_nonflat "$D/03_f3_ref.png")
log_case "03_f3_ref" "$v" "$D/03_f3_ref.png"
log_bench "flux3-klein" "03_f3_ref" "$LAST_MS" "$v"

# G-03: flux3-klein Masked Edit (--init + --region feathered blend)
run_agent_case --model flux3-klein --init "$F3B" --region 24,272,136,176 --strength 0.95 --steps 4 --seed 303 'a glowing vintage brass lantern resting in fresh white snow'
F3M="$LAST_PATH"
cp "$F3M" "$D/04_f3_mask.png"
v=$(check_mask "$D/01_f3_base_512.png" "$D/04_f3_mask.png" 24 272 136 176)
log_case "04_f3_mask" "$v" "$D/04_f3_mask.png"
log_bench "flux3-klein" "04_f3_mask" "$LAST_MS" "$v"

# G-04: flux3-klein Masked + --ref combined
run_agent_case --model flux3-klein --init "$F3B" --region 24,272,136,176 --ref "$F3K" --strength 0.95 --steps 4 --seed 404 'an ornate brass astrolabe lantern resting in fresh white snow'
F3MR="$LAST_PATH"
cp "$F3MR" "$D/05_f3_mask_ref.png"
v=$(check_mask "$D/01_f3_base_512.png" "$D/05_f3_mask_ref.png" 24 272 136 176)
log_case "05_f3_mask_ref" "$v" "$D/05_f3_mask_ref.png"
log_bench "flux3-klein" "05_f3_mask_ref" "$LAST_MS" "$v"

# G-05: flux3-klein Negative prompt + Auto-CFG (1.0 -> 2.5) A/B pair
run_agent_case --model flux3-klein --size 512x512 --steps 4 --seed 505 'a ceramic bowl of assorted fresh fruit on a sunlit oak kitchen table, crisp studio photography'
F3NA="$LAST_PATH"
cp "$F3NA" "$D/06a_f3_no_neg.png"
run_agent_case --model flux3-klein --size 512x512 --steps 4 --seed 505 --neg 'red, strawberries, red apples, cherries, raspberries, crimson, scarlet' 'a ceramic bowl of assorted fresh fruit on a sunlit oak kitchen table, crisp studio photography'
F3NB="$LAST_PATH"
cp "$F3NB" "$D/06_f3_neg_autocfg.png"
v=$(check_nonflat "$D/06_f3_neg_autocfg.png")
if [ "$v" = "PASS" ] && cmp -s "$D/06a_f3_no_neg.png" "$D/06_f3_neg_autocfg.png"; then
  v="FAIL"
fi
log_case "06_f3_neg_autocfg" "$v" "$D/06_f3_neg_autocfg.png"
log_bench "flux3-klein" "06_f3_neg_autocfg" "$LAST_MS" "$v"

# 2x Catmull-Rom / detail upscale check
run_agent_case --model flux3-klein --init "$F3B" --size 1024x1024 --strength 0.35 --steps 4 --seed 46 'crisp details'
F3U="$LAST_PATH"
cp "$F3U" "$D/07_f3_up2x.png"
v=$(check_up "$D/01_f3_base_512.png" "$D/07_f3_up2x.png")
log_case "07_f3_up2x" "$v" "$D/07_f3_up2x.png"
log_bench "flux3-klein" "07_f3_up2x" "$LAST_MS" "$v"

# G-06: flux3-klein LoRA discovery & application (models/lora/)
LORA_CAND=""
for lf in "$ROOT"/models/lora/*.safetensors "$ROOT"/models/lora/*.gguf; do
  if [ -f "$lf" ]; then
    LORA_CAND=$(basename "$lf")
    break
  fi
done
if [ -n "$LORA_CAND" ]; then
  run_agent_case --model flux3-klein --size 512x512 --steps 4 --seed 42 --lora "$LORA_CAND" 'a red fox sitting upright in fresh white snow, natural daylight, sharp wildlife photography'
  cp "$LAST_PATH" "$D/08_f3_lora.png"
  v=$(check_nonflat "$D/08_f3_lora.png")
  log_case "08_f3_lora" "$v" "$D/08_f3_lora.png"
  log_bench "flux3-klein" "08_f3_lora" "$LAST_MS" "$v"
else
  log_case "08_f3_lora" "BLOCKED_HARDWARE" "$D/08_f3_lora.png"
fi

# G-07: ltx25-22b T2V & I2V (512x320, 9f, 8 steps, --audio + spv2mp4 --verify)
if [ "$SUITE" = "stills" ]; then
  log_case "09_ltx_t2v" "NOT_RUN" "$D/09_ltx_t2v.mp4"
  log_case "10_ltx_i2v" "NOT_RUN" "$D/10_ltx_i2v.mp4"
elif [ -f "$ROOT/models/ltx2.5/ltx-2.5-22b-distilled-Q6_K.gguf" ]; then
  run_agent_case --model flux3-klein --size 512x320 --steps 4 --seed 707 'a red fox sitting alertly in fresh white snow, wide cinematic wildlife photography'
  LTX_INIT="$LAST_PATH"
  cp "$LTX_INIT" "$D/10a_ltx_init.png"

  run_agent_case --model ltx25-22b --size 512x320 --frames 9 --steps 8 --audio --seed 49 'red fox in winter wind as snowflakes drift softly'
  L1="$LAST_PATH"
  L1W="${L1%.spv}.wav"
  if "$ROOT/bin/spv2mp4" "$L1" "$D/09_ltx_t2v.mp4" && "$ROOT/bin/spv2mp4" --verify "$D/09_ltx_t2v.mp4" && [ -f "$L1W" ] && [ "$(wc -c < "$L1W")" -gt 44 ]; then v="PASS"; else v="FAIL"; fi
  log_case "09_ltx_t2v" "$v" "$D/09_ltx_t2v.mp4"
  log_bench "ltx25-22b" "09_ltx_t2v" "$LAST_MS" "$v"

  run_agent_case --model ltx25-22b --init "$D/10a_ltx_init.png" --size 512x320 --frames 9 --steps 8 --audio --seed 708 'the red fox looks around alertly in crisp winter snow wind'
  L2="$LAST_PATH"
  L2W="${L2%.spv}.wav"
  if "$ROOT/bin/spv2mp4" "$L2" "$D/10_ltx_i2v.mp4" && "$ROOT/bin/spv2mp4" --verify "$D/10_ltx_i2v.mp4" && [ -f "$L2W" ] && [ "$(wc -c < "$L2W")" -gt 44 ]; then v="PASS"; else v="FAIL"; fi
  log_case "10_ltx_i2v" "$v" "$D/10_ltx_i2v.mp4"
  log_bench "ltx25-22b" "10_ltx_i2v" "$LAST_MS" "$v"
else
  log_case "09_ltx_t2v" "BLOCKED_HARDWARE" "$D/09_ltx_t2v.mp4"
  log_case "10_ltx_i2v" "BLOCKED_HARDWARE" "$D/10_ltx_i2v.mp4"
fi

if [ "$DIRTY" = "0" ]; then
  mkdir -p "$ROOT/evidence"
  RSHA=$(sha256sum "$REC" | awk '{print substr($1,1,12)}')
  DEST="$ROOT/evidence/gpu-gate-${HEAD_SHA}.${RSHA}.tsv"
  if [ ! -e "$DEST" ]; then
    (set -C; cat "$REC" > "$DEST")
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
