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

export const Act5BokehCopilot: React.FC = () => {
  const frame = useCurrentFrame();
  const dur = ACTS.act5.duration; // 450 frames (7.5s)
  const envelope = sceneEnvelope(frame, dur, 22, 26);

  // Depth scanline sweeps top-to-bottom from frame 24 to 170
  const scanPct = interpolate(frame, [24, 175], [-6, 108], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_IN_OUT,
  });
  const scanVisible = frame >= 24 && frame <= 185;

  // Optical aperture opens smoothly from f/5.6 -> f/1.4
  const bokehProgress = interpolate(frame, [55, 220], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_APPLE,
  });
  const bgBlurPx = bokehProgress * 15;
  const fStop = (5.6 - bokehProgress * 4.2).toFixed(1);

  // Copilot active pill tap highlight synced to frame 228 (~32.8s audio tap!)
  const copilotActive = frame >= 225;

  // 32-zone dynamic luminance histogram bars
  const histBars = Array.from({ length: 32 }, (_, i) => {
    const x = i / 31;
    const bell1 = Math.exp(-Math.pow((x - 0.28) / 0.16, 2)) * 0.78;
    const bell2 = Math.exp(-Math.pow((x - 0.66) / 0.20, 2)) * 0.92;
    const wave = 0.06 * Math.sin(frame * 0.08 + i * 0.55);
    return Math.max(0.08, Math.min(1.0, bell1 + bell2 + wave));
  });

  // Soft natural optical specular bokeh orbs blooming softly in distant arches
  const bokehOrbs = [
    { x: "16%", y: "30%", r: 58, c: "rgba(251, 191, 36, 0.24)" },
    { x: "27%", y: "44%", r: 76, c: "rgba(253, 224, 71, 0.18)" },
    { x: "11%", y: "60%", r: 46, c: "rgba(56, 189, 248, 0.16)" },
    { x: "86%", y: "26%", r: 62, c: "rgba(251, 191, 36, 0.20)" },
    { x: "38%", y: "20%", r: 44, c: "rgba(254, 240, 138, 0.22)" },
  ];

  return (
    <AbsoluteFill style={{ opacity: envelope, fontFamily: FONTS.sans }}>
      <StudioBackdrop
        accentX="34%"
        accentY="50%"
        accentColor="rgba(56, 189, 248, 0.18)"
        secondaryColor="rgba(251, 191, 36, 0.08)"
      />

      <AbsoluteFill
        style={{
          flexDirection: "row",
          alignItems: "center",
          justifyContent: "space-between",
          padding: "0 100px",
          gap: 64,
        }}
      >
        {/* Left: DepthAnythingV2-Base 518² Progressive Optical Bokeh Viewport */}
        <div
          style={{
            position: "relative",
            width: 960,
            height: 760,
            borderRadius: 32,
            overflow: "hidden",
            border: "1.5px solid rgba(255,255,255,0.16)",
            boxShadow: "0 40px 90px rgba(0,0,0,0.85), 0 0 50px rgba(56,189,248,0.10)",
          }}
        >
          {/* Blurred Background Layer (Optical f/1.4 Depth Falloff) */}
          <Img
            src={staticFile("assets/scene-lut.jpg")}
            style={{
              position: "absolute",
              inset: 0,
              width: "100%",
              height: "100%",
              objectFit: "cover",
              objectPosition: "72% 48%",
              transform: "scale(1.26)",
              filter: `blur(${bgBlurPx}px) contrast(1.06) saturate(1.18)`,
            }}
          />

          {/* Circular Specular Highlight Bokeh Orbs */}
          {bokehOrbs.map((orb, idx) => (
            <div
              key={idx}
              style={{
                position: "absolute",
                left: orb.x,
                top: orb.y,
                width: orb.r * 2,
                height: orb.r * 2,
                borderRadius: "50%",
                transform: `translate(-50%, -50%) scale(${0.65 + bokehProgress * 0.45})`,
                opacity: bokehProgress * 0.48,
                background: `radial-gradient(circle, ${orb.c} 0%, ${orb.c} 58%, transparent 100%)`,
                border: "1px solid rgba(255,255,255,0.09)",
                filter: "blur(6px)",
                mixBlendMode: "screen",
              }}
            />
          ))}

          {/* Sharp Masked Subject Layer (Woman at ~62% X, 68% Y in cropped frame) */}
          <div
            style={{
              position: "absolute",
              inset: 0,
              maskImage:
                "radial-gradient(ellipse 18% 49% at 62% 68%, black 54%, rgba(0,0,0,0.88) 72%, transparent 96%)",
              WebkitMaskImage:
                "radial-gradient(ellipse 18% 49% at 62% 68%, black 54%, rgba(0,0,0,0.88) 72%, transparent 96%)",
            }}
          >
            <Img
              src={staticFile("assets/scene-lut.jpg")}
              style={{
                width: "100%",
                height: "100%",
                objectFit: "cover",
                objectPosition: "72% 48%",
                transform: "scale(1.26)",
                filter: "contrast(1.08) saturate(1.18)",
              }}
            />
          </div>

          {/* DepthAnythingV2 518² Depth Map Scanline */}
          {scanVisible && (
            <div
              style={{
                position: "absolute",
                left: 0,
                right: 0,
                top: `${scanPct}%`,
                height: 3,
                background:
                  "linear-gradient(90deg, transparent 0%, #38BDF8 25%, #E0F2FE 50%, #38BDF8 75%, transparent 100%)",
                boxShadow: "0 0 28px 10px rgba(56, 189, 248, 0.55)",
              }}
            />
          )}

          {/* Top Left Depth Engine Pill */}
          <div
            style={{
              position: "absolute",
              top: 24,
              left: 24,
              padding: "9px 16px",
              borderRadius: 999,
              background: "rgba(8, 16, 28, 0.72)",
              border: "1px solid rgba(56, 189, 248, 0.45)",
              backdropFilter: "blur(14px)",
              fontFamily: FONTS.mono,
              fontSize: 12.5,
              color: COLORS.cyanBright,
              letterSpacing: "0.1em",
            }}
          >
            DEPTHANYTHING V2-BASE · 518² ViT-14
          </div>

          {/* Bottom Floating Aperture Slider Pill */}
          <div
            style={{
              position: "absolute",
              bottom: 26,
              left: "50%",
              transform: "translateX(-50%)",
              padding: "12px 26px",
              borderRadius: 999,
              background: "rgba(8, 14, 24, 0.78)",
              border: "1px solid rgba(255,255,255,0.18)",
              backdropFilter: "blur(18px)",
              display: "flex",
              alignItems: "center",
              gap: 20,
            }}
          >
            <span style={{ fontFamily: FONTS.mono, fontSize: 13, color: COLORS.textSecondary }}>
              OPTICAL APERTURE
            </span>
            <span
              style={{
                fontFamily: FONTS.mono,
                fontSize: 24,
                fontWeight: 700,
                color: COLORS.cyanBright,
              }}
            >
              f/{fStop}
            </span>
            <span style={{ fontSize: 13, color: COLORS.emerald }}>18s 用完自动释放内存</span>
          </div>
        </div>

        {/* Right: AI Copilot & Optical Telemetry */}
        <div style={{ flex: 1, display: "flex", flexDirection: "column", gap: 24 }}>
          <div
            style={{
              fontFamily: FONTS.mono,
              fontSize: 14,
              letterSpacing: "0.26em",
              color: COLORS.cyanBright,
            }}
          >
            04 · OPTICAL BOKEH & AI COPILOT
          </div>

          <div
            style={{
              fontSize: 60,
              fontWeight: 700,
              lineHeight: 1.14,
              letterSpacing: "-0.03em",
              ...metallicTextStyle,
            }}
          >
            真镜头级虚化，
            <br />
            <span style={cyanGradientTextStyle}>AI 副驾实时护航。</span>
          </div>

          <div style={{ fontSize: 21, lineHeight: 1.65, color: COLORS.textSecondary }}>
            <strong style={{ color: "#F8FAFC" }}>DepthAnythingV2-Base 518²</strong> 勾勒发丝级渐进景深与圆形高光光斑；
            上下文感知 <strong style={{ color: "#F8FAFC" }}>AI 摄影副驾</strong> 实时分析 32 分区直方图与抖动率，给出克制的一键决策建议。
          </div>

          {/* Live AI Copilot Liquid Glass Decision Capsules */}
          <div
            style={{
              padding: "22px 24px",
              borderRadius: 24,
              background: "rgba(12, 20, 34, 0.72)",
              border: "1px solid rgba(255,255,255,0.12)",
              display: "flex",
              flexDirection: "column",
              gap: 16,
            }}
          >
            <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
              <span
                style={{
                  fontFamily: FONTS.mono,
                  fontSize: 12.5,
                  letterSpacing: "0.18em",
                  color: COLORS.cyanBright,
                }}
              >
                AI COPILOT · ONE-TAP DECISIONS
              </span>
              <span style={{ fontFamily: FONTS.mono, fontSize: 12, color: COLORS.emerald }}>
                AUTO-PILOT HIGHLIGHT GUARD
              </span>
            </div>

            <div style={{ display: "flex", flexWrap: "wrap", gap: 10 }}>
              {[
                { label: "✦ f/1.4 光学大光圈", primary: true },
                { label: "Smart HDR 三帧融合", primary: false },
                { label: "-0.7 EV 压制高光", primary: false },
                { label: "AI 智能连拍选优", primary: false },
              ].map((pill) => {
                const active = pill.primary && copilotActive;
                return (
                  <div
                    key={pill.label}
                    style={{
                      padding: "10px 18px",
                      borderRadius: 999,
                      fontSize: 15,
                      fontWeight: 600,
                      background: active
                        ? "linear-gradient(135deg, #0EA5E9, #38BDF8)"
                        : "rgba(255,255,255,0.06)",
                      color: active ? "#04111E" : "#E2E8F0",
                      border: active
                        ? "1px solid #BAE6FD"
                        : "1px solid rgba(255,255,255,0.12)",
                      boxShadow: active ? "0 0 24px rgba(56, 189, 248, 0.45)" : "none",
                    }}
                  >
                    {pill.label}
                  </div>
                );
              })}
            </div>
          </div>

          {/* 32-Zone Live Luminance Histogram + Optical Telemetry */}
          <div
            style={{
              padding: "20px 24px",
              borderRadius: 24,
              background: "rgba(8, 12, 20, 0.82)",
              border: "1px solid rgba(255,255,255,0.10)",
              display: "flex",
              flexDirection: "column",
              gap: 14,
            }}
          >
            <div style={{ display: "flex", alignItems: "flex-end", gap: 5, height: 68 }}>
              {histBars.map((h, i) => (
                <div
                  key={i}
                  style={{
                    flex: 1,
                    height: `${Math.round(h * 100)}%`,
                    borderRadius: "4px 4px 1px 1px",
                    background:
                      i > 26
                        ? "linear-gradient(180deg, #FBBF24, rgba(251,191,36,0.2))"
                        : "linear-gradient(180deg, #7DD3FC, rgba(56,189,248,0.18))",
                  }}
                />
              ))}
            </div>
            <div
              style={{
                display: "flex",
                justifyContent: "space-between",
                fontFamily: FONTS.mono,
                fontSize: 13.5,
                color: "#CBD5E1",
                borderTop: "1px solid rgba(255,255,255,0.08)",
                paddingTop: 12,
              }}
            >
              <span>85mm</span>
              <span>ISO 100</span>
              <span>1/640s</span>
              <span style={{ color: COLORS.cyanBright }}>-0.3 EV</span>
              <span style={{ color: COLORS.emerald }}>PEAKING · ZEBRA</span>
            </div>
          </div>
        </div>
      </AbsoluteFill>
    </AbsoluteFill>
  );
};
