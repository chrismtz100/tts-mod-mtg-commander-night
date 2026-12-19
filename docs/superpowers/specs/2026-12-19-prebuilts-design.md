# Prebuilt decks: design

Date: 2026-12-19
Status: approved by the owner on 2026-12-19

Adds to the [Moxfield import](2026-12-19-moxfield-import-design.md). Items marked **[call]** are Claude's choices.

## Why

The owner wants to import the decks of `moxfield.com/users/WizardsOfTheCoast` without looking up each link.

## Goals

- A third tab in the Import window, **Prebuilts**: a list to search and page through, with **Import** on each deck.
- A deck lands as it does from a pasted link, with the seat's card back and the **Include tokens** choice.
- Only Commander precons. Secret Lair drops, tournament decks, welcome decks and scene boxes are left out.
- New precons appear by themselves.

## Not goals

Other users' decks, pictures or colors in the list, and keeping the list in the save.

## Approaches

| Approach | For | Against |
|---|---|---|
| **Ask Moxfield for the list** (chosen) | Always current | Needs Moxfield, which has no public API that we found |
| Build the decks into the mod | The list works without Moxfield | Goes stale, and importing a deck still needs the site |

## How it works

- `prebuilts.lua` (no TTS calls) has the address, reads an answer, and searches the list. The address is Moxfield's deck search with `authorUserNames=WizardsOfTheCoast&fmt=commanderPrecons`, 100 at a time, newest first.
- `Importer.prebuilts` asks for the pages one after the other the first time someone opens the tab. Everyone shares the answer until the table is reloaded. A list that fails partway is not kept, and opening the tab or pressing **Search** asks again.
- Search runs on the table, over each deck's name and set. **[call]** Moxfield's own filter also matches what is inside the decks, so "dragon" gives Deep Clue Sea.
- **Import** passes the deck's link to the existing import.
- **[call]** Each row has the deck's name with its set below, since long names don't fit beside each other.
- **[call]** A click on a row or page just after the search text changed is ignored. Leaving the box reports the new text first, so the click would otherwise take a deck that wasn't there when it was made.

## Steps

1. `prebuilts.lua` with tests in `import_test.lua`.
2. `Importer.prebuilts`, the tab in `panels/import.lua`, and the buttons in `global.lua`, with tests in `global_test.lua` and `screen_test.lua`.
3. README and findings, then a check in TTS.
