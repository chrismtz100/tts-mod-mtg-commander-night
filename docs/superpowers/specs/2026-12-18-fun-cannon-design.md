# Free Aim and Chaos Aim

**Wanted:** a funnier dice cannon. Two new sections in its window: **Free Aim**, to shoot silly things anywhere on the table without disturbing anything, and **Chaos Aim**, for a player who knows they have won to wipe out another player's board in style.

**Decided by the owner**
- Free Aim is aimed with the mouse pointer. It shoots slime, paper balls, fireballs, arrows, rocks, sheep, cats and dogs.
- What Free Aim shoots lands on the table and touches nothing else: no card, die, counter or other shot moves.
- Those objects disappear gradually, 3 seconds after they land.
- Chaos Aim: choose a player, then one of two shots.
  - **Dark orb:** where it lands, a dark hole opens, grows, and pulls in everything on that player's board.
  - **Nuke:** a siren and a countdown from 5 to 1 over the whole screen, then the cannon fires a missile that blows up everything on that player's board.
- Anyone with a seat can fire a Chaos shot. Nobody is asked to confirm.
- The models are our own low-poly ones, moved by script.
- A rewind point is saved before a Chaos shot.

**Not wanted**
- Anything in Free Aim that changes the game, even by a hair.
- A Chaos shot that harms anyone but its target, or that can't be brought back.
- Changes to how dice are fired, read and cleared.

## The window

It opens as today, from a cannon, with three tabs. Dice is the first one shown.

```
+--------------------------------------------------+
| Dice cannon · Blue                       [Close] |
| [ Dice ] [ Free Aim ] [ Chaos Aim ]              |
|                                                  |
|  Free Aim                                        |
|  [Slime] [Paper ball] [Fireball] [Arrow]         |
|  [Rock]  [Sheep]      [Cat]      [Dog]           |
|  [        Start aiming        ] [Clear mine]     |
|                                                  |
|  Chaos Aim                                       |
|  Target:  [Red] [Green] [White]                  |
|  [     Dark orb     ] [        Nuke        ]     |
+--------------------------------------------------+
```

Only the chosen tab's part is shown. Targets are all other seats, with the player's name if someone sits there. The Chaos buttons do nothing until a target is chosen.

## Free Aim

- **Start aiming** puts a see-through layer over that player's screen only. Each click fires at the point on the table under their pointer. The button becomes **Stop aiming**. Closing the window, changing tab or leaving the seat stops it too.
- While aiming, that player can't pick things up. A line at the top of their screen says so, with a Stop button.
- A point off the table is moved to its nearest edge.
- The shot leaves the cannon on an arc and lands in about a second, with the cannon's usual recoil.
- On landing: slime flattens into a splat, paper balls and rocks roll a little, the fireball flares and shrinks to a scorch mark, the arrow sticks in at an angle, and animals land on their feet with two small hops.
- Each starts to disappear 3 seconds after landing, gradually: it fades out over about a second and is then removed. A player has at most 12 at once: the oldest goes first. At most four shots a second.

**Touching nothing.** Shots are locked, can't be picked up, and have their colliders switched off. The script works out the arc and stops it at the height of the table, so the table is the only thing they "feel". They are drawn passing through whatever is in the way, and may overlap cards where they land.

## Chaos Aim

1. The script checks that no other Chaos shot, change of table or roll for first turn is under way. If one is, the player is told.
2. A rewind point is saved. This doesn't wait for people to let go of cards, or the target could stall by holding one.
3. Everyone is told who fires what at whom.
4. The shot plays and lands in the middle of the target's mat.
5. Everything on that board is taken away.

**Dark orb:** the hole opens as a black disc with a turning purple rim and grows to the size of the mat in about 3 seconds. Things spiral in, the nearest first, shrinking as they go, and are removed at the middle. Then the hole closes.

**Nuke:** for 5 seconds everyone's screen has flashing red bars at the top and bottom, the word WARNING, the target's name and a large number counting down. The missile then flies a high arc. A white flash, a growing fireball and a mushroom cloud follow. Things are thrown outwards and up and are removed within a second and a half.

**What goes:** every card, deck, counter, die and loose object whose middle is on the target's board, including both side columns, whoever owns it. An import of theirs that is still arriving is cancelled.

**What stays:** the hand, life and other numbers, playmat, seat and cannon, every other board, the community board, and anything someone is holding at that moment.

Things in flight have their colliders off as well, so they can't knock over a neighbour's board.

## If something gets in the way

- The table can't be resized, and no other rewind point is stored, until the Chaos shot is over.
- If TTS hasn't saved the rewind point within 10 seconds, nothing is fired and the shooter is told.
- If the target's seat disappears or a step fails, the effects are removed and the table is released.
- A save made in the middle: on loading, leftover shots and effects are removed, and so is everything that was already being destroyed. Rewinding to the point from before the shot brings the board back.
- New game removes all shots.

## Approaches

- **A, chosen:** our own low-poly models, moved by script. No new tools, and can be built and tested here. No real smoke or sparks.
- **B:** Unity effect bundles. Better looking and with sound, but every change needs the Unity editor.
- **C:** flat pictures. Quickest, but they look like cardboard from the side.

## Builder's calls

- The siren makes no sound. A script can only play sound through the music player, which would cut off what is playing.
- The sizes, times and limits above were checked by eye in TTS and kept. The exact ones are at the top of `freeaim.lua` and `chaos.lua`.
- The countdown has bars, not a border on four sides: a script doesn't know how wide a screen is.
- The cannon turns towards the aim point, and back 1.5 seconds after the last shot.
- The models of a Chaos shot are loaded before it starts, for at most 8 seconds.
- Flying cards turn and tilt but never flip, so no face-down card is shown.
- Empty seats can be targets too, which also makes it possible to test alone.
- Rewind takes the whole table back, not only the target's board.

## Checked first in TTS

All four turned out as hoped (see `findings.md`):

1. `getPointerPosition` gives the point on the table while the pointer is over the see-through layer. If it doesn't, aiming uses a key set in Game Keys, as Space does now.
2. Switching off a collider on a custom model and on cards and decks works, and doesn't come back by itself.
3. A model can fade by making its colour more see-through. If it can't, it shrinks away over the same second.
4. Moving about 100 cards at once is smooth. If not, they go in groups.

## Where it goes

- `Global/mtg/flight.lua`: arcs and spirals. No TTS calls, so it can be tested on its own.
- `Global/mtg/freeaim.lua`, `chaos.lua`: the shots.
- `Global/mtg/panels/cannon.lua`: the tabs. `panels/alarm.lua`: the aiming layer and the countdown.
- `assets/make_things.lua`: the new models. TTS loads them from GitHub's `main`, so they show up only once they are pushed.

## Done when

- The new tests and all existing ones pass.
- In TTS, 20 Free Aim shots onto a board full of cards and dice leave every position and rotation unchanged.
- Each Chaos shot empties the target's board, leaves the hand and every other board unchanged, and Rewind brings the board back.
- Not possible alone: how it looks and aims on another person's screen.
