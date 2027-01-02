# The look

The idea behind how the app looks, as the owner decided it on 2027-01-01, and what was turned down. All of it is built (P3-11 to P3-17); [`ui.md`](ui.md) says how each screen works. Read this before changing how something looks.

**Every size, color and timing needs a reason** (owner): the type scale, the spacing grid, the logo's proportions, Material's own values, or what it has to fit. The drafts are an interactive page, private to the owner: https://claude.ai/artifact/KnVcXkh4ATZGzR95x6uAax. They show how it should look, not numbers to copy.

## The idea

Memories fade, and studying makes them solid again. The logo's fading echoes stand for that, so a **stack of cards** is the app's one visual idea:
- Cards behind the top one show that there's more.
- The stack drifts apart as cards come due, and closes up after studying.
- The violet-to-pink gradient marks where studying starts or ends. Lists and settings stay plain. In the card editor, the button that creates a card has it too.

**It must never get in the way of using the app** (owner). Counts stay in words next to every picture, nothing moves without being asked to, and no animation makes the user wait.

**Turned down, so don't bring these back:** a mascot, points, confetti, streak guilt, praise such as "Unstoppable!", "All solid for today", gradients on lists or forms, gaps or outlines around the layers of the logo, cards sorted by the day they return, tall piles with one layer per card (they looked like an optical illusion), Today as a tile on phones, and for now a color and a symbol per deck (they'd need a database, sync and backup change).

## Shared pieces

- **Study gradient:** `AppGradients.study`, `#6C49BE` bottom-left to `#BB598D` top-right.
- **Card with a number on it:** a brighter version, `AppGradients.card`, `#7C4FE0` to `#D9619F`.
- Paint large areas through `GradientBox` until Flutter 3.52 (CLAUDE.md).
- White text on `AppColors.secondary` itself is too faint to read. Use the two gradients above under white text.
- **The stack is one widget,** `EchoStack` (`core/widgets/echo_stack.dart`), used by home, the deck icons and the session summary. It follows the app icon: a 3:4 card with corners of 18% of its width, and each card 62% as solid as the one above, without showing through. That replaces the lists of opacities from the drafts. `DashedOutline` (`core/widgets/dashed_outline.dart`) draws a card that isn't there.
- **Archivo** is `AppTheme.headline`; `ui.md` says where it's used.
- **The one big moment** is the burst at the end of the tutorial (`CardBurst`, P3-21): the rating colors fill the whole screen, once, for those who went through it. The owner wanted it colorful and special. Everywhere else, motion stays small.
- **Reduced motion:** ask `prefersReducedMotion` (`core/utils/reduced_motion.dart`). Every animation then becomes a plain fade of 150 ms, or nothing.

## P3-17 — Wordmark (built)

The "tight stack, bolder": "Lapse" in Archivo (weight 850, width 108%) with three echoes straight down, each cut off where a higher one covers it. It reads on dark and on white. Source: `assets/LapseLogo.svg`, drawn with `just icons`. The letters are shapes, so it needs no font. The tagline is now text in the README.

**Turned down:** letters fading out, echoes to the side, a single soft echo, and any gap or outline between layers.

## P3-11 — App icon (built)

"Rounder and bolder": the stack with rounder corners, wider steps, centered. Sources: `assets/icons/*.svg`, drawn with `just icons`. The owner also liked the fanned version, but sees no place for it.
