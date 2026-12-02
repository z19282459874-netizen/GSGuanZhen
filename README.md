<div align="center">
  <img src="GSGuanZhen/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png" alt="GS Frame App Icon" width="112" height="112" style="border-radius: 24px;" />
  <h1>GS Frame · GS 观帧 · GS 観フレーム</h1>
  <p><strong>An On-Device Real-Time Computational Photography &amp; Multi-Tier Neural Aesthetic Composition Engine for iOS</strong></p>

  <p>
    <strong>English</strong> &nbsp;|&nbsp;
    <a href="./README_ZH.md">简体中文</a>
  </p>

  <p>
    <img src="https://img.shields.io/badge/Platform-iOS%2016.0%2B%20%7C%20iOS%2018%20Camera%20Control-0A84FF?style=flat-square" alt="Platform" />
    <img src="https://img.shields.io/badge/Swift-5.9%20%7C%20SwiftUI%20%2B%20AVFoundation-F05138?style=flat-square" alt="Swift" />
    <img src="https://img.shields.io/badge/CoreML-YOLO11m%20%2B%20DeepLabV3%20(FP16)-111111?style=flat-square" alt="CoreML" />
    <img src="https://img.shields.io/badge/Color%20Engine-32%20%C3%97%2033%C2%B3%203D%20LUTs-38BDF8?style=flat-square" alt="3D LUTs" />
    <img src="https://img.shields.io/badge/Runtime-100%25%20Offline%20(~118%20MB)-10B981?style=flat-square" alt="Offline" />
    <img src="https://img.shields.io/badge/Version-v4.2.0%20(Build%208)-4EC5D4?style=flat-square" alt="Version" />
    <img src="https://img.shields.io/badge/License-MIT-64748B?style=flat-square" alt="License" />
  </p>
  <p>
    <a href="https://github.com/z19282459874-netizen/GSGuanZhen/releases/latest"><strong>Download Latest Unsigned IPA (GitHub Releases)</strong></a>
  </p>
</div>

---

## Abstract

Real-time aesthetic composition guidance on mobile imaging devices presents four coupled engineering and algorithmic challenges: **(i) multi-model inference & cold-start latency** under strict thermal and frame-budget constraints, **(ii) perceptual jitter and outlier jumping** of semantic anchor trajectories across consecutive frames, **(iii) geometric coordinate drift** between sensor metadata space and cropped `aspectFill` viewfinders, and **(iv) color fidelity degradation** when emulating analog photographic stocks on mobile GPUs.

**GS Frame (`GSGuanZhen`)** is a fully offline, native iOS computational photography system (~118 MB self-contained `.ipa`) designed to resolve these bottlenecks end-to-end on Apple Silicon. Version **v4.2.0** introduces **zero-stutter asynchronous CoreML & acoustic warm-up** with a 0.5 s Swiss optical aperture reveal, a **60 Hz Metal GPU True 3D LUT live viewfinder** (`MetalLUTPreviewView`) for 100% WYSIWYG film emulation, **visible-viewport 114-gray letterbox YOLO11m + iOS 17+ `VNGenerateForegroundInstanceMaskRequest` + `VNDetectFaceLandmarksRequest` eye-pupil anchoring** unified inside a **ByteTrack + 60 Hz IMU gyro + Casiez One-Euro tracking engine**, and four flagship shooting modes (**Photo**, **Optical Aperture Bokeh `f/1.0–f/5.6`**, **Handheld Stabilized Long Exposure**, and **AI Best-Shot Burst**). All controls are framed inside an Aqua Lake Blue × VisionOS/iOS 26 Liquid Glass interface with persistent settings, an in-app **GS Film Roll Gallery**, an offline **AI Darkroom**, native **iOS 18 Camera Control**, and a serverless **QR Recipe Protocol (`GSFRAME://R1/`)**.

---

## Key Contributions

- **Zero-Stutter Asynchronous Startup & 60 Hz Metal True 3D LUT Viewfinder (`MetalLUTPreviewView` + `GSLaunchCurtainView`)**: Decouples `YOLO11m`, `DeepLabV3`, `CIContext`, and procedural acoustic engine initialization completely off the main thread while warming `AVCaptureSession` immediately; renders live `CVPixelBuffer` frames directly through 33³ binary `CIColorCubeWithColorSpace` on Metal GPU with zero CPU readback.
- **Viewport-Unified Multi-Engine Perception & ByteTrack/One-Euro Stabilization (`VisionAnalyzer` + `SubjectTracker` + `ForegroundSubjectDetector`)**: Crops strictly to the visible viewport (`visibleSensorRect`) with distortion-free 114/255 gray letterboxing for `YOLO11m`, fuses iOS 17+ foreground pixel-mask centroids and true eye-pupil landmarks, and stabilizes tracks at 60 Hz via persistent ByteTrack ID association, IMU gyro pan prediction, optical-flow spike gating, and Casiez One-Euro adaptive filtering.
- **Four Computational Shooting Modes (`ApertureBokehEngine` + `LongExposureEngine` + `BurstSelectorEngine`)**: Supports classic AI Photo (48MP / ProRAW / HEIF / JPEG), computational optical bokeh (`f/1.0–f/5.6` via foreground instance mask + `CIDiscBlur`), handheld multi-frame long exposure (Silky Water / Light Trails / Night Stack with `VNTranslationalImageRegistrationRequest` alignment), and AI Best-Shot Burst (Laplacian sharpness + eye-openness + composition scoring).
- **Computational Master Photography Knowledge Base (`MasterPhotographyLibrary`)**: Encodes 24 canonical photographic masters and 7 compositional paradigms (Rule of Thirds, Golden Spiral, Negative Space, Frame-in-Frame, Diagonal, Symmetry, Leading Lines) with real-time gaze-aware lead room, skeletal joint-crop avoidance (`PortraitPoseDirector`), and visual–IMU horizon fusion.
- **Pro Tactile Ergonomics, Film Roll & Settings Persistence (`FilmRollStore` + `AppSettingsStore` + `SettingsSheetView`)**: Adds tap-to-focus with vertical EV sun slider drag, 0.45 s long-press hardware AE/AF lock, persistent preferences, an in-app Film Roll Gallery with press-and-hold Original vs. Graded comparison, native iOS 18 Camera Control, procedural mechanical shutters with `CoreHaptics`, and trilingual localization (`ZH` / `EN` / `JA`).

---

## System Architecture

```mermaid
flowchart LR
    subgraph Hardware["Hardware & Sensor Layer"]
        CAM["AVCaptureSession\n(48MP / ProRAW / Video Buffer)"]
        IMU["CMMotionManager\n(Gravity & Roll Attitude)"]
        CTRL["iOS 18 Camera Control\n& Hardware Shutter Events"]
    end

    subgraph Perception["Three-Tier Asynchronous Perception (VisionAnalyzer)"]
        L1["Tier 1: 30-60 Hz\nVNTrackObjectRequest\n(Optical Flow + Tap-to-Lock)"]
        L2["Tier 2: 3.0-5.5 Hz\nYOLO11m FP16 (640x640)\nFace Yaw + Body Pose Director"]
        L3["Tier 3: 1.1-2.0 Hz\nDeepLabV3 FP16 (384x384)\n32-Bin Luma + Horizon + Classifier"]
    end

    subgraph Reasoning["Aesthetic State Machine (CompositionEngine)"]
        MATCH["Master & Paradigm Matcher\n(24 Masters / 7 Rules / 150+ Tags)"]
        STAB["Velocity-Adaptive Damping\nOutlier Gate & Hysteresis Lock"]
        SCORE["Multi-Objective Scoring\n(Alignment + Level + Craft)"]
    end

    subgraph Presentation["Decoupled Rendering & Imaging"]
        STORE["TrackingOverlayStore (60 Hz)\nExact aspectFill Projection"]
        HUD["HUD & Pro Drawer (~7 Hz)\nManual ISO/SS/WB/MF + Peaking/Zebra"]
        LUT["MasterToneProcessor (CoreImage GPU)\n32 x 33^3 Binary 3D LUT + Halation + Grain"]
        ECO["AI Darkroom & Recipe Protocol\n(GSFRAME://R1/ Offline QR Cards)"]
    end

    CAM --> L1
    CAM --> L2
    CAM --> L3
    L1 --> MATCH
    L2 --> MATCH
    L3 --> MATCH
    IMU --> SCORE
    MATCH --> STAB --> SCORE
    STAB --> STORE
    SCORE --> HUD
    CTRL --> CAM
    CAM --> LUT --> ECO
```

---

## Algorithmic Formulation & Methodology

### 1. Multi-Tier Heterogeneous Scheduling

To maintain deterministic viewfinder responsiveness across generations of Apple Silicon, `DeviceCapabilityManager` inspects `utsname().machine` at launch and assigns one of three inference budgets:

| Performance Tier | Representative SoCs / Devices | Tier 1: Optical Flow | Tier 2: `YOLO11m` + Pose | Tier 3: `DeepLabV3` + Luma | 48MP / ProRAW / Camera Control |
| :--- | :--- | :---: | :---: | :---: | :--- |
| **Flagship** | A17 Pro – A19+ (iPhone 15 Pro – 17 Series) | `16.7 ms` (60.0 Hz) | `180 ms` (~5.5 Hz) | `500 ms` (2.0 Hz) | 48MP + ProRAW (Pro) + Camera Control (16/17) |
| **High** | A15 – A16 (iPhone 13 – 15, SE 3rd) | `22.2 ms` (45.0 Hz) | `240 ms` (~4.2 Hz) | `650 ms` (~1.5 Hz) | 48MP (14 Pro / 15) + ProRAW (Pro) |
| **Standard** | A13 – A14 (iPhone 11 – 12 Series) | `33.3 ms` (30.0 Hz) | `340 ms` (~3.0 Hz) | `900 ms` (~1.1 Hz) | ProRAW (12 Pro) |

When the user taps an object on screen, `VisionAnalyzer.lockObject(atNormalizedPoint:)` prioritizes the tightest enclosing `YOLO11m` bounding box (falling back to face/pet boxes or an $18\% \times 18\%$ local patch) and locks `VNTrackObjectRequest` at `.accurate` level. Mid-tier `YOLO11m` detections gently correct long-horizon optical-flow drift whenever $\text{IoU}(B_{\text{YOLO}}, B_{\text{track}}) > 0.45$.

---

### 2. Exact Sensor-to-Viewport Projection (`aspectFill`)

Because iOS camera sensors operate natively in landscape orientation while the preview layer applies `.resizeAspectFill` cropping, naive linear scaling of portrait normalized coordinates $(u_x, u_y) \in [0,1]^2$ onto view bounds induces severe horizontal parallax drift. GS Frame defines an exact bijective map $\Phi$ into AVFoundation metadata coordinates $(m_x, m_y)$ before projecting via `AVCaptureVideoPreviewLayer`:

$$
(m_x, m_y) = \Phi(u_x, u_y) =
\begin{cases}
(u_y,\; 1 - u_x), & \text{back camera} \\
(u_y,\; u_x), & \text{front mirrored camera}
\end{cases}
$$

$$
\mathbf{p}_{\text{layer}} = \mathcal{P}_{\text{layer}}\!\left(\Phi(u_x, u_y)\right), \qquad
(u_x, u_y) = \Phi^{-1}\!\left(\mathcal{P}_{\text{layer}}^{-1}(\mathbf{p}_{\text{tap}})\right)
$$

where $\mathcal{P}_{\text{layer}}$ denotes `layerPointConverted(fromCaptureDevicePoint:)` and $\mathcal{P}_{\text{layer}}^{-1}$ denotes `captureDevicePointConverted(fromLayerPoint:)`. Bounding rectangles transform analogously via `layerRectConverted(fromMetadataOutputRect:)`.

---

### 3. Velocity-Adaptive Damping, Outlier Gate & Hysteresis Lock

Let $\mathbf{a}_t^{\text{raw}} \in [0,1]^2$ denote the detected subject anchor at frame $t$, $\hat{\mathbf{a}}_{t-1}$ the filtered anchor, and $d_t = \|\mathbf{a}_t^{\text{raw}} - \hat{\mathbf{a}}_{t-1}\|_2$.

1. **Dropout Hold & Outlier Gate**: Short detection dropouts are bridged for up to $K_{\text{hold}} = 6$ frames. Under automatic tracking, instantaneous jumps with $d_t > 0.20$ are quarantined until confirmed by $3$ consecutive spatially consistent observations ($\|\mathbf{a}_t^{\text{raw}} - \mathbf{a}_{\text{pending}}\|_2 < 0.11$), preventing false background jumps while remaining bypassed during explicit tap-to-lock transitions.
2. **Velocity-Adaptive Exponential Smoothing**: Inspired by the One-Euro filter, the smoothing gain $\alpha(d_t)$ suppresses micro-tremor inside the dead zone while tracking deliberate camera pans smoothly:

$$
\alpha(d_t) =
\begin{cases}
0.04, & d_t < 0.012 \\
0.11, & 0.012 \le d_t < 0.045 \\
\min\!\bigl(0.24,\; 0.11 + 0.90\,(d_t - 0.045)\bigr), & d_t \ge 0.045
\end{cases}
$$

$$
\hat{\mathbf{a}}_t = \hat{\mathbf{a}}_{t-1} + \alpha(d_t)\bigl(\mathbf{a}_t^{\text{raw}} - \hat{\mathbf{a}}_{t-1}\bigr), \qquad \alpha_{\text{rect}} = 0.85\,\alpha(d_t)
$$

3. **Hysteresis Quadrant & Target Anchor Lock**: To prevent discrete oscillation of golden-spiral orientations or rule-of-thirds intersections near screen midlines, a candidate anchor $\mathbf{g}_{\text{cand}}$ replaces the locked anchor $\mathbf{g}_{\text{locked}}$ only if it moves continuously ($\|\mathbf{g}_{\text{cand}} - \mathbf{g}_{\text{locked}}\|_2 < 0.08$) or improves subject alignment by a strict hysteresis margin:

$$
\|\mathbf{g}_{\text{cand}} - \hat{\mathbf{a}}_t\|_2 + \delta_{\text{hyst}} < \|\mathbf{g}_{\text{locked}} - \hat{\mathbf{a}}_t\|_2
$$

with $\delta_{\text{hyst}} = 0.085$ for general target anchors and $\delta_{\text{spiral}} = 0.090$ for Fibonacci spiral quadrant flips.

---

### 4. Multi-Objective Aesthetic Scoring & Sensor Fusion

For landscape and architectural scenes, optical horizon estimates from Apple Vision ($\theta_{\text{vision}}$) are fused with CoreMotion gravity roll ($\theta_{\text{IMU}}$):

$$
\theta_{\text{eff}} = 0.4\,\theta_{\text{vision}} + 0.6\,\theta_{\text{IMU}}
$$

Frame-level compositional quality is evaluated via a bounded 100-point objective combining spatial alignment ($S_{\text{align}} \in [0,46]$), horizon/top-down attitude accuracy ($S_{\text{level}} \in [0,22]$), and photographic craft penalties ($S_{\text{craft}} \in [0,32]$):

$$
S_{\text{align}} = 46\left(1 - \min\!\left(\frac{\|\mathbf{g}_t - \hat{\mathbf{a}}_t\|_2}{0.30},\; 1\right)\right), \qquad
S_{\text{level}} = 22\left(1 - \min\!\left(\frac{|\theta_{\text{eff}}|}{14^\circ},\; 1\right)\right)
$$

$$
S_{\text{craft}} = 32 - 10\,\mathbb{I}_{\text{zoom}} - 7\,\mathbb{I}_{\text{headroom}} - 8\,\mathbb{I}_{\text{clutter}} - 6\,\mathbb{I}_{\text{overexp}>0.14}
$$

$$
S_t = 0.82\,S_{t-1} + 0.18\,\operatorname{clip}\!\left(S_{\text{align}} + S_{\text{level}} + S_{\text{craft}},\; 0,\; 100\right)
$$

When alignment satisfies $\|\mathbf{g}_t - \hat{\mathbf{a}}_t\|_2 < 0.068$ with zero blocking craft warnings, optional **Auto-Shutter** accumulates a continuous `0.60 s` lock dwell before triggering a damped exposure.

---

### 5. Pre-Compiled 33³ 3D LUT & Optical Film Pipeline

Each of the 32 film, monochrome, cinema, and master color profiles is pre-generated offline (`scripts/generate_luts.py`) into a contiguous binary `Float32` RGBA lattice of dimension $N = 33$ ($33^3 \times 4 \times 4 = 574{,}992\text{ bytes}$ per `.gslut` volume). On capture, `MasterToneProcessor` executes an end-to-end GPU CoreImage graph:

1. **Color Cube Mapping**: Zero-parse memory-mapped load ($<0.5\text{ ms}$, cached in `NSCache`) directly into `CIColorCubeWithColorSpace` with continuous linear opacity blending $\beta \in [0,1]$.
2. **Chromatic Highlight Halation**: Extracts specular highlights via a warm red-orange color matrix bias, applies resolution-proportional Gaussian diffusion ($r = \max(8, 0.014 \min(W, H))$), and composites back into the image to emulate anti-halation layer scattering on tungsten stocks (e.g., CineStill 800T).
3. **Silver-Halide Grain & Optical Vignetting**: Synthesizes luminance-aware fine film grain, radial lens falloff, and aspect-ratio framing (`4:3`, `3:2`, `16:9`, `1:1`, XPan `65:24`, Anamorphic `2.39:1`) prior to gallery watermark stamping (`Swiss White`, `Darkroom Black`, `Polaroid`, `XPan Cinema`).

---

## Embedded Offline Models & Asset Footprint

All neural weights and color lattices are compiled and bundled inside `GSGuanZhen.app` during CI—requiring **zero cloud API calls, zero runtime downloads, and zero telemetry**.

| Bundled Artifact | Architecture / Specification | Input / Format | Precision & Optimizations | Role in Pipeline |
| :--- | :--- | :--- | :--- | :--- |
| `YOLO11m.mlmodelc` | Ultralytics YOLO11m (80 COCO classes) | `640 × 640` RGB | FP16 + embedded CoreML NMS | Mid-frequency object detection & tap-to-lock anchoring |
| `DeepLabV3.mlmodelc` | TorchVision DeepLabV3 ResNet-50 | `384 × 384` RGB | FP16 + in-graph ImageNet norm + `Int32` argmax | Semantic sky/ground/vegetation/subject ratios & horizon estimation |
| `32 × *.gslut` | Film / Cinema / Monochrome / Master LUTs | `33 × 33 × 33` RGBA | Contiguous `Float32` binary (~18.4 MB total) | Hardware `CIColorCubeWithColorSpace` color grading |
| **Final `.ipa` Package** | Unsigned universal ARM64 iOS bundle | `GSGuanZhen-unsigned.ipa` | **117.90 MB** (`123,624,339 bytes`) | 100% offline flagship deployment |

---

## Hardware Integration & Offline Ecosystem

- **iOS 18 Camera Control (`iPhone 16 / 17` Series)**: Registers native `AVCaptureSystemZoomSlider`, `AVCaptureSystemExposureBiasSlider`, and custom `AVCaptureIndexPicker` controls for switching 24 Master Styles and 32 3D LUTs directly via capacitive side-button gestures, alongside `AVCaptureEventInteraction` tactile shutter capture (with physical volume-button shutter fallback on earlier iPhones).
- **Manual Pro Controls & Live Exposure Scopes**: Slide-in Glacier Ice-Blue **Pro Drawer** featuring full manual ISO, Shutter Speed, Kelvin White Balance, Manual Focus (with real-time **Focus Peaking**), Exposure Compensation, **Zebra Overexposure Warnings**, **32-Bin Live Luminance Histogram**, 48MP / Apple ProRAW capture, Auto-Shutter, and 3s/10s Self-Timer.
- **Procedural Acoustic Shutter & Dual-Curtain Haptics (`AcousticHapticEngine`)**: Synthesizes 4 mechanical shutter signatures (*Leica M Cloth*, *Hasselblad Leaf*, *Contax Crisp*, *Silent*) as in-memory PCM WAV buffers synchronized with `CHHapticEngine` two-curtain transient events and zoom-wheel mechanical detents.
- **Serverless Photographer Recipe Protocol (`RecipeManager`)**: Serializes complete creative configurations (LUT, Master, Aspect Ratio, Watermark, Grain/Halation/Vignette/Warmth) into portable Base64URL URIs (`GSFRAME://R1/<payload>`) rendered onto 1080×1440 Swiss-grid QR Recipe Card PNGs, importable offline via `CIDetectorTypeQRCode` or text paste.
- **Offline AI Darkroom (`AIDarkroomView`)**: Imports existing library photos for AI horizon leveling, master-guided smart cropping, 32-LUT + film optics re-grading, interactive Before/After split-screen inspection, and lossless gallery export.

---

## Repository Structure

```text
GSGuanZhen/
├── project.yml                         # XcodeGen specification (iOS 16.0+, Swift 5.9, v4.0.0)
├── .github/workflows/build-ipa.yml     # Cached macOS-15 CI pipeline (CoreML + LUTs + unsigned IPA)
├── scripts/
│   ├── export_coreml_models.py         # Exports YOLO11m & DeepLabV3 ResNet-50 FP16 .mlpackage
│   └── generate_luts.py                # Synthesizes 32 binary 33x33x33 Float32 .gslut cubes
└── GSGuanZhen/
    ├── App/                            # App entry point & Info.plist (ZH/EN/JA localizations)
    ├── Core/                           # LocalizationManager, RecipeManager (QR & GSFRAME://R1/)
    ├── AI/                             # VisionAnalyzer, CoreMLDetector, CoreMLSegmenter,
    │                                   # PortraitPoseDirector, LightAndEdgeAnalyzer,
    │                                   # CompositionEngine, MasterPhotographyLibrary,
    │                                   # SemanticClassifier, MotionManager, TrackingOverlayStore
    ├── Camera/                         # CameraManager, CameraPreviewView, DeviceCapabilityManager,
    │                                   # AcousticHapticEngine, FilmLUTLibrary,
    │                                   # MasterToneProcessor, WatermarkRenderer
    ├── Views/                          # ContentView, CompositionOverlayView, GuidanceHUDView,
    │                                   # ProControlsDrawerView, ZoomWheelView, AIDarkroomView,
    │                                   # RecipeSheetView, MasterLibrarySheet, PhotoPreviewSheet
    └── Resources/                      # Swiss white/black/ice-blue AppIcon & CI-generated Models/LUTs
```

---

## Reproducible Build & Cloud Packaging

GS Frame is designed for **zero-Mac reproducible compilation** using XcodeGen and GitHub Actions (`macos-15-intel` with Xcode 16 / iOS 18 SDK):

### Option A: Automated GitHub Actions Build (Recommended for Windows / Linux)

1. Push the repository to GitHub or trigger **Actions → `Build Unsigned IPA (GS 观帧)` → Run workflow**.
2. The pipeline automatically caches `GSGuanZhen/Resources/Models/` and `GSGuanZhen/Resources/LUTs/` keyed on `scripts/export_coreml_models.py` and `scripts/generate_luts.py` (**~9.5 min** cold build with model export; **~2 min** on warm cache).
3. Download the `GSGuanZhen-unsigned-ipa` artifact and extract `GSGuanZhen-unsigned.ipa`.
4. Sign and sideload onto a physical iPhone (iOS 16.0+) using your preferred signing toolchain (e.g., AltStore, SideStore, Sideloadly, or TrollStore).

### Option B: Local Build on macOS

```bash
# 1. Generate 32 binary 3D LUTs & export FP16 CoreML packages
python3 -m pip install torch torchvision ultralytics coremltools numpy
python3 scripts/generate_luts.py
python3 scripts/export_coreml_models.py

# 2. Generate Xcode project via XcodeGen and build unsigned IPA
brew install xcodegen
xcodegen generate
xcodebuild clean build \
  -project GSGuanZhen.xcodeproj \
  -scheme GSGuanZhen \
  -configuration Release \
  -sdk iphoneos \
  CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=NO
```

> **Note**: To customize the Bundle Identifier prior to signing, update `PRODUCT_BUNDLE_IDENTIFIER` (`com.gs.guanzhen`) in [`project.yml`](./project.yml) or override it directly in your signing tool.

---

## Citation

If you reference the system architecture, multi-tier on-device perception scheduling, or composition stabilization methodology of **GS Frame** in research, technical reports, or derivative computational photography projects, please cite:

```bibtex
@software{gsframe2026,
  title   = {{GS Frame (GS 观帧)}: An On-Device Real-Time Computational Photography and Multi-Tier Neural Aesthetic Composition Engine for iOS},
  author  = {{GS Frame Research \& Engineering Team}},
  version = {4.0.0},
  year    = {2026},
  url     = {https://github.com/z19282459874-netizen/GSGuanZhen}
}
```

## Research & Usage Notice

This repository is maintained for computational photography research, engineering reference, and personal device evaluation. All bundled third-party model architectures (`YOLO11m`, `DeepLabV3 ResNet-50`) remain subject to their respective upstream licenses.
