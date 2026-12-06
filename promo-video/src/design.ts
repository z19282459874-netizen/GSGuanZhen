import { Easing, interpolate } from "remotion";

export const FPS = 60;
export const WIDTH = 1920;
export const HEIGHT = 1080;
export const TOTAL_FRAMES = 3300; // 55.0s @ 60fps

export const ACTS = {
  act1: { start: 0, duration: 330 },     // 0.0s - 5.5s  Optical Awakening
  act2: { start: 330, duration: 480 },   // 5.5s - 13.5s 120Hz Liquid Glass HUD + DINOv2
  act3: { start: 810, duration: 450 },   // 13.5s - 21.0s Hyperion 12-Model 3-Track Core
  act4: { start: 1260, duration: 480 },  // 21.0s - 29.0s 65^3 Hardware Metal P3 LUT Wipe
  act5: { start: 1740, duration: 450 },  // 29.0s - 36.5s DepthAnythingV2 Bokeh + AI Copilot
  act6: { start: 2190, duration: 390 },  // 36.5s - 43.0s Zero-Flicker Native Landscape 90°
  act7: { start: 2580, duration: 390 },  // 43.0s - 49.5s Apple Keynote 6-Tile Bento Grid
  act8: { start: 2970, duration: 330 },  // 49.5s - 55.0s Grand Finale & App Icon Lockup
} as const;

export const COLORS = {
  bg: "#000000",
  surface: "rgba(18, 22, 30, 0.72)",
  glassBorder: "rgba(255, 255, 255, 0.14)",
  glassTopHighlight: "rgba(255, 255, 255, 0.28)",
  cyan: "#38BDF8",
  cyanBright: "#7DD3FC",
  cyanDeep: "#0284C7",
  emerald: "#34D399",
  amber: "#FBBF24",
  textPrimary: "#F8FAFC",
  textSecondary: "#94A3B8",
  textMuted: "#64748B",
  titaniumLight: "#D6D3CD",
  titaniumMid: "#7A7874",
  titaniumDark: "#2B2B2D",
};

export const FONTS = {
  sans: `"SF Pro Display", "PingFang SC", "Microsoft YaHei UI", "Segoe UI", -apple-system, BlinkMacSystemFont, sans-serif`,
  mono: `"SF Mono", "JetBrains Mono", "Cascadia Mono", "Consolas", "Microsoft YaHei UI", sans-serif`,
};

export const EASE_APPLE = Easing.bezier(0.16, 1, 0.3, 1);
export const EASE_SMOOTH = Easing.bezier(0.25, 0.1, 0.25, 1);
export const EASE_IN_OUT = Easing.bezier(0.65, 0, 0.35, 1);

export const metallicTextStyle = {
  background: "linear-gradient(180deg, #FFFFFF 0%, #E2E8F0 58%, #94A3B8 100%)",
  WebkitBackgroundClip: "text" as const,
  WebkitTextFillColor: "transparent",
};

export const cyanGradientTextStyle = {
  background: "linear-gradient(135deg, #E0F2FE 0%, #38BDF8 52%, #0EA5E9 100%)",
  WebkitBackgroundClip: "text" as const,
  WebkitTextFillColor: "transparent",
};

export function sceneEnvelope(frame: number, duration: number, fadeIn = 22, fadeOut = 24): number {
  const inOpacity = interpolate(frame, [0, fadeIn], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_APPLE,
  });
  const outOpacity = interpolate(frame, [duration - fadeOut, duration], [1, 0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_SMOOTH,
  });
  return inOpacity * outOpacity;
}
