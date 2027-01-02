# Decisions

Append-only log, newest first. Each entry: date, the decision, and why. Never rewrite an old entry — add a new one that supersedes it.

## 2027-01-02 — The tutorial, as chosen from the drafts (P3-21)
- **Decision** (owner, 2027-01-02): the five-card session, "by far the best pick". Turned down: one card swiped all four ways, and one page to read.
- **A burst of color at the end,** so that finishing feels special (owner), but never after Skip.
- **Desktop offers the tour with a card on the empty home,** not with a line of text below the button: the owner tends to skip small text and would have missed it.
- **Starter decks are first words in five languages.** The owner asked for the five most popular on Anki, which doesn't publish numbers. These are the top five after English in Duolingo's 2023 report: Spanish, French, German, Japanese, Korean. English is left out, as the answers are in English.
- **No deck about Lapse itself:** it would quiz people about the app for months.
- **The tutorial has its own small session** instead of `StudySessionScreen`, which reads and writes the database and pauses sync. Both use the same card, swipe, stack and button widgets.

## 2027-01-02 — The tutorial's outline (P3-21)
- **On phones, it starts by itself at the first launch** (owner). A small **?** on the study screen opens an overlay with the four swipes, for when someone has forgotten them.
- **On desktop, only an offer** (owner): something small that asks whether you'd like a tour, never a tutorial that opens by itself. The owner doesn't like being handed one in a desktop app.
- **A sample deck is optional,** never added by itself. What's in it isn't settled: things Lapse can do that the tutorial leaves out, or starting points to pick from, such as first words in a few languages (both the owner's ideas).

## 2027-01-02 — Larger batches, fewer merges
- **Decision** (owner, 2027-01-02): related items share a branch and a PR, one or more commits each. Replaces "one branch per roadmap item" (2026-12-17).
- **Why:** every PR costs a CI run, a merge, and another run on `main`, which is time spent waiting instead of building and testing.

## 2027-01-02 — Left is Again and down is Hard (P3-22)
- **Decision** (owner, 2027-01-02): on phones, Again and Hard swap places. Right stays Good and up stays Easy. No reason was on record for the old directions.
- **Why:** people expect left to mean "no". Someone who forgot a card and swiped left recorded Hard, which counts as remembered, so the card stayed away too long. After a card's first look, Good and Again are also the most used (67 of the owner's 94 such ratings so far), and sideways is the easiest way to swipe. On a card that scrolls, Again now works from anywhere and not only at the top.
- **Turned down:** Hard and Easy on left and right. Anyone who simply knew a card would swipe right and record Easy, and it would come back too late.
- **Why now:** the owner has hardly studied on a phone, and the testers would otherwise learn the old directions from the tutorial (P3-21).

## 2027-01-02 — The menu's look, and a plus button that stays put (P3-20)
- **Decision** (owner, 2027-01-02, from four drafts): the drawer stays a plain panel, with the wordmark from margin to margin, and it's only as wide as the Settings sidebar. In the first draft the logo sat in a 304 px panel and "just looks like it's there" (owner).
- **Turned down:** the menu as a card with two echoes behind it (a little too much, and sliding in would look wrong), a second line under each entry, and a small menu below the button on desktop, which would have made two menus.
- **The lines between groups fade out** (the owner asked for a subtle gradient). They're gray, as violet to pink marks where studying starts or ends.
- **The plus button doesn't rise with the keyboard** (owner). Flutter counts the phone's bottom bar as 0 px tall while any of the keyboard shows, so the button followed it down below the bar, then jumped up. Home and the deck page no longer resize for the keyboard; the deck page's contents still end above it, for its search. The button is behind the keyboard meanwhile.

## 2027-01-02 — The share sheet comes from the middle of the screen (P3-19)
- **Why not from the button that was tapped:** iOS needs a position, but only an iPad shows the sheet next to it. Export and backup share one place that opens the sheet (`shareFile`), which would need the button's position passed through both flows. Worth it only if Lapse is made for iPads.

## 2027-01-02 — iPhone builds from a Mac, before Apple enrollment (P1-11)
- **Decision** (owner, 2027-01-02): install Lapse on the owner's iPhone from their Mac with a free Apple account, so the phone checks don't wait for enrollment. TestFlight stays the goal for 1.0 and for testers, as these builds stop opening after 7 days.
- **Flutter's changes to the iOS project are kept:** iOS 15 as the minimum instead of 13, and every plugin except `share_plus` through Swift Package Manager. Flutter 3.50 makes them on every local build, so leaving them out would bring them back each time.

## 2027-01-01 — A dialog asks for a deck's name (P3-18)
- **Decision** (owner, 2027-01-01, from three drafts): a small dialog for new decks and for renaming, on every screen size, instead of a page for a single field.
- **Turned down:** naming the deck right in the list, which the owner liked best for its looks. It needs a version each for the table, the phone's cards, a page without decks, and a deck's own page. A sheet on phones would have made two layouts for one field.
- **Renaming has no delete button,** unlike the page it replaces: a deck's page and its menu both have one.
- **The width limit for dialogs is in the theme** (Material's 280 to 560 px). Only the confirm dialog had it, and the deck picker stretched across the window.

## 2027-01-01 — Details of the card editor (P3-16)
- **The furigana button adds brackets after the kanji,** instead of around the selected text as in the draft: `（食）` isn't a reading. Selected kana does get wrapped, as it's what was typed for one.
- **The settings button left the editor's top bar,** as in the draft. The card type button takes its place at the right end, and the brackets are still set in Settings.
- **The hint hides while you're in an empty side.** The cursor would stand in the middle of it.
- **The next card can be written while the last one still flies to the count,** which the draft waited for. It's a picture of the card, so the fields are free at once.
- **A failed save says so.** Before, an error while writing the card to the database was never shown.

## 2027-01-01 — Details of the flight into a session (P3-15)
- **Each page draws the flight that lands on it,** not Flutter's `Hero`. A `Hero` ties a flight to the page transition, with one length and one curve, and drops taps meanwhile. Here the card lands after the pages have faded, turning it over in flight counts, and the way back starts only once the stacks have met.
- **The check card comes up through the fading summary** instead of appearing on top of it. In the draft it popped up at full strength over the last of the stacks. Home also shows 0.2 s sooner than in the draft.
- **Timings are Material's closest ones:** 600 ms for the draft's 640, 500 for 520, 350 for 340. The rating buttons only fade in: the draft also moved them up by 16 px, but one thing should move.
- **Leaving early on an iPhone** slides the session away as before, but home stays still below it instead of moving along. Home can't be tied to the session's transition while a card flies off it.

## 2027-01-01 — Details of the session summary (P3-14)
- **The cards have one flat color each,** the rating's. The draft mixed in a little violet, which had no reason behind it.
- **The numbers come from the session's reviews** (`SessionRecap`), not from counters kept next to them. Undo then needs nothing of its own, and a card deleted while studying no longer counts.
- **The cards drop one by one, as in the draft.** The first version moved whole stacks, with a curve that covered 62% of the way in a tenth of the time, and the owner missed the effect right away (2027-01-01). When something in a draft moves, compare its curve and what moves with the draft's before simplifying, and say so if it changes.
- **A session without any rating says "No cards rated":** the cards failed to load, or all were deleted. The drafts didn't cover it.

## 2027-01-01 — Visual values come from a rule, not from copying a draft
- **Decision** (owner, 2027-01-01): what we build should be as close to the drafts as it can be done properly, with a reason behind every size, color and timing. Don't hack something together to make it look exact.
- **What changed:** each stack had its own sizes and opacities, rounded differently in every draft. They now share the app icon's proportions and one rule for fading. Headlines use the app's type scale (24 and 22 px) instead of 23 and 20. The gap above Today on a pulled-down iPhone list is filled by how far it was pulled, instead of by a shadow of a fixed height.
- **What it costs:** a few pixels' difference from the drafts.

## 2027-01-01 — Details of the new home screen (P3-12)
- **The stack shows a card behind the top one only if there's another to study,** up to the four in the draft. With one card left, four echoes would say there's more. The summary's stacks follow the same rule (P3-14).
- **"Nothing to study today" stays** for a day with nothing due and no reviews. The drafts didn't cover it, and "You're done for today" would praise a day without studying.
- **Archivo is the official static file,** not the variable font: one weight is all the app uses, at 190 KB instead of 660 KB.

## 2027-01-01 — The look: memories fade, studying makes them solid (P3-11 to P3-16)
- **Decision** (owner, 2027-01-01, from two rounds of drafts): the logo's fading echoes become the app's visual idea. Stacks of cards stand for what there is to study, they drift apart as cards come due, and they close up after studying. The gradient marks where studying starts or ends; lists, forms and settings stay plain.
- **How much a deck has faded** is the share of its started cards that are due. An estimate of memory (FSRS's retrievability) stays near 90% for cards studied on time, so it would hardly show, and the counts are loaded already.
- **Every deck gets the same stack icon,** also one with sub-decks, which had a folder on phones: it's a deck like any other, and opening it shows what's inside.
- **The summary shows a stack per rating,** with a few echoes at most, so its size stays the same however many ratings there were. Turned down: cards sorted by the day they return, which shows too much of the scheduling, and piles as high as their count, which looked like an optical illusion.
- **Archivo only for the app's own headlines and big numbers,** never for cards, deck names or buttons. The app asks for Roboto without shipping it, so headings look different on each device.
- **Wording** is warm where the user starts, finishes or has nothing yet. Errors, deleting and searching stay plain.
- **Turned down:** a color and symbol per deck for now, a mascot, points, confetti, and praise such as "Unstoppable!".

## 2027-01-01 — The card editor gets a placeholder for card types (P3-16)
- **Decision** (owner, 2027-01-01): the new editor has a card type button in its top bar before any type but Basic exists. The others are gray and can't be picked. Releases show it too.
- **Why:** the owner wants to see where it goes and how it looks before the types are built, and to have it there while testing. It's an exception to the rule that placeholders are removed rather than kept as "coming soon" (P1-07), so it goes as soon as types work or the plan changes.

## 2027-01-01 — Practice instead of a quiz mode
- **Decision** (owner, 2027-01-01): a tester's quiz mode becomes Practice, later: the normal card screen over cards from one deck, which saves nothing to the schedule and ends with a score.
- **Why not count the answers:** they'd change a schedule built from reviews at the right time. **Why no multiple choice:** recognizing an answer is easier than recalling it, and wrong options from the same deck only suit vocabulary.

## 2027-01-01 — A new wordmark (P3-17)
- **Decision** (owner, 2027-01-01, from drafts): the README's wordmark is "Lapse" in Archivo with three echoes straight down.
- **Why:** the old one's four echoes mixed with each other and filled the holes in the letters. Now each layer stops where a higher one covers it, and the font is the one the app's headlines get.

## 2027-01-01 — App icons are drawn from SVG files (P3-11)
- **Decision:** `assets/icons/icon-other.svg` and `icon-apple.svg` are the sources, and `just icons` draws every icon and splash image from them. It needs `resvg`.
- **Why:** there were only PNGs, and the splash images had been made by hand, so a change meant exporting each again.

## 2026-12-30 — Linux releases are built for arm64 too (P3-09)
- **Decision:** the Linux release job runs twice, on GitHub's x86_64 and arm64 machines, with the same four package formats. The AUR package lists both architectures.
- **Why:** the owner's laptop is an M2 MacBook Air on Asahi Linux. Fastforge handles arm64 by itself, so every format comes at no extra work.
- **16K pages:** Asahi's kernel uses 16K memory pages and refuses a library aligned for less, while GitHub's arm64 machine uses 4K and wouldn't notice. The build checks every packaged library instead.
- **Cost:** a release waits for a fourth build, and Flutter is cloned from its repository there, since it has no SDK download for arm64 Linux.

## 2026-12-30 — Screens make room for the phone's bottom bar instead of hiding it (P3-08)
- **Decision:** content ends above Android's button bar and the iPhone's home bar, by the amount the phone reports. The study screen's gradient still goes on behind it.
- **Why not hide the bar** (the owner asked about both): Android brings a hidden bar back with a swipe up from the bottom edge, and swiping up on the study card means Easy.

## 2026-12-30 — What comes after 1.0, in the owner's order
- **Decision** (owner, 2026-12-30): settings sync, renaming tags, a proper stats screen, cloze cards, reminders, then images. The full list is in the roadmap, After 1.0.
- **Why cloze and not reverse:** the owner studies to understand Japanese, not to produce it. **Why images later:** they need file storage, syncing and backups.

## 2026-12-29 — Furigana can stay hidden until a card is turned over (P3-07)
- **Decision** (owner, 2026-12-29, from drafts): a setting per device, off by default. A question then shows plain kanji; `F` on desktop, or holding the card on a phone, shows its furigana, once for that question. The answer starts with the question's lines that have furigana, in smaller gray text.
- **Why the line above the answer:** 145 of the owner's 241 cards have furigana on the front and 3 on the back, so without it, turning a card over would never show the reading. Only lines with furigana, because grammar cards ask in English about a line of Japanese, and repeating the question crowds the card. It goes by line, so one that mixes both languages is shown whole.
- **Why a peek:** many cards ask about a particle, and not knowing the kanji around it shouldn't cost the card. It doesn't affect the rating; the user judges that.
- **Turned down:** the line at the top edge of the card, too far from the answer on a phone, and the whole question above the answer.

## 2026-12-29 — Decks can be copied as text for an AI (P3-06)
- **Decision** (owner, 2026-12-29): the Import screen gets **Copy my decks**, next to the AI instructions: plain text with each deck's full path, the tags in use, and `front → back` per card. The user ticks which decks. The CSV export stays as it was.
- **Why not the CSV:** it's a file, covers one deck, leaves out empty decks, and gives a sub-deck's path without its parents, so an AI could put cards in the wrong place.
- **Length:** the owner wants it never to be more than the AI can take. The limit is about 6,000 tokens, since ChatGPT's free plan takes about 12 pages in one message; the switch for paid plans raises it to 100,000, half of what Claude's hold, and is remembered per device. A switch rather than a number, since few people know what to enter.
- **What goes first:** tags and backs, then the oldest cards. Import finds duplicates by their front, so the fronts matter most. The text says what's missing, or the AI would take it for everything.
- **Tokens are estimated:** a quarter per ASCII character and one for any other, so Japanese counts as longer. Each AI counts differently, and a real tokenizer would be a new dependency for one of them.

## 2026-12-29 — All cards is the deck page's table, with the deck and tags (P3-05)
- **Decision** (owner, 2026-12-29, from drafts): All cards lists cards in the same table as the deck page, plus two columns: the deck's full path (`Japanese › Words`) and the tags. Windows under 900 px, phones above all, leave those two out.
- **Why:** the old rows had the same problem as the deck page, text on the left and a badge a full screen away. The list mixes decks, and it didn't say which deck a card is in.
- **Cost:** phones no longer show tags in the list. They can still be filtered by, and are on the card. A second line for them would undo the owner's choice of one line per card (P3-03).
- **Decks inside each other** get a path that stops where it would repeat. Two devices moving decks before they sync can cause it, and building paths then ran until memory was full. Before this only export and import built them; now All cards does each time it opens.

## 2026-12-29 — Desktop gets its own layout, in a window of any size (P3-02 to P3-04)
- **Decision** (owner, 2026-12-29): the study card gets a largest size, the deck page becomes a table, and home gets a strip with today's numbers above a table of decks. Home isn't centered. Phones keep their study screen, and get the table and a small stats card.
- **Why:** with one deck and nothing due, a wide window was almost black, and a row's two ends were 1,500 px apart.
- **Not a fixed window size:** tiling window managers ignore the size an app asks for, so it would have to be locked, which hurts long cards and other screens. A smaller window would still look empty.
- **Study text grows in proportion** instead of only the main text, or code would be tiny next to a 60 px word. The cost of a smaller card: very long cards scroll sooner than in a card that filled the window.

## 2026-12-28 — Sign-ups are off while friends test (P3-01)
- **Decision** (owner, 2026-12-28): "Allow new users to sign up" is off in the Supabase dashboard, and the owner adds each tester under Authentication → Users → Create new user, with a password and auto-confirm. The releases stay public; the README says new accounts are turned off.
- **Why:** the owner wants a handful of friends to test before deciding on a public launch. An account made in the dashboard is the same as one made in the app, so testers keep theirs if sign-ups open later.
- **Not Send invitation:** the project's email links still point to localhost, and no custom SMTP server seems to be set, so Supabase emails only members of its team.
- **Cost:** the owner knows each tester's password, and the app has no way to change it while signed in.
- **Room on the free tier:** a heavy account (5,000 cards, 10,000 reviews) takes about 10 MB of the 500 MB, measured on the embedded Postgres. The database size runs out first, at 40 to 50 such accounts.

## 2026-12-28 — The release builds on pinned images (P3-01)
- **Decision:** `release.yml` builds Linux on `ubuntu-24.04` and Windows on `windows-2022`. PRs that touch the workflow run its three builds without publishing.
- **Why:** the first `v0.7.0` run failed: `ubuntu-latest` had moved to an rpm whose build folders fastforge doesn't know, and `windows-latest` to Visual Studio 2026, which refuses a header flutter_local_notifications 19 uses. Nothing was published, so the tag was moved to the fixed commit instead of using up a version number.
- **Later:** GitHub will retire these images. Newer ones need a fastforge that handles rpm 4.20 and flutter_local_notifications 23.

## 2026-12-28 — 0.7.0 comes before 1.0 (P3-01)
- **Decision** (owner, 2026-12-28): Phase 3 starts with an interim release, 0.7.0, for the owner's desktop. 1.0 follows once the phone checks and Apple enrollment are done.
- **Why:** 1.0 waits on a phone, but the desktop doesn't. An installed 0.7.0 lets the owner daily-drive and sign in now, which most of the open sync checks need, and it tries out `release.yml`, which hadn't run since April and whose actions were upgraded since (P1-13).
- **Decision:** the version bump is a PR like any other change, and the tag goes on the merged commit. `just bump` pushes its commit straight to `main`, so it's only useful for `--dry-run` until that's changed.

## 2026-12-28 — Code blocks wrap, and an edit while studying isn't confirmed
- **Decision** (owner, 2026-12-28): long lines in a code block wrap, everywhere card text is shown. Saving an edit made while studying shows no "Card updated"; errors still show.
- **Why:** a code block that scrolls sideways takes the left and right swipes that rate a card on phones, and phones never get rating buttons. The edge rule for up and down swipes (P2-10) would have worked sideways too, but wrapping has no rule to learn. On desktop the message covered the Again button, and the card on screen already shows the change.
- **Cost:** a wrapped line loses its column alignment.
- **Import's duplicate check keeps minding case,** unlike the card editor's: an import skips the card, while the editor only asks.

## 2026-12-28 — How the streak is counted (P2-20)
- **Decision:** the streak is the number of study days in a row with at least one review, counted from the review history each time Stats opens. Today counts once it has a review; until then the streak up to yesterday stands. When the streak reaches back to the start of a full history, it shows as "50+ days".
- **Why:** counting from the history covers every device that syncs and stores nothing new. The history keeps only the newest 10,000 reviews, about 50 days at 200 a day, so without the "+" a long streak would silently stop growing.
- **Cost:** a day with nothing due ends the streak, since the history can't tell that from skipping. Reviews go when a deleted card is purged, so a day on which only such cards were studied drops out too. Recording session summaries, which are never pruned, would fix the length and the purge (ROADMAP, After 1.0).

## 2026-12-28 — A card can be rated from either side, after one look at the answer (P2-19)
- **Decision:** the first flip unlocks rating for that card, and it stays unlocked when the card is turned back. Each card starts over on its question, also one that comes back in the session or through undo.
- **Decision:** how many cards were seen is worked out from the session (`StudySession.unseen`) instead of kept in a set of its own, as #167 suggested.
- **Why:** rating "Again" without looking would save a tap, but it skips the moment you learn from, and a stray swipe on a question would count as a review. Undo and deleting a card already restore or change the session, so a count taken from it can't get out of step.

## 2026-12-28 — A restore adds what's missing and never deletes (P2-18)
- **Decision** (owner, 2026-12-28): restoring brings back decks, cards and reviews that aren't on the device, deleted ones included. Of a deck or card that's still here, the version edited last stays. To go back to exactly the backup, use Delete all study data first, then restore.
- **Decision:** when signed in, the app syncs before it works out what's missing, and restores nothing if that fails. What it restores syncs like any other edit.
- **Decision:** something brought back gets the current time as its edit time if it was deleted here, or if the device has an account. Otherwise it keeps the backup's time.
- **Why:** after deleting a deck by accident, rolling back every other card's schedule would do more harm than the accident. The server skips an edit older than its deleted copy (P2-02), so with its old time the deck would stay deleted. But on a new device that isn't signed in yet, the current time would make an old backup beat newer studying in the account. Syncing first is what tells "missing" from "not downloaded yet".
- **Cost:** no restoring while signed in and offline. Restoring into a second account on the same server doesn't sync, because the ids belong to the first one.

## 2026-12-28 — What a backup file holds (P2-18)
- **Decision:** one JSON file with a format name and a version number, its own field names, and lists of decks, cards and reviews (`Backup`). A card's schedule is an object apart from its text, and every id is kept. Deleted things, account ids and device settings are left out. A file with anything wrong in it is refused as a whole.
- **Why:** a copy of the SQLite file would be simpler to make, but it ties the backup to one schema, holds the account id, and can't be merged. Own field names let the database change without breaking old files. An import reports and skips bad entries because people and AIs write those files; only the app writes a backup, so an error means it's damaged.
- **Later:** session summaries aren't in it, since nothing records them yet. Add them when something does.

## 2026-12-28 — How selecting several cards works (P2-17)
- **Decision:** Select is in a card's menu, on the deck page and in All cards, which now has the same menu. Ticks go by card id and stay when the search or filters change, so cards can be collected from several searches; the bar shows how many there are in all, also those out of sight. "Select all" adds what the list stands for: a deck's own cards, loaded or not, but not its sub-decks' (they aren't in the list), or everything that matches the search or filters.
- **Decision:** while selecting, sub-decks, the breadcrumb, Study and the + button are off, and back stops selecting instead of leaving. There's no undo after deleting, only the question before it, as with one card.
- **Decision:** moving and deleting write only the deck or the deleted flag, in one transaction (`CardRepository.moveAll` / `deleteAll`), and one card goes the same way as many. Cards deleted meanwhile, and those already in the target deck, are left alone.
- **Why:** reorganizing means gathering cards that a single search doesn't find. Skipping rows that don't change keeps them from being uploaded again, and from counting as a newer edit than the other device's (P2-02). A shared path means a card's menu and the bar can't start to differ.

## 2026-12-28 — Searching a deck happens on its page (P2-17)
- **Decision:** the deck page has its own search box, which covers its sub-decks too, instead of opening All cards with the deck picked. P2-17 is split: search and the fixed header first, selecting several cards after that.
- **Why:** you stay in the deck, with its counts and Study button in view. All cards can only filter by top-level decks, so it couldn't be opened for a sub-deck without more work. The matching itself is shared (`CardSearch`), so both find the same cards.

## 2026-12-28 — Editing during a session uses the normal editor (P2-16)
- **Decision:** the study screen opens the same card editor as everywhere else, reads the card again when it closes, and shows the new text on the same side as before. Deleting the card there moves on to the next one and clears undo.
- **Decision:** a rating or an undo writes only the schedule columns (`CardRepository.updateSchedule`).
- **Why:** one editor keeps the checks on length, duplicates and tags in one place. The session holds its own copies of the cards, so writing the whole row would put back the text from before the edit. Undo restores the session from before the last rating, which could hold the deleted card; clearing it is simpler than editing that copy, and only matters when a card is deleted right after rating another.

## 2026-12-28 — Study everything from a row on the home screen (P2-15)
- **Decision:** the home screen has the deck page's row (cards, due, new, Study), fixed above the deck list. Both screens share it, and `startStudy` decides what Study does. New cards are taken oldest first whichever deck they're in, so a big import can fill several days before a later deck gets its turn; studying a deck from its own page picks from that deck only.
- **Why:** a row that already exists needs no new design, and it shows the real total for the day. Spreading new cards evenly over the decks would need a rule for how, and nobody has asked for one.

## 2026-12-28 — How the daily new-card limit works (P2-14)
- **Decision:** one limit covers all decks together, 20 by default. It's kept per device for now; the owner wants settings to sync eventually, so it's a plain number behind one provider, and Settings also shows a value that isn't one of its choices. How many new cards were started today is counted from the review history (reviews whose card was new, since 4am), fresh each time (`NewCardAllowance`).
- **Decision:** a new card counts as new, never as due. Decks show "5 due · 20 new", All cards marks it "New", and the stats forecast leaves it out. A session has all the due cards first, in order of due date across its decks, then new ones, oldest first.
- **Decision:** when nothing is left for today but new cards are waiting, Study offers another day's worth. That's for one session and isn't stored.
- **Why:** reviews already sync, so new cards started on one device count on the other without syncing anything else. A cached count would be one more thing for every screen to refresh, the cause of P2-01 and P2-07. If new cards counted as due, importing 300 would look like 300 due today. An extra batch that raised the day's limit would need storing per day, and syncing later.

## 2026-12-28 — A study day runs from 4am to 4am (P2-13)
- **Decision:** a review is due from the start of the study day its due date falls in. Cards in learning keep their exact times. The hour is fixed at 4am local time; it isn't a setting (owner, 2026-12-28). `DueRule` decides what's due, for loaded cards and in queries, and `StudyDay` holds the day itself, which the stats forecast and the reminders also go by. Stored due dates stay exact times, so nothing changes in the database or on the server.
- **Decision:** the days since a card's last review are counted in study days too, both for FSRS and in the review history (`elapsed_days`). The `fsrs` package counts whole 24-hour blocks, so `FsrsService` hands it a last review that is a whole number of days ago.
- **Why:** reviews used to come due at the time of day they were last done, so they trickled in. At midnight, a late session would pull in the next day's cards. A fixed hour is simpler, and can become a setting later. Without the second part, a 1-day card rated Good at 8pm and again at 8am would count as reviewed twice on one day and get 1 day instead of 4, and seeing reviews from the morning on would make that the normal case.
- **Cost:** a learning step that crosses 4am counts as a day, although only minutes passed.

## 2026-12-27 — How tags work (P2-21)
- **Decision:** a card has up to 10 tags of up to 60 characters. A slash puts one inside another, and filtering by `japanese` also finds `japanese/people/family`. The whole path is one tag, stored in a `tags` column on the card as a JSON list in text, the same locally and on the server. Upper and lower case count as the same tag, and tags can hold spaces but no commas. Picking several in All cards shows cards that have all of them. They aren't shown while studying. CSV gets a fourth column, `tags`. In an import, a card with an invalid tag is skipped and listed, like any other invalid field.
- **Why:** nothing queries tags on the server, so a separate table would add a sync path, RLS policies and a foreign key for no gain; a column travels with the card, and moves to the note in the Note/Card split. A comma is what separates tags when typing and in CSV. A tag such as "irregular" can give an answer away. Without the CSV column, exporting a deck would silently lose its tags. The owner asked for nesting and is fine with the other defaults (2026-12-27); 60 characters is so that a path fits. Storing the path needs no extra table, and All cards offers a tag's children only once it's picked, to keep the list short.
- **Order matters:** the server migration went live before the app was merged (2026-12-27). An app that sends `tags` to a server without the column has every card refused.

## 2026-12-27 — Kanji always use Japanese shapes (P2-12)
- **Decision:** the whole app asks for Japanese character shapes, by locale and, for Apple devices, by naming Hiragino Sans. There's no setting.
- **Why:** Chinese and Japanese share character codes, so a device picks the shapes by its own language, and a card with only kanji gives no hint which it is. The owner studies Japanese. The cost: a Chinese deck would be drawn in Japanese shapes too; add a per-deck language if someone needs it.

## 2026-12-27 — How furigana is read, typed and compared (P2-12)
- **Decision:** a reading is kana in `[ ]` straight after kanji or digits, and covers all of those before it. As in Anki, a space marks where the word starts and is hidden, but only after Japanese text. The editor also takes `（ ）` (the default) or `「 」`, chosen per device in Settings → Cards, and saves `[ ]`. Import reads only `[ ]`. Two fronts are the same if they match without furigana, unless both have readings and those differ.
- **Why:** taking only kana after kanji keeps links and ordinary brackets working, and makes the space unnecessary in most sentences, where Anki always needs it. Digits count because 1人[ひとり] is read as one word. `「 」` isn't the default, since it's also how speech is quoted right after a name. Import never changes text. The roadmap said duplicate checks ignore readings, but then importing 辛[から]い and 辛[つら]い would drop one of them.

## 2026-12-27 — `markdown` is a direct dependency (P2-12)
- **Decision:** `markdown` moves from an indirect to a direct dependency, at the version already installed. Card text is drawn by one widget, `CardMarkdown`, which adds furigana and a bold/italic rule that works next to Japanese.
- **Why:** `flutter_markdown_plus` takes custom syntaxes but doesn't export the classes to write them. Inserting invisible characters to make standard bold work would have put them in stored text or needed a second parser.

## 2026-12-27 — Apple enrollment comes last (P1-11)
- **Decision:** the owner enrolls in the Apple Developer Program only once the app is as finished as it can be without it. Phase 2 goes on meanwhile, and checks that need an iPhone are collected in HANDOFF.
- **Why:** the owner calls it a decent commitment to make, and nothing left in Phase 2 needs it except checks on an iPhone.

## 2026-12-27 — How the small fixes behave (P2-11)
- **Decision:** in All cards, picking a sort field starts in its most useful order: due dates soonest first, everything else newest or highest first. The stats forecast shows at most 30 days and says how many cards are due later. The deck editor refuses names that contain `::` or end with `:`. A pull drops columns the local table doesn't have. Lapse counts already stored stay as they are.
- **Why:** the starting order is what each field showed before; only its label was wrong. Intervals grow to years, and near days are what a forecast is for. `A:` with a sub-deck `B` exports as `A:::B`, which reads back as `A` and `:B`. Asking the local table for its columns can't go out of date, unlike a list in code. Nothing uses the lapse count yet.

## 2026-12-27 — Shrinking caps the text size instead of scaling everything (P2-10)
- **Decision:** a long card lowers the largest text size it allows, one pixel at a time from 24 to 15, instead of scaling all its text by one factor. The size is found while the card is laid out, by a small widget of our own (`ShrinkTextToFit`).
- **Why:** code is normally about 12 px, so one factor would take it to about 7 px. A cap leaves small text alone. `FittedBox` can't wrap lines again at the new size, and correcting the size after a frame would flicker.

## 2026-12-27 — Long cards shrink to fit on phones; never rating buttons there (P2-10)
- **Decision:** on phones, a card whose text doesn't fit is shown in smaller text, down to 15 px, so nothing scrolls and all four swipes work. A card that still doesn't fit scrolls, and rates up or down only with a swipe that starts where there's nothing left to scroll that way: at the end, up is Easy; at the top, down is Again. Desktop stays as it is. Phones never get rating buttons.
- **Why:** the owner ruled out buttons on phones for good, also as an extra for long cards only. Card sides are capped at 300 characters, so shrinking covers nearly everything. Measured at the cap (normal text is 24 px): upright, everything fits at 16 px or more, 15 px on an iPhone SE. Only lists of about 15 lines or more with the phone sideways don't fit, so the swipe rule alone, which is easier to trigger by accident, stays the exception. The cost: text size varies a little between long cards.

## 2026-12-27 — Sync problems show as an icon on the home screen (P2-09)
- **Decision:** a cloud icon next to the Settings gear, on the home screen only, for four cases: signed out without asking, app too old, sync failing twice in a row, and refused items. Nothing while offline, without an account, or after signing out on purpose. Failed syncs are retried after 1, 5, 15, then every 30 minutes, and requests made during a sync run right after it.
- **Why:** the owner's desktop was signed out for days before anyone noticed. The home screen is passed all the time, and a message on every failure would be noise. Waiting for the second failure hides a brief hiccup. The SDK reports an expired session as a normal sign-out, so the app stores a flag when the user signs out; installs from before the flag treat a missing session as signed out by accident.

## 2026-12-27 — Devices are notified once per write, not once per row (P2-08)
- **Decision:** the four broadcast triggers run per statement, and take the account from `auth.uid()` instead of the row. An upsert sends two messages, because it counts as an insert and an update. The app shows a blocking "Deleting…" dialog and gives up on the server after 30 seconds.
- **Why:** measured on an embedded Postgres, deleting a full account (100 decks, 10,000 cards, 10,000 reviews, 5,000 summaries) sent 15,100 messages and took 1.2 s; now it sends 3 and takes 0.4 s. Realtime's Free plan allows 100 messages a second and disconnects clients above that. Devices only use a message as a signal to pull, so one is enough. The cost: a change made outside the API (dashboard, migration) has no `auth.uid()` and notifies nobody; devices get it with their next sync. The dialog is there because the delete now takes a network round trip, and could otherwise be started twice or left halfway.

## 2026-12-22 — How "Delete all study data" clears the account (P2-08)
- **Decision:** the owner approved the design; it isn't built yet. One server function, running with the caller's own rights, deletes their reviews and session summaries, and marks every deck and card deleted with its text blanked. It needs two new RLS policies: users may delete their own reviews and session summaries. The app clears the server first, then the device, and deletes nothing if the server can't be reached.
- **Why:** other devices learn of deletions only from tombstones; without them they'd keep their copies and upload them again. Blanking the text still removes the content. Supabase advises against `SECURITY DEFINER` functions that the app can call, because they bypass RLS; with narrow delete policies, RLS still guards every row. Server first, because clearing only the device would look finished and then download everything again.

## 2026-12-22 — Due counts reload on opening and on coming back, not on a timer (P2-07)
- **Decision:** `deckDetailProvider` is `autoDispose`, both deck providers reload when the app comes to the front (`refreshOnResume`), and Study counts what's due when it's tapped. A reload fetches as many cards as were already loaded.
- **Why:** those are the moments someone looks at a count or acts on it. A timer would keep querying for a number nobody is watching; a window left in front for hours can still show an old count, but Study won't act on it. Reloading only the counts would have needed a second loading path, and would have left long lists jumping back to the first 50 cards after a sync or an edit.

## 2026-12-22 — Account limits block only adding; refused items are retried by hand (P2-05)
- **Decision:** the limits stay the same (100 decks, 10,000 cards), but a row the server already has always passes, and so does one that arrives deleted. Bringing back a deleted row counts as adding. Refused items are sent again with one **Try again** button, not automatically. The import preview warns about going over a limit and still allows it.
- **Why:** the app upserts everything, so the insert trigger also ran for edits and deletes, and there was no way back under a limit. Retrying on every sync would resend rows that can never pass, one request each. Import doesn't block because the app works without an account, where no limit applies.

## 2026-12-22 — A review stores the state before the rating and the interval after it (P2-06)
- **Decision:** `reviews.state` is the card's state when it was shown (new for its first review), and `scheduled_days` is the exact interval the rating gave, 0 for learning steps. Local schema v8 rebuilds both for older reviews: a review's state is the one the previous review left behind, and intervals given by ratings that put the card in review gain a day. The cards' own `scheduled_days` has the same missing day and isn't corrected: only the debug panel shows it, and the next rating replaces it.
- **Why:** py-fsrs and go-fsrs log the state before the rating, and the FSRS optimizer defines `review_state` as the state at the time of review, with 0 for new, which the app could never store. The owner's 23 reviews confirmed the rule before it was applied: complete histories, only legal state changes, and corrected intervals that match every due date. `min_app_version` stays, because the server has no reviews and no other device has the app.

## 2026-12-22 — A pull skips rows whose parent is gone, without fetching it (P2-04)
- **Decision:** a pulled card whose deck isn't on this device is skipped, and so is a review whose card isn't. The cursor still moves past them. An existing card that was moved into such a deck keeps its old local row.
- **Why:** the parent is almost always missing because it was deleted here and purged, so its rows aren't wanted. Failing instead blocked every later pull. If the parent was only created while the pull ran, the 5-minute cursor overlap brings both next time. Fetching missing parents would add requests to restore something the user deleted.

## 2026-12-22 — Ratings are written at once; only the upload of the last review waits (P2-03)
- **Decision:** a rating goes to the local database as soon as it's given, and undo writes the card back and deletes the review. This replaces holding the last rating in memory. While the study screen is open, uploads happen when the app goes to the background and when the last card is rated. They never pull, and they leave out the review that can still be undone.
- **Why:** the app can be closed without any notice. iOS closes apps in the background, and on Linux `window_manager` disconnects Flutter's close handler, so saving "just before closing" can't be relied on. The review waits because devices can't delete reviews on the server, so an undone rating would stay in the history for good. The card's new schedule doesn't wait: an undo is simply a newer edit.

## 2026-12-21 — The newest edit wins, by the device's clock (P2-02)
- **Decision:** `updated_at` on the server is the time an edit was made. The `keep_newest_edit` trigger skips an update older than the stored row, accepts equal times, and holds times in the future to `now()`. The app doesn't change: it still pushes, then pulls, and the pull hands a skipped device the newer row.
- **Why:** push runs first and the server used to accept and restamp everything, so the last device to sync won. Pulling before pushing wouldn't have been enough, because the restamping had already lost the real edit times. The cost is trusting device clocks: one running hours slow could lose an edit to a card the other device had just changed. Phones and most desktops set their clocks automatically, so that's accepted.

## 2026-12-21 — Server rules are tested on an embedded Postgres
- **Decision:** `just test-db` runs every migration on PGlite and tests the sync rules (`supabase/tests/`). It needs Node and keeps the package in `~/.cache`; nothing is added to the app or its dependencies, and it isn't part of CI yet.
- **Why:** server rules had no tests, and P2-02, P2-05, P2-08 and tags all change them. The Supabase CLI's own test command needs Docker, which the owner's machine doesn't have.

## 2026-12-21 — Tags join 1.0; furigana brackets and the new-card limit are settings
- **Decision:** this settles what the scope entry below left open, and moves tags into 1.0. Furigana is stored as `食[た]べる`, while the brackets you type are a setting. The daily new-card limit is a setting, 20 by default, with a way to study more on demand. Importing Anki decks is not planned for 1.0.
- **Why:** the owner will have an AI make most cards, and it can tag them as it goes, which would be tedious to do by hand later. On a Japanese keyboard `[ ]` means switching layouts constantly.

## 2026-12-21 — 1.0 scope: Japanese study, daily habits, and handling many cards
- **Decision:** after the review fixes, 1.0 gets P2-12 to P2-20 (ROADMAP). Later: reverse and cloze cards, tags, pausing a card, a retention setting, light theme, reduced motion, fuller stats, full keyboard navigation. Dropped: text over 300 characters. This settles the scope left open in the entry below, except the daily new-card limit and the furigana format, which are proposed and still need the owner's yes.
- **Why:** the owner will use the app mainly to study Japanese, and ranked card and deck handling, fixing cards mid-study, and studying everything due above appearance and statistics.

## 2026-12-21 — Build so the Note/Card split stays cheap
- **Decision:** reverse and cloze cards come after 1.0, but until then: (1) a card's text and its schedule are saved separately; (2) features that read or transform card text (furigana, search, duplicate checks) go through one shared place, not each screen; (3) the backup format is versioned and keeps text apart from schedules. The later split must keep every `card_id` and derive each note's id from its card's, not generate a new one.
- **Why:** the owner wants little refactoring later. The split turns one card into a note (text) with one or more cards (schedules). If card ids survive, review history does too, so waiting costs no data. Derived note ids stop two devices from each creating their own copy of the same note.

## 2026-12-21 — "Delete all study data" covers the account, not just the device (P2-08)
- **Decision:** when signed in, it deletes every deck, card, review and session summary tied to the account, locally and on the server.
- **Why:** the owner's call: deleting all data should mean exactly that. Today it only clears the device, and the next sync downloads everything again.

## 2026-12-21 — Screens reload when opened; edits write only what changed (P2-01)
- **Decision:** a provider that feeds one screen is `autoDispose`, so opening the screen loads fresh, and the screen invalidates it when a route pushed on top returns. Saving an edit writes only the edited columns (`CardRepository.updateText`, `DeckRepository.rename`); the whole-row `update` is for rows that were just read.
- **Why:** the card editor wrote the whole row from a cached list, so a typo fix could reset a card's schedule. Narrow writes make an old copy harmless, and dropping the cache makes old copies rare. An app-wide "data changed" signal, or `drift`'s reactive queries, would refresh everything automatically, but this is a few lines, matches the deck list, and adds no dependency. The cost: a new screen has to follow the rule (CLAUDE.md, Code style).

## 2026-12-21 — Phase 2 starts with the review fixes; the 1.0 scope stays open
- **Decision:** P2-01 to P2-11 come before new features. What else 1.0 includes waits until the owner has gone through the planned features.
- **Why:** several of the fixes prevent lost study data, which matters more than any feature once the app is used daily.

## 2026-12-20 — Import is a screen with a read-only plan, and the AI prompt lives in the app
- **Decision:** drawer → Import opens `ImportScreen` (paste box, Paste and Choose file buttons, Copy AI instructions, destination, skip-duplicates switch, live preview, Import button) instead of the old chain of dialogs. `DeckImportService` splits into `parse`, a read-only `plan` (new decks, duplicates, skipped entries) and `commit`, which writes exactly the plan in one transaction. The prompt is the constant `aiImportPrompt`; a test checks that `docs/import-format.md` shows the same text.
- **Why:** pasting and a preview need room that dialogs don't give on a phone, and a screen is testable with widget tests. Writing the plan rather than re-deciding duplicates keeps what's saved identical to what was shown; a card synced in between could slip through as a duplicate, which is accepted. Keeping the prompt in code and doc, held equal by a test, lets the doc read on its own while the copy button can't drift from it.

## 2026-12-20 — JSON import skips and reports unknown fields
- **Decision:** a JSON deck or card with a field Lapse doesn't read (e.g. `"hint"`) is skipped and listed with the field's name; an unknown field at the top level fails the import. Values must be strings (`42` is refused, not converted). The format is `{"decks": [{"deck": path, "cards": [{"front", "back"}]}]}`, grouped by deck so the AI writes each path once, and detected by content rather than file extension.
- **Why:** the owner's choice: no text is lost without notice, and the AI prompt (`docs/import-format.md`) lists the only allowed fields. Converting numbers could alter them (`1.50` → `1.5`). Content detection lets the same parser serve pasted text (unit 3); a `[` counts as JSON only when an object follows, since a CSV deck name may start with one (`[N5] Vocab`).

## 2026-12-20 — Import for AI-generated decks: JSON plus hardened CSV, paste and preview
- **Decision:** the owner's answers to the import review (`docs/design/import.md`). JSON becomes the documented format for AI output; CSV stays for export and round-trips, with its gaps fixed. Import gains pasted text and a preview before saving; undo is left out. Card sides stay capped at 300 characters, and the format spec says so. Cards stay front/back, and the format leaves room for a card type later. The work lands in three units, in order: CSV hardening with a one-transaction write, JSON import with a written spec, then paste and preview.
- **Why:** JSON either parses or fails at an exact position, while CSV quoting mistakes misparse silently. Paste matters most on the iPhone, where AI output lives in a chat app. Undo needs import batches tracked in the schema; a preview catches most mistakes before anything is written. Short sides suit study, and raising the cap later is easy (P1-08). Reverse and cloze cards would wait on the paused Note/Card split.

## 2026-12-20 — Start Phase 2 with P1-12 still open
- **Decision:** the owner started Phase 2 while P1-12 (needs a phone) and the owner-blocked P1-11 and P1-14 remain open in Phase 1.
- **Why:** no agent can finish them yet, and none blocks Phase 2 work. They're picked up when a phone build or the owner's time allows.

## 2026-12-20 — Migrate to material_ui now, bridging packages that haven't (P1-09)
- **Decision:** the app imports `material_ui` / `cupertino_ui` everywhere. `MaterialUiCompatibilityBridge` (in `main.dart`'s `MaterialApp.builder`) gives packages still on the legacy `flutter/material.dart` the app theme, and `appMarkdownStyleSheet` (the only legacy import left) builds markdown styles from it. Dialog and drawer barriers stay `Colors.black54`; `LoadingIndicator` became `AppLoadingIndicator`. CI fails on infos again, superseding the 2026-12-17 `--no-fatal-infos` entry.
- **Why:** owner's choice over waiting for flutter_markdown_plus, modern_titlebar_buttons, fl_chart, toastification, supabase_flutter, and window_manager to migrate: go_router 18 and every later release require `material_ui`, so the app would mix the two libraries either way. `material_ui` is a separate, newer copy of Material whose 1.12 lightened Material 3 barriers to 32%; keeping 54% leaves the migration with no visible change (smoke-test screenshots are pixel-identical to `main`). Adopting the new default is a separate design decision. `material_ui` 1.14 exports its own `LoadingIndicator`; the `App` prefix matches `AppScaffold` and `AppSnackBar` and spares every import a `hide`.

## 2026-12-20 — Repair the Android build in place; leave plugin upgrades for Phase 2 (P1-18)
- **Decision:** bring the Android project to Flutter 3.50's template (Gradle 9.5.0, AGP 9.3.1, Kotlin 2.4.20, `newDsl`/`builtInKotlin` flags), build with JDK 21, and raise any plugin's `compileSdk` below 36 to 36 in `android/build.gradle.kts`. `file_selector_android` got a patch update (0.5.2+5 → +11) along the way.
- **Why:** nobody had built Android since April; Flutter 3.50 refuses Gradle below 9.3.1, and AGP 9's lint needs JDK 21. Four plugins pin old `compileSdk` values; upgrading them (share_plus 13, file_picker 13, …) would change the import/export pickers on the owner's desktop and iPhone, so the Android-only override stands in until the Phase 2 dependency upgrades. The `file_selector_android` patch was aimed at a lint crash that turned out to be the JDK; it's kept because it's a patch within the existing constraint and Android-only (it raised the lockfile's Flutter floor to 3.44, below the 3.50 everyone uses).

## 2026-12-20 — Android test builds: signed APK on a rolling GitHub pre-release, built in CI only (P1-18)
- **Decision:** a manual run of `android.yml` builds an APK signed with an upload key (GitHub secrets, created once by `just android-keystore`) and replaces the `android-test` pre-release. The version code is the workflow run number. Testers sign up on the same Supabase project. No Android SDK on the owner's machine; PRs touching Android get a CI compile check.
- **Why:** the owner's brother wants to test on Android. The owner chose a GitHub pre-release over Google Play internal testing ($25 account, more setup) and Firebase App Distribution, and CI-only builds over installing the Android SDK locally. One rolling pre-release keeps a single download link; a fixed upload key lets each build install over the last. Per-user row limits and RLS already separate accounts. Android stays a test target: the 1.0 goal is still Linux + iPhone.

## 2026-12-20 — Keep the app ID; bridge it to the desktop file with `StartupWMClass` (P1-15)
- **Decision:** the Linux app ID stays `co.lapseapp.lapse`; the packaged `co.lapseapp.Lapse.desktop` gets `StartupWMClass=co.lapseapp.lapse` so desktops can match the running window to its entry and icon.
- **Why:** `path_provider` names the data folder after the app ID (`~/.local/share/co.lapseapp.lapse`), so renaming the ID to match the desktop file would strand existing data. On Wayland the icon an app sets on its own window is ignored; bars and launchers find the icon through the installed desktop entry, so `setIcon` only helps on X11.

## 2026-12-20 — Work around Impeller's gradient bug instead of opting Linux out of Impeller (P1-16)
- **Decision:** gradients are painted through `GradientBox`, which draws them at most 128 px long and scales them up. A weekly workflow (`flutter-release-check.yml`) fails once Flutter stable includes the upstream fix, as a reminder to remove the workaround.
- **Why:** Flutter made Impeller the Linux default on 2026-06-24. In 3.50 it computes rectangle gradients at medium precision, which AMD/Mesa runs as 16-bit floats, so gradients longer than ~256 px snap to their end color (flutter/flutter#195159, #195834, #196865). It's fixed by flutter/flutter#196997, first released in 3.52. Opting Linux back into Skia is one line, but the owner wants to be ready for Skia's removal from Linux. The faint banding from scaling is acceptable until 3.52.

## 2026-12-20 — The study background stays linear (P1-16)
- **Decision:** keep the linear violet (bottom-left) → pink (top-right) gradient; `docs/design/ui.md` now says linear instead of radial.
- **Why:** the owner compared both side by side on Widget Preview and chose linear. The app icon uses the same linear diagonal.

## 2026-12-19 — Due reminders are iPhone/Android/macOS only (P1-17)
- **Decision:** `NotificationService.isSupported` is true only on Android, iOS, and macOS (the platforms it configures). Everywhere else, Linux included, the service does nothing, and Settings → Notifications shows "Not available on this platform" with no controls.
- **Why:** `flutter_local_notifications` can't schedule notifications on Linux (`zonedSchedule` is unimplemented there), and the app usually isn't running at reminder time anyway. Adding Linux init settings alone would stop the error but leave a reminder switch that never fires. The owner's reminders come from the iPhone.

## 2026-12-18 — `integration_test` is a dev dependency
- **Decision:** add Flutter's `integration_test` (SDK package; pulls in `flutter_driver`, `webdriver`, `sync_http`, `process`) as a dev dependency, with a smoke test in `integration_test/` that drives the real `main()` on Linux. Run it only through `just smoke`, which points `XDG_DATA_HOME` at a temp folder and leaves out `env.json`. It isn't part of CI yet.
- **Why:** the owner wants to test the app thoroughly end to end; widget tests can't cover startup, navigation, and real timing. Dev-only, so nothing ships in app builds. The sandbox matters: startup migrates and purges the local database.

## 2026-12-18 — Settings shows only working controls (P1-07)
- **Decision:** placeholders are removed rather than kept as "coming soon": the Study section (new cards/day, FSRS parameters), the Appearance section (theme, tooltips, reduced motion), Google/Apple sign-in, delete account, and the per-window reminder switches. Each lives on as a Phase 2 or Deferred roadmap entry instead.
- **Why:** controls that only answer "not yet implemented" make it hard to tell what the app does. **Before any public App Store release, in-app account deletion must exist** (Apple requires it for apps that create accounts); it's deferred with the other public-launch work.

## 2026-12-18 — Import, export, and stats live in an app drawer (P1-06)
- **Decision:** the ☰ button opens `AppDrawer` in every build (All cards, Stats, Import, Export, Settings); debug tools sit below it in debug builds only. The drawer is attached only where the menu button shows (the deck list), never on screens with a back button. Stats moved from `/dev/stats` to `/stats`.
- **Why:** the owner chose the drawer over a Settings "Data" section or in-context menus; it reuses the existing button, which did nothing in release builds. On iOS, an edge-swipe drawer on a back-button screen would fight the swipe-back gesture.

## 2026-12-18 — Learning cards return on their step, with a 20-minute learn-ahead (P1-05)
- **Decision:** `StudySessionService` picks the next card by time: a learning card whose step has passed comes first (earliest due), then the next due card in queue order. When only cards still waiting out a step are left, the earliest is shown early if it's due within 20 minutes (`learnAheadLimit`, Anki's default); otherwise the session ends and those cards stay due for next time.
- **Why:** the owner chose Anki-style learn-ahead over a countdown wait or ending the session. With the default 1m/10m steps the session never waits; a short session still shows an "Again" card again almost immediately, which the owner accepted.

## 2026-12-18 — CSV import validates rows before creating anything (P1-04c)
- **Decision:** the importer skips rows with an empty side, a side over `Flashcard.maxTextLength` (300), or a deck path with an empty name or a name over `Deck.maxNameLength` (50), and reports each by spreadsheet row number. Lengths count UTF-16 code units (`String.length`), which is never less than the editors' grapheme count or the server's code-point count, so an imported card always fits both. Fields stay text (`shouldParseNumbers: false`).
- **Why:** an empty deck path threw mid-import after earlier rows were saved, and rows over the limits would reach the server only to be parked as rejected. The cost of code units: emoji-heavy text near the limit is skipped slightly early. The csv parser's default turned `007` into `7`.

## 2026-12-17 — Server review pruning runs as SECURITY DEFINER (P1-04b)
- **Decision:** migration `20261217190339_prune_reviews.sql` drops `enforce_review_limit` and adds `prune_reviews_after_insert`, a statement-level `AFTER INSERT` trigger. It deletes each inserting account's reviews beyond the newest 10,000 by `reviewed_at`, using the existing `(user_id, reviewed_at)` index. The function is `SECURITY DEFINER` with an empty `search_path`. Devices call `ReviewRepository.pruneToNewest()` at startup.
- **Why:** clients have no DELETE privilege or policy on reviews (they stay append-only from the client's side), so the trigger must run as the table owner. It only acts on accounts whose rows just passed the insert policy (`user_id = auth.uid()`), so no account can prune another's reviews. Statement-level means one prune per upload page instead of per row.

## 2026-12-17 — Rejected rows are parked, not retried forever (P1-04)
- **Decision:** when the server refuses an upload page for a data reason (SQLSTATE 22xxx or 23xxx, or an RLS violation), the push retries that page row by row. Refused rows get `sync_status = 'rejected'` plus a reason in the local `sync_rejections` table (schema v7). Only `pending` rows are uploaded, so a rejected row waits until it's edited. Settings lists rejected rows with plain-English reasons. Network and auth errors (including "permission denied" for a whole table) still stop the push and leave rows pending.
- **Server limits stay as they are** (100 decks, 10,000 cards per account), by the owner's choice: raise them if they get in the way.
- **Review history:** both the server and devices keep the newest 10,000 reviews (owner's choice), instead of the server refusing review 10,001.
- **Why:** one bad row (an over-long imported card, an account limit) used to block its whole page and every later table on every sync. Parking it keeps everything else flowing and tells the user what to fix.

## 2026-12-17 — Pull cursor uses server-stamped `server_updated_at` (P1-03)
- **Decision:** every synced table on the server gets `server_updated_at`, stamped by a trigger on each insert and update (a client-sent value is overwritten). Pulls filter on it and re-check 5 minutes before the cursor. `updated_at` stays the last-write-wins conflict column, and the server column is dropped before rows are saved locally. Owner chose this over making the existing `updated_at` trigger fire on inserts.
- **Why:** inserts kept the creating device's `updated_at` (reviews: `reviewed_at`), so rows created offline could predate another device's cursor and never arrive. A separate server-only column fixes the cursor without changing conflict behavior or overwriting real edit times. The overlap covers transactions that commit after a pull has read the table.

## 2026-12-17 — Server review data is wiped and re-uploaded (P1-02)
- **Decision:** `supabase/migrations/20261217180709_reset_review_data.sql` deletes every server review and session summary and sets `min_app_version` to 0.6.1. Local schema v6 corrects each device's stored reviews (rating +1, UTC timestamps) and marks them pending, so the corrected history re-uploads. `pubspec.yaml` is bumped to 0.6.1+7 so current builds pass the gate; 0.6.1 is not released yet (release later with `just bump 0.6.1`, which tags and publishes).
- **Why:** the owner chose wipe-and-re-upload over repairing in place. The device copy is complete (server copies lacked every "Again"), so rebuilding from it is simplest and fully correct. The version gate stops any older install (e.g. an AUR 0.6.0) from uploading bad rows again.
- **Order matters:** apply the server migration before any 0.6.1 client syncs. A client that uploads first marks its rows synced, and they wouldn't be re-sent after the delete.

## 2026-12-17 — Study screen: back confirms, iOS edge swipe disabled (P1-01)
- **Decision:** the study screen uses `PopScope(canPop: false)`. System back (including Android's gesture) shows the same "End session?" confirmation as the close button while cards remain, and leaves directly once the session is complete. Because of `canPop: false`, iOS disables the edge swipe-back on this screen. Every exit runs one routine that saves the buffered rating, refreshes deck counts and reminders, then pops.
- **Why:** swiping right is "Good", so an edge swipe-back could end a session by accident (owner chose this over a save-and-leave swipe). One exit routine means no path can skip the save.

## 2026-12-17 — Card text limit stays at 300 characters for now
- **Decision:** keep the client cap at 300 (the server allows 2,000). P1-08 is deferred to Phase 2, to revisit after testing how longer text displays on cards.
- **Why:** the owner sets the limit by what fits readably on a card, and 300 looks reasonable until tested.

## 2026-12-17 — `main` ruleset fitted to solo rebase-merge
- **Decision:** the "protect main branch" ruleset still requires a PR to change `main` and blocks deleting or force-pushing it, and the admin role can still bypass. Changed: rebase-merge is the only allowed method, no approving or code-owner review is required, and the CI `check` job (format, analyze, test) must pass. The iOS compile check is deliberately not required, because it only runs on PRs that touch iOS.
- **Why:** the team-era ruleset allowed only squash and required an approval, and a solo owner can't approve their own PRs. Requiring `check` keeps a red build off `main`.

## 2026-12-17 — Old issues and branches cleared
- **Decision:** all 31 open GitHub issues were closed with a comment pointing to their roadmap item (#132 closed as completed). The two remote branches without PRs were deleted: `feat/fix-64-66-devdrawer-deps` (tip `b6d8980`; its fixes were already on `main`) and `feat-card-templates` (tip `cf952d9`; replaced by the note/card plan). The unpushed local branch `feat/note-card-rework` is kept as reference for the paused rework.
- **Why:** the roadmap is the single source of truth, and nothing on those branches was going to be used.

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
