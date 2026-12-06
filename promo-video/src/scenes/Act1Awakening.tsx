import React from "react";
import { AbsoluteFill, interpolate, useCurrentFrame } from "remotion";
import {
  ACTS,
  COLORS,
  EASE_APPLE,
  EASE_SMOOTH,
  FONTS,
  metallicTextStyle,
  sceneEnvelope,
} from "../design";
import { StudioBackdrop } from "../components/StudioBackdrop";

export const Act1Awakening: React.FC = () => {
  const frame = useCurrentFrame();
  const dur = ACTS.act1.duration;
  const envelope = sceneEnvelope(frame, dur, 18, 28);

  // Aperture iris opens smoothly from closed to wide f/1.4
  const irisScale = interpolate(frame, [10, 125], [0.42, 1.18], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_APPLE,
  });
  const irisRotate = interpolate(frame, [0, dur], [-28, 34], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });
  const irisOpacity = interpolate(frame, [0, 35, 165, 235], [0, 0.92, 0.72, 0.16], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_SMOOTH,
  });

  // Anamorphic horizontal light flare sweep
  const flareX = interpolate(frame, [25, 160], [-520, 520], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_APPLE,
  });
  const flareOpacity = interpolate(frame, [25, 75, 155, 220], [0, 0.85, 0.45, 0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  // Hero kinetic typography reveal
  const eyebrowY = interpolate(frame, [68, 120], [26, 0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_APPLE,
  });
  const eyebrowOpacity = interpolate(frame, [68, 110], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  const titleScale = interpolate(frame, [85, 155], [1.14, 1.0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_APPLE,
  });
  const titleOpacity = interpolate(frame, [85, 132], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  const subY = interpolate(frame, [128, 185], [32, 0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_APPLE,
  });
  const subOpacity = interpolate(frame, [128, 175], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  const slowDrift = interpolate(frame, [0, dur], [1.0, 1.045]);

  // Generate 9 optical aperture blades
  const blades = Array.from({ length: 9 }, (_, i) => i * 40);
  const ticks = Array.from({ length: 72 }, (_, i) => i * 5);

  return (
    <AbsoluteFill style={{ opacity: envelope, fontFamily: FONTS.sans }}>
      <StudioBackdrop
        accentX="50%"
        accentY="48%"
        accentColor="rgba(56, 189, 248, 0.20)"
        accentOpacity={interpolate(frame, [0, 90], [0.2, 1], { extrapolateRight: "clamp" })}
      />

      {/* Optical Precision Lens Barrel & 9-Blade Aperture SVG */}
      <AbsoluteFill
        style={{
          justifyContent: "center",
          alignItems: "center",
          opacity: irisOpacity,
          transform: `scale(${irisScale})`,
        }}
      >
        <svg width="780" height="780" viewBox="0 0 780 780" style={{ overflow: "visible" }}>
          <defs>
            <radialGradient id="lensGlow" cx="50%" cy="50%" r="50%">
              <stop offset="0%" stopColor="#38BDF8" stopOpacity="0.22" />
              <stop offset="55%" stopColor="#0EA5E9" stopOpacity="0.06" />
              <stop offset="100%" stopColor="#000000" stopOpacity="0" />
            </radialGradient>
            <linearGradient id="titaniumRing" x1="0%" y1="0%" x2="100%" y2="100%">
              <stop offset="0%" stopColor="#E2E8F0" stopOpacity="0.7" />
              <stop offset="45%" stopColor="#64748B" stopOpacity="0.25" />
              <stop offset="100%" stopColor="#38BDF8" stopOpacity="0.65" />
            </linearGradient>
          </defs>

          <circle cx="390" cy="390" r="350" fill="url(#lensGlow)" />

          {/* Outer engraved lens dial */}
          <g transform={`rotate(${irisRotate * 0.45} 390 390)`}>
            <circle cx="390" cy="390" r="326" fill="none" stroke="url(#titaniumRing)" strokeWidth="1.5" />
            <circle cx="390" cy="390" r="292" fill="none" stroke="rgba(255,255,255,0.10)" strokeWidth="1" />
            {ticks.map((deg) => {
              const major = deg % 30 === 0;
              const rad = (deg * Math.PI) / 180;
              const r1 = major ? 304 : 314;
              const r2 = 324;
              return (
                <line
                  key={deg}
                  x1={390 + Math.cos(rad) * r1}
                  y1={390 + Math.sin(rad) * r1}
                  x2={390 + Math.cos(rad) * r2}
                  y2={390 + Math.sin(rad) * r2}
                  stroke={major ? "rgba(125,211,252,0.75)" : "rgba(255,255,255,0.22)"}
                  strokeWidth={major ? 1.8 : 1}
                />
              );
            })}
          </g>

          {/* 9 Aperture Blades Dilating */}
          <g transform={`rotate(${irisRotate} 390 390)`}>
            {blades.map((deg) => (
              <g key={deg} transform={`rotate(${deg} 390 390)`}>
                <path
                  d="M 390 120 Q 515 185 570 305"
                  fill="none"
                  stroke="rgba(226, 232, 240, 0.34)"
                  strokeWidth="1.6"
                />
              </g>
            ))}
            <circle
              cx="390"
              cy="390"
              r={interpolate(frame, [10, 145], [90, 215], {
                extrapolateLeft: "clamp",
                extrapolateRight: "clamp",
                easing: EASE_APPLE,
              })}
              fill="none"
              stroke="rgba(56, 189, 248, 0.55)"
              strokeWidth="1.5"
              strokeDasharray="6 10"
            />
          </g>
        </svg>
      </AbsoluteFill>

      {/* Anamorphic Optical Light Streak */}
      <div
        style={{
          position: "absolute",
          top: "50%",
          left: "50%",
          width: 1200,
          height: 3,
          transform: `translate(-50%, -50%) translateX(${flareX}px)`,
          opacity: flareOpacity,
          background:
            "linear-gradient(90deg, transparent 0%, rgba(56,189,248,0.15) 20%, rgba(186,230,253,0.95) 50%, rgba(56,189,248,0.15) 80%, transparent 100%)",
          boxShadow: "0 0 38px 8px rgba(56, 189, 248, 0.45)",
          pointerEvents: "none",
        }}
      />

      {/* Centered Hero Kinetic Title Lockup */}
      <AbsoluteFill
        style={{
          justifyContent: "center",
          alignItems: "center",
          flexDirection: "column",
          transform: `scale(${slowDrift})`,
        }}
      >
        <div
          style={{
            opacity: eyebrowOpacity,
            transform: `translateY(${eyebrowY}px)`,
            fontFamily: FONTS.mono,
            fontSize: 16,
            letterSpacing: "0.34em",
            color: COLORS.cyanBright,
            textTransform: "uppercase",
            marginBottom: 22,
            padding: "8px 20px",
            borderRadius: 999,
            border: "1px solid rgba(56, 189, 248, 0.28)",
            background: "rgba(12, 20, 32, 0.55)",
            backdropFilter: "blur(16px)",
          }}
        >
          GS FRAME · HYPERION v8.0
        </div>

        <div
          style={{
            opacity: titleOpacity,
            transform: `scale(${titleScale})`,
            fontSize: 132,
            fontWeight: 700,
            letterSpacing: "-0.04em",
            lineHeight: 1.05,
            ...metallicTextStyle,
            filter: "drop-shadow(0 18px 40px rgba(0, 0, 0, 0.85))",
          }}
        >
          GS 观帧
        </div>

        <div
          style={{
            opacity: subOpacity,
            transform: `translateY(${subY}px)`,
            marginTop: 28,
            display: "flex",
            flexDirection: "column",
            alignItems: "center",
            gap: 12,
          }}
        >
          <div
            style={{
              fontSize: 38,
              fontWeight: 500,
              letterSpacing: "0.08em",
              color: "#E2E8F0",
            }}
          >
            重塑移动端计算摄影
          </div>
          <div
            style={{
              fontFamily: FONTS.mono,
              fontSize: 16,
              letterSpacing: "0.28em",
              color: COLORS.textSecondary,
              textTransform: "uppercase",
            }}
          >
            ON-DEVICE COMPUTATIONAL PHOTOGRAPHY · ENGINEERED FOR APPLE SILICON
          </div>
        </div>
      </AbsoluteFill>
    </AbsoluteFill>
  );
};
