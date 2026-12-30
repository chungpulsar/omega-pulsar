# Direct-to-Kernel Display & Audio I/O (Zero-Socket Architecture)

Engineering specification for replacing OmegaPulsar's two remaining local `AF_UNIX` desktop IPC adapters—Wayland display ([src/ui/06_plat_wayland.om](../src/ui/06_plat_wayland.om)) and PipeWire/PulseAudio ([src/ui/08_canvas_gallery.om](../src/ui/08_canvas_gallery.om))—with direct Linux kernel character-device calls (**DRM/KMS + evdev** and **ALSA PCM**).

Both paths require **zero userspace libraries** (`libwayland`, `libdrm`, `libinput`, `libasound`, `libc`), **zero sockets** (`AF_INET`, `AF_INET6`, `AF_UNIX` all absent), and leave Layer A (`10_studio_ui.om`), Layer B (`02_font_raster.om`, `08_canvas_gallery.om`), and GPU workers (`flux3_worker.om`, `ltx25_worker.om`) untouched.

---

## 1. End-to-End Wiremap

```
┌──────────────────────────────────────────────────────────────────────────────┐
│                     OMEGAPULSAR PURE-OMEGA CORE (UNCHANGED)                  │
│                                                                              │
│  Layer A: 01_ui_core.om + 10_studio_ui.om + 04_editor_picker.om  (dl_* ops)  │
│                                    │                                         │
│  Layer B: 02_font_raster.om + 03_ttf.om + 08_canvas_gallery.om   (g_fb ARGB) │
│                                    │                                         │
│  Compute: 09_sd_worker.om ──pipe──► omega-flux3-worker / omega-ltx25-worker  │
│           11_agent_worker.om ─pipe► local offline agent                      │
└──────────────┬───────────────────────────────────┬───────────────────────────┘
               │                                   │
   ┌───────────┴────────────┐          ┌───────────┴────────────┐
   │  CURRENT: Desktop IPC  │          │  DIRECT: Kernel Devs   │
   │  (Windowed / Shared)   │          │  (Kiosk / Zero-Socket) │
   ├────────────────────────┤          ├────────────────────────┤
   │ 06_plat_wayland.om     │          │ 07_plat_drm.om         │
   │  └─ AF_UNIX wayland-0  │          │  ├─ /dev/dri/card*     │  (DRM/KMS)
   │     + wl_shm           │          │  └─ /dev/input/event*  │  (evdev HID)
   │ 08_audio_pulse.om      │          │ 08_audio_alsa.om       │
   │  └─ AF_UNIX pulse/nat  │          │  └─ /dev/snd/pcmC*D*p  │  (ALSA PCM)
   └───────────┬────────────┘          └───────────┬────────────┘
               │                                   │
               ▼                                   ▼
   Local Desktop Daemons               Linux Kernel Subsystems Directly
   (Compositor + PipeWire)             (drm + input + snd-pcm + nvidia/nvrm)
```

---

## 2. Display & Input: Direct DRM/KMS + Evdev (`07_plat_drm.om`)

### 2.1 Kernel Boundary & Wire Flow

```
omegapulsar-drm
  ├── open("/dev/dri/cardN", O_RDWR|O_CLOEXEC)
  │     ├── GETRESOURCES  ──► connector_ids[], crtc_ids[]
  │     ├── GETCONNECTOR  ──► first CONNECTED + preferred drm_mode_modeinfo
  │     ├── GETCRTC       ──► save original fb_id + mode (for exit restore)
  │     ├── CREATE_DUMB ×2──► handle[0,1], pitch, size  (32 bpp XRGB8888)
  │     ├── ADDFB ×2      ──► fb_id[0,1]
  │     ├── MAP_DUMB ×2   ──► offset[0,1] ──► mmap() ──► map[0,1]
  │     ├── SETCRTC       ──► scanout fb_id[0] at native W×H@Hz
  │     └── [loop] dirty row copy → SW cursor → PAGE_FLIP(fb_id[back], EVENT)
  │                                                ▲
  │                DRM_EVENT_FLIP_COMPLETE ────────┘  (vsync @ monitor Hz)
  │
  └── open("/dev/input/event0..31", O_RDONLY|O_NONBLOCK)
        ├── EVIOCGBIT(0)  ──► keep EV_KEY (keyboard) + EV_REL/EV_ABS (pointer)
        └── read(24B)     ──► struct input_event { tv_sec, tv_usec, type, code, val }
                               ├── type=1 (EV_KEY) ──► sp_handle_key(code, mods)
                               └── type=2 (EV_REL) ──► sp_handle_move / wheel
```

### 2.2 Linux x86-64 DRM/KMS Ioctl Table

| Operation | Macro | Ioctl Number | Purpose |
|---|---|---|---|
| Query resources | `DRM_IOCTL_MODE_GETRESOURCES` | `0xc04064a0` | Enumerate CRTCs, connectors, encoders |
| Query connector | `DRM_IOCTL_MODE_GETCONNECTOR` | `0xc05064a7` | Find connected display & native `modeinfo` |
| Save CRTC | `DRM_IOCTL_MODE_GETCRTC` | `0xc06864a1` | Snapshot console CRTC state before takeover |
| Set mode | `DRM_IOCTL_MODE_SETCRTC` | `0xc06864a2` | Bind initial `fb_id` and native mode |
| Create buffer | `DRM_IOCTL_MODE_CREATE_DUMB` | `0xc02064b2` | Allocate linear 32-bpp scanout buffer (×2) |
| Register FB | `DRM_IOCTL_MODE_ADDFB` | `0xc01c64ae` | Create kernel `fb_id` (`depth=24, bpp=32`) |
| Map offset | `DRM_IOCTL_MODE_MAP_DUMB` | `0xc01064b3` | Obtain `mmap` byte offset for `drm_fd` |
| Vsync flip | `DRM_IOCTL_MODE_PAGE_FLIP` | `0xc01864b0` | Tear-free swap (`flags = 0x01` flip event) |
| Teardown | `DRM_IOCTL_MODE_DESTROY_DUMB` | `0xc00464b4` | Free dumb buffers on exit |

### 2.3 Evdev Input & VT Safety Contract

- **Keycodes:** `sp_handle_key` already consumes raw Linux evdev keycodes (`1=Esc`, `28=Enter`, `48=B`, `50=M`, `103/108=Up/Down`). Zero translation table needed.
- **Software Cursor:** Drawn into `map[back]` immediately before `PAGE_FLIP` (12×18 vector pointer; automatically suppressed while `brush_on != 0`). Avoids hardware cursor plane format/stride quirks across GPU vendors.
- **VT Restore:** On startup, set `ioctl(tty_fd, KDSETMODE=0x4b3a, KD_GRAPHICS=1)`. On exit (`Ctrl+Q`, `×`, `SIGINT`, `SIGTERM`), restore saved CRTC via `SETCRTC`, unmap `map[0,1]`, `DESTROY_DUMB`, and reset `KDSETMODE(KD_TEXT=0)`.
- **Pixel Format & Dirty Blit:** `g_fb` is already little-endian `BGRA` (`XRGB8888` in DRM). Copy only `[dy0..dy1]` rows from `g_fb` to `map[back]` (pitch-aligned) before `PAGE_FLIP`.

---

## 3. Audio: Direct ALSA Kernel PCM (`08_audio_alsa.om`)

### 3.1 Kernel Boundary & Wire Flow

```
omegapulsar-ui / omegapulsar-drm
  ├── scan /proc/asound/pcm (or open "/dev/snd/pcmC0D0p" playback device)
  ├── ioctl(fd, SNDRV_PCM_IOCTL_PVERSION)   ──► verify kernel ALSA ABI >= 2.0.9
  ├── ioctl(fd, SNDRV_PCM_IOCTL_HW_PARAMS)  ──► RW_INTERLEAVED, S16_LE, 1|2 ch, 44100/48000 Hz
  ├── ioctl(fd, SNDRV_PCM_IOCTL_SW_PARAMS)  ──► start_threshold, stop_threshold, avail_min
  ├── ioctl(fd, SNDRV_PCM_IOCTL_PREPARE)    ──► arm DMA ring buffer
  ├── [loop] ioctl(fd, SNDRV_PCM_IOCTL_WRITEI_FRAMES, { buf, frames })
  │           (on -EPIPE=-32 xrun: re-issue PREPARE and resume)
  └── ioctl(fd, SNDRV_PCM_IOCTL_DRAIN) ──► close(fd)
```

### 3.2 Linux x86-64 ALSA PCM Ioctl Table

| Operation | Macro | Ioctl Number | Purpose |
|---|---|---|---|
| Protocol check | `SNDRV_PCM_IOCTL_PVERSION` | `0x80044100` | Confirm kernel PCM interface version |
| Hardware params | `SNDRV_PCM_IOCTL_HW_PARAMS` | `0xc2604111` | Lock access=`RW_INTERLEAVED(3)`, format=`S16_LE(2)`, rate, channels, period/buffer size |
| Software params | `SNDRV_PCM_IOCTL_SW_PARAMS` | `0xc0884113` | Configure `start_threshold` and `avail_min` |
| Arm ring | `SNDRV_PCM_IOCTL_PREPARE` | `0x00004140` | Transition PCM stream to `PREPARED` |
| Write frames | `SNDRV_PCM_IOCTL_WRITEI_FRAMES` | `0x40184150` | Submit interleaved PCM (`struct snd_xferi { result, buf, frames }`) |
| Drain / Stop | `SNDRV_PCM_IOCTL_DRAIN` / `DROP` | `0x00004144` / `0x00004143` | Flush tail (chime/end) or immediate stop (pause/seek) |

### 3.3 Struct Layout Notes (x86-64, 64-bit)

- `struct snd_pcm_hw_params` is **608 bytes** (`0x260`):
  - `flags` (`u32` @ `0`), `masks[3]` (`SNDRV_MASK` 32B each @ `4`, `36`, `68` for `ACCESS`, `FORMAT`, `SUBFORMAT`), `mres[5]` (160B), `intervals[12]` (`snd_interval` 12B each @ `260` for `SAMPLE_BITS`, `FRAME_BITS`, `CHANNELS`, `RATE`, `PERIOD_TIME`, `PERIOD_SIZE`, `PERIOD_BYTES`, `PERIODS`, `BUFFER_TIME`, `BUFFER_SIZE`, `BUFFER_BYTES`, `TICK_TIME`), `ires[9]`, `rmask=0xffffffff` (@ `512`).
  - Initialize all mask bits to `1` and all intervals to `[0, 0xffffffff]`, then narrow `ACCESS=3`, `FORMAT=2`, `CHANNELS=ch`, `RATE=sr`, `PERIOD_SIZE=1024`, `BUFFER_SIZE=4096` before `HW_PARAMS`.
- `struct snd_xferi` is **24 bytes** (`0x18`): `long result` (@ `0`), `ulong buf` (@ `8`), `ulong frames` (@ `16`).
- Run playback in the existing forked audio child (`aud_play_child` / `aud_chime_child`) so `WRITEI_FRAMES` blocking never stalls the UI event loop.

---

## 4. Desktop IPC vs. Direct Kernel Comparison

| Property | Desktop Mode (`06_plat_wayland.om` + PipeWire) | Direct Kernel Mode (`07_plat_drm.om` + ALSA) |
|---|---|---|
| Network / Internet (`AF_INET`/`AF_INET6`) | **0** | **0** |
| Local `AF_UNIX` IPC sockets | 2 (`wayland-0`, `pulse/native`) | **0** |
| Windowed alongside other desktop apps | **Yes** (floating CSD window) | **No** (exclusive DRM Master on dedicated VT) |
| Shared audio with browser / desktop | **Yes** (PipeWire mixer) | **No** (exclusive `/dev/snd/pcmC*D*p` unless `dmix`) |
| Max display pacing | Compositor vsync (120+ Hz) | Native hardware CRTC vsync (120+ Hz) |
| GPU VRAM / Compute tax | `0 MiB` VRAM, `0.0%` GPU | `0 MiB` VRAM, `0.0%` GPU |
| Works under `unshare --net` (air-gapped) | **Yes** | **Yes** |
| Best use case | Daily Linux desktop studio | Dedicated VT / kiosk / minimal-OS studio appliance |

---

## 5. Verification & Build Integration

- **Status:** `IMPLEMENTED` & `HOST_VERIFIED` (`src/ui/07_plat_drm.om`, `src/ui/08_audio_alsa.om`, desktop audio split to `src/ui/08_audio_pulse.om`; enforced by `CLI_CONTRACT_TEST` binary machine-code audit).
- **Build targets (`build.om`):**
  - `./build ui` → `./omegapulsar-ui` (desktop Wayland + PipeWire, zero `AF_INET`).
  - `./build ui-drm` → `./omegapulsar-drm` (direct DRM/KMS + evdev + ALSA, static ELF, zero sockets of any kind).
- **Zero-network proof:**
  - Static ELF check: `ldd ./omegapulsar-ui` → `not a dynamic executable`.
  - Syscall proof: `unshare --net ./omegapulsar-ui` runs identically with zero network interfaces; `strace -e trace=network` shows zero `AF_INET` / `AF_INET6` calls (and zero `socket()` calls total on `omegapulsar-drm`).

---

## 6. Cross-Platform Extraction Blueprint (`omega-ui` → `omega-mv/ui/`)

To extract OmegaPulsar's app-agnostic UI/display/audio stack into a reusable **`omega-ui`** package (capable of targeting Linux, macOS, Windows, and headless CI, and upstreaming cleanly into `omega-mv/ui/`), isolate all OS-specific calls behind a single frozen platform boundary:

### 6.1 Directory Layout

```
omega-ui/
├── core/                      # 100% OS-agnostic Pure Omega (zero syscalls/OS types)
│   ├── keys.om                # Semantic KEY_* + MOD_PRIMARY (Ctrl on Linux/Win, Cmd on macOS)
│   ├── dl.om                  # Draw-command list (dl_*) + Runtime Theme Engine (TH_*)
│   ├── raster.om              # SDF AA shapes, alpha glass, g_bg_cache (BGRA8888)
│   ├── ttf.om                 # Pure-Omega TrueType rasterizer + glyph cache
│   └── widgets.om             # Editor, segmented tracks, steppers, modals, telemetry card
├── themes/                    # 100% OS-agnostic palettes
│   ├── lunar_bokeh.om
│   └── darkroom.om
├── plat/
│   ├── CONTRACT.md            # Frozen ~12-fn ABI implemented by every OS backend
│   ├── headless.om            # Zero-display CI offscreen backend (all OSes)
│   ├── linux/
│   │   ├── wayland.om         # Desktop Linux (AF_UNIX + wl_shm + CSD)
│   │   ├── drm.om             # Direct Linux VT (/dev/dri/card* + evdev)
│   │   ├── audio_pw.om        # PipeWire/Pulse (AF_UNIX)
│   │   └── audio_alsa.om      # Direct ALSA (/dev/snd/pcm*)
│   ├── macos/
│   │   ├── cocoa.om           # NSWindow + CGImage/IOSurface blit + NSEvent
│   │   └── audio_ca.om        # CoreAudio PCM output
│   └── windows/
│       ├── win32.om           # HWND + 32-bit DIB blit + WM_* events
│       └── audio_wasapi.om    # WASAPI PCM output
└── tests/
    └── offscreen_test.om      # Headless pixel-hash gate (x86linux, a64linux, a64macos)
```

### 6.2 Frozen Platform Contract (`plat/CONTRACT.md`)

`core/` must never reference Linux evdev scan codes, Wayland opcodes, DRM ioctls, macOS selectors, or Win32 HWNDs. Each `plat/<os>/` adapter implements only:

| Category | Functions | Notes |
|---|---|---|
| **Display** | `plat_init(w, h, title)`, `plat_present(fb, w, h, dirty_rect)`, `plat_set_cursor(shape)`, `plat_win_action(act)` | `act ∈ {min, max, close, move, resize}` |
| **Events** | `plat_poll(timeout_ns)` | Translates native OS input into normalized `EV_KEY(KEY_*, mods)`, `EV_CHAR(utf8)`, `EV_PTR_MOVE`, `EV_PTR_BTN`, `EV_WHEEL`, `EV_RESIZE(w, h, dpi_scale)` |
| **Clipboard** | `plat_clip_get(buf, cap)`, `plat_clip_set(buf, n)` | Optional internal fallback on headless/DRM |
| **Audio** | `plat_audio_play_pcm(buf, frames, rate, ch)`, `plat_audio_stop()` | Non-blocking S16_LE playback |

### 6.3 Cross-OS Invariants

1. **Zero-Swizzle Pixel Buffer (`BGRA8888`):** `g_fb` stores little-endian `0xAARRGGBB` (`B, G, R, A` in memory), which is natively zero-conversion across Linux Wayland (`WL_SHM_FORMAT_ARGB8888`), Linux DRM (`DRM_FORMAT_XRGB8888`), macOS (`kCGBitmapByteOrder32Little | NoneSkipFirst`), and Windows (`BI_RGB` 32-bit DIB).
2. **Semantic Key Normalization:** `core/keys.om` defines platform-neutral `KEY_*` constants and `MOD_PRIMARY` (`Ctrl` on Linux/Windows, `Cmd` on macOS). Each `plat/<os>/` backend maps its native scan codes (`evdev`, macOS `kVK_*`, Win32 `VK_*`) once at ingestion.
3. **Upstream Path to `omega-mv`:** Keep `omega-ui` 100% Pure Omega (MIT, zero libc/C/Python, zero `/home/` paths) with `tests/offscreen_test.om` passing on `x86linux`, `a64linux`, and `a64macos` so it drops directly into `omega-mv/ui/` while `omega-pulsar` remains a thin studio + `sm_89` compute consumer.
