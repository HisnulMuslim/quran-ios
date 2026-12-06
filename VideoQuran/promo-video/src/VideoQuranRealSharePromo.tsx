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
import { Waveform } from "./components/Waveform";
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

// Exact ayah timings from abdulaziz_zahrani.db for Surah An-Nas (114:1–6)
const AN_NAS = [
  {
    ayah: 1,
    startMs: 0,
    endMs: 12777,
    ar: "قُلْ أَعُوذُ بِرَبِّ ٱلنَّاسِ",
    rosette: "١",
    en: "Say, “I seek refuge in the Lord of mankind,”",
  },
  {
    ayah: 2,
    startMs: 12777,
    endMs: 16020,
    ar: "مَلِكِ ٱلنَّاسِ",
    rosette: "٢",
    en: "“The Sovereign of mankind,”",
  },
  {
    ayah: 3,
    startMs: 16020,
    endMs: 19327,
    ar: "إِلَـٰهِ ٱلنَّاسِ",
    rosette: "٣",
    en: "“The God of mankind,”",
  },
  {
    ayah: 4,
    startMs: 19327,
    endMs: 25105,
    ar: "مِن شَرِّ ٱلْوَسْوَاسِ ٱلْخَنَّاسِ",
    rosette: "٤",
    en: "“From the evil of the retreating whisperer,”",
  },
  {
    ayah: 5,
    startMs: 25105,
    endMs: 30659,
    ar: "ٱلَّذِى يُوَسْوِسُ فِى صُدُورِ ٱلنَّاسِ",
    rosette: "٥",
    en: "“Who whispers into the breasts of mankind,”",
  },
  {
    ayah: 6,
    startMs: 30659,
    endMs: 38497,
    ar: "مِنَ ٱلْجِنَّةِ وَٱلنَّاسِ",
    rosette: "٦",
    en: "“From among the jinn and mankind.”",
  },
];

// Scene 1: Brand Hook + Bismillah (0.0s – 4.0s, 120 frames)
const SceneZahraniIntro: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const iconSpring = spring({ frame: frame - 3, fps, config: { damping: 14, stiffness: 110 } });
  const titleSpring = spring({ frame: frame - 16, fps, config: { damping: 16, stiffness: 120 } });
  const subSpring = spring({ frame: frame - 30, fps, config: { damping: 18, stiffness: 110 } });
  const fadeOut = interpolate(frame, [104, 120], [1, 0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  return (
    <AbsoluteFill
      style={{
        alignItems: "center",
        justifyContent: "center",
        padding: "0 76px",
        opacity: fadeOut,
      }}
    >
      <div
        style={{
          width: 230,
          height: 230,
          borderRadius: 56,
          overflow: "hidden",
          boxShadow:
            "0 28px 84px rgba(0,0,0,0.65), 0 0 0 2.5px rgba(232, 201, 135, 0.4)",
          marginBottom: 42,
          opacity: iconSpring,
          transform: `scale(${interpolate(iconSpring, [0, 1], [0.7, 1])})`,
        }}
      >
        <Img
          src={staticFile("app-icon.png")}
          style={{ width: "100%", height: "100%", objectFit: "cover" }}
        />
      </div>

      <div
        style={{
          padding: "11px 26px",
          borderRadius: 999,
          backgroundColor: "rgba(28, 156, 123, 0.18)",
          border: `1.5px solid rgba(111, 211, 193, 0.4)`,
          color: THEME.bannerTeal,
          fontFamily: THEME.fontSans,
          fontSize: 25,
          fontWeight: 700,
          letterSpacing: 2.4,
          textTransform: "uppercase",
          marginBottom: 24,
          opacity: titleSpring,
        }}
      >
        Share as Video
      </div>

      <div
        style={{
          fontFamily: THEME.fontSans,
          fontSize: 70,
          fontWeight: 800,
          color: THEME.cream,
          textAlign: "center",
          lineHeight: 1.12,
          letterSpacing: -1.8,
          opacity: titleSpring,
          transform: `translateY(${interpolate(titleSpring, [0, 1], [28, 0])}px)`,
        }}
      >
        Turn any Ayah into a{" "}
        <span style={{ color: THEME.goldBright }}>Quran Video</span>
      </div>

      <div
        dir="rtl"
        style={{
          fontFamily: THEME.fontArabic,
          fontSize: 48,
          color: THEME.gold,
          marginTop: 36,
          opacity: subSpring,
          textShadow: "0 0 24px rgba(232, 201, 135, 0.35)",
        }}
      >
        بِسْمِ ٱللَّهِ ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ
      </div>

      <div style={{ marginTop: 28, opacity: subSpring }}>
        <Waveform bars={9} height={44} barWidth={7} gap={9} />
      </div>
    </AbsoluteFill>
  );
};

// Scene 2: Step 1 — Band Reader synced to 114:1 & 114:2 + "Share as Video" button (frames 114–480)
const SceneStep1AnNasReader: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const audioMs = ((114 + frame) / fps) * 1000;

  const enter = spring({ frame, fps, config: { damping: 16, stiffness: 105 } });
  const phoneSpring = spring({ frame: frame - 5, fps, config: { damping: 15, stiffness: 92 } });
  const fadeOut = interpolate(frame, [350, 366], [1, 0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  const activeAyah = audioMs >= AN_NAS[1].startMs ? 2 : 1;
  const highlightShareBtn = frame >= 245;
  const btnPulse = highlightShareBtn ? 1 + 0.04 * Math.sin((frame - 245) * 0.25) : 1;
  const floatY = Math.sin(frame / 24) * 6;

  return (
    <AbsoluteFill
      style={{
        alignItems: "center",
        justifyContent: "flex-start",
        paddingTop: 125,
        opacity: enter * fadeOut,
      }}
    >
      <div
        style={{
          padding: "11px 28px",
          borderRadius: 999,
          backgroundColor: "rgba(232, 201, 135, 0.14)",
          border: `1.5px solid rgba(232, 201, 135, 0.38)`,
          color: THEME.goldBright,
          fontFamily: THEME.fontSans,
          fontSize: 25,
          fontWeight: 800,
          letterSpacing: 2.4,
          textTransform: "uppercase",
          marginBottom: 20,
        }}
      >
        Step 1 · From Any Surah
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
          padding: "0 60px",
          marginBottom: 38,
        }}
      >
        Tap <span style={{ color: THEME.bannerTeal }}>Share as Video</span>
      </div>

      <div
        style={{
          transform: `translateY(${interpolate(phoneSpring, [0, 1], [120, 0]) + floatY}px) scale(${interpolate(phoneSpring, [0, 1], [0.9, 1])})`,
          opacity: phoneSpring,
        }}
      >
        <PhoneFrame width={580} height={1200}>
          <div
            style={{
              width: "100%",
              height: "100%",
              backgroundColor: "#101212",
              display: "flex",
              flexDirection: "column",
              justifyContent: "space-between",
              paddingTop: 72,
              paddingBottom: 30,
            }}
          >
            <div>
              {/* Surah An-Nas Ornamental Banner */}
              <div
                style={{
                  margin: "0 20px 16px",
                  borderRadius: 18,
                  padding: "16px 22px",
                  background:
                    "linear-gradient(135deg, rgba(14, 90, 71, 0.5) 0%, rgba(16, 40, 34, 0.92) 100%)",
                  border: `1.5px solid rgba(111, 211, 193, 0.45)`,
                  display: "flex",
                  justifyContent: "space-between",
                  alignItems: "center",
                }}
              >
                <div>
                  <div
                    style={{
                      fontFamily: THEME.fontSans,
                      fontSize: 25,
                      fontWeight: 800,
                      color: THEME.bannerTeal,
                    }}
                  >
                    Surah An-Nas
                  </div>
                  <div
                    style={{
                      fontFamily: THEME.fontSans,
                      fontSize: 17,
                      color: THEME.textSecondary,
                      marginTop: 3,
                    }}
                  >
                    Meccan · 6 Ayahs · Juz 30
                  </div>
                </div>
                <div
                  dir="rtl"
                  style={{
                    fontFamily: THEME.fontArabic,
                    fontSize: 38,
                    color: THEME.goldBright,
                  }}
                >
                  الناس
                </div>
              </div>

              {/* Edge-to-Edge Bands (114:1, 114:2, 114:3) */}
              {AN_NAS.slice(0, 3).map((item, idx) => {
                const isActive = item.ayah === activeAyah;
                return (
                  <div
                    key={item.ayah}
                    style={{
                      padding: "22px 28px",
                      backgroundColor: isActive
                        ? "rgba(28, 156, 123, 0.16)"
                        : idx % 2 === 1
                        ? "rgba(255,255,255,0.04)"
                        : "transparent",
                      borderTop: "1px solid rgba(255,255,255,0.06)",
                      position: "relative",
                    }}
                  >
                    {isActive && (
                      <div
                        style={{
                          position: "absolute",
                          left: 0,
                          top: 0,
                          bottom: 0,
                          width: 5,
                          background: `linear-gradient(180deg, ${THEME.bannerTeal}, ${THEME.goldBright})`,
                        }}
                      />
                    )}
                    <div
                      style={{
                        display: "flex",
                        justifyContent: "space-between",
                        marginBottom: 10,
                      }}
                    >
                      <span
                        style={{
                          fontFamily: THEME.fontSans,
                          fontSize: 17,
                          fontWeight: 700,
                          color: isActive ? THEME.goldBright : THEME.textSecondary,
                        }}
                      >
                        114:{item.ayah}
                      </span>
                      {isActive && (
                        <span
                          style={{
                            fontFamily: THEME.fontSans,
                            fontSize: 16,
                            fontWeight: 700,
                            color: THEME.bannerTeal,
                          }}
                        >
                          ● Reciting
                        </span>
                      )}
                    </div>
                    <div
                      dir="rtl"
                      style={{
                        fontFamily: THEME.fontArabic,
                        fontSize: 48,
                        lineHeight: 1.65,
                        color: isActive ? THEME.goldBright : THEME.cream,
                        textShadow: isActive
                          ? "0 0 22px rgba(246, 217, 107, 0.45)"
                          : "none",
                        marginBottom: 8,
                      }}
                    >
                      {item.ar}{" "}
                      <span style={{ color: THEME.gold, fontSize: 42 }}>
                        {item.rosette}
                      </span>
                    </div>
                    <div
                      style={{
                        fontFamily: THEME.fontSans,
                        fontSize: 20,
                        color: isActive
                          ? "rgba(246, 244, 238, 0.92)"
                          : THEME.textSecondary,
                      }}
                    >
                      {item.en}
                    </div>
                  </div>
                );
              })}
            </div>

            {/* Real App Bottom Action Bar */}
            <div style={{ padding: "0 18px", display: "flex", flexDirection: "column", gap: 12 }}>
              <div style={{ display: "flex", gap: 10 }}>
                <div
                  style={{
                    flex: 1,
                    padding: "13px 10px",
                    borderRadius: 14,
                    backgroundColor: "#1D2020",
                    border: "1px solid rgba(255,255,255,0.1)",
                    textAlign: "center",
                    fontFamily: THEME.fontSans,
                    fontSize: 18,
                    fontWeight: 700,
                    color: THEME.cream,
                  }}
                >
                  ▶ Play 114:1
                </div>
                <div
                  style={{
                    flex: 0.9,
                    padding: "13px 10px",
                    borderRadius: 14,
                    backgroundColor: "#1D2020",
                    border: "1px solid rgba(255,255,255,0.1)",
                    textAlign: "center",
                    fontFamily: THEME.fontSans,
                    fontSize: 18,
                    fontWeight: 700,
                    color: THEME.cream,
                  }}
                >
                  ▤ Video
                </div>
                <div
                  style={{
                    flex: 1.35,
                    padding: "13px 10px",
                    borderRadius: 14,
                    backgroundColor: "#1D2020",
                    border: "1px solid rgba(255,255,255,0.1)",
                    textAlign: "center",
                    fontFamily: THEME.fontSans,
                    fontSize: 17,
                    fontWeight: 700,
                    color: THEME.bannerTeal,
                  }}
                >
                  Abdulaziz... ⌄
                </div>
              </div>

              <div style={{ display: "flex", gap: 10 }}>
                <div
                  style={{
                    flex: 1,
                    padding: "16px 12px",
                    borderRadius: 16,
                    backgroundColor: "#1D2020",
                    border: "1px solid rgba(255,255,255,0.1)",
                    textAlign: "center",
                    fontFamily: THEME.fontSans,
                    fontSize: 20,
                    fontWeight: 700,
                    color: THEME.cream,
                  }}
                >
                  Share as Image
                </div>
                <div
                  style={{
                    flex: 1,
                    padding: "16px 12px",
                    borderRadius: 16,
                    background: `linear-gradient(135deg, ${THEME.emerald} 0%, #178B6B 100%)`,
                    border: highlightShareBtn
                      ? `3.5px solid ${THEME.goldBright}`
                      : "1.5px solid rgba(111, 211, 193, 0.5)",
                    boxShadow: highlightShareBtn
                      ? "0 0 32px rgba(246, 217, 107, 0.8)"
                      : "none",
                    textAlign: "center",
                    fontFamily: THEME.fontSans,
                    fontSize: 20,
                    fontWeight: 800,
                    color: THEME.cream,
                    transform: `scale(${btnPulse})`,
                  }}
                >
                  ▤ Share as Video
                </div>
              </div>
            </div>
          </div>
        </PhoneFrame>
      </div>
    </AbsoluteFill>
  );
};

// Scene 3: Step 2 — Full-Screen Video Mode synced to 114:3 & 114:4 (frames 474–756)
const STARS = Array.from({ length: 36 }, (_, i) => ({
  x: ((i * 73.1) % 94) + 3,
  y: ((i * 41.7) % 72) + 8,
  r: 1.5 + (i % 3) * 1.1,
  phase: i * 0.7,
}));

const SceneStep2AnNasVideoMode: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const audioMs = ((474 + frame) / fps) * 1000;

  const enter = spring({ frame, fps, config: { damping: 16, stiffness: 105 } });
  const phoneSpring = spring({ frame: frame - 5, fps, config: { damping: 15, stiffness: 92 } });
  const fadeOut = interpolate(frame, [266, 282], [1, 0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  const isAyah4 = audioMs >= AN_NAS[3].startMs;
  const current = isAyah4 ? AN_NAS[3] : AN_NAS[2];
  const highlightShareIcon = frame >= 165;
  const sharePulse = highlightShareIcon ? 1 + 0.08 * Math.sin((frame - 165) * 0.25) : 1;
  const floatY = Math.sin(frame / 22) * 6;

  return (
    <AbsoluteFill
      style={{
        alignItems: "center",
        justifyContent: "flex-start",
        paddingTop: 125,
        opacity: enter * fadeOut,
      }}
    >
      <div
        style={{
          padding: "11px 28px",
          borderRadius: 999,
          backgroundColor: "rgba(28, 156, 123, 0.18)",
          border: `1.5px solid rgba(111, 211, 193, 0.4)`,
          color: THEME.bannerTeal,
          fontFamily: THEME.fontSans,
          fontSize: 25,
          fontWeight: 800,
          letterSpacing: 2.4,
          textTransform: "uppercase",
          marginBottom: 20,
        }}
      >
        Step 2 · Or From Video Mode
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
          padding: "0 60px",
          marginBottom: 38,
        }}
      >
        Watch & share <span style={{ color: THEME.goldBright }}>full-screen</span>
      </div>

      <div
        style={{
          transform: `translateY(${interpolate(phoneSpring, [0, 1], [120, 0]) + floatY}px) scale(${interpolate(phoneSpring, [0, 1], [0.9, 1])})`,
          opacity: phoneSpring,
        }}
      >
        <PhoneFrame width={580} height={1200}>
          <div
            style={{
              width: "100%",
              height: "100%",
              background:
                "radial-gradient(ellipse 100% 70% at 50% 42%, #0D1F15 0%, #060D09 65%, #030604 100%)",
              display: "flex",
              flexDirection: "column",
              justifyContent: "space-between",
              padding: "76px 26px 36px",
              position: "relative",
            }}
          >
            {/* Subtle starry night sky matching Video Mode */}
            {STARS.map((s, idx) => (
              <div
                key={idx}
                style={{
                  position: "absolute",
                  left: `${s.x}%`,
                  top: `${s.y}%`,
                  width: s.r * 2,
                  height: s.r * 2,
                  borderRadius: "50%",
                  backgroundColor: "#E8F5EC",
                  opacity: 0.25 + 0.35 * Math.abs(Math.sin(frame * 0.05 + s.phase)),
                }}
              />
            ))}

            {/* Top Video Mode Toolbar */}
            <div style={{ display: "flex", flexDirection: "column", gap: 14, zIndex: 2 }}>
              <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between" }}>
                <div
                  style={{
                    padding: "10px 18px",
                    borderRadius: 999,
                    backgroundColor: "rgba(255,255,255,0.08)",
                    border: "1px solid rgba(255,255,255,0.12)",
                    color: THEME.cream,
                    fontFamily: THEME.fontSans,
                  }}
                >
                  <div style={{ fontSize: 20, fontWeight: 700 }}>114. An-Nas ⌄</div>
                  <div style={{ fontSize: 14, color: THEME.textSecondary }}>
                    Ayah {current.ayah} / 6 · p. 604
                  </div>
                </div>

                {/* Top-right Share Button */}
                <div
                  style={{
                    width: 56,
                    height: 56,
                    borderRadius: "50%",
                    backgroundColor: "#148766",
                    border: highlightShareIcon
                      ? `4px solid ${THEME.goldBright}`
                      : "1.5px solid rgba(111,211,193,0.45)",
                    boxShadow: highlightShareIcon
                      ? "0 0 28px rgba(246, 217, 107, 0.9)"
                      : "none",
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "center",
                    fontSize: 26,
                    color: THEME.cream,
                    transform: `scale(${sharePulse})`,
                  }}
                >
                  ↑
                </div>
              </div>

              {/* Silent / Audio toggle */}
              <div style={{ display: "flex", justifyContent: "center" }}>
                <div
                  style={{
                    display: "flex",
                    padding: 4,
                    borderRadius: 999,
                    backgroundColor: "rgba(0,0,0,0.45)",
                    border: "1px solid rgba(255,255,255,0.12)",
                  }}
                >
                  <span
                    style={{
                      padding: "6px 18px",
                      fontFamily: THEME.fontSans,
                      fontSize: 17,
                      color: THEME.textSecondary,
                    }}
                  >
                    Silent
                  </span>
                  <span
                    style={{
                      padding: "6px 20px",
                      borderRadius: 999,
                      backgroundColor: "#147A5E",
                      fontFamily: THEME.fontSans,
                      fontSize: 17,
                      fontWeight: 700,
                      color: THEME.cream,
                    }}
                  >
                    🔊 Audio
                  </span>
                </div>
              </div>
            </div>

            {/* Center Synced Ayah */}
            <div
              style={{
                display: "flex",
                flexDirection: "column",
                alignItems: "center",
                gap: 28,
                zIndex: 2,
                padding: "0 14px",
              }}
            >
              <div
                dir="rtl"
                style={{
                  fontFamily: THEME.fontArabic,
                  fontSize: 66,
                  lineHeight: 1.7,
                  color: THEME.cream,
                  textAlign: "center",
                  textShadow: "0 4px 28px rgba(0,0,0,0.65)",
                }}
              >
                {current.ar}{" "}
                <span style={{ color: THEME.goldBright, fontSize: 58 }}>
                  {current.rosette}
                </span>
              </div>
              <div
                style={{
                  fontFamily: THEME.fontSerif,
                  fontSize: 30,
                  lineHeight: 1.45,
                  color: "rgba(246, 244, 238, 0.88)",
                  textAlign: "center",
                }}
              >
                {current.en}
              </div>
            </div>

            {/* Bottom Video Mode Controls matching real app */}
            <div
              style={{
                zIndex: 2,
                borderRadius: 28,
                backgroundColor: "rgba(10, 14, 12, 0.82)",
                border: "1px solid rgba(255,255,255,0.1)",
                padding: "20px 20px 18px",
                display: "flex",
                flexDirection: "column",
                gap: 18,
              }}
            >
              <div style={{ display: "flex", alignItems: "center", justifyContent: "space-around" }}>
                <span style={{ fontSize: 24, color: THEME.textSecondary }}>↻</span>
                <span style={{ fontSize: 26, color: THEME.cream }}>⏮</span>
                <div
                  style={{
                    width: 64,
                    height: 64,
                    borderRadius: "50%",
                    backgroundColor: "#147A5E",
                    border: `2px solid ${THEME.bannerTeal}`,
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "center",
                    fontSize: 26,
                    color: THEME.cream,
                  }}
                >
                  ❚❚
                </div>
                <span style={{ fontSize: 26, color: THEME.cream }}>⏭</span>
                <span style={{ fontSize: 24, color: THEME.textSecondary }}>☾</span>
              </div>

              <div
                style={{
                  display: "flex",
                  justifyContent: "space-between",
                  alignItems: "center",
                  borderTop: "1px solid rgba(255,255,255,0.08)",
                  paddingTop: 14,
                  fontFamily: THEME.fontSans,
                  fontSize: 16,
                  color: THEME.cream,
                }}
              >
                <span style={{ color: THEME.bannerTeal, fontWeight: 700 }}>
                  Abdulaziz Az-Zahrani
                </span>
                <span>EN</span>
                <span>Background</span>
                <span
                  style={{
                    padding: "4px 12px",
                    borderRadius: 999,
                    backgroundColor: "rgba(255,255,255,0.08)",
                  }}
                >
                  − 24 +
                </span>
              </div>
            </div>
          </div>
        </PhoneFrame>
      </div>
    </AbsoluteFill>
  );
};

// Scene 4: Step 3 — Share Ayah Video Studio synced to 114:5 & 114:6 (frames 750–1056)
const STUDIO_BACKDROPS = [
  {
    name: "Golden Dusk",
    bg: "linear-gradient(180deg, #3B2D38 0%, #523A2E 42%, #1D252C 78%, #0E151B 100%)",
    swatch: "#D49B42",
  },
  {
    name: "Twilight Blue",
    bg: "linear-gradient(180deg, #1B3B6B 0%, #112445 55%, #091326 100%)",
    swatch: "#4A8CE0",
  },
  {
    name: "Misty Night",
    bg: "linear-gradient(180deg, #102B20 0%, #091A13 55%, #040B08 100%)",
    swatch: "#1B5E44",
  },
];

const SceneStep3AnNasStudio: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const audioMs = ((750 + frame) / fps) * 1000;

  const enter = spring({ frame, fps, config: { damping: 16, stiffness: 105 } });
  const phoneSpring = spring({ frame: frame - 5, fps, config: { damping: 15, stiffness: 92 } });
  const fadeOut = interpolate(frame, [290, 306], [1, 0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  const isAyah6 = audioMs >= AN_NAS[5].startMs;
  const current = isAyah6 ? AN_NAS[5] : AN_NAS[4];
  const bgIdx = frame < 95 ? 0 : frame < 190 ? 1 : 2;
  const activeBg = STUDIO_BACKDROPS[bgIdx];

  const highlightExport = frame >= 185;
  const exportPulse = highlightExport ? 1 + 0.04 * Math.sin((frame - 185) * 0.25) : 1;
  const floatY = Math.sin(frame / 22) * 6;

  return (
    <AbsoluteFill
      style={{
        alignItems: "center",
        justifyContent: "flex-start",
        paddingTop: 125,
        opacity: enter * fadeOut,
      }}
    >
      <div
        style={{
          padding: "11px 28px",
          borderRadius: 999,
          backgroundColor: "rgba(232, 201, 135, 0.14)",
          border: `1.5px solid rgba(232, 201, 135, 0.38)`,
          color: THEME.goldBright,
          fontFamily: THEME.fontSans,
          fontSize: 25,
          fontWeight: 800,
          letterSpacing: 2.4,
          textTransform: "uppercase",
          marginBottom: 20,
        }}
      >
        Step 3 · Share Ayah Video Studio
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
          padding: "0 60px",
          marginBottom: 38,
        }}
      >
        Style & <span style={{ color: THEME.bannerTeal }}>Export MP4</span>
      </div>

      <div
        style={{
          transform: `translateY(${interpolate(phoneSpring, [0, 1], [120, 0]) + floatY}px) scale(${interpolate(phoneSpring, [0, 1], [0.9, 1])})`,
          opacity: phoneSpring,
        }}
      >
        <PhoneFrame width={580} height={1200}>
          <div
            style={{
              width: "100%",
              height: "100%",
              backgroundColor: "#141616",
              display: "flex",
              flexDirection: "column",
              justifyContent: "space-between",
              padding: "70px 24px 30px",
            }}
          >
            {/* Header */}
            <div
              style={{
                display: "flex",
                justifyContent: "space-between",
                alignItems: "center",
                fontFamily: THEME.fontSans,
              }}
            >
              <span style={{ fontSize: 22, color: THEME.textSecondary }}>✕</span>
              <span style={{ fontSize: 23, fontWeight: 800, color: THEME.cream }}>
                Share Ayah Video
              </span>
              <span style={{ fontSize: 22, color: THEME.bannerTeal }}>▤</span>
            </div>

            {/* Live Vertical Video Preview Card (Synced to 114:5 -> 114:6) */}
            <div
              style={{
                alignSelf: "center",
                width: 290,
                height: 455,
                borderRadius: 20,
                background: activeBg.bg,
                border: "1.5px solid rgba(232, 201, 135, 0.35)",
                padding: "24px 20px 18px",
                display: "flex",
                flexDirection: "column",
                justifyContent: "space-between",
                alignItems: "center",
                boxShadow: "0 20px 50px rgba(0,0,0,0.55)",
              }}
            >
              <div
                style={{
                  padding: "4px 12px",
                  borderRadius: 999,
                  backgroundColor: "rgba(0,0,0,0.45)",
                  color: THEME.gold,
                  fontFamily: THEME.fontSans,
                  fontSize: 13,
                  fontWeight: 700,
                }}
              >
                Surah An-Nas · 114:{current.ayah}
              </div>

              <div
                style={{
                  display: "flex",
                  flexDirection: "column",
                  alignItems: "center",
                  gap: 16,
                }}
              >
                <div
                  dir="rtl"
                  style={{
                    fontFamily: THEME.fontArabic,
                    fontSize: 34,
                    lineHeight: 1.65,
                    color: THEME.cream,
                    textAlign: "center",
                  }}
                >
                  {current.ar} {current.rosette}
                </div>
                <div
                  style={{
                    fontFamily: THEME.fontSerif,
                    fontSize: 17,
                    lineHeight: 1.4,
                    color: "rgba(246,244,238,0.88)",
                    textAlign: "center",
                  }}
                >
                  {current.en}
                </div>
              </div>

              <div
                style={{
                  width: "100%",
                  display: "flex",
                  justifyContent: "space-between",
                  alignItems: "center",
                  fontSize: 10,
                  fontFamily: THEME.fontSans,
                  color: "rgba(255,255,255,0.7)",
                }}
              >
                <span>quran.hisnulmuslimdua.com</span>
                <span style={{ color: THEME.gold }}>■ QR</span>
              </div>
            </div>

            {/* Preview Audio Pill */}
            <div style={{ display: "flex", justifyContent: "center", gap: 10 }}>
              <div
                style={{
                  padding: "10px 20px",
                  borderRadius: 999,
                  backgroundColor: "#145944",
                  fontFamily: THEME.fontSans,
                  fontSize: 17,
                  fontWeight: 700,
                  color: THEME.cream,
                }}
              >
                ■ Playing · Abdulaziz Az-Zahrani
              </div>
              <div
                style={{
                  padding: "10px 14px",
                  borderRadius: 999,
                  backgroundColor: "#242727",
                  fontFamily: THEME.fontSans,
                  fontSize: 16,
                  fontWeight: 700,
                  color: THEME.bannerTeal,
                }}
              >
                MP4
              </div>
            </div>

            {/* Style / Audio & Range / Attribution Segmented Control */}
            <div
              style={{
                display: "flex",
                backgroundColor: "#222525",
                borderRadius: 999,
                padding: 4,
                fontFamily: THEME.fontSans,
                fontSize: 17,
                fontWeight: 700,
              }}
            >
              <div
                style={{
                  flex: 1,
                  textAlign: "center",
                  padding: "8px 0",
                  borderRadius: 999,
                  backgroundColor: "#545858",
                  color: THEME.cream,
                }}
              >
                Style
              </div>
              <div style={{ flex: 1, textAlign: "center", padding: "8px 0", color: THEME.textSecondary }}>
                Audio & Range
              </div>
              <div style={{ flex: 1, textAlign: "center", padding: "8px 0", color: THEME.textSecondary }}>
                Attribution
              </div>
            </div>

            {/* Background Circles + Controls */}
            <div style={{ display: "flex", justifyContent: "space-around", alignItems: "center" }}>
              {STUDIO_BACKDROPS.map((b, i) => (
                <div
                  key={b.name}
                  style={{
                    display: "flex",
                    flexDirection: "column",
                    alignItems: "center",
                    gap: 6,
                  }}
                >
                  <div
                    style={{
                      width: 58,
                      height: 58,
                      borderRadius: "50%",
                      backgroundColor: b.swatch,
                      border:
                        i === bgIdx
                          ? `3.5px solid ${THEME.goldBright}`
                          : "2px solid rgba(255,255,255,0.22)",
                      boxShadow: i === bgIdx ? `0 0 18px ${THEME.goldBright}` : "none",
                    }}
                  />
                  <span
                    style={{
                      fontFamily: THEME.fontSans,
                      fontSize: 15,
                      fontWeight: 700,
                      color: i === bgIdx ? THEME.bannerTeal : THEME.textSecondary,
                    }}
                  >
                    {b.name}
                  </span>
                </div>
              ))}
            </div>

            {/* Compact Zoom / Tint / Font strip */}
            <div
              style={{
                display: "flex",
                justifyContent: "space-between",
                padding: "12px 18px",
                borderRadius: 16,
                backgroundColor: "#1E2121",
                fontFamily: THEME.fontSans,
                fontSize: 16,
                color: THEME.textSecondary,
              }}
            >
              <span>Zoom: <strong style={{ color: THEME.cream }}>100%</strong></span>
              <span>Tint: <strong style={{ color: THEME.cream }}>50%</strong></span>
              <span>Font: <strong style={{ color: THEME.cream }}>Uthmanic</strong></span>
            </div>

            {/* Bottom Save Video / Export & Share */}
            <div style={{ display: "flex", gap: 12 }}>
              <div
                style={{
                  flex: 1,
                  padding: "16px 12px",
                  borderRadius: 16,
                  backgroundColor: "#222525",
                  border: "1px solid rgba(255,255,255,0.12)",
                  textAlign: "center",
                  fontFamily: THEME.fontSans,
                  fontSize: 19,
                  fontWeight: 700,
                  color: THEME.cream,
                }}
              >
                ↓ Save Video
              </div>
              <div
                style={{
                  flex: 1,
                  padding: "16px 12px",
                  borderRadius: 16,
                  background: "linear-gradient(135deg, #169C6B 0%, #1AB87D 100%)",
                  border: highlightExport
                    ? `3.5px solid ${THEME.goldBright}`
                    : "1.5px solid rgba(111,211,193,0.5)",
                  boxShadow: highlightExport
                    ? "0 0 32px rgba(246, 217, 107, 0.85)"
                    : "none",
                  textAlign: "center",
                  fontFamily: THEME.fontSans,
                  fontSize: 19,
                  fontWeight: 800,
                  color: THEME.cream,
                  transform: `scale(${exportPulse})`,
                }}
              >
                ▶ Export & Share
              </div>
            </div>
          </div>
        </PhoneFrame>
      </div>
    </AbsoluteFill>
  );
};

export const VideoQuranRealSharePromo: React.FC = () => {
  return (
    <AbsoluteFill>
      <style>{FONT_CSS}</style>
      <AmbientBackground />

      {/* Complete Surah An-Nas (114.mp3, 0.00s – 38.61s) by Sheikh Abdulaziz Az-Zahrani */}
      <Audio
        src={staticFile("zahrani_114.mp3")}
        startFrom={0}
        volume={(f) =>
          interpolate(f, [0, 12, 1135, 1158], [0, 0.94, 0.94, 0], {
            extrapolateLeft: "clamp",
            extrapolateRight: "clamp",
          })
        }
      />

      {/* Scene 1: Hook + Bismillah (0.0s – 4.00s) */}
      <Sequence from={0} durationInFrames={120}>
        <SceneZahraniIntro />
      </Sequence>

      {/* Scene 2: Step 1 — Band Reader synced to 114:1 & 114:2 (3.80s – 16.00s) */}
      <Sequence from={114} durationInFrames={366}>
        <SceneStep1AnNasReader />
      </Sequence>

      {/* Scene 3: Step 2 — Video Mode synced to 114:3 & 114:4 (15.80s – 25.20s) */}
      <Sequence from={474} durationInFrames={282}>
        <SceneStep2AnNasVideoMode />
      </Sequence>

      {/* Scene 4: Step 3 — Share Ayah Video Studio synced to 114:5 & 114:6 (25.00s – 35.20s) */}
      <Sequence from={750} durationInFrames={306}>
        <SceneStep3AnNasStudio />
      </Sequence>

      {/* Scene 5: Closing QR Code + Ar-Ra'd 13:28 + Full URL (35.00s – 40.50s) */}
      <Sequence from={1050} durationInFrames={165}>
        <SceneOutro />
      </Sequence>
    </AbsoluteFill>
  );
};
