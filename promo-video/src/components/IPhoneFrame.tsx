import React from "react";

interface IPhoneFrameProps {
  width?: number;
  height?: number;
  glintProgress?: number; // 0..1 specular sweep along titanium bezel
  children: React.ReactNode;
  style?: React.CSSProperties;
}

/**
 * Precision-crafted Titanium iPhone 16 Pro hardware shell.
 * Supports smooth 3D perspective transforms & 90° rotation into landscape.
 */
export const IPhoneFrame: React.FC<IPhoneFrameProps> = ({
  width = 412,
  height = 860,
  glintProgress = 0.35,
  children,
  style,
}) => {
  const outerRadius = Math.round(width * 0.145);
  const bezelPad = Math.round(width * 0.028);
  const innerRadius = outerRadius - bezelPad + 2;
  const glintPos = -40 + glintProgress * 180;

  return (
    <div
      style={{
        position: "relative",
        width,
        height,
        borderRadius: outerRadius,
        padding: 3.5,
        background: `linear-gradient(135deg, #6E6D6A 0%, #D9D6D0 18%, #36363A 46%, #8C8A85 72%, #242427 100%)`,
        boxShadow:
          "0 45px 110px rgba(0, 0, 0, 0.92), 0 0 60px rgba(56, 189, 248, 0.10), inset 0 1px 1px rgba(255,255,255,0.45)",
        ...style,
      }}
    >
      {/* Titanium Side Buttons (Left: Action + Volume, Right: Power + Camera Control) */}
      <div
        style={{
          position: "absolute",
          left: -4,
          top: "17%",
          width: 4,
          height: "4.2%",
          borderRadius: "3px 0 0 3px",
          background: "linear-gradient(180deg, #A3A19C, #47474A)",
        }}
      />
      <div
        style={{
          position: "absolute",
          left: -4,
          top: "24%",
          width: 4,
          height: "8.2%",
          borderRadius: "3px 0 0 3px",
          background: "linear-gradient(180deg, #B5B3AE, #4C4C50)",
        }}
      />
      <div
        style={{
          position: "absolute",
          left: -4,
          top: "34%",
          width: 4,
          height: "8.2%",
          borderRadius: "3px 0 0 3px",
          background: "linear-gradient(180deg, #B5B3AE, #4C4C50)",
        }}
      />
      {/* Right Power Button */}
      <div
        style={{
          position: "absolute",
          right: -4,
          top: "26%",
          width: 4,
          height: "11.5%",
          borderRadius: "0 3px 3px 0",
          background: "linear-gradient(180deg, #B5B3AE, #4C4C50)",
        }}
      />
      {/* Right Camera Control (iOS 18 Sapphire capacitive button highlight) */}
      <div
        style={{
          position: "absolute",
          right: -3.5,
          top: "64%",
          width: 3.5,
          height: "8.5%",
          borderRadius: "0 3px 3px 0",
          background: "linear-gradient(180deg, #7DD3FC, #38BDF8, #0284C7)",
          boxShadow: "0 0 10px rgba(56, 189, 248, 0.55)",
        }}
      />

      {/* Animated Specular Glint Sweep on Titanium Frame */}
      <div
        style={{
          position: "absolute",
          inset: 0,
          borderRadius: outerRadius,
          background: `linear-gradient(115deg, transparent ${glintPos - 18}%, rgba(255,255,255,0.42) ${glintPos}%, transparent ${glintPos + 18}%)`,
          pointerEvents: "none",
          mixBlendMode: "screen",
        }}
      />

      {/* Obsidian Inner Bezel */}
      <div
        style={{
          position: "relative",
          width: "100%",
          height: "100%",
          borderRadius: outerRadius - 3,
          backgroundColor: "#050608",
          padding: bezelPad,
          boxSizing: "border-box",
          boxShadow: "inset 0 0 0 1.5px rgba(255,255,255,0.08)",
        }}
      >
        {/* Active OLED Display Viewport */}
        <div
          style={{
            position: "relative",
            width: "100%",
            height: "100%",
            borderRadius: innerRadius,
            overflow: "hidden",
            backgroundColor: "#000000",
          }}
        >
          {children}

          {/* Dynamic Island */}
          <div
            style={{
              position: "absolute",
              top: 12,
              left: "50%",
              transform: "translateX(-50%)",
              width: Math.round(width * 0.28),
              height: Math.round(width * 0.072),
              borderRadius: 999,
              backgroundColor: "#000000",
              boxShadow: "0 0 0 1px rgba(255,255,255,0.06)",
              display: "flex",
              alignItems: "center",
              justifyContent: "flex-end",
              paddingRight: 10,
              zIndex: 50,
            }}
          >
            <div
              style={{
                width: 9,
                height: 9,
                borderRadius: "50%",
                background: "radial-gradient(circle at 35% 35%, #2A4B7C, #070B14 70%)",
                boxShadow: "inset 0 0 2px rgba(56,189,248,0.5)",
              }}
            />
          </div>

          {/* Subtle OLED Glass Reflection */}
          <div
            style={{
              position: "absolute",
              inset: 0,
              background:
                "linear-gradient(128deg, rgba(255,255,255,0.06) 0%, rgba(255,255,255,0.01) 34%, transparent 36%)",
              pointerEvents: "none",
              zIndex: 40,
            }}
          />
        </div>
      </div>
    </div>
  );
};
