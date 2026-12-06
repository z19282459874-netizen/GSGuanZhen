import React from "react";
import { AbsoluteFill, interpolate, spring, useCurrentFrame, useVideoConfig } from "remotion";
import { StudioBackdrop } from "../components/StudioBackdrop";
import {
  ACTS,
  COLORS,
  EASE_APPLE,
  EASE_IN_OUT,
  FONTS,
  graphiteMetallicTextStyle,
  iceSubtleTextStyle,
  sceneEnvelope,
} from "../design";

/**
 * Act 1 (0.0s - 8.5s | 510 frames) — Silver Ceramic Gallery
 * Sculptural Crystal Viewfinder Prism Awakening, directly echoing the Variant C App Icon DNA.
 */
export const Act1Awakening: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const dur = ACTS.act1.duration;
  const env = sceneEnvelope(frame, dur, 22, 30);

  // Sculptural viewfinder corners converge cleanly into architectural lock
  const bracketSpread = interpolate(frame, [10, 115], [76, 0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_APPLE,
  });
  const prismOpacity = interpolate(frame, [8, 60], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  // Sapphire center lens ring & restrained glacier ice-blue crescent arc draw-in
  const arcReveal = interpolate(frame, [78, 175], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_APPLE,
  });
  const arcRotate = interpolate(frame, [78, 220], [-28, 0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_APPLE,
  });

  // Focal droplet pulse at upper-right golden-ratio corner
  const pearlSpring = spring({
    frame: Math.max(0, frame - 125),
    fps,
    config: { damping: 18, stiffness: 120, mass: 0.9 },
  });

  // Sculpture gracefully elevates to make generous gallery space for Hero Title
  const prismLift = interpolate(frame, [185, 275], [0, -148], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_IN_OUT,
  });
  const prismScale = interpolate(frame, [185, 275], [1.06, 0.72], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_IN_OUT,
  });

  // Hero typography staggered reveal
  const titleOpacity = interpolate(frame, [215, 275], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_APPLE,
  });
  const titleY = interpolate(frame, [215, 285], [34, 0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_APPLE,
  });
  const subOpacity = interpolate(frame, [275, 335], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_APPLE,
  });
  const subY = interpolate(frame, [275, 335], [18, 0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_APPLE,
  });

  // Subtle horizontal crystal light hairline sweeping once across gallery
  const beamX = interpolate(frame, [155, 250], [-360, 2280], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_APPLE,
  });
  const beamOpacity = interpolate(frame, [155, 195, 250], [0, 0.75, 0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  const corners: Array<{ dx: number; dy: number; rot: number }> = [
    { dx: -1, dy: -1, rot: 0 },
    { dx: 1, dy: -1, rot: 90 },
    { dx: 1, dy: 1, rot: 180 },
    { dx: -1, dy: 1, rot: 270 },
  ];

  const arcLen = 2 * Math.PI * 82;

  return (
    <AbsoluteFill style={{ opacity: env }}>
      <StudioBackdrop
        darkness={0}
        causticX={50}
        causticY={43}
        causticIntensity={0.14}
        gridOpacity={0.028}
      />

      {/* Whisper-fine glacier ice-blue refractive light hairline sweep */}
      <div
        style={{
          position: "absolute",
          top: "49%",
          left: beamX,
          width: 420,
          height: 2,
          opacity: beamOpacity,
          background:
            "linear-gradient(90deg, transparent 0%, rgba(147,197,253,0.92) 45%, rgba(255,255,255,0.95) 55%, transparent 100%)",
          boxShadow: "0 0 24px rgba(147,197,253,0.65)",
        }}
      />

      {/* Sculptural Crystal Viewfinder Prism & Sapphire Lens Core */}
      <AbsoluteFill
        style={{
          justifyContent: "center",
          alignItems: "center",
          opacity: prismOpacity,
        }}
      >
        <div
          style={{
            width: 340,
            height: 340,
            position: "relative",
            transform: `translateY(${prismLift}px) scale(${prismScale})`,
            display: "flex",
            justifyContent: "center",
            alignItems: "center",
          }}
        >
          {/* Soft ceramic ground shadow beneath floating crystal sculpture */}
          <div
            style={{
              position: "absolute",
              width: 280,
              height: 280,
              borderRadius: 68,
              background:
                "radial-gradient(circle, rgba(15,23,42,0.08) 0%, rgba(147,197,253,0.10) 45%, transparent 74%)",
              filter: "blur(24px)",
              transform: "translateY(16px)",
            }}
          />

          {/* Four Sculptural Liquid-Glass & Silver-Titanium Viewfinder Corner Brackets */}
          {corners.map((c, idx) => (
            <svg
              key={idx}
              width={116}
              height={116}
              viewBox="0 0 116 116"
              style={{
                position: "absolute",
                left: c.dx < 0 ? 12 - bracketSpread : undefined,
                right: c.dx > 0 ? 12 - bracketSpread : undefined,
                top: c.dy < 0 ? 12 - bracketSpread : undefined,
                bottom: c.dy > 0 ? 12 - bracketSpread : undefined,
                transform: `rotate(${c.rot}deg)`,
                filter: "drop-shadow(0 12px 22px rgba(15,23,42,0.12))",
              }}
            >
              <defs>
                <linearGradient id={`glassB-${idx}`} x1="0" y1="0" x2="1" y2="1">
                  <stop offset="0%" stopColor="#FFFFFF" stopOpacity="0.96" />
                  <stop offset="48%" stopColor="#CBD5E1" stopOpacity="0.82" />
                  <stop offset="100%" stopColor="#93C5FD" stopOpacity="0.58" />
                </linearGradient>
                <linearGradient id={`silverCore-${idx}`} x1="0" y1="0" x2="1" y2="1">
                  <stop offset="0%" stopColor="#F8FAFC" />
                  <stop offset="52%" stopColor="#94A3B8" />
                  <stop offset="100%" stopColor="#64748B" />
                </linearGradient>
              </defs>
              {/* Outer crystal casing */}
              <path
                d="M 16 96 L 16 40 Q 16 16 40 16 L 96 16"
                fill="none"
                stroke={`url(#glassB-${idx})`}
                strokeWidth={24}
                strokeLinecap="round"
                strokeLinejoin="round"
              />
              {/* Inner machined silver-titanium spine */}
              <path
                d="M 18 94 L 18 40 Q 18 18 40 18 L 94 18"
                fill="none"
                stroke={`url(#silverCore-${idx})`}
                strokeWidth={9}
                strokeLinecap="round"
                strokeLinejoin="round"
                opacity={0.78}
              />
              {/* Specular ice-blue refractive edge */}
              <path
                d="M 12 92 L 12 40 Q 12 12 40 12 L 92 12"
                fill="none"
                stroke="#BAE6FD"
                strokeWidth={1.6}
                strokeLinecap="round"
                opacity={0.85}
              />
            </svg>
          ))}

          {/* Centered Recessed Smoked-Sapphire Lens Core */}
          <svg
            width={220}
            height={220}
            viewBox="0 0 220 220"
            style={{
              filter: "drop-shadow(0 16px 32px rgba(15,23,42,0.18))",
            }}
          >
            <defs>
              <linearGradient id="lensRim" x1="0" y1="0" x2="1" y2="1">
                <stop offset="0%" stopColor="#FFFFFF" />
                <stop offset="45%" stopColor="#CBD5E1" />
                <stop offset="100%" stopColor="#64748B" />
              </linearGradient>
              <radialGradient id="sapphireCore" cx="42%" cy="38%" r="60%">
                <stop offset="0%" stopColor="#475569" />
                <stop offset="42%" stopColor="#1E293B" />
                <stop offset="82%" stopColor="#0F172A" />
                <stop offset="100%" stopColor="#020617" />
              </radialGradient>
              <linearGradient id="iceArc" x1="0" y1="0" x2="1" y2="1">
                <stop offset="0%" stopColor="#E0F2FE" />
                <stop offset="50%" stopColor="#93C5FD" />
                <stop offset="100%" stopColor="#38BDF8" />
              </linearGradient>
            </defs>
            {/* Polished Silver-Titanium Bezel */}
            <circle cx={110} cy={110} r={96} fill="url(#lensRim)" />
            <circle cx={110} cy={110} r={88} fill="url(#sapphireCore)" />
            {/* Inner optical elements */}
            <circle
              cx={110}
              cy={110}
              r={62}
              fill="none"
              stroke="rgba(226,232,240,0.14)"
              strokeWidth={1.5}
            />
            <circle
              cx={110}
              cy={110}
              r={36}
              fill="rgba(15,23,42,0.65)"
              stroke="rgba(186,230,253,0.18)"
              strokeWidth={1.2}
            />
            {/* Delicate specular lens reflection */}
            <ellipse
              cx={92}
              cy={88}
              rx={28}
              ry={16}
              transform="rotate(-32 92 88)"
              fill="rgba(255,255,255,0.16)"
            />
            {/* Restrained Glacier Ice-Blue Crescent Optical Coating Ring */}
            <circle
              cx={110}
              cy={110}
              r={82}
              fill="none"
              stroke="url(#iceArc)"
              strokeWidth={4.5}
              strokeLinecap="round"
              strokeDasharray={`${arcLen * 0.42} ${arcLen}`}
              strokeDashoffset={arcLen * (1 - arcReveal) * 0.44}
              transform={`rotate(${135 + arcRotate} 110 110)`}
              style={{
                filter: "drop-shadow(0 0 8px rgba(147,197,253,0.92))",
              }}
            />
          </svg>

          {/* Upper-Right Glacier Ice-Blue Optical Focal Droplet */}
          <div
            style={{
              position: "absolute",
              top: 72,
              right: 72,
              width: 24,
              height: 24,
              borderRadius: "50%",
              transform: `scale(${pearlSpring})`,
              background:
                "radial-gradient(circle at 35% 32%, #FFFFFF 0%, #BAE6FD 38%, #60A5FA 100%)",
              boxShadow:
                "0 0 18px rgba(147,197,253,0.85), inset 0 1px 2px rgba(255,255,255,0.95)",
              border: "1px solid rgba(255,255,255,0.85)",
            }}
          />
        </div>
      </AbsoluteFill>

      {/* Hero Apple Industrial Design Typography Lockup */}
      <AbsoluteFill
        style={{
          justifyContent: "center",
          alignItems: "center",
          paddingTop: 300,
        }}
      >
        <div
          style={{
            textAlign: "center",
            opacity: titleOpacity,
            transform: `translateY(${titleY}px)`,
          }}
        >
          <div
            style={{
              display: "inline-flex",
              alignItems: "center",
              gap: 10,
              padding: "7px 18px",
              borderRadius: 999,
              backgroundColor: COLORS.gallerySurface,
              border: `1px solid ${COLORS.galleryBorder}`,
              boxShadow: "0 8px 24px rgba(15,23,42,0.06)",
              marginBottom: 24,
            }}
          >
            <div
              style={{
                width: 7,
                height: 7,
                borderRadius: "50%",
                backgroundColor: COLORS.iceGlow,
                boxShadow: "0 0 10px rgba(125,211,252,0.95)",
              }}
            />
            <span
              style={{
                fontFamily: FONTS.mono,
                fontSize: 13.5,
                letterSpacing: "0.24em",
                color: COLORS.inkSecondary,
                fontWeight: 600,
              }}
            >
              GS FRAME · v8.0 FLAGSHIP EDITION
            </span>
          </div>

          <div
            style={{
              fontFamily: FONTS.sans,
              fontSize: 118,
              fontWeight: 700,
              letterSpacing: "0.06em",
              lineHeight: 1.04,
              ...graphiteMetallicTextStyle,
            }}
          >
            GS 观帧
          </div>

          <div
            style={{
              marginTop: 22,
              opacity: subOpacity,
              transform: `translateY(${subY}px)`,
              display: "flex",
              flexDirection: "column",
              alignItems: "center",
              gap: 10,
            }}
          >
            <div
              style={{
                fontFamily: FONTS.sans,
                fontSize: 33,
                fontWeight: 500,
                letterSpacing: "0.08em",
                color: COLORS.inkPrimary,
              }}
            >
              以光学之名，重构{" "}
              <span style={{ ...iceSubtleTextStyle, fontWeight: 600 }}>
                100% 离线
              </span>{" "}
              实时计算摄影
            </div>
            <div
              style={{
                fontFamily: FONTS.mono,
                fontSize: 15,
                letterSpacing: "0.22em",
                color: COLORS.inkMuted,
              }}
            >
              ON-DEVICE NEURAL COMPOSITION · 65³ METAL OPTICS · ZERO CLOUD
            </div>
          </div>
        </div>
      </AbsoluteFill>
    </AbsoluteFill>
  );
};
