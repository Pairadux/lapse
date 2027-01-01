<div align="center">
  <img src="./assets/LapseLogo.png" alt="Lapse" width="480">
  <p><b>Forget Less, Remember More</b></p>
</div>

> **New accounts are turned off while Lapse is being tested.**
> You can still install and use the app: everything except syncing between devices works without an account.

A cross-platform flashcard app with spaced repetition, built with Flutter.

> **This is a personal project and is not accepting outside contributions.**
> It started as a team school project and is now developed solo. Pull requests and issues from others will be closed without review.

## Features

- **Spaced Repetition** — FSRS algorithm for optimal review scheduling
- **Nested Decks** — Organize cards into hierarchical deck structures
- **Offline-First** — Local SQLite storage, study anywhere
- **Optional Sync** — Sign in to sync decks, cards, and reviews across devices (Supabase)
- **Cross-Platform** — Linux, macOS, Windows, Android, iOS
- **Custom Desktop UI** — Frameless window with native-themed titlebar buttons

## Tech Stack

| Layer | Technology |
|-------|-----------|
| Framework | Flutter |
| State Management | Riverpod |
| Routing | GoRouter (flat routes, platform-aware transitions) |
| Database | SQLite via sqflite |
| Sync & Auth | Supabase (Postgres + RLS, Realtime) |
| Scheduling | FSRS (Free Spaced Repetition Scheduler) |
| Desktop Titlebar | window_manager + modern_titlebar_buttons |

## Project Structure

```
lib/
├── core/
│   ├── database/       # DatabaseHelper, schema constants, migrations
│   ├── routing/        # GoRouter config, page transitions
│   ├── supabase/       # Supabase client config
│   ├── sync/           # Push/pull/realtime sync engine
│   ├── theme/          # Material 3 dark theme, colors, spacing
│   └── widgets/        # Shared components (AppScaffold, dialogs, etc.)
├── features/
│   ├── auth/           # Sign-in, local-data migration on sign-in
│   ├── cards/          # Flashcard CRUD, card browser
│   ├── decks/          # Deck management (nested hierarchy)
│   ├── import_export/  # JSON/CSV import, CSV export
│   ├── notifications/  # Due-card reminders
│   ├── settings/       # Settings screen
│   └── study/          # Study sessions, FSRS scheduling
└── main.dart
```

## Installation

### macOS (Homebrew)

```bash
brew tap Pairadux/lapse
brew install --cask lapse
```

### Arch Linux (AUR)

```bash
yay -S lapse-appimage
```

### Windows

Download the latest `.zip` from [GitHub Releases](https://github.com/Pairadux/lapse/releases), extract, and run `lapse.exe`.

### Android (test builds)

On the phone, open the [`android-test` pre-release](https://github.com/Pairadux/lapse/releases/tag/android-test), download `lapse.apk`, open it, and allow installs from your browser when Android asks. Newer test builds install over the old one and keep your data.

### Linux (Other)

Download the latest `.AppImage` for your processor (`x86_64` or `aarch64`) from [GitHub Releases](https://github.com/Pairadux/lapse/releases), make it executable, and run it:

```bash
chmod +x lapse-*.AppImage
./lapse-*.AppImage
```

## Building from Source

### Prerequisites

- Flutter SDK
- Dart SDK

```bash
git clone https://github.com/Pairadux/lapse.git
cd lapse
flutter pub get
just run        # flutter run with Supabase config from env.json (shape: env.example.json)
```

Plain `flutter run` works without `env.json`: the app runs fully offline with sign-in and sync disabled.

Debug builds add developer tools at the bottom of the app drawer: a widget preview, a Supabase page, and mock data.

## Status

Working toward 1.0. The plan and current state live in [`docs/ROADMAP.md`](docs/ROADMAP.md) and [`docs/HANDOFF.md`](docs/HANDOFF.md); the development workflow is in [`CLAUDE.md`](CLAUDE.md).

## License

This project is licensed under the [GNU General Public License v3.0](LICENSE).
