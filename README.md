# Magic the Gathering: Dynamic Table

<img src="assets/thumbnail.jpg" alt="A gold hexagon with six playmats around a fire, over the name Magic the Gathering: Dynamic Table" width="480">

A Tabletop Simulator 2.0 table for playing Magic: The Gathering (Commander) with 2 to 8 friends.

- **Grows with the group.** When you load the table or join it, a window asks where you want to sit. **New seat** makes room, even mid-game, and every board moves with its cards.
- **Two shapes.** Rectangle (two facing rows) or Round (one side per player, life totals in the middle). On a rectangle the clock, the settings and loose pieces sit at the side: at the empty seat if there is one, otherwise on an extra strip on the left.
- **Turn ring and timers.** A bright border around the current player, a game clock, a turn timer and an average per player, and an optional HURRY UP reminder.
- **Commander tracking.** Two commanders per player, each with its own tax, and damage counted per commander. Damage shows each opponent's name. Press **+ Partner** under your commander to add the second, which sits behind the first.
- **Deck importer.** Press **Import** beside your Deck spot and paste an [Archidekt](https://archidekt.com) link. Your commander, deck and a bag of tokens that never runs out land on your board.
- **Dice cannon.** In the bottom right corner of your mat. Click it to open its window: choose a die and how many, press **Fire!**, and they land in the middle of your mat. The result shows beside the cannon as **Last roll**, with what was fired. On a d10, 0 counts as 10. A chest beside the clock has every kind of die.
- **Counters.** A row below your playmat. Poison is always there. **+ Add** has more, for you or for a card, and takes any name you type.
- **Place in line.** When it isn't your turn, your board says how many turns until it is. The host can give anyone the turn with **Set turn**.
- **Cards snap into place.** Deck, graveyard, exile and commander spots all pull cards and decks straight.
- **Board Settings.** The gear on your seat opens playmats (pick one, or paste a link to a picture), the color of your turn border, and **Change seat**.
- **Scoreboard.** Everyone's life in the corner of the screen.

## Importing a deck

Press **Import**, paste the link to a public Archidekt deck and press **Import** again. The commander goes to its spot, the rest is shuffled face down on the Deck spot, and a bag with the deck's tokens lands on the **Tokens** spot, in the bottom left corner of your mat. Drag a token out, or right-click and Search to choose one; another copy takes its place. Nothing already on your board is moved: if a spot is taken, the new cards go on a clear part of your mat.

- Each card keeps the printing chosen on Archidekt. Cards left out of the deck there, such as Maybeboard and Sideboard, are not brought in.
- Two-sided cards flip to their other face with TTS's states: right-click the card, or use the Page Up and Page Down keys.
- You can paste a link to a picture for your card backs. It is kept with your seat.
- The first time, TTS asks the host to allow `archidekt.com` (decks) and `api.scryfall.com` (tokens). **Allow for This Mod** can be asked again after the table changes; **Allow Always** is asked once. Without Scryfall, decks arrive without tokens.
- It also asks about `steamcommunity.com`, to show each player's Steam picture beside their name. Refuse it and the first letter of the name is shown instead.

## Playing

The host presses **Start** on the console with the clock. **Settings**, also on the console, holds the shape, players, starting life, reminder, clocks and New game. Only the host sees it.

Put your deck on the **Deck** spot for the **Draw** button to work. **Untap** straightens the cards on your mat, except those on the marked spots.

**Dice:** they land on your mat and can bump your cards. Dropping a die of your own on your cannon fires it. Firing again clears your last shot. **Clear dice**, in the cannon's window, takes away every die and coin on your board, wherever it came from, except one someone is holding.

**Counters on cards:** drop a marker on a card and it travels with the card. Press − or +, or point at it and type a number.

A removed seat's cards go into a bag beside the dice chest. TTS's **Rewind** has a point saved just before every change to the table. TTS also saves its own points, so it may be two or three steps back.

### Make Space center on your own seat

TTS's Space key goes to the middle of the world, and a table can't change that by itself. Each player does this once: **Menu > Game Options > Game Keys**, then set **Center on my seat** to Space. It follows your seat when you move or the table grows.

## Working on it

Scripts are in `Global/`, and TTS loads them as a Project Folder: open the save, link this folder, and use Save & Play. `Global/mtg/layout.lua`, `state.lua` and `clocks.lua` hold the rules and make no TTS calls.

```
lua tests/run.lua          # tests, with standard Lua
lua assets/make_meshes.lua # rebuild the tabletops
lua assets/make_things.lua # rebuild the cannon, chest, markers and boards (and the tray, no longer used)
python3 assets/make_mats.py # rebuild the playmats (needs pillow and numpy)
python3 assets/make_icon.py # rebuild the icon and the Workshop picture (same)
```

The table loads its tabletops, playmats and background from this repository, so it must stay public and keep its name, or `BASE` in `Global/mtg/board.lua` and `Global/mtg/mats.lua` must change. TTS remembers files by address: give a changed file a new name.

`docs/superpowers/findings.md` lists the TTS behaviour that caught us out.

## Credits

The playmats, models and card back here are original. The background is "Fireplace" by Greg Zaal from [Poly Haven](https://polyhaven.com/a/fireplace) (CC0), resized and turned. Decks and card pictures come from [Archidekt](https://archidekt.com), and token lists from [Scryfall](https://scryfall.com). Neither is connected with this project.

Magic: The Gathering belongs to Wizards of the Coast. This is an unofficial fan project.
