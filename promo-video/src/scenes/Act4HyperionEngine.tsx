import React from "react";
import { AbsoluteFill, interpolate, spring, useCurrentFrame, useVideoConfig } from "remotion";
import { StudioBackdrop, transitionDarkness } from "../components/StudioBackdrop";
import {
  ACTS,
  COLORS,
  EASE_APPLE,
  FONTS,
  graphiteMetallicTextStyle,
  iceSubtleTextStyle,
  sceneEnvelope,
} from "../design";

/**
 * Act 4 (28.0s - 37.5s | 570 frames) — Silver Ceramic Gallery -> Smooth Eclipse into Optical Darkroom
 * Hyperion 12-Model 3-Track Core & Thermal Governor (Apple Silicon Ceramic Architecture).
 */
export const Act4HyperionEngine: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const dur = ACTS.act4.duration;

  // Smoothly darken the gallery into the Optical Darkroom over final 85 frames
  const darkness = transitionDarkness(frame, dur - 90, dur - 8, 0, 1);
  // Keep fadeIn normal, fadeOut content slightly before eclipse completes so backdrop stays seamless
  const contentOpacity = sceneEnvelope(frame, dur - 18, 26, 42);

  // Active compute tier cycles cleanly to show adaptive thermal governor
  const activeTier = frame < 200 ? 0 : frame < 345 ? 1 : 2;
  const tempVal =
    activeTier === 0
      ? interpolate(frame, [40, 190], [34.2, 37.1], { extrapolateLeft: "clamp", extrapolateRight: "clamp" })
      : activeTier === 1
      ? interpolate(frame, [200, 335], [37.1, 35.8], { extrapolateLeft: "clamp", extrapolateRight: "clamp" })
      : interpolate(frame, [345, 455], [35.8, 33.9], { extrapolateLeft: "clamp", extrapolateRight: "clamp" });

  const tiers = [
    {
      name: "ULTRA 旗舰全开",
      en: "12 COREML MODELS · ANE PEAK",
      desc: "DINOv2 + DepthAnythingV2-Base 518² + 全维度实时美学推理，极致精准",
      budget: "6.4 ms / frame",
    },
    {
      name: "PRO 动态均衡",
      en: "ADAPTIVE NEURAL SCHEDULER",
      desc: "智能分帧调度 8 大核心模型，画质、顺滑度与续航达成黄金平衡",
      budget: "4.1 ms / frame",
    },
    {
      name: "COOL LITE 冷静长拍",
      en: "THERMAL GUARDIAN · ZERO THROTTLE",
      desc: "烈日连续扫街自动切换轻量管线，告别机身发热降频与掉帧",
      budget: "2.2 ms / frame",
    },
  ];

  const models = [
    "DINOv2-ViT",
    "DepthAnythingV2",
    "YOLOv8-Nano",
    "AestheticNet-5D",
    "Horizon-IMU",
    "SkinGuard-P3",
    "Pose-Keypoint",
    "Salience-Map",
    "Sky-Segment",
    "LowLight-NR",
    "Scene-Classifier",
    "Optical-Flow",
  ];

  const headerOpacity = interpolate(frame, [10, 58], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_APPLE,
  });

  return (
    <AbsoluteFill>
      <StudioBackdrop
        darkness={darkness}
        causticX={50}
        causticY={46}
        causticIntensity={0.13}
        gridOpacity={0.026}
      />

      <AbsoluteFill
        style={{
          opacity: contentOpacity,
          padding: "76px 124px",
          justifyContent: "space-between",
        }}
      >
        {/* Top Header */}
        <div
          style={{
            display: "flex",
            justifyContent: "space-between",
            alignItems: "flex-end",
            opacity: headerOpacity,
          }}
        >
          <div>
            <div style={{ display: "flex", alignItems: "center", gap: 12, marginBottom: 14 }}>
              <div style={{ width: 28, height: 2, backgroundColor: COLORS.iceCore }} />
              <span
                style={{
                  fontFamily: FONTS.mono,
                  fontSize: 14,
                  letterSpacing: "0.24em",
                  color: COLORS.iceInk,
                  fontWeight: 600,
                }}
              >
                03 · HYPERION NEURAL ARCHITECTURE
              </span>
            </div>
            <div
              style={{
                fontFamily: FONTS.sans,
                fontSize: 64,
                fontWeight: 700,
                lineHeight: 1.1,
                ...graphiteMetallicTextStyle,
              }}
            >
              12 模型三轨算力核心 ·{" "}
              <span style={{ ...iceSubtleTextStyle }}>温控自如</span>
            </div>
          </div>

          {/* Live Thermal & Privacy Ceramic Capsule */}
          <div
            style={{
              padding: "16px 26px",
              borderRadius: 22,
              backgroundColor: COLORS.gallerySurfaceStrong,
              border: `1px solid ${COLORS.galleryBorder}`,
              boxShadow: "0 16px 38px rgba(15,23,42,0.07)",
              display: "flex",
              alignItems: "center",
              gap: 24,
            }}
          >
            <div>
              <div style={{ fontFamily: FONTS.mono, fontSize: 11, color: COLORS.inkMuted, letterSpacing: "0.14em" }}>
                THERMAL GOVERNOR
              </div>
              <div style={{ fontFamily: FONTS.mono, fontSize: 28, fontWeight: 700, color: COLORS.inkPrimary }}>
                {tempVal.toFixed(1)}°C
              </div>
            </div>
            <div style={{ width: 1, height: 38, backgroundColor: COLORS.galleryBorder }} />
            <div>
              <div style={{ fontFamily: FONTS.mono, fontSize: 11, color: COLORS.inkMuted, letterSpacing: "0.14em" }}>
                PRIVACY
              </div>
              <div style={{ fontFamily: FONTS.sans, fontSize: 18, fontWeight: 600, color: COLORS.iceInk }}>
                100% 端侧离线
              </div>
            </div>
          </div>
        </div>

        {/* Middle: 3 Ceramic Architectural Compute Tracks */}
        <div
          style={{
            display: "grid",
            gridTemplateColumns: "repeat(3, 1fr)",
            gap: 26,
          }}
        >
          {tiers.map((tier, idx) => {
            const appear = spring({
              frame: Math.max(0, frame - 35 - idx * 22),
              fps,
              config: { damping: 18, stiffness: 105 },
            });
            const isActive = activeTier === idx;
            return (
              <div
                key={tier.name}
                style={{
                  opacity: appear,
                  transform: `translateY(${(1 - appear) * 26}px) scale(${isActive ? 1.02 : 0.99})`,
                  padding: "30px 30px",
                  borderRadius: 30,
                  backgroundColor: isActive ? "#FFFFFF" : COLORS.gallerySurface,
                  border: isActive
                    ? `1.5px solid ${COLORS.iceCore}`
                    : `1px solid ${COLORS.galleryBorder}`,
                  boxShadow: isActive
                    ? "0 26px 64px rgba(15,23,42,0.10), 0 0 0 4px rgba(147,197,253,0.18)"
                    : "0 14px 36px rgba(15,23,42,0.05)",
                  display: "flex",
                  flexDirection: "column",
                  justifyContent: "space-between",
                  height: 274,
                  boxSizing: "border-box",
                }}
              >
                <div>
                  <div
                    style={{
                      display: "flex",
                      justifyContent: "space-between",
                      alignItems: "center",
                      marginBottom: 14,
                    }}
                  >
                    <span
                      style={{
                        fontFamily: FONTS.mono,
                        fontSize: 12,
                        letterSpacing: "0.14em",
                        color: isActive ? COLORS.iceInk : COLORS.inkMuted,
                        fontWeight: 600,
                      }}
                    >
                      {tier.en}
                    </span>
                    <div
                      style={{
                        width: 10,
                        height: 10,
                        borderRadius: "50%",
                        backgroundColor: isActive ? COLORS.iceGlow : "#CBD5E1",
                        boxShadow: isActive ? "0 0 12px rgba(125,211,252,0.95)" : "none",
                      }}
                    />
                  </div>

                  <div
                    style={{
                      fontFamily: FONTS.sans,
                      fontSize: 32,
                      fontWeight: 700,
                      color: COLORS.inkPrimary,
                      marginBottom: 12,
                    }}
                  >
                    {tier.name}
                  </div>
                  <div
                    style={{
                      fontFamily: FONTS.sans,
                      fontSize: 17.5,
                      lineHeight: 1.6,
                      color: COLORS.inkSecondary,
                    }}
                  >
                    {tier.desc}
                  </div>
                </div>

                <div
                  style={{
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "space-between",
                    paddingTop: 16,
                    borderTop: `1px solid ${COLORS.galleryBorder}`,
                  }}
                >
                  <span style={{ fontFamily: FONTS.mono, fontSize: 13, color: COLORS.inkMuted }}>
                    LATENCY BUDGET
                  </span>
                  <span
                    style={{
                      fontFamily: FONTS.mono,
                      fontSize: 16,
                      fontWeight: 700,
                      color: isActive ? COLORS.iceInk : COLORS.inkPrimary,
                    }}
                  >
                    {tier.budget}
                  </span>
                </div>
              </div>
            );
          })}
        </div>

        {/* Bottom: 12 CoreML Silicon Nodes Matrix with delicate Ice-Blue Pulse */}
        <div
          style={{
            padding: "24px 28px",
            borderRadius: 26,
            backgroundColor: COLORS.gallerySurfaceStrong,
            border: `1px solid ${COLORS.galleryBorder}`,
            boxShadow: "0 18px 46px rgba(15,23,42,0.06)",
          }}
        >
          <div
            style={{
              display: "flex",
              justifyContent: "space-between",
              alignItems: "center",
              marginBottom: 16,
            }}
          >
            <span
              style={{
                fontFamily: FONTS.mono,
                fontSize: 12.5,
                letterSpacing: "0.2em",
                color: COLORS.inkMuted,
                fontWeight: 600,
              }}
            >
              12 ON-DEVICE COREML NEURAL MODULES · APPLE NEURAL ENGINE
            </span>
            <span
              style={{
                fontFamily: FONTS.mono,
                fontSize: 12.5,
                color: COLORS.iceInk,
                fontWeight: 600,
              }}
            >
              848 MB SELF-CONTAINED PACKAGE
            </span>
          </div>
          <div
            style={{
              display: "grid",
              gridTemplateColumns: "repeat(6, 1fr)",
              gap: 12,
            }}
          >
            {models.map((m, idx) => {
              const pulse = Math.sin(frame / 14 - idx * 0.55) > 0.45;
              return (
                <div
                  key={m}
                  style={{
                    padding: "12px 14px",
                    borderRadius: 14,
                    backgroundColor: pulse ? "rgba(186,230,253,0.22)" : "#F8FAFC",
                    border: pulse
                      ? `1px solid ${COLORS.iceCore}`
                      : `1px solid ${COLORS.galleryBorder}`,
                    display: "flex",
                    alignItems: "center",
                    gap: 8,
                  }}
                >
                  <div
                    style={{
                      width: 6,
                      height: 6,
                      borderRadius: "50%",
                      backgroundColor: pulse ? COLORS.iceInk : "#94A3B8",
                    }}
                  />
                  <span
                    style={{
                      fontFamily: FONTS.mono,
                      fontSize: 13,
                      fontWeight: 600,
                      color: COLORS.inkPrimary,
                    }}
                  >
                    {m}
                  </span>
                </div>
              );
            })}
          </div>
        </div>
      </AbsoluteFill>
    </AbsoluteFill>
  );
};
