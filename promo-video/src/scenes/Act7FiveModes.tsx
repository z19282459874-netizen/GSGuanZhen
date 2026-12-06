import React from "react";
import { AbsoluteFill, Img, interpolate, staticFile, useCurrentFrame } from "remotion";
import { StudioBackdrop } from "../components/StudioBackdrop";
import {
  ACTS,
  COLORS,
  EASE_APPLE,
  FONTS,
  iceDarkroomTextStyle,
  sceneEnvelope,
  silverMetallicTextStyle,
} from "../design";

/**
 * Act 7 (58.0s - 67.0s | 540 frames) — Obsidian Optical Darkroom
 * Five Flagship Shooting Modes spotlighting Night Architecture & Multi-Frame Optical HDR.
 */
export const Act7FiveModes: React.FC = () => {
  const frame = useCurrentFrame();
  const dur = ACTS.act7.duration;
  const env = sceneEnvelope(frame, dur, 26, 26);

  const imgScale = interpolate(frame, [0, dur], [1.08, 1.0]);
  // Mode dock smoothly highlights across modes and settles on "暗夜建筑"
  const activeIdx =
    frame < 85 ? 0 : frame < 155 ? 1 : frame < 225 ? 2 : frame < 295 ? 3 : 4;

  const modes = [
    { zh: "人文街拍", en: "STREET" },
    { zh: "光学人像", en: "PORTRAIT" },
    { zh: "大师风光", en: "LANDSCAPE" },
    { zh: "XPan 宽银幕", en: "CINEMA 65:24" },
    { zh: "暗夜建筑", en: "NIGHT ARCH" },
  ];

  // Architectural perspective alignment lines subtly fade in when Night Arch locks
  const archLineOpacity = interpolate(frame, [285, 345], [0, 0.85], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_APPLE,
  });

  return (
    <AbsoluteFill style={{ opacity: env }}>
      <StudioBackdrop
        darkness={1}
        causticX={50}
        causticY={40}
        causticIntensity={0.12}
        gridOpacity={0.02}
      />

      <AbsoluteFill
        style={{
          padding: "56px 96px",
          justifyContent: "space-between",
        }}
      >
        {/* Top Editorial Row */}
        <div
          style={{
            display: "flex",
            justifyContent: "space-between",
            alignItems: "flex-end",
          }}
        >
          <div>
            <div style={{ display: "flex", alignItems: "center", gap: 12, marginBottom: 10 }}>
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
                06 · FIVE FLAGSHIP PHOTOGRAPHY SUITES
              </span>
            </div>
            <div
              style={{
                fontFamily: FONTS.sans,
                fontSize: 54,
                fontWeight: 700,
                lineHeight: 1.1,
                ...silverMetallicTextStyle,
              }}
            >
              五大专业套件 ·{" "}
              <span style={{ ...iceDarkroomTextStyle }}>全场景光学掌控</span>
            </div>
          </div>

          <div
            style={{
              display: "flex",
              gap: 14,
              fontFamily: FONTS.mono,
              fontSize: 13,
              color: COLORS.darkTextSecondary,
            }}
          >
            {["ISO 125", "1/15s", "f/1.78", "12-BIT PRORAW"].map((spec) => (
              <div
                key={spec}
                style={{
                  padding: "9px 15px",
                  borderRadius: 12,
                  backgroundColor: COLORS.darkSurface,
                  border: `1px solid ${COLORS.darkBorder}`,
                }}
              >
                {spec}
              </div>
            ))}
          </div>
        </div>

        {/* Center: Brutalist Twilight Museum Architectural Showcase */}
        <div
          style={{
            width: "100%",
            height: 676,
            borderRadius: 30,
            overflow: "hidden",
            position: "relative",
            border: "1px solid rgba(255,255,255,0.14)",
            boxShadow: "0 40px 100px rgba(0,0,0,0.85)",
          }}
        >
          <Img
            src={staticFile("assets/scene-night.jpg")}
            style={{
              width: "100%",
              height: "100%",
              objectFit: "cover",
              transform: `scale(${imgScale})`,
            }}
          />

          {/* Architectural vertical/horizontal perspective laser lines */}
          <svg
            width="100%"
            height="100%"
            viewBox="0 0 1728 676"
            style={{
              position: "absolute",
              inset: 0,
              opacity: archLineOpacity,
              pointerEvents: "none",
            }}
          >
            {/* Clean perspective grid aligned with cantilevered concrete gallery */}
            <line
              x1={120}
              y1={362}
              x2={1608}
              y2={362}
              stroke="rgba(186,230,253,0.45)"
              strokeWidth={1.2}
              strokeDasharray="6 8"
            />
            <line
              x1={540}
              y1={46}
              x2={540}
              y2={630}
              stroke="rgba(255,255,255,0.22)"
              strokeWidth={1}
            />
            <line
              x1={1188}
              y1={46}
              x2={1188}
              y2={630}
              stroke="rgba(255,255,255,0.22)"
              strokeWidth={1}
            />
            {/* Center symmetry crosshair */}
            <circle
              cx={864}
              cy={362}
              r={18}
              fill="none"
              stroke={COLORS.iceLight}
              strokeWidth={1.5}
            />
            <circle cx={864} cy={362} r={3.5} fill="#FFFFFF" />
          </svg>

          {/* Top-Left Live Night HDR Telemetry Badge */}
          <div
            style={{
              position: "absolute",
              top: 24,
              left: 26,
              padding: "10px 18px",
              borderRadius: 999,
              backgroundColor: "rgba(10,15,24,0.72)",
              border: `1px solid ${COLORS.iceBorder}`,
              display: "flex",
              alignItems: "center",
              gap: 10,
            }}
          >
            <div
              style={{
                width: 7,
                height: 7,
                borderRadius: "50%",
                backgroundColor: COLORS.iceLight,
                boxShadow: "0 0 10px rgba(186,230,253,0.95)",
              }}
            />
            <span
              style={{
                fontFamily: FONTS.sans,
                fontSize: 14.5,
                fontWeight: 600,
                color: "#F8FAFC",
              }}
            >
              暗夜建筑透视校正 · 多帧蓝调动态范围增强
            </span>
          </div>

          {/* Bottom-Right Verticality Telemetry */}
          <div
            style={{
              position: "absolute",
              bottom: 24,
              right: 26,
              padding: "9px 16px",
              borderRadius: 14,
              backgroundColor: "rgba(10,15,24,0.72)",
              border: "1px solid rgba(255,255,255,0.16)",
              fontFamily: FONTS.mono,
              fontSize: 13,
              color: COLORS.iceLight,
              opacity: archLineOpacity,
            }}
          >
            PITCH 0.0° · ROLL 0.0° · VERTICAL LOCK
          </div>
        </div>

        {/* Bottom: Clean 5-Mode Flagship Architectural Selector Dock */}
        <div
          style={{
            display: "grid",
            gridTemplateColumns: "repeat(5, 1fr)",
            gap: 14,
          }}
        >
          {modes.map((m, idx) => {
            const isActive = idx === activeIdx;
            return (
              <div
                key={m.en}
                style={{
                  padding: "15px 18px",
                  borderRadius: 18,
                  backgroundColor: isActive ? "rgba(255,255,255,0.10)" : COLORS.darkSurface,
                  border: isActive
                    ? `1px solid ${COLORS.iceBorder}`
                    : `1px solid ${COLORS.darkBorder}`,
                  display: "flex",
                  flexDirection: "column",
                  gap: 4,
                }}
              >
                <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between" }}>
                  <span
                    style={{
                      fontFamily: FONTS.sans,
                      fontSize: 18,
                      fontWeight: isActive ? 700 : 500,
                      color: isActive ? "#FFFFFF" : COLORS.darkTextSecondary,
                    }}
                  >
                    {m.zh}
                  </span>
                  <div
                    style={{
                      width: 6,
                      height: 6,
                      borderRadius: "50%",
                      backgroundColor: isActive ? COLORS.iceLight : "#334155",
                      boxShadow: isActive ? "0 0 10px rgba(186,230,253,0.95)" : "none",
                    }}
                  />
                </div>
                <span
                  style={{
                    fontFamily: FONTS.mono,
                    fontSize: 11.5,
                    letterSpacing: "0.14em",
                    color: isActive ? COLORS.iceLight : COLORS.darkTextMuted,
                  }}
                >
                  {m.en}
                </span>
              </div>
            );
          })}
        </div>
      </AbsoluteFill>
    </AbsoluteFill>
  );
};
