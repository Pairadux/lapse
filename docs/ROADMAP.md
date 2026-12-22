# Roadmap to 1.0

**Goal:** a 1.0 the owner daily-drives for their own reviews on **Linux desktop + iPhone** (installed through TestFlight, built by CI), with sync between the two.

This file is the source of truth for what's planned. Old GitHub issue numbers (`#nnn`) are context only: all were closed on 2026-12-17 with a pointer here, and stay readable on GitHub. Item IDs are stable — use them in PR bodies, HANDOFF, and DECISIONS.

**Status:** `todo` · `in-progress` · `in-review` (PR open) · `done` · `deferred` · `dropped`

**Gates:** each phase starts with the owner's OK. Phase 1 is approved as a whole (post an overview per item, then proceed). Every item after Phase 1 needs its own OK. Every merge needs an OK.

---

## Phase 0 — Foundation (no runtime change)

F-01 to F-03 shared one branch, `chore/workflow-foundation` (PR #193), as a one-time bootstrap exception to "one branch per item".

| ID | Item | Status |
|----|------|--------|
| F-01 | Agent workflow docs: CLAUDE.md, HANDOFF, ROADMAP, DECISIONS, `docs/design/` | done (#193) |
| F-02 | PR CI (`ci.yml`: format, analyze, test) and a one-time `dart format` of the codebase | done (#193) |
| F-03 | TestFlight pipeline (`testflight.yml`): compile check on iOS-touching PRs; signed upload on `v*` tags and manual runs once the Apple membership and secrets exist (`docs/setup/testflight.md`) | done (#193) — iOS compile check passed from `main` 2026-12-17; signing and upload unverified until P1-11 |
| F-04 | GitHub cleanup: close stale team PRs, milestones, and old issues; prune branches; fit the `main` ruleset to solo rebase-merge | done |
| F-05 | Phase 0 wrap-up: remove stale feature READMEs, record decisions, refresh HANDOFF | done (#194) |

## Phase 1 — Key bugs & usability

From the 2026-12-17 review. Ordered by priority. File references are as of `d7a2e76`.

| ID | Problem | Effect on the app once fixed | Status |
|----|---------|------------------------------|--------|
| P1-01 | **Leaving a study session by system back / iOS swipe-back loses the last rating and leaves sync paused until restart.** No `PopScope`; the dispose-time flush uses `ref`, which Riverpod 3 forbids in `dispose()`, so it throws before `resume()` runs. `study_session_screen.dart` (`dispose`) | No rating is ever lost; sync always resumes after a session. Back asks to end the session; the iOS edge swipe is off on this screen | done (#195) |
| P1-02 | **Review data is written wrong.** Ratings are stored as `rating.index` (0–3) but the server requires 1–4, so any "Again" makes review sync fail every cycle and server ratings are off by one. Review and session-summary timestamps are stored as local time without an offset, which the server reads as UTC. `review.dart:59-60,77`, `review_session_summary.dart:124-136`; `sync_pull_service_test.dart:153` encodes the bug | Review history syncs with correct ratings and times. Local schema v6 corrects stored reviews; the server copy is wiped and re-uploaded; `min_app_version` 0.6.1 blocks old builds | done (#196) — server migration applied; local v6 migration verified on the owner's desktop database 2026-12-17 (23 reviews corrected). Re-upload waits on signing in again (the saved session had expired) |
| P1-03 | **Rows created offline can be missed by other devices.** The server sets `updated_at` only on UPDATE, so inserted rows keep the creating device's time and can fall behind another device's pull cursor. Reviews are pulled by client-set `reviewed_at`, same problem. | Cards, decks, and reviews made offline on one device reliably reach the other. Every device re-pulls everything once after the migration | done (#197) — server migration applied 2026-12-17 |
| P1-04 | **Sync can get permanently stuck.** One row that breaks a server rule fails its whole page every cycle and blocks later tables; the server rejects reviews past 10K and nothing prunes; CSV import doesn't validate against server limits. | Sync can't wedge; bad rows are surfaced instead of silently blocking | done, three parts: **(a)** refused rows retried one by one, parked as rejected, and listed in Settings — done (#199); **(b)** server and devices keep the newest 10,000 reviews instead of rejecting more — done (#200), migration applied 2026-12-18; **(c)** CSV import skips and reports rows the server would refuse — done (#201) |
| P1-05 | **Learning steps are ignored.** Learning/relearning cards are re-queued immediately instead of when their step is due. `study_session_service.dart:85` | "Again" cards come back after their 1m/10m step, not seconds later | done (#202) — learn-ahead of up to 20 minutes when nothing else is due (owner's choice) |
| P1-06 | **Import, export, and stats are unreachable in release builds** — only in the debug-only `DevDrawer` (`dev_drawer.dart:217,278`). Related: turn the dev drawer into real app navigation (#163). | Release builds (including TestFlight) can import/export decks and open stats | done (#203) — app drawer (owner's choice) |
| P1-07 | **Settings shows controls that do nothing** (new cards/day, FSRS parameters, theme, tooltips, reduced motion; the "Sync activity" placeholder was replaced in P1-04a). | Settings only shows working options | done (#204) — also removed the Google/Apple sign-in, delete-account, and reminder-window placeholders |
| P1-08 | **Card text capped at 300 characters** (server allows 2,000). `card_form_screen.dart:39` | — | dropped — owner is happy with 300 (2026-12-21) |
| P1-09 | **Flutter 3.50 deprecates `material.dart` / `cupertino.dart` imports** (33 analyzer infos). Migrate to `material_ui` / `cupertino_ui` (new official dependencies), then drop `--no-fatal-infos` from CI and CLAUDE.md. | No runtime change; clean analyzer | done (#212) — packages still on legacy Material get the theme through `MaterialUiCompatibilityBridge`; go_router 18, flutter_riverpod 3.5; smoke-test screenshots pixel-identical to `main` |
| P1-10 | **Confirm the Supabase project is active.** Free-tier projects pause when idle; this one has been idle since ~May 2026. | Sync works at all | done — owner revived the project 2026-12-17 |
| P1-11 | **Enroll in the Apple Developer Program and finish `docs/setup/testflight.md`**, then do the first real TestFlight run (verifies F-03's signing and upload). | Lapse installs on the iPhone through TestFlight | todo — owner action, then agent verifies. Also check import on the iPhone then (paste prompt, file picker, paste box with the keyboard up) |
| P1-12 | **Verify:** deleting a nested deck reportedly breaks back navigation on mobile (noted 2026-03-09). | — | todo — not reproduced 2026-12-21: in a widget test with iOS-style pages, the edge swipe and system back both step up the decks correctly. Confirm on a phone, then close |
| P1-13 | **Tooling deprecations:** `actions/checkout@v4` runs on deprecated Node 20 (warned in CI); `supabase/config.toml` uses `auth.email.enable_signup` / `auth.sms.enable_signup`, removed in Supabase CLI v4. | No runtime change; CI and CLI keep working after upstream removals | done (#211) — every action on its Node 24 major (checkout v7, setup-java v6, upload-artifact v7, download-artifact v8, action-gh-release v3); signup keys renamed to `enabled`. `release.yml` is verified only at the next `v*` tag |
| P1-14 | **Verify Realtime after signing in.** The 2026-12-17 desktop run, with an expired session after the project was revived, failed to subscribe: timeouts, then `MissingPartition: Realtime was unable to find the expected messages partition`. Sync still works without it (pull on launch, resume, and after pushes). | Changes from the other device arrive within seconds instead of on the next sync | todo — verify after sign-in |
| P1-15 | **Linux window icon fails to load.** `main.dart` calls `windowManager.setIcon('assets/icons/icon-other.png')`, but `assets/` isn't bundled (no `assets:` in `pubspec.yaml`), so GTK logs an error and the window has no icon. | The Lapse icon shows on the window and taskbar | done (#208) — icon bundled; `StartupWMClass` added for installed builds. On Wayland only installed builds can show it (window icons set by the app are ignored) |
| P1-16 | **Study background renders as a hard violet/pink split.** `CardStack`'s `LinearGradient` (bottom-left violet → top-right pink) shows only its two end colors with a sharp diagonal edge in the bottom-left corner (seen on Linux 2026-12-18; pixel samples confirm no blend). `docs/design/ui.md` also says *radial* while the code is linear. | The study background is the intended smooth violet→pink blend | done (#207) — an Impeller bug, fixed upstream in Flutter 3.52; worked around with `GradientBox`; owner kept linear |
| P1-17 | **Due reminders throw on Linux.** `NotificationService.initialize` passes no Linux settings, so `rescheduleAll()` throws `ArgumentError: Linux settings must be set when targeting Linux platform` — after every study session (unawaited, so only logged) and when toggling reminders in Settings. Found by the smoke test 2026-12-18. The plugin may not support scheduled notifications on Linux at all. | Ending a study session on Linux raises no error; reminders work on Linux or aren't offered there | done (#206) — not offered on Linux; `just smoke` passes end to end |
| P1-18 | **Android test builds** (owner request 2026-12-20: the owner's brother will test on Android). Android release builds lacked the `INTERNET` permission (no sign-in or sync), the notifications plugin's desugaring and receivers, and real signing; nothing built or published them. | A tester installs a signed APK from the `android-test` pre-release, signs up, syncs, and updates in place | done (#209) — CI only. **No build published yet:** the owner runs `just android-keystore` once, then `android.yml` (steps in `docs/setup/android.md`) |

## Phase 2 — Toward 1.0 (candidates; each needs the owner's OK)

**Started 2026-12-20** with P1-12 still open (needs a phone) and P1-11 / P1-14 waiting on the owner. The import review is done.

**Order:** the fixes below come first, top to bottom, then the 1.0 features after them (owner, 2026-12-21; reasons in DECISIONS). 1.0 also needs P1-11, P1-12 and P1-14.

### Fixes from the 2026-12-21 review

A full read of the code, server SQL, CI and docs, before the app is used daily on two devices. **Tested** means the problem was reproduced with a throwaway test (app code) or the real migrations on an embedded Postgres (server rules); **read** means traced in the code only. File references are as of `e070f0a`. P2-01 to P2-05 can lose or block data, so they come first.

| ID | Problem | Effect on the app once fixed | Status |
|----|---------|------------------------------|--------|
| P2-01 | **Editing a card can erase its study progress.** Saving an edit writes the whole row from the copy the list handed to the editor (`card_form_screen.dart:122`). All cards caches its list and only a sync refreshes it (`filteredCardsProvider`), so that copy can be old. Tested: rate a card Easy, reopen it from All cards, fix a typo, save, and the card is new and due again. A deleted card also stays listed there, and saving it brings it back (read). | Editing text never changes a card's schedule, and All cards is current whenever it's opened | done (#222) — edits write only the text (`CardRepository.updateText`), and All cards reloads when opened and after an edit or delete. Renaming a deck had the same flaw, where it could undo a move, and is fixed the same way (`DeckRepository.rename`) |
| P2-02 | **An older offline edit overwrites a newer one from the other device.** Push runs before pull, and the server accepts any update and restamps it `now()` (`set_updated_at`), so the last device to *sync* wins, not the last edit. Tested: a card rated offline on the phone on Monday, then on the desktop on Tuesday, goes back to Monday's schedule when the phone syncs. A card deleted on one device comes back the same way. | The newest edit wins whichever device syncs first; deleted cards stay deleted. Needs a server migration | done (#223) — the server skips an update older than its row, and holds future times to its own clock. Migration applied 2026-12-22 |
| P2-03 | **Leaving the app during a study session on a phone.** The last rating is only in memory, and sync stays paused, until the study screen closes; nothing happens when the app goes to the background (`study_session_screen.dart`). Tested: on "Session Complete!", leaving without tapping Done saves nothing. If iOS then closes the app, that rating is lost. Until the screen closes, none of the session reaches the desktop, so its cards still show as due there. | Every rating is saved and sent when you leave the app, however you leave it | done (#224) — every rating is written at once, and undo takes it back, so closing the desktop window mid-study is covered too. Ratings upload when the app goes to the background and when the last card is rated. Check on the iPhone once TestFlight works (P1-11) |
| P2-04 | **A pull can fail for good, or undo an edit** (`sync_pull_service.dart`). **(a)** Tested: a pulled card whose deck this device has already purged breaks the foreign key, which fails the whole pull on every sync, so nothing new arrives again. It takes a deck deleted here over 7 days ago and an older offline change to one of its cards from the other device. **(b)** Tested: a card saved while a pull is writing its page is overwritten and marked synced. The window is short, but every app start syncs. | One orphaned row can't stop sync, and a rating saved during a sync is kept | done (#225) — a pulled card whose deck isn't on this device is skipped, and so is a review whose card isn't; each page is compared and written in one transaction, so an edit made meanwhile lands on top |
| P2-05 | **At the account limits, the server refuses edits and deletes too.** The limit triggers also run for rows that already exist. Tested: with 100 active decks (sub-decks count), renaming or deleting any deck is refused; with 10,000 active cards, so is every rating. There's no way back under the limit from the app. Refused rows are only retried once each is edited, so a refused deck strands all its cards (read). | Only new decks and cards are refused at a limit; deleting makes room; refused items can be retried together; the import preview warns before going over. Needs a server migration | todo |
| P2-06 | **The review history records the wrong interval and state** (`fsrs_service.dart:35,61`). Tested: an 18-day interval is stored as 17, and `state` is the card's state *after* the rating although `Review` documents it as the state at the time, so a card's first review can't be told apart. Scheduling is unaffected (it uses the due date). **Do this before signing in on the desktop:** the 23 local reviews can't be corrected by the app once uploaded. | History is right for stats and a future FSRS optimizer; the existing reviews are corrected by a local migration | in-review (#226) — intervals are exact, `state` is the one before the rating, and local schema v8 corrects existing reviews (checked on a copy of the owner's 23) |
| P2-07 | **Due counts freeze while the app stays open.** A deck's page keeps the counts from when it was last loaded, until an edit, a study session, or a successful sync (`deck_detail_provider.dart`). Tested: a card that comes due later still counts as 0 due, and Study then answers "All caught up!" (`deck_detail_screen.dart:120`). Mostly hits a desktop left open overnight while signed out or offline. | Counts are current whenever a deck is opened or the app gets focus | todo |
| P2-08 | **Deletes don't fully take effect.** **(a)** Tested: after Settings → Delete all study data, the deck list still shows the old decks. When signed in, the next sync downloads everything again (read). **(b)** Tested: deleting a deck from its page doesn't schedule a sync, and neither does deleting a sub-deck or card from its menu there (read), so the other device hears about it only after some later change. | Deleted things disappear at once and on every device. **Owner decision (2026-12-21):** "Delete all study data" deletes everything tied to the account, on this device and on the server. To design first: clients can't delete server rows today, and other devices only learn of deletions from tombstones | todo |
| P2-09 | **Sync can stop without you noticing** (read; `sync_service.dart`). Only Settings shows that sync is failing or signed out (the desktop's session has been expired since at least 2026-12-17). A sync requested while one is running is dropped (since P2-03, not the one after a local write), and a failed one waits for the next trigger. | A visible sign when sync needs attention; changes made during a sync go out right after it | todo |
| P2-10 | **Up and down swipes don't rate a card that scrolls.** Tested: when a card is taller than its space, scrolling takes the gesture, and phones have no rating buttons, so Easy and Again can't be given that way. Affects long lists and code blocks in portrait, and shorter cards in landscape. | Every card can be rated all four ways on a phone. | todo |
| P2-11 | **Small fixes** (read, unless marked): Ascending and Descending are swapped in All cards for every sort except Due date · the stats forecast puts cards one day early after a clock change (tested), and draws a bar for every day up to the farthest due date, so long intervals make it unreadable · a deck name may contain `::`, which import reads as sub-decks · reviews are saved without a `user_id`, so each sign-in uploads the whole history again · `/debug` and `/dev/supabase` exist in release builds (only their drawer links are hidden) · the two auth listeners don't handle errors, so a failed token refresh is logged as uncaught · any new server column breaks pulls on older builds · a card's `lapses` goes up on every Again, also while it's still being learned; FSRS and Anki count only forgetting a card in review (nothing uses the number yet). | Mostly invisible; sorting and the forecast are right | todo |

P2-01, P2-07 and P2-08a share a cause: each screen keeps a cached copy that every change has to refresh by hand, and some don't. The rule settled in P2-01 (DECISIONS, 2026-12-21): a screen's provider is `autoDispose`, so opening the screen always loads fresh, and the screen refreshes it when a route pushed on top returns. For P2-07 that means `deckDetailProvider`, plus a refresh when the app gets focus; for P2-08a, refreshing the deck list.

### Features for 1.0

From the owner's answers on 2026-12-21, in suggested order.

| ID | Item | Notes | Status |
|----|------|-------|--------|
| P2-12 | **Japanese text on cards** (#188). Furigana above kanji; bold that works next to Japanese punctuation; Japanese character shapes on every device. | First, because the furigana format goes into every card made from here on, and into the AI prompt. Stored as Anki writes it, `食[た]べる` (owner's OK), which today's Markdown leaves alone (checked). A Japanese keyboard has no `[ ]` within reach, so which brackets you *type* is a setting, for example `（ ）` or `「 」`, and they're saved as `[ ]`; one stored form keeps search, the AI prompt and the other device simple. Convert only a pair that holds just kana and directly follows kanji, since those brackets are also ordinary punctuation. Search, duplicate checks and lists must ignore the readings. Checked: `**「日本」**です` shows its asterisks instead of bold, a Markdown rule that AI-made cards will hit. The app sets no locale, so an iPhone set to English may draw kanji in their Chinese shapes (not checked on a device). The card editor also overrides Flutter's default for Linux and iOS and cuts text off mid-conversion at the 300 limit | todo |
| P2-21 | **Tags** on cards (owner, 2026-12-21: most useful when an AI makes the cards). An optional `tags` list in the JSON import and the AI prompt, edit them on a card, filter All cards by them. | Early for the same reason as P2-12: every deck generated before this has none. Needs a new server column, which breaks pulls on older builds (P2-11), so fix that first or raise `min_app_version` with it. Tags move to notes in the Note/Card split. Studying by tag can come later | todo |
| P2-13 | **Day rollover.** Everything due before the next rollover (e.g. 4am) counts as due today, not only what's due by this exact minute. | Shares its due-count logic with P2-07 | todo |
| P2-14 | **Daily new-card limit**, separate from reviews (#169), with reviews first. A setting, 20 by default, with a way to study more new cards on a day you want to. | Today every new card is due the moment it's created, and the queue sorts by due date, so an import of 300 cards also goes ahead of reviews that come due after it. Needs P2-06: counting today's new cards relies on the recorded state. Settings are per device, so decide whether this one and the rollover hour sync | todo |
| P2-15 | **Study everything due** from the home screen, across all decks. | The study screen already takes a list of decks, but loads them one after another, so mix them by due date | todo |
| P2-16 | **Fix a card while studying it.** | Ratings, and undoing one, must save only the schedule first, as edits save only the text (P2-01); otherwise the next rating writes the old text back | todo |
| P2-17 | **Work with many cards:** select several to move or delete (#162), and search inside a deck. Keep the deck header in view while scrolling (#113) if it's easy. | | todo |
| P2-18 | **Full backup and restore,** including schedules and review history. | CSV export has front and back only. Give the file a version number, and keep text apart from schedules so it survives the Note/Card split | todo |
| P2-19 | **Study screen polish:** flip a card back, or rate from either side (#128); a progress bar that shows seen and finished cards (#167). | | todo |
| P2-20 | **Basic stats,** optional: reviews done today and a streak. | Can come from the review history; doesn't need session summaries | todo |

### After 1.0

- **Reverse and cloze cards** via the Note/Card split (#149, `docs/note-card-rework-plan.md`). Not for 1.0, but new work should make it easier: see DECISIONS (2026-12-21) for the ground rules. The plan wipes local data at cutover; it must be rewritten to migrate it.
- Pausing (suspending) a card
- Importing Anki decks (`.apkg`): not a priority (owner, 2026-12-21)
- Desired-retention setting (fixed at 90%, FSRS's default)
- Light theme (the app is dark-only) · reduced motion (#168)
- Fuller stats: record session summaries (the table, repository and sync exist, but nothing writes to it); a stats screen with a real home (#152)
- Due reminders: include overdue backlog; reschedule after sync and edits (#175); reminders 1 day / 1 week before cards are due (`NotificationSettings` still stores unused `remindDueToday` / `remindOneDayBefore` / `remindOneWeekBefore` flags — the scheduler never read them)
- Full keyboard navigation (#52)

**Dropped:** card text over 300 characters (P1-08; owner, 2026-12-21).

**Done in Phase 2:**
- **Import review for AI-generated decks (owner priority).** Make import dependable for decks generated by an AI, on desktop and iPhone: nothing silently dropped or altered, a format spec short enough to paste into a prompt. Known gaps and open questions: [`docs/design/import.md`](design/import.md)
  - **done** (#214, #215, #216) — CSV hardening and a one-transaction write; JSON import and the AI prompt (`docs/import-format.md`); the Import screen with paste and preview. Decisions in DECISIONS (2026-12-20). Still to check on the iPhone once TestFlight works (P1-11): the clipboard permission prompt, the file picker filter, and the paste box with the keyboard up.
- A single line break in card text shows as a new line in study and the editor preview, not a space (#218)
- Counts of one say "1 card", not "1 cards" (#219)

### Engineering

**Engineering** (no direct user-facing change; each still needs an OK)
- `riverpod_lint` and stricter analyzer rules (`unawaited_futures`, `discarded_futures`, strict casts/inference)
- Move study-session state into a Notifier (`studySessionProvider` exists but is unused); split the 1,500-line `settings_screen.dart` (auth flows into the auth feature)
- Route by ID instead of `extra` maps (`app_router.dart:62-84`, #119)
- `drift` instead of raw `sqflite` (reactive queries replace manual `ref.invalidate`, the shared cause of P2-01, P2-07 and P2-08a; typed schema; migration tests) — new dependency
- Code-generated models (`freezed` or `dart_mappable`) — new dependency
- Dependency majors: share_plus 13, file_picker 13, flutter_local_notifications 23, fl_chart 1.x, window_manager 0.7, csv 8; drop one of `file_selector` / `file_picker`. Once share_plus, file_picker, flutter_local_notifications and flutter_timezone are upgraded, remove the `compileSdk` override in `android/build.gradle.kts` (P1-18)
- Widget tests for the study flow; a contract test checking every `toMap()` against server constraints
- Integration tests (`integration_test/`, `just smoke`): make the suite fast (the learning-step check waits a real minute; inject a clock or shorter steps), cover more flows (import/export, deck CRUD, sync with a test project), and decide whether CI runs them (Linux runner needs a virtual display)
- `SyncServiceNotifier.resume()` throws `UnmountedRefException` if it runs after the provider is disposed (the study screen's post-frame `resume()` when the whole app tears down mid-session, seen in integration tests); guard with `ref.mounted`
- **After Flutter 3.52 is stable** (the weekly `flutter-release-check` workflow fails to flag it): upgrade Flutter, replace `GradientBox` with `DecoratedBox`, delete `GradientBox` and the workflow, and drop its line from CLAUDE.md (P1-16)
- Small refactors: cache descendant IDs (#61), `ReviewStatsScreen` on a provider (#124), drop `RouteAware` from `DeckDetailScreen` (#125), extensible `AppScaffold` (#170)

## Phase 3 — Release 1.0

- Version `1.0.0` via `just bump`; tag push builds Linux/macOS/Windows releases and uploads iOS to TestFlight
- Smoke-test checklist on desktop and iPhone: create, study, sync, offline, backup/restore, and the same card studied offline on both devices (P2-02)
- Daily-drive an installed release build on the desktop: the debug build from `just run` shares its data and account, and has Clear Database and Load Mock Data in the drawer

## Deferred — public-launch hardening, not needed for a personal 1.0

CAPTCHA (#183) · account-deletion Edge Function (#184) · Google/Apple OAuth · MFA · password-reset redirect URL (#185) · generic duplicate-email message · different-account data prompt · email confirmation landing page (#158) · banned users keep access until JWT expiry (#178) · AI card generation (#155) · splash text logo (#130) · first-launch swipe tutorial (#109) · import/export performance (#176, #177) · cold-start and egress monitoring · Android release signing key · App Store (public) submission · Windows scrollbar not grabbable (#114)

**Superseded or already done (context only):** #157 Phase 7 umbrella (split across this roadmap) · #133 review rework (now P1-02/P1-04 and session summaries in Phase 2) · #132 undo (implemented)
