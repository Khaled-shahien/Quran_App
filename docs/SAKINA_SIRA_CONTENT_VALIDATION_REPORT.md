# Sira content validation report

Asset: `assets/sira/sira_catalog.json` (schemaVersion 1), built by
`tool/build_sira_content.py` from `tool/sira/references.json`,
`tool/sira/battles.source.json` and `tool/sira/companions.source.json`.
Status in `content_manifest.json`: **pending_owner_review**. This report
records what was checked by machine and what still needs a qualified
reviewer. It does not certify the content.

Date: 2026-12-05.

## 1. Scope

| Item | Count |
|---|---|
| Battles and expeditions | 11 (10 ghazawat + the sariyya of Mu'tah) |
| Companions | 28 (20 men, 8 women) |
| Categories | 8 (non-exclusive) |
| Narrative paragraphs | 281 |
| Paragraphs marked established | 199 |
| Paragraphs marked «رواية في كتب السيرة» (reported) | 37 |
| Paragraphs marked «فيه خلاف» (disputed) | 45 |
| Quran excerpts (battles) | 16 ranges, copied from `quran_master.json` |
| Hadith copies | 90 (from 81 distinct HadeethEnc ids), copied from `hadeethenc_library.json` |
| Books cited | 15 |
| Numbers shown on the battle infographics | 17 (8 battles), each read from the battle's own text |

The ten battles the brief lists are all present: Badr, Uhud, al-Khandaq,
Banu Qurayza, Banu al-Mustaliq, Khaybar, the Conquest of Makkah, Hunayn,
al-Ta'if and Tabuk. Mu'tah was added as the one sariyya, so the
ghazwa/sariyya distinction is shown on real content.

## 2. Rules the content follows

1. **No invented text.** Verses and hadith are never typed by hand. The
   build script copies them from the app's own bundled assets. A test
   (`test/features/sira/sira_catalog_asset_test.dart`) re-checks every
   copy against its source on each run.
2. **Authentic hadith only.** The script accepts a hadith only if the
   library grades it صحيح. Each one carries the library's own takhrij
   (book, volume, number) and opens the library page with its explanation.
3. **Narrator check.** A hadith listed as *narrated by* a companion must name
   that companion near its start. Otherwise it is listed as a hadith *about*
   them, never as their narration.
4. **Citations at book and chapter level only.** No page numbers are given,
   because they differ between editions.
5. **Fact separated from reflection.** «دروس وعبر» are shown under a note
   saying they are reflections, not part of the historical record.
6. **Disagreements are shown, not resolved silently.** Each battle and most
   companions have a «مسائل فيها خلاف» block. Paragraphs without an
   authenticated chain carry the «رواية في كتب السيرة» badge.
7. **Numbers come from the text.** The infographic shows army sizes and
   the toll as large figures. Each figure (`stats` in the battle source)
   carries the exact words it was read from, and the build refuses a figure
   whose words are not in that battle's forces line or outcome. «قرابة» and
   «بضعة» are kept as qualifiers («قرابة ١٠٠٠», «أكثر من ٣١٠»), never
   rounded into an exact count, and the words are shown under each figure.
   Battles whose text gives no number show none.
8. **No likeness of anyone.** Battle emblems are Material icons of places or
   objects. Companion emblems are the first letter of the name in Amiri. The
   one Canva image, the home tile, shows a scroll, a palm, a crescent and a
   pennant, with no people.

## 3. Machine checks (all passing)

| Check | Where |
|---|---|
| Schema, unique ids, known statuses/kinds/motifs/categories | `sira_catalog_parser.dart` (throws on any violation) |
| Every citation names one of the 15 known books | parser + asset test |
| Battle figures and companion battles point at each other | parser + asset test |
| Battles in chronological order (Hijri year, month) | asset test |
| ≥20 men, ≥8 women, the 4 caliphs, the 10 promised Paradise | asset test |
| «الصحابيات» category equals the female companions | asset test |
| Hadith text/title/grade/reference equal the library entry; grade صحيح | asset test |
| Narrated hadith name their narrator near the start | asset test |
| Verses equal `quran_master.json` (BOM removed) | asset test |
| Every infographic number quotes its battle's forces line or outcome | build script + asset test |
| SHA-256 registered; integrity verified | `scripts/verify_content.py` |
| 15 malformed variants of the catalog are refused | `sira_parser_test.dart` |

## 4. Corrections made while authoring

- **Badr, the Ansar's answer in the council.** Muslim's narration names
  Sa'd ibn 'Ubada; Ibn Ishaq names Sa'd ibn Mu'adh. The event now rests on
  al-Miqdad's words (al-Bukhari) and "a leader of the Ansar". Both names are
  given in a disputed note.
- **«اذهبوا فأنتم الطلقاء»** (Conquest of Makkah) is marked as reported in
  the sira books, with a weak chain, and not presented as authentic.
- **Salman's trench suggestion** is marked as reported (sira books), not
  established.
- **Banu al-Mustaliq.** The year is disputed (5 or 6 AH), so no Gregorian
  date is shown.
- **Siege of al-Ta'if.** Ibn Ishaq's "twenty-odd nights" and Muslim's "forty
  nights" (from Anas) are both given.
- **Nusayba's battles** (Uhud, al-Yamama) are marked reported, with a note
  on the weakness of some chains.
- **Hamza.** The foster-brother statement cites al-Bukhari (كتاب الشهادات).
  The Badr duel pairing was softened to «أحد الثلاثة الذين بارزوا».
- **Abd al-Rahman ibn 'Awf at Uhud** was softened to what the sira books
  report.
- **Hamza's title «سيد الشهداء».** The note says it comes from a hadith in
  al-Hakim that some scholars authenticate, not from the two Sahihs.
- **Spending for Tabuk.** Abu Bakr giving all his wealth and 'Umar half
  comes from Abu Dawud and al-Tirmidhi. It is marked as outside the two
  Sahihs.

## 5. What a qualified reviewer still needs to check

1. Each established/reported/disputed mark against the cited chapter.
2. Narrative summaries (background, events, outcome) for wording that
   could imply more certainty than the sources give.
3. Category membership notes, especially «كبار الصحابة», «العلم والرواية»
   and «الشجاعة والقيادة». These are editorial groupings, as their notes
   say.
4. Hijri dates and approximate Gregorian months, and the numbers on the
   infographics (army sizes, horses and camels, martyrs, killed, captives).
5. The lessons, for doctrinal soundness.
6. Fill `source`, `edition`, `license`, `reviewer`, `approvalDate` and
   `evidenceUrl` in `content_manifest.json` once the review is done.
   `verify_content.py --require-approved` blocks a release until then, as
   it does for the other collections.

## 6. How to change the content

Edit `tool/sira/*.source.json`, then run:

```
python -I -X utf8 tool/build_sira_content.py
python scripts/verify_content.py        # will report the new hash
```

Then update the SHA-256 in `content_manifest.json` and run
`flutter test test/features/sira`. Never edit `assets/sira/sira_catalog.json`
by hand. Its hadith and verses must come from the script.
