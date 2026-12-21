# Import — readiness for AI-generated decks

> Review brief, not a design. Written 2026-12-18 at the owner's request; ROADMAP Phase 2 item "Import review for AI-generated decks". Verify each point against the code before acting on it.

## Goal

The owner wants to generate decks and cards with an AI (asking a chatbot for, say, "60 cards on Spanish irregular verbs") and import the result instead of typing cards by hand. Import has to be dependable for that: whatever a reasonable AI produces should either import correctly or be reported clearly, with nothing silently lost or changed. This needs to work on the Linux desktop **and on the iPhone**.

## How import works today

- Entry point: the app drawer → Import opens `ImportScreen` (`lib/features/import_export/presentation/screens/import_screen.dart`, #216): pasted text or a file, a preview, then one write. Parsing, planning and writing: `DeckImportService` in `lib/features/import_export/data/import_service.dart`.
- Format: JSON (`{"decks": [{"deck", "cards": [{"front", "back"}]}]}`) or a CSV file with three columns, `deck,front,back`, separated by commas, semicolons, or tabs, and an optional header row (#214). Rules and the AI prompt: [`docs/import-format.md`](../import-format.md). `deck` is a path such as `Spanish::Verbs`; missing decks are created under the destination the user picks. Extra columns are ignored. Export writes the same layout, so a deck round-trips.
- Checks before anything is saved (P1-04c): rows with an empty side, a side over 300 characters, or a deck path with an empty name or a name over 50 characters are skipped and listed by spreadsheet row number. Blank rows are ignored. Fields stay text (`007` stays `007`).
- Option: skip cards whose front already exists in the target deck.
- Cards render as Markdown (`flutter_markdown_plus`).

## Known gaps (checked against the code, 2026-12-18)

The owner's answers to the open questions are in DECISIONS (2026-12-20). Gaps marked **fixed** were closed by the CSV hardening (#214), JSON (#215), and paste-and-preview (#216) units.

1. **Fixed (#214).** **The first row is always dropped as a header.** If the AI leaves the header out, the first card disappears without being reported.
2. **Fixed (#214).** **Spaces around `::` become part of deck names.** `Spanish :: Verbs` creates a deck named `Spanish ` with a child named ` Verbs`, separate from `Spanish::Verbs`. The same goes for leading or trailing spaces in a single deck name.
3. **Fixed (#214).** **Duplicates inside the file aren't caught.** "Skip duplicates" compares only against cards already in the deck, so the same card repeated in one file is imported twice.
4. **Fixed (#214).** **Commas only.** Semicolon-separated or tab-separated output (both common) parses as one column per row, so every row is skipped as "expected 3 columns".
5. **Fixed (#216): paste box and Paste button.** **A file is required.** On the iPhone, AI output lives in a chat app; there's no way to paste text, so it has to be saved as a `.csv` in Files first. The iOS file picker with a `csv` filter hasn't been tested yet (P1-11 blocks TestFlight).
6. **Fixed: one transaction (#214) and a preview (#216); undo declined.** **Not all-or-nothing.** Cards are written one at a time, so a failure partway through (a database error, the app closing) leaves a partial import. Nothing previews the result before writing, and nothing undoes an import except deleting the decks or cards by hand.
7. **Fixed limits.** Card sides are capped at 300 characters (P1-08; the owner is keeping it), which AI-written answers can exceed; those rows are skipped, not truncated. The server also caps each account at 100 active decks and 10,000 active cards; rows past that save on the device and show under Settings → Sync issues. Every level of a path is a deck, so generated decks reach 100 quickly, and reaching it blocks more than new decks (P2-05).
8. **Front/back only.** No tags, no reverse or cloze cards (waiting on the paused Note/Card split), and no scheduling state, so an import always creates new cards.
9. **Fixed (#215): `docs/import-format.md`.** **No written format spec.** Nothing tells the AI (or the owner) exactly what to produce: columns, quoting, how to write line breaks inside a card, which Markdown renders (code blocks, lists, tables? LaTeX isn't supported), and the length limits.
10. **Fixed (#214): a clear error.** **Encoding.** The file is read as UTF-8; a file in another encoding fails the whole import with a generic error.

## Open questions for the owner

- Is CSV the right format for AI output, or would a format that needs no quoting (JSON, or a simple Markdown layout) be less error-prone? Should import accept more than one?
- Should import accept pasted text as well as files (most useful on the iPhone)?
- Should the 300-character cap be raised before relying on AI-made cards (P1-08)?
- Is a preview step ("62 cards in 3 decks, 2 rows skipped — import?") wanted before anything is written?
- Which card types matter for generated decks (reverse, cloze), and does that make the Note/Card split a prerequisite?

## Done when

- A documented format, short enough to paste into an AI prompt, that the owner's usual AI output imports from without hand edits.
- Every row is either imported as written or reported with a reason; nothing is silently dropped, merged, or altered.
- Importing works the same on Linux and on the iPhone.
- Tests cover the gaps above that get fixed.
