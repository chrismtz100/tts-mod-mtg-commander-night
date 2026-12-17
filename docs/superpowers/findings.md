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
- **Links to `cards.scryfall.io` do not load in TTS.** Scryfall answers 400 "generic_user_agent" to a default Unity-style request. The importer is unaffected: it serves pictures from its own host.
- The importer's first use asks the host to allow its service. It currently redirects to `importer.rikrassen.com`. Not tested: the prompt itself and clicking the importer's own panel.

## Hotseat testing

- After a hotseat load, TTS seats the players and runs its own first-turn setup. Until that is done, the native turn colour stays Grey and panels are not drawn. Do not move players before it finishes.
- Each handover pauses the table for a moment. Every hotseat player counts as the host, so "not the host" must be checked by calling `onPanelAction` with `host=false`.

## TTS Lua traps found while building

- `player.getHoldingObjects()` returns nil for a spectator, not an empty table.
- `("...long text..."):match("^%s*(.-)%s*$")` fails with "pattern too complex". Trim with two separate `gsub` calls.
- A text box keeps what was typed while it has focus, whatever the script sets. To clear it, replace it with a box under a new name.
- VisualUI control names allow letters, digits, dots, underscores and hyphens only.
- `Tables.setTable("None")` deletes every hand zone and makes ten default ones, even when the table is already None. Cards held in hand then spill out. Only call it when `Tables.getTable()` (which returns `Table_None`) differs.
- `project_save-and-play` refreshes only the scripts in the save file and restarts from that file. Objects and script state need a full save.
- TTS's turn control cannot hold an empty seat's turn. With `Turns.enable` on, it moves the turn to someone seated.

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
