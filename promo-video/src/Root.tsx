import React from "react";
import { Composition } from "remotion";
import { FPS, HEIGHT, TOTAL_FRAMES, WIDTH } from "./design";
import { GSFrameKeynote } from "./GSFrameKeynote";

export const RemotionRoot: React.FC = () => {
  return (
    <>
      <Composition
        id="GSFrameKeynote"
        component={GSFrameKeynote}
        durationInFrames={TOTAL_FRAMES}
        fps={FPS}
        width={WIDTH}
        height={HEIGHT}
      />
    </>
  );
};
