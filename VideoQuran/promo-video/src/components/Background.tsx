import React from "react";
import { AbsoluteFill, interpolate, useCurrentFrame } from "remotion";
import { THEME } from "../theme";

// Deterministic floating gold dust particles
const PARTICLES = Array.from({ length: 22 }, (_, i) => {
  const seed = (i + 1) * 137.508;
  return {
    x: (seed * 7.3) % 100,
    y: (seed * 3.9) % 100,
    size: 3 + (i % 5) * 1.6,
    speed: 0.35 + (i % 4) * 0.2,
    phase: (i * 0.9) % (Math.PI * 2),
    opacity: 0.16 + (i % 4) * 0.08,
  };
});

export const AmbientBackground: React.FC = () => {
  const frame = useCurrentFrame();

  // Gentle breathing radial aura
  const glowScale = 1 + Math.sin(frame / 45) * 0.07;
  const glowShiftY = Math.sin(frame / 70) * 30;
  const latticeRotate = interpolate(frame, [0, 600], [0, 18]);

  return (
    <AbsoluteFill
      style={{
        background: `radial-gradient(ellipse 90% 60% at 50% 24%, #103A2E 0%, ${THEME.bgObsidian} 48%, ${THEME.bgDeep} 100%)`,
        overflow: "hidden",
      }}
    >
      {/* Animated top emerald-gold aura */}
      <div
        style={{
          position: "absolute",
          top: -220 + glowShiftY,
          left: "50%",
          width: 1100,
          height: 1100,
          marginLeft: -550,
          borderRadius: "50%",
          background:
            "radial-gradient(circle, rgba(28, 156, 123, 0.26) 0%, rgba(232, 201, 135, 0.08) 42%, rgba(6, 17, 14, 0) 70%)",
          transform: `scale(${glowScale})`,
        }}
      />

      {/* Bottom warm gold ambient glow */}
      <div
        style={{
          position: "absolute",
          bottom: -360 - glowShiftY * 0.6,
          left: "50%",
          width: 1000,
          height: 900,
          marginLeft: -500,
          borderRadius: "50%",
          background:
            "radial-gradient(circle, rgba(232, 201, 135, 0.14) 0%, rgba(14, 90, 71, 0.1) 45%, rgba(6, 17, 14, 0) 72%)",
        }}
      />

      {/* Subtle Islamic 8-point geometric star watermark */}
      <svg
        width={1200}
        height={1200}
        viewBox="0 0 400 400"
        style={{
          position: "absolute",
          top: "50%",
          left: "50%",
          marginLeft: -600,
          marginTop: -600,
          opacity: 0.055,
          transform: `rotate(${latticeRotate}deg)`,
        }}
      >
        <g fill="none" stroke={THEME.gold} strokeWidth="0.9">
          <rect x="80" y="80" width="240" height="240" />
          <rect
            x="80"
            y="80"
            width="240"
            height="240"
            transform="rotate(45 200 200)"
          />
          <rect x="118" y="118" width="164" height="164" />
          <rect
            x="118"
            y="118"
            width="164"
            height="164"
            transform="rotate(45 200 200)"
          />
          <circle cx="200" cy="200" r="170" strokeDasharray="4 6" />
          <circle cx="200" cy="200" r="118" />
          <circle cx="200" cy="200" r="64" strokeDasharray="2 5" />
        </g>
      </svg>

      {/* Floating gold dust particles */}
      {PARTICLES.map((p, idx) => {
        const yPos = ((p.y - frame * p.speed * 0.12) % 100 + 100) % 100;
        const xDrift = Math.sin(frame * 0.03 + p.phase) * 1.4;
        const twinkle = 0.55 + 0.45 * Math.sin(frame * 0.08 + p.phase);
        return (
          <div
            key={idx}
            style={{
              position: "absolute",
              left: `${p.x + xDrift}%`,
              top: `${yPos}%`,
              width: p.size,
              height: p.size,
              borderRadius: "50%",
              backgroundColor: idx % 3 === 0 ? THEME.bannerTeal : THEME.goldBright,
              opacity: p.opacity * twinkle,
              boxShadow: `0 0 ${p.size * 3}px ${THEME.gold}`,
            }}
          />
        );
      })}
    </AbsoluteFill>
  );
};
