import 'package:lapse/features/cards/domain/card_tags.dart';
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
        { "front": "hablar", "back": "to speak", "tags": ["regular", "-ar"] },
        { "front": "comer", "back": "to eat", "tags": ["regular", "-er"] }
      ]
    }
  ]
}

- If the cards don't fit in one reply, end the block after a complete deck with valid, closed JSON, and say so. I'll ask for the rest in a new block. Lapse can't read JSON that is cut off.

FIELDS
- Use only these fields: "decks" at the top, "deck" and "cards" on each deck, "front" and "back" on each card, and "tags" on a card if it has any. Lapse skips any deck or card with another field, so no "hint", "notes", "id" or "type".
- "deck" is the deck's path: deck names separated by "::" for sub-decks, e.g. "Spanish::Verbs::Irregular". Each name is 1 to ${Deck.maxNameLength} characters. Lapse creates these decks under the deck I import into, so don't add an extra top-level deck unless I ask. Put all the cards for one deck in one entry.
- "front" and "back" are always strings in double quotes, even for numbers ("42", not 42), and are never empty.

TAGS
- "tags" is a list of short labels for finding cards across decks: part of speech, level, topic. Don't repeat the deck's name, and leave "tags" out if nothing fits.
- Reuse the same few tags, spelled the same way, in lowercase.
- Use "/" to put a tag inside a broader one, as in "people/family". Lapse also finds that card under "people", so don't add both.
- A card has at most ${CardTags.maxCount} tags of at most ${CardTags.maxLength} characters each, without commas.

LENGTH
- Each front and each back is at most ${Flashcard.maxTextLength} characters, counting Markdown symbols and furigana. Lapse skips longer cards rather than shortening them, so split a long answer across several cards.

TEXT AND FORMATTING
- Escape text as JSON requires: \\" for a double quote, \\\\ for a backslash, \\n for a line break.
- Cards display Markdown. \\n starts a new line and \\n\\n a new paragraph. In a list, put each "- " item on its own line.
- Use only **bold**, *italics*, `inline code`, lists, > quotes, links, and code blocks fenced with ```.
- Don't use LaTeX or \$...\$ math (write x^2 or x²), HTML, images, tables, or headings.

JAPANESE
- Write furigana as kana in square brackets straight after the kanji it reads: 食[た]べる, 勉強[べんきょう]する, 1人[ひとり]. Lapse shows it above the kanji.
- Bracket only the kanji, never the kana around it: お父[とう]さん, not お父さん[おとうさん].
- If more kanji come right before the word, put a space between them: 毎日 日本語[にほんご]. Lapse hides that space.
- Leave the furigana out where it would give the answer away, such as a front that asks how a word is read.

GOOD CARDS
- One fact or idea per card: the front asks or cues, the back answers briefly.
- Make each front specific enough to have one right answer.
- Don't repeat a front within a deck.''';
