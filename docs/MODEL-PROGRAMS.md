# MiniMax H3, ANIMA, MOSS-Image and the refiners

Four programs, built with `./build model-programs`:

| Program | What it does |
| :--- | :--- |
| `bin/omega-h3-dit` | MiniMax H3 clips with sound, H3 stills, RefMods |
| `bin/omega-anima` | ANIMA pictures |
| `bin/omega-moss` | MOSS-Image pictures |
| `bin/omega-refine` | Finds faces or bodies in a clip, and lays refined ones back over it |

Each prints its usage when it is started without arguments. They run on their own: `omegapulsar` and the
studio do not start them yet, and there are no presets for them.

## MiniMax H3

```bash
bin/omega-h3-dit [options] <checkpoint> <encoder> <merges.txt> "<prompt>" 768x448 39 8 7 \
  <picture decoder> <sound decoder> clip.mp4
```

Clips have 5 + 17k frames at 24 fps: 22, 39, 56, 73. With 1 frame the program writes a PNG.
Checkpoints can be safetensors with INT8 weights or AmaFloat files, which are read without unpacking them first.
Blocks that do not fit on the GPU wait in main memory and are streamed.

| Option | Meaning |
| :--- | :--- |
| `--attention=dense\|spark\|spark2\|sol\|sol2` | Which tokens attend to each other one by one. `dense` is exact |
| `--forecast=off\|balanced\|fast` | Predicts some of the steps in the middle from the ones before |
| `--sampler=` | `euler`, `lcm`, `euler_ancestral`, `res_multistep`, `res_2s`, `dpmpp_2m`, `dpmpp_2m_sde`, `dpmpp_3m_sde`, `er_sde`, `unipc`, `piflow` |
| `--lora=file[:strength]` | Adds a LoRA to the weights as they are loaded |
| `--refmod=file[:strength]` | A person, thing or voice made with `encode` and `refmod` |
| `--keyframe=file@frame\|last` | A picture that the clip has to pass through |
| `--extend=latents[@frames]` | Goes on from the end of a clip. `join` puts both together |
| `--init=latents --denoise=0..1 --mask=picture --hold-sound` | Changes a clip, or a part of it |
| `--cfg=strength --negative="<prompt>"` | Guidance away from a second prompt |
| `--preview=file.ppm` | A small picture after every step |
| `--memory=GiB` | The most main memory that the network's blocks may take. The others are read from the file again in every step. Without it, 1 to 2 GiB of what is free stay free. Not with LoRAs |
| `--spectral=on\|late[:least]` | The first steps work on a smaller picture, because noise hides its detail anyway |
| `--upscale=file[:x2\|:WxH]` | The MiniMax H3 latent upscaler. Also for finished latents |
| `--upscale-steps=n`, `--upscale-refine=n@share` | The last n steps come after the upscaler, or n more do, from that share of noise on |
| `--window=frames[:overlap]` | Long clips: every step runs on overlapping parts. `"a \|\| b"` gives each part of the clip its own prompt |
| `--keep-references=off\|on\|auto` | Computes the references in the first two steps only. Needs dense attention, no `--cfg` and no windows |
| `--rtx=x2\|WxH[:low\|medium\|high\|ultra]` | RTX Video Super Resolution on the frames right before the MP4. See below |

The sparse choices differ in how they pick tiles of 64 tokens. Spark picks the same number for every head. Spark 2
picks few for a head that looks at few places and more for one that looks at many. Sol and Sol 2 pick by how far a
tile's score is above the mean. Tiles that are not picked still count, as means.

### Size and length

- Give the upscaler some steps to follow it, such as `--upscale-steps=3` of 8. On its own it leaves specks of colour and blurred fur.
- `--spectral` keeps at least three steps, or a quarter of them, at full size. Keyframes shrink with the picture. It does not
  go together with `--init`, `--extend`, `--window` or the upscaler.
- In a prompt in parts, each part has to describe the whole scene.
- `--rtx` calls NVIDIA's Video Effects library, which is not part of this repository. The runtime here has no access to
  libraries, so on Linux the option ends with an error. A runtime that has it provides `vk_outer` in place of the one in
  `vk_host.om`.

### RefMods

```bash
bin/omega-h3-dit encode <picture encoder> views.safetensors --vision=<encoder> face.png body.png
bin/omega-h3-dit refmod views.safetensors person.safetensors --name="A person" --dtype=bf16
```

## Pictures

```bash
bin/omega-anima --cfg=1 <network> <encoder> <merges.txt> <t5 tokenizer.json> "<prompt>" 1024x1024 10 7 <decoder> out.png
bin/omega-moss  --cfg=4 <network> <encoder> <merges.txt> "<prompt>" 1024x1024 20 7 <decoder> out.png
```

## Face and body refinement

1. `tools/detector_to_omega.py <detector.pt> <detector.safetensors>` converts an Ultralytics YOLO26 detector, once.
   It needs Python with `ultralytics` and `onnx`. No detector comes with this repository: those weights have their own licence.
2. `omega-refine plan` finds the faces or bodies, follows them, and writes a crop and a mask for each.
3. `omega-h3-dit encode` and then `omega-h3-dit --init= --denoise= --mask=` render each crop again.
4. `omega-refine paste` lays the difference over the clip.

## GPU runtime

The programs use the runtime of `nvrm_ctx.om` and `qmd_v3.om`. `vk_host.om` adds what they need on top of it: main
memory that the GPU can read, file reads into it, queued copies, and buffers that change size. Its copies wait for the
kernels before them, so streaming blocks does not overlap with computing yet.
It needs driver 590 or newer: older ones have another layout for giving memory back.

## Tests

```bash
sh tests/model_programs.sh          # tokenizers, samplers, RefMod and tracking rules; part of ./build test
sh tests/model_programs.sh --gpu    # every kernel against a reference on the CPU
```

Each test also runs on the changed sources in `tests/model_mutants.tsv` and has to notice every one of them.
