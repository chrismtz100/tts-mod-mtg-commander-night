# Find a card: design

Date: 2026-12-18
Status: approved by the owner on 2026-12-18

Adds to the [card importer](2026-12-17-card-importer-design.md). Items marked **[call]** are Claude's choices.

## Why

The Import window only brings in whole decks. The owner wants to type part of a name, such as "Omnath", see which cards it could be, and bring one in.

## Goals

- Two tabs in the Import window: **Import a deck** (as it is today) and **Find a card**.
- Typing part of a name gives up to 8 suggestions with pictures, best guess first. A small typing mistake still finds the card.
- Clicking a suggestion puts that card face up on a clear part of the mat, with the seat's card back. Two-sided cards flip. The window stays open for more.

## Not goals

Choosing a printing, searching by rules text, and finding a card's tokens.

## What would make this a failure

- A found card moves, covers or merges with something already on the board.
- An old, slow answer replaces the suggestions for a newer search.

## Approaches

| Approach | For | Against |
|---|---|---|
| **Scryfall's card search, sorted by how much Commander players use each card** (chosen) | One request. "bolt" gives Lightning Bolt first | Up to about 900 KB for very short words |
| Scryfall's name suggestions, then its card list | Little data | Its 20 names for "bolt" don't include Lightning Bolt, and its card list refuses names like "Fire // Ice" |

The owner approved the second one. Trying it out showed the faults above, so the first is used. What the player sees is as approved.

## Design

- Tried in turn until something is found **[call]**: names with every typed word in them; names with words starting with the first three letters of each typed word; names with a word starting with the first two letters of the first typed word. Only paper cards.
- Order for a plain match **[call]**: the exact name, then names where each typed word starts a word, then the rest. Within each, the most used in Commander first.
- Order after a mistake **[call]**: by how few letters differ from what was typed. Names too far off are not shown.
- Pictures come from Archidekt's copies, because Scryfall refuses TTS's picture requests.
- TTS tells the script what was typed only on Enter or when the box is left (tested in TTS on 2026-12-18), so suggestions can't appear letter by letter. Enter or **Search** asks for them.
- The same people can use it as can import: the seat's player, and the host for anyone.
- A deck that finishes landing closes the window only if its player is still on the deck tab.
