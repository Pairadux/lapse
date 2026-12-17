# Handoff

> Overwrite this file at the end of every work unit, and whenever a session ends or context runs low. Keep it short and current: history lives in git, reasons live in `DECISIONS.md`, the plan lives in `ROADMAP.md`. Verify what it says against the code and `git` before acting on it.

**Last updated:** 2026-12-17 · **Phase:** 1 — Key bugs & usability (approved as a phase)

## Where things stand
- Phase 0 is done (#193, #194). Phase 1: P1-01 done (#195); P1-02 in review; P1-10 done (Supabase project revived by the owner).
- The `main` ruleset requires a PR, rebase-merge, and a green `check` (see DECISIONS).
- Owner's devices: Linux desktop + iPhone. The owner is enrolling in the Apple Developer Program; TestFlight signing and upload wait on that (P1-11).
- `pubspec.yaml` is at **0.6.1+7, unreleased** (bumped for the P1-02 version gate). Don't run `just bump` without the owner's OK — it tags, which publishes a release.

## Active work
- Branch `fix/review-serialization` (P1-02) — PR #196, awaiting the owner's OK to merge. **The server migration is applied** (2026-12-17, via `db push`, recorded in the migration history). Verified read-only on the server: 0 reviews, 0 session summaries, `min_app_version` 0.6.1, decks and cards untouched.
  - Client: `review.dart` stores `rating.value` (1–4) and UTC times; `Rating.fromValue`; `review_session_summary.dart` stores UTC times.
  - Local schema **v6** (`DatabaseHelper._migrateV6`): every stored review gets rating +1, a UTC timestamp, and `sync_status = pending`.
  - Server: `supabase/migrations/20261217180709_reset_review_data.sql` deletes all reviews and session summaries and sets `min_app_version` to 0.6.1.
  - Tests: `test/features/study/domain/review_test.dart`, and the v6 group in `database_helper_test.dart` (fails without the migration).

## Next step
1. After the owner's OK, merge #196. Then the owner runs the app signed in and presses "Sync now" in settings; the result should say it pushed the reviews, confirming the re-upload. Older builds can't sync any more (min version 0.6.1).
2. Start **P1-03** (offline-created rows missed by other devices' pull cursor) with its overview first. Server migration again, so RLS rules apply; dry-run first (`npx supabase db push --remote --dry-run`).

## Open questions for the owner
- None right now. P1-11 (Apple enrollment + TestFlight setup) is an owner action.

## Gotchas
- **Never apply `20261217180709_reset_review_data.sql` through the SQL editor alone.** If it isn't recorded in the migration history, a later `db push` runs the DELETE again and wipes the re-uploaded reviews. If it was applied by hand, record it with `npx supabase migration repair --status applied 20261217180709`.
- Merging: only `gh pr merge --rebase` works (the ruleset blocks squash), and the `check` job must be green.
- `flutter analyze` reports `deprecated_member_use` infos (34 as of P1-02) until P1-09; use `--no-fatal-infos` (CI does). New files that import `material.dart` add one each.
- Never read or commit `env.json` (Supabase secrets); its shape is in `env.example.json`.
- Riverpod 3 throws if `ref` is used in `dispose()`. Capture what you need in `initState`.
- go_router's `context.pop()` is imperative and ignores `PopScope`; only system back (`maybePop`) is intercepted.
- Widget tests run on a desktop host, so `isDesktop` is true: the study screen shows rating buttons and accepts Space / 1–4 keys rather than swipes.
- The v6 migration test builds a v5 database from `DatabaseConstants.createStatements`. If a future version changes the schema, that test needs its own v5 DDL.
- Sync tests print stack traces on purpose (failure-path tests); "All tests passed!" is the signal.
- GitHub's macOS arm64 runners are short on capacity; iOS compile checks may queue for a long time or be cancelled without running. PRs touching `pubspec.yaml` trigger one. The compile check itself passed from `main` on 2026-12-17.
- Supabase CLI is 3.x (via `npx`) and this checkout is linked to the project. Commands target the local Docker stack unless given `--remote`; the `just db-*` recipes already pass it where needed. `npx supabase db query --remote --read-only "..."` is a safe way to inspect server data.
- The TestFlight signing and upload path is unverified until P1-11. See "If the first upload fails" in `docs/setup/testflight.md`.
- The local-only branch `feat/note-card-rework` is kept as reference for the paused note/card plan. Don't delete it.
