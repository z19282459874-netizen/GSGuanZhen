import React from "react";
import { AbsoluteFill, Img, interpolate, staticFile, useCurrentFrame } from "remotion";
import {
  ACTS,
  COLORS,
  EASE_APPLE,
  EASE_IN_OUT,
  FONTS,
  cyanGradientTextStyle,
  metallicTextStyle,
  sceneEnvelope,
} from "../design";
import { StudioBackdrop } from "../components/StudioBackdrop";

export const Act4MetalLUT65: React.FC = () => {
  const frame = useCurrentFrame();
  const dur = ACTS.act4.duration; // 480 frames (8.0s)
  const envelope = sceneEnvelope(frame, dur, 22, 26);

  // Cinema frame rises & slowly pushes in
  const frameScale = interpolate(frame, [0, dur], [0.96, 1.03], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  // Comparison glass curtain glides smoothly: right -> left -> dramatic split
  const wipePct =
    frame < 240
      ? interpolate(frame, [45, 225], [86, 14], {
          extrapolateLeft: "clamp",
          extrapolateRight: "clamp",
          easing: EASE_IN_OUT,
        })
      : interpolate(frame, [265, 395], [14, 46], {
          extrapolateLeft: "clamp",
          extrapolateRight: "clamp",
          easing: EASE_APPLE,
        });

  const headerOpacity = interpolate(frame, [8, 45], [0, 1], { extrapolateRight: "clamp" });

  return (
    <AbsoluteFill style={{ opacity: envelope, fontFamily: FONTS.sans }}>
      <StudioBackdrop
        accentX="55%"
        accentY="52%"
        accentColor="rgba(251, 191, 36, 0.14)"
        secondaryColor="rgba(56, 189, 248, 0.12)"
      />

      <AbsoluteFill
        style={{
          padding: "56px 100px",
          display: "flex",
          flexDirection: "column",
          justifyContent: "space-between",
          alignItems: "center",
        }}
      >
        {/* Top Minimal Header */}
        <div
          style={{
            opacity: headerOpacity,
            width: "100%",
            display: "flex",
            justifyContent: "space-between",
            alignItems: "flex-end",
          }}
        >
          <div>
            <div
              style={{
                fontFamily: FONTS.mono,
                fontSize: 14,
                letterSpacing: "0.28em",
                color: COLORS.cyanBright,
                marginBottom: 10,
              }}
            >
              03 · HARDWARE 65³ METAL 3D LUT · 16-BIT DISPLAY P3
            </div>
            <div
              style={{
                fontSize: 54,
                fontWeight: 700,
                letterSpacing: "-0.03em",
                ...metallicTextStyle,
              }}
            >
              影院级广色域，
              <span style={cyanGradientTextStyle}>实时所见即所得。</span>
            </div>
          </div>

          <div
            style={{
              fontFamily: FONTS.mono,
              fontSize: 15,
              color: COLORS.textSecondary,
              textAlign: "right",
              lineHeight: 1.6,
            }}
          >
            ZERO-COPY METAL GPU SHADER
            <br />
            <span style={{ color: "#F8FAFC" }}>8× COLOR PRECISION · ZERO SKY BANDING</span>
          </div>
        </div>

        {/* Center Cinema Display Frame with Luminous Glass Comparison Curtain */}
        <div
          style={{
            position: "relative",
            width: 1720,
            height: 680,
            borderRadius: 30,
            overflow: "hidden",
            border: "1.5px solid rgba(255, 255, 255, 0.18)",
            boxShadow:
              "0 40px 100px rgba(0, 0, 0, 0.88), 0 0 60px rgba(56, 189, 248, 0.10)",
          }}
        >
          {/* Layer A (Right / Full): Graded 65³ Hardware Display P3 Metal LUT */}
          <Img
            src={staticFile("assets/scene-lut.jpg")}
            style={{
              position: "absolute",
              inset: 0,
              width: "100%",
              height: "100%",
              objectFit: "cover",
              transform: `scale(${frameScale})`,
              filter: "contrast(1.09) saturate(1.24) brightness(1.02)",
            }}
          />

          {/* Layer B (Left clipped): Flat Neutral Standard Camera / Log */}
          <div
            style={{
              position: "absolute",
              inset: 0,
              clipPath: `inset(0 ${100 - wipePct}% 0 0)`,
            }}
          >
            <Img
              src={staticFile("assets/scene-lut.jpg")}
              style={{
                width: "100%",
                height: "100%",
                objectFit: "cover",
                transform: `scale(${frameScale})`,
                filter: "saturate(0.38) contrast(0.84) brightness(0.92) hue-rotate(-6deg)",
              }}
            />
          </div>

          {/* Luminous Liquid Glass Divider Line */}
          <div
            style={{
              position: "absolute",
              top: 0,
              bottom: 0,
              left: `${wipePct}%`,
              width: 3,
              transform: "translateX(-50%)",
              background:
                "linear-gradient(180deg, rgba(255,255,255,0.2) 0%, #FFFFFF 22%, #7DD3FC 50%, #FFFFFF 78%, rgba(255,255,255,0.2) 100%)",
              boxShadow: "0 0 28px 6px rgba(56, 189, 248, 0.72)",
            }}
          >
            {/* Center Handle Pill */}
            <div
              style={{
                position: "absolute",
                top: "50%",
                left: "50%",
                transform: "translate(-50%, -50%)",
                width: 44,
                height: 44,
                borderRadius: "50%",
                background: "rgba(10, 18, 30, 0.78)",
                border: "1.5px solid rgba(255, 255, 255, 0.85)",
                backdropFilter: "blur(12px)",
                display: "flex",
                alignItems: "center",
                justifyContent: "center",
                color: "#FFFFFF",
                fontFamily: FONTS.mono,
                fontSize: 16,
                boxShadow: "0 0 24px rgba(56, 189, 248, 0.55)",
              }}
            >
              ↔
            </div>
          </div>

          {/* Left Label Badge */}
          <div
            style={{
              position: "absolute",
              top: 26,
              left: 28,
              padding: "9px 18px",
              borderRadius: 999,
              background: "rgba(10, 12, 16, 0.68)",
              border: "1px solid rgba(255,255,255,0.18)",
              backdropFilter: "blur(12px)",
              fontFamily: FONTS.mono,
              fontSize: 13.5,
              letterSpacing: "0.14em",
              color: "#CBD5E1",
            }}
          >
            STANDARD LINEAR RAW
          </div>

          {/* Right Label Badge */}
          <div
            style={{
              position: "absolute",
              top: 26,
              right: 28,
              padding: "9px 20px",
              borderRadius: 999,
              background: "rgba(8, 26, 44, 0.76)",
              border: "1px solid rgba(56, 189, 248, 0.55)",
              backdropFilter: "blur(14px)",
              fontFamily: FONTS.mono,
              fontSize: 13.5,
              letterSpacing: "0.14em",
              color: "#E0F2FE",
              boxShadow: "0 0 24px rgba(56, 189, 248, 0.3)",
            }}
          >
            ✦ 65³ METAL LUT · 3072px SILVER GRAIN · SKIN PROTECT
          </div>
        </div>

        {/* Bottom 3 Precision Optical Specs */}
        <div
          style={{
            width: "100%",
            display: "flex",
            justifyContent: "space-between",
            gap: 24,
          }}
        >
          {[
            { num: "65³", sub: "274,625 色阶硬件查找节点 · 彻底消除天空渐变断层" },
            { num: "48 套", sub: "16-bit Display P3 电影与银盐胶片实时配色方案" },
            { num: "3072²", sub: "物理银盐颗粒母板 + 人像自然肤色保护管线" },
          ].map((s, i) => (
            <div
              key={s.num}
              style={{
                flex: 1,
                opacity: interpolate(frame, [70 + i * 20, 110 + i * 20], [0, 1], {
                  extrapolateLeft: "clamp",
                  extrapolateRight: "clamp",
                }),
                display: "flex",
                alignItems: "center",
                gap: 18,
                padding: "16px 24px",
                borderRadius: 18,
                background: "rgba(15, 22, 34, 0.65)",
                border: "1px solid rgba(255,255,255,0.10)",
              }}
            >
              <div
                style={{
                  fontFamily: FONTS.sans,
                  fontSize: 32,
                  fontWeight: 700,
                  color: COLORS.cyanBright,
                  whiteSpace: "nowrap",
                }}
              >
                {s.num}
              </div>
              <div style={{ fontSize: 15, color: "#CBD5E1", lineHeight: 1.4 }}>{s.sub}</div>
            </div>
          ))}
        </div>
      </AbsoluteFill>
    </AbsoluteFill>
  );
};
