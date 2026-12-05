# Sakina — Prophetic Battles & Companions: implementation plan

Tracking file for the two Seerah sections:

- **غزوات الرسول ﷺ** (Prophetic battles)
- **صحابة رسول الله ﷺ** (Companions)

Rules for this file: a task is ticked only after it is implemented **and**
verified. Each finished task records the files it changed, the checks that
ran and their result, and anything left open. If work stops, resume at the
first unticked task.

---

## 1. Baseline (before any change)

| Check | Result |
|---|---|
| `flutter analyze` | No issues found |
| `flutter test` | 1100 tests, all passed |
| Branch | `main` at `87bdcf7` (1.0.0+4) |

---

## 2. Architecture analysis

| Area | What the app does today | Consequence for this work |
|---|---|---|
| Structure | Feature-first: `lib/features/<f>/{data,domain,presentation}` | New feature `lib/features/sira/` with the same three layers |
| State | `provider` (`ChangeNotifier`, `ValueNotifier`), app-scoped notifiers built in `AppRoot`; route-scoped providers created by GoRouter (`/guide`) | Catalog repository registered in GetIt; route-scoped `ChangeNotifier`s for list screens; one app-scoped `SiraFavoritesController` |
| DI | GetIt lazy singletons in `core/di/service_locator.dart` | Register `SiraRepository` there |
| Routing | GoRouter `appRouter`, fade-slide pages, `_RouteDataErrorScreen` for bad params, `RouteNotFoundScreen` | New `/sira…` routes with id path params, so detail pages work as deep links and after process death |
| Content | Bundled JSON parsed by hand-written validating parsers that throw `FormatException` (`parseGuide`) and return `Result<T>` | Same pattern: `parseSiraCatalog`, strict validation |
| Content integrity | `content_manifest.json` + `scripts/verify_content.py` pin SHA-256 of every religious asset and list them as required collections | Both new assets added to the manifest and the required list, pending owner review |
| Religious text | Never typed by hand: built from source data by scripts in `tool/` | Hadith and Quran text in the new assets are **copied by a script** from the bundled HadeethEnc library and `quran_master.json`; tests compare every copy with its source |
| Search | `UnifiedSearch` (offline, `NormalizedText`, `normalizeArabicSearch`) over Quran, Hisn, hadith, guide | Add battles and companions as two more sources; reuse `NormalizedText` inside the feature for its own search |
| Persistence | `SharedPreferences` keys; `UserDataBackup.keys` lists the keys a backup carries | Favourites under one new key, added to the backup list |
| Design system | `core/theme` + `core/widgets` (`SakinaHeroScaffold`, `SakinaCard`, `SectionHeader`, `EmptyState`, `StatusView`, `Pressable`, `GeometricPattern`); no raw colours or font sizes in feature code | Screens built only from these tokens and widgets; new shared visuals live in the feature's `widgets/` |
| Localisation | ARB (`app_ar.arb` template, `app_en.arb`), `l10nOf(context)`; content is Arabic in every language | All UI strings in both ARBs; content stays Arabic |
| Accessibility | Large-text audit tests at 200%, 48dp targets, semantics on custom controls | New screens added to the audit pattern |
| Navigation rule (owner) | Each destination reachable from one place only | One entry point (home category grid) for the whole section |

## 3. Design decisions

1. **One entry point.** A single home category tile, **«السيرة والصحابة»**,
   opens a hub. The hub links to the battles list, the companions directory,
   and holds the unified saved list. Nothing is added to the side menu, so the
   owner's single-entry rule holds. Global search reaches detail pages the same
   way it reaches guide or hadith pages.
2. **Two sections, one feature.** Battles and companions share the catalog,
   references, search, favourites and related-content resolution, so they live
   in one feature `sira` and one repository.
3. **Ghazwa vs sariyya.** Every entry carries `kind: ghazwa | sariyya`. The
   list explains the difference in its intro and marks each card. Version 1
   holds the ten ghazawat requested plus Mu'tah (a sariyya) to show the
   distinction and to link Zayd ibn Haritha and Khalid ibn al-Walid.
4. **Evidence model.** Narrative paragraphs carry a `status`:
   `established` (no badge), `reported` («رواية في كتب السيرة» — found in the
   sira books, chain not authenticated) or `disputed` («فيه خلاف»). Lessons are
   shown under «فوائد وعِبَر» with a note that they are drawn by scholars, not
   reported events. Each entry has a `disputes` list and a reference list; each
   paragraph points to the references it rests on.
5. **Hadith and Quran are copied, never typed.** The authored source names a
   HadeethEnc id or a surah/ayah range. `tool/build_sira_content.py` copies the
   text, grade and attribution from `assets/hadeath/hadeethenc_library.json`
   and the verses from `assets/quran_master.json`. Only hadith graded صحيح in
   the library are accepted. A narrated hadith must name its companion in its
   opening words (checked by the build and by tests).
6. **Visual identity without depicting people.** Code-drawn, theme-aware
   visuals: each battle has a motif (well, mountain, trench, fortress…) on a
   medallion over the app's geometric pattern; each companion has an
   initial-letter medallion in Amiri on the same pattern. No figures, no faces,
   nothing presented as a historical scene. They adapt to all five palettes and
   both brightnesses, and cost no asset bytes.
7. **Canva.** Used for raster artwork that must match the existing home tile
   icons (flat, outlined, warm palette): the home tile icon. Outputs are checked
   for respectful content before they are bundled.
8. **Offline.** Everything is bundled. No network call anywhere in the feature.
9. **Memory.** The catalog (≈ a few hundred KB) is parsed once in a background
   isolate (`compute`) and cached by the repository; lists build lazily.
10. **State restoration.** Detail routes take the id in the path
    (`/sira/battles/badr`), so a restored or deep-linked page loads its entry
    from the cached catalog instead of depending on `extra`.

## 4. Data model

```
SiraCatalog
  references: Map<String, SiraReference>    // id → book title, author
  battles:    List<Battle>                  // chronological
  companions: List<Companion>

SiraParagraph { text, refs: List<RefCite>, status: established|reported|disputed }
RefCite       { refId, at? }                 // at = chapter/section, never invented pages
QuranExcerpt  { surah, from, to, surahName, verses: List<String>, note? }   // copied
HadithExcerpt { libraryId, text, grade, attribution, role: narrated|about, note? } // copied

Battle {
  id (stable slug), order, kind: ghazwa|sariyya, name, altNames,
  hijri { year, month?, label }, gregorian?, location { name, note? },
  period, summary, forces?, motif,
  background: [SiraParagraph], events: [SiraEvent{title, paragraph}],
  figures: [BattleFigure{companionId?, name, role}],
  outcome: [SiraParagraph], lessons: [String], disputes: [SiraParagraph],
  quran: [QuranExcerpt], hadith: [HadithExcerpt], sources: [RefCite]
}

Companion {
  id (stable slug), name, fullName, gender, kunya?, titles, lineage?,
  birth?, death?  (SiraParagraph: text + status + refs),
  categories: Set<CompanionCategory>, featured, summary,
  biography: [SiraSection{title, paragraphs}],   // early life, Islam, with the Prophet ﷺ, contributions
  achievements: [String], battles: [Participation{battleId, role}],
  stories: [SiraEvent], hadith: [HadithExcerpt], lessons: [String],
  disputes: [SiraParagraph], sources: [RefCite]
}
```

Validation (parser + tests): unique ids; every `refId`, `battleId` and
`companionId` resolves; a battle figure that names a companion is matched by a
participation entry on that companion (and the other way round); categories
are known; required fields non-empty; hadith copies equal the library; verse
copies equal the Quran asset.

Persistence: favourites as a JSON list of `"battle:<id>"` / `"companion:<id>"`
under `sira_favorites_v1`, insertion-ordered, unknown ids ignored on read.

## 5. Tasks

Legend: ☐ to do · ☑ done and verified

### T1 — Assessment and plan ☑
- Read the architecture, design system, routing, persistence, search, l10n,
  content pipeline and tests; ran the baseline; analysed the two reference
  images (§6).
- Files: this document.

### T2 — Content pipeline and data layer ☑
- `tool/sira/*.source.json` (authored), `tool/build_sira_content.py`,
  `assets/sira/sira_catalog.json` (one file for both sections), pubspec assets.
- `lib/features/sira/domain/entities/*`, `domain/repositories/sira_repository.dart`,
  `data/sira_catalog_parser.dart`, `data/sira_repository_impl.dart`,
  `domain/services/sira_search.dart`, `presentation/providers/*`.
- Manifest + `verify_content.py` required list.

### T3 — Content research and authoring ☑
- 11 battles (10 ghazawat + Mu'tah), 28 companions (20 men, 8 women).
- Content validation report: `docs/SAKINA_SIRA_CONTENT_VALIDATION_REPORT.md`.

### T4 — Screens and components ☑
- Hub, battles list, battle details, companions directory, companion profile,
  shared widgets (motif medallion, initial medallion, paragraph with evidence
  badge, references, related content, reading progress).

### T5 — Integration ☑
- Routes, home tile, DI, favourites controller in `AppRoot`, backup key,
  unified search sources, share.

### T6 — Canva assets ☑
- Home tile icon in the style of the existing category art.

### T7 — Tests ☑
- Unit: parser, models, repository, search normalisation, filters, favourites,
  related content, asset integrity (hadith/Quran copies).
- Widget: hub, both lists, both details, search, category filter, favourites,
  RTL, light/dark, large text.
- Integration: navigation, details, search, favourites, related navigation.

### T8 — Final validation ☑
- `flutter analyze`, full `flutter test`, integration tests where a device is
  available, `python scripts/verify_content.py`, release APK build.

## 6. Reference images — analysis

**Image 1 — Battle of Badr infographic.** A strong calligraphic title, a
stylised map with the route, then short sections under solid section bars
(meaning of the name, causes, forces, outcome). Numbers are large and paired
with icons (army sizes, horses, camels, martyrs, captives). Every section ends
with a small source line. Takeaways adopted: short sections with a clear bar
heading; a "facts strip" of key figures (date, place, forces) shown before the
narrative; a citation under each block. Not adopted: dense full-page
composition and decorative text effects — Sakina shows one section at a time
and keeps the page calm.

**Image 2 — Hassan ibn Thabit profile.** Title and honorific, an intro card,
a numbered horizontal life timeline, a grid of qualities with icons, a numbered
list of achievements, colour-coded lessons, quotes, a "did you know?" box and
a closing note. Takeaways adopted: an intro card, a vertical numbered timeline
of life/battle events, achievements as a numbered list, lessons as a distinct
list, quoted texts (hadith) in a framed block with their reference. Not
adopted: illustrated figures of the companion (Sakina never depicts the
companions), many competing colours (Sakina uses one accent per screen).

## 7. Risks

| Risk | Mitigation |
|---|---|
| Historical error or invented detail | Only widely documented facts; disputed points labelled; sira-only reports labelled; every section cites its book; lessons kept separate; validation report lists everything needing a scholar's review |
| Hadith misattributed | Text copied from the bundled HadeethEnc library by id; narrated ones must name the companion at the start; only صحيح grades |
| Over-crowding the home screen | One tile only |
| Asset size / startup cost | Assets loaded lazily on first open, parsed in an isolate |
| Release-only issues (R8, shrinking) | Pure Dart feature, no reflection; release APK built and checked |

## 8. Progress log

| Date | Task | Result |
|---|---|---|
| 2026-12-05 | T1 | Baseline: `flutter analyze` clean; 1100 tests pass; main at 87bdcf7 (1.0.0+4). |
| 2026-12-05 | T2–T3 | Catalog built: 11 battles, 28 companions, 90 hadith copies (81 ids, all صحيح), 16 verse ranges, 281 paragraphs (199 established, 37 reported, 45 disputed). See the validation report. |
| 2026-12-05 | T4 | Six screens: hub `/sira`, `/sira/battles`, `/sira/battles/:id`, `/sira/companions`, `/sira/companions/:id`, `/sira/saved`. Shared widgets in `presentation/widgets/sira_widgets.dart`. Reading progress bar; a page counts as read at 90% scrolled (`sira_read_v1`). |
| 2026-12-05 | T5 | Routes, home tile «السيرة والصحابة» (the only entry), `SiraRepository` in GetIt, three lazy providers in `AppRoot`, backup keys `sira_favorites_v1` and `sira_read_v1`, battles and companions in unified search, native share, 89 strings in both ARB files, manifest + `verify_content.py` + release-gate test updated. |
| 2026-12-05 | T6 | Canva connector reachable. Home icon generated in Canva (scroll, palm, crescent, pennant; no people), background removed in Canva, cropped to 200 px locally: `assets/images/السيرة_والصحابة.png`. Recorded in `docs/THIRD_PARTY_ASSETS.md`. In-section emblems are drawn in code. |
| 2026-12-05 | T7 | 80 new Sira tests (asset integrity 11, parser 13, search/filters 15, state 9, screens 32 incl. 200% text × 6 pages × light/dark designs) + 1 unified-search test. `integration_test/sira_flow_test.dart` written and analysed. |
| 2026-12-05 | T8 | `flutter analyze`: no issues. Full `flutter test`: 1181 passed, 0 failed (baseline 1100). `verify_content.py`: 12 assets pass. Release-gate Python tests: 16 pass. Release APK (`--dart-define-from-file=.env`) built: 93.1 MB, contains `assets/sira/sira_catalog.json` and the new home icon. Version left at 1.0.0+4; nothing published or committed. |
| 2026-12-05 | T7 (device) | On the owner's request, ran on the Pixel 7 Pro emulator (Android 16, API 36; debug build, app data replaced). `sira_flow_test.dart` passes: hub → battles → Badr → save → saved list → companion search → profile → Uhud. The final assertion was moved from a heading below the fold to the page's first block. All integration flows: 5 pass; `prayer_times_flow_test.dart` fails because its «05:00» check also matches the countdown header after Isha (clock-dependent, file untouched by this branch, not fixed by `b25197f` on main). |
