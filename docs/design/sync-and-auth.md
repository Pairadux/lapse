# Sync & Auth Design

How Lapse stores, syncs, and authenticates. Moved out of `CLAUDE.md` on 2026-12-17. Items marked **(not implemented)** describe intended behavior that the code doesn't do yet — check `docs/ROADMAP.md` before relying on them.

## Core principle: offline-first

The app works fully without network. Sync is optional and an account is never required. No network calls happen until the user explicitly signs in.

## Auth

- **No anonymous sign-in.** Users start with `user_id = ''` (local-only). Signing in stamps all local rows with the account's id in one atomic SQLite transaction (`UserIdMigrationService`).
- **Email + password** is the baseline. Google and Apple sign-in are **not implemented** (their placeholder buttons were removed in P1-07). Apple Sign-In is required by the App Store if any social login is offered.
- **Email confirmation uses a 6-digit OTP code**, not a link: `verifyOTP(type: OtpType.signup)`. No redirect URLs or polling.
- **Password requirements:** 8+ chars, uppercase, lowercase, digit, special char. Enforced client-side and in the Supabase dashboard.
- **Duplicate email sign-up:** Supabase returns a fake success to prevent email enumeration. The UI should show a generic message regardless ("If an account with this email doesn't exist, we'll send a confirmation code") and never reveal whether the email is registered **(generic message not implemented)**.
- **Redirect URLs** are still localhost, which breaks password reset on mobile.
- **2FA/MFA:** not implemented.

## Sync engine — `lib/core/sync/`

- `SyncService` (`syncServiceProvider`) — orchestrator: debounce timer, connectivity listener, app-lifecycle listener, auth listener, pause/resume, `min_app_version` check.
- `SyncPushService` — pushes pending rows for every table.
- `SyncPullService` — pulls remote changes for every table.
- `SyncRealtimeService` — Supabase Realtime subscription; a remote change triggers a pull.
- `SyncRejectionStore` (`sync_rejections.dart`) — rows the server refused, listed in Settings → Sync issues.
- `sync_adapter.dart` — `toSupabaseRow()` / `fromSupabaseRow()`: converts SQLite 0/1 booleans to native booleans, strips/adds `sync_status`, and drops the server-only `server_updated_at`.

**Push:** guard (signed in?) → rows with `sync_status = 'pending'` → tables in FK order: decks → cards → reviews → session summaries → upsert in pages of 1,000 → `markSynced()` locally, guarded by `updated_at` so rows edited mid-push stay pending. Soft-deleted rows push too (tombstones). If the server refuses a page for a data reason, its rows are retried one by one and the refused ones become `rejected`: they aren't sent again until edited, or until **Try again** in Settings → Sync issues makes them all pending (P1-04, P2-05, see DECISIONS). At an account limit the server refuses only rows that add to the count. A network or auth failure stops the push, and the remaining tables wait for the next cycle.

**Pull:** guard → read `last_pull_timestamp` from SharedPreferences → `select().gt('server_updated_at', lastPull - 5 minutes)` per table in FK order, paginated by primary key → per remote row: no local row → insert; local `synced` → overwrite; local `pending` → newer `updated_at` wins. Reviews are insert-only, skipping rows that already exist. A card whose deck isn't on this device (deleted here and purged), or a review whose card isn't, is skipped, since writing it would break the foreign key and fail the whole pull. Each page is compared and written in one transaction, so a local edit waits for it instead of being overwritten (P2-04). `server_updated_at` is stamped by the server on every write (P1-03); the cursor advances to the newest one seen, and only if every table succeeds. If the local DB has no decks but a cursor exists, the pull starts over from scratch.

**Conflict resolution:** the newest edit wins, by `updated_at`: the time of the edit on the device that made it. The pull compares it for rows with pending changes, and the server's `keep_newest_edit` trigger skips an update older than its own row (P2-02). A skipped push still reports success, and the pull that follows brings the newer row. The server holds times in the future to its own clock.

**New server columns:** a pull leaves out columns this build's tables don't have, so adding one on the server doesn't break older builds (P2-11). A device that pulled rows before it knew the column has no values for it, so the local migration that adds the column must also call `SyncPullService.resetLastPullTimestamp()` or otherwise pull everything again.

**Triggers:**
- Debounced push+pull ~3s after a local write (`schedulePush()`).
- Sync on sign-in, on cold start with a persisted session, and when the app returns to the foreground.
- Manual "Sync now" in settings: push then pull.
- Connectivity restored: flush pending changes. An offline/online snackbar shows on transitions.
- Realtime notification: pull. The server sends one per statement, not per row, so a big import or delete stays under Realtime's rate limit (P2-08).

**Requests, retries and warnings (P2-09):**
- Every automatic trigger goes through `requestSync()`. If a sync is running or a study session is open, the request is remembered, and one sync runs right after, however many asked.
- A failed sync is tried again after 1, 5, 15, then every 30 minutes. Not while offline (coming back online syncs) or when the app is below `min_app_version`.
- `syncAttentionProvider` says why sync needs the user: signed out without asking, app too old, two failures in a row, or refused items. The home screen shows it as a cloud icon that opens Settings.
- An expired session and a normal sign-out look the same to the Supabase SDK, so `AuthService.signOut` stores a flag (`signed_out_by_user`). A saved `user_id` without a session or that flag means the user was signed out.

**Study session isolation:** `SyncService.pause()` / `resume()`. While studying, sync requests wait, Realtime ones included; ending the session runs one. When the app goes to the background, and when the last card is rated, `pushNow()` uploads without pulling, so the open session's cards can't change under it. It leaves out the review that can still be undone, because devices that already pulled a review never hear that it was deleted; that review goes with the next sync (P2-03).

**Tags** (P2-21) are a JSON list stored as text in `cards.tags`, the same on both sides, so the adapter leaves them alone. The server only checks that it's a list and at most 2,000 characters.

## Soft-delete purge

- **Server:** decks and cards are never hard-deleted. Tombstones (`is_deleted = true`) are kept forever so any device, however long offline, eventually pulls the deletion.
- **Client (on app launch, `DatabaseHelper.purgeTombstones`):** delete rows where `is_deleted = 1 AND updated_at < now - 7 days AND (sync_status IN ('synced', 'rejected') OR user_id = '')`. Pending rows with a `user_id` are never purged — they must sync first. The 7-day grace period avoids races between pull and purge.

## Review data

Reviews are append-only and the highest-volume table (~100K/year for heavy users). Two tables serve different purposes:

- **`reviews`** — per-card review history and future FSRS optimizer input (needs 1K–10K reviews). `state` is the card's state before the rating; `scheduled_days` is the interval the rating gave (P2-06). Capped at the newest 10,000 by `reviewed_at`: the server prunes each account after every insert (`prune_reviews` trigger), and each device trims itself at startup (`ReviewRepository.pruneToNewest`). Not soft-deleted; `ON DELETE CASCADE` from cards cleans them up.
- **`review_session_summary`** — one row per study session (not per day, since the last session of a day is unknowable). ~1–3 rows/day, never pruned. Intended to power historical stats: heatmaps, streaks, rating trends, time studied **(table and sync exist; sessions are not recorded yet)**.

**FSRS optimizer (future):** runs locally against the review window, fitting the scheduler's weight parameters. Only the fitted weights would sync, as a user setting.

## Sign-out and account switching

- On sign-out, the `user_id` stays in SharedPreferences; new decks and cards are still stamped with it, reviews take their card's, and sync resumes on signing back in to the same account.
- Signing in to a *different* account should prompt to keep or remove the other account's local data **(not implemented)**.
- Desktop session expiry: sync pauses; the token refreshes on the next interaction.

## Account deletion and local data

- **Server:** `ON DELETE CASCADE` from `auth.users` wipes all of a user's rows. Deleting the account from the app is **not implemented** (it needs an Edge Function; the placeholder was removed in P1-07).
- **Local:** on account deletion, prompt to keep study data locally (default) or delete everything; kept data reverts to `user_id = ''`.
- **"Delete all study data"** in settings (`StudyDataEraser`, P2-08) clears every local table — essential on desktop, where uninstalling doesn't remove app data. When signed in, it first calls the server function `delete_all_study_data()`, which deletes the account's reviews and session summaries and turns every deck and card into a tombstone without its text. If that fails, the device is left as it is. It runs inside `SyncServiceNotifier.withoutSync`, so no sync uploads or downloads rows in between. Known limit: reviews another device made offline before the delete can still arrive afterwards.
- **Restoring a backup** (`BackupService`, P2-18) writes pending rows, so they sync like edits. When signed in, a sync runs first, and the restore itself runs inside `withoutSync`. Which edit time a restored row gets is in DECISIONS (2026-12-28).
