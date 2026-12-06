// Exact millisecond timings from idrees_abkar.db for complete Surah Ash-Sharh (Surah 94)
// Audio file: idrees_abkar_094.mp3 (total duration: 31,869 ms, starting at 0 ms)

export interface TimedWord {
  text: string;
  startMs: number;
  endMs: number;
}

export interface TimedAyah {
  ayah: number;
  ref: string;
  rosette: string;
  translation: string;
  startMs: number;
  endMs: number;
  words: TimedWord[];
}

export const SURAH_94_AYAHS: Record<number, TimedAyah> = {
  1: {
    ayah: 1,
    ref: "Surah Ash-Sharh · 94:1",
    rosette: "١",
    translation: "“Did We not expand for you your breast?”",
    startMs: 3750,
    endMs: 6700,
    words: [
      { text: "أَلَمْ", startMs: 3950, endMs: 4520 },
      { text: "نَشْرَحْ", startMs: 4520, endMs: 5250 },
      { text: "لَكَ", startMs: 5250, endMs: 5590 },
      { text: "صَدْرَكَ", startMs: 5710, endMs: 6700 },
    ],
  },
  2: {
    ayah: 2,
    ref: "Surah Ash-Sharh · 94:2",
    rosette: "٢",
    translation: "“And We removed from you your burden”",
    startMs: 6850,
    endMs: 10540,
    words: [
      { text: "وَوَضَعْنَا", startMs: 6850, endMs: 8160 },
      { text: "عَنكَ", startMs: 8160, endMs: 9510 },
      { text: "وِزْرَكَ", startMs: 9660, endMs: 10540 },
    ],
  },
  3: {
    ayah: 3,
    ref: "Surah Ash-Sharh · 94:3",
    rosette: "٣",
    translation: "“Which had weighed upon your back”",
    startMs: 10700,
    endMs: 15160,
    words: [
      { text: "ٱلَّذِىٓ", startMs: 10700, endMs: 12730 },
      { text: "أَنقَضَ", startMs: 12730, endMs: 14360 },
      { text: "ظَهْرَكَ", startMs: 14360, endMs: 15160 },
    ],
  },
  4: {
    ayah: 4,
    ref: "Surah Ash-Sharh · 94:4",
    rosette: "٤",
    translation: "“And raised high for you your repute.”",
    startMs: 15280,
    endMs: 18070,
    words: [
      { text: "وَرَفَعْنَا", startMs: 15280, endMs: 16570 },
      { text: "لَكَ", startMs: 16570, endMs: 17070 },
      { text: "ذِكْرَكَ", startMs: 17070, endMs: 18070 },
    ],
  },
  5: {
    ayah: 5,
    ref: "Surah Ash-Sharh · 94:5",
    rosette: "٥",
    translation: "“For indeed, with hardship comes ease.”",
    startMs: 18090,
    endMs: 21530,
    words: [
      { text: "فَإِنَّ", startMs: 18290, endMs: 19310 },
      { text: "مَعَ", startMs: 19310, endMs: 19880 },
      { text: "ٱلْعُسْرِ", startMs: 19880, endMs: 20540 },
      { text: "يُسْرًا", startMs: 20540, endMs: 21530 },
    ],
  },
  6: {
    ayah: 6,
    ref: "Surah Ash-Sharh · 94:6",
    rosette: "٦",
    translation: "“Indeed, with hardship comes ease.”",
    startMs: 21690,
    endMs: 25120,
    words: [
      { text: "إِنَّ", startMs: 21690, endMs: 22810 },
      { text: "مَعَ", startMs: 22810, endMs: 23290 },
      { text: "ٱلْعُسْرِ", startMs: 23290, endMs: 24110 },
      { text: "يُسْرًا", startMs: 24110, endMs: 25120 },
    ],
  },
  7: {
    ayah: 7,
    ref: "Surah Ash-Sharh · 94:7",
    rosette: "٧",
    translation: "“So when you have finished, then stand up for worship.”",
    startMs: 25280,
    endMs: 28590,
    words: [
      { text: "فَإِذَا", startMs: 25280, endMs: 26110 },
      { text: "فَرَغْتَ", startMs: 26110, endMs: 26950 },
      { text: "فَٱنصَبْ", startMs: 26950, endMs: 28590 },
    ],
  },
  8: {
    ayah: 8,
    ref: "Surah Ash-Sharh · 94:8",
    rosette: "٨",
    translation: "“And to your Lord direct your longing.”",
    startMs: 28680,
    endMs: 31410,
    words: [
      { text: "وَإِلَىٰ", startMs: 28680, endMs: 29560 },
      { text: "رَبِّكَ", startMs: 29560, endMs: 30330 },
      { text: "فَٱرْغَب", startMs: 30510, endMs: 31410 },
    ],
  },
};
