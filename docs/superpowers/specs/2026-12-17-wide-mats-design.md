# Wide playmats: design

Date: 2026-12-17. The owner asked for wide playmats, no side boards, and the counters below the mat: first 16:9, then the same day corrected to 12:7 (1920 x 1120). Later the same day: the cannon and the token place moved onto the mat's bottom corners, and the cannon's controls into a window.

## What changed

| | Before | Now |
|---|---|---|
| Board | 36 x 28, with a 6 inch side board on each side (49 wide in all) | 48 x 34, no side boards |
| Playmat | 36 x 24 (3:2), pictures 1800 x 1200 | 48 x 28 (12:7), pictures 1920 x 1120 |
| Strip below the mat | 4 inches: life row and commander damage | 6 inches: life row, commander damage and counters |
| Cannon | On the right side board, with its controls | Bottom right corner of the mat; its controls are in a window that opens when it is clicked |
| Token place | Right side board | Bottom left corner of the mat |

Measurements are in inches. A seat is one inch narrower than before, so a rectangle is 4 inches shorter with eight players, and 12 inches deeper. Round tables grow a little.

## The strip below the mat

It stays 6 inches deep: its three rows take 5.84. The cannon, token place, last roll and the player's picture are placed from the mat's bottom edge (`Layout.MAT_BOTTOM`), so they follow it if the mat changes again.

From the left, three rows: who and their clock, life, Draw, Untap, Board Settings and End turn; commander damage; counters. Counters are chips with −, the number and +. Poison is always first and turns red at 10. **+ Add** opens the same Counters window as before and hides when seven are there.

**Last roll** is a small box on the mat, left of the cannon: what was fired (such as "6 d10") and what it showed.

## The cannon and its window

The cannon stands in the bottom right corner of the mat, turned to face the middle. A see-through button on the board's panel lies under it, so clicking the cannon opens its window. The window sits in the bottom right corner of the screen, at three quarters of its designed size, so the mat stays in view: the seven dice, − × n +, **Fire!**, **Clear dice** and **Close**. It is the same window object for everyone; each person sees the die and count of the seat whose cannon they clicked, and its buttons act for that seat. Only that seat's player or the host can fire it.

**Clear dice** takes every die and coin lying on that board, whether the cannon shot it or someone dragged it from the chest, except one that someone is holding. Firing again still clears only that seat's last shot.

The token bag's place is the bottom left corner. New piles from an import keep off both corners and the last roll.

The dice are read with TTS's `getValue`, and the sums were checked against it and against the dice on screen. TTS's d10 has faces 0 to 9; a 0 is read as 10, as at a real table, which can look wrong next to the dice. The d10's tooltip says so.

## Dice land on the mat

The owner asked for no tray: the cannon shoots onto the middle of the player's mat. Dice can hit cards there; that was accepted. Firing again, **Clear dice** and changing the table still take away dice nobody picked up. Measured in TTS: 30 dice in five shots landed on average 0.2 inches from the middle and at most 4 inches away. Trays from older saves are removed.

## Older saves

Saves carry `board = 4` now. Board 3 saves are carried over once: cards on a marked spot go to the same spot, other cards on the mat go to the same place in proportion on the larger mat, the token bag goes to its new place and other things from the side boards go onto the mat's edge. The old side board panels are removed.

## Notes

- Mat pictures are loaded from GitHub, so the new 1920 x 1120 pictures show only once they are pushed. Until then the old ones are stretched.
- Checked in TTS with the mouse: clicking the cannon opens its window; choosing d6 and three dice; Fire; Clear dice took the shot and a dragged d8 from Red's board and left a die on Blue's. Seven counters fit.
- The new panel file is required as `mtg/panels/cannon` (with slashes): see the findings on the older script format.
