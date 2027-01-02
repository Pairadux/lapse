# Lapse — Agent Operating Manual

Lapse is a cross-platform Flutter flashcard app: FSRS scheduling, offline-first SQLite storage, optional Supabase sync. It is a **solo project** (owner: Pairadux), originally built by a school team. The goal is a **1.0 the owner daily-drives on Linux desktop + iPhone** (iPhone through TestFlight).

**Start every session by reading, in order:**
1. This file.
2. [`docs/HANDOFF.md`](docs/HANDOFF.md) — where work stands right now.
3. The current phase in [`docs/ROADMAP.md`](docs/ROADMAP.md).
4. [`docs/DECISIONS.md`](docs/DECISIONS.md) when a choice looks odd — the reason is probably logged.

Treat HANDOFF and ROADMAP as claims to verify against the code and `git`, not as ground truth.

---

## Workflow (mandatory)

### 1. Orient
- Run `git status`, `git branch --show-current`, `git log --oneline -10`, `gh pr list`.
- If HANDOFF names an active branch or open PR, continue there. Don't start a new work unit while one is unfinished unless the owner says so.

### 2. Overview before work
Before starting **any** work unit, post a concise overview to the owner:
- **What:** 1–3 bullets on the change.
- **Effect on the app:** what the user will see, or what changes in data or sync — or "no runtime change".
- **Risks / trade-offs:** only if there are any.

Gates:
- **Starting a phase** needs the owner's OK.
- **Phase 1** (key bugs & usability) is approved as a whole: post the overview for each item, then proceed.
- **Every item after Phase 1** needs its own OK before work starts.
- **Every merge** needs the owner's OK.
- Ask clarifying questions **early**, before writing code — not halfway through.

### 3. Branch
- Never commit directly to `main`.
- Batch related roadmap items into one branch and PR, each item in its own commits, so there are fewer CI runs and merges to wait for (owner, 2027-01-02). Keep apart what should be released or undone on its own. Cut the branch from an up-to-date `main`:
  `git switch main && git pull --ff-only && git switch -c <type>/<slug>`
- Name: `<type>/<short-kebab-slug>`, e.g. `fix/study-back-gesture`, `feat/new-card-limit`, `chore/material-ui-migration`.
- Types: `feat`, `fix`, `refactor`, `perf`, `test`, `docs`, `style`, `chore`, `ci`.

### 4. Commit
- Conventional commits with a lowercase imperative subject of ≤72 chars, e.g. `fix: flush pending rating on system back`.
- Use `git commit -m "subject"`, adding `-m "body"` only to explain *why*. Never use heredocs for commit messages.
- Commit at each logical checkpoint. Every commit should analyze clean and pass tests.
- Keep behavior changes, refactors, and formatting in separate commits.
- A bug fix comes with a regression test that fails without the fix, where feasible.

### 5. Verify before every push
```bash
dart format lib test
flutter analyze
flutter test
```
For UI or behavior changes, also run the app (`just run`) and say what was checked by hand — or say plainly that it wasn't.

### 6. Pull request
- Push, then `gh pr create` against `main`. **Always add labels** (a type such as `bug` / `enhancement` / `documentation` / `infrastructure`, plus an area such as `study` / `cards` / `decks` / `auth/sync`).
- Title: conventional-commit style. Body: roadmap item ID, the What / Effect on the app overview, verification done, follow-ups.
- CI must be green: `ci.yml` (format, analyze, test) on every PR, `testflight.yml` (iOS compile check) on PRs touching `ios/` or `pubspec.*`, and `android.yml` (APK compile check) on PRs touching `android/` or `pubspec.*`.

### 7. Merge — only after the owner's OK
```bash
gh pr merge <number> --rebase --delete-branch
git switch main && git pull --ff-only
```
Rebase-merge keeps each conventional commit on a linear `main`. The `main` ruleset enforces this: PRs only, rebase-merge only, and the CI `check` job must pass. If the branch is behind: `git rebase origin/main`, then `git push --force-with-lease` (own feature branches only).

### 8. Hand off
At the end of every work unit — and before a session ends or context runs low:
- Overwrite `docs/HANDOFF.md`: state, active branch/PR, next step, open questions, gotchas.
- Update the item's status in `docs/ROADMAP.md`.
- Append any decision and its reason to `docs/DECISIONS.md`.
- Commit these on the work branch (`docs: update handoff`) and push, so the state travels with the work. Word them so they're still true once the PR is merged. Work-in-progress commits are fine on feature branches.
- No PRs for docs alone (owner, 2026-12-29): each one costs a CI run and a merge. What's only known afterwards, like a finished release or a build number, goes in the next PR. Before a release PR, ask whether an Android build should follow, so one PR covers both.

---

## Architecture

- **Layout:** feature-first. `lib/features/<feature>/{data,domain,application,presentation}` for `auth`, `cards`, `decks`, `import_export`, `notifications`, `settings`, `study`, `tutorial`. Shared code in `lib/core/`: `database`, `routing`, `supabase`, `sync`, `theme`, `utils`, `widgets`.
- **Storage:** SQLite via `sqflite` (FFI on desktop) through the `DatabaseHelper` singleton. Schema in `DatabaseConstants`; schema version and migrations in `DatabaseHelper._onUpgrade`. Soft deletes (`is_deleted`) everywhere except reviews.
- **Data access:** one repository per table (`DeckRepository`, `CardRepository`, `ReviewRepository`, `ReviewSessionSummaryRepository`), exposed through Riverpod providers in `*_repository_provider.dart`.
- **State:** Riverpod 3. Deck list/detail, card list/browser, sync, and notifications use providers. `StudySessionScreen` and `SettingsScreen` still keep their own widget state.
- **Routing:** GoRouter, flat routes in `lib/core/routing/`. Deck routes pass data through `extra` maps. Page transitions: 150ms crossfade on desktop, Cupertino on iOS, Zoom on Android.
- **Scheduling:** the `fsrs` package behind `FsrsService`; `StudySessionService` builds the session queue.
- **Sync:** `lib/core/sync/` — see [`docs/design/sync-and-auth.md`](docs/design/sync-and-auth.md).
- **Navigation drawer:** `AppDrawer` (All cards, Stats, Import, Export, Settings), on screens with a menu button only — currently the deck list.
- **Debug-only:** `DevToolsSection` (bottom of the drawer), gated by `kDebugMode`. It holds the only links to `/debug` and `/dev/*`, which exist in debug builds only.
- **Commands:** `just run` (with `env.json` dart defines), `just test`, `just analyze`, `just format`, `just db-push`, `just test-db` (server rules on an embedded Postgres), `just bump` (use `--dry-run` only; see [`docs/design/packaging.md`](docs/design/packaging.md)), `just smoke` (drives the real app via `integration_test/` against a throwaway data folder; see `justfile`).

## Code style

- Follow existing patterns: `AppScaffold`, `DeckCard`, `EmptyStateWidget`, `AppLoadingIndicator`, `ConfirmDialog`.
- Write counts in UI text with `countLabel(n, 'card')` (`core/utils/count_label.dart`): "1 card", "2 cards", and when something comes back with `returnLabel` (`core/utils/day_label.dart`): "tomorrow", "on Jan 3".
- Show formatted card text with `CardMarkdown` (`CenteredCardMarkdown` on a card), and list, search or compare it through `withoutFurigana` / `isSameCardText` (`features/cards/domain/furigana.dart`), so readings like `食[た]べる` are handled in one place.
- Ask `DueRule` (`features/cards/domain/due_rule.dart`) whether a card is due, in code and in SQL, and count days with `StudyDay` (`core/utils/study_day.dart`), or `StudyDay.sqlOf` in a query: they change at 4am, not at midnight (P2-13).
- Ask for a deck's name with `DeckNameDialog.create` / `.rename` (`features/decks/presentation/widgets/deck_name_dialog.dart`): it checks the name, saves, syncs, and refreshes the pages that show decks.
- List cards with `CardTableRow` under a `CardTableHeader` (`features/cards/presentation/widgets/card_table.dart`), and get a deck's full path from `deckPathsProvider` or `deckPaths`, not by walking up its parents: decks can end up inside each other.
- New cards are counted apart from due ones and capped by the daily limit: ask `NewCardAllowance.leftToday()` each time instead of keeping the number (P2-14).
- The home screen's `homeProvider` follows `deckListProvider`: invalidate that one after changing decks, cards or reviews. Ask `isWideWindow` (`core/utils/wide_window.dart`) whether there's room for more than a phone's layout, not `isDesktop`: desktop windows can be narrow.
- Theme constants live in `core/theme/` — use `AppColors` and `Spacing` everywhere. `AppTheme.headline` (Archivo) is for the app's own headlines and big numbers only, never for cards, deck names, buttons, lists or settings; `AppGradients` marks where studying starts or ends.
- Every visual value needs a reason: the type scale, `Spacing`, the logo's proportions, Material's own values, or what it has to fit. Drafts show how it should look, not numbers to copy, and nothing is hacked together to match them (owner, 2027-01-01).
- Fly a card from one page to another with `CardFlight` on the page it lands on, and open that page as a `CardFlightPage`. Put several steps on one timeline with `AnimationController.phase` (`core/utils/animation_phase.dart`), and ask `prefersReducedMotion` (`core/utils/reduced_motion.dart`) before anything moves, not `MediaQuery.disableAnimations`: iPhones report it separately.
- Draw a stack of cards with `EchoStack` (`core/widgets/echo_stack.dart`), a deck's icon with `DeckIcon`, start studying with `StudyButton`, and fill any other button that gets the study gradient through `GradientButton`. Get a rating's name, meaning, color and swipe direction from `RatingStyle` (`features/study/presentation/rating_style.dart`).
- Keep content clear of the phone's bottom bar: `SafeArea(top: false, …)`, or `fabClearance(context)` (`core/utils/fab_clearance.dart`) as the bottom padding of a list under a plus button. A list with its own `padding` gets no such room by itself (P3-08). Give a page with a plus button `resizeToAvoidBottomInset: false`, or the button dips below the bar while a keyboard closes (P3-20).
- Paint gradients with `GradientBox`, not a `BoxDecoration` gradient: Flutter 3.50's Impeller draws large gradients with a hard edge on Linux (P1-16). Remove it after upgrading to Flutter 3.52.
- Database column names come from `DatabaseConstants` — never raw strings.
- Repositories accept an optional `DatabaseHelper` for testability.
- Save edits with writes that touch only the edited columns (`CardRepository.updateText`, `DeckRepository.rename`), and a review with `CardRepository.updateSchedule`. `update` writes every column, so pass it only a row you just read.
- Move or delete cards from a screen, one or many, with `moveCards` / `deleteCards` (`features/cards/presentation/card_actions.dart`): they ask first, write, sync, and refresh every list that shows cards.
- Make a screen's own provider `autoDispose`, and invalidate it when a route pushed on top returns (`await context.push(...)`), so lists never show old data. If the data changes with time alone, as due counts do, also call `refreshOnResume(ref)` in its `build` (`core/utils/refresh_on_resume.dart`). After an `await` in such a provider, check `ref.mounted` before using `ref` or `state`.
- Surface errors with snackbars/toasts (`AppSnackBar`) — never fail silently.
- Open and save the user's files through `userFilesProvider` (`UserFiles`), and run something that must not be interrupted behind `runWithProgress` (`core/widgets/progress_dialog.dart`).
- A new column on decks, cards or reviews also belongs in the backup file: add it to `Backup` (`features/import_export/domain/backup.dart`), and make reading it optional so older files still load.
- Store timestamps as UTC ISO-8601 (`toUtc().toIso8601String()`).
- Never use `ref` inside `dispose()` (Riverpod 3 throws). Capture what you need in `initState`.

## Supabase & security rules

- **RLS is critical.** Never assume RLS policies are correct — always verify against the Supabase docs before writing or modifying any policy. Confirm details with the owner before any change that involves or affects RLS.
- **Never store auth tokens, passwords, or PII** outside what the Supabase SDK manages. Only non-sensitive metadata (user_id UUID, sync flags) goes in SharedPreferences.
- **Never log or print tokens** — no `print(session.accessToken)` or similar.
- **Never read or commit `env.json`** — it holds Supabase secrets. Its shape is in `env.example.json`.
- **Supabase project config is our responsibility** — email confirmation, OTP expiry, CAPTCHA, custom SMTP are dashboard settings.
- **The anon key ships in the app binary** (publicly visible). RLS and privilege revocation are the real security layer, not key secrecy.
- **Applying migrations to the live project (`just db-push`) needs the owner's OK** — it changes shared server state.

### Migration & schema guidelines

- **Run `just test-db` after any change to `supabase/migrations/`,** and add a test in `supabase/tests/` for each new rule.
- **Wrap migrations in `BEGIN; ... COMMIT;`** — the Supabase CLI does NOT wrap them in transactions.
- **RLS policies: always use `(select auth.uid())`**, never bare `auth.uid()`. The subquery lets Postgres evaluate it once per statement instead of once per row.
- **RLS policies: always specify `TO authenticated`** — otherwise the policy also evaluates for `anon`.
- **Privileges: REVOKE ALL, then explicit GRANT.** Never rely on Supabase's default broad grants. Revoke everything from both `anon` and `authenticated`, then grant only the exact operations needed.
- **Index every column used in RLS policies** (`USING` / `WITH CHECK`).
- **Use custom PL/pgSQL for `updated_at` triggers** — not the `moddatetime` extension.
- **Install extensions in the `extensions` schema** — never `public`.
- **Views bypass RLS by default** — use `security_invoker = true` (Postgres 15+) if adding views.
- **`supabase/config.toml` is for local dev only** — production auth settings live in the dashboard or `supabase config push`.

### Rate limits & abuse prevention

- **Row limits per user, enforced by Postgres triggers:** decks 100 (active), cards 10,000 (active), session summaries 5,000 (total). Soft-deleted rows don't count. Limits are deliberately strict — raising them later is easy, lowering them is hard. A row over a limit is refused and shows under Settings → Sync issues. Only adding is refused, which includes bringing back a deleted row; edits and deletes always pass (P2-05). The app's copy of the deck and card limits is `AccountLimits` (`core/sync/account_limits.dart`).
- **Reviews are pruned, not limited:** the server keeps each account's newest 10,000 (`prune_reviews` trigger, `SECURITY DEFINER`), and devices trim to the same count at startup.
- **Payload limits (server CHECK):** deck name 100 chars (client 50); card front/back 2,000 chars each (client 300); a card's tags 2,000 chars as JSON (client: 10 tags of 60 chars, `CardTags`).
- **`app_config` table:** key-value server settings such as `min_app_version`. Read-only for `authenticated`; writable only by `postgres`/admin.
- **CI secrets:** `env.json` is generated at build time from GitHub secrets — never committed. iOS signing uses App Store Connect API key secrets ([`docs/setup/testflight.md`](docs/setup/testflight.md)).

---

## Docs map

| Doc | What it holds |
|-----|---------------|
| `docs/HANDOFF.md` | Current state, next step, what to do when a problem is reported, open questions, gotchas |
| `docs/ROADMAP.md` | Phases, items, status |
| `docs/DECISIONS.md` | Why things are the way they are (append-only) |
| `docs/design/sync-and-auth.md` | Sync engine, auth, soft-delete purge, review data strategy |
| `docs/design/ui.md` | Study session visuals, home, deck page and card editor layout, desktop title bar |
| `docs/design/look.md` | The idea behind the look, its shared pieces, and what was turned down |
| `docs/design/packaging.md` | Release pipeline and platform dependencies |
| `docs/design/import.md` | Import review brief: making CSV import ready for AI-generated decks |
| `docs/import-format.md` | The JSON and CSV import formats, and the prompt that makes an AI write importable decks |
| `docs/setup/testflight.md` | One-time App Store Connect / TestFlight setup |
| `docs/setup/iphone-from-mac.md` | Installing on your own iPhone from a Mac, without TestFlight |
| `docs/setup/android.md` | Android test builds: upload key, publishing, installing on a tester's phone |
| `docs/note-card-rework-plan.md` | Paused Note/Card split plan (see DECISIONS before resuming) |
| `docs/fsrs_deep_dive.md`, `docs/fsrs_implementation_guide.md` | FSRS background |
| `docs/ui-implementation-plan.md`, `docs/AI-Usage-*.md` | Historical team-era docs; may be stale |
