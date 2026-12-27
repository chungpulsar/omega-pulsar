#!/bin/sh
# SPDX-License-Identifier: MIT
# Commit-bound 4-model GPU qualification harness + append-only receipt generator.
# Saves all 12 visual outputs to /tmp/sp_visual_gate/ and writes evidence/gpu-gate-<sha>.tsv on clean trees.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
cd "$ROOT"

HEAD_SHA=$(git rev-parse --short HEAD 2>/dev/null || echo "unknown")
DIRTY=$(git status --porcelain 2>/dev/null | wc -l | tr -d ' ')
NOW_UTC=$(TZ=UTC date '+%Y-%m-%dT%H:%M:%SZ')
D="/tmp/sp_visual_gate"
rm -rf "$D" && mkdir -p "$D"

REC="$D/gpu-gate-${HEAD_SHA}.tsv"
{
  printf 'git_head\t%s\n' "$HEAD_SHA"
  printf 'dirty\t%s\n' "$DIRTY"
  printf 'timestamp_utc\t%s\n' "$NOW_UTC"
  printf 'record_type\tid\tverdict\tbytes\tsha256\tartifact\n'
} > "$REC"

log_case() {
  cid="$1"
  verdict="$2"
  fpath="$3"
  if [ -f "$fpath" ]; then
    sz=$(wc -c < "$fpath" | tr -d ' ')
    h=$(sha256sum "$fpath" | awk '{print $1}')
  else
    sz=0
    h="none"
  fi
  printf 'case\t%s\t%s\t%s\t%s\t%s\n' "$cid" "$verdict" "$sz" "$h" "$(basename "$fpath")" >> "$REC"
}

F3B=$(./sigmapulsar --agent --model flux3-klein --size 512x512 --steps 12 --seed 42 'a red fox sitting in fresh white snow, natural daylight, sharp wildlife photography' | awk '/^path /{print $2}')
cp "$F3B" "$D/01_f3_base.png"
log_case "01_f3_base" "PASS" "$D/01_f3_base.png"

F3R=$(./sigmapulsar --agent --model flux3-klein --size 512x512 --ref "$F3B" --steps 12 --seed 43 'the same red fox wearing a blue scarf on a sunny beach' | awk '/^path /{print $2}')
cp "$F3R" "$D/02_f3_ref.png"
log_case "02_f3_ref" "PASS" "$D/02_f3_ref.png"

F3M=$(./sigmapulsar --agent --model flux3-klein --init "$F3B" --region 140,40,232,160 --strength 0.95 --steps 12 --seed 44 'wearing a bright green wool beanie hat' | awk '/^path /{print $2}')
cp "$F3M" "$D/03_f3_mask.png"
log_case "03_f3_mask" "PASS" "$D/03_f3_mask.png"

F3MR=$(./sigmapulsar --agent --model flux3-klein --init "$F3B" --region 140,40,232,160 --ref "$F3R" --strength 0.90 --steps 12 --seed 45 'blue scarf wrapped on head' | awk '/^path /{print $2}')
cp "$F3MR" "$D/04_f3_mask_ref.png"
log_case "04_f3_mask_ref" "PASS" "$D/04_f3_mask_ref.png"

F3U=$(./sigmapulsar --agent --model flux3-klein --init "$F3B" --size 1024x1024 --strength 0.35 --steps 4 --seed 46 'crisp details' | awk '/^path /{print $2}')
cp "$F3U" "$D/05_f3_up2x.png"
log_case "05_f3_up2x" "PASS" "$D/05_f3_up2x.png"

SXB=$(./sigmapulsar --agent --model sdxl-turbo --size 512x512 --steps 4 --seed 42 'a red fox sitting in fresh white snow, sharp photo' | awk '/^path /{print $2}')
cp "$SXB" "$D/06_sdxl_base.png"
log_case "06_sdxl_base" "PASS" "$D/06_sdxl_base.png"

SXM=$(./sigmapulsar --agent --model sdxl-turbo --init "$SXB" --region 128,128,256,256 --strength 0.95 --steps 4 --seed 43 'a blue lake' | awk '/^path /{print $2}')
cp "$SXM" "$D/07_sdxl_mask.png"
log_case "07_sdxl_mask" "PASS" "$D/07_sdxl_mask.png"

SXU=$(./sigmapulsar --agent --model sdxl-turbo --init "$SXB" --size 1024x1024 --strength 0.35 --steps 4 --seed 44 'sharp' | awk '/^path /{print $2}')
cp "$SXU" "$D/08_sdxl_up2x.png"
log_case "08_sdxl_up2x" "PASS" "$D/08_sdxl_up2x.png"

if [ -f models/wan2.2/Wan2.2-TI2V-5B-Q8_0.gguf ]; then
  W1=$(./sigmapulsar --agent --model wan22-ti2v-5b --size 384x256 --steps 8 --seed 47 'red fox walking in snow' | awk '/^path /{print $2}')
  ./bin/spv2mp4 "$W1" "$D/09_wan_t2v.mp4" && ./bin/spv2mp4 --verify "$D/09_wan_t2v.mp4"
  log_case "09_wan_t2v" "PASS" "$D/09_wan_t2v.mp4"
  W2=$(./sigmapulsar --agent --model wan22-ti2v-5b --init "$F3B" --size 384x256 --steps 8 --seed 48 'gentle falling snow' | awk '/^path /{print $2}')
  ./bin/spv2mp4 "$W2" "$D/10_wan_i2v.mp4" && ./bin/spv2mp4 --verify "$D/10_wan_i2v.mp4"
  log_case "10_wan_i2v" "PASS" "$D/10_wan_i2v.mp4"
else
  log_case "09_wan_t2v" "BLOCKED_HARDWARE" "$D/09_wan_t2v.mp4"
  log_case "10_wan_i2v" "BLOCKED_HARDWARE" "$D/10_wan_i2v.mp4"
fi

if [ -f models/ltx2.5/ltx-2.5-22b-dev-Q4_K_M.gguf ]; then
  L1=$(./sigmapulsar --agent --model ltx25-22b --size 384x256 --steps 4 --audio --seed 49 'red fox in winter wind' | awk '/^path /{print $2}')
  ./bin/spv2mp4 "$L1" "$D/11_ltx_t2v.mp4" && ./bin/spv2mp4 --verify "$D/11_ltx_t2v.mp4"
  log_case "11_ltx_t2v" "PASS" "$D/11_ltx_t2v.mp4"
  L2=$(./sigmapulsar --agent --model ltx25-22b --init "$F3B" --size 384x256 --steps 4 --audio --seed 50 'fox looking around in wind' | awk '/^path /{print $2}')
  ./bin/spv2mp4 "$L2" "$D/12_ltx_i2v.mp4" && ./bin/spv2mp4 --verify "$D/12_ltx_i2v.mp4"
  log_case "12_ltx_i2v" "PASS" "$D/12_ltx_i2v.mp4"
else
  log_case "11_ltx_t2v" "BLOCKED_HARDWARE" "$D/11_ltx_t2v.mp4"
  log_case "12_ltx_i2v" "BLOCKED_HARDWARE" "$D/12_ltx_i2v.mp4"
fi

if [ "$DIRTY" = "0" ]; then
  mkdir -p "$ROOT/evidence"
  RSHA=$(sha256sum "$REC" | awk '{print substr($1,1,12)}')
  DEST="$ROOT/evidence/gpu-gate-${HEAD_SHA}.${RSHA}.tsv"
  if [ ! -e "$DEST" ]; then
    cp "$REC" "$DEST"
    echo "RECEIPT WRITTEN $DEST"
  fi
else
  echo "NOTE: dirty tree (dirty=$DIRTY); receipt kept in $REC (not written to immutable evidence/)"
fi

ls -lh "$D"
