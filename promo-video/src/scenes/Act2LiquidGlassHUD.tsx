import React from "react";
import { AbsoluteFill, Img, interpolate, staticFile, useCurrentFrame } from "remotion";
import {
  ACTS,
  COLORS,
  EASE_APPLE,
  EASE_SMOOTH,
  FONTS,
  cyanGradientTextStyle,
  metallicTextStyle,
  sceneEnvelope,
} from "../design";
import { StudioBackdrop } from "../components/StudioBackdrop";
import { IPhoneFrame } from "../components/IPhoneFrame";

export const Act2LiquidGlassHUD: React.FC = () => {
  const frame = useCurrentFrame();
  const dur = ACTS.act2.duration; // 480 frames (8.0s: 5.5s -> 13.5s)
  const envelope = sceneEnvelope(frame, dur, 24, 26);

  // 3D Titanium iPhone rises smoothly from shadow with subtle perspective rotation
  const phoneY = interpolate(frame, [0, 80], [160, 0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_APPLE,
  });
  const phoneRotateY = interpolate(frame, [0, dur], [-15, -4], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_SMOOTH,
  });
  const phoneRotateX = interpolate(frame, [0, 90, dur], [8, 2, 0.5], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_APPLE,
  });
  const glint = interpolate(frame, [15, 220], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  // Simulated handheld camera re-framing pan inside the viewfinder so the subject smoothly aligns onto Golden Ratio anchor
  const camPanX = interpolate(frame, [70, 240], [-36, 4], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_APPLE,
  });
  const camPanY = interpolate(frame, [70, 240], [16, -6], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_APPLE,
  });

  // Subject tracking box follows subject center in viewfinder coordinates (390x780 viewport)
  // Subject in scene-street.jpg is at x: 36..66%, y: 34..76%
  const subjectOffsetX = camPanX * 0.92;
  const subjectOffsetY = camPanY * 0.92;

  // At frame 243 (~9.55s absolute, synced to DINOv2 chime!), lock achieves OPTIMAL alignment
  const isLocked = frame >= 150;
  const isOptimal = frame >= 243;
  const lockPulse = interpolate(frame, [243, 275], [1.28, 1.0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_APPLE,
  });

  // Synced to mechanical shutter click at 11.70s absolute = frame 372 local
  const shutterFlash = interpolate(frame, [370, 373, 388], [0, 0.82, 0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });
  const shutterBtnScale = interpolate(frame, [368, 373, 385], [1, 0.86, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  // Left-side typography staggered reveals
  const textIn = (delay: number) => ({
    opacity: interpolate(frame, [delay, delay + 36], [0, 1], {
      extrapolateLeft: "clamp",
      extrapolateRight: "clamp",
    }),
    transform: `translateY(${interpolate(frame, [delay, delay + 46], [34, 0], {
      extrapolateLeft: "clamp",
      extrapolateRight: "clamp",
      easing: EASE_APPLE,
    })}px)`,
  });

  const similarityPct = interpolate(frame, [95, 245], [94.2, 99.4], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  }).toFixed(1);

  return (
    <AbsoluteFill style={{ opacity: envelope, fontFamily: FONTS.sans }}>
      <StudioBackdrop
        accentX="68%"
        accentY="50%"
        accentColor="rgba(56, 189, 248, 0.22)"
        showGrid
      />

      <AbsoluteFill
        style={{
          flexDirection: "row",
          alignItems: "center",
          justifyContent: "space-between",
          padding: "0 130px",
        }}
      >
        {/* Left Editorial Tech Copy */}
        <div style={{ width: 780, display: "flex", flexDirection: "column", gap: 24 }}>
          <div
            style={{
              ...textIn(14),
              fontFamily: FONTS.mono,
              fontSize: 15,
              letterSpacing: "0.26em",
              color: COLORS.cyanBright,
              textTransform: "uppercase",
            }}
          >
            01 · 120HZ PROMOTION LIQUID GLASS HUD
          </div>

          <div
            style={{
              ...textIn(26),
              fontSize: 72,
              fontWeight: 700,
              lineHeight: 1.12,
              letterSpacing: "-0.03em",
              ...metallicTextStyle,
            }}
          >
            看得见的美学引导，
            <br />
            <span style={cyanGradientTextStyle}>丝滑如液态玻璃。</span>
          </div>

          <div
            style={{
              ...textIn(42),
              fontSize: 23,
              lineHeight: 1.65,
              color: COLORS.textSecondary,
              maxWidth: 660,
            }}
          >
            融合 <strong style={{ color: "#F8FAFC" }}>YOLO11x</strong> 与{" "}
            <strong style={{ color: "#F8FAFC" }}>DINOv2-Small 384D 神经指纹</strong>，
            结合卡尔曼临界阻尼 120Hz 插值引擎。即便主体被短暂遮挡或跨越焦段，依然稳如磐石、绝不飞框。
          </div>

          {/* 3 Precision Hardware Metric Pills */}
          <div
            style={{
              ...textIn(62),
              display: "flex",
              gap: 20,
              marginTop: 18,
            }}
          >
            {[
              { val: "120 Hz", label: "临界阻尼追踪帧率" },
              { val: "384-D", label: "DINOv2 外观锁焦" },
              { val: "< 0.5 ms", label: "主线程零阻塞" },
            ].map((item) => (
              <div
                key={item.val}
                style={{
                  flex: 1,
                  padding: "20px 22px",
                  borderRadius: 20,
                  background: "rgba(15, 23, 38, 0.62)",
                  border: "1px solid rgba(255, 255, 255, 0.12)",
                  boxShadow: "inset 0 1px 0 rgba(255,255,255,0.18)",
                }}
              >
                <div
                  style={{
                    fontFamily: FONTS.mono,
                    fontSize: 30,
                    fontWeight: 700,
                    color: "#FFFFFF",
                  }}
                >
                  {item.val}
                </div>
                <div style={{ fontSize: 14, color: COLORS.textSecondary, marginTop: 6 }}>
                  {item.label}
                </div>
              </div>
            ))}
          </div>
        </div>

        {/* Right 3D Titanium iPhone 16 Pro with Live GS Frame Viewfinder */}
        <div
          style={{
            perspective: 1800,
            transform: `translateY(${phoneY}px)`,
          }}
        >
          <div
            style={{
              transform: `rotateY(${phoneRotateY}deg) rotateX(${phoneRotateX}deg)`,
              transformStyle: "preserve-3d",
            }}
          >
            <IPhoneFrame width={430} height={896} glintProgress={glint}>
              {/* Live Camera Feed */}
              <div style={{ position: "absolute", inset: 0, overflow: "hidden" }}>
                <Img
                  src={staticFile("assets/scene-street.jpg")}
                  style={{
                    width: "118%",
                    height: "118%",
                    objectFit: "cover",
                    transform: `translate(${camPanX - 32}px, ${camPanY - 40}px) scale(1.04)`,
                  }}
                />

                {/* Top Liquid Glass Status Telemetry */}
                <div
                  style={{
                    position: "absolute",
                    top: 56,
                    left: 16,
                    right: 16,
                    display: "flex",
                    justifyContent: "space-between",
                    alignItems: "center",
                    zIndex: 20,
                  }}
                >
                  <div
                    style={{
                      padding: "6px 12px",
                      borderRadius: 999,
                      background: "rgba(8, 14, 24, 0.62)",
                      border: "1px solid rgba(125, 211, 252, 0.32)",
                      backdropFilter: "blur(12px)",
                      fontFamily: FONTS.mono,
                      fontSize: 11,
                      color: COLORS.cyanBright,
                      display: "flex",
                      alignItems: "center",
                      gap: 6,
                    }}
                  >
                    <span
                      style={{
                        width: 6,
                        height: 6,
                        borderRadius: "50%",
                        backgroundColor: COLORS.emerald,
                        boxShadow: "0 0 8px #34D399",
                      }}
                    />
                    ULTRA · 120Hz · 65³ P3
                  </div>
                  <div
                    style={{
                      padding: "6px 11px",
                      borderRadius: 999,
                      background: "rgba(8, 14, 24, 0.56)",
                      border: "1px solid rgba(255,255,255,0.14)",
                      fontFamily: FONTS.mono,
                      fontSize: 11,
                      color: "#E2E8F0",
                    }}
                  >
                    35mm · f/1.4
                  </div>
                </div>

                {/* Rule-of-Thirds Fine Optical Grid */}
                <svg
                  style={{ position: "absolute", inset: 0, width: "100%", height: "100%", pointerEvents: "none" }}
                  viewBox="0 0 400 840"
                >
                  <line x1="133" y1="95" x2="133" y2="680" stroke="rgba(255,255,255,0.14)" strokeWidth="0.8" />
                  <line x1="266" y1="95" x2="266" y2="680" stroke="rgba(255,255,255,0.14)" strokeWidth="0.8" />
                  <line x1="0" y1="290" x2="400" y2="290" stroke="rgba(255,255,255,0.14)" strokeWidth="0.8" />
                  <line x1="0" y1="485" x2="400" y2="485" stroke="rgba(255,255,255,0.14)" strokeWidth="0.8" />

                  {/* Golden Composition Anchor Target */}
                  <g transform="translate(208, 388)">
                    <circle
                      r={isOptimal ? 20 * lockPulse : 16}
                      fill={isOptimal ? "rgba(52, 211, 153, 0.18)" : "rgba(56, 189, 248, 0.14)"}
                      stroke={isOptimal ? COLORS.emerald : COLORS.cyan}
                      strokeWidth="2"
                    />
                    <circle r="4" fill={isOptimal ? COLORS.emerald : COLORS.cyanBright} />
                  </g>

                  {/* Dynamic Guide Vector from Subject Center to Anchor */}
                  {!isOptimal && (
                    <line
                      x1={206 + subjectOffsetX}
                      y1={392 + subjectOffsetY}
                      x2={208}
                      y2={388}
                      stroke="rgba(56, 189, 248, 0.85)"
                      strokeWidth="2"
                      strokeDasharray="4 4"
                    />
                  )}
                </svg>

                {/* 120Hz Liquid Glass Subject Tracking Box */}
                <div
                  style={{
                    position: "absolute",
                    left: 136 + subjectOffsetX,
                    top: 256 + subjectOffsetY,
                    width: 156,
                    height: 360,
                    borderRadius: 18,
                    border: `2px solid ${isOptimal ? COLORS.emerald : COLORS.cyan}`,
                    boxShadow: isOptimal
                      ? "0 0 28px rgba(52, 211, 153, 0.45), inset 0 0 18px rgba(52, 211, 153, 0.12)"
                      : "0 0 22px rgba(56, 189, 248, 0.35), inset 0 0 12px rgba(56, 189, 248, 0.10)",
                    transition: "none",
                  }}
                >
                  {/* Floating DINOv2 Lock Badge */}
                  <div
                    style={{
                      position: "absolute",
                      top: -30,
                      left: 0,
                      padding: "4px 10px",
                      borderRadius: 8,
                      background: isOptimal
                        ? "rgba(6, 78, 59, 0.88)"
                        : "rgba(12, 25, 42, 0.84)",
                      border: `1px solid ${isOptimal ? COLORS.emerald : COLORS.cyan}`,
                      fontFamily: FONTS.mono,
                      fontSize: 10.5,
                      color: "#FFFFFF",
                      whiteSpace: "nowrap",
                      letterSpacing: "0.06em",
                    }}
                  >
                    {isLocked ? `DINOv2 · ${similarityPct}% LOCK` : "YOLO11x · PERSON"}
                  </div>
                </div>

                {/* Optimal Composition Floating Liquid Glass Pill */}
                <div
                  style={{
                    position: "absolute",
                    top: 104,
                    left: "50%",
                    transform: `translateX(-50%) scale(${isOptimal ? 1 : 0.92})`,
                    opacity: interpolate(frame, [238, 258], [0, 1], {
                      extrapolateLeft: "clamp",
                      extrapolateRight: "clamp",
                    }),
                    padding: "7px 16px",
                    borderRadius: 999,
                    background: "rgba(6, 78, 59, 0.78)",
                    border: "1px solid rgba(52, 211, 153, 0.65)",
                    backdropFilter: "blur(16px)",
                    color: "#ECFDF5",
                    fontSize: 12.5,
                    fontWeight: 600,
                    letterSpacing: "0.08em",
                    boxShadow: "0 8px 24px rgba(16, 185, 129, 0.35)",
                  }}
                >
                  ✦ 构图完美 · OPTIMAL
                </div>

                {/* Bottom Camera Control Deck */}
                <div
                  style={{
                    position: "absolute",
                    bottom: 0,
                    left: 0,
                    right: 0,
                    height: 158,
                    background:
                      "linear-gradient(180deg, rgba(0,0,0,0) 0%, rgba(4,8,14,0.88) 38%, rgba(4,8,14,0.98) 100%)",
                    display: "flex",
                    flexDirection: "column",
                    alignItems: "center",
                    justifyContent: "flex-end",
                    paddingBottom: 24,
                    gap: 14,
                  }}
                >
                  <div
                    style={{
                      display: "flex",
                      gap: 18,
                      fontFamily: FONTS.mono,
                      fontSize: 11,
                      color: "rgba(255,255,255,0.55)",
                    }}
                  >
                    <span>0.5×</span>
                    <span style={{ color: COLORS.cyanBright, fontWeight: 700 }}>1×</span>
                    <span>2×</span>
                    <span>3×</span>
                  </div>

                  {/* Titanium Shutter Button */}
                  <div
                    style={{
                      width: 68,
                      height: 68,
                      borderRadius: "50%",
                      border: "3px solid rgba(255,255,255,0.88)",
                      display: "flex",
                      alignItems: "center",
                      justifyContent: "center",
                      transform: `scale(${shutterBtnScale})`,
                    }}
                  >
                    <div
                      style={{
                        width: 54,
                        height: 54,
                        borderRadius: "50%",
                        background: "linear-gradient(180deg, #FFFFFF, #CBD5E1)",
                      }}
                    />
                  </div>
                </div>

                {/* Optical Shutter Flash */}
                <div
                  style={{
                    position: "absolute",
                    inset: 0,
                    backgroundColor: "#FFFFFF",
                    opacity: shutterFlash,
                    pointerEvents: "none",
                  }}
                />
              </div>
            </IPhoneFrame>
          </div>
        </div>
      </AbsoluteFill>
    </AbsoluteFill>
  );
};
