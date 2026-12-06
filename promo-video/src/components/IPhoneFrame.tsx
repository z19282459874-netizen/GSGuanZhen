import React from "react";
import { interpolate, useCurrentFrame } from "remotion";
import { COLORS } from "../design";

interface IPhoneFrameProps {
  width?: number;
  height?: number;
  rotationDeg?: number;
  tiltX?: number;
  tiltY?: number;
  scale?: number;
  /** Surface mode behind phone adjusts drop shadow realism */
  onLightGallery?: boolean;
  children: React.ReactNode;
}

/**
 * Brushed Silver / White Titanium iPhone Pro hardware shell
 * with machined chamfer sheen, Dynamic Island, and restrained ice-blue Camera Control accent.
 */
export const IPhoneFrame: React.FC<IPhoneFrameProps> = ({
  width = 392,
  height = 824,
  rotationDeg = 0,
  tiltX = 0,
  tiltY = 0,
  scale = 1,
  onLightGallery = true,
  children,
}) => {
  const frame = useCurrentFrame();
  const glintPos = interpolate((frame * 1.15) % 240, [0, 240], [-42, 142]);
  const radius = Math.round(width * 0.148);
  const bezel = 12;

  return (
    <div
      style={{
        width,
        height,
        position: "relative",
        transform: `perspective(1600px) rotateZ(${rotationDeg}deg) rotateX(${tiltX}deg) rotateY(${tiltY}deg) scale(${scale})`,
        transformStyle: "preserve-3d",
        borderRadius: radius,
        padding: 3.5,
        background:
          "linear-gradient(142deg, #FFFFFF 0%, #CBD5E1 22%, #94A3B8 46%, #F8FAFC 68%, #94A3B8 88%, #E2E8F0 100%)",
        boxShadow: onLightGallery
          ? `0 46px 96px rgba(15, 23, 42, 0.22), 0 14px 32px rgba(15, 23, 42, 0.12), 0 0 0 1px rgba(15, 23, 42, 0.08), inset 0 1px 2px rgba(255,255,255,0.95)`
          : `0 48px 115px rgba(0, 0, 0, 0.85), 0 0 0 1px rgba(255,255,255,0.16), 0 0 60px rgba(147, 197, 253, 0.10)`,
      }}
    >
      {/* Subtle animated specular glint gliding across the silver titanium rim */}
      <div
        style={{
          position: "absolute",
          inset: 0,
          borderRadius: radius,
          background: `linear-gradient(116deg, transparent ${glintPos - 14}%, rgba(255,255,255,0.88) ${glintPos}%, rgba(186,230,253,0.45) ${glintPos + 4}%, transparent ${glintPos + 16}%)`,
          pointerEvents: "none",
        }}
      />

      {/* Machined Silver Side Buttons */}
      <div
        style={{
          position: "absolute",
          left: -3.5,
          top: height * 0.22,
          width: 3.5,
          height: 36,
          borderRadius: "2px 0 0 2px",
          background: "linear-gradient(180deg, #F1F5F9, #94A3B8)",
        }}
      />
      <div
        style={{
          position: "absolute",
          left: -3.5,
          top: height * 0.30,
          width: 3.5,
          height: 54,
          borderRadius: "2px 0 0 2px",
          background: "linear-gradient(180deg, #F1F5F9, #94A3B8)",
        }}
      />
      {/* Right Power + Restrained Glacier Ice-Blue Sapphire Camera Control */}
      <div
        style={{
          position: "absolute",
          right: -3.5,
          top: height * 0.28,
          width: 3.5,
          height: 70,
          borderRadius: "0 2px 2px 0",
          background: "linear-gradient(180deg, #F1F5F9, #94A3B8)",
        }}
      />
      <div
        style={{
          position: "absolute",
          right: -3.5,
          top: height * 0.62,
          width: 3.5,
          height: 44,
          borderRadius: "0 2px 2px 0",
          background: `linear-gradient(180deg, ${COLORS.iceLight}, ${COLORS.iceCore})`,
          boxShadow: `0 0 10px rgba(147, 197, 253, 0.72)`,
        }}
      />

      {/* Precision black ceramic inner bezel */}
      <div
        style={{
          width: "100%",
          height: "100%",
          borderRadius: radius - 3,
          backgroundColor: "#06080C",
          padding: bezel,
          position: "relative",
          boxSizing: "border-box",
          boxShadow: "inset 0 0 0 1px rgba(255,255,255,0.14)",
        }}
      >
        {/* Edge-to-edge ProMotion OLED Screen */}
        <div
          style={{
            width: "100%",
            height: "100%",
            borderRadius: radius - bezel - 2,
            overflow: "hidden",
            position: "relative",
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
              width: Math.round(width * 0.275),
              height: 28,
              borderRadius: 16,
              backgroundColor: "#030406",
              boxShadow: "0 0 0 1px rgba(255,255,255,0.06)",
              display: "flex",
              alignItems: "center",
              justifyContent: "flex-end",
              paddingRight: 10,
              zIndex: 40,
            }}
          >
            <div
              style={{
                width: 9,
                height: 9,
                borderRadius: "50%",
                background:
                  "radial-gradient(circle at 35% 35%, #93C5FD 0%, #1E3A5F 50%, #020617 100%)",
              }}
            />
          </div>
        </div>
      </div>
    </div>
  );
};
