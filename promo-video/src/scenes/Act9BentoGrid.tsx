import React from "react";
import { AbsoluteFill, interpolate, spring, useCurrentFrame, useVideoConfig } from "remotion";
import { StudioBackdrop } from "../components/StudioBackdrop";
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
 * Act 9 (76.0s - 84.0s | 480 frames) — Pure Silver Ceramic Gallery
 * Apple Keynote 6-Tile Pearl-Ceramic & Liquid-Glass Bento Grid synced to haptic ticks.
 */
export const Act9BentoGrid: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const dur = ACTS.act9.duration;
  const env = sceneEnvelope(frame, dur, 24, 28);

  const headerOpacity = interpolate(frame, [8, 52], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_APPLE,
  });

  // 6 tiles staggered at 14-frame intervals starting at frame 72 (77.2s global) to sync with audio ticks
  const tiles = [
    {
      metric: "848 MB",
      title: "端侧独立旗舰包",
      sub: "100% 离线推理 · 零云端上传 · 隐私绝对自主",
      tag: "OFFLINE CORE",
      highlight: true,
    },
    {
      metric: "12 模型",
      title: "Hyperion 三轨架构",
      sub: "ULTRA / PRO / COOL LITE 动态温控与算力调度",
      tag: "COREML · ANE",
      highlight: false,
    },
    {
      metric: "120 Hz",
      title: "液态玻璃取景器",
      sub: "ProMotion 高刷渲染 · 0.8ms 触觉构图对齐",
      tag: "PROMOTION HUD",
      highlight: false,
    },
    {
      metric: "65³ LUT",
      title: "48 套 16-bit 调色",
      sub: "Metal P3 硬件管线 · 3072px 有机银盐颗粒 · 肤色保护",
      tag: "METAL SHADER",
      highlight: false,
    },
    {
      metric: "五大模式",
      title: "全场景专业套件",
      sub: "人文街拍 · 光学人像 · 大师风光 · XPan 宽银幕 · 暗夜建筑",
      tag: "PRO SUITES",
      highlight: false,
    },
    {
      metric: "0.1°",
      title: "原生横屏水平仪",
      sub: "零黑屏 90° 丝滑旋转 · CoreMotion 三轴精密校准",
      tag: "NATIVE LANDSCAPE",
      highlight: true,
    },
  ];

  return (
    <AbsoluteFill style={{ opacity: env }}>
      <StudioBackdrop
        darkness={0}
        causticX={50}
        causticY={50}
        causticIntensity={0.13}
        gridOpacity={0.025}
      />

      <AbsoluteFill
        style={{
          padding: "70px 116px",
          justifyContent: "space-between",
        }}
      >
        {/* Header */}
        <div
          style={{
            display: "flex",
            justifyContent: "space-between",
            alignItems: "flex-end",
            opacity: headerOpacity,
          }}
        >
          <div>
            <div style={{ display: "flex", alignItems: "center", gap: 12, marginBottom: 12 }}>
              <div style={{ width: 26, height: 2, backgroundColor: COLORS.iceCore }} />
              <span
                style={{
                  fontFamily: FONTS.mono,
                  fontSize: 13.5,
                  letterSpacing: "0.24em",
                  color: COLORS.iceInk,
                  fontWeight: 600,
                }}
              >
                GS FRAME v8.0 · ARCHITECTURE AT A GLANCE
              </span>
            </div>
            <div
              style={{
                fontFamily: FONTS.sans,
                fontSize: 60,
                fontWeight: 700,
                lineHeight: 1.08,
                ...graphiteMetallicTextStyle,
              }}
            >
              每一处参数，皆为{" "}
              <span style={{ ...iceSubtleTextStyle }}>巅峰成片</span> 而生
            </div>
          </div>

          <div
            style={{
              padding: "10px 20px",
              borderRadius: 999,
              backgroundColor: COLORS.gallerySurfaceStrong,
              border: `1px solid ${COLORS.galleryBorder}`,
              fontFamily: FONTS.mono,
              fontSize: 13,
              color: COLORS.inkSecondary,
              letterSpacing: "0.12em",
            }}
          >
            iOS 16.0+ · SWIFT 5.9 · METAL 3
          </div>
        </div>

        {/* 3x2 Pearl-Ceramic & Frosted Glass Apple Keynote Bento Grid */}
        <div
          style={{
            display: "grid",
            gridTemplateColumns: "repeat(3, 1fr)",
            gridTemplateRows: "repeat(2, 1fr)",
            gap: 24,
            height: 750,
          }}
        >
          {tiles.map((t, idx) => {
            const pop = spring({
              frame: Math.max(0, frame - (72 + idx * 14)),
              fps,
              config: { damping: 17, stiffness: 125, mass: 0.9 },
            });
            return (
              <div
                key={t.title}
                style={{
                  opacity: pop,
                  transform: `translateY(${(1 - pop) * 32}px) scale(${0.95 + pop * 0.05})`,
                  borderRadius: 34,
                  padding: "36px 36px",
                  backgroundColor: COLORS.gallerySurfaceStrong,
                  border: t.highlight
                    ? `1.5px solid ${COLORS.iceBorder}`
                    : `1px solid ${COLORS.galleryBorder}`,
                  boxShadow:
                    "0 24px 60px rgba(15,23,42,0.07), inset 0 1px 2px rgba(255,255,255,0.98)",
                  display: "flex",
                  flexDirection: "column",
                  justifyContent: "space-between",
                  position: "relative",
                  overflow: "hidden",
                }}
              >
                {/* Delicate ice-blue specular edge refraction on accent tiles only */}
                {t.highlight && (
                  <div
                    style={{
                      position: "absolute",
                      top: -40,
                      right: -40,
                      width: 170,
                      height: 170,
                      borderRadius: "50%",
                      background:
                        "radial-gradient(circle, rgba(186,230,253,0.42) 0%, transparent 72%)",
                      pointerEvents: "none",
                    }}
                  />
                )}

                <div
                  style={{
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "space-between",
                  }}
                >
                  <span
                    style={{
                      fontFamily: FONTS.mono,
                      fontSize: 12.5,
                      letterSpacing: "0.18em",
                      color: COLORS.inkMuted,
                      fontWeight: 600,
                    }}
                  >
                    {t.tag}
                  </span>
                  <div
                    style={{
                      width: 8,
                      height: 8,
                      borderRadius: "50%",
                      backgroundColor: t.highlight ? COLORS.iceGlow : "#CBD5E1",
                      boxShadow: t.highlight ? "0 0 12px rgba(125,211,252,0.9)" : "none",
                    }}
                  />
                </div>

                <div
                  style={{
                    fontFamily: FONTS.sans,
                    fontSize: 68,
                    fontWeight: 700,
                    letterSpacing: "-0.02em",
                    lineHeight: 1.05,
                    ...(t.highlight ? iceSubtleTextStyle : graphiteMetallicTextStyle),
                  }}
                >
                  {t.metric}
                </div>

                <div>
                  <div
                    style={{
                      fontFamily: FONTS.sans,
                      fontSize: 25,
                      fontWeight: 700,
                      color: COLORS.inkPrimary,
                      marginBottom: 8,
                    }}
                  >
                    {t.title}
                  </div>
                  <div
                    style={{
                      fontFamily: FONTS.sans,
                      fontSize: 16.5,
                      lineHeight: 1.55,
                      color: COLORS.inkSecondary,
                    }}
                  >
                    {t.sub}
                  </div>
                </div>
              </div>
            );
          })}
        </div>
      </AbsoluteFill>
    </AbsoluteFill>
  );
};
