# Importing from Moxfield: design

Date: 2026-12-19
Status: approved by the owner on 2026-12-19

Adds to the [card importer](2026-12-17-card-importer-design.md). Items marked **[call]** are Claude's choices.

## Why

The Import window only reads Archidekt. The owner wants to paste a Moxfield link and get the same result.

## Goals

- One box, **Archidekt or Moxfield link**. The table works out which site a link belongs to.
- The same result from both: commanders on their spots, the rest shuffled, exact printings, tokens, two-sided cards, card controls.
- Messages name the site that was asked.

## Not goals

Private decks, pasted deck lists, and other sites.

## Approaches

| Approach | For | Against |
|---|---|---|
| **TTS asks Moxfield directly** (chosen) | Paste a link, as with Archidekt. Nothing to run | Moxfield has no public API that we found, and could refuse TTS one day |
| Paste the deck's exported text | Moxfield can't block it | More steps for each deck |
| Our own server in between | One website to approve | Someone has to run it, and Moxfield refused requests from outside TTS |

The mod always gives its own name. It doesn't pose as a web browser to get past a refusal.

## How it works

- `moxfield.lua` turns `https://api2.moxfield.com/v3/decks/all/<id>` into the form `Archidekt.read` gives. Ids keep their capitals.
- Moxfield describes cards as Scryfall does, with the printing in `scryfall_id`, so both are built by `Tokens.card`. Pictures are Archidekt's copies, as for tokens.
- Only the `commanders` and `mainboard` boards come in. **[call]** Sideboard, maybeboard and companion stay out.
- The rules for a Background, and for no commander or more than two, are shared with Archidekt.
- `importer.lua` picks the reader by the link. The rest of the import is unchanged.
