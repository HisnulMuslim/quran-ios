import React from "react";
import {
  AbsoluteFill,
  Audio,
  Img,
  interpolate,
  Sequence,
  spring,
  staticFile,
  useCurrentFrame,
  useVideoConfig,
} from "remotion";
import { AmbientBackground } from "./components/Background";
import { PhoneFrame } from "./components/PhoneFrame";
import { SceneIntro } from "./scenes/SceneIntro";
import { SceneOutro } from "./scenes/SceneOutro";
import { THEME } from "./theme";

const FONT_CSS = `
@font-face {
  font-family: "UthmanicHafs";
  src: url("${staticFile("uthmanic-hafs.ttf")}") format("truetype");
  font-weight: normal;
  font-style: normal;
  font-display: block;
}
`;

// Scene 2: Real "Today" Dashboard Screenshot (Prayer Times, Khatmah Plan, Streak, Continue Reading)
const SceneRealToday: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const enter = spring({ frame, fps, config: { damping: 16, stiffness: 105 } });
  const phoneSpring = spring({
    frame: frame - 5,
    fps,
    config: { damping: 15, stiffness: 92 },
  });
  const fadeOut = interpolate(frame, [194, 210], [1, 0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  const pills = [
    "Prayer Times & Hijri",
    "5-Salah Khatmah Plan",
    "Daily Streak",
  ];
  const floatY = Math.sin(frame / 22) * 6;
  const tilt = interpolate(phoneSpring, [0, 1], [5, -1.2]);

  return (
    <AbsoluteFill
      style={{
        alignItems: "center",
        justifyContent: "flex-start",
        paddingTop: 120,
        opacity: enter * fadeOut,
      }}
    >
      <div
        style={{
          padding: "11px 26px",
          borderRadius: 999,
          backgroundColor: "rgba(232, 201, 135, 0.14)",
          border: `1.5px solid rgba(232, 201, 135, 0.35)`,
          color: THEME.goldBright,
          fontFamily: THEME.fontSans,
          fontSize: 25,
          fontWeight: 700,
          letterSpacing: 2.4,
          textTransform: "uppercase",
          marginBottom: 20,
        }}
      >
        Your Daily Dashboard
      </div>

      <div
        style={{
          fontFamily: THEME.fontSans,
          fontSize: 60,
          fontWeight: 800,
          color: THEME.cream,
          textAlign: "center",
          lineHeight: 1.12,
          letterSpacing: -1.5,
          padding: "0 64px",
          marginBottom: 26,
        }}
      >
        Prayer times, <span style={{ color: THEME.goldBright }}>Khatmah</span> &
        streaks
      </div>

      {/* Feature highlight chips */}
      <div
        style={{
          display: "flex",
          gap: 14,
          marginBottom: 34,
          flexWrap: "wrap",
          justifyContent: "center",
        }}
      >
        {pills.map((label, i) => {
          const s = spring({
            frame: frame - 14 - i * 8,
            fps,
            config: { damping: 14, stiffness: 130 },
          });
          return (
            <div
              key={label}
              style={{
                padding: "10px 22px",
                borderRadius: 999,
                backgroundColor: "rgba(14, 90, 71, 0.32)",
                border: `1px solid rgba(111, 211, 193, 0.35)`,
                color: THEME.cream,
                fontFamily: THEME.fontSans,
                fontSize: 22,
                fontWeight: 700,
                opacity: s,
                transform: `translateY(${interpolate(s, [0, 1], [16, 0])}px)`,
              }}
            >
              ✓ {label}
            </div>
          );
        })}
      </div>

      {/* Real Simulator Screenshot in iPhone Frame */}
      <div
        style={{
          transform: `translateY(${interpolate(phoneSpring, [0, 1], [120, 0]) + floatY}px) scale(${interpolate(phoneSpring, [0, 1], [0.9, 1])}) rotate(${tilt}deg)`,
          opacity: phoneSpring,
        }}
      >
        <PhoneFrame width={570} height={1190}>
          <Img
            src={staticFile("real-today.png")}
            style={{
              width: "100%",
              height: "100%",
              objectFit: "cover",
              objectPosition: "top center",
            }}
          />
        </PhoneFrame>
      </div>
    </AbsoluteFill>
  );
};

// Scene 3: Real Dark Reader Screenshot (Bands, Video Mode, Reciters, Repeat, Share as Image/Video)
const SceneRealReader: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const enter = spring({ frame, fps, config: { damping: 16, stiffness: 105 } });
  const phoneSpring = spring({
    frame: frame - 5,
    fps,
    config: { damping: 15, stiffness: 92 },
  });
  const fadeOut = interpolate(frame, [196, 212], [1, 0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  const pills = ["Band Reader", "Hifz Repeat", "Share as Video"];
  const floatY = Math.sin(frame / 22) * 6;
  const tilt = interpolate(phoneSpring, [0, 1], [-5, 1.2]);

  return (
    <AbsoluteFill
      style={{
        alignItems: "center",
        justifyContent: "flex-start",
        paddingTop: 120,
        opacity: enter * fadeOut,
      }}
    >
      <div
        style={{
          padding: "11px 26px",
          borderRadius: 999,
          backgroundColor: "rgba(28, 156, 123, 0.16)",
          border: `1.5px solid rgba(111, 211, 193, 0.35)`,
          color: THEME.bannerTeal,
          fontFamily: THEME.fontSans,
          fontSize: 25,
          fontWeight: 700,
          letterSpacing: 2.4,
          textTransform: "uppercase",
          marginBottom: 20,
        }}
      >
        Built for Deep Reflection
      </div>

      <div
        style={{
          fontFamily: THEME.fontSans,
          fontSize: 60,
          fontWeight: 800,
          color: THEME.cream,
          textAlign: "center",
          lineHeight: 1.12,
          letterSpacing: -1.5,
          padding: "0 64px",
          marginBottom: 26,
        }}
      >
        Read, memorize &{" "}
        <span style={{ color: THEME.bannerTeal }}>share in one tap</span>
      </div>

      <div
        style={{
          display: "flex",
          gap: 14,
          marginBottom: 34,
          flexWrap: "wrap",
          justifyContent: "center",
        }}
      >
        {pills.map((label, i) => {
          const s = spring({
            frame: frame - 14 - i * 8,
            fps,
            config: { damping: 14, stiffness: 130 },
          });
          return (
            <div
              key={label}
              style={{
                padding: "10px 22px",
                borderRadius: 999,
                backgroundColor: "rgba(232, 201, 135, 0.14)",
                border: `1px solid rgba(232, 201, 135, 0.35)`,
                color: THEME.goldBright,
                fontFamily: THEME.fontSans,
                fontSize: 22,
                fontWeight: 700,
                opacity: s,
                transform: `translateY(${interpolate(s, [0, 1], [16, 0])}px)`,
              }}
            >
              ✦ {label}
            </div>
          );
        })}
      </div>

      <div
        style={{
          transform: `translateY(${interpolate(phoneSpring, [0, 1], [120, 0]) + floatY}px) scale(${interpolate(phoneSpring, [0, 1], [0.9, 1])}) rotate(${tilt}deg)`,
          opacity: phoneSpring,
        }}
      >
        <PhoneFrame width={570} height={1190}>
          <Img
            src={staticFile("real-reader.png")}
            style={{
              width: "100%",
              height: "100%",
              objectFit: "cover",
              objectPosition: "top center",
            }}
          />
        </PhoneFrame>
      </div>
    </AbsoluteFill>
  );
};

// Scene 4: All Other Powerhouse Features Grid
const MORE_FEATURES = [
  {
    icon: "▶",
    title: "For You Video Reels",
    desc: "Daily curated Quran video reels with word-by-word highlighting",
    accent: THEME.bannerTeal,
  },
  {
    icon: "▦",
    title: "My Videos Studio",
    desc: "Export HD Quran videos & images ready for Reels, Stories & WhatsApp",
    accent: THEME.goldBright,
  },
  {
    icon: "↻",
    title: "Hifz & Repeat Mode",
    desc: "Loop any ayah range, adjust speed & bookmark with custom tags",
    accent: THEME.bannerTeal,
  },
  {
    icon: "☾",
    title: "Night Playlist & Friday Kahf",
    desc: "Al-Mulk, As-Sajdah, Ayat al-Kursi, Three Quls & Jumu'ah reminders",
    accent: THEME.goldBright,
  },
  {
    icon: "↓",
    title: "Offline Reciters & 9+ Languages",
    desc: "Download your favorite Qaris & read in English, Urdu, Malayalam, Tamil & more",
    accent: THEME.bannerTeal,
  },
  {
    icon: "❖",
    title: "Home Screen Widgets & Mushaf",
    desc: "Classic Mushaf pages, Reading Journal & daily verse widgets",
    accent: THEME.goldBright,
  },
];

const SceneAllFeatures: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const enter = spring({ frame, fps, config: { damping: 16, stiffness: 105 } });
  const fadeOut = interpolate(frame, [268, 285], [1, 0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  return (
    <AbsoluteFill
      style={{
        alignItems: "center",
        justifyContent: "center",
        padding: "0 58px",
        opacity: enter * fadeOut,
      }}
    >
      <div
        style={{
          padding: "11px 26px",
          borderRadius: 999,
          backgroundColor: "rgba(28, 156, 123, 0.16)",
          border: `1.5px solid rgba(111, 211, 193, 0.35)`,
          color: THEME.bannerTeal,
          fontFamily: THEME.fontSans,
          fontSize: 25,
          fontWeight: 700,
          letterSpacing: 2.4,
          textTransform: "uppercase",
          marginBottom: 22,
        }}
      >
        All-in-One Quran App
      </div>

      <div
        style={{
          fontFamily: THEME.fontSans,
          fontSize: 62,
          fontWeight: 800,
          color: THEME.cream,
          textAlign: "center",
          lineHeight: 1.12,
          letterSpacing: -1.5,
          marginBottom: 44,
        }}
      >
        Everything in <span style={{ color: THEME.goldBright }}>one place</span>
      </div>

      {/* 2-column × 3-row feature grid */}
      <div
        style={{
          display: "grid",
          gridTemplateColumns: "1fr 1fr",
          gap: 24,
          width: "100%",
          maxWidth: 940,
        }}
      >
        {MORE_FEATURES.map((feat, i) => {
          const cardSpring = spring({
            frame: frame - 8 - i * 7,
            fps,
            config: { damping: 15, stiffness: 120 },
          });
          return (
            <div
              key={feat.title}
              style={{
                background:
                  "linear-gradient(145deg, rgba(18, 38, 32, 0.94) 0%, rgba(11, 23, 19, 0.96) 100%)",
                border: `1.5px solid ${i % 2 === 0 ? THEME.strokeSubtle : THEME.stroke}`,
                borderRadius: 30,
                padding: "30px 28px",
                boxShadow: "0 18px 46px rgba(0, 0, 0, 0.42)",
                opacity: cardSpring,
                transform: `translateY(${interpolate(cardSpring, [0, 1], [34, 0])}px)`,
              }}
            >
              <div
                style={{
                  width: 52,
                  height: 52,
                  borderRadius: 15,
                  backgroundColor: "rgba(255, 255, 255, 0.06)",
                  border: `1px solid ${feat.accent}55`,
                  display: "flex",
                  alignItems: "center",
                  justifyContent: "center",
                  fontSize: 26,
                  color: feat.accent,
                  marginBottom: 16,
                }}
              >
                {feat.icon}
              </div>
              <div
                style={{
                  fontFamily: THEME.fontSans,
                  fontSize: 28,
                  fontWeight: 800,
                  color: THEME.cream,
                  lineHeight: 1.2,
                  marginBottom: 10,
                }}
              >
                {feat.title}
              </div>
              <div
                style={{
                  fontFamily: THEME.fontSans,
                  fontSize: 21,
                  lineHeight: 1.4,
                  color: THEME.textSecondary,
                }}
              >
                {feat.desc}
              </div>
            </div>
          );
        })}
      </div>
    </AbsoluteFill>
  );
};

export const VideoQuranFeaturesPromo: React.FC = () => {
  return (
    <AbsoluteFill>
      <style>{FONT_CSS}</style>
      <AmbientBackground />

      {/* Complete Surah Al-Qadr (097.mp3, 0.00s – 32.99s) by Sheikh Idrees Abkar */}
      <Audio
        src={staticFile("idrees_abkar_097.mp3")}
        startFrom={0}
        volume={(f) =>
          interpolate(f, [0, 12, 965, 990], [0, 0.94, 0.94, 0], {
            extrapolateLeft: "clamp",
            extrapolateRight: "clamp",
          })
        }
      />

      {/* Scene 1: Brand Hook + Bismillah (0.0s – 3.90s) */}
      <Sequence from={0} durationInFrames={118}>
        <SceneIntro />
      </Sequence>

      {/* Scene 2: Real "Today" Dashboard Screenshot (3.70s – 10.70s) */}
      <Sequence from={110} durationInFrames={210}>
        <SceneRealToday />
      </Sequence>

      {/* Scene 3: Real Dark Reader Screenshot (10.40s – 17.50s) */}
      <Sequence from={312} durationInFrames={212}>
        <SceneRealReader />
      </Sequence>

      {/* Scene 4: Extended All-in-One Features Grid — 9.5 full seconds! (17.20s – 26.70s) */}
      <Sequence from={516} durationInFrames={285}>
        <SceneAllFeatures />
      </Sequence>

      {/* Scene 5: Closing QR Code + Ar-Ra'd 13:28 + Full URL (26.40s – 35.00s) */}
      <Sequence from={792} durationInFrames={258}>
        <SceneOutro />
      </Sequence>
    </AbsoluteFill>
  );
};
