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
 * Act 3 (18.5s - 28.0s | 570 frames) — Silver Ceramic Gallery
 * GS Universal Aesthetic Engine (普世美学引擎): Distilled global aesthetics, zero individual attribution.
 */
export const Act3AestheticEngine: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const dur = ACTS.act3.duration;
  const env = sceneEnvelope(frame, dur, 26, 26);

  const headerOpacity = interpolate(frame, [10, 62], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_APPLE,
  });
  const headerY = interpolate(frame, [10, 62], [24, 0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_APPLE,
  });

  // 5 Universal Aesthetic Dimensions (Zero named photographers)
  const dimensions = [
    { zh: "几何秩序", en: "GEOMETRY", target: 0.94, angle: -90 },
    { zh: "光影层次", en: "CHIAROSCURO", target: 0.91, angle: -18 },
    { zh: "色彩谐振", en: "CHROMATICS", target: 0.96, angle: 54 },
    { zh: "空间张力", en: "NEGATIVE SPACE", target: 0.89, angle: 126 },
    { zh: "决定性瞬间", en: "DECISIVE TIMING", target: 0.95, angle: 198 },
  ];

  const cx = 290;
  const cy = 290;
  const maxR = 195;

  const radarGrow = interpolate(frame, [45, 220], [0.22, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_APPLE,
  });

  // Subtle organic breathing once stabilized
  const breathe = (idx: number) => Math.sin(frame / 32 + idx * 1.1) * 0.024;

  const polygonPoints = dimensions
    .map((d, idx) => {
      const r = maxR * Math.min(1, d.target * radarGrow + breathe(idx));
      const rad = (d.angle * Math.PI) / 180;
      return `${cx + Math.cos(rad) * r},${cy + Math.sin(rad) * r}`;
    })
    .join(" ");

  // Sweeping optical radar line
  const sweepAngle = (frame * 1.35) % 360;

  // Live Universal Aesthetic Score
  const aestheticScore = interpolate(frame, [50, 235], [78.4, 96.8], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_APPLE,
  });

  return (
    <AbsoluteFill style={{ opacity: env }}>
      <StudioBackdrop
        darkness={0}
        causticX={68}
        causticY={48}
        causticIntensity={0.14}
        gridOpacity={0.026}
      />

      <AbsoluteFill
        style={{
          flexDirection: "row",
          alignItems: "center",
          justifyContent: "space-between",
          padding: "0 130px",
        }}
      >
        {/* Left: Editorial Copy */}
        <div
          style={{
            width: 780,
            opacity: headerOpacity,
            transform: `translateY(${headerY}px)`,
            display: "flex",
            flexDirection: "column",
            gap: 26,
          }}
        >
          <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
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
              02 · UNIVERSAL AESTHETIC ENGINE
            </span>
          </div>

          <div
            style={{
              fontFamily: FONTS.sans,
              fontSize: 64,
              fontWeight: 700,
              lineHeight: 1.14,
              ...graphiteMetallicTextStyle,
            }}
          >
            GS 普世美学引擎
            <br />
            不止于模仿，而是{" "}
            <span style={{ ...iceSubtleTextStyle, whiteSpace: "nowrap" }}>理解美</span>
          </div>

          <div
            style={{
              fontFamily: FONTS.sans,
              fontSize: 23.5,
              lineHeight: 1.68,
              color: COLORS.inkSecondary,
            }}
          >
            摒弃僵硬的单一风格标签，将全球百年经典影像规律蒸馏为五维实时光学美学向量。无论街角雨夜还是旷野晨光，都能以纯粹的视觉语言辅助你找到最具张力的那一帧。
          </div>

          {/* 5 Compact Architectural Pill Tags */}
          <div
            style={{
              display: "flex",
              flexWrap: "wrap",
              gap: 12,
              marginTop: 8,
            }}
          >
            {dimensions.map((d, idx) => {
              const p = spring({
                frame: Math.max(0, frame - 85 - idx * 18),
                fps,
                config: { damping: 18, stiffness: 120 },
              });
              return (
                <div
                  key={d.en}
                  style={{
                    opacity: p,
                    transform: `translateY(${(1 - p) * 14}px)`,
                    padding: "11px 20px",
                    borderRadius: 999,
                    backgroundColor: COLORS.gallerySurfaceStrong,
                    border: `1px solid ${COLORS.galleryBorder}`,
                    boxShadow: "0 10px 24px rgba(15,23,42,0.05)",
                    display: "flex",
                    alignItems: "center",
                    gap: 10,
                  }}
                >
                  <div
                    style={{
                      width: 6,
                      height: 6,
                      borderRadius: "50%",
                      backgroundColor: COLORS.iceCore,
                    }}
                  />
                  <span
                    style={{
                      fontFamily: FONTS.sans,
                      fontSize: 16,
                      fontWeight: 600,
                      color: COLORS.inkPrimary,
                    }}
                  >
                    {d.zh}
                  </span>
                  <span
                    style={{
                      fontFamily: FONTS.mono,
                      fontSize: 12,
                      color: COLORS.inkMuted,
                      letterSpacing: "0.08em",
                    }}
                  >
                    {Math.round(d.target * 100)}
                  </span>
                </div>
              );
            })}
          </div>
        </div>

        {/* Right: Pearl-Ceramic Optical Aesthetic Radar Sculpture */}
        <div
          style={{
            width: 660,
            height: 660,
            borderRadius: 48,
            backgroundColor: COLORS.gallerySurface,
            border: `1px solid ${COLORS.galleryHighlight}`,
            boxShadow:
              "0 36px 90px rgba(15,23,42,0.09), inset 0 1px 2px rgba(255,255,255,0.96)",
            display: "flex",
            flexDirection: "column",
            alignItems: "center",
            justifyContent: "center",
            position: "relative",
          }}
        >
          {/* Top-left subtle ceramic badge */}
          <div
            style={{
              position: "absolute",
              top: 28,
              left: 32,
              fontFamily: FONTS.mono,
              fontSize: 12.5,
              letterSpacing: "0.18em",
              color: COLORS.inkMuted,
            }}
          >
            REAL-TIME VECTOR ANALYSIS
          </div>

          {/* Top-right aesthetic index */}
          <div
            style={{
              position: "absolute",
              top: 24,
              right: 32,
              textAlign: "right",
            }}
          >
            <div
              style={{
                fontFamily: FONTS.mono,
                fontSize: 36,
                fontWeight: 700,
                color: COLORS.inkPrimary,
                lineHeight: 1,
              }}
            >
              {aestheticScore.toFixed(1)}
            </div>
            <div
              style={{
                fontFamily: FONTS.mono,
                fontSize: 11,
                letterSpacing: "0.14em",
                color: COLORS.iceInk,
                marginTop: 4,
              }}
            >
              AESTHETIC INDEX
            </div>
          </div>

          <svg width={580} height={580} viewBox="0 0 580 580" style={{ marginTop: 22 }}>
            <defs>
              <radialGradient id="radarIceFill" cx="50%" cy="50%" r="55%">
                <stop offset="0%" stopColor="#BAE6FD" stopOpacity="0.42" />
                <stop offset="70%" stopColor="#93C5FD" stopOpacity="0.22" />
                <stop offset="100%" stopColor="#7DD3FC" stopOpacity="0.06" />
              </radialGradient>
            </defs>

            {/* Concentric precision rings */}
            {[0.25, 0.5, 0.75, 1].map((ratio) => (
              <circle
                key={ratio}
                cx={cx}
                cy={cy}
                r={maxR * ratio}
                fill="none"
                stroke="rgba(15,23,42,0.08)"
                strokeWidth={1}
                strokeDasharray={ratio === 0.5 ? "4 6" : undefined}
              />
            ))}

            {/* 5 Axis spokes + labels */}
            {dimensions.map((d) => {
              const rad = (d.angle * Math.PI) / 180;
              const x2 = cx + Math.cos(rad) * maxR;
              const y2 = cy + Math.sin(rad) * maxR;
              const lx = cx + Math.cos(rad) * (maxR + 46);
              const ly = cy + Math.sin(rad) * (maxR + 42);
              return (
                <g key={d.en}>
                  <line
                    x1={cx}
                    y1={cy}
                    x2={x2}
                    y2={y2}
                    stroke="rgba(15,23,42,0.09)"
                    strokeWidth={1}
                  />
                  <text
                    x={lx}
                    y={ly}
                    textAnchor="middle"
                    dominantBaseline="middle"
                    fill={COLORS.inkPrimary}
                    style={{
                      fontFamily: FONTS.sans,
                      fontSize: 16,
                      fontWeight: 600,
                    }}
                  >
                    {d.zh}
                  </text>
                </g>
              );
            })}

            {/* Restrained sweeping optical scanner hairline */}
            <line
              x1={cx}
              y1={cy}
              x2={cx + Math.cos((sweepAngle * Math.PI) / 180) * maxR}
              y2={cy + Math.sin((sweepAngle * Math.PI) / 180) * maxR}
              stroke="rgba(125,211,252,0.65)"
              strokeWidth={1.6}
            />

            {/* Animated Aesthetic Vector Polygon */}
            <polygon
              points={polygonPoints}
              fill="url(#radarIceFill)"
              stroke={COLORS.iceInk}
              strokeWidth={2}
              strokeLinejoin="round"
            />

            {/* Luminous glacier-blue vertex pearls */}
            {dimensions.map((d, idx) => {
              const r = maxR * Math.min(1, d.target * radarGrow + breathe(idx));
              const rad = (d.angle * Math.PI) / 180;
              const px = cx + Math.cos(rad) * r;
              const py = cy + Math.sin(rad) * r;
              return (
                <g key={d.en}>
                  <circle cx={px} cy={py} r={8} fill="rgba(147,197,253,0.34)" />
                  <circle
                    cx={px}
                    cy={py}
                    r={4}
                    fill="#FFFFFF"
                    stroke={COLORS.iceInk}
                    strokeWidth={1.8}
                  />
                </g>
              );
            })}
          </svg>
        </div>
      </AbsoluteFill>
    </AbsoluteFill>
  );
};
