# Handoff

> Overwrite this file at the end of every work unit, and whenever a session ends or context runs low. Keep it short and current: history lives in git, reasons live in `DECISIONS.md`, the plan lives in `ROADMAP.md`. Verify what it says against the code and `git` before acting on it.

**Last updated:** 2026-12-17 · **Phase:** 1 — Key bugs & usability (approved as a phase)

## Where things stand
- Phase 0 is done (#193, #194). Phase 1 is underway: P1-01 is in review; P1-10 is done (the owner revived the Supabase project).
- The `main` ruleset requires a PR, rebase-merge, and a green `check` (see DECISIONS).
- Owner's devices: Linux desktop + iPhone. The owner is enrolling in the Apple Developer Program; TestFlight signing and upload wait on that (P1-11).

## Active work
- Branch `fix/study-back-gesture` (P1-01) — PR open, awaiting the owner's OK to merge. Find it with `gh pr list`.
  - The fix is in `study_session_screen.dart` (`PopScope`, `_requestExit`, `_finishAndPop`, repositories captured in `initState`).
  - Tests: `test/features/study/presentation/screens/study_session_screen_test.dart`. All three fail on the old code with the original `ref`-in-dispose `StateError`.
  - Not checked by hand on a device. The iOS edge-swipe behavior can only be confirmed on the iPhone (needs P1-11).

## Next step
1. After the owner's OK: `gh pr merge <n> --rebase --delete-branch`, then `git switch main && git pull --ff-only`.
2. Start **P1-02** (review ratings stored as 0–3 instead of 1–4; local-time review timestamps). Post its overview first. It needs a local SQLite migration (v6), fixes to `review.dart` / `review_session_summary.dart` and the test that encodes the bug (`sync_pull_service_test.dart:153`), and a server data fix. The server fix is a Supabase migration: get the owner's OK before `just db-push`.
3. If the iOS compile check on #193 never ran, start it from `main`: `gh workflow run testflight.yml`.

## Open questions for the owner
- None right now. P1-11 (Apple enrollment + TestFlight setup) is an owner action.

## Gotchas
- Merging: only `gh pr merge --rebase` works (the ruleset blocks squash), and the `check` job must be green.
- `flutter analyze` reports `deprecated_member_use` infos (34 as of P1-01) until P1-09; use `--no-fatal-infos` (CI does). New files that import `material.dart` add one each.
- Never read or commit `env.json` (Supabase secrets); its shape is in `env.example.json`.
- Riverpod 3 throws if `ref` is used in `dispose()`. Capture what you need in `initState`, as the study screen now does.
- go_router's `context.pop()` is imperative and ignores `PopScope`; only system back (`maybePop`) is intercepted. That's why the study screen can `canPop: false` and still pop itself after confirming.
- Widget tests run on a desktop host, so `isDesktop` is true: the study screen shows rating buttons and accepts Space / 1–4 keys rather than swipes.
- Sync tests print stack traces on purpose (failure-path tests); "All tests passed!" is the signal.
- GitHub's macOS arm64 runners are short on capacity; iOS compile checks may queue for a long time or be cancelled without running.
- The TestFlight signing and upload path is unverified until P1-11. See "If the first upload fails" in `docs/setup/testflight.md`.
- The local-only branch `feat/note-card-rework` is kept as reference for the paused note/card plan. Don't delete it.
