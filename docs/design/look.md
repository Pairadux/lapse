# The look

What the app should look like after P3-11 to P3-17, and every choice the owner made about it on 2027-01-01. Build from this file: it's complete without the drafts. Once an item is built, move what lasts into [`ui.md`](ui.md) and delete its section here.

**The drafts** are an interactive page, private to the owner: https://claude.ai/artifact/KnVcXkh4ATZGzR95x6uAax. An agent in the owner's account can read its source with the artifact tools. All sizes below come from it, in logical pixels, for a 1320 × 788 window and a 390 × 823 phone. They're starting points: what has to match is how it looks.

**Words used here:** *decided* means the owner chose it. *Proposed* means it's in the drafts, but the owner hasn't answered yet: show it before building on it.

## The idea

Memories fade, and studying makes them solid again. The logo's fading echoes stand for that, so a **stack of cards** is the app's one visual idea:
- Cards behind the top one show that there's more.
- The stack drifts apart as cards come due, and closes up after studying.
- The violet-to-pink gradient marks where studying starts or ends. Lists, forms and settings stay plain.

**It must never get in the way of using the app** (owner). Counts stay in words next to every picture, nothing moves without being asked to, and no animation makes the user wait.

**Turned down, so don't bring these back:** a mascot, points, confetti, streak guilt, praise such as "Unstoppable!", "All solid for today", gradients on lists or forms, gaps or outlines around the layers of the logo, cards sorted by the day they return, tall piles with one layer per card (they looked like an optical illusion), and Today as a tile on phones.

## Shared pieces

- **Study gradient:** `CardStack.backgroundGradient` over the app's background. That comes out as `#6C49BE` bottom-left to `#BB598D` top-right.
- **Top card of a stack:** a brighter version, `#7C4FE0` to `#D9619F`.
- Paint both through `GradientBox` until Flutter 3.52 (CLAUDE.md).
- White text on `AppColors.secondary` itself is too faint to read. Use the two gradients above under white text.
- Build the stack as one widget. Home, the summary and the deck icons differ only in size, step, color and content.
- **Reduced motion:** where `MediaQuery.disableAnimations` is set, each animation below becomes a plain fade of 150 ms, or nothing.

## P3-12 — Home, heading font and wording (decided)

**Today's stack** replaces the icon in front of the headline in `TodayStrip`:

| | Desktop | Phone |
|---|---|---|
| Top card | 78 × 104, radius 12 | 62 × 82, radius 12 |
| Cards to study | 4 behind, each 9 further right and down, opacity .5 / .3 / .18 / .1 | same |
| Done | 3 behind, each 4 further, opacity .75 / .55 / .38 | same |
| On the top card | how many cards there are to study, at 47% of the card's width (38% from three digits) | same |
| On the top card when done | a check, half the card's width | same |

- The Study button is a pill with the study gradient. "Study 20 more new cards" stays outlined.
- The rest of the strip (reviews today, streak, new cards waiting, forecast) stays as it is.
- **On phones, Today is part of the top bar:** the same surface color, edge to edge, with no border, margin or gap. It scrolls away with the decks. Top to bottom: the stack with the headline, the three numbers, then a Study button over the full width.

**Archivo** at weight 800 is for the app's own headlines and big numbers only: the strip's headline and numbers, the number on a stack, the titles "Decks" and "New Card", and the summary's headline. **Never** for cards, deck names (also not as a page title), buttons, lists or settings.
- Ship the font with the app. It's under the SIL Open Font License, so add its license to the app's licenses too.
- It has no Japanese, so keep the fallback from `AppTheme._withJapaneseShapes`.
- The app asks for Roboto but doesn't ship it. Body text then differs per device: on Linux it's whatever Flutter finds first. That's not part of this item, but tell the owner if it looks wrong next to Archivo.

**Wording** (`Today.headline` and `Today.detail`):

| When | Headline | Below it |
|---|---|---|
| Due and new cards | 13 cards are fading | Plus 20 new ones |
| Only due cards | 13 cards are fading | nothing |
| Only new cards | 20 new cards to learn | nothing |
| Done | You're done for today | 9 cards come back tomorrow |
| No decks (`EmptyDeckState`) | Nothing to remember yet | Make a deck, or import one |

- The owner picked "You're done for today" and asked to drop the "Next:" in front of the line below it. The other dates work the same way: "1 card comes back on Jan 3", "2 cards come back later today".
- Mind the singular: "1 card is fading", "Plus 1 new one".
- Errors, deleting, searching and settings stay plain.
- `today_test.dart`, `deck_screens_test.dart` and the smoke test check the current text.

## P3-13 — Decks that fade (decided)

A deck's icon is a small stack that drifts apart as its cards come due. It replaces the gray icon in `DeckTableRow` (44 px) and `DeckCard` (48 px on phones, 56 px on desktop).
- **Strength** is the share of started cards that aren't due: `1 - dueCount / startedCount`. `DeckWithCounts` has both. Don't use FSRS's retrievability: it stays near 90% for cards studied on time, so it would hardly show.
- **No started cards:** only a dashed outline.
- **Drawing,** in a 48 × 48 box, with `t = 1 - strength`: four cards of 20 × 27, radius 4, in the brand gradient (`primary` to `secondary`), the group centered. Each is `2.4 + 3.6t` further right and down than the one above. Opacity from the front: `1 - .62t`, `.62 - .36t`, `.4 - .24t`, `.24 - .14t`. Paint each card in the background color first, so the layers don't mix.
- The "9 due" badge stays: the icon is never the only sign.
- **To ask:** phones and sub-decks now show a folder icon for decks with sub-decks. The drafts show the stack there too, which loses that difference.
- **Parked:** a color and a symbol per deck. The owner saw them and isn't a fan for now. They'd need a database, sync and backup change.

## P3-14 — Session summary

**Decided:** one stack per rating, in its rating color, with the exact number and the rating's name on the top card. On the study gradient, in the order Again, Hard, Good, Easy.
- Desktop: top card 158 × 108, radius 14, each card behind it 8 further right and down, opacity .5 / .32 / .2 / .12. Number in Archivo at 38, name at 14, both in `#17121F`.
- **Cards behind the top one:** `min(4, n - 1, ceil(n / largest * 4))`. So 400 Agains take no more room than 4 (the owner asked), and a single rating shows a single card.
- A rating that wasn't used is a dashed slot with a 0. Numbers from 1,000 get a comma.
- The stacks drop in, 90 ms apart, in about half a second altogether, however many ratings there were.

**Proposed for phones:** two by two, with top cards of 142 × 96, a step of 6, and the number at 36. The owner found four in a row too tight, above all with three digits.

**Text:**
- "8 cards are safe for over a week" if any card's next date is more than 7 days away. Otherwise "You went through 25 cards".
- Below it: "You rated 25 cards 64 times. 9 come back tomorrow."
- **This fixes a bug:** "You reviewed 64 cards" counts ratings. The number of different cards is `_seenCount`.

**Don't lose:** undo works on the summary (P2-03), so its button must stay, though the drafts don't show a top bar there.

## P3-15 — Into a session and back (decided)

**Starting from home,** 640 ms altogether:
1. The top card lifts by 10 px (first 16% of the time), then flies to the middle and grows to the size of the study card. Curve: `Cubic(.45, .05, .2, 1)`.
2. On the way, from 20% to 85% of the time, it turns over once: the number on one side, the first question on the other.
3. Behind it, home fades into the study screen: 340 ms, after a delay of 110 ms. Nothing else moves, so the eye follows one card.
4. The rating buttons fade in from 480 ms. When the card lands, the two cards behind it slide out.

**Back to home** after Done:
1. The four stacks slide together in the middle and fade (260 ms).
2. A card with a check flies from there to home's stack (520 ms), while the summary fades out.
3. The cards behind it slide out, closed up, and the deck icons are solid.

**Watch out for:**
- The study screen loads its cards after it opens (`_loadCards`), so the first question isn't known when the button is pressed. Load it before the card takes off, or keep that side blank until it's there.
- Draw the question at its final size and scale the whole card. Fitting its text takes several layouts (`ShrinkTextToFit`), too slow for every frame.
- The question must follow the hidden-furigana setting (P3-07).
- Flutter's `Hero` with a `flightShuttleBuilder` can fly and turn a card between two routes. Desktop pages use a 150 ms crossfade (`buildPage`), so this route needs its own timing.
- Leaving a session early, and starting one from a deck's page, have no stack to fly from or to: keep today's transition there.

## P3-16 — Card editor

**Decided:** write on the card itself. Front and back look like cards. The side being edited shows the text as typed, and the other shows it formatted, with furigana, so there's no preview button.
- **Desktop:** two cards of 496 × 330 next to each other, centered in at most 1016 px. Text centered, 30 px. "Front" and "Back" small in the top left corner, and a violet edge around the one being edited. Empty sides say "Write the question" and "Write the answer".
- **Formatting buttons** below: bold, italic, code, list, furigana. They wrap the selected text. Furigana uses the brackets from Settings. Headings and quotes still work when typed.
- **Tags** as chips in one row, with a few suggestions and a field to add one.
- **Buttons:** bottom right, "Save & Add Another" outlined and "Create" with the study gradient, each showing its shortcut (Shift Enter, Alt Enter). On phones, side by side over the full width.
- After "Save & Add Another", the card shrinks towards a counter on the left ("3 cards added", with a small solid stack), and the front is ready for the next.
- The character count shows only near the limit ("12 left").

**Proposed for phones with the keyboard open** (the owner's one concern): the side being written stays large (186 px high) and the other folds to one line (50 px) that can be tapped. Formatting buttons and both save buttons stay above the keyboard. On small phones the tags hide while typing. Check it on a real phone, with the Japanese keyboard too, which adds a row of suggestions.

**A card type selector, as a placeholder** (owner, 2027-01-01: "temporary, non usable", to see where it goes before the types exist):
- A button at the right end of the top bar, so the keyboard can't cover it. It shows the current type's icon and a small arrow, and on desktop also the type's name.
- It opens a menu, each type with its own icon, name and a short line: **Basic** (`style`, "A front and a back"), **Cloze** (`short_text`, "A sentence with blanks to fill in"), **Both ways** (`swap_horiz`, "Asked from either side"), **Image** (`image`, "A picture on the card"). Picking a type puts its icon on the button.
- Until a type works, it's gray, says "Later" and can't be picked, or someone would think they'd saved a cloze card.
- **To ask:** whether releases show it. Proposed: debug builds only. Testers would tap it, and the owner had placeholders like this removed from Settings (P1-07).
- It stores nothing. Real types come with the Note/Card split (`docs/note-card-rework-plan.md`).

**Keep everything the editor does now:** required and too-long checks (the drafts don't show where errors go; below the card is the natural place), the question about duplicates, editing and deleting a card, tags that stay for the next card, focus going back to the front, the count when leaving, leaving text alone while a Japanese keyboard is still converting it, and opening from the study screen without a "Card updated" message (`confirmSave`).

## P3-17 — Wordmark (open)

The README shows `assets/LapseLogo.png`. Its four echoes run into each other and fill the holes in the letters. The owner drew it, and it stays unless a draft convinces them.
- They liked "fading out" (letters from solid to faint, with or without the icon) and then wanted to try the **tight stack** (echoes straight down), but found its effect hard to see.
- **Proposed:** the tight stack with clean layers. "Lapse" in Archivo, weight 850, width 108%, letter spacing -2 at 100 px, with three echoes, each 11 px lower, at opacity .66 / .42 / .22. Each layer is cut off where a higher one covers it. It works on white too, which the README needs.
- **Turned down:** echoes to the side, a single soft echo, and any gap or outline between layers.

## P3-11 — App icon (built)

"Rounder and bolder": the stack with rounder corners, wider steps, centered. Sources: `assets/icons/*.svg`, drawn with `just icons`. The owner also liked the fanned version, but sees no place for it.
