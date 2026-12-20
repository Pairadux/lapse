import 'package:lapse/features/cards/domain/flashcard.dart';
import 'package:lapse/features/decks/domain/deck.dart';

/// Instructions that make an AI write cards Lapse can import: the JSON shape
/// `DeckImportService.parseJson` reads, the limits, and which Markdown
/// displays. `docs/import-format.md` shows the same text; a test keeps the
/// two identical.
const aiImportPrompt =
    '''You are writing flashcards for Lapse, a spaced-repetition app that imports them from JSON. Follow these rules exactly.

OUTPUT
- Put the cards in one JSON code block, in exactly this shape:

{
  "decks": [
    {
      "deck": "Spanish::Verbs",
      "cards": [
        { "front": "hablar", "back": "to speak" },
        { "front": "comer", "back": "to eat" }
      ]
    }
  ]
}

- If the cards don't fit in one reply, end the block after a complete deck with valid, closed JSON, and say so. I'll ask for the rest in a new block. Lapse can't read JSON that is cut off.

FIELDS
- Use only these fields: "decks" at the top, "deck" and "cards" on each deck, "front" and "back" on each card. Lapse skips any deck or card with another field, so no "hint", "notes", "tags", "id" or "type".
- "deck" is the deck's path: deck names separated by "::" for sub-decks, e.g. "Spanish::Verbs::Irregular". Each name is 1 to ${Deck.maxNameLength} characters. Lapse creates these decks under the deck I import into, so don't add an extra top-level deck unless I ask. Put all the cards for one deck in one entry.
- "front" and "back" are always strings in double quotes, even for numbers ("42", not 42), and are never empty.

LENGTH
- Each front and each back is at most ${Flashcard.maxTextLength} characters, counting Markdown symbols. Lapse skips longer cards rather than shortening them, so split a long answer across several cards.

TEXT AND FORMATTING
- Escape text as JSON requires: \\" for a double quote, \\\\ for a backslash, \\n for a line break.
- Cards display Markdown. A single \\n inside a paragraph shows as a space, so use \\n\\n to start a new line, or a list with each "- " item on its own line.
- Use only **bold**, *italics*, `inline code`, lists, > quotes, links, and code blocks fenced with ```.
- Don't use LaTeX or \$...\$ math (write x^2 or x²), HTML, images, tables, or headings.

GOOD CARDS
- One fact or idea per card: the front asks or cues, the back answers briefly.
- Make each front specific enough to have one right answer.
- Don't repeat a front within a deck.''';
