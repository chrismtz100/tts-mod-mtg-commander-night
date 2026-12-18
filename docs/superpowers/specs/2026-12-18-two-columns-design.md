# A column on each side of the mat

**Wanted:** a left side for each board, and the crowded strip below the mat broken up. Nothing but cards on the mat.

**Done already:** the empty left column, 5.4 inches wide like the right one, with the mat in the middle (board 8).

**Decided by the owner**
- The commander, counters and mana move to the left column.
- The token bag goes to the bottom left, with the Import button below it.
- Last roll went above the cannon at first. Later the same day the owner had its box removed: the result is shown just below the cannon.
- The strip below the mat is as deep as the columns are wide, so the mat has the same 5.4 inch border on three sides.

## Layout

The board is 42.8 x 24.08 inches, 0.6 less deep than before: the strip loses its third row, and its two rows get taller. A column is 270 x 1204 pixels (50 to the inch). Pixels from the board's top:

| Left column | From | To |
|---|---|---|
| Commander, with the partner's card showing above it | 10 | 279 |
| Counters, two across and four down: seven and + Add | 289 | 719 |
| Mana, three across and two down | 734 | 918 |
| Tokens | 928 | 1152 |
| Import | 1160 | 1194 |

| Right column | From | To |
|---|---|---|
| Deck, Grave, Exile, where they are now | 10 | 706 |
| Cannon | 921 | 1091 |
| What it rolled, 250 wide | 1096 | 1194 |

The strip is 270 pixels deep, with two rows of 120 and 10 around them (they were 86 and 92), in the same order as now: you, time, life and the turn buttons; then commander damage.

**Builder's calls**
- Tax and + Partner go beside the commander's card, not above and below it. That is what makes room for seven counters.
- Counters are narrower, 125 pixels instead of 176, with narrower buttons. Long names are cut short, as now.
- Dice still land in the middle of the mat.
- An imported deck that finds its spot taken may use the whole mat, now that nothing is marked on it.

## Saves

This is board 9. Boards 1 to 8 are carried over: the commander, partner and token bag go to their new places, the piles stay on theirs, and cards on the mat keep their place on it.

## Approaches

- **A, chosen:** commander, counters and mana in the left column. Clears the mat, but fills both columns.
- **B:** life, picture and timer on the left. The commander stays on the mat and the board can't get much shallower.
- **C:** only counters and mana on the left. The smallest change, but the commander still covers the mat's corner.

## Checks

Tests for what fits, what overlaps and every older board. In TTS: 2 and 8 seats on both shapes, a partner with seven counters, an import, a shot from the cannon, and the table from `claude-backup-before-left-column.json` carried over.
