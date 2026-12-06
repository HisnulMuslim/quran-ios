import React from "react";
import { Composition } from "remotion";
import { OutroPreview } from "./OutroPreview";
import { VideoQuranAsrPromo } from "./VideoQuranAsrPromo";
import { VideoQuranPromo } from "./VideoQuranPromo";

export const RemotionRoot: React.FC = () => {
  return (
    <>
      <Composition
        id="VideoQuranPromo"
        component={VideoQuranPromo}
        durationInFrames={1005}
        fps={30}
        width={1080}
        height={1920}
      />
      <Composition
        id="VideoQuranAsrPromo"
        component={VideoQuranAsrPromo}
        durationInFrames={720}
        fps={30}
        width={1080}
        height={1920}
      />
      <Composition
        id="OutroPreviewShimmer"
        component={OutroPreview}
        defaultProps={{ soundFile: "closing-shimmer.wav" }}
        durationInFrames={150}
        fps={30}
        width={1080}
        height={1920}
      />
      <Composition
        id="OutroPreviewTactile"
        component={OutroPreview}
        defaultProps={{ soundFile: "closing-tactile.wav" }}
        durationInFrames={150}
        fps={30}
        width={1080}
        height={1920}
      />
    </>
  );
};
