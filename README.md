# MTG Dynamic Table

<img src="assets/thumbnail.jpg" alt="A six-seat round table in front of a fire" width="480">

A Tabletop Simulator 2.0 table for playing Magic: The Gathering (Commander) with 2 to 8 friends.

- **Grows with the group.** When you load the table or join it, a window asks where you want to sit. **New seat** makes room, even mid-game, and every board moves with its cards.
- **Two shapes.** Rectangle (two facing rows) or Round (one side per player, life totals in the middle).
- **Turn ring and timers.** A bright border around the current player, a game clock, a turn timer and an average per player, and an optional HURRY UP reminder.
- **Commander tracking.** Two commanders per player, each with its own tax, and damage counted per commander. Press **+ Partner** under your commander to add the second, which sits behind the first.
- **Cards snap into place.** Deck, graveyard, exile and commander spots all pull cards and decks straight.
- **Board Settings.** The gear on your seat opens playmats (pick one, or paste a link to a picture), the color of your turn border, and **Change seat**.
- **Scoreboard.** Everyone's life in the corner of the screen.

## Playing

The host presses **Start** on the console in the middle. **Settings**, also on the console, holds the shape, players, starting life, reminder, clocks and New game. Only the host sees it.

Put your deck on the **Deck** spot for the **Draw** button to work. Putting a card on a commander spot fills in its name. **Untap** straightens the cards on your mat, except those on the marked spots.

A removed seat's cards go into a bag in the middle of the table. TTS's **Rewind** has a point saved just before every change to the table. TTS also saves its own points, so it may be two or three steps back.

### Make Space center on your own seat

TTS's Space key goes to the middle of the world, and a table can't change that by itself. Each player does this once: **Menu > Game Options > Game Keys**, then set **Center on my seat** to Space. It follows your seat when you move or the table grows.

## Working on it

Scripts are in `Global/`, and TTS loads them as a Project Folder: open the save, link this folder, and use Save & Play. `Global/mtg/layout.lua`, `state.lua` and `clocks.lua` hold the rules and make no TTS calls.

```
lua tests/run.lua          # tests, with standard Lua
lua assets/make_meshes.lua # rebuild the tabletops
python3 assets/make_mats.py # rebuild the playmats (needs pillow and numpy)
```

The table loads its tabletops, playmats and background from this repository, so it must stay public and keep its name, or `BASE` in `Global/mtg/board.lua` and `Global/mtg/mats.lua` must change. TTS remembers files by address: give a changed file a new name.

`docs/superpowers/findings.md` lists the TTS behaviour that caught us out.

## Credits

The playmats and tabletops here are original. The background is "Fireplace" by Greg Zaal from [Poly Haven](https://polyhaven.com/a/fireplace) (CC0), resized and turned. Deck importing uses the [MTG Deck/Draft/Cube Importer](https://steamcommunity.com/sharedfiles/filedetails/?id=2265064081) by rikrassen. It is not part of this repository; ask its author before publishing a table that includes it.

Magic: The Gathering belongs to Wizards of the Coast. This is an unofficial fan project.
