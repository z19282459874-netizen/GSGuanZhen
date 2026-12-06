# GS Frame v8.0 — Apple Keynote Showcase Video Studio

Programmatic 1080p60 / 4K60 Apple-Keynote-grade product film for **GS Frame (GS 观帧)** built with **Remotion + React + TypeScript + Procedural 48kHz Stereo Sound Design**.

## Quick Start

```bash
cd promo-video
npm install

# 1. Synthesize the 55s 48kHz stereo Apple-keynote soundtrack & mechanical shutter foley
python scripts/generate_keynote_audio.py

# 2. Launch live visual timeline editor
npm run studio

# 3. Render 1080p 60fps MP4 master (outputs to ../dist/GSFrame-v8.0-Keynote-1080p60.mp4)
npm run render

# 4. Optional: Render 4K (3840x2160) 60fps MP4 master
npm run render:4k
```

## 8-Act Storyboard (55.0s · 3,300 frames @ 60fps)

1. **Act 1 — Optical Awakening (`0.0s–5.5s`)**: 9-blade titanium aperture iris + anamorphic flare + kinetic title lockup
2. **Act 2 — 120Hz Liquid Glass HUD (`5.5s–13.5s`)**: 3D Titanium iPhone + live rain street viewfinder + `DINOv2` 99.4% lock + shutter flash
3. **Act 3 — Hyperion 12-Model 3-Track Engine (`13.5s–21.0s`)**: Ultra / Pro / Cool Lite CoreML architecture + thermal governor telemetry
4. **Act 4 — Hardware `65³` Metal LUT Wipe (`21.0s–29.0s`)**: Luminous glass comparison curtain (Linear RAW vs. `65³` Display P3 + 3K grain)
5. **Act 5 — Optical Bokeh & AI Copilot (`29.0s–36.5s`)**: `DepthAnythingV2-Base 518²` depth scan + `f/1.4` bokeh + 32-zone histogram
6. **Act 6 — Zero-Flicker Native Landscape (`36.5s–43.0s`)**: Silky 90° Titanium rotation + `0.0°` gyroscope horizon + `65:24 XPan` vista
7. **Act 7 — Apple Keynote Bento Grid (`43.0s–49.5s`)**: 6 obsidian-glass spec tiles synced to tactile haptic ticks
8. **Act 8 — Grand Finale (`49.5s–55.0s`)**: GS Frame app icon titanium lockup + final mechanical shutter close
