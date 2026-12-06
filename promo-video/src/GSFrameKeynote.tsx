import React from "react";
import { AbsoluteFill, Audio, Sequence, staticFile } from "remotion";
import { ACTS, COLORS } from "./design";
import { Act1Awakening } from "./scenes/Act1Awakening";
import { Act2LiquidGlassHUD } from "./scenes/Act2LiquidGlassHUD";
import { Act3HyperionEngine } from "./scenes/Act3HyperionEngine";
import { Act4MetalLUT65 } from "./scenes/Act4MetalLUT65";
import { Act5BokehCopilot } from "./scenes/Act5BokehCopilot";
import { Act6NativeLandscape } from "./scenes/Act6NativeLandscape";
import { Act7BentoGrid } from "./scenes/Act7BentoGrid";
import { Act8Finale } from "./scenes/Act8Finale";

export const GSFrameKeynote: React.FC = () => {
  return (
    <AbsoluteFill style={{ backgroundColor: COLORS.bg }}>
      {/* Synchronized 48kHz Stereo Apple-Keynote Soundtrack & Mechanical Shutter Foley */}
      <Audio src={staticFile("assets/keynote-score.wav")} volume={1} />

      <Sequence from={ACTS.act1.start} durationInFrames={ACTS.act1.duration} name="Act1_Awakening">
        <Act1Awakening />
      </Sequence>

      <Sequence from={ACTS.act2.start} durationInFrames={ACTS.act2.duration} name="Act2_LiquidGlassHUD">
        <Act2LiquidGlassHUD />
      </Sequence>

      <Sequence from={ACTS.act3.start} durationInFrames={ACTS.act3.duration} name="Act3_HyperionEngine">
        <Act3HyperionEngine />
      </Sequence>

      <Sequence from={ACTS.act4.start} durationInFrames={ACTS.act4.duration} name="Act4_MetalLUT65">
        <Act4MetalLUT65 />
      </Sequence>

      <Sequence from={ACTS.act5.start} durationInFrames={ACTS.act5.duration} name="Act5_BokehCopilot">
        <Act5BokehCopilot />
      </Sequence>

      <Sequence from={ACTS.act6.start} durationInFrames={ACTS.act6.duration} name="Act6_NativeLandscape">
        <Act6NativeLandscape />
      </Sequence>

      <Sequence from={ACTS.act7.start} durationInFrames={ACTS.act7.duration} name="Act7_BentoGrid">
        <Act7BentoGrid />
      </Sequence>

      <Sequence from={ACTS.act8.start} durationInFrames={ACTS.act8.duration} name="Act8_Finale">
        <Act8Finale />
      </Sequence>
    </AbsoluteFill>
  );
};
