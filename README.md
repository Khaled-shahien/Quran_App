# Sakina

A Quran, prayer times and adhkar app in Arabic and English, built with Flutter. No account and no ads; everything except recitation audio and the media feeds works offline.

[![Flutter quality](https://github.com/Khaled-shahien/Quran_App/actions/workflows/flutter-quality.yml/badge.svg?branch=main)](https://github.com/Khaled-shahien/Quran_App/actions/workflows/flutter-quality.yml)
[![Get it on Google Play](https://img.shields.io/badge/Google_Play-Download-34A853?logo=googleplay&logoColor=white)](https://play.google.com/store/apps/details?id=io.github.khaledshahien.sakina)

## Screenshots

Captured from the running app on Android. Source files live in [`store/screenshots/phone/`](store/screenshots/phone/).

| Home | Quran reader | Prayer times | Recitation |
|:---:|:---:|:---:|:---:|
| <img src="store/screenshots/phone/01_home.png" width="200" alt="Home screen with next prayer, Hijri date and current daily portion"> | <img src="store/screenshots/phone/02_quran_reader.png" width="200" alt="Mushaf-style Quran reader"> | <img src="store/screenshots/phone/03_prayer_times.png" width="200" alt="Prayer times screen"> | <img src="store/screenshots/phone/07_recitation.png" width="200" alt="Quran recitation player"> |

| Adhkar | Khatma progress | Dark theme |
|:---:|:---:|:---:|
| <img src="store/screenshots/phone/05_adhkar.png" width="200" alt="Adhkar list"> | <img src="store/screenshots/phone/06_khatma.png" width="200" alt="Current khatma progress and daily reading portion"> | <img src="store/screenshots/phone/08_dark_home.png" width="200" alt="Home screen in dark theme"> |

More reader and notification captures are in [`docs/reader-screenshots/`](docs/reader-screenshots/) and [`docs/notification-screenshots/`](docs/notification-screenshots/).

## Features

**Quran**

- The whole mushaf offline, as a continuous scroll, fixed pages or verse by verse, with a night reading mode, adjustable size, and the screen kept on while reading.
- Resumes where you stopped, saves verses with notes and collections, searches the text, and opens tafsir from any verse.
- Recitation by several reciters with background playback, verse highlighting, repeat, and downloads for offline listening.
- Khatma plans with a daily portion, reminders, undo, and a history of finished khatmas; group khatmas; memorisation review.

**Prayer**

- Times calculated on the device with `adhan_dart` for a bundled city, typed coordinates or the device location, with the method, Asr school and minute adjustments you choose. Places near the poles use the nearest latitude where the sun rises and sets.
- Alerts per prayer (adhan recording, sound, silent or none), a reminder before, the iqama, a quiet period after the adhan, and a full-screen Fajr alarm on Android.
- Middle and last third of the night, a month table to share, Hijri calendar with occasions, qibla compass, prayer and fasting log, and an Android home-screen widget.

**Adhkar and learning**

- Morning, evening and other adhkar with counters, tied to Fajr and Asr or to the clock; tasbih; the names of Allah.
- Hadith collections, and the Sira: battles and companions with sources.
- Articles and videos from selected feeds (needs a connection).

**Everywhere**

- Arabic and English, several light and dark designs, Arabic or Western digits, text size, a simple mode, and a backup file you keep yourself, with an optional password.

### Design

#### Colours and typography

Colours, designs (light, dark and dark-only themes) and type scales are
defined in `lib/core/theme/` and documented in
[docs/planning/SAKINA_DESIGN_SYSTEM.md](docs/planning/SAKINA_DESIGN_SYSTEM.md). UI text uses Cairo; the
Quran uses Amiri Quran.

#### Navigation

- GoRouter-based named routes
- Home hub with feature navigation cards
- In-app routing for notification taps (the app declares no external deep links)

### Responsive design

The app supports multiple platforms:

- Mobile
- Tablet (layout-adaptive widgets)
- Web (Flutter web target available)
- Desktop (Windows, macOS, Linux folders included)

## Tech stack

### Core technologies

- Flutter
- Dart
- Firebase (Core + optional Crashlytics)
- Material 3

### Key packages

- State Management: Provider
- Networking: http
- Routing: go_router
- Serialization: json_annotation + json_serializable
- Local Storage: shared_preferences
- Notifications: flutter_local_notifications + workmanager + timezone
- Utilities: url_launcher

## Architecture

The project follows a scalable and maintainable architecture:

```text
lib/
├── core/
│   ├── constants/         # App-wide constants
│   ├── errors/            # Error models and handlers
│   ├── navigation/        # Router and notification routing
│   ├── providers/         # Global providers (settings, notifications)
│   ├── services/          # Notification and background services
│   ├── theme/             # Colors, typography, themes
│   ├── utils/             # Shared utility functions
│   └── widgets/           # Reusable widgets
│
└── features/
      ├── onboarding/
      │   ├── data/
      │   ├── domain/
      │   └── presentation/
      ├── quran/
      │   ├── data/
      │   ├── domain/
      │   └── presentation/
      ├── prayers/
      │   ├── data/
      │   ├── domain/
      │   └── presentation/
      ├── duas/
      ├── hadeath/
      ├── khatma/
      └── settings/
```

### App flow

```mermaid
graph TD
      A[App Start] --> B[Initialize Firebase if monitoring is configured]
      B --> C[Load SharedPreferences, DI, notifications, WorkManager]
      C --> D[RunApp]
      D --> E[Onboarding Screen]
      E --> F[Home Screen]
      F --> G[Quran / Prayer Times / Duas / Hadith / Tasbih]
      G --> H[Optional Notification-Driven Navigation]
```

### Project structure

#### Core layer

Contains shared logic:

- Utilities
- Constants
- Themes
- Shared widgets
- Services (notifications and background tasks)

#### Feature layer

Each feature is isolated and modular:

- Data Layer -> API calls, local data sources, repositories
- Domain Layer -> Entities, repository contracts, business logic
- Presentation Layer -> Screens, providers, widgets

### Data sources and APIs

- Authentication -> Not enabled yet; the app is intentionally local-first and non-authenticated
- Database -> Local assets + SharedPreferences cache (Firestore not used currently)
- APIs -> Quran recitation (api.quran.com), article RSS feeds and YouTube search (optional key); prayer times and the Quran text are offline
- Messaging -> Local notification scheduling; remote push is not supported

## Getting started

### Prerequisites

- Flutter SDK `>=3.44.0` (CI pins `3.47.9` on the stable channel; see `.github/workflows/flutter-quality.yml`)
- Dart SDK bundled with that Flutter version (`pubspec.lock` requires `>=3.13.0`)
- Android Studio or VS Code

### Installation

```bash
git clone https://github.com/Khaled-shahien/Quran_App.git
cd Quran_App
flutter pub get
copy .env.example .env
flutter run --dart-define-from-file=.env
```

### API keys

- **Where the key lives:** `YOUTUBE_API_KEY` goes in your local `.env`, which is ignored by git. It is only needed by the video screen. `.env.example` is tracked and must keep an empty value.
- **How to run:** `flutter run --dart-define-from-file=.env`
- **Enable the pre-commit scan once per clone:** `git config core.hooksPath .githooks`
- **Never write a key** in docs, plans, issues, commit messages, or chat logs.

CI runs `dart run scripts/check_secrets.dart` on all tracked files, and the hook runs it with `--staged`. Neither scans git history. Any key compiled into the app can be extracted from the APK, so restrict it to the YouTube Data API and set a daily quota.

### Environment profiles

The app now supports explicit startup profiles via build-time configuration:

```bash
flutter run --dart-define=APP_ENV=development
flutter run --dart-define=APP_ENV=staging
flutter run --dart-define=APP_ENV=production
```

Production builds may also enable Firebase monitoring with:

```bash
flutter run --dart-define=APP_ENV=production --dart-define=ENABLE_FIREBASE_MONITORING=true
```

This keeps local defaults separate from release defaults and makes environment
behavior reviewable before shipping.

## Testing

Run tests using:

```bash
flutter test
```

The suite has 1,353 unit and widget tests (all passing on Flutter 3.47.9, verified 2026-12-26).

Verify formatting and run static analysis:

```bash
dart format --output=none --set-exit-if-changed lib test integration_test
flutter analyze
```

### Test types

- Unit Tests
- Widget Tests
- Integration Tests (`integration_test/`; run on a device, and in CI on an Android emulator)

## Contributing

Issues and pull requests are welcome. Before opening a pull request, run the
formatting, analysis and test commands above; CI runs the same checks.

## Project status

The current status, planned work and release gates are documented in:

- [docs/audit/EXECUTIVE_SUMMARY.md](docs/audit/EXECUTIVE_SUMMARY.md) - the current audit, findings and the implementation roadmap (source of truth for planned work).
- [docs/DEVELOPMENT_PLAN_AUDIT.md](docs/DEVELOPMENT_PLAN_AUDIT.md) - current evidence-based status of all 28 development-plan tasks.
- [docs/ARCHITECTURE_BOUNDARIES.md](docs/ARCHITECTURE_BOUNDARIES.md) - current ownership rules for providers, repositories, and shared services.
- [docs/LIFECYCLE_ASSUMPTIONS.md](docs/LIFECYCLE_ASSUMPTIONS.md) - expected behavior across resume, restart, migration, and background scheduling.
- [docs/APP_SCOPE_AND_AUTH.md](docs/APP_SCOPE_AND_AUTH.md) - defines the app’s explicit local-only product scope and authentication policy.
- [docs/RELEASE_VALIDATION_MATRIX.md](docs/RELEASE_VALIDATION_MATRIX.md) - documents the required validation gates for public releases.
- [docs/PRODUCTION_DIAGNOSTICS_POLICY.md](docs/PRODUCTION_DIAGNOSTICS_POLICY.md) - outlines the safe operational monitoring policy.
- [docs/planning/](docs/planning/) - design system, feature audits (UI/UX, Quran reader, notifications, Uthmanic font) and their implementation plans.

## License

The source code is released under the [MIT License](LICENSE).

Bundled religious content and media (Quran text, adhkar and hadith collections,
adhan recordings, fonts) keep their own licenses and attribution requirements
and are not covered by the MIT License. Sources and licenses are listed in
[docs/THIRD_PARTY_ASSETS.md](docs/THIRD_PARTY_ASSETS.md) and
[docs/DEPENDENCIES_AND_LICENSES.md](docs/DEPENDENCIES_AND_LICENSES.md).

## Maintainer

Built and maintained by [Khaled Shahien](https://github.com/Khaled-shahien).
