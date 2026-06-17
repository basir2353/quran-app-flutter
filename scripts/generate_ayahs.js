const https = require('https');
const fs = require('fs');
const path = require('path');

// Quran data with all 6236 verses
// Using alquran.cloud API to fetch complete Quran text

async function fetchQuranData() {
  return new Promise((resolve, reject) => {
    const url = 'https://api.alquran.cloud/v1/quran/quran-uthmani';

    https.get(url, (res) => {
      let data = '';
      res.on('data', chunk => data += chunk);
      res.on('end', () => {
        try {
          const json = JSON.parse(data);
          resolve(json);
        } catch (e) {
          reject(e);
        }
      });
    }).on('error', reject);
  });
}

// Page and Juz mapping for each verse (approximate based on standard Mushaf)
const juzData = [
  { start: 1, end: 148, juz: 1 },    // Al-Fatihah 1:1 - Al-Baqarah 2:141
  { start: 149, end: 259, juz: 2 },  // Al-Baqarah 2:142 - 2:252
  { start: 260, end: 385, juz: 3 },  // Al-Baqarah 2:253 - Ali 'Imran 3:92
  { start: 386, end: 516, juz: 4 },  // Ali 'Imran 3:93 - An-Nisa 4:23
  { start: 517, end: 640, juz: 5 },  // An-Nisa 4:24 - 4:147
  { start: 641, end: 750, juz: 6 },  // An-Nisa 4:148 - Al-Ma'idah 5:81
  { start: 751, end: 899, juz: 7 },  // Al-Ma'idah 5:82 - Al-An'am 6:110
  { start: 900, end: 1041, juz: 8 }, // Al-An'am 6:111 - Al-A'raf 7:87
  { start: 1042, end: 1200, juz: 9 }, // Al-A'raf 7:88 - Al-Anfal 8:40
  { start: 1201, end: 1327, juz: 10 }, // Al-Anfal 8:41 - At-Tawbah 9:92
  { start: 1328, end: 1478, juz: 11 }, // At-Tawbah 9:93 - Hud 11:5
  { start: 1479, end: 1648, juz: 12 }, // Hud 11:6 - Yusuf 12:52
  { start: 1649, end: 1802, juz: 13 }, // Yusuf 12:53 - Ibrahim 14:52
  { start: 1803, end: 1901, juz: 14 }, // Al-Hijr 15:1 - An-Nahl 16:128
  { start: 1902, end: 2029, juz: 15 }, // Al-Isra 17:1 - Al-Kahf 18:74
  { start: 2030, end: 2214, juz: 16 }, // Al-Kahf 18:75 - Ta-Ha 20:135
  { start: 2215, end: 2483, juz: 17 }, // Al-Anbiya 21:1 - Al-Hajj 22:78
  { start: 2484, end: 2673, juz: 18 }, // Al-Mu'minun 23:1 - Al-Furqan 25:20
  { start: 2674, end: 2875, juz: 19 }, // Al-Furqan 25:21 - An-Naml 27:55
  { start: 2876, end: 3051, juz: 20 }, // An-Naml 27:56 - Al-Ankabut 29:45
  { start: 3052, end: 3214, juz: 21 }, // Al-Ankabut 29:46 - Al-Ahzab 33:30
  { start: 3215, end: 3385, juz: 22 }, // Al-Ahzab 33:31 - Ya-Sin 36:27
  { start: 3386, end: 3563, juz: 23 }, // Ya-Sin 36:28 - Az-Zumar 39:31
  { start: 3564, end: 3732, juz: 24 }, // Az-Zumar 39:32 - Fussilat 41:46
  { start: 3733, end: 3938, juz: 25 }, // Fussilat 41:47 - Al-Jathiyah 45:37
  { start: 3939, end: 4089, juz: 26 }, // Al-Ahqaf 46:1 - Adh-Dhariyat 51:30
  { start: 4090, end: 4264, juz: 27 }, // Adh-Dhariyat 51:31 - Al-Hadid 57:29
  { start: 4265, end: 4510, juz: 28 }, // Al-Mujadila 58:1 - At-Tahrim 66:12
  { start: 4511, end: 4705, juz: 29 }, // Al-Mulk 67:1 - Al-Mursalat 77:50
  { start: 4706, end: 6236, juz: 30 }, // An-Naba 78:1 - An-Nas 114:6
];

// Sajda verses (prostration verses)
const sajdaVerses = [
  { surah: 7, ayah: 206 },
  { surah: 13, ayah: 15 },
  { surah: 16, ayah: 50 },
  { surah: 17, ayah: 109 },
  { surah: 19, ayah: 58 },
  { surah: 22, ayah: 18 },
  { surah: 22, ayah: 77 },
  { surah: 25, ayah: 60 },
  { surah: 27, ayah: 26 },
  { surah: 32, ayah: 15 },
  { surah: 38, ayah: 24 },
  { surah: 41, ayah: 38 },
  { surah: 53, ayah: 62 },
  { surah: 84, ayah: 21 },
  { surah: 96, ayah: 19 },
];

function isSajda(surahId, ayahNumber) {
  return sajdaVerses.some(s => s.surah === surahId && s.ayah === ayahNumber);
}

function getJuz(globalAyahNumber) {
  for (const j of juzData) {
    if (globalAyahNumber >= j.start && globalAyahNumber <= j.end) {
      return j.juz;
    }
  }
  return 30;
}

// Page mapping (604 pages in Quran)
const surahPageStart = {
  1: 1, 2: 2, 3: 50, 4: 77, 5: 106, 6: 128, 7: 151, 8: 177, 9: 187, 10: 208,
  11: 221, 12: 235, 13: 249, 14: 255, 15: 262, 16: 267, 17: 282, 18: 293, 19: 305, 20: 312,
  21: 322, 22: 332, 23: 342, 24: 350, 25: 359, 26: 367, 27: 377, 28: 385, 29: 396, 30: 404,
  31: 411, 32: 415, 33: 418, 34: 428, 35: 434, 36: 440, 37: 446, 38: 453, 39: 458, 40: 467,
  41: 477, 42: 483, 43: 489, 44: 496, 45: 499, 46: 502, 47: 507, 48: 511, 49: 515, 50: 518,
  51: 520, 52: 523, 53: 526, 54: 528, 55: 531, 56: 534, 57: 537, 58: 542, 59: 545, 60: 549,
  61: 551, 62: 553, 63: 554, 64: 556, 65: 558, 66: 560, 67: 562, 68: 564, 69: 566, 70: 568,
  71: 570, 72: 572, 73: 574, 74: 575, 75: 577, 76: 578, 77: 580, 78: 582, 79: 583, 80: 585,
  81: 586, 82: 587, 83: 587, 84: 589, 85: 590, 86: 591, 87: 591, 88: 592, 89: 593, 90: 594,
  91: 595, 92: 595, 93: 596, 94: 596, 95: 597, 96: 597, 97: 598, 98: 598, 99: 599, 100: 599,
  101: 600, 102: 600, 103: 601, 104: 601, 105: 601, 106: 602, 107: 602, 108: 602, 109: 603,
  110: 603, 111: 603, 112: 604, 113: 604, 114: 604
};

async function main() {
  console.log('Fetching Quran data from alquran.cloud API...');

  try {
    const quranData = await fetchQuranData();

    if (quranData.code !== 200 || !quranData.data || !quranData.data.surahs) {
      throw new Error('Invalid API response');
    }

    const ayahs = [];
    let globalAyahNumber = 0;

    for (const surah of quranData.data.surahs) {
      const surahId = surah.number;
      const pageStart = surahPageStart[surahId] || 1;

      for (const ayah of surah.ayahs) {
        globalAyahNumber++;
        const ayahNumberInSurah = ayah.numberInSurah;

        // Estimate page based on position within surah
        const nextSurahPage = surahPageStart[surahId + 1] || 605;
        const surahPages = nextSurahPage - pageStart;
        const progress = ayahNumberInSurah / surah.ayahs.length;
        const estimatedPage = Math.min(604, pageStart + Math.floor(progress * surahPages));

        ayahs.push({
          id: globalAyahNumber,
          surah_id: surahId,
          ayah_number: globalAyahNumber,
          ayah_number_in_surah: ayahNumberInSurah,
          text_arabic: ayah.text,
          page: estimatedPage,
          juz: getJuz(globalAyahNumber),
          hizb: Math.ceil(globalAyahNumber / 78), // Approximate hizb
          sajda: isSajda(surahId, ayahNumberInSurah) ? 1 : 0
        });
      }
    }

    console.log(`Generated ${ayahs.length} ayahs`);

    // Write to file
    const outputPath = path.join(__dirname, '..', 'assets', 'json', 'ayahs.json');
    fs.writeFileSync(outputPath, JSON.stringify(ayahs, null, 2), 'utf8');

    console.log(`Successfully wrote ayahs.json to ${outputPath}`);
    console.log(`Total ayahs: ${ayahs.length}`);

  } catch (error) {
    console.error('Error:', error.message);
    process.exit(1);
  }
}

main();
