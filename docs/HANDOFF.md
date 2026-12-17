# Handoff

> Overwrite this file at the end of every work unit, and whenever a session ends or context runs low. Keep it short and current: history lives in git, reasons live in `DECISIONS.md`, the plan lives in `ROADMAP.md`. Verify what it says against the code and `git` before acting on it.

**Last updated:** 2026-12-17 · **Phase:** 0 — Foundation, wrapping up → Phase 1 next

## Where things stand
- Phase 0 is merged (PR #193): workflow docs, PR CI, and the TestFlight pipeline. App code is unchanged since `d7a2e76` apart from formatting and one Info.plist key. The app works for local study on Flutter 3.50.3; known study and sync bugs are ROADMAP Phase 1.
- GitHub is clean: no open PRs or issues besides this one, only `main` plus the active branch on the remote. The `main` ruleset needs a PR, rebase-merge, and a green `check` (see DECISIONS).
- Owner's devices: Linux desktop + iPhone. The owner is enrolling in the Apple Developer Program; TestFlight signing and upload wait on that (P1-11).

## Active work
- Branch `docs/phase-0-wrapup` (F-05) — PR open, awaiting the owner's OK to merge. Find it with `gh pr list`.

## Next step
1. After the owner's OK: `gh pr merge <n> --rebase --delete-branch`, then `git switch main && git pull --ff-only`.
2. Post the Phase 1 overview, then start **P1-01** on `fix/study-back-gesture`.
3. Check whether the iOS compile check has run: `gh run list --workflow testflight.yml`. If it never got a runner, start it manually with `gh workflow run testflight.yml` (it compiles without signing until the Apple secrets exist).

## Open questions for the owner
- None right now. P1-10 (confirm Supabase is active) and P1-11 (Apple enrollment + TestFlight setup) are owner actions.

## Gotchas
- Merging: only `gh pr merge --rebase` works (the ruleset blocks squash), and the `check` job must be green.
- `flutter analyze` exits non-zero on 33 deprecation infos until P1-09; use `--no-fatal-infos` (CI does).
- Never read or commit `env.json` (Supabase secrets); its shape is in `env.example.json`.
- Riverpod 3 throws if `ref` is used in `dispose()`. Capture what you need in `initState`.
- Sync tests print stack traces on purpose (failure-path tests); "All tests passed!" is the signal.
- GitHub's macOS arm64 runners are short on capacity: the first iOS compile check was cancelled after 15 minutes without ever getting a runner. That says nothing about the workflow itself. If it keeps happening, consider a different macOS runner label.
- The TestFlight signing and upload path is unverified until P1-11. See "If the first upload fails" in `docs/setup/testflight.md`.
- The local-only branch `feat/note-card-rework` is kept as reference for the paused note/card plan. Don't delete it.
