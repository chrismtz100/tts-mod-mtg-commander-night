# Magic table that grows with the group: design

Date: 2026-12-16
Status: approved by the owner on 2026-12-16, with the scoreboard added

Items marked **[call]** are Claude's choices, not something the owner asked for. Change any of them.

## Why

The owner plays Magic (mostly Commander) with friends in Tabletop Simulator (TTS) on Workshop item 2425949312. That table feels outdated:

- It is fixed at four seats. Zones, hands, counters and buttons are separate hand-placed objects.
- It is hard to see whose turn it is. Two small nameplates change colour and a line prints in chat.
- It can track only one commander per player. Its 12 commander damage counters are unlabelled, one per opponent.
- Changing a playmat means pulling an object out of a box and replacing its image.

## Goals

1. The table resizes for 2 to 8 players, and adding a seat is easy, even mid-game.
2. The host chooses the shape: Rectangle or Round.
3. Each player changes their own playmat from the table itself.
4. A bright ring makes the current turn obvious.
5. Each player can have one or two commanders, with separate tax and damage.
6. Everyone can see how long the game, the current turn and each player's average turn have taken, and slow turns get a reminder.
7. All table settings live on the table itself.

## Non-goals for version one

- More than two commanders per player.
- The old table's extra modules: keywords, morph, phasing, encoder, stickers, ability counters, dice and token bags.
- Automating Magic rules beyond the counters described here.
- Publishing to the Workshop. That is a separate step and needs the owner's go-ahead.

## It has failed if

- Resizing scrambles, flips, untaps or reveals anyone's cards.
- A disconnect removes someone's board.
- Players still have to ask whose turn it is.

## Approaches considered

| Approach | Trade-off |
|---|---|
| A. Two facing rows that get longer | Nobody moves when a seat is added. Long at 7 or 8 players, and odd counts leave an empty spot. |
| B. A table with one side per player | Feels like a real pod. Every new seat moves everyone. |
| C. Ready-made layouts for 2, 4, 6 and 8 | Simplest. Wrong size for odd counts, and every change is made four times. |

**Chosen by the owner:** A and B combined, with the host picking the shape. Both use the same seat; only the placement differs.

This is a new table, not an edit of the old one, because the old one has no shared script to build on. The owner asked for either a revamp or a new table; new was Claude's recommendation, and the owner did not object.

## How it works

### Seats

A seat is one unit, built by script from a single template. It contains:

- the playmat
- deck, graveyard and exile spots, and two command spots
- a hand zone in the player's colour
- the turn ring
- a control panel: life, turn timer, average turn time, commander tax, commander damage, Draw, Untap, Playmat, End turn

**[call]** A seat is about 30 inches wide and 24 deep, close to the old table's play area. The builder may tune this.

### Shapes

**Rectangle.** Seats sit in two facing rows. A new seat takes the next free spot at the end, and the tabletop stretches. Life totals sit beside each player's mat.

```
 [B]   [D]   [F]
 ───────────────
 [A]   [C]   [E]
```

**Round.** One side per player: triangle, square, pentagon, hexagon, heptagon, octagon. Life totals move to the middle of the table, each on its owner's side, in their colour and facing them. The middle must be wide enough that neighbouring mats never overlap. At eight players it is about 72 inches across.

With two players, Round looks the same as Rectangle, because a two-sided table is just two people facing each other. The choice is remembered and takes effect at three players.

In both shapes, a small console sits in the middle of the table (see Timers and Table settings).

The host can switch shape at any time from the table settings, after a confirmation. **[call]** Switching keeps the turn order.

### Adding a player

- A friend who connects without a seat sees a **Join table** button on screen.
- Clicking it creates a seat, expands the table and sits them down.
- The host can also add a player from the table settings, to make an empty seat in advance.
- In Rectangle this happens at once, because nobody else moves.
- In Round, if a game is in progress, the host gets one confirmation first, because everyone's seat moves. **[call]** "In progress" means any seat has cards on it.
- **[call]** The new player joins the turn order where they sit, going clockwise. In Round, they sit between the last and first players.
- At eight players, the button says the table is full.

### Moving seats with a game in progress

This applies to Round when the player count changes, and to any shape switch.

- Everything on a seat moves as one block with it: cards, decks, counters and the hand.
- Positions relative to the seat, stacking, tapped state and face-up or face-down state stay the same.
- Objects in the middle of the table keep their position.
- The script waits until nobody is holding an object, then freezes everything while it moves.
- Hidden cards must never be visible to other players during the move.

### Removing a player

- Only the host can remove a seat, with a confirmation. Disconnecting never removes one, so a returning player finds their board intact.
- **[call]** Cards left on a removed seat go into a bag named after that player. Nothing is deleted.
- Round closes the gap. Rectangle leaves the gap so nobody moves, and the next player to join fills it. Empty spots at the end shrink the table.

### Turn ring

- A thick, bright border surrounds the current player's whole card area, in their colour.
- It moves when the turn passes, through the seat's **End turn** button or TTS's own turn controls.
- Turns go clockwise around the table and skip empty seats.
- **[call]** Only the current player and the host can press End turn.
- **[call]** The ring pulses briefly when a turn starts, then stays solid.

### Timers

- **Game clock:** one clock for the whole game, shown on the console in the middle of the table.
- **Turn timer:** each seat has one. It starts at 0:00 when that player's turn starts and stops when the next player's turn starts. It then shows that last time, dimmed, until their next turn. The console also shows the current player's timer.
- **Average:** each seat shows that player's average time over the turns they have finished. The turn in progress is not counted.
- **[call]** The host starts, pauses and resumes the clocks from the console. Pausing stops the game clock and the turn timer together.
- **[call]** Clocks do not run while the game is closed. A disconnect does not pause them; the host can.

### Turn reminder

- The host turns it on or off and sets the number of minutes. **[call]** It starts off, set to 10 minutes, and accepts 1 to 60.
- When the current turn reaches that time, "HURRY UP" repeats across that player's timer, and on the console, until their turn ends. Their time stays visible beside it.
- **[call]** The current player also gets one on-screen message when the time is reached. There is no repeating sound.
- **[call]** Any flashing stays at about once a second, for players sensitive to flashing.

### Scoreboard

- A small on-screen panel shows every seated player's name, colour and life total, the right way up for everyone. It is needed most in Round, where life totals face their owners.
- It updates whenever life changes and when seats are added or removed.
- **[call]** It sits in a top corner, lists players in turn order and marks whose turn it is.
- **[call]** It is display only, and each player can collapse it for themselves.
- **[call]** It appears in both shapes.

### Table settings

- The console has a **Settings** button. The settings panel opens on the table, over the middle.
- **[call]** Only the host can see and use the open panel, so it never covers anyone else's view.
- It holds: shape, adding and removing players, starting life, the turn reminder and its minutes, pausing the clocks, and New game.

### Commanders

- Each player has two command spots. The second is hidden until they press **Add partner**.
- Placing a card on a spot fills in that commander's name.
- Each commander has its own tax counter, which moves in steps of 2.
- Each player's damage list has a row for every other seated player and a column for each of that player's commanders. A column appears only when the commander exists.
- A number turns red at 21. The two commanders are never added together.

```
 Damage taken     Cmdr 1    Cmdr 2
  Blue            - 14 +    -  6 +
  Green           -  0 +    (none)
```

- **[call]** Adding commander damage also lowers that player's life by the same amount, and subtracting restores it.
- **[call]** A player can change only their own numbers. The host can change anyone's.

### Playmats

- The **Playmat** button opens a panel only that player sees.
- They pick from a small gallery or paste an image link. Only their own mat changes.
- The choice is saved with the game and follows the seat when it moves.
- If a link fails to load, the old mat stays and the player gets a message.
- The link must be one that every player's game can open. Uploading straight from a computer is not part of version one.
- **[call]** The gallery starts with about eight simple original designs, with no Magic artwork.

### Life and everyday tools

- **[call]** Life starts at 40. The host can choose 20 in the table settings.
- Draw takes one card from that seat's deck. Untap straightens that seat's cards without flipping them.
- **[call]** Deck importing uses the "MTG Deck/Draft/Cube Importer" by rikrassen, which is already on the old table. It depends on that author's web server, so an outage there stops imports. Credit the author, and ask permission before publishing.
- **[call]** A host-only **New game** button resets life, tax, damage, commander names, the clocks and the averages. It keeps seats, shape and playmats, and leaves the cards alone.

### Saving

Shape, seats, mats, life, tax, damage, commanders, the current turn, all clocks and averages, and the reminder setting survive saving, loading and rewinding.

## Constraints

- Targets the TTS version the owner runs, with its VisualUI system for panels. No Legacy XML for new panels.
- Web requests run from the host's computer only.
- Scripts live as files in this project folder, linked to the TTS save as a Project Folder, not only inside the save.
- One Global script owns the table state. Seat objects hold no state of their own.

## Test these first

None of these has been tried yet. Each could change the design, so check them in a scratch table before building the rest.

1. **Moving a live board.** Move seats holding tapped cards, stacked cards, face-down cards, decks and a full hand. Everything must land as it was, with nothing revealed. If this can't be made reliable, go back to the owner; the fallback is locking Round during a game.
2. **Swapping a playmat under cards.** TTS reloads the object to change its image. Cards on top must not shift.
3. **Size.** An eight-seat table in both shapes must fit inside TTS's play area and stay readable.
4. **The importer.** It must place decks at the right seat after seats have moved.

## Done when

- Going from 2 to 8 players and back works in both shapes.
- A fifth player can join a four-player Round game mid-turn, with every card checked before and after.
- Switching shape mid-game passes the same check.
- A player with two commanders has both tracked separately, and only a single commander reaching 21 turns red.
- Turn timers reset and stop at the right moments, averages match the recorded turns, and the reminder appears at the set time and clears when the turn ends.
- Only the host can open the settings.
- The scoreboard matches the life totals on the table for every player, and collapsing it affects only that player.
- Saving and reloading restores everything listed under Saving.
- A real session with at least one friend connected confirms joining, hidden hands, playmats and the ring from a non-host's view.

## Mockup

`.superpowers/brainstorm/6755-1797474002/content/table-mockup-v2.html` shows both shapes, the timers, the reminder and the settings panel. Its colours and playmats are placeholders.

## Left to the builder

Exact sizes and spacing, colours and panel styling, how the ring is drawn, file layout, and how automated checks are run.
