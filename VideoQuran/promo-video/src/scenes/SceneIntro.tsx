import React from "react";
import {
  AbsoluteFill,
  Img,
  interpolate,
  spring,
  staticFile,
  useCurrentFrame,
  useVideoConfig,
} from "remotion";
import { Waveform } from "../components/Waveform";
import { THEME } from "../theme";

export const SceneIntro: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const iconSpring = spring({
    frame: frame - 4,
    fps,
    config: { damping: 14, stiffness: 110, mass: 0.9 },
  });

  const titleSpring = spring({
    frame: frame - 22,
    fps,
    config: { damping: 16, stiffness: 120 },
  });

  const subSpring = spring({
    frame: frame - 38,
    fps,
    config: { damping: 18, stiffness: 110 },
  });

  const fadeOut = interpolate(frame, [96, 114], [1, 0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  const exitScale = interpolate(frame, [96, 114], [1, 0.94], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  const haloScale = interpolate(frame, [0, 90], [0.85, 1.18], {
    extrapolateRight: "clamp",
  });

  return (
    <AbsoluteFill
      style={{
        alignItems: "center",
        justifyContent: "center",
        opacity: fadeOut,
        transform: `scale(${exitScale})`,
        padding: "0 80px",
      }}
    >
      {/* Golden aura halo behind icon */}
      <div
        style={{
          position: "absolute",
          width: 440,
          height: 440,
          borderRadius: "50%",
          background:
            "radial-gradient(circle, rgba(246, 217, 107, 0.28) 0%, rgba(28, 156, 123, 0.14) 48%, rgba(6, 17, 14, 0) 72%)",
          transform: `translateY(-160px) scale(${haloScale})`,
        }}
      />

      {/* App Icon */}
      <div
        style={{
          transform: `scale(${interpolate(iconSpring, [0, 1], [0.65, 1])}) translateY(${interpolate(iconSpring, [0, 1], [40, 0])}px)`,
          opacity: iconSpring,
          marginBottom: 52,
          borderRadius: 68,
          boxShadow:
            "0 30px 90px rgba(0, 0, 0, 0.65), 0 0 0 2px rgba(232, 201, 135, 0.35), 0 0 60px rgba(246, 217, 107, 0.2)",
          overflow: "hidden",
          width: 280,
          height: 280,
        }}
      >
        <Img
          src={staticFile("app-icon.png")}
          style={{ width: "100%", height: "100%", objectFit: "cover" }}
        />
      </div>

      {/* App Name */}
      <div
        style={{
          fontFamily: THEME.fontSans,
          fontSize: 92,
          fontWeight: 800,
          letterSpacing: -2.2,
          color: THEME.cream,
          textAlign: "center",
          opacity: titleSpring,
          transform: `translateY(${interpolate(titleSpring, [0, 1], [36, 0])}px)`,
          textShadow: "0 10px 40px rgba(0,0,0,0.45)",
        }}
      >
        Video{" "}
        <span
          style={{
            background: `linear-gradient(135deg, ${THEME.goldBright} 0%, ${THEME.gold} 55%, ${THEME.bannerTeal} 100%)`,
            WebkitBackgroundClip: "text",
            WebkitTextFillColor: "transparent",
          }}
        >
          Quran
        </span>
      </div>

      {/* Tagline */}
      <div
        style={{
          fontFamily: THEME.fontSans,
          fontSize: 40,
          fontWeight: 500,
          color: THEME.textSecondary,
          textAlign: "center",
          marginTop: 22,
          letterSpacing: 0.4,
          opacity: subSpring,
          transform: `translateY(${interpolate(subSpring, [0, 1], [24, 0])}px)`,
        }}
      >
        Watch. Listen. Share the Quran.
      </div>

      {/* Bismillah calligraphy synced to 0.0s–3.75s opening recitation */}
      <div
        dir="rtl"
        style={{
          fontFamily: THEME.fontArabic,
          fontSize: 48,
          color: THEME.gold,
          marginTop: 44,
          opacity: subSpring,
          textShadow: "0 0 24px rgba(232, 201, 135, 0.38)",
        }}
      >
        بِسْمِ ٱللَّهِ ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ
      </div>

      {/* Live waveform accent */}
      <div
        style={{
          marginTop: 32,
          opacity: subSpring,
        }}
      >
        <Waveform bars={11} height={50} barWidth={8} gap={10} />
      </div>
    </AbsoluteFill>
  );
};
