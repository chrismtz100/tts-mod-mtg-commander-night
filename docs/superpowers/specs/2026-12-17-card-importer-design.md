# Card importer: design

Date: 2026-12-17
Status: approved by the owner on 2026-12-17, to be built now and tested in TTS later. Nothing is pushed until then

This replaces the importer described in the [first design](2026-12-16-mtg-dynamic-table-design.md). Anything not mentioned here stays as it is. Items marked **[call]** are Claude's choices, not something the owner asked for. Change any of them.

## Why

The table uses rikrassen's deck importer. It can't be shared in this repository or published to the Workshop without permission, and it stops working if its author's server does. The owner wants the table to have its own.

## Goals

- Paste an Archidekt link and get the deck on your own board, with your commander in the command zone.
- Get the tokens the deck makes.
- Flip two-sided cards to their other face.
- Use your own picture for the backs of your cards.

## Not goals

- Other deck sites, pasted deck lists, booster or cube drafts, and other languages. The part that reads Archidekt is kept separate, so another site can be added later.
- Private Archidekt decks.

## What would make this a failure

- An import removes, moves or merges with cards already on a board.
- A player's deck order or face-down cards can be seen by others during an import.
- Any of rikrassen's code or pictures ends up in this repository. This is written from scratch, from what the importer does, not how.

## Approaches

| Approach | For | Against |
|---|---|---|
| **The table reads Archidekt directly** (chosen) | No server to run or pay for. Exact printings. Archidekt also hosts the card pictures | The host must approve each website in the game. If Archidekt changes its format, the importer needs a fix |
| Our own server in between, like rikrassen's | One website to approve, and fixes without updating the table | Someone has to run it, and when it is down nobody can import |
| Archidekt for the list, Scryfall for everything else | Scryfall's card data is well documented | Scryfall refused TTS's picture requests when this was tested on 2026-12-16 |

Tokens are the exception: Archidekt's deck data doesn't say which tokens a card makes, so those are looked up on Scryfall.

## Design

### Opening it

- A small **Import** button sits to the left of the Deck spot, the same size as **+ Partner**.
- It opens a popup that only the person who pressed it sees.
- **[call]** As elsewhere, you can import only to your own board, and the host can import to anyone's.

```
+--------------------------------------------+
| Import a deck                    [ Close ] |
|  Archidekt link                            |
|  [ https://archidekt.com/decks/...       ] |
|  Card back (optional)                      |
|  [ https://...                 ] [preview] |
|  [x] Include tokens                        |
|                              [  Import  ]  |
|  Reading the deck...                       |
+--------------------------------------------+
```

- The line at the bottom says what is happening, or what went wrong.
- **[call]** The window closes by itself when the deck has landed, and a message says how many cards came in.
- While an import is running, the button is off, so a second press can't bring in the deck twice.

### What lands where

| Cards | Place |
|---|---|
| Commander | The commander spot, face up. Its name fills in as it does today |
| Second commander | Behind the first. The partner spot is switched on if needed |
| The rest of the deck | The Deck spot, shuffled and face down |
| Tokens | A face-up pile on the mat, beside the Deck spot, with one of each |

- Commanders are the cards in the category Archidekt marks as the deck's premier one, whatever its name. **[call]** If that gives none or more than two, every card goes into the deck and a message says so.
- Categories that Archidekt leaves out of the deck, such as Maybeboard and Sideboard, are not brought in.
- Every card keeps the printing chosen on Archidekt. Its name is on the first line, as the commander spots need.
- **[call]** Foils look like ordinary cards. Custom cards made on Archidekt are skipped, and the message names them.

### When there are already cards

The owner's choice: nothing is removed.

- If the Deck spot is taken, the new deck goes on a free part of the mat.
- **[call]** If a commander spot is taken, the new commanders go beside the new deck instead. The name, tax and damage already there don't change.
- A place is free only if no card or deck is near enough to snap or merge with what lands there. **[call]** If the mat has no room, nothing is brought in, and the message asks the player to clear some space.

### Two-sided cards

- Transforming and double-faced cards use TTS's states: the same card can be switched to its other face from its right-click menu or with the usual keys.
- The card's back stays an ordinary card back, so it is hidden in a hand or a deck like any other.
- Cards with both halves on one side, such as split cards and adventures, are ordinary cards.

### Card back

- A player can paste a link to a picture, checked with a preview as playmats are. It applies to cards imported after that, and is saved with the seat like the playmat.
- Without a link, cards get an original design made for this table and stored in this repository. The real Magic back belongs to Wizards of the Coast, and this repository is public.

### Websites

- TTS asks the host to approve a website the first time a table uses it. There are two: Archidekt for decks and Scryfall for tokens.
- If Scryfall is refused or doesn't answer, the deck still lands, without tokens, and the message says why.
- Requests say which table they come from. They carry nothing about the player.

### Messages

| Case | What the player sees |
|---|---|
| Not an Archidekt deck link | "That isn't an Archidekt deck link." with an example |
| Deck not found or private | "Archidekt can't open that deck. Check that it isn't private." |
| Archidekt is limiting requests | "Archidekt is busy. Try again in a minute." |
| No answer, or the host refused | "Couldn't reach Archidekt. The host may need to allow it." |
| The player leaves, or the seat goes, during an import | Nothing lands |

### The old importer

- It is no longer needed on the table, and the script stops placing it.
- **[call]** It is removed from the owner's clean save, `mtg-dynamic-table`. A copy of that file is kept first. In any other save, the old tile stays where it is until someone deletes it.

## Constraints

- The constraints of the first two designs still hold: VisualUI only, all state in Global, Lua that also runs outside TTS for the tests, and older saves must load.
- A deck is placed using the seat's position at the moment it lands, and never while the table is being resized.
- Imported cards must behave like any others when the table is resized, saved, rewound or bagged.

## Test these first

Each could change the design. Use a scratch table.

1. **Reading a deck in TTS.** Does a 100-card deck (about 370 KB) arrive and decode without a long freeze? What does refusing a website look like to the script?
2. **Pictures.** Do card pictures from Archidekt load inside TTS? They did when asked the way TTS asks, outside the game.
3. **Building the deck.** Can 99 cards with separate pictures be created as one face-down deck, without showing any of them?
4. **Two-sided cards.** Do they keep both faces through drawing, shuffling, saving and a resize?

Checked already, outside TTS, on 2026-12-17: nine popular Commander decks could be read, each gave exactly 100 cards and one commander, and pictures loaded for normal cards, both faces of two-sided cards, and tokens.

## Done when

- A 100-card Commander deck lands correctly from its link, on both table shapes, from a top and a bottom seat.
- A deck with two commanders puts them in the right order, with both names filled in.
- A two-sided card flips both ways.
- Tokens arrive with no duplicates, and the deck still lands when Scryfall is refused.
- A custom back is used, and survives saving and loading.
- Importing onto a board with cards on it leaves every one of them as it was.
- Each message in the table above appears for its case.
- The table works with no trace of the old importer, and the shipped save stays free of it.
- Still to check with a friend: importing as a player who isn't the host.
