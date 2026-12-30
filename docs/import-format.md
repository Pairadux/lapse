# Import format and AI prompt

Lapse imports cards from **JSON** (the format to ask an AI for) or **CSV** (what Lapse exports). This page gives a prompt that makes an AI write JSON Lapse can import without edits, then the rules for people.

## Using the prompt

1. Get the prompt: in Lapse, drawer → **Import** → **Copy AI instructions**, or copy it from below. Paste it into a new chat, then add what you want, for example: *"60 cards on Spanish irregular preterite verbs, deck Spanish::Verbs::Preterite."* To avoid pasting it every time, save it once as the custom instructions of a project or assistant in your AI app. Every chat there then follows it.
2. If you already have cards, tap **Copy my decks** on the same screen, tick the decks that matter, and paste that into the chat too. It's plain text with the full path of each deck, the tags in use, and the front and back of each card, so the AI uses your decks and doesn't repeat your cards. A list too long for most chat apps loses its tags and backs first, then its oldest cards, and both the dialog and the text say so. **Longer list, for paid AI plans** raises that limit from about 6,000 tokens to 100,000.
3. Copy the JSON block from the reply (chat apps put a copy button on code blocks). In Lapse: drawer → **Import** → **Paste**, or paste it into the box. A saved `.json` file works too, through **Choose file**.
4. Pick where the decks go (**Import into**; leave it at *Top level* if the AI had your decks, since their paths are complete) and check the preview: how many cards, which decks are new, duplicates left out, and anything that can't be imported, with where it is (e.g. *Deck 2, card 5: back is empty*). Nothing is saved until you tap **Import**, and if saving fails partway, nothing is kept.

## The prompt

````text
You are writing flashcards for Lapse, a spaced-repetition app that imports them from JSON. Follow these rules exactly.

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
- "deck" is the deck's path: deck names separated by "::" for sub-decks, e.g. "Spanish::Verbs::Irregular". Each name is 1 to 50 characters. Lapse creates these decks under the deck I import into, so don't add an extra top-level deck unless I ask. Put all the cards for one deck in one entry.
- "front" and "back" are always strings in double quotes, even for numbers ("42", not 42), and are never empty.

TAGS
- "tags" is a list of short labels for finding cards across decks: part of speech, level, topic. Don't repeat the deck's name, and leave "tags" out if nothing fits.
- Reuse the same few tags, spelled the same way, in lowercase.
- Use "/" to put a tag inside a broader one, as in "people/family". Lapse also finds that card under "people", so don't add both.
- A card has at most 10 tags of at most 60 characters each, without commas.

LENGTH
- Each front and each back is at most 300 characters, counting Markdown symbols and furigana. Lapse skips longer cards rather than shortening them, so split a long answer across several cards.

TEXT AND FORMATTING
- Escape text as JSON requires: \" for a double quote, \\ for a backslash, \n for a line break.
- Cards display Markdown. \n starts a new line and \n\n a new paragraph. In a list, put each "- " item on its own line.
- Use only **bold**, *italics*, `inline code`, lists, > quotes, links, and code blocks fenced with ```.
- Don't use LaTeX or $...$ math (write x^2 or x²), HTML, images, tables, or headings.

JAPANESE
- Write furigana as kana in square brackets straight after the kanji it reads: 食[た]べる, 勉強[べんきょう]する, 1人[ひとり]. Lapse shows it above the kanji.
- Bracket only the kanji, never the kana around it: お父[とう]さん, not お父さん[おとうさん].
- If more kanji come right before the word, put a space between them: 毎日 日本語[にほんご]. Lapse hides that space.
- Leave the furigana out where it would give the answer away, such as a front that asks how a word is read.

GOOD CARDS
- One fact or idea per card: the front asks or cues, the back answers briefly.
- Make each front specific enough to have one right answer.
- Don't repeat a front within a deck.
````

## What import does

- **Decks:** each path is created under the destination deck you pick. A deck that already exists there (same name, same parent) is reused.
- **Trimming:** spaces around deck names and around each side are removed, as the editors remove them. `Spanish :: Verbs` is the same deck as `Spanish::Verbs`.
- **Duplicates:** with *Skip duplicate cards* on, a card is skipped if its front already exists in its deck or appears earlier in the file. Fronts are compared exactly, so `Hablar` and `hablar` differ. Furigana that only one of two fronts has is ignored, so `食[た]べる` is a duplicate of `食べる`; with different readings, as in `辛[から]い` and `辛[つら]い`, both are kept.
- **Tags:** extra spaces and repeats are dropped, and `Verb` and `verb` count as the same tag. A slash puts a tag inside another: a card tagged `people/family` is also found under `people`. A card skipped as a duplicate doesn't pass its tags on to the card that's already there.
- **Skipped and listed:** a deck or card with a missing or unknown field, a front, back or deck that isn't a quoted string, an empty side, a side over 300 characters, an empty deck name or one over 50 characters, a deck with no cards, or tags that aren't a list of quoted texts, are too many or too long, or contain a comma.
- **Whole import fails, with a message:** the file isn't UTF-8; the JSON isn't valid (the message gives the line and column); there's no `"decks"` list at the top; or the top level has another field. Nothing is saved, and the same goes for a failure while saving.
- Lapse treats the file as JSON when it starts with `{`, or with `[` followed by `{`. Anything else is read as CSV.

## CSV

Lapse exports CSV and imports it back. For AI output, JSON is safer: a quoting mistake in CSV can shift text between columns.

- Three columns, `deck,front,back`, with `deck` a path as above. A header row is optional, and is recognised only if it starts with `deck,front,back` (any letter case).
- A fourth column, `tags`, holds a card's tags separated by commas, in double quotes if there's more than one: `"verb, n5"`. It needs the header `deck,front,back,tags`, which is what Lapse exports.
- Columns are separated by commas, semicolons or tabs: whichever comes first in the file, outside quotes.
- Put a field in double quotes if it contains the separator, a double quote, or a line break, and double any quotes inside it: `"He said ""hola"", then left"`.
- A row with more columns than the header names (or three, without a header) is skipped, since that usually means a field needed quotes. Extra columns that the header names are ignored.
- Skipped rows are numbered as a spreadsheet shows them, from 1.

## Furigana

- `食[た]べる` shows た above 食. This is how Anki writes it, and how Lapse stores and exports it.
- The brackets must hold only hiragana or katakana, and come straight after kanji or digits. Anything else in brackets is shown as written.
- The reading goes above all the kanji and digits before it. Where that's too many, a space marks where the word starts, as in `毎日 日本語[にほんご]`; the space isn't shown.
- Lists, search and duplicate checks skip the readings.
- The card editor also takes readings in `（ ）` or `「 」`, whichever Settings → Cards says, and saves them in `[ ]`. Import doesn't: it reads only `[ ]`, so that it never changes text.

## Markdown on cards

Cards render GitHub-flavoured Markdown (`flutter_markdown_plus`), except that a single line break shows as a new line, as it does in the card editor; a blank line starts a new paragraph, and bold and italics work next to Japanese text, where standard Markdown often shows the asterisks. Links open in the browser. LaTeX isn't supported. Tables, headings and images do render but haven't been checked on the study card, so the prompt leaves them out.

*For maintainers:* the app copies the same prompt (`aiImportPrompt` in `lib/features/import_export/domain/ai_import_prompt.dart`), and a test fails if the two differ: change both together. Its limits come from `Flashcard.maxTextLength` and `Deck.maxNameLength`, and its fields from `DeckImportService.parseJson`.
