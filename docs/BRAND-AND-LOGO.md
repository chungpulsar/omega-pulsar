# `omegapulsar` Brand & Logo Design Guide

Hand-crafted, zero-dependency vector brand kit for **OmegaPulsar** (locked **V1b** relativistic `Ω` pulsar identity). All assets are clean-room MIT SVGs under `docs/` — no embedded fonts, no external URLs, and crisp from `16×16` favicons up to 8K displays.

---

## Asset Inventory

| Asset | ViewBox | Theme / Surface | Primary Usage |
| :--- | :--- | :--- | :--- |
| [`docs/banner-dark.svg`](banner-dark.svg) | `760×188` | Deep cosmic card (`#04060D` → `#0E1529`) | `README.md` dark hero banner (`<picture>`) |
| [`docs/logo-dark.svg`](logo-dark.svg) | `468×156` | Dark (`#0D1117` / transparent) | Transparent dark lockup, dark docs headers |
| [`docs/logo-light.svg`](logo-light.svg) | `468×156` | Light (`#FFFFFF` / transparent) | `README.md` light hero (`<picture>`), light docs / PDFs |
| [`docs/icon-square.svg`](icon-square.svg) | `512×512` | Framed dark cosmic tile (`rx="112"`) | GitHub avatar (circle-crop safe), desktop `.desktop` / macOS app icon |
| [`docs/icon.svg`](icon.svg) | `512×512` | Transparent (`1:1`) | Overlays, dark UI splash, transparent PNG exports (`64`–`1024 px`) |
| [`docs/favicon.svg`](favicon.svg) | `32×32` | Optical small-size master | Browser favicons (`16×16`, `32×32`), tray/tab icons (bold stroke, zero blur haze) |
| [`docs/social-preview.svg`](social-preview.svg) | `1280×640` | Dark cosmic banner (`2:1`) | GitHub **Settings → General → Social preview**, X / Discord / HN link cards |
| [`docs/icon-mono-white.svg`](icon-mono-white.svg) | `512×512` | Flat monochrome `#FFFFFF` | Subtle video corner watermark, dark badges, single-color print |
| [`docs/icon-mono-black.svg`](icon-mono-black.svg) | `512×512` | Flat monochrome `#0F172A` | Light print, stickers, monochrome embossing |
| [`src/ui/icon.png`](../src/ui/icon.png) | `256×256` | 8-bit RGBA PNG (from `icon-square.svg`) | Runtime Wayland window icon (`xdg_toplevel_icon_manager_v1`) & release tarballs |

---

## Design Anatomy (Locked V1b)

1. **Relativistic `Ω` Pulsar Mark:**
   - Rounded `Ω` arc (`r=35`, `stroke-width="10.5"`) in a diagonal cyan → indigo → magenta gradient, accented by a fine specular rim highlight (`stroke-width="2"`).
   - Two elliptical orbital rings rotated `-38°` (solid inner + dashed outer) representing magnetic field lines.
   - Twin relativistic polar jets bisecting the `Ω` core at `45°` with a crisp white beam axis and 4-point starburst singularity.
2. **Wordmark & Optical Spine (`x = 304`):**
   - `omegapulsar` set as one continuous wordmark (`font-size="52"`, `letter-spacing="-1.2"`): `omega` at Medium weight (`500` + `0.7px` crisp stroke) seamlessly meets `pulsar` at Regular weight (`400`) in cyan → indigo → magenta gradient.
   - **Single vertical alignment spine (`x = 304`):** the `omega | pulsar` weight/color transition, the glowing pulsar glint dot on the underline (`cx="304"`), and the subtitle separator dot (`cx="304"`) all lock onto the exact same vertical axis.
   - **Flush framing (`x = 150 .. 444`):** the `294 px` pulsar-beam underline and the `DIRECT-TO-SILICON · 100% PURE OMEGA` monospace subtitle (`font-size="10.4"`) align flush with the left edge of `o` and past the right edge of `r`.
3. **Small-Size Optical Rules:**
   - `icon-square.svg` and `icon.svg` keep `~14%` safe padding around the `Ω` mark so nothing clips inside circular avatars (GitHub, Discord, X) or rounded-square app launchers.
   - `favicon.svg` drops the outer dashed orbits, thin rim highlight, and Gaussian blur filters, and thickens the `Ω` stroke (`3.2` in `32×32` coordinates) so it remains crisp at `16 px` and `32 px`.

---

## Color Tokens

| Role | Dark Mode | Light Mode |
| :--- | :--- | :--- |
| Primary Cyan | `#38BDF8` (`#22D3EE` wordmark start) | `#0284C7` |
| Core Indigo | `#6366F1` (`#818CF8` wordmark mid) | `#4F46E5` |
| Accent Magenta | `#D946EF` (`#E879F9` wordmark end) | `#C026D3` |
| `omega` Wordmark | `#F8FAFC` | `#0F172A` |
| Subtitle Text | `#64748B` (`#94A3B8` on Social Preview) | `#475569` |
| Tile / Banner Surface | `#141E36` → `#0B1020` → `#060913` | `#FFFFFF` |

---

## GitHub Dark / Light Auto-Switching (`README.md`)

```html
<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/logo-dark.svg">
  <source media="(prefers-color-scheme: light)" srcset="docs/logo-light.svg">
  <img alt="omegapulsar" src="docs/logo-dark.svg" width="420">
</picture>

</div>
```

---

## Deterministic Raster Export (`rsvg-convert`)

Generate any required PNG sizes locally from the SVG masters without committing large binary PNGs:

```bash
# App icons / GitHub avatar (square)
for sz in 1024 512 256 128 64; do
  rsvg-convert -w "$sz" -h "$sz" docs/icon-square.svg -o "icon-square-${sz}.png"
done

# Favicons (optical small-size master)
rsvg-convert -w 32 -h 32 docs/favicon.svg -o favicon-32.png
rsvg-convert -w 16 -h 16 docs/favicon.svg -o favicon-16.png

# GitHub Social Preview (1280x640 PNG for Settings -> General -> Social preview)
rsvg-convert -w 1280 -h 640 docs/social-preview.svg -o social-preview.png
```
