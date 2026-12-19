# Card controls: design

Date: 2026-12-19
Status: approved by the owner on 2026-12-19

Every Magic card the table brings in gets its own controls: numbers on the card, a few buttons beside it, and a window for the rest. Items marked **[call]** are Claude's choices, not something the owner asked for. Change any of them.

## Why

The owner played at another Workshop table where cards had buttons of their own. Two were used all the time: adding +X/+X as an overlay above the power and toughness, and a Tokens button that brought out whatever the card makes. The rest of that menu was crowded. This should be better, easier to use, and have a better menu.

## Goals

- See a creature's power and toughness, or a planeswalker's loyalty, without reading the card.
- Add +1/+1 in one click. Bring out a card's tokens in one click.
- Bring out what isn't a token the same way: the Monarch, Day/Night, the Initiative, City's Blessing, the Ring, emblems.
- Keep everything else one step away, in one window.

## Not goals

- MTG Colors, Phase Out, Morphin' Time and Is Token, from the other table.
- The counters on the community board. They stay as they are, for tracking by hand, and don't affect the numbers on a card.
- Enforcing rules. Nothing is destroyed, attacked with or limited by the table.
- **[call]** Cards that were already on a table saved before this. They have no controls; import them again to get them.

## What would make this a failure

- Anything that gives away a face-down card, or a card in a hand.
- Buttons that get in the way of dragging, tapping or stacking cards.
- A table that gets slow with eight players.
- Printings being looked up when nobody asked.

## Approaches

| Approach | For | Against |
|---|---|---|
| A. Buttons beside the card | Closest to what the owner liked; one click | Too many buttons would cover the next card |
| B. A strip under the card | The art stays clear | Two clicks for everything; covers the row below |
| C. The card is clean, all controls in a window | Tidiest table | +1/+1 means looking away from the card |
| **A + C** (the owner's pick) | Frequent things on the card, the rest in the window | Two places to build |

The [mockup](https://claude.ai/artifact/6SfSCy7rWrSVpACLPWq3U1) shows it; the first artboard is the one picked. Where it differs from this text, this text wins.

## Design

### On the card, always

```
 [Flying]+-----------+
         |           |
         |    art    |
         |           |
         | text      |
         |     [+2/+2]   what was added, only if something was
         |     [ 5/6 ]   the result: green if larger, red if smaller
         +-----------+
```

- Every card shows the numbers Scryfall or Archidekt gives for it, whatever its type: power / toughness, loyalty, defense. Any other card shows power / toughness once someone gives it some. With both, loyalty is in the corner and power / toughness above it.
- The player can turn all of it off for the cards on their board, in Board Settings under **Cards**. Nothing is lost.
- One card's overlay can be turned off on the card: a faint button (35% opacity) just off its top left corner, for those who see the other buttons, while they point at it. It hides the numbers, labels, note and side buttons for everyone; only the faint button is left, to bring them back. It is kept with what was added, so flipping, saving and Rewind keep it, and a hand, a deck, the graveyard or exile end it. With the board's overlay off, this button is hidden too. Chosen over a button in the window (a bare card would have no way back) and one that always shows (a mark on every card).
- The numbers are about the size of the printed ones and lie over them. Left-click power, toughness, loyalty or defense to add 1, right-click to take 1 away.
- Keywords that were added are small labels at the top left. Click one to remove it.
- Other counters are small labels under those, such as "Burden 3". **[call]** Click adds 1, right-click takes 1 away, as elsewhere on the table. At 0 it goes away.
- A power of `*` shows as `*` until someone types a number in the window.
- Nothing shows while the card is face down, in a hand, or inside a deck or bag.

### Beside the card, when you point at it

- Every card: **− +1/+1 +**, **Tokens**, **More**.
- Planeswalker: a button for each ability's cost, such as **+1 −3 −7**, with the same. A cost that is higher than the loyalty is greyed out. **[call]** −X opens the window, to set the loyalty there.
- **Tokens** is there only if the card has something to bring out. If that is one thing that isn't a token, the button has its name: **The Monarch**.
- Only the person pointing sees the buttons. They stay while the pointer is on the card or on a button, and for about a third of a second between the two.
- They turn with a tapped card and still work.
- **[call]** Who may press: the player whose board the card lies on, the host and the Game Master, as everywhere else. Off the boards, anyone seated. Others see the numbers but no buttons.

### Tokens

- One kind: a click puts one on your mat. Several kinds: a click lists them beside the card, with their pictures; click one.
- A token lands face up on a clear part of the mat of the board where the card lies, and has controls of its own. If there is no room, the player is told, as with **Find a card**.
- Of the Monarch, the Initiative and Day/Night there is one on the table. The button moves that one to your mat, wherever it is, and never makes a second.
- What a card brings out comes from Scryfall's list of related cards: its tokens, emblems, dungeons and the cards for statuses. Not other cards it works with, nor the halves of a meld pair.
- The One Ring has nothing in that list. It uses burden counters, which are under **Other counter**.

### The window

**More** opens it. It is at the right of the screen, only for the person who pressed, and is about one card: press **More** on another card and it changes to that one. It closes with **Close**, or when the card goes into a hand or a deck.

From the top:

1. The card's name, and **Close**.
2. Power and toughness, each with − and + and a box to type in. **−1/−1**, **+1/+1**, and a switch between **Until removed** and **This turn only**. For a planeswalker: loyalty, and the ability costs.
3. **Tokens and markers**: each with ×1, ×2, ×3. What there is only one of has ×1.
4. **Keywords**: the first eight of the fifteen that the community board has, then **View More** for the rest. Press to add or remove.
5. **View Printings**.
6. **Other counter**, **Damage this turn**, **Boost all my creatures**, **Oracle text**, **Rulings**, **Flip** (only for two-sided cards), **Copy**, **Note**.

Each one in 6 opens its own page in the same window, with **Back**, except Flip and Copy, which act at once.

### View Printings

- Nothing about printings is looked up or shown until someone presses **View Printings**.
- Then the window shows them newest first, nine at a time in three rows of three, each with its set and year under it. **Newer** and **Older** turn the pages, with "Page 2 of 16" between them.
- Sol Ring has 138 printings, 16 pages. Forest has 809; Scryfall sends 175 at a time, and the next lot is asked for only when someone gets that far.
- Click one and the card changes to it. It stays where it is, tapped or not, with its counters. For a two-sided card both sides change. The printing in use has a gold border.
- Paper printings only. While loading, the window says so. If Scryfall can't be reached, it gives the same messages as the importer.

### The extras

- **This turn only.** A boost made with it ends when the turn passes to the next player, whoever's turn it was. The pill says "this turn". Boosts from **Boost all my creatures** can be either.
- **Boost all my creatures.** Choose the amount and how long. It goes to every face-up creature on that board, tokens too, not in the commander places. A card whose power or toughness was typed counts as one.
- **Other counter.** The kinds on the community board plus Burden, and any name you type.
- **Damage this turn.** A red pill on the card. When it reaches the toughness the plate turns red; the card isn't moved. It ends with the turn.
- **Copy.** A second one beside it: same printing and side, without counters.
- **Note.** Up to 60 letters, shown on the card to everyone.

### When counters go away

- **[call]** When a card goes to a hand, a deck, or the Grave, Exile or Deck spot, everything added to it is removed: counters, boosts, keywords, damage and note. The chosen printing stays.
- **Flip** keeps what was added, also when done with Page Up and Page Down.
- Moving to another board, changing the table's shape, saving, loading and Rewind keep everything.

## How it works

- The card data already received has what is needed: Archidekt gives power, toughness, loyalty and text for every card and side, Scryfall gives them for tokens and found cards, and related cards come with the token lookup during an import. Import and lookup keep these instead of dropping them.
- If a deck was imported without tokens, related cards are looked up the first time someone points at the card, and kept. No website is new to the host: `archidekt.com` and `api.scryfall.com`.
- Each card carries a small script that only passes clicks on to Global, and its own data in its saved state. All rules live in Global's modules, so a fix there reaches every card.
- New modules, with slashed requires: one for a card's state and rules without TTS calls, one for reading the card data without TTS calls, one for the panel on the card, one for the window, and one that ties them to TTS.
- The token pile, the shared piles, Copy and Find a card all make cards with the same function, so all get controls.

### Tested in TTS on 2026-12-19, before writing this

| Question | Result |
|---|---|
| A panel on a card | Works at a height of 0.3; at 0.12 it is hidden under the card's face. Turned 180 degrees to face the reader |
| Buttons beside the card | Clicks arrive, also on a tapped card. `getHoverObject` is nothing while the pointer is on them, so the card's hover and the panel's pointer-enter must be used together |
| Face down | Nothing shows |
| Into a deck and out | The script stays and `onLoad` runs again, so the panel must be drawn from saved state |
| In a hand | The panel shows. It must be taken off there |
| 160 cards with panels | 60 frames a second, longest frame 0.02 s, the same as 160 without. One computer |
| Scryfall and Archidekt | Printings come newest first. Archidekt had pictures for the nine newest Sol Rings, one of them three days old |

Still to find out, early in the build: whether changing a card's picture keeps its state, how the panel looks while a card is carried, and how state 2 of a two-sided card keeps its own data.

## Done when

- `lua tests/run.lua` passes, with new tests for the rules, the card data, the Tokens list, the pages of printings and who may press.
- In TTS: a real deck imported; a creature, a planeswalker, a two-sided card, a `*` creature and a token each used; tapped, face down, in hand, through a deck, after a change of shape, after saving and loading.
- The Monarch button moves the only one, from its pile and from another player's mat.
- A drawn or face-down card shows nothing, seen from its owner's and another seat.
- README and `findings.md` are up to date.

## Left to the builder

Sizes, exact colors within the table's present style, how tokens are spread when several arrive, and names of functions and files.
