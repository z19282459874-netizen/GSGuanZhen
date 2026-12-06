import React from "react";
import {
  AbsoluteFill,
  Img,
  interpolate,
  spring,
  staticFile,
  useCurrentFrame,
  useVideoConfig,
} from "remotion";
import { StudioBackdrop } from "../components/StudioBackdrop";
import {
  ACTS,
  COLORS,
  EASE_APPLE,
  EASE_IN_OUT,
  FONTS,
  iceDarkroomTextStyle,
  sceneEnvelope,
  silverMetallicTextStyle,
} from "../design";

/**
 * Act 6 (48.0s - 58.0s | 600 frames) — Obsidian Optical Darkroom
 * DepthAnythingV2-Base 518^2 progressive f/1.4 optical bokeh + AI Copilot + 32-zone live histogram.
 */
export const Act6BokehCopilot: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const dur = ACTS.act6.duration;
  const env = sceneEnvelope(frame, dur, 26, 26);

  // Depth scanline glides vertically from top to bottom (frames 32 -> 175)
  const scanY = interpolate(frame, [32, 175], [-6, 106], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_IN_OUT,
  });
  const scanOpacity = interpolate(frame, [32, 60, 150, 175], [0, 1, 1, 0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  // Progressive optical bokeh ramp f/5.6 -> f/1.4 right after depth map finishes
  const bokehProgress = interpolate(frame, [120, 340], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_APPLE,
  });
  const blurPx = interpolate(bokehProgress, [0, 1], [0, 15.5]);
  const fStopVal = interpolate(bokehProgress, [0, 1], [5.6, 1.4]);

  // Copilot advice capsules pop smoothly
  const tip1 = spring({
    frame: Math.max(0, frame - 210),
    fps,
    config: { damping: 18, stiffness: 120 },
  });
  const tip2 = spring({
    frame: Math.max(0, frame - 310),
    fps,
    config: { damping: 18, stiffness: 120 },
  });

  // 32-zone luminance histogram bars
  const histBars = Array.from({ length: 32 }, (_, i) => {
    const center = Math.exp(-Math.pow((i - 14) / 7.5, 2));
    const secondary = 0.45 * Math.exp(-Math.pow((i - 23) / 4.2, 2));
    const ripple = Math.sin(frame / 18 + i * 0.42) * 0.06;
    return Math.max(0.08, Math.min(1, center * 0.85 + secondary + ripple));
  });

  // Delicate background optical highlight discs
  const bokehOrbs = [
    { x: "14%", y: "22%", size: 86, warmth: "rgba(254, 243, 199, 0.22)" },
    { x: "83%", y: "18%", size: 112, warmth: "rgba(186, 230, 253, 0.16)" },
    { x: "88%", y: "66%", size: 96, warmth: "rgba(254, 240, 138, 0.17)" },
    { x: "12%", y: "74%", size: 74, warmth: "rgba(147, 197, 253, 0.15)" },
  ];

  return (
    <AbsoluteFill style={{ opacity: env }}>
      <StudioBackdrop
        darkness={1}
        causticX={34}
        causticY={48}
        causticIntensity={0.14}
        gridOpacity={0.022}
      />

      <AbsoluteFill
        style={{
          flexDirection: "row",
          alignItems: "center",
          justifyContent: "space-between",
          padding: "0 108px",
        }}
      >
        {/* Left: Tight 85mm Optical Depth & Bokeh Cinema Viewport */}
        <div
          style={{
            width: 940,
            height: 740,
            borderRadius: 32,
            overflow: "hidden",
            position: "relative",
            border: "1px solid rgba(255,255,255,0.14)",
            boxShadow: "0 40px 100px rgba(0,0,0,0.82)",
          }}
        >
          {/* Blurred optical background layer */}
          <Img
            src={staticFile("assets/scene-lut.jpg")}
            style={{
              width: "100%",
              height: "100%",
              objectFit: "cover",
              objectPosition: "52% 24%",
              transform: "scale(1.16)",
              filter: `blur(${blurPx}px) brightness(${1 - bokehProgress * 0.08})`,
            }}
          />

          {/* Subtle circular out-of-focus highlight bokeh discs */}
          {bokehOrbs.map((orb, idx) => (
            <div
              key={idx}
              style={{
                position: "absolute",
                left: orb.x,
                top: orb.y,
                width: orb.size,
                height: orb.size,
                borderRadius: "50%",
                background: `radial-gradient(circle, ${orb.warmth} 0%, transparent 72%)`,
                opacity: bokehProgress * 0.85,
                filter: "blur(6px)",
              }}
            />
          ))}

          {/* Razor-sharp Foreground Subject isolated via soft vertical elliptical depth mask */}
          <Img
            src={staticFile("assets/scene-lut.jpg")}
            style={{
              position: "absolute",
              inset: 0,
              width: "100%",
              height: "100%",
              objectFit: "cover",
              objectPosition: "52% 24%",
              transform: "scale(1.16)",
              maskImage:
                "radial-gradient(ellipse 22% 54% at 62% 62%, black 52%, rgba(0,0,0,0.65) 74%, transparent 98%)",
              WebkitMaskImage:
                "radial-gradient(ellipse 22% 54% at 62% 62%, black 52%, rgba(0,0,0,0.65) 74%, transparent 98%)",
            }}
          />

          {/* DepthAnythingV2-Base 518^2 Ice-Blue Depth Scanline */}
          {scanOpacity > 0.01 && (
            <div
              style={{
                position: "absolute",
                left: 0,
                right: 0,
                top: `${scanY}%`,
                height: 3,
                opacity: scanOpacity,
                background: `linear-gradient(90deg, transparent 0%, ${COLORS.iceLight} 22%, #FFFFFF 50%, ${COLORS.iceLight} 78%, transparent 100%)`,
                boxShadow: "0 0 32px rgba(147,197,253,0.95), 0 -30px 60px rgba(125,211,252,0.22)",
              }}
            />
          )}

          {/* Top-Left Aperture Readout Capsule */}
          <div
            style={{
              position: "absolute",
              top: 24,
              left: 24,
              padding: "10px 18px",
              borderRadius: 999,
              backgroundColor: "rgba(10,15,24,0.72)",
              border: `1px solid ${COLORS.iceBorder}`,
              display: "flex",
              alignItems: "center",
              gap: 12,
            }}
          >
            <span
              style={{
                fontFamily: FONTS.mono,
                fontSize: 13,
                color: COLORS.darkTextSecondary,
                letterSpacing: "0.1em",
              }}
            >
              DEPTHANYTHING V2 · 518²
            </span>
            <span
              style={{
                fontFamily: FONTS.mono,
                fontSize: 18,
                fontWeight: 700,
                color: COLORS.iceLight,
              }}
            >
              f/{fStopVal.toFixed(1)}
            </span>
          </div>

          {/* Bottom-Left Optical Aperture Slider Visualization */}
          <div
            style={{
              position: "absolute",
              bottom: 24,
              left: 24,
              right: 24,
              padding: "14px 22px",
              borderRadius: 20,
              backgroundColor: "rgba(10,15,24,0.70)",
              border: "1px solid rgba(255,255,255,0.14)",
              display: "flex",
              alignItems: "center",
              gap: 20,
            }}
          >
            <span style={{ fontFamily: FONTS.mono, fontSize: 12, color: COLORS.darkTextMuted }}>
              f/5.6
            </span>
            <div
              style={{
                flex: 1,
                height: 4,
                borderRadius: 999,
                backgroundColor: "rgba(255,255,255,0.16)",
                position: "relative",
              }}
            >
              <div
                style={{
                  width: `${bokehProgress * 100}%`,
                  height: "100%",
                  borderRadius: 999,
                  background: `linear-gradient(90deg, rgba(147,197,253,0.45), ${COLORS.iceLight})`,
                }}
              />
              <div
                style={{
                  position: "absolute",
                  top: "50%",
                  left: `${bokehProgress * 100}%`,
                  transform: "translate(-50%, -50%)",
                  width: 14,
                  height: 14,
                  borderRadius: "50%",
                  backgroundColor: "#FFFFFF",
                  border: `2px solid ${COLORS.iceLight}`,
                  boxShadow: "0 0 12px rgba(186,230,253,0.9)",
                }}
              />
            </div>
            <span style={{ fontFamily: FONTS.mono, fontSize: 13, fontWeight: 700, color: COLORS.iceLight }}>
              f/1.4
            </span>
          </div>
        </div>

        {/* Right: Editorial Copy + AI Copilot Capsules + 32-Zone Live Histogram */}
        <div
          style={{
            width: 710,
            display: "flex",
            flexDirection: "column",
            gap: 26,
          }}
        >
          <div>
            <div style={{ display: "flex", alignItems: "center", gap: 12, marginBottom: 14 }}>
              <div style={{ width: 26, height: 2, backgroundColor: COLORS.iceLight }} />
              <span
                style={{
                  fontFamily: FONTS.mono,
                  fontSize: 13.5,
                  letterSpacing: "0.24em",
                  color: COLORS.iceLight,
                  fontWeight: 600,
                }}
              >
                05 · OPTICAL DEPTH & AI COPILOT
              </span>
            </div>

            <div
              style={{
                fontFamily: FONTS.sans,
                fontSize: 60,
                fontWeight: 700,
                lineHeight: 1.12,
                ...silverMetallicTextStyle,
              }}
            >
              518² 光学级景深虚化
              <br />与{" "}
              <span style={{ ...iceDarkroomTextStyle }}>AI 摄影副驾驶</span>
            </div>
          </div>

          <div
            style={{
              fontFamily: FONTS.sans,
              fontSize: 21,
              lineHeight: 1.65,
              color: COLORS.darkTextSecondary,
            }}
          >
            发丝级深度场实时估计带来自然渐进的 f/1.4 大光圈空气感；副驾驶实时监测高光溢出与画面平衡，给出克制、精准的机位建议。
          </div>

          {/* Floating AI Copilot Glass Capsules */}
          <div style={{ display: "flex", flexDirection: "column", gap: 14 }}>
            <div
              style={{
                opacity: tip1,
                transform: `translateX(${(1 - tip1) * 32}px)`,
                padding: "16px 22px",
                borderRadius: 20,
                backgroundColor: COLORS.darkSurface,
                border: `1px solid ${COLORS.iceBorder}`,
                display: "flex",
                alignItems: "center",
                justifyContent: "space-between",
              }}
            >
              <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
                <div
                  style={{
                    width: 8,
                    height: 8,
                    borderRadius: "50%",
                    backgroundColor: COLORS.iceLight,
                    boxShadow: "0 0 10px rgba(186,230,253,0.95)",
                  }}
                />
                <span style={{ fontFamily: FONTS.sans, fontSize: 17.5, fontWeight: 600, color: "#F8FAFC" }}>
                  AI 副驾驶：左移 4° 避开背景强光柱，主体更突出
                </span>
              </div>
              <span style={{ fontFamily: FONTS.mono, fontSize: 12, color: COLORS.iceLight }}>
                COPILOT
              </span>
            </div>

            <div
              style={{
                opacity: tip2,
                transform: `translateX(${(1 - tip2) * 32}px)`,
                padding: "16px 22px",
                borderRadius: 20,
                backgroundColor: COLORS.darkSurface,
                border: `1px solid ${COLORS.darkBorder}`,
                display: "flex",
                alignItems: "center",
                justifyContent: "space-between",
              }}
            >
              <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
                <div
                  style={{
                    width: 8,
                    height: 8,
                    borderRadius: "50%",
                    backgroundColor: COLORS.emerald,
                    boxShadow: "0 0 10px rgba(16,185,129,0.9)",
                  }}
                />
                <span style={{ fontFamily: FONTS.sans, fontSize: 17.5, fontWeight: 500, color: "#E2E8F0" }}>
                  深度场已锁定 · 眼部焦点锐度 99.1% · 零高光裁剪
                </span>
              </div>
              <span style={{ fontFamily: FONTS.mono, fontSize: 12, color: COLORS.emerald }}>
                LOCKED
              </span>
            </div>
          </div>

          {/* 32-Zone Live Luminance Histogram */}
          <div
            style={{
              padding: "20px 24px",
              borderRadius: 22,
              backgroundColor: COLORS.darkSurface,
              border: `1px solid ${COLORS.darkBorder}`,
            }}
          >
            <div
              style={{
                display: "flex",
                justifyContent: "space-between",
                marginBottom: 14,
                fontFamily: FONTS.mono,
                fontSize: 12,
                letterSpacing: "0.14em",
                color: COLORS.darkTextMuted,
              }}
            >
              <span>32-ZONE LIVE LUMINANCE HISTOGRAM</span>
              <span style={{ color: COLORS.iceLight }}>EV -0.3 · DR 13.8 STOPS</span>
            </div>
            <div
              style={{
                height: 78,
                display: "flex",
                alignItems: "flex-end",
                gap: 5,
              }}
            >
              {histBars.map((h, i) => (
                <div
                  key={i}
                  style={{
                    flex: 1,
                    height: `${Math.round(h * 100)}%`,
                    borderRadius: "3px 3px 0 0",
                    background:
                      i > 24
                        ? `linear-gradient(180deg, ${COLORS.iceLight}, rgba(147,197,253,0.3))`
                        : "linear-gradient(180deg, rgba(248,250,252,0.82), rgba(148,163,184,0.22))",
                  }}
                />
              ))}
            </div>
          </div>
        </div>
      </AbsoluteFill>
    </AbsoluteFill>
  );
};
