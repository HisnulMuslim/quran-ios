import React from "react";
import { useCurrentFrame } from "remotion";
import { THEME } from "../theme";

interface WaveformProps {
  bars?: number;
  height?: number;
  barWidth?: number;
  gap?: number;
  color?: string;
  active?: boolean;
}

export const Waveform: React.FC<WaveformProps> = ({
  bars = 9,
  height = 48,
  barWidth = 7,
  gap = 8,
  color = THEME.goldBright,
  active = true,
}) => {
  const frame = useCurrentFrame();
  const mid = (bars - 1) / 2;

  return (
    <div
      style={{
        display: "flex",
        alignItems: "center",
        justifyContent: "center",
        gap,
        height,
      }}
    >
      {Array.from({ length: bars }, (_, i) => {
        const distFromMid = Math.abs(i - mid) / Math.max(mid, 1);
        const envelope = 1 - distFromMid * 0.62;
        const wave = active
          ? 0.45 + 0.55 * Math.abs(Math.sin(frame * 0.18 + i * 0.72))
          : 0.4;
        const h = Math.max(barWidth, Math.round(height * envelope * wave));
        return (
          <div
            key={i}
            style={{
              width: barWidth,
              height: h,
              borderRadius: barWidth,
              background: `linear-gradient(180deg, ${color} 0%, ${THEME.goldDeep} 100%)`,
              boxShadow: `0 0 12px rgba(246, 217, 107, 0.35)`,
            }}
          />
        );
      })}
    </div>
  );
};
