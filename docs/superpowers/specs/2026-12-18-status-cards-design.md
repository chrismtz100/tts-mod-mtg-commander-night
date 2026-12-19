# Piles of shared cards on the community board: design

Date: 2026-12-18
Status: approved by the owner on 2026-12-18, and built

Adds to the [community board](2026-12-18-community-board-design.md). Items marked **[call]** are Claude's choices.

## Why

Players need an easy way to take the monarch or the initiative, and to keep track of similar things. Buttons and settings for each would be too much. Magic has cards for them, with the rules printed on them, so the table offers the cards and the players handle the rest.

## Goals

- A new section on the community board, right of the life graph, as wide as the clock section on the graph's left.
- Four face-up piles there: **Game status**, **Dungeons**, **Emblems** and **Common tokens**. Nobody has to import anything. The mod finds the cards with Scryfall's API.
- The piles stay separate.
- The Monarch, Initiative and Day/Night buttons are removed.

## Not goals

- Enforcing rules, or moving a card when the monarch changes. Players pass it on.
- Tracking a player's place in a dungeon. Any counter or die on the card does that.
- Creature tokens: there are 786, and a deck's own come with its import. Planes and schemes could be piles later.
- Cards for poison, energy, experience, rad and tickets (the boards count these), and reminder cards such as Foretell.
- Changes to the deck importer or **+ Add**.

## What would make this a failure

- A card someone is using is moved, replaced or removed, other than by a new game.
- Two Monarch cards on the table because the mod made a second one.
- Cards from one pile end up in another.
- No internet, or no answer from Scryfall, stops the table from loading.

## The piles

Counts are from Scryfall on 2026-12-18.

| Pile | Cards | Found by |
|---|---|---|
| Game status | 6: The Monarch, The Initiative, Day / Night, City's Blessing, Start Your Engines! / Max Speed, The Ring | Exact names |
| Dungeons | 4: Undercity, Dungeon of the Mad Mage, Lost Mine of Phandelver, Tomb of Annihilation | Exact names, in the same request |
| Emblems | 89, without The Ring | Type: emblem |
| Common tokens | 52: Treasure, Food, Clue, Blood, Map, Copy and so on | Type: token, not a creature or an emblem |

- Exact names are needed for the first two because Scryfall marks status cards no differently from checklists and reminder cards. A future card of that kind must be added to the list by hand. New emblems and tokens are found without a change to the mod, on tables made after they come out.
- The Monarch, The Initiative and Day / Night exist once. The rest are refilled.
- **[call]** The Undercity is in Dungeons, as well as on the other side of The Initiative. A player who loses the initiative stays in their dungeon, so two players can be in the Undercity at once.
- **[call]** Order: Game status and Dungeons as listed from the top, so the Monarch is one drag away. TTS's Search window lists a pile from the bottom, so emblems go from A to Z there, and the tokens most cards make come first; Treasure, the very first, is on top instead. The order changes as cards are taken, because a refilled card joins at the bottom.

## Layout

```
┌───────────┬───────────────┬───────────────────────┐
│ Clock     │ Life graph /  │ Game status  Dungeons │
│           │ counters      │ Emblems      Tokens   │
├───────────┴────────┬──────┤                       │
│ Counters for cards │ Dice │                       │
└────────────────────┴──────┴───────────────────────┘
```

- The section is 400 pixels wide, as the clock section is, and 782 high, the full height of the board. The board grows from 1160 to 1578 pixels wide.
- Two columns of two places, with cards at their normal size and each pile's name above it, always visible. The space below is empty **[call]**. A gap keeps a thick pile from hiding its name, so a third row would need the rows closer together.
- **Rectangle:** the board keeps its scale. The open places for bags of removed cards move, because the longer board would cover them.
- **Round:** the middle is no larger, so the whole board is drawn about 20% smaller, the piles with it. A card goes to its normal size when taken. Nothing on the board may touch the life totals, also with three and four players.
- The clock, the name and the host's three buttons grow to fill the space the old buttons leave.

## How it works

**Finding the cards.** Three requests to Scryfall's card search, about 1.2 MB together: the nine names for the first two piles, the emblems, and the tokens. For the names, only exact ones are kept, because the search also returns "City's Blessing // Elemental". Pictures come from Archidekt's copies, because Scryfall refuses TTS's picture requests. Checked on 2026-12-18: the front pictures for all four piles are there, and the backs of the two-sided status cards.

**When.** Once, the first time a table has no piles yet. They are kept in the save, so later loads ask nothing. **[call]** If a request fails, that pile's place stays empty, the host gets one message, and the next load tries again.

**Taking a card.** Drag the top one, or right-click the pile and choose Search, as with the imported token piles. From then on it is an ordinary card. Refilled cards are replaced as in those piles, once nobody is searching or holding the pile: until then TTS throws a new card out again. TTS turns a deck of two into a loose card when one is taken, so Game status and Dungeons hold several of each refilled card, enough for at least ten in the pile.

**Keeping piles apart.** Each card carries a mark (its memo) that says which pile it is from, and each pile says which one it is. A pile only takes cards with its own mark. Other cards dropped on it lie on top without joining.

**Putting one back.** **[call]** A Monarch, Initiative or Day / Night card dropped on Game status joins it again. An extra copy of a refilled card is removed when dropped on its pile, so piles don't grow. A whole pile that is dragged away goes back when let go.

**A lost card.** **[call]** If the Monarch, Initiative or Day / Night card is deleted, it stays gone until a new game. Rewind also brings it back.

**New game.** Every card is cleared, as now, and full piles are put back.

**Seats changing.** The piles move with the board. Taken cards move with the seat they lie on, as all cards do. If a player with the Monarch leaves, it goes in the bag with their other cards **[call]**.

**Older saves.** The piles are added on loading, and loose things under the new section are moved beside it. Who was monarch, who had the initiative and whether it was day are dropped from the save; players take the cards instead.

## Approaches

| Approach | For | Against |
|---|---|---|
| **Piles by kind on the community board** (chosen by the owner) | Room for every emblem and token; full-size cards; easy to add a pile | Most cards need a search; the board doesn't show that the Monarch is taken |
| One place for each status card there | One drag, and an empty place shows it is taken | Only seven or eight cards fit, so no emblems or tokens |
| Cards in each deck's token pile | Very little to build | Only decks that use them get them; two decks bring two Monarchs |
| Buttons on each player's board | One click | Too much on the boards, and still nothing for dungeons |

## Checks

- Tests: the three requests and what is kept from each; one or all failing; places within the section; nothing overlapping at 2 to 8 players on both shapes; single cards not refilled and others refilled; cards returned, to the right and the wrong pile; new game; loading a save of board 15.
- In TTS: searching the emblem pile and taking one; two people searching at once; how long the pictures take to load for someone joining; cards read, flipped and returned; a round table with three and four players.
