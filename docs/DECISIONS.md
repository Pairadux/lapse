# Decisions

Append-only log, newest first. Each entry: date, the decision, and why. Never rewrite an old entry — add a new one that supersedes it.

## 2026-12-17 — iPhone builds go through TestFlight, built by CI
- **Decision:** `.github/workflows/testflight.yml` builds on GitHub's macOS runners. It uploads on `v*` tags and manual runs, and only compile-checks on PRs that touch iOS. Signing uses an App Store Connect API key (Admin role) with Apple's cloud-managed distribution certificate (`xcodebuild -allowProvisioningUpdates`). The build number is the workflow run number.
- **Why:** the owner wants iPhone builds without using their Mac. Cloud signing needs only four secrets and no yearly certificate export. The repo is public, so macOS minutes are free. The owner is enrolling in the Apple Developer Program; until then the workflow compiles without signing.

## 2026-12-17 — Phase 0 bootstrap shares one branch
- **Decision:** F-01 to F-03 land together on `chore/workflow-foundation`, as separate commits.
- **Why:** the "one branch per item" rule, the docs that state it, and the CI it relies on don't exist until this branch merges.

## 2026-12-17 — CI analyzes with `--no-fatal-infos` for now
- **Decision:** `flutter analyze --no-fatal-infos` until P1-09 (material_ui/cupertino_ui migration), then switch to plain `flutter analyze`.
- **Why:** Flutter 3.50 reports 33 deprecation infos for `material.dart` / `cupertino.dart` imports. Warnings and errors still fail CI.

## 2026-12-17 — Fix forward with migrations (no schema reset)
- **Decision:** Phase 1 data bugs are fixed with SQLite and Supabase migrations, not the note/card plan's "reset to v1 and wipe" approach. The note/card rework (`docs/note-card-rework-plan.md`, local branch `feat/note-card-rework`) is paused. If it resumes after the owner starts daily-driving, it must migrate existing data instead of wiping it.
- **Why:** the owner wants to start from the app as it is and daily-drive it; a wipe would destroy real review history.

## 2026-12-17 — The plan lives in repo docs only
- **Decision:** `docs/ROADMAP.md`, `docs/HANDOFF.md`, and this file are the source of truth. No new GitHub issues; old issue numbers are cited as context only.
- **Why:** versioned with the code and readable by any agent without GitHub access.

## 2026-12-17 — Workflow: overview first, one PR per branch, rebase-merge on OK
- **Decision:** before any work unit, post a concise overview (What / Effect on the app). The owner's OK is required to start each phase, for each item after Phase 1, and for every merge. One branch per roadmap item named `<type>/<slug>`, conventional commits, a labeled PR, then `gh pr merge --rebase --delete-branch` after OK.
- **Why:** the owner keeps control of direction while agents do the work. Rebase-merge keeps each small conventional commit on a linear `main`, which makes history easy for the next agent to read.

## 2026-12-17 — Restart as a solo project from current `main`
- **Decision:** build up from `main` as it is. The old team PRs (#172, #186, #189, #190, #191) were closed rather than revived; anything they attempted gets rebuilt fresh if it's still wanted. Their commits remain reachable through `refs/pull/<n>/head`.
- **Why:** the owner expects better approaches exist for each, and rebasing eight-month-old PRs would cost more than rebuilding.

## 2026-12-17 — Goal: a personal daily-driver 1.0 on Linux desktop + iPhone
- **Decision:** prioritize study correctness, data safety, and desktop↔iPhone sync. Public-launch hardening (CAPTCHA, OAuth, MFA, account-deletion function) is deferred.
- **Why:** the project went from a team school project to the owner's personal tool.
