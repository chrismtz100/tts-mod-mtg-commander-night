# MTG Dynamic Table

A Tabletop Simulator 2.0 table for playing Magic: The Gathering (Commander) with 2 to 8 friends.

- **Grows with the group.** Someone without a seat presses **Join table**; the table makes room, even mid-game, and every board moves with its cards.
- **Two shapes.** Rectangle (two facing rows) or Round (one side per player, life totals in the middle).
- **Turn ring and timers.** A bright border around the current player, a game clock, a turn timer and an average per player, and an optional HURRY UP reminder.
- **Commander tracking.** Two commanders per player, each with its own tax, and damage counted per commander.
- **Playmats.** Press **Playmat** on your seat and pick one, or paste a link to a picture.
- **Scoreboard.** Everyone's life in the corner of the screen.

## Playing

The host presses **Start** on the console in the middle. **Settings**, also on the console, holds the shape, players, starting life, reminder, clocks and New game. Only the host sees it.

Put your deck on the **Deck** spot for the **Draw** button to work. Putting a card on a commander spot fills in its name. **Untap** straightens the cards on your mat, except those on the marked spots.

A removed seat's cards go into a bag in the middle of the table. TTS's **Rewind** has a point saved just before every change to the table. TTS also saves its own points, so it may be two or three steps back.

## Working on it

Scripts are in `Global/`, and TTS loads them as a Project Folder: open the save, link this folder, and use Save & Play. `Global/mtg/layout.lua`, `state.lua` and `clocks.lua` hold the rules and make no TTS calls.

```
lua tests/run.lua          # tests, with standard Lua
lua assets/make_meshes.lua # rebuild the tabletops
python3 assets/make_mats.py # rebuild the playmats (needs pillow and numpy)
```

The table loads its tabletops and playmats from this repository, so it must stay public and keep its name, or `BASE` in `Global/mtg/board.lua` and `Global/mtg/mats.lua` must change. TTS remembers files by address: give a changed file a new name.

`docs/superpowers/findings.md` lists the TTS behaviour that caught us out.

## Credits

The playmats and tabletops here are original. Deck importing uses the [MTG Deck/Draft/Cube Importer](https://steamcommunity.com/sharedfiles/filedetails/?id=2265064081) by rikrassen. It is not part of this repository; ask its author before publishing a table that includes it.

Magic: The Gathering belongs to Wizards of the Coast. This is an unofficial fan project.
