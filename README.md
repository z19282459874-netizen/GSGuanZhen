<div align="center">
  <img src="docs/assets/hero-banner.png" alt="GS Frame — On-Device Computational Photography Engine" width="100%" />

  <br />

  <img src="GSGuanZhen/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png" alt="GS Frame App Icon" width="76" height="76" />

  <h1>GS Frame · GS 观帧 · GS 観フレーム</h1>

  <p><strong>Zero-Cloud Computational Photography &amp; Real-Time Neural Composition Engine for iOS &amp; Android.</strong></p>

  <p>
    <strong>English</strong> &nbsp;·&nbsp;
    <a href="./README_ZH.md">简体中文</a>
  </p>

  <p>
    <a href="https://github.com/z19282459874-netizen/GSGuanZhen/releases/latest">
      <img src="https://img.shields.io/badge/Release-v9.0.0%20(Build%2020)-0F172A?style=flat-square&logo=apple&logoColor=93C5FD" alt="Release v9.0.0" />
    </a>
    <img src="https://img.shields.io/badge/Platform-iOS%2016.0%2B%20%7C%20Android%208.0%2B%20Native-111827?style=flat-square" alt="Platform" />
    <img src="https://img.shields.io/badge/Thermal-IceCore%202.0%20Cool%2060fps-111827?style=flat-square" alt="IceCore 2.0" />
    <img src="https://img.shields.io/badge/Framing-Cinema%20Monitor%20Landscape%20%2B%2034%20Templates-111827?style=flat-square" alt="Cinema Monitor Landscape" />
    <img src="https://img.shields.io/badge/Privacy-100%25%20Offline%20(IPA%20%2B%20APK)-064E3B?style=flat-square" alt="100% Offline" />
    <img src="https://img.shields.io/badge/License-MIT-1F2937?style=flat-square" alt="MIT License" />
  </p>

  <p>
    <a href="https://github.com/z19282459874-netizen/GSGuanZhen/releases/latest"><strong>Download v9.0.0 IPA &amp; Android APK</strong></a>
    &nbsp;&nbsp;·&nbsp;&nbsp;
    <a href="#keynote-film"><strong>Watch 1080p60 Film</strong></a>
    &nbsp;&nbsp;·&nbsp;&nbsp;
    <a href="#flagship-capabilities"><strong>Capabilities</strong></a>
    &nbsp;&nbsp;·&nbsp;&nbsp;
    <a href="#system-architecture"><strong>Architecture</strong></a>
    &nbsp;&nbsp;·&nbsp;&nbsp;
    <a href="#quick-start"><strong>Quick Start</strong></a>
  </p>
</div>

---

## Overview

**GS Frame (`GSGuanZhen`)** is a native iOS computational photography camera engineered from first principles for Apple Silicon. Every neural network, 3D color lattice, ultra-fine physical film grain plate, and mechanical shutter profile is compiled directly into the self-contained **847.7 MB** application bundle—delivering studio-grade optics, real-time aesthetic guidance, and multi-frame computational imaging with **zero cloud APIs, zero subscriptions, and zero telemetry**.

Built on a **12-Model 3-Track Hyperion CoreML architecture** (`YOLO11x` + `DINOv2-Small Re-ID` + `DepthAnythingV2-Base 518²` + `DeepLabV3-ResNet101`), a **120 Hz ProMotion Liquid-Glass HUD Interpolator**, a **zero-copy hardware `65³` Metal GPU 3D LUT viewfinder**, a **Zero-Glitch Native Landscape Engine**, and an **AI Smart Suite Copilot**, GS Frame bridges precision manual camera hardware with rock-steady on-device intelligence.

---

## Keynote Film

<div align="center">
  <a href="https://github.com/z19282459874-netizen/GSGuanZhen/releases/download/v8.0.0/GSFrame-v8.0-Keynote-1080p60.mp4">
    <img src="docs/assets/keynote-preview.gif" alt="GS Frame v8.0 Keynote Film Preview (1080p60)" width="96%" />
  </a>
  <p>
    <a href="https://github.com/z19282459874-netizen/GSGuanZhen/releases/download/v8.0.0/GSFrame-v8.0-Keynote-1080p60.mp4">
      <strong>▶ Download / Watch Full 1080p 60fps Keynote Film with Sound (90s · 10-Act Silver Ceramic × Darkroom Edition · 41.7 MB MP4)</strong>
    </a>
    <br />
    <sub>Rendered programmatically via our open-source <a href="./promo-video">Remotion Keynote Studio</a> (supports 1080p60 &amp; 4K60 master export).</sub>
  </p>
</div>

---

## Flagship Capabilities

### 1. Five Computational Shooting Modes

| Mode | Core Pipeline | Key Capabilities |
| :--- | :--- | :--- |
| **Photo** | 16-bit Linear Display P3 GPU + Full EXIF HEIF/JPEG | 48MP / Apple ProRAW / wide-gamut HEIF & JPEG, 3 optical rendering profiles, skin-tone protection & high-ISO shadow denoise |
| **Smart HDR** | Sub-Pixel Registered 3-Frame Bracket (`-1.5 / 0 / +1.5 EV`) | Vision translational alignment + dual-scale anti-halo 16-bit Display P3 fusion with zero handheld ghosting |
| **Aperture Bokeh** | `DepthAnythingV2-Base` (518²) + Instance Mask + Specular Orbs | True front-to-back progressive optical bokeh (`f/1.0 – f/5.6`) with razor-sharp hair/foliage edges, circular specular bloom, and automatic RAM unloading |
| **Slow Shutter** | Handheld Multi-Frame Registration (`Vision` Alignment) | Tripod-free **Silky Water**, **Light Trails**, and **Night Stack** computational long exposures |
| **AI Burst** | High-Speed Burst + Multi-Metric Quality Scorer | Automatic best-shot selection scoring Laplacian sharpness, eye-openness, and compositional alignment |

### 2. Zero-Glitch Native Landscape Engine
- **60 Hz CoreMotion Gravity Hysteresis**: Detects `.portrait`, `.landscapeLeft`, `.landscapeRight`, and `.portraitUpsideDown` smoothly without jitter or preview session reloads.
- **0.1° Multi-Orientation Horizon Level**: Orientation-adaptive roll computation fused with visual horizon cues.
- **True Landscape Imaging Pipeline**: Remaps composition anchors, aspect-ratio crops (e.g., horizontal `3:2`, `16:9`, `65:24 XPan`, `2.39:1`), EXIF orientation metadata, and gallery watermark frames natively for landscape capture.

### 3. AI Smart Suite Copilot & Pro Optical Telemetry
- **Contextual Copilot Director**: Fuses scene semantics, subject motion velocity, live 32-bin histogram highlight/shadow clipping, hand-shake rate, and focal length into debounced one-tap action pills (`Smart HDR`, `-0.7 EV`, `+0.7 EV`, `AI Burst`, `f/1.4`, `2× Lens`, `Slow Shutter`, `16:9 Cinema`, `Hold Steady`).
- **AI Auto-Pilot**: Optional damped EV highlight protection that quietly prevents blown highlights in high-contrast scenes.
- **Live Optical Telemetry & Pro Manual Drawer**: Real-time `Focal mm · ISO · Shutter · EV` HUD with clip/shake alerts, full manual `ISO / S / WB / MF / EV` controls, **Focus Peaking**, **Zebra Overexposure Warnings**, **32-Bin Live Histogram**, and native **iOS 18 Camera Control** integration.

### 4. Master Optics, 16-bit Display P3 Color Science & Zero-Friction Ergonomics
- **16-bit Linear Display P3 & Three Optical Profiles**: Eliminates harsh smartphone digital oversharpening with three switchable optical finishing profiles (**Organic Optical**, **Crisp Vivid**, **Pure Negative**), intelligent face **skin-tone protection** under stylized LUTs, **high-ISO shadow chroma denoise**, and full **EXIF/GPS/Lens preservation** in HEIF & JPEG exports.
- **Categorized Shooting Style Blocks & 34 Interactive Templates (`v8.1`)**: Completely removes distracting static golden-spiral and grid lines from the viewfinder—leaving only a razor-clean **0.1° Horizon Level + Live AI Subject Tracking & Target Anchor**. Explore **6 dedicated style blocks** (**Landscape · Portrait · Street · Architecture & Night · Still Life & Food · Wildlife & Pets**) containing **34 curated shooting templates**, each with minimalist composition schematics, 3-step live director cues (Camera Position · Lighting · Framing), optional one-tap focal/aspect/LUT sync, and restrained **Glacier Ice Blue (`#7CC4FA / #BAE6FD`) × Silver Smoked Liquid Glass** aesthetics.
- **GS Universal Aesthetic Engine & DINOv2 Neural Re-ID Lock**: Synthesizes global photographic grammar with **ByteTrack** persistent IDs, **DINOv2-Small 384-D dual-prototype visual embeddings** (immutable initial anchor + slow lighting-adaptive prototype), full-frame occlusion re-acquisition, **120 Hz ProMotion Kalman + critically-damped HUD interpolation**, lens-switch anti-fly-box protection, and strict target hysteresis.
- **Hardware `65³` Live Cinema Color & Tactile Ergonomics**: Single-pass zero-copy Display P3 Metal shader binding **48 × `65³` hardware 3D LUTs live in the viewfinder** (8× lattice precision eliminating sky banding, auto-stepping to `33³` under thermal throttling), long-press favorites pinning, inline mix slider, **Zen Clean Viewfinder Mode**, non-blocking rapid-fire capture queue, **3072×3072 physical silver-halide grain plates**, optical halation, **4 adaptive watermarks**, and **6 mechanical shutters** with `CoreHaptics`.

### 5. True Non-Destructive Offline Ecosystem
- **Non-Destructive GS Film Roll Studio**: Saves wide-gamut negatives + EXIF alongside every capture—re-develop any photo after shooting by swapping 48 LUTs, mix intensity, optical rendering profile, `DepthAnythingV2` bokeh `f/1.0–f/5.6`, aspect ratio, and watermarks, inspect with pinch-zoom & interactive split-curtain compare, and re-export Display P3 + EXIF to Photos.
- **AI Darkroom**: Post-capture horizon leveling, smart re-composition, `DarkroomSuperRes` neural upscaling, and lossless export.
- **Serverless QR Recipe Protocol (`GSFRAME://R1/`)**: Export and import complete look recipes as 1080×1440 Swiss-grid QR cards completely offline.
- **Trilingual Native UI**: Full `English`, `简体中文`, and `日本語` localization inside a restrained Glacier Ice Blue × Silver Liquid Glass interface.

---

## System Architecture

```mermaid
flowchart LR
    subgraph Hardware["1. Hardware & Sensor Layer"]
        CAM["AVCaptureSession\n48MP · ProRAW · 60fps Video"]
        IMU["CMMotionManager (60 Hz)\nGravity Orientation · 0.1° Roll · Shake"]
        CTRL["iOS 18 Camera Control\nHardware Shutter & Haptics"]
    end

    subgraph Perception["2. 12-Model 3-Track Hyperion Perception & Thermal Governor"]
        GOV["ThermalPerformanceGovernor\nUltra · Pro · Cool Lite · Idle Cruise · RAM Relief"]
        ULTRA["Ultra / Pro Tracks (9 Models)\nYOLO11x · YOLO11m · DINOv2 Re-ID\nDeepLabV3-R101/R50 · DepthAnythingV2 Base/Small\nAestheticSceneNet · DarkroomSuperRes"]
        LITE["Cool Lite Track (3 Models)\nYOLO11n · DeepLabV3Lite\nAestheticSceneNetLite"]
        TRACK["SubjectTracker + 120Hz HUD\nByteTrack · DINOv2 Dual-Prototype · Gyro\nKalman 120Hz Critically-Damped Interpolation"]
    end

    subgraph Reasoning["3. Aesthetic & Copilot Engine"]
        COMP["CompositionEngine\nUniversal Aesthetic Grammar\nRule & Anchor Hysteresis · Landscape Remap"]
        COPILOT["AISmartSuiteDirector\nOne-Tap Copilot Pills\nAI Auto-Pilot EV Guard"]
    end

    subgraph Imaging["4. Hardware 65³ Metal GPU & 5-Mode Capture"]
        PREVIEW["MetalLUTPreviewView\nSingle-Pass 65³/33³ Display P3 3D LUT"]
        MODES["5 Flagship Modes\nPhoto · Smart HDR · Bokeh\nSlow Shutter · AI Burst"]
        EXPORT["MasterToneProcessor\n16-bit P3 · 65³ LUT · 3K Grain\nSkin Protection · Full EXIF"]
    end

    subgraph Ecosystem["5. Offline Ecosystem"]
        ECO["Non-Destructive Film Roll · AI Darkroom\nGSFRAME://R1/ QR Recipes"]
    end

    CAM --> ULTRA & LITE & PREVIEW & MODES
    GOV -.-> ULTRA & LITE
    ULTRA & LITE --> TRACK --> COMP
    IMU --> TRACK & COMP & COPILOT
    COMP --> COPILOT
    CTRL --> CAM
    MODES --> EXPORT --> ECO
```

---

## On-Device Neural Stack & Asset Footprint

All neural weights, color cubes, textures, and acoustics are compiled into `GSGuanZhen.app` during CI. Zero external downloads at runtime.

| Component | Specification | Precision / Format | Role |
| :--- | :--- | :--- | :--- |
| **Hyperion Ultra Track (4 Models)** | `YOLO11x` (mAP 54.7), `SubjectReID` (DINOv2-Small 384-D), `DepthAnythingV2Base` (518×518), `DeepLabV3Ultra` (ResNet-101 512×512) | FP16 `.mlmodelc` (Apple Neural Engine) | Flagship-nominal maximum detection accuracy, unbreakable neural Re-ID lock, hair-edge 3D depth bokeh (lazy-unloaded), and ultra-sharp segmentation |
| **Pro Balanced Track (5 Models)** | `YOLO11m`, `DeepLabV3` (ResNet-50), `DepthAnythingV2` (Small 392²), `AestheticSceneNet` (1000-class), `DarkroomSuperRes` (Real-ESRGAN x2+) | FP16 `.mlmodelc` (Apple Neural Engine) | Zero-hitch warm-state fallback, fast depth estimation, 1000-class scene atmosphere analysis, and offline 2× neural super-resolution |
| **Cool Lite Track (3 Models)** | `YOLO11n`, `DeepLabV3Lite` (MobileNetV3-L), `AestheticSceneNetLite` (MobileNetV3-L) | FP16 `.mlmodelc` (Apple Neural Engine) | Low-power thermal guard under sustained outdoor/summer shooting while preserving fluid Metal preview |
| **Dual-Resolution 3D LUTs** | `48 × 65³` live & export + `48 × 33³` low-power fallback | Contiguous binary `.gslut65` / `.gslut` | Hardware `65³` zero-banding Display P3 Metal preview (8× precision) & 16-bit cinema export |
| **Optical & Acoustic Assets** | `4 × 3072×3072` physical silver-halide grain plates + 6 lossless mechanical shutter packs | Lossless bundled textures & 48 kHz PCM audio | Zero-tiling 48MP analog film grain & dual-curtain `CoreHaptics` shutter acoustics |
| **Verified Release Bundle** | `GSGuanZhen-v8.0.0-unsigned.ipa` (Build 16) | Universal ARM64 iOS IPA (**847.7 MB**) | 100% self-contained offline deployment with strict single-active-heavy-track RAM management |

---

## Technical Deep-Dives

<details>
<summary><strong>Thermal Performance Governor &amp; Adaptive Hardware Tiers</strong></summary>

<br />

`ThermalPerformanceGovernor` continuously monitors `ProcessInfo.processInfo.thermalState`, battery level, and frame cadence, dynamically transitioning across four states:

| Governor State | Active Model Track | Rendering & HUD | Behavior |
| :--- | :--- | :--- | :--- |
| **Extreme / Flagship Nominal** | Ultra (`YOLO11x` + `DINOv2 Re-ID` + `ResNet-101/50`) | `65³` Metal LUT · **120 Hz** HUD | Full out-of-the-box flagship precision; heavy darkroom/bokeh models lazy-loaded & auto-unloaded after 18s |
| **Warm Guard (`.fair`)** | Pro (`YOLO11m` + `DINOv2 Re-ID` + `DeepLabV3Lite`) | `65³` Metal LUT · **120 Hz** HUD | Unloads `YOLO11x` seamlessly to stay cool while preserving Re-ID lock and 120 Hz feel |
| **Cool / Serious Thermal** | Cool Lite 3-Model Track (`YOLO11n` + Lite) | `33³` Metal LUT · 60 Hz HUD | Releases all heavy weights immediately via `memoryReliefNotification` to prevent dimming or throttling |
| **Idle Cruise** | Minimal keep-alive | Low-power standby | Automatically lowers inference load when stationary; wakes within 16 ms on hand motion or touch |

</details>

<details>
<summary><strong>Anti-Jump Tracking Stabilization &amp; Exact Sensor Projection</strong></summary>

<br />

- **Visible-Viewport Letterboxing**: `VisionAnalyzer` crops frames strictly to `visibleSensorRect` with distortion-free `114/255` gray letterboxing before `YOLO11x / m / n` inference, eliminating aspect-ratio coordinate skew.
- **DINOv2-Small Dual-Prototype Neural Re-ID**: `VisualReIDEngine` extracts 384-D L2-normalized visual embeddings (`anchorEmbedding` frozen at lock + slow EMA `adaptiveEmbedding`), enabling full-frame re-acquisition after complete pillar/passerby occlusions and rejecting cross-frame intruders even under severe backlighting.
- **120 Hz ProMotion Liquid-Glass HUD Interpolation**: `OverlayDisplayInterpolator` runs a lightweight local `TimelineView` with velocity-clamped Kalman micro-prediction and critically-damped exponential smoothing—eliminating 30 Hz discrete stepping on 120 Hz displays with zero full-view SwiftUI invalidations.
- **Lens-Switch Anti-Fly-Box & Composition Hysteresis**: Crossing physical lens boundaries (`0.5× / 1× / 2× / 3×`) flushes stale optical flow pyramids cleanly, while rule/master/target hysteresis prevents midline or optimal-lock flickering.

</details>

<details>
<summary><strong>Repository Structure</strong></summary>

```text
GSGuanZhen/
├── project.yml                         # XcodeGen spec (iOS 16.0+, Swift 5.9, v8.0.0 / Build 16)
├── .github/workflows/build-ipa.yml     # Cached macOS-15 CI pipeline (12 CoreML models + 48x2 LUTs + IPA)
├── docs/assets/                        # Hero banner & documentation visuals
├── scripts/
│   ├── export_coreml_models.py         # Exports 12 3-track FP16 CoreML packages (incl. YOLO11x, DINOv2, DepthV2-Base)
│   ├── generate_luts.py                # Synthesizes 48 x 33³ + 48 x 65³ binary 3D LUTs
│   └── generate_film_assets.py         # Generates 3072×3072 film grain plates & 6 shutter audio packs
└── GSGuanZhen/
    ├── App/                            # Entry point & trilingual Info.plist (EN / ZH / JA)
    ├── Core/                           # AppSettingsStore, FilmRollStore, GSTheme, LocalizationManager, RecipeManager
    ├── AI/                             # VisionAnalyzer, VisualReIDEngine, SubjectTracker, CompositionEngine,
    │                                   # AISmartSuiteDirector, CoreMLDetector, CoreMLSegmenter, DepthAnythingEngine,
    │                                   # AestheticSceneAnalyzer, DarkroomSuperResEngine, ForegroundSubjectDetector,
    │                                   # PortraitPoseDirector, LightAndEdgeAnalyzer, MasterPhotographyLibrary,
    │                                   # SemanticClassifier, MotionManager, TrackingOverlayStore, CompositionModels
    ├── Camera/                         # CameraManager, MetalLUTPreviewView, SmartHDREngine, ApertureBokehEngine,
    │                                   # LongExposureEngine, BurstSelectorEngine, ThermalPerformanceGovernor,
    │                                   # DeviceCapabilityManager, FilmLUTLibrary, MasterToneProcessor,
    │                                   # WatermarkRenderer, AcousticHapticEngine, CameraPreviewView
    ├── Views/                          # ContentView, GuidanceHUDView, CompositionOverlayView, ProControlsDrawerView,
    │                                   # ZoomWheelView, AIDarkroomView, FilmRollGalleryView, RecipeSheetView,
    │                                   # SettingsSheetView, MasterLibrarySheet, PhotoPreviewSheet, GSLaunchCurtainView
    └── Resources/                      # AppIcon & CI-generated Models / LUTs / FilmTextures / Sounds
```

</details>

---

## Quick Start

### Option 1 — Direct Sideload (Recommended)
1. Download **`GSGuanZhen-v8.0.0-unsigned.ipa`** from [**GitHub Releases**](https://github.com/z19282459874-netizen/GSGuanZhen/releases/latest).
2. Sign and install onto any physical iPhone running **iOS 16.0+** via **AltStore**, **SideStore**, **Sideloadly**, or **TrollStore**.

### Option 2 — Zero-Mac Cloud Build (GitHub Actions)
1. Fork this repository and trigger **Actions → `Build Unsigned IPA` → Run workflow**.
2. The `macos-15-intel` pipeline caches all 12 CoreML models, 96 LUT volumes, 3K film grain plates, and shutter packs automatically.
3. Download the `GSGuanZhen-unsigned-ipa` artifact directly from the completed workflow run.

### Option 3 — Local Build on macOS

```bash
# 1. Generate 48x 33³/65³ LUTs, 3K film assets & export 12 3-track CoreML models
python3 -m pip install "numpy<2.0" "torch==2.2.2" "torchvision==0.17.2" "coremltools>=7.2,<9.0" "ultralytics>=8.3.0" "transformers>=4.42.0,<5.0"
python3 scripts/generate_luts.py GSGuanZhen/Resources/LUTs
python3 scripts/generate_film_assets.py GSGuanZhen/Resources
python3 scripts/export_coreml_models.py GSGuanZhen/Resources/Models

# 2. Generate Xcode project and build unsigned Release bundle
brew install xcodegen
xcodegen generate
xcodebuild clean build \
  -project GSGuanZhen.xcodeproj \
  -scheme GSGuanZhen \
  -configuration Release \
  -sdk iphoneos \
  CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=NO
```

> **Bundle ID Customization**: Update `PRODUCT_BUNDLE_IDENTIFIER` (`com.gs.guanzhen`) in [`project.yml`](./project.yml) before building, or override it in your signing tool.

---

## Privacy & License

- **100% On-Device Privacy**: GS Frame performs zero network calls for inference, analytics, or asset loading. Every frame stays exclusively on your iPhone.
- **License**: Released under the [**MIT License**](./LICENSE). Bundled upstream neural architectures (`YOLO11`, `DINOv2`, `DeepLabV3`, `DepthAnythingV2`, `MobileNetV3`, `Real-ESRGAN`) remain subject to their respective upstream licenses.
