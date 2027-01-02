# UI Design Notes

The idea behind the look, and what was turned down, is in [`look.md`](look.md).

Durable UI decisions. Moved out of `CLAUDE.md` on 2026-12-17.

## Study session — swipe-to-rate and card stack

**Status:** implemented (`study_session_screen.dart`, `swipeable_card.dart`, `card_stack.dart`, `flip_card.dart`, `card_flight.dart`).

**Visuals (all platforms):**
- Linear gradient background (`AppGradients.study`), filling everything below the progress bar: `AppColors.primary` (violet) bottom-left → `AppColors.secondary` (pink) top-right at 75% opacity, matching the logo's diagonal. Painted through `GradientBox` until Flutter 3.52 (see DECISIONS, P1-16).
- Card stack illusion: 1–2 offset shadow cards behind the active card (the logo's letter-echo effect). Shadow cards are blank so they never spoil the next card.
- Horizontal 3D flip (~250ms) reveals the answer.

**Touch (iOS/Android):**
- Tap to flip, then swipe to rate. Swiping before the flip does nothing. After the first flip, tapping turns the card back and forth, and it can be rated from either side (P2-19).
- Right = Good (green), Left = Again (red), Up = Easy (blue), Down = Hard (amber). Sideways says whether you knew it, and up or down that it was easier or harder than usual (P3-22).
- The card follows the finger with slight rotation and scale; 25% of the screen commits the swipe. A colored rating label fades in at the card edge while dragging.
- Haptics: light on flip, medium on swipe commit or button press.
- No rating buttons on touch screens, ever (owner, 2026-12-27).
- Furigana is half the size of its kanji and centered above it; a reading wider than its kanji pushes the text around it apart (`FuriganaText`, P2-12).
- Long text shrinks until the card doesn't scroll, from the normal 24 px down to 15 px (`ShrinkTextToFit`). Text that is already smaller, such as code, keeps its size (P2-10).
- A card too long even for that scrolls. Up at its end is still Easy, and down at its top is still Hard; left and right work from anywhere; a swipe that starts anywhere else only scrolls, even past the edge (`SwipeFromScrollEdge`).

- **A ? in the top bar** opens `SwipeHelp`: a card that covers the one being studied, with each rating on the side it's swiped to. It's solid, as anything shining through looked wrong (owner), and a tap or system back closes it (P3-21).

**Desktop:** Space flips, either way, and 1–4 rate, plus a button row. As on phones, rating needs one look at the answer first. The card slides off-screen on rate.
- The card is at most 820 × 520, in the middle of the window, with the rating buttons right below it, each showing its key (P3-02).
- Its text is 60 px for a word, smaller for a sentence, and the normal 24 px for anything longer: the largest size that takes at most a quarter of the card's height (`CardTextSize.desktop`). Headings and code grow in proportion. A card too long even at 24 px scrolls.

**Hidden furigana** (Settings → Cards, off by default; P3-07): the question shows plain kanji until it's turned over. `F`, or holding the card on a phone, shows the furigana early, and only for that question. The answer has the question's lines with furigana above it (`CardSide.reading`, `linesWithFurigana`), gray and with a short rule below, at 30 px on desktop and at most 22 px on phones, where it shrinks along with a long answer.

**Progress bar:** the bright part is the cards that are finished, the dim part behind it those rated at least once (`SessionProgressBar`, P2-19).

**Summary** (`SessionSummary`, P3-14): one stack per rating in its color, on the study gradient, in the order of the rating buttons. `SessionRecap` holds the numbers and the wording.
- The number is exact (4,000 with a comma), and more cards behind the top one mean a larger share of the session: `min(n - 1, ceil(n / largest × 4))`. So 400 Agains take no more room than 4, and a single rating is a single card. A rating that wasn't given is a dashed slot with a 0.
- The stacks share the width of the study card and its buttons (820 px at most, with its padding), and two by two on phones: the owner found four in a row too tight there. A card is a stack's card on its side, 4:3. The number is a quarter as large as the card is wide: the most that leaves "4,000" the same 15% on each side as on home. All four are the same size, so a small number doesn't look bigger.
- Text on the colors is the app's background color, and white in an empty slot, as faded white is too faint on the pink side. Done is white, because violet hardly shows on the gradient, and as wide as two stacks.
- **Text:** "8 cards are safe for over a week" if any card's next date is more than 7 days away, otherwise "You went through 25 cards". Below it: "You rated 25 cards 64 times. 9 come back tomorrow."
- **The stacks are dealt card by card,** the lowest first and the one with the number last, so you see each stack being built. A card starts to drop every 25 ms, and a full stack's last card together with the next stack's first, so the pace is even. Each drops for 300 ms (Material's `medium2`) from twice its height, clear of its stack, with `easeOutCubic`: 0.7 s altogether. An empty slot only fades in, as no card lands there. With reduced motion the stacks just fade in, for 150 ms. Done and undo work meanwhile.

**Into a session from home, and back** (P3-15): the top card of today's stack becomes the first question, and a card flies home after the session (`CardFlight`). One card moves, and the pages only fade into each other (`CardFlightPage`).
- **There, 0.6 s** (`long4`): the card lifts by 8 px, as far as the stack's cards are apart, then flies to the study card's place while it grows and takes on its shape. It turns over on the way, in the 250 ms that a tapped card takes, with the number on one side and the question on the other. Home fades out behind it once it has lifted off (350 ms after 100 ms). The rating buttons fade in from 550 ms on, and the cards behind slide out once it has landed (200 ms).
- **Back, 0.7 s:** after Done, the four stacks slide together and fade (200 ms). From there, a card twice as large as the one on home flies to the stack (500 ms) while the summary fades out (150 ms, like every page on desktop). It shows what's on top of the stack by then: a check, or a number if more came due. Then the cards behind it slide out from under it (250 ms).
- **Nobody has to wait:** a tap or Space while the card flies turns it over as soon as it lands. Ratings wait until it has landed, as the answer hasn't been seen.
- **No flight** for sessions from a deck's page, when the stack has scrolled out of view, and with reduced motion, where the pages only fade. Leaving early uses the system's usual transition, and the card is back on its stack.
- **How it works:** the page that the card lands on draws the flight, in an `OverlayPortal` above its own content. Home passes a `CardTakeoff` through `startStudy`, and the session pops with the point its stacks met at. What's on a card is laid out once and then only scaled, as fitting a card's text takes several layouts.
- The curve is `fastOutSlowIn`, which stays within 4% of the draft's. The card is seen from three times its own width away, so a wide card doesn't swing out more than a narrow one.

**Undo:** single-level. Every rating is written to the database at once, and undo writes the card back as it was and deletes the review. It works while the study screen is open, including on the summary and after leaving the app and coming back (P2-03).

## Tutorial

`TutorialScreen` (P3-21) explains the app with five cards that are turned over and rated like real ones (`TutorialStep.all`, `TutorialSession`). Nothing is saved.
- **Each card leaves only with the rating it's about.** A swipe to another side slides it back. The card rated Again comes back at the end, as it would in a session, and can be rated any way.
- **When:** phones open it at the first launch. Desktop only offers it, with a card on the empty home (`TourOffer`). Only someone without decks gets either, until they finish it, skip it or say no (`tutorialOfferProvider`, kept per device). Settings → About → How Lapse works opens it at any time.
- **It ends with the ways to get cards** (`GettingStarted`): starter decks, a deck of your own, or an import. It goes home once there are cards. "Not now" goes back to where the tutorial was started.
- **Starter decks** are in `assets/starter_decks.json`, in the app's import format, and are written by the importer: ordinary decks, and no card is added twice. Five languages with ten first words each. Japanese and Korean have the pronunciation on the back.
- **The burst** (`CardBurst`, 1.4 s): the four cards fly back in from the sides they were swiped to (300 ms each, 100 ms apart) and land as a stack. Then they grow past the screen from the lowest up (600 ms each, 50 ms apart, `easeInOutCubic`). That's close enough for all four colors to show at once as rings, like the logo's echoes, instead of filling the screen one after another. The next page opens out of the top card.
- **Skipping gets a plain 150 ms fade** (owner: the burst would annoy someone who wants to get into the app), and so does reduced motion.

## Headlines

Archivo at weight 800 (`AppTheme.headline`) is for the app's own headlines and big numbers only: the strip's headline and numbers, the number on a stack, the titles "Decks", "New Card" and "Edit Card", "What do you want to remember?", and the summary's headline and numbers. Never for cards, deck names (also not as a page title), buttons, lists or settings (owner, 2027-01-01). It ships with the app, and its license is on the license page (`addFontLicense`).

## Home layout

A strip across the top with today's state, then the decks (P3-04). `Today` (`features/study/domain/today.dart`) holds the numbers and the wording.
- **Today's stack** (`EchoStack`, P3-12): the top card has the number of cards to study, due and new together. There are as many cards behind it as there are others to study, four at most, each 8 px further right and down. Once done, it closes up (three behind), half as far apart and half as faded, with a check on top. The number and the check are half as large as the card is wide; longer numbers shrink to keep 15% free on each side.
- **Every stack** has the app icon's proportions: a 3:4 card, corners of 18% of its width, and each card 62% as solid as the one above it. That's about the share in the wordmark's echoes. A card covers the ones below instead of blending with them, as in the wordmark, so a stack looks right on any background.
- **Wording:** "13 cards are fading" and "Plus 20 new ones"; "20 new cards to learn" when none are due; "You're done for today" and "9 cards come back tomorrow". A day with nothing due and no reviews says "Nothing to study today" instead. Errors, deleting, searching and settings stay plain.
- **Strip** (`TodayStrip`): what's left to study, or "You're done for today" and when the next cards are due; the Study button, filled with the study gradient, which becomes an outlined "Study 20 more new cards" once done; reviews today, streak, new cards waiting; and the forecast as bars.
- **From 1,280 px** it's one row, below that two, and the forecast needs 760 px. Below 600 px, phones above all, it looks like part of the top bar (same color, edge to edge), has no forecast, and scrolls away with the decks (`SliverBarExtension`, which also fills the gap when an iPhone's list is pulled down). So the bar on home keeps its color when something scrolls under it. These widths grow with the system's text size (`isWindowAtLeast`).
- **A deck's icon** (`DeckIcon`, P3-13) is a small stack: solid while nothing is due, and drifting apart and fading as more of its started cards come due (`DeckWithCounts.fadedShare`). With all of them due it exactly fills the icon, and its top card is as faint as a solid stack's third. A deck without started cards is a dashed outline. Decks with sub-decks look the same: to the owner, they're decks like any other. The badge with the counts stays next to it, so the icon is never the only sign. FSRS's retrievability isn't used: it stays near 90% for cards studied on time, so it would hardly show.
- **Decks** are a table (`DeckTableRow`): cards started, to study, next review. Phones keep `DeckCard`. Sub-decks on a deck's page are `DeckCard`s everywhere.

## Card editor

You write on the card itself (P3-16, `CardFormScreen`). The side you're in shows the text as typed, and the other one shows it as it will look (`CardSideField`), so there's no preview button. Leaving a side is enough to see it formatted: click or tap anywhere else.
- **Side by side** from 840 px, Material's width for two panes, and at most 1,040 px together, its width for content. Each side then has the shape of the study card (`CardSide.largestSize`). Narrower, they're above each other and share the height. Text is 28 px, and 24 px on phones, as when studying there; formatted text shrinks down to 15 px to fit.
- **With a phone's keyboard open,** the side being written takes the room there is, and the other folds to one line (48 px) that can be tapped. The format buttons and both save buttons stay above the keyboard. Where less than 400 px are left, the tags and the count of added cards hide while you write. On an even lower screen, such as a phone held sideways, everything scrolls. Tapping outside the card closes the keyboard.
- **Format buttons** (`FormatBar`, `CardFormat`): bold, italic and code go around the selected text, and list makes each selected line an item. Furigana puts the brackets from Settings after the selected kanji, with the cursor inside; if the selected text is kana, it becomes the reading. They act on the side that was written in last. Tab skips them.
- **Tags:** one row that scrolls sideways on phones and wraps on desktop, with three suggestions after the field, so the field stays in its place while they change.
- **Errors** appear below each side from the first try to save, and go as soon as they're fixed. The first side with a problem gets the cursor. Within the last 60 characters, the side says how many are left.
- **After "Save & Add Another",** a picture of the card shrinks onto a small stack next to "3 cards added" (`AddedCards`, 300 ms), while the next card can be written already. With reduced motion, only the count changes.
- **The card type button** at the right of the top bar is a placeholder: only Basic can be picked, and nothing is stored (`CardTypeButton`).

## Menu

`AppDrawer` slides in from the left on home (P3-20).
- **Width:** 220 px, like the Settings sidebar (`Spacing.sidebarWidth`), plus a notch on that side. The wordmark spans it between margins of 16 px, so it shares both edges with the entries, and the icons stand right below the menu button.
- **Entries** (`DrawerItem`) are as tall as a button and light up like the Settings sidebar's: 12% violet, with a brighter icon under the mouse.
- **Groups** are kept apart by a gray line that fades out to the right.

## Naming a deck

`DeckNameDialog` creates and renames decks everywhere (P3-18). For a sub-deck, its title says where it goes: "New deck in Japanese".
- **Enter saves.** A problem with the name appears below the field, which keeps the cursor and a phone's keyboard, and goes with the next letter typed.
- **Within the last 10 characters** it says how many are left: a fifth of the limit, as in the card editor.

## Deck detail layout

One list, folders first, no tabs or toggles: sub-decks at the top as `DeckCard`s, a "Cards" section divider, and leaf decks show their cards directly. Cards are a table (P3-03): front, back, and when they come up next (`dueLabel`: New, Due, Today, Tomorrow, "Jan 3", "Jan 2028"). Phones have the same three columns, so long cards are cut off there; the owner preferred that to two lines per card. Search results use the same table. Header: breadcrumb plus a stats/study row, with the same gradient Study button as home (`StudyButton`; owner, 2027-01-01). Mirrors a file manager.

## All cards layout

The deck page's table (`CardTableRow`) with two more columns, the deck's full path and the tags (P3-05). They need a 900 px window, more with larger text; without them it's the deck page's three columns. The column names stay in view while the cards scroll.

## Desktop title bar

Custom title bar via `window_manager` + `modern_titlebar_buttons` on Linux and Windows; macOS keeps the native title bar.

**GTK note:** if the native GTK header bar still appears (double title bar), edit `linux/runner/my_application.cc` and replace the header bar block with `gtk_window_set_title(window, "lapse");`. `flutter build` does not regenerate this file.

## Small decisions

- **The plus button stays in place** when a keyboard opens, and is behind it meanwhile (`resizeToAvoidBottomInset: false` on home and the deck page, P3-20).
- **Dialogs** are 280 to 560 px wide, Material's limits, set in the theme.
- **Tooltips** are suppressed globally.
- **Reduced motion:** ask `prefersReducedMotion`, as iPhones report it apart from Android and Linux. The summary and the flight into a session follow it. Still planned: crossfade instead of the 3D flip, and instant dismiss.
- **AppBar scroll-under tint:** M3's default tint is kept, except on home (see Home layout). Disable with `scrolledUnderElevation: 0` in `AppBarTheme` if it starts to bother.
