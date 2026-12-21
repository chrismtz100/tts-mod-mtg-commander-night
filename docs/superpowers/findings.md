# Findings from the Task 1 spike (2026-12-16)

Run in a singleplayer scratch table with `Tables.setTable("None")` and a flat locked block as the surface.

| Question | Result | What to do |
|---|---|---|
| Move a live board | Pass. Ten moves in a row (five locking objects, five not): deck order, the seven hand cards, flips and stacks all unchanged; nothing off by more than 0.02 inch | Set position and rotation directly, in one frame |
| Nothing revealed | Pass from one other seat in singleplayer. Another colour's hand shows "?" in its zone, and shows "?" outside it while `setHiddenFrom` is on | `setHiddenFrom` every other colour before the move, clear it 0.6 s after. Recheck with a real friend in Task 11 |
| Playmats | Pass. `tts.image` on an object panel, swapped with `setProperty`; cards on it moved 0 and can be dragged | No `Custom_Tile` needed |
| Ring | `borderWidth` is capped at 32 px (0.32 inch). A coloured root panel with 70 px padding reads clearly | Ring = root background colour plus padding |
| Size | Pass. Objects rest at all corners of 130.4 x 60 and 129 across | Build as planned |
| Importer | Its service answers and its card pictures load. The deck lands 7 inches in front of the hand centre and 2.5 to the left, face down | Hand centre must be under 7 + 12 inches behind the mat's middle |
| Spectator button | Pass. `visibleTo="Grey"` hid the button from a seated player; clicked as Grey, `player.changeColor` seated them | Use as planned |

## Traps

- **A hand zone swallows any loose card placed inside it.** It glides the card up into the hand. This caused every failed early run. Move every hand zone to its final place before placing cards, and never let a zone overlap a seat or the table.
- Hand cards do not follow `setHandTransform`. Move them by the same transform in the same frame.
- `spawnObject({type="Card"})` makes a blank card that never finishes loading. Take cards from a spawned `Deck`.
- After `setLuaScript` an object needs `reload()`. Its VisualUI document survives.
- Pictures can take 5 to 15 seconds to show the first time.
- **`WebRequest` asks the host for permission for every new website.** Loading a picture in VisualUI asks nothing. So a pasted playmat link is checked by showing a preview, not by a request.
- **Links to `cards.scryfall.io` do not load in TTS.** Scryfall answers 400 "generic_user_agent" to a default Unity-style request. Archidekt's copies of the same pictures do load.
- (The old importer, rikrassen's, was replaced on 2026-12-17. See the last section.)

## Hotseat testing

- After a hotseat load, TTS seats the players and runs its own first-turn setup. Until that is done, the native turn colour stays Grey and panels are not drawn. Do not move players before it finishes.
- Each handover pauses the table for a moment. Every hotseat player counts as the host, so "not the host" must be checked by calling `onPanelAction` with `host=false`.

## TTS Lua traps found while building

- `player.getHoldingObjects()` returns nil for a spectator, not an empty table.
- `("...long text..."):match("^%s*(.-)%s*$")` fails with "pattern too complex". Trim with two separate `gsub` calls. `gmatch("(.-)\n")` fails the same way from about 100 letters a line; `gmatch("[^\n]+")` works.
- A text box keeps what was typed while it has focus, whatever the script sets. To clear it, replace it with a box under a new name.
- VisualUI control names allow letters, digits, dots, underscores and hyphens only.
- `Tables.setTable("None")` deletes every hand zone and makes ten default ones, even when the table is already None. Cards held in hand then spill out. Only call it when `Tables.getTable()` (which returns `Table_None`) differs.
- `project_save-and-play` refreshes only the scripts in the save file and restarts from that file. Objects and script state need a full save.
- TTS's turn control cannot hold an empty seat's turn. With `Turns.enable` on, it moves the turn to someone seated.
- Set `Turns.turn_color` before `Turns.enable = true`. The other way round, TTS first gives the turn to the first in `Turns.order` and fires `onPlayerTurn` for them. Checked in TTS.

## "Done when" checks (2026-12-16)

One computer, in singleplayer and hotseat. Nobody else has connected yet.

| Spec line | Result |
|---|---|
| 2 to 8 players and back, both shapes | Pass for Round 4 to 8 and back to 2, and Rectangle with 2, 4, 5, 6 and 8. Rectangle with 3 and 7 is covered only by `tests/` |
| Fifth player joins a four-player Round game | Pass: every card on the boards and in hands compared before and after |
| Switching shape mid-game | Pass, same comparison |
| Two commanders tracked separately, red only at 21 from one | Pass |
| Turn timers, averages, reminder | Pass: 3.00 s and 1.00 s turns gave an average of 2.00. The reminder appeared after its set minute |
| Only the host opens settings | Pass by calling the action as a non-host. Not seen from a real non-host's screen |
| Scoreboard matches; collapsing affects one player | Totals match. Collapsing seen on one screen only |
| Saving and reloading | Pass: state identical, hands kept. Rewind also works |
| Session with a friend | **Not done** |

Script diagnostics: no errors, five type-hint warnings (`global.lua`, `board.lua`, three in `panels/seat.lua`).

## Final review (2026-12-16)

One pass over all the scripts. Each fault below was shown first by a failing test in `tests/global_test.lua`, then fixed. That file uses a stand-in for TTS; the table after it says what was then checked in the game.

| Fault | Fix |
|---|---|
| While a seat was being made for one joiner, a second person pressing Join took it, and the first was left without a seat or a message | The seat is promised from the moment it exists |
| Two joiners could be given the same seat if TTS takes a moment to seat someone (not known whether it does) | The promise lasts one second after seating |
| TTS saves what panels show, so settings or the playmat picker, if open when the table was saved or a rewind point was stored, came back open and Close did nothing | Both panels are made again, closed, on loading |
| An error while bagging a removed seat blocked every later change to the table | The error is caught and reported to the host, and nothing is removed |
| Someone could pick up a card while the rewind point was being saved, and the move went ahead | Checked again after saving |
| The host was still asked about a joiner who had already found a seat, and saying yes added an empty seat | The question is dropped, and no seat is added for someone who has gone |
| Confirming two removals quickly could leave no seats | The last seat is never removed |
| A playmat picker stayed open for the next person at that colour | It closes when its player leaves the colour |

Checked in TTS on Windows, alone at the table, with no script errors:

| Check | Result |
|---|---|
| Settings and picker open, full save, reload | Both come back closed, and Settings opens and closes |
| Adding seats in Round | Pass, one hand zone per seat |
| Removing a seat with a deck, loose cards and a hand | All 52 cards in the bag, and the turn passed on |
| Rewinding across that removal | Pass: seat, cards and life are back |
| Holding a card for over 15 seconds | Nothing changed, and the message named the holder |
| Picking up a card while the rewind point is saved | The move waited, then finished |
| An error while bagging | Reported, and the next change went through |
| HURRY UP on the console | Fits and is easy to read |

Not checked: two real people joining about a second apart. That needs friends.

- On the host, `player.changeColor` takes effect at once.
- TTS stores its own rewind points every 10 seconds or so, also right after a move. The point from before a change can be two or three steps back; use the slider in the Rewind panel.
- TTS keeps you in the seat you had before a load or rewind. If you were a spectator, you still are.

Seen but left alone: if a new tabletop model never downloads, the old top is removed after 60 seconds (`Board.sync`), and cards could fall. Rewind would bring them back. How TTS reports a failed download needs checking first.

## Second round: seats, camera, snapping, windows (2026-12-17)

How TTS behaves:

- Space always returns the camera to the middle of the world. `lookAt` doesn't change that. A key added with `addHotkey` and set to Space runs as well; aiming 3 frames later wins. Each player's setting is kept between loads.
- Never use `attachCameraToObject`: it locks the camera and leaves the player in first person, even after a reload.
- Snap points on an object work for cards and decks, keep face-down cards face down, and straighten tapped ones.
- `onLoad` can't tell loading from rewinding. `Time.time` runs on through both, so a save records it next to the real clock. If both moved on equally, by ten minutes or less, it counts as a rewind. A table without cards at any seat and without a turn never does: the Workshop copy loaded three minutes after uploading it, in the same TTS session, was taken for a rewind and nobody was asked to Play or Watch.
- When a linked folder has newer scripts than the save, the table restarts once more right after loading. Anything clicked before that is lost. Saving the table stops it.
- Positions inside a panel count from inside its border. The border must be added to the panel's size.
- Panels are saved with the names of the people seated.

Checked on one computer, alone, with no script errors:

| Check | Result |
|---|---|
| Seat window on loading; Sit, New seat, Change seat, Stay here | Pass, and the camera goes to the new seat |
| Space | Pass from a bottom seat with 2 and 3 players, a top seat with 8, and a diagonal Round seat with 8 |
| Camera after the table changes shape | Follows the seat |
| Snapping a deck, a tapped card and a face-down card | Pass on Rectangle with 8. One card checked on a diagonal Round seat after the change of shape |
| Commander and partner, placed in either order | Commander on top, two separate cards, both names filled in |
| Untap | Straightens cards on the mat only |
| Border color | Swatch and custom color; kept after saving and loading |
| Both settings windows, left open in a save | Come back closed |
| A copy of a real six-player game from before this round | Cards, hand, life, clocks and playmats unchanged; the commander moved to the new spot |
| The fire | Straight ahead of the bottom seats at a low angle |

Not checked: another person's screen, the Rewind button itself, and Space with exactly 6 players.

## Third round: our own importer (2026-12-17)

How TTS, Archidekt and Scryfall behave:

- A refused website calls the request's callback at once with `is_error`. Until the host decides, nothing is called, so the script gives up after 60 seconds.
- **Allow for This Mod** belongs to a fingerprint of the save's scripts. It was different after the table was saved and loaded again, so TTS can ask again.
- A text box reports what was typed when it loses focus, before the click that took the focus. Pressing Import without Enter works.
- `setProperty` raises an error for a picture address it doesn't accept, such as `file:///`. Pictures must be `http` or `https`.
- A 99-card deck made with `spawnObjectData` lands face down without showing a card. Reading, decoding and building it kept every frame under 0.16 seconds.
- A card's `States` survive decks, shuffling, hands, saving and a change of shape. Switching the state gives the object a new GUID.
- `takeObject` from a face-down deck into a hand leaves the card face down. `deal` turns it up.
- Archidekt answers 429 after about 25 decks in a row. Its card pictures work for tokens too, by Scryfall id.

Checked on one computer, alone, with no script errors. Real decks were used:

| Check | Result |
|---|---|
| 100-card deck from its link | Commander face up on its spot, 99 cards face down on the Deck spot. Bottom and top seats on Rectangle, a diagonal seat on Round |
| Two commanders | In order, not merged, both names filled in, partner spot switched on |
| Import started just before a change of shape | Waited, then landed at the seat's new place |
| Second import beside an old deck, a tapped commander and a die | None of them moved; commander name and tax kept |
| Full mat | Nothing brought in, with the message |
| Two-sided card | Flipped on the table and in hand; both faces kept through a shuffle, a change of shape, saving and loading |
| Tokens | One of each |
| Archidekt refused; Scryfall refused; deck that doesn't exist; not an Archidekt link; bad card back link | Each gives its message. Without Scryfall the deck still lands |
| Custom card back | Used, and kept after saving and loading |

Not checked: importing as a player who isn't the host, a deck with custom Archidekt cards (none was found), a private deck (one that doesn't exist gives the same message), and the messages for a busy or broken website, which are covered by `tests/` only.

## Fourth round: side boards (2026-12-17)

How TTS behaves:

- The Tab line and panels are both see-through, and TTS paints the one whose centre is nearest to the camera last. A board's panel was painted over the line. Scripts can't change the order. Solid objects never cover the line, so playmats and board backs are now solid models.
- Buttons stop working on a panel that lies under the surface cards rest on. The tabletop's collider is therefore 0.05 inch higher than what is drawn, and the solid layers lie between the two.
- **On the table, a picture in a panel is drawn only if it covers the middle of the panel.** Otherwise its place stays empty, without an error. The Steam picture has a small panel of its own for this reason. Windows on the screen don't have the problem.
- With `ambient_type` 1 the light takes its colour from the background picture. The fireplace made white things lavender. It is now a gradient (type 2).
- A new object can't be given a speed until it has stopped spawning and two more frames have passed.
- Dice roll on by about 13% of the distance, so the cannon aims at 0.87 of it.
- An object ignores typed numbers until its `max_typed_number` is set, even if it has `onNumberTyped`.
- A bag with `Order = 1` gives the first thing put in. A copy that goes back in lands at the end, so dragging goes through the tokens in turn.
- `steamcommunity.com/profiles/<id>/?xml=1` holds the address of a player's picture, also for private profiles, without a key.

Checked on one computer, alone, with no script errors:

| Check | Result |
|---|---|
| Tab line across two boards, in two directions | Whole; hidden only where it crosses a button |
| The cannon, all eight seats of a round table, three shots each | Every die stopped in the middle, at most 12 inches from the aim |
| A coin dragged from the chest and dropped on the cannon | Fired, result in chat |
| The owner's three decks | 98, 103 and 100 cards, the totals on Archidekt; bags with 6, 17 and 21 tokens |
| The same token taken four times | Four copies; the bag still held all six kinds |
| A marker dropped on a card, then the card dragged; a number typed on a marker | Travels with it; number set, and kept after saving and loading |
| Eight players, Round to Rectangle with cards, bags and a marker out | Everything moved with its board |
| Counters, partner, playmat, hand after saving and loading | Kept |
| A real game from before this round | Every card on its own board; life, damage, clocks and border kept |
| Place in line with eight players (seats filled by a stand-in) | "You're next" to "7th in line" |
| Speed | About 140 frames per second with two seats |

Not checked: the Steam lookup in TTS itself (the owner must allow the website; the page was read outside TTS, and a sample picture was shown), another person's screen, and pressing these buttons as someone who isn't the host.

## Fifth round: bigger boards (2026-12-17)

How TTS behaves:

- **Loose things further than about 155 inches from the middle of the world are pulled back.** Dice at 155 stayed put; at 165 and beyond they moved 8 to 26 inches inwards. The tables stay within 140.
- The camera can be at most 140 inches away.
- The shipped save uses TTS's older script format. There, a script file that is new in the Project Folder is known by its path with a slash: `require("mtg/upgrade")` works, `require("mtg.upgrade")` doesn't. The error is only shown in the system chat, not in the logs.
- A deck's scale carries over to cards that are drawn or dealt from it.

Checked on one computer, alone:

| Check | Result |
|---|---|
| A save with the smaller boards | Cards on the grave and commander spots land on today's; a tapped card stays tapped; a card between the rows moves beside the chest |
| Rectangle with 2 to 8 seats, Round with 8, and back | Every card kept its place on its board; a loose card travelled with the clock |
| Six dice in one shot: d20, d6, d4, d10 and coins from one seat, then d8 and d20 from three seats on Round | All 48 stayed in their trays |
| Drawing three cards, then changing shape | In hand, and still there afterwards |
| Seven opponents, one with two commanders | The damage row fits and can be read |

Not checked: another person's screen.

## Sixth round: wide mats (2026-12-17)

- On the mat, without a tray, dice stop about where they land: the cannon aims the whole way (it used to aim at 0.87 of it). 30 dice landed on average 0.2 inches from the middle, at most 4 away.
- TTS's d10 (`Die_10`) shows faces 0 to 9, and `getValue` gives 10 for the 0. The dice cannon counts it as 10.
- A see-through button on a board's panel, under a locked, non-interactable model, still gets the click: that is how clicking the cannon opens its window.
- A new script file needs a slashed require here too: `require("mtg/panels/cannon")`. With dots, loading failed with "no such module has been registered", only in the system chat.
- Scripts can't open a file picker or read the player's files. TTS's own Custom window can: its Image field takes a dropped file or one picked with its folder button, puts local files in the player's Steam Cloud by itself, and Apply spawns the object again (`onObjectSpawn` fires) with the new link. That is how a playmat comes from a player's computer.
- A `Custom_Tile` spawned with no image opens its Custom window at once, on the screen of whoever spawned it: for a script, the host. Closing that window without applying deletes the object. On an object that has a picture, the window is under right-click > More Actions > Edit Custom.

## Seventh round: turn counters and mana (2026-12-18)

- `pointer-down` on a control of a board's panel gives the mouse button as its value: 0 left, 1 right, 2 middle. A right click on a button there doesn't open TTS's own menu; beside the button it does.
- `pointer-up` (with the button) and `pointer-exit` come too, and edits to the document meanwhile don't lose them, so a button can be held. If the control is hidden while it is held, the `pointer-up` goes to whatever is then under the pointer. Checked in TTS with the life total, both buttons.
- Built-in icons draw anywhere on a board's panel, unlike pictures. The mana symbols are icons for that reason.
- A press on one control and a release over another: `pointer-exit` and `pointer-enter` come as the mouse crosses over, but where the `pointer-up` goes differs. Between two plain stacks it went to the control under the mouse; in the library window, where the cards are transparent buttons inside a `tts.scroll`, it goes to the button that was pressed. So a drag drops where the mouse last entered, and works either way. Nothing follows the mouse. Checked in TTS, 2026-12-20.
- A `tts.scroll` placed with `left`/`top` straight in the root ignores them and sits at the top left, and doesn't clip. Inside a positioned box at 0,0 it works, with its content in one flow child of known height whose own children are positioned. A style's `position` is only `flow` or `absolute`.
- A `tts.scroll` whose content is wider than it scrolls sideways, with a bar, and the plain mouse wheel scrolls it so. An `edit` with `op = "move"` (id, parent) puts a control in another container without touching how far anything is scrolled; `Kit.diff` uses it when a container's controls change. Pressing a card in such a row and dragging sideways moves the card, not the row. Checked in TTS, 2026-12-20.
- `VisualUI.scrollTo(id, x, y, {player_color = colour})` scrolls a `tts.scroll` nested inside boxes too, not only one at the top of the document. TTS doesn't say how far anything is scrolled, so the library window guesses from the last card the mouse went over. A `tts.scroll` whose content is exactly as wide as it still shows a sideways bar: leave about 30 on the right for the upright bar. While a card is held, the mouse wheel doesn't scroll its zone (reported, not checked), so the zone's top and bottom edges scroll it then. A drag simulated with `input.sequence` sends the same `pointer-enter`/`pointer-exit` as a real one here. Checked in TTS, 2026-12-20.
- A screen document drawn anew (`setDocument`) scrolls back to the top. A window that scrolls keeps the same controls and size and changes only by edits, which `Kit.show` sends when nothing else changed.

Checked in TTS, alone: left and right click on a mana symbol, seven counters beside three-digit mana, and the board turn on the console. Not checked: another person's screen.

- Setting a text box's value to what TTS already has for it does nothing, even if someone has typed over it. To empty a box after an entry, give it a new id.

## Eighth round: a column on each side (2026-12-18)

Checked in TTS, alone, on board 9:

| Check | Result |
|---|---|
| A board 7 table with a deck, commander, grave, exile and token bag | Each on its new place, all cards there |
| A partner, seven counters, three-digit mana, seven opponents, two of them with partners | Everything fits and can be read |
| Six d10 in one shot | Total and dice above the cannon |
| Rectangle with 2, then Rectangle and Round with 8 | Boards clear of each other, cards stay on their places |

Not checked in TTS: importing a deck onto the new places (covered by `tests/`), and another person's screen.

## Ninth round: a token pile instead of a bag (2026-12-18)

- `putObject` into a bag glides the object there and about an inch above the bag, for some 18 frames. With the refilling token bag, every token taken made a second card appear on top. The dice chest still refills this way.
- `putObject` into a deck is instant. A card that comes from below joins at the bottom. An index past the end is refused.
- A locked deck with a tag didn't take an untagged card; an unlocked one without a tag did. The token pile is therefore known by its memo, which a deck keeps when cards leave and join.
- A deck of two becomes a loose card when one is taken, so the token pile holds at least ten cards.

Checked in TTS, with a pile of four kinds and one of a single kind: one token taken, then three in one frame from each. Both were full again, in turn, with nothing seen above them. Not checked in TTS: dragging by hand, and a full import (covered by `tests/`).

## Tenth round: finding a card (2026-12-18)

- A text box says nothing while someone types, and `getProperty` doesn't show it either. It reports on Enter and when it is left.
- **After Enter, TTS never lets that text box be typed in again once it has been left.** Switching `enabled` off and on doesn't help. Removing the control and adding it again under the same name, with `VisualUI.edit`, does, and leaves the rest of the window alone. The Import window has a box for each viewer, so this doesn't disturb anyone else.
- A spawned card is in `getObjects()` at its full size in the same frame, so two quick clicks don't put cards on top of each other.
- Scryfall's name suggestions (`/cards/autocomplete`) leave out Lightning Bolt for "bolt", and `/cards/collection` doesn't find "Fire // Ice" by its full name. `/cards/search` with `order=edhrec` does better at both. A very short word gives about 900 KB.

Checked in TTS, alone: "omnath", "omnth" and "lightening bolt", by Enter and by the Search button; a search with no cards; cards put down by picture and by name, twice for the same one, none on top of another; a two-sided card has its other face; switching tabs. Not checked: another person's screen, and a full deck import since the tabs were added (covered by `tests/`).

## Eleventh round: the community board (2026-12-18)

- **A bare `local x` doesn't always start as nil in TTS.** It can hold what was in its place before, such as a table from an earlier loop. Standard Lua clears it, so the tests passed and the life graph failed in the game. Write `local x = nil`. A test now looks for bare ones.
- `rotateZ` works in a panel's style, clockwise like CSS. The graph's lines are thin boxes turned that way.
- A new script file needs a slashed require here too: `mtg/stock`, `mtg/history`, `mtg/panels/window`, `mtg/panels/shelf`.
- Mouse drags simulated through the API (`input.sequence`) press panel buttons but didn't pick up any object, not even a plain block. `player.action` with grab, move and drop does, and runs the same pick-up and drop events.
- Save & Play went back to the last real save each time, so a test game disappears by itself.

Checked in TTS, alone:

| Check | Result |
|---|---|
| Two, three and eight players: rectangle with 2 and 3, round with 3 and 8 | Faces the pair with three; clear of all life totals |
| A game of 16 turns | Graph right with a point for every turn |
| The Counters window, the row below life, its − and +, + Add | Right |
| X/X taken from the board; First strike let go where it was taken | On the table as 1 / 1 with working buttons; on the player's own mat. Both replaced |
| Monarch, day, a d20 from its button | Right; the die landed on the mat of who pressed |

Not checked: dragging a marker with a real mouse and whether a quick real click sends it to your mat, loading a real save from before this round (covered by `tests/`), a rectangle with 8 on screen, pointing at the graph, a point for every board turn in a real game (covered by `tests/`), and another person's screen.

## Piles of shared cards (2026-12-18)

- **A deck or bag that someone is searching or holding takes no cards.** `putObject` then throws the card out above it. The imported token piles had this fault too; `refill.lua` now waits.
- TTS's Search window lists a deck from the bottom card up. It has a box to filter by name.
- A card that falls on a deck joins it without a player dropping it, and `tryObjectEnterContainer` is asked first.
- A card's other state needs a memo of its own, or it loses it when flipped.

Checked in TTS, alone: the three questions to Scryfall and all four piles; the Search window with 89 emblems; cards taken by script and through Search, with the window left open; a two-sided single card and an extra copy put back; a card on the wrong pile; a whole pile dragged away; 2 and 3 players on a rectangle and 3 on a round table; clearing the table for a new game.

Not checked: two people searching at once, how long the pictures take for someone who joins, dragging with a real mouse, and New game from its button (covered by `tests/`).

## Twelfth round: the fun cannon (2026-12-18)

Tried in TTS before building, alone:

| Question | Result |
|---|---|
| Colliders | `c.set("enabled", false)` on each collider in `getComponentsInChildren()` works on models and cards, and stays after `setScale` and 5 seconds. A locked model moved through six dice and a deck shifted nothing (0.00002). With its collider on, the same path turned a die by 80 degrees |
| Hands | A locked card without a collider can lie in a hand zone: the hand doesn't take it |
| Pointer | `getPointerPosition()` is right to about 0.1 inch while the pointer is over a see-through button. Beside the table it gives a place on the floor |
| Filling the screen | `space = "screen"`, 4000 x 2400, centred. 800 units are the height of a wide screen |
| Which panel is on top | The one shown last. The cannon window must be shown again after the aiming layer |
| Camera | Dragging with the right button on the layer doesn't turn it |
| Clicks through a panel | A control with a background stops them, also without events. One whose background is `#00000000` lets them through, and text in it too |
| Fading | Lowering `a` in the tint works with `MaterialIndex` 1 and 3 |
| 100 cards | Moved and scaled every frame for 3 seconds: about 52 frames a second, the longest 0.1 s |
| Local files | `MeshURL = "file:////Users/..."` loads, for looking at models before a push |

Found while testing:

- **A custom model gets two colliders, one after the other.** At first it has a stand-in box. The real one comes when the model has loaded, switched on, after `spawning` is already false. The first shot of each kind nudged cards by up to 0.74 inch. Wait until `loading_custom` is false too before switching colliders off.
- Rewind's arrow goes back one step at once. Its slider shows a picture of each point first, and the point from before a Chaos shot was the third from the right, because TTS had saved points of its own since.
- `storeRewindState` answers within the same frame, but after the call has returned.
- Setting `Board.BASE` to a local folder breaks the pictures in panels. To look at models before a push, change it only while `Ghost.spawn` runs.

Checked in TTS, alone, with the models loaded from this computer:

| Check | Result |
|---|---|
| 32 Free Aim shots of all kinds into 53 cards, decks and dice | Largest change 0.00003, nothing left behind |
| Eight real clicks, one for each kind | All landed where the pointer was |
| Dark orb at 85 things | Board empty; hand, life and the other board unchanged; longest frame 0.15 s |
| Nuke | Countdown, missile, blast and cloud seen; board empty; hand and the other board unchanged |
| Rewind after a Dark orb at 36 things | All 36 back, none locked, no effects left |
| Script check | No errors, and no warnings in the new files |

Not checked: another person's screen, the models loaded from GitHub, a round table on screen, and more than two seats on screen.

## Seats and roles, 2026-12-18

- `changeColor("Black")` from a script seats a Game Master. Tried with the host only.
- TTS resets the camera when someone changes colour. A `lookAt` in the same frame or one frame later loses to that; two frames later it stays. The table uses three.
- `setDocument` takes only `center` and the four corners as `anchor`. Anything else is an error. The tests check this now.
- `view.capture` doesn't work while the local player is a spectator.

Checked in TTS, alone:

| Check | Result |
|---|---|
| Trading places with cards face up, face down and in both hands; two facing seats | Every card on its own board or in its own hand, still face down; the camera followed |
| The same at a round table with three seats | The two boards traded places, the third stayed |
| Watch, Game Master and Play, one after another | Camera on the seat each time |
| Game Master and spectator pressing a life total | Changed for the Game Master, not for the spectator |
| Changing colour during a game through TTS | Put back |
| Steam IDs through saving and loading | Unchanged |

Not checked: two real people swapping, a Game Master who isn't the host, and how soon the camera moves on someone else's computer.

## Card controls (2026-12-19)

Tried in TTS before building, alone:

| Question | Result |
|---|---|
| A panel on a card | Drawn at a height of 0.3 in the card's own units; at 0.12 it is under the face. `rotation = {90, 180, 0}`. Under a face-down card it can't be seen |
| Presses | Arrive, also on a tapped card. While the pointer is on a button beside the card, `getHoverObject` is nil: the panel's `pointer-enter` and `pointer-exit` say it is still there |
| Into a deck and out | The script and its state stay, and `onLoad` runs again. Panels must be drawn anew |
| `setCustomObject({face = ...})` and `reload()` | The card keeps its GUID, state, place and turn. The back must be given too, or TTS forgets it and logs "Malformed URL" |
| Two-sided cards | Each state has a script and state of its own. `onObjectStateChange(object, old guid)` fires, and the first side has its old GUID again when flipped back |
| Hands | `onObjectEnterZone` and `onObjectLeaveZone` fire for hand zones, and `getZones()` lists them |
| Turning face down | `flip()` fires `onObjectRotate`; `setRotation` fires nothing |
| 160 cards with panels | 60 frames a second, longest frame 0.02 s, as without |

- **`object.call(name)` gives nothing back** across scripts here. `getVar` does, for texts and numbers.

Tried after building, alone on one computer, with two real decks on the table (98 cards and 6 tokens, 103 cards without tokens):

| Done when | Result |
|---|---|
| A deck imported | 2.5 seconds. Cards and tokens have controls |
| Creature, `*` creature, planeswalker, token | Numbers right. +1/+1 and ability buttons pressed with the mouse |
| Two-sided cards | Kuja and Westvale Abbey kept their counters when flipped, and the window followed. Elesh Norn's back, a saga, shows no numbers |
| One picture, two names | Emeritus of Woe, through Find a card, has the creature's 5/4 |
| Counters | Left-click added 1, right-click took 1 away |
| Tapped, stacked | Shown, and the buttons work |
| Face down, in hand | Nothing shows, seen from its owner's seat |
| Through a deck | What was added is gone |
| Monarch, Initiative | The only one moved from its pile. From another mat: only in `tests/` |
| Printings | Newest first, pages 1 and 2 of Sol Ring's 16, picture changed, both sides of Kuja follow |
| Turn passed | "This turn only" boosts and damage went away |
| Changed shape, saved and loaded | Counters, keywords, note, set power, printing and side all stayed |
| Rewind | Went back to a stored point: the counter was 2 again, the note stayed, and a card added later was gone |
| A table saved on 2026-12-18 | Loads without errors. Cards already in its piles have no controls |
| Speed | About 57 frames a second over 8 seconds, longest frame 0.094 s |
| Log and script checker | No errors. The checker warns that `getState`, `tell` and `it` can be nil: they are set in `init` or checked first |

- **TTS works slowly in the background**, so a screenshot can show an older moment. Wait, take another, and only then call it a bug.

Not checked: anyone else's screen. That includes a hidden card seen from another seat, buttons only for the person pointing, and a drag by hand. Eight players with full boards, and a real table where the host refuses Scryfall.

Tried after the review, alone, with the smaller numbers:

| Question | Result |
|---|---|
| Numbers on the card | Cover the printed ones on a 2015 frame, a 2003 frame and a planeswalker |
| Clicks on them | Power +1 with the left button, toughness −1 with the right, loyalty +1. Both halves can be hit |
| Keywords | Eight and View More, then all fifteen and View less |
| A card carried across a hand | While held it is in the zone (`getZones()`). It keeps what was added, also once dropped on the mat, and loses it when dropped in the hand |

- **`project.save-and-play` can bring back an older table.** With `savedToDisk: false`, cards put down since the table was loaded are gone. Save the table first. The autosaves in `Saves` had them.

Tried with stats on every card and the overlay switch, alone:

| Question | Result |
|---|---|
| Vehicle, land, planeswalker | Copter shows 3/3. A Forest with a +1/+1 counter shows 1/1. Liliana with two shows 2/2 above her loyalty |
| Overlay off, with the mouse | Every card on the board was bare, also under the pointer. On again: all back |

- **A window 84 from the top has room for about 820.** A taller one is moved up, under TTS's menu, which hid the card's name. A test holds the first page of More to that.

## Importing from Moxfield (2026-12-19)

- **Moxfield's deck API answers TTS, but refused the same request sent with `curl`.** `https://api2.moxfield.com/v3/decks/all/<id>` gave 403 from Cloudflare outside the game and 200 inside it, both with the mod's own name as `User-Agent`. So test it from TTS.
- A reload of the table drops a request that waits for the host's permission, and its prompt with it.
- Moxfield describes cards as Scryfall does, faces included. Its `id` is its own: the printing is `scryfall_id`. It gives no oracle id, so the printings page asks Scryfall for it.
- The ids in links tell capitals apart.

| Checked in TTS, alone | Result |
|---|---|
| Federation Fleet, one commander | Commander on its spot, 99 cards face down, 7 tokens. All 90 different cards have a picture on Archidekt |
| A second deck from its `/primer` link, through the window, with a two-sided commander | Landed beside the first, which didn't move. The commander and two cards in the deck have both sides |
| A link to another site | Its message fits the window |

Not checked in TTS: a private deck, and a player who isn't the host.

## The mana pentagon (2026-12-19)

- Several pictures can be shown on a board if they are one picture that fills a small panel of its own, with clear buttons and the numbers on top. The mana symbols are drawn that way (`assets/make_mana.py`), so they no longer have to be built-in icons.
- A picture that isn't on GitHub's `main` yet shows everyone "WWW Image Error: 404". To see one before a push, serve it from `127.0.0.1` and set it with `setProperty`: TTS loads that.
- `project.save-and-play` dropped the commander, deck and token pile again (`savedToDisk: false`). Loading the save made just before it brought them back and ran the new scripts.

Checked in TTS, alone: a board 16 table with a commander, a deck and a token pile (only the tokens moved), and left and right clicks on symbols and numbers. Not checked: another person's screen.

## Prebuilt decks (2026-12-19)

- Moxfield's deck search answers TTS: `https://api2.moxfield.com/v2/decks/search` with `authorUserNames` and `fmt`. `v2/users/<name>/decks` gives 404. It sends at most 100 decks at a time, whatever `pageSize` says.
- `fmt=commanderPrecons` leaves 208 of the 2,177 decks of `WizardsOfTheCoast`, in three answers of up to 140 KB. Getting them took 10 to 20 seconds just after the table loaded.
- Its `filter` also matches what is inside a deck, not only the name.
- The list doesn't name the commanders: `commanders` is empty.

Checked in TTS, alone: the list, a search for "tarkir" (5 decks), and importing Temur Roar (commander on its spot, 99 cards, 8 tokens). The buttons were called from Lua, not clicked with the mouse. Not checked: paging, and someone who isn't the host.

## Pictures in the Prebuilts list (2026-12-20)

- Each deck in the list has `mainCardId`, Moxfield's own id for the card it shows. Its site's thumbnail is `https://assets.moxfield.net/cards/card-<mainCardId>-art_crop.webp`, and the same address with `.jpg` gives a JPEG. Both answered 200 in TTS, as did `-normal` in both formats. All 208 precons had one.
- `assets.moxfield.net` is a website of its own: the host is asked to allow it the first time the pictures load.

Checked in TTS, alone: pages 1 and 21, all eight pictures showing on each. Not checked: someone who isn't the host.

## A faster Import window (2026-12-20)

- **`VisualUI.setProperty` is slow: 10 to 60 ms a call**, longer for `image` and `visible` than for `text`, whether or not the value changed, and with `player_color` or without. `setProperties` is no faster. One `edit` with 32 property changes for one colour took 94 ms, and with 8 changes for everyone 5 ms.
- `edit` takes `{player_color = ...}` like `setProperty`, and is all or nothing: one picture TTS refuses rejects every change in it.
- The Import window set about 75 properties for each person on every refresh, so any click with it open took 1.4 to 1.6 s. Now each person gets one `edit` with only what changed, and only for the tab they have open: Next takes 125 ms, a refresh with nothing new 43 ms (34 ms with the window closed). The card back is still sent alone, since its link can be refused.
- A text box put in anew after Enter (`ImportPanel.renew`) is empty, so it is sent its text again even though that didn't change.

Checked in TTS, alone: paging Prebuilts, going between tabs, the card back. Not checked: someone who isn't the host.

The same is now `Kit.personal`, used by the Import window and the dice cannon. The cannon set 3 properties and about 15 button colours one at a time on every refresh while it was open, about 80 ms. Now picking a die or how many takes 42 to 45 ms, as much as a refresh with it closed. Its tabs still take about 130 ms: that is showing and hiding their controls, not these values.

Other windows timed the same day, with 2 seats unless said: the base refresh 50 to 70 ms (90 to 105 at 6 seats, half of it `Kit.diff` on documents that didn't change); the board picker 92 to 136 ms to open, 63 to 112 ms for a page (once 185 to 262 ms, which varied from run to run in TTS), and 22 to 85 ms to close (a first try gave 342 ms a page and 297 ms to close, which repeated tries didn't show again; a page is mostly the edit that shows the next 10 pictures, 27 to 54 ms); adding a seat 600 to 800 ms, every seat panel drawn anew at about 100 ms each; the library window 55 to 140 ms an action; the card window 8 to 33 ms; Draw 7 176 ms.

## Shared piles load on a click (2026-12-19)

The four shared piles made a new table slow to open, so each is now loaded by **Click to load** in its place. A table that already has piles keeps them.

Checked in TTS, alone: an empty table, with Game status and Common tokens loaded while the other two stayed buttons. The buttons were called from Lua, not clicked with the mouse. Not checked: another person's screen, and how much faster a new table opens.

## Scry, Surveil, Mill, Look and the opening hand (2026-12-20)

- A face-down deck lists its cards from the top: `getObjects()[1]` is the next draw. A face-up one lists them from the bottom. `takeObject` and `putObject` take their index from the same list.
- `takeObject` and `putObject(card, index)` work within one frame, also many in a row, followed by `shuffle` and `deal`. Nobody sees a card move. The index to use for the end of the list is the number of cards in the deck by then.
- Cards from a hand can be put straight into a face-down deck. They turn over by themselves. The hand still lists them until the next frame.
- A deck of one becomes a loose card at once, as `deck.remainder`. What is put on a loose card with `putObject` goes on top, and the two make a new object.
- Cards in a new deck have no GUID until they have been out of it, so a deck can only be recognized by its names and GUIDs in order.
- `object.addContextMenuItem({label, icon, children})` makes a submenu like TTS's own Draw. Items aren't saved: they are added in `onLoad` and `onObjectSpawn`, which also comes for the deck that two cards make. `onObjectSpawn` doesn't come for what is in a loaded save, so nothing is there twice. An icon name TTS doesn't have shows no icon, without an error (`tombstone`, `eye-arrow-down`).
- **Cards that fly:** `takeObject({smooth = true})` and `setPositionSmooth` take about 0.7 seconds. A card that falls onto a deck joins it by itself, on top, so cards in the air are locked: they then stay where they arrive, and nobody can take them. A locked card moves smoothly and can be dealt, and putting it into a deck works, but `card.putObject` on a locked card returns nothing: it is unlocked first. A card that leaves a deck is not locked.
- `player.showInputDialog(question, text, callback)` opens with the cursor in its box, and Enter presses OK.

First built as controls on the board: a column and a tab with a window, then words inside the Deck outline. The owner wanted neither, and chose the right-click menu, for any pile. Tables saved in between can have `mtg-decktools` objects, which `Board.sync` takes away.

Then the owner wanted to see the cards move, also those that go back on top: they rise into a row beside the pile, face down, and fly on from there.

Checked in TTS, alone. With the mouse, on a deck from a save: the menu, its numbers, X with a typed 3, and a card sent to the bottom. From Lua, with the entries of the menu: a face-up graveyard, piles of two (face down and face up), a pile off the boards, milling until empty; Draw 7, mulligans and Keep. With the cards flying: their positions every quarter second, a Look with each destination, Mill while cards were in the air (refused), piles of two, and the opening hand. Not checked: another person's screen, someone who isn't the host, and cards from another importer.
