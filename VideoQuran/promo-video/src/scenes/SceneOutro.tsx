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

export const SceneOutro: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const iconSpring = spring({
    frame,
    fps,
    config: { damping: 14, stiffness: 105 },
  });

  const textSpring = spring({
    frame: frame - 10,
    fps,
    config: { damping: 16, stiffness: 115 },
  });

  const ayahSpring = spring({
    frame: frame - 18,
    fps,
    config: { damping: 16, stiffness: 110 },
  });

  const qrSpring = spring({
    frame: frame - 26,
    fps,
    config: { damping: 15, stiffness: 110 },
  });

  const ctaSpring = spring({
    frame: frame - 36,
    fps,
    config: { damping: 14, stiffness: 120 },
  });

  const shimmerX = interpolate(frame, [44, 118], [-120, 220], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  return (
    <AbsoluteFill
      style={{
        alignItems: "center",
        justifyContent: "center",
        padding: "0 72px",
      }}
    >
      {/* Ambient gold-emerald glow */}
      <div
        style={{
          position: "absolute",
          width: 660,
          height: 660,
          borderRadius: "50%",
          background:
            "radial-gradient(circle, rgba(246, 217, 107, 0.2) 0%, rgba(28, 156, 123, 0.14) 48%, transparent 72%)",
          transform: "translateY(-190px)",
        }}
      />

      {/* App Icon */}
      <div
        style={{
          width: 184,
          height: 184,
          borderRadius: 46,
          overflow: "hidden",
          boxShadow:
            "0 24px 74px rgba(0, 0, 0, 0.65), 0 0 0 2.5px rgba(232, 201, 135, 0.4)",
          marginBottom: 28,
          opacity: iconSpring,
          transform: `scale(${interpolate(iconSpring, [0, 1], [0.75, 1])})`,
        }}
      >
        <Img
          src={staticFile("app-icon.png")}
          style={{ width: "100%", height: "100%", objectFit: "cover" }}
        />
      </div>

      {/* App Title */}
      <div
        style={{
          fontFamily: THEME.fontSans,
          fontSize: 74,
          fontWeight: 800,
          letterSpacing: -2,
          color: THEME.cream,
          textAlign: "center",
          opacity: textSpring,
          transform: `translateY(${interpolate(textSpring, [0, 1], [22, 0])}px)`,
        }}
      >
        Video{" "}
        <span
          style={{
            background: `linear-gradient(135deg, ${THEME.goldBright} 0%, ${THEME.gold} 60%, ${THEME.bannerTeal} 100%)`,
            WebkitBackgroundClip: "text",
            WebkitTextFillColor: "transparent",
          }}
        >
          Quran
        </span>
      </div>

      {/* Closing Reflection Ayah — Surah Ar-Ra'd 13:28 */}
      <div
        style={{
          marginTop: 30,
          marginBottom: 34,
          padding: "26px 38px",
          borderRadius: 32,
          backgroundColor: "rgba(14, 90, 71, 0.18)",
          border: `1.5px solid rgba(232, 201, 135, 0.3)`,
          display: "flex",
          flexDirection: "column",
          alignItems: "center",
          gap: 12,
          maxWidth: 860,
          opacity: ayahSpring,
          transform: `translateY(${interpolate(ayahSpring, [0, 1], [20, 0])}px)`,
        }}
      >
        <div
          dir="rtl"
          style={{
            fontFamily: THEME.fontArabic,
            fontSize: 48,
            lineHeight: 1.55,
            color: THEME.goldBright,
            textAlign: "center",
            textShadow: "0 0 24px rgba(246, 217, 107, 0.35)",
          }}
        >
          أَلَا بِذِكْرِ ٱللَّهِ تَطْمَئِنُّ ٱلْقُلُوبُ
        </div>
        <div
          style={{
            fontFamily: THEME.fontSerif,
            fontSize: 28,
            lineHeight: 1.38,
            color: THEME.cream,
            textAlign: "center",
          }}
        >
          “Verily, in the remembrance of Allah do hearts find rest.”
        </div>
        <div
          style={{
            fontFamily: THEME.fontSans,
            fontSize: 20,
            fontWeight: 700,
            letterSpacing: 1.6,
            textTransform: "uppercase",
            color: THEME.bannerTeal,
          }}
        >
          Surah Ar-Ra'd · 13:28
        </div>
      </div>

      {/* Scannable QR Code Card */}
      <div
        style={{
          display: "flex",
          flexDirection: "column",
          alignItems: "center",
          gap: 16,
          padding: "24px 28px 22px",
          borderRadius: 34,
          backgroundColor: "rgba(18, 36, 30, 0.92)",
          border: `1.5px solid rgba(232, 201, 135, 0.35)`,
          boxShadow: "0 24px 66px rgba(0, 0, 0, 0.55)",
          marginBottom: 34,
          opacity: qrSpring,
          transform: `scale(${interpolate(qrSpring, [0, 1], [0.88, 1])}) translateY(${interpolate(qrSpring, [0, 1], [24, 0])}px)`,
        }}
      >
        <div
          style={{
            width: 248,
            height: 248,
            borderRadius: 22,
            overflow: "hidden",
            backgroundColor: THEME.cream,
            padding: 10,
            boxShadow: "0 8px 28px rgba(0, 0, 0, 0.35)",
          }}
        >
          <Img
            src={staticFile("qr-code.png")}
            style={{ width: "100%", height: "100%", objectFit: "contain" }}
          />
        </div>
        <div
          style={{
            fontFamily: THEME.fontSans,
            fontSize: 21,
            fontWeight: 700,
            letterSpacing: 2.2,
            textTransform: "uppercase",
            color: THEME.gold,
          }}
        >
          Scan to Download
        </div>
      </div>

      {/* CTA Pill */}
      <div
        style={{
          position: "relative",
          overflow: "hidden",
          padding: "20px 48px",
          borderRadius: 999,
          background: `linear-gradient(135deg, ${THEME.emerald} 0%, #14785E 100%)`,
          border: `2px solid ${THEME.gold}`,
          boxShadow:
            "0 20px 60px rgba(14, 90, 71, 0.55), 0 0 36px rgba(232, 201, 135, 0.25)",
          opacity: ctaSpring,
          transform: `scale(${interpolate(ctaSpring, [0, 1], [0.9, 1])})`,
        }}
      >
        <div
          style={{
            position: "absolute",
            top: 0,
            bottom: 0,
            left: `${shimmerX}%`,
            width: 110,
            background:
              "linear-gradient(90deg, transparent, rgba(255,255,255,0.28), transparent)",
            transform: "skewX(-20deg)",
          }}
        />
        <span
          style={{
            position: "relative",
            zIndex: 2,
            fontFamily: THEME.fontSans,
            fontSize: 32,
            fontWeight: 800,
            color: THEME.cream,
            letterSpacing: 0.4,
          }}
        >
          Available on iOS & Android
        </span>
      </div>

      {/* Website URL */}
      <div
        style={{
          marginTop: 24,
          fontFamily: THEME.fontSans,
          fontSize: 29,
          fontWeight: 700,
          letterSpacing: 0.2,
          color: THEME.bannerTeal,
          textAlign: "center",
          opacity: ctaSpring,
          transform: `translateY(${interpolate(ctaSpring, [0, 1], [14, 0])}px)`,
        }}
      >
        https://quran.hisnulmuslimdua.com/
      </div>

      {/* Subtle waveform at very bottom */}
      <div style={{ marginTop: 24, opacity: ctaSpring * 0.8 }}>
        <Waveform bars={7} height={28} barWidth={5} gap={7} />
      </div>
    </AbsoluteFill>
  );
};
