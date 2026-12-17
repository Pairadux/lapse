# Handoff

> Overwrite this file at the end of every work unit, and whenever a session ends or context runs low. Keep it short and current: history lives in git, reasons live in `DECISIONS.md`, the plan lives in `ROADMAP.md`. Verify what it says against the code and `git` before acting on it.

**Last updated:** 2026-12-17 · **Phase:** 0 — Foundation (in review)

## Where things stand
- App code is unchanged since `d7a2e76` apart from formatting and one Info.plist key: it works for local study on Flutter 3.50.3; known study and sync bugs are listed in ROADMAP Phase 1.
- Old team PRs #172, #186, #189, #190, #191 are closed, the "Sprint 1/2" milestones are closed, and 9 stale remote branches are deleted. Their commits are still reachable through `refs/pull/<n>/head`.
- Owner's devices: Linux desktop + iPhone. The iPhone gets builds through TestFlight via CI; the owner is enrolling in the Apple Developer Program.

## Active work
- Branch `chore/workflow-foundation` (F-01, F-02, F-03) — PR open, awaiting the owner's OK to merge. Find it with `gh pr list`.

## Next step
1. After the owner's OK: `gh pr merge <n> --rebase --delete-branch`, then `git switch main && git pull --ff-only`.
2. Update this file and mark F-01 to F-03 `done` in ROADMAP (on the next branch).
3. Post the Phase 1 overview, then start **P1-01** on `fix/study-back-gesture`.

## Open questions for the owner
- Two remote branches have unmerged commits and no PR: `feat-card-templates` (24 commits — card templates, superseded by the note/card plan) and `feat/fix-64-66-devdrawer-deps` (2 commits). Delete or keep?
- 30 open GitHub issues predate the roadmap, which now replaces them. Close them, or leave them open?
- `lib/features/{cards,decks,study}/README.md` are stale team planning docs. Delete?
- The unpushed local branch `feat/note-card-rework` (5 commits, paused) — keep for reference?
- P1-08: what should the card text limit be (currently 300; the server allows 2,000)?

## Gotchas
- `flutter analyze` exits non-zero on 33 deprecation infos until P1-09; use `--no-fatal-infos` (CI does).
- Never read or commit `env.json` (Supabase secrets); its shape is in `env.example.json`.
- Riverpod 3 throws if `ref` is used in `dispose()`. Capture what you need in `initState`.
- Sync tests print stack traces on purpose (failure-path tests); "All tests passed!" is the signal.
- `testflight.yml` can only be started manually (`workflow_dispatch`) once it's on `main`. On PRs it compiles without signing.
- The TestFlight signing and upload path is unverified until the Apple membership and secrets exist (ROADMAP P1-11). See "If the first upload fails" in `docs/setup/testflight.md`.
