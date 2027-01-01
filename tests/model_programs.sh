#!/bin/sh
# SPDX-License-Identifier: MIT
# Tests of the H3, ANIMA, MOSS and refiner programs that need no model files. Every test also runs on the
# mutants in model_mutants.tsv, which it has to notice.
#
# Usage: tests/model_programs.sh [--gpu]     --gpu runs the kernel tests on the graphics card instead
# OMC      compiler (default: ./omc-x86_64)
# RUNNER   command that runs a built program (default: none)
# GPU_RT   file with another GPU runtime up to and including spv_asm.om
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
cd "$ROOT"
OMC="${OMC:-./omc-x86_64}"
[ -x "$OMC" ] || OMC=$(command -v omc-x86_64 || command -v omc)
RUNNER="${RUNNER:-}"
GPU_RT="${GPU_RT:-}"
D="${TMPDIR:-/tmp}/sp_model_programs.$$"
mkdir -p "$D"
trap 'rm -rf "$D"' EXIT INT TERM
FAILS=0
G=src/gpu

say() {
  echo "$1 $2"
  [ "$2" = PASS ] || FAILS=$((FAILS + 1))
}

# part <file> <from> <to>: the part of a file that starts at one line beginning and ends before another
part() {
  awk -v a="$2" -v b="$3" '
    !on && index($0, a) == 1 { on = 1 }
    on && index($0, b) == 1 { exit }
    on { print }' "$1"
}

# mutate <source> <text> <replacement>, both escaped as in the table. Fails if the text is not there.
mutate() {
  FROM="$2" TO="$3" awk '
    function plain(s,   r, i, c) {
      r = ""
      for (i = 1; i <= length(s); i++) {
        c = substr(s, i, 1)
        if (c == "\\") {
          i++
          c = substr(s, i, 1)
          if (c == "n") c = "\n"
          if (c == "t") c = "\t"
        }
        r = r c
      }
      return r
    }
    { all = all $0 "\n" }
    END {
      from = plain(ENVIRON["FROM"]); to = plain(ENVIRON["TO"])
      n = 0
      while ((p = index(all, from)) > 0) {
        printf "%s%s", substr(all, 1, p - 1), to
        all = substr(all, p + length(from))
        n++
      }
      printf "%s", all
      exit n == 0
    }' "$1"
}

# code <source> [arguments]: builds the program and prints its exit code
code() {
  src="$1"
  shift
  if ! "$OMC" --target x86linux --out "$D/prog" < "$src" > "$D/log" 2>&1; then
    echo build
    return
  fi
  chmod 755 "$D/prog"
  rc=0
  $RUNNER "$D/prog" "$@" > "$D/log" 2>&1 || rc=$?
  echo "$rc"
}

# check <name> <source> [arguments]: the test, then its mutants
check() {
  name="$1"
  right="$2"
  shift 2
  got=$(code "$right" "$@")
  if [ "$got" = 0 ]; then say "$name" PASS; else say "$name" FAIL; cat "$D/log"; fi
  n=0
  tab=$(printf '\t')
  grep "^$name$tab" tests/model_mutants.tsv > "$D/mutants" || true
  while IFS= read -r row; do
    n=$((n + 1))
    want=$(printf '%s' "$row" | cut -f2)
    if ! mutate "$right" "$(printf '%s' "$row" | cut -f3)" "$(printf '%s' "$row" | cut -f4)" > "$D/wrong.om"; then
      say "${name}_MUTANT_$n" FAIL
      echo "  its text is no longer in the source"
      continue
    fi
    got=$(code "$D/wrong.om" "$@" < /dev/null)
    verdict=FAIL
    case "$got" in
      build) ;;
      *) if [ "$want" = "$got" ] || { [ "$want" = "*" ] && [ "$got" -ge 1 ] && [ "$got" -le 100 ]; }; then verdict=PASS; fi ;;
    esac
    say "${name}_MUTANT_$n" "$verdict"
  done < "$D/mutants"
}

head2() { printf 'target x86linux\nom2\n'; }

if [ "${1:-}" != "--gpu" ]; then
  printf '#version: 0.2\nh e\nl l\nhe ll\nhell o\nĠ w\nĠw o\ne l\n' > "$D/merges"
  { head2; cat $G/qwen_tok.om tests/qwen_tok_test.om; } > "$D/a.om"
  check QWEN_TOK_TEST "$D/a.om" "$D/merges"

  cat > "$D/vocabulary" <<'V'
{"model":{"vocab":[["<pad>",0.0],["</s>",0.0],["<unk>",0.0],["▁",-2.0],["▁hello",-3.5],["▁he",-2.5],["llo",-0.5],["l",-4.0],["o",-4.0],["▁wor",-3.0],["ld",-2.0]]}}
V
  { head2; cat $G/qwen_tok.om $G/t5_tok.om tests/t5_tok_test.om; } > "$D/a.om"
  check T5_TOK_TEST "$D/a.om" "$D/vocabulary"

  {
    head2
    printf 'fn hd_audio_sigma s f64 to f64\n  ret div s sub 4.0f64 mul 3.0f64 s\nend\n'
    cat $G/h3_steps.om tests/h3_steps_test.om
  } > "$D/a.om"
  check H3_STEPS_TEST "$D/a.om"

  { head2; part $G/h3_dit.om "fn hd_trig " "global hdInv32 f32 16"; cat tests/h3_trig_test.om; } > "$D/a.om"
  check H3_TRIG_TEST "$D/a.om"

  { head2; part $G/h3_dit.om "text hdInfo " "note ---- Loading"; cat tests/h3_memory_test.om; } > "$D/a.om"
  check H3_MEMORY_TEST "$D/a.om"

  {
    head2
    echo "const MAP_ANON int 34"
    part $G/h3_file.om "global hfHdr " "fn hf_open "
    part $G/h3_file.om "fn hf_add " "fn hf_add_num "
    part $G/h3_file.om "fn hf_seek " "note Finds the pattern"
    printf 'fn hd_audio_sigma s f64 to f64\n  ret s\nend\n'
    cat $G/h3_steps.om $G/refmod_math.om tests/refmod_math_test.om
  } > "$D/a.om"
  check REFMOD_MATH_TEST "$D/a.om"

  {
    head2
    printf 'fn hd_audio_sigma s f64 to f64\n  ret s\nend\n'
    cat $G/h3_steps.om $G/refine_track.om tests/refine_track_test.om
  } > "$D/a.om"
  check REFINE_TRACK_TEST "$D/a.om"

  # Sizes that change on the way, clips in parts, and when references are kept
  S=$G/h3_stage.om
  {
    head2
    cat tests/h3_stage_stubs.om
    part $G/h3_dit.om "fn hd_sqrt " "global hdInv32 f32 16"
    part $S "note Sound frames that f " "note ---- A prompt in parts"
    part $S "note ---- A prompt in parts" "note The tokens of part i"
    part $S "note How strong the detail " "fn hx_stage "
    part $S "fn hx_even " "note Sets hxH "
    part $S "note What takes n numbers " "note The picture's noise "
    part $S "note With X = (1 - s) x " "note One evaluation with a "
    part $S "note How many parts there " "note Number i of the rows of"
    part $G/h3_keep.om "global hjMode " "note Positions and levels"
    cat tests/h3_stage_test.om
  } > "$D/a.om"
  check H3_STAGE_TEST "$D/a.om"

  {
    echo "target x86linux"
    for f in vk_slot nvrm_ctx sm89_enc spv_sm89_cc spv_asm h3_spv; do cat "$G/$f.om"; done
    cat tests/sm89_scratch_test.om
  } > "$D/a.om"
  check SM89_SCRATCH_TEST "$D/a.om"

  {
    head2
    for f in 01_io 08_sha256 09_wav 10_mp4_av 10b_h264_enc 10c_aac_enc; do cat "src/img/$f.om"; done | grep -v -x -e "target x86linux" -e om2
    cat tests/mp4_track_test.om
  } > "$D/a.om"
  check MP4_TRACK_TEST "$D/a.om"

  # The driver calls go to stubs, which can fail
  {
    head2
    cat tests/vk_host_stubs.om
    part $G/nvrm_ctx.om "fn ada_pzero " "fn ada_hput "
    part $G/nvrm_ctx.om "fn ada_pput " "fn ada_cget "
    part $G/vk_host.om "note Free memory of the GPU in bytes" "fn vh_free_memory "
    part $G/vk_host.om "note Gives back what slot s holds" "note Memory of this program that the GPU copies"
    cat tests/vk_host_test.om
  } | sed -e 's/fopen adaNvCtl 0 len adaNvCtl 524290 0/long 40/' -e 's/fclose int r$/ht_shut/' \
    -e 's/uvmctl get adaFd 2 uint 34 adaPar 0 16/ht_uvm/' -e 's/mapdrop get adaMMap s/ht_map s/' \
    -e 's/devctl get adaFd 0 uint 3222292009 adaPar 0 16/ht_rm/' > "$D/a.om"
  check VK_HOST_TEST "$D/a.om"
else
  if [ -z "$GPU_RT" ]; then
    GPU_RT="$D/rt.om"
    for f in vk_slot nvrm_ctx sm89_enc spv_sm89_cc qmd_v3 vk_host spv_asm; do cat "$G/$f.om"; done > "$GPU_RT"
  fi
  # kernels <name> <test> <modules>
  kernels() {
    name="$1"
    tst="$2"
    shift 2
    {
      echo "target x86linux"
      cat "$GPU_RT"
      for f in "$@"; do cat "$G/$f.om"; done
      cat "tests/gpu/$tst.om"
    } > "$D/a.om"
    check "$name" "$D/a.om"
  }
  kernels VK_PICTURES_TEST vk_mo_test spv_diff_a h3_spv anima_spv moss_spv
  kernels VK_ENCODERS_TEST vk_ve_test spv_diff_a spv_dit h3_spv spv_wide sol_spv venc_spv venc_mm vae_spv vision_spv aenc_spv
  kernels VK_ATTN_I8_TEST vk_ai_test spv_diff_a h3_spv spv_wide attn_i8
  kernels VK_LORA_TEST vk_lo_test spv_diff_a h3_spv spv_wide attn_i8 lora_spv
  kernels VK_SOL_TEST vk_sol_test spv_diff_a spv_dit h3_spv sol_spv
  kernels VK_H3_TEST vk_h3_test spv_diff_a h3_spv amaf_spv
  kernels VK_QV_TEST vk_qv_test spv_diff_a h3_spv qv_spv
  kernels VK_UPSCALE_TEST vk_up_test spv_diff_a spv_dit h3_spv vae_spv up_spv
  kernels VK_VAE_TEST vk_vae_test spv_diff_a spv_dit h3_spv spv_wide vae_spv

  # Every way in which AmaFloat's two kinds of files pack a tensor
  {
    head2
    cat "$GPU_RT" src/img/01_io.om src/img/02_deflate.om src/img/03_png.om | grep -v -x -e "target x86linux" -e om2
    for f in spv_diff_a spv_dit h3_spv spv_wide attn_i8 amaf_spv sol_spv h3_block h3_file amaf_file lora_spv h3_lora \
      refmod_math h3_cond h3_dit h3_steps qv_spv qwen_tok vae_spv venc_spv venc_mm vision_spv h3_run anima_spv; do
      cat "$G/$f.om"
    done
    cat tests/gpu/amaf_file_test.om
  } > "$D/a.om"
  check AMAF_FILE_TEST "$D/a.om" tests/data/amaf/containers.amaf 4194304
  check AMAF_TORCH_TEST "$D/a.om" tests/data/amaf/torch.safetensors 0 right row_int col_int group_int row_exc \
    row_off tile_e4 row_e4 group_e2 tile_e2 wide_plain wide_grid plain_bf16 f16 bits4 bits2 odd f32_f16 i8
fi

if [ "$FAILS" -gt 0 ]; then
  echo "MODEL_PROGRAMS_TEST FAIL ($FAILS)"
  exit 1
fi
echo "MODEL_PROGRAMS_TEST PASS"
