# Contributing to Lapse

> **This is a personal project and is not accepting outside contributions.**
> Pull requests, issues, and comments from others will be closed without review.

The full development workflow — overview before work, branching, commits, verification, PRs, rebase-merge, and handoffs — lives in [`CLAUDE.md`](CLAUDE.md) and applies to humans and AI agents alike. Current state and plans: [`docs/HANDOFF.md`](docs/HANDOFF.md) and [`docs/ROADMAP.md`](docs/ROADMAP.md).

## Quick reference

Branches are `<type>/<short-kebab-slug>`. Commit messages and PR titles use [Conventional Commits](https://www.conventionalcommits.org/) with a lowercase imperative subject under 72 characters:

| Type | Use when... |
|------|------------|
| `feat` | Adding new functionality |
| `fix` | Fixing a bug |
| `refactor` | Restructuring code without changing behavior |
| `perf` | Improving performance without changing behavior |
| `test` | Adding or updating tests |
| `docs` | Documentation only |
| `style` | Formatting only (no logic changes) |
| `chore` | Build config, dependencies, tooling |
| `ci` | CI workflows |

**Examples:**
- `fix: flush pending rating on system back`
- `feat: add daily new-card limit`
- `refactor: move study session state into a notifier`
