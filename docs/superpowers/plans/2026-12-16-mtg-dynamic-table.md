# Dynamic Magic Table Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A Tabletop Simulator (TTS) table for Magic that grows from 2 to 8 seats in a rectangular or round shape, with built-in playmats, a turn ring, timers, two-commander tracking and a scoreboard.

**Architecture:** One Global script owns a plain-data `state` table. Pure modules (`layout`, `state`, `clocks`) do the maths and rules and are tested outside the game. Thin modules (`board`, `mover`, `panels/*`) turn state into TTS objects and VisualUI documents, and are checked in the running game.

**Tech Stack:** TTS Lua (MoonSharp), VisualUI documents (`format = "tts-ui"`, `version = 1`), standalone Lua for tests, the `tabletop-simulator` MCP tools.

**Spec:** `docs/superpowers/specs/2026-12-16-mtg-dynamic-table-design.md`. The look to match: `.superpowers/brainstorm/6755-1797474002/content/table-mockup-v2.html`.

## Global Constraints

- 2 to 8 players. Shapes: `"rect"` and `"round"`. Round with 2 players uses the rect layout.
- VisualUI only for new panels; no Legacy XML.
- All game state lives in Global. Seat objects only forward events.
- Only the host (`player.host`, not promoted players) can use settings, pause, remove seats or start a new game.
- A player can change only their own numbers; the host can change anyone's.
- A disconnect never removes a seat. Removing a seat never deletes a card.
- Hidden cards are never visible to other players, including during a move.
- Starting life 40, or 20 by setting. Commander damage turns red at 21 from one commander. Tax moves in steps of 2.
- Reminder: off by default, 10 minutes, allowed 1 to 60. Flashing at most once a second.
- Lua must run in both MoonSharp and standalone Lua: no `//`, bitwise operators, `goto`, `table.unpack` or `unpack`.
- Never save over, publish or upload anything without the owner's OK. Work in a new save named `mtg-dynamic-table`.

## Review Focus

1. Two people click Join at the same moment, or the host resizes during a move: one resize finishes before the next starts, and both people get different seats. (Task 6)
2. A player picks a colour from TTS's own menu, or leaves mid-turn: their seat and board stay, and the host can still end the turn. (Tasks 3, 7)
3. A pasted playmat link is a web page, is dead, or isn't a link: the old mat stays and the player gets a message. (Task 9)
4. A card sits across a seat's edge or in the middle of the table during a move: it goes with the seat holding its centre, or stays put if none does. (Tasks 2, 6)
5. Someone is holding a card or searching a deck when a move starts: the move waits, and after 15 seconds tells the host who it is waiting for and stops without changing anything. (Task 6)

## Files

| File | Responsibility |
|---|---|
| `Global/global.lua` | TTS events, the action router, the one-second tick, save and load |
| `Global/mtg/layout.lua` | Pure. Where seats, life totals and the table go |
| `Global/mtg/state.lua` | Pure. Seats, turn order, life, commanders, permissions |
| `Global/mtg/clocks.lua` | Pure. Game clock, turn timers, averages, reminder |
| `Global/mtg/board.lua` | Creates and places the tabletop, seat objects and hand zones |
| `Global/mtg/mover.lua` | Moves live boards when seats move |
| `Global/mtg/panels/seat.lua` | Mat, ring, card spots and controls on a seat |
| `Global/mtg/panels/console.lua` | Clock, pause and settings in the middle of the table; life totals for Round |
| `Global/mtg/panels/screen.lua` | Join button, scoreboard, playmat picker |
| `assets/make_meshes.lua`, `assets/mesh/` | Polygon tabletops with 3 to 8 sides |
| `assets/mats/` | Eight original gallery images |
| `assets/importer.json` | rikrassen's importer object (GUID `ee7851`) from Workshop item 2425949312, unchanged |
| `tests/run.lua`, `tests/*_test.lua` | Tests for the pure modules |

## Shared definitions

World axes: x right, y up, z from the bottom row towards the top row. Yaw is clockwise seen from above. A seat with yaw 0 is at the bottom (negative z), facing +z. A **pose** is `{x, z, yaw}`; a seat's pose is its centre. Local coordinates are `lx` (player's right) and `lz` (towards the table centre).

```lua
-- layout.lua constants, in inches
W, D, GAP, RIM = 30, 24, 2, 1.8   -- seat width, depth, gap between seats, table edge
RECT_HALF_GAP, MIN_R = 4.2, 16.5  -- middle strip in rect; smallest open middle in round
-- D is 16 of mat plus three 2.6-inch control rows and spacing.

state = {
  shape = "rect", startLife = 40, turn = nil,  -- turn: colour or nil before the first start
  seats = { [colour] = seat }, order = { colour, ... },  -- order: clockwise
  slots = { [colour] = 0..7 },                 -- rect only: column floor(slot/2), even = bottom row
  clocks = { game = 0, turn = 0, running = false },
  alarm = { on = false, min = 10, fired = false },
}
seat = { life = 40, partner = false, cmdr = {"", ""}, tax = {0, 0},
         dmg = { [colour] = {0, 0} }, mat = url, last = 0, total = 0, turns = 0 }
COLORS = {"Red","Blue","White","Green","Orange","Purple","Yellow","Pink"}  -- order given to new seats
```

Rect columns 0, 1, 2, 3 sit at x = -16, 16, -48, 48, so existing seats never move when one is added.

In-game checks use `tts_lua_run`, `tts_view_capture`, `tts_logs` and `tts_scripts_diagnostics`. "Reload" means `tts_project_save-and-play`, then `tts_status` until `ready`. Use a hotseat session to check several seated players alone.

---

### Task 1: Prove the risky parts

**Files:** Create `docs/superpowers/findings.md`. Everything else is throwaway in a scratch table; keep no code.

**Interfaces:** Produces findings that Tasks 5 to 10 read: `SURFACE_Y`, how hidden cards are covered during a move, how mats are drawn, how the ring is drawn.

- [ ] **Step 1: Moving a live board.** With `tts_lua_run`, build two seats' worth of objects: tapped cards, a stack of three overlapping cards, face-down cards, a 60-card deck, a counter on a card, and seven cards in a hand. Record each object's position and rotation. Lock them, apply a 60-degree turn plus a shift with `setPosition`/`setRotation`, move the hand with `setHandTransform`, and unlock. Cover hand and face-down cards with `setHiddenFrom` for every other colour during the move.
  Pass: after settling, every object is within 0.1 inch and 1 degree of its expected pose, flips are unchanged, deck count and order are unchanged, and the hand still has seven cards. Repeat five times.
- [ ] **Step 2: Check nothing is revealed.** In a hotseat session, use `tts_player_inspect` and `tts_view_capture` from another seat before, during and after the move. Pass: no hidden card's name or face appears.
- [ ] **Step 3: Playmats.** Put a `tts.image` in a VisualUI document on a flat locked object, lay cards on it and change its `image` with `setProperty`. Pass: cards draw on top, can be picked up, and do not move. If it fails, test `setCustomObject` plus `reload()` on a `Custom_Tile` under locked cards.
- [ ] **Step 4: Ring.** Set `borderWidth` and `borderColor` on a 3140 x 2540 pixel document (0.01 inch per pixel). Pass: clearly visible from the far side of an eight-seat table. If not, use four thin `BlockSquare` bars per seat.
- [ ] **Step 5: Size.** Place markers at the corners of an eight-seat table: 130.4 x 60 inches rect, and 129 inches across round. Pass: objects there stay put and can be picked up from a seated view.
- [ ] **Step 6: Importer.** Spawn the importer, move a seated player's hand zone, and import a short public deck list. Pass: the deck lands in front of the moved hand. Record its offset from the hand, and any network permission prompt the host sees.
- [ ] **Step 7: Grey seats.** Confirm `visibleTo = "Grey"` shows a button only to spectators, and that `player.changeColor` in its callback seats them.
- [ ] **Step 8: Write each result in `docs/superpowers/findings.md`.** **If Step 1 or 2 fails, stop and go back to the owner**: the agreed fallback is locking Round during a game. Any other failure with no working fallback also goes to the owner.

### Task 2: Project setup and layout maths

**Files:** Create `Global/global.lua`, `Global/mtg/layout.lua`, `tests/run.lua`, `tests/layout_test.lua`, `.gitignore` (containing `.superpowers/`).

**Interfaces:**
- Produces:
  - `Layout.rectOrder(slots) -> {colour}`: clockwise, starting with the bottom row's rightmost seat
  - `Layout.rectSlots(order) -> slots`: puts an order onto slots 0 to n-1 so that `rectOrder` gives it back
  - `Layout.compute(state) -> { seats = {[colour]=pose}, life = {[colour]=pose} or nil, table = {sides, x, scaleX, scaleZ}, console = {x, scale}, lifeSize }`
  - `Layout.toLocal(pose, x, z) -> lx, lz`, `Layout.toWorld(pose, lx, lz) -> x, z`
  - `Layout.seatAt(seats, x, z) -> colour or nil`
  - In `tests/run.lua`: `test(name, fn)`, `eq(actual, expected)` (deep), `near(a, b, tolerance)`

- [ ] **Step 1: Set up**, with the owner's OK from the handoff: `git init`, `brew install lua`, commit the existing docs.
- [ ] **Step 2: Write the failing tests**

```lua
local FOUR = {Red=0, Blue=1, White=2, Green=3}
test("rect order is clockwise", function()
  eq(Layout.rectOrder(FOUR), {"White","Red","Blue","Green"}) end)
test("rect slots keep the turn order", function()
  for n = 2, 8 do -- order = the first n of COLORS
    eq(Layout.rectOrder(Layout.rectSlots(order)), order) end end)
test("adding a rect seat moves nobody", function()
  -- compute 4 seats, then 5 (Orange = slot 4): the four shared poses are equal
end)
test("round faces the middle", function()
  -- six seats: order[1] yaw 0, order[2] yaw 60; order[1].x near 0, z near -39.71 (27.71 + 12)
end)
test("round seats never overlap", function()
  -- n = 3..8: no corner or edge midpoint of one 30x24 seat is strictly inside another
end)
test("two players round uses rect", function()
  -- compute gives life == nil and table.sides == 4
end)
test("table size", function()
  -- rect 8: scaleX near 65.2, scaleZ near 30; round 8: sides 8, scaleX near 64.43
end)
test("local and world undo each other", function() --[[ yaw 0, 60, 180, 315 ]] end)
test("seatAt uses the centre point", function()
  -- inside gives the colour; the table's middle and points past the edge give nil
end)
```

- [ ] **Step 3: Run** `lua tests/run.lua`. Expected: FAIL, module `mtg.layout` not found. (`run.lua` adds `Global/?.lua` to `package.path` and exits 1 on any failure.)
- [ ] **Step 4: Implement `layout.lua`.** Values the tests don't fix:
  - Round open radius `r = max(MIN_R, (W + GAP) / (2 * tan(pi / n)))`; seat `i` (from 0) has yaw `360 / n * i` and its centre at distance `r + D / 2`; table scale `r + D + RIM`.
  - Rect seat centres at z = ±(`RECT_HALF_GAP + D / 2`); the top row has yaw 180. The table spans the lowest to highest used column, half-width `columns * 16 + 1.2`. The console sits at that span's centre.
  - Life: `lifeSize = min(6, 2.4 + 0.11 * r)`, at distance `r - 0.78 * lifeSize - 1.2`, same yaw as its seat.
  - Console scale: 1 in rect; `min(2.2, (r - 1.56 * lifeSize - 1.2) / 9)` in round.
- [ ] **Step 5: Run the tests.** Expected: all PASS.
- [ ] **Step 6: Link the folder** with `tts_project_link`, using the address and `keep` choice the owner gave. Save as `mtg-dynamic-table`. `global.lua` requires `mtg.layout` and has an empty `onLoad`. Reload. Expected: ready, with no diagnostics.
- [ ] **Step 7: Commit** `feat: project setup and seat layout`

### Task 3: State and rules

**Files:** Create `Global/mtg/state.lua`, `tests/state_test.lua`.

**Interfaces:**
- Consumes: `Layout.rectOrder`, `Layout.rectSlots`
- Produces (all change `s` in place):
  - `State.new() -> s` with no seats; `State.usesRound(s) -> boolean`
  - `State.addSeat(s, colour or nil) -> colour or nil`; nil when full. With no colour given, uses the first free one in `COLORS`
  - `State.removeSeat(s, colour)`, `State.setShape(s, shape)`
  - `State.nextTurn(s, occupied) -> colour or nil`, where `occupied` is `{[colour]=true}`
  - `State.setLife(s, colour, value)`, `State.addTax(s, colour, i, steps)`, `State.addDamage(s, victim, source, i, delta)`, `State.setPartner(s, colour, boolean)`
  - `State.canEdit(actor, isHost, target) -> boolean`, `State.newGame(s)`
  - `State.save(s) -> table`, `State.load(table or nil) -> s`; load fills in any missing field

- [ ] **Step 1: Write the failing tests**

```lua
-- adding and removing
"rect joiner takes the lowest free slot"      -- remove Blue from four, add: the new seat's slot is 1
"rect removal leaves a gap"                   -- the other three slots are unchanged
"round joiner goes last"                      -- order ends with the new colour
"ninth seat is refused"                       -- addSeat returns nil and nothing changes
"shape switch keeps the turn order"           -- same cyclic order rect to round to rect, for n = 3..8
"removing a seat clears damage from it"       -- dmg[removed] is nil in every other seat
"removing the current player passes the turn" -- turn becomes the next in order
-- turns
"next turn skips empty seats"                 -- order A,B,C,D with B empty: A gives C
"next turn works when the current seat is empty"
"next turn with one person returns them"      -- and nil when nobody is seated
-- numbers
"damage lowers life"        -- 40 life, addDamage(+14): dmg 14, life 26; then -4: dmg 10, life 30
"damage stops at zero"      -- dmg 2, delta -5: dmg 0, life rises by 2 only
"commanders are separate"   -- 14 and 14 stay {14, 14}
"tax moves by 2, never below 0"
"removing a partner hides but keeps its numbers" -- turning it back on restores tax and damage
"only you or the host can edit"
"new game resets numbers, keeps seats, shape and mats" -- life = startLife; names "", tax, dmg, clocks and averages 0; turn nil
"load fills missing fields"  -- load({shape="round"}) equals new() with that shape
```

- [ ] **Step 2: Run** `lua tests/run.lua`. Expected: FAIL, module `mtg.state` not found.
- [ ] **Step 3: Implement `state.lua`.** After any rect change set `order = rectOrder(slots)`. `setShape("rect")` sets `slots = rectSlots(order)`. With two or fewer seats, keep `slots` valid in both shapes.
- [ ] **Step 4: Run the tests.** Expected: all PASS.
- [ ] **Step 5: Commit** `feat: seats, turn order and commander rules`

### Task 4: Clocks

**Files:** Create `Global/mtg/clocks.lua`, `tests/clocks_test.lua`.

**Interfaces:**
- Produces: `Clocks.advance(s, seconds) -> boolean` (true only on the tick the reminder first fires), `Clocks.startTurn(s, colour, record)`, `Clocks.setRunning(s, boolean)`, `Clocks.setAlarm(s, on, min)`, `Clocks.isLate(s) -> boolean`, `Clocks.average(seat) -> seconds or nil`, `Clocks.format(seconds) -> string`

- [ ] **Step 1: Write the failing tests**

```lua
"advance moves both clocks only while running"
"start turn records the old one"     -- 90s turn, startTurn(next, true): old last 90, total 90, turns 1; clocks.turn 0
"start turn without recording"       -- record=false leaves last, total and turns alone (removed seats)
"average counts finished turns only" -- turns of 60 and 120: 90; during a third turn still 90; no turns: nil
"reminder fires once"                -- on, 10 min: false at 599s, true at 600s, false at 601s; isLate stays true
"reminder clears on the next turn"
"reminder off never fires"
"changing minutes mid-turn"          -- at 700s, 10 to 20 min: isLate false; fires again at 1200s
"minutes are kept between 1 and 60"
"format"                             -- 0 "0:00", 65 "1:05", 600 "10:00", 4325 "1:12:05", 59.9 "0:59"
```

- [ ] **Step 2: Run** `lua tests/run.lua`. Expected: FAIL, module `mtg.clocks` not found.
- [ ] **Step 3: Implement `clocks.lua`.**
- [ ] **Step 4: Run the tests.** Expected: all PASS.
- [ ] **Step 5: Commit** `feat: game clock, turn timers and reminder`

### Task 5: Build the table in TTS

**Files:** Create `assets/make_meshes.lua`, `assets/mesh/table3.obj` to `table8.obj`, `Global/mtg/board.lua`, `tests/mesh_test.lua`. Modify `Global/global.lua`.

**Interfaces:**
- Consumes: `Layout.compute`, `State.*`, `SURFACE_Y` from the findings
- Produces:
  - `Board.sync(s)`: creates what is missing, removes what is extra, places everything. Safe to call repeatedly
  - `Board.seatObject(colour)`, `Board.lifeObject(colour)`, `Board.consoleObject()` -> Object or nil
  - `Board.handPose(pose) -> {position, rotation, scale}`
  - Global function `onPanelAction({object, actor, host, id, event, value})`

- [ ] **Step 1: Write the failing mesh test:** for 3 to 8 sides, `make_meshes.lua` gives a prism with that many sides, every side 1 unit from the centre, a flat side facing -z, its top at y = 0, 1 unit thick, with top faces pointing up.
- [ ] **Step 2: Run the test** (expected FAIL), write the generator, run `lua assets/make_meshes.lua`, and run the test again. Expected: PASS.
- [ ] **Step 3: Implement `board.lua`.**
  - The tabletop is one locked, non-interactable `Custom_Model`, scaled in x and z, top at `SURFACE_Y`. Use `Tables.setTable("None")`. Four sides serves rect.
  - While developing, load meshes from this computer's path; keep all addresses in one `ASSETS` table in `board.lua`.
  - Each seat is one locked, non-interactable object just under the surface, carrying the seat panel, tagged `mtg-seat` with its colour in `memo`. Find objects by tag, never by stored GUID.
  - One hand zone per seat, just outside the table edge, 24 inches wide, created if that colour has none.
  - The script on every panel object is only this:

```lua
function act(player, event)
  Global.call("onPanelAction", {object = self, actor = player.color, host = player.host,
    id = event.id, event = event.event, value = event.value})
end
```

- [ ] **Step 4: Check in the game.** For both shapes and 2 to 8 seats: call `Board.sync`, capture a top-down view, and compare positions with `Layout.compute` (within 0.05 inch). Call it twice in a row; the object count must not change.
- [ ] **Step 5: Commit** `feat: tabletop, seats and hands`

### Task 6: Carry live boards

**Files:** Create `Global/mtg/mover.lua`, `tests/mover_test.lua`. Modify `Global/global.lua`.

**Interfaces:**
- Consumes: `Layout.seatAt/toLocal/toWorld/compute`, `Board.sync`, the hiding method from the findings
- Produces:
  - `Mover.plan(objects, oldSeats, newSeats) -> { {index, x, z, dyaw} }`, pure; `objects` is `{ {x, z} }`. Objects outside every seat, or on a seat that did not move, are left out
  - `Mover.resize(change, done)`: queues `change(s)`, which edits the state. `done(ok, message)`
  - `Mover.gameInProgress() -> boolean`: true when any seat or hand holds a card or deck

- [ ] **Step 1: Write the failing tests**

```lua
"a card keeps its place on its seat" -- local position is the same before and after, four to five round seats
"a tapped card stays tapped"         -- dyaw equals the seat's change in yaw
"a card in the middle stays put"     -- not in the plan
"a card over the edge follows its centre"
"rect to five seats moves nothing"   -- empty plan
```

- [ ] **Step 2: Run** (expected FAIL), implement `Mover.plan`, run again. Expected: PASS.
- [ ] **Step 3: Implement `Mover.resize`.** One queue, one move at a time. In order: wait until no player has `getHoldingObjects()` and no container is being searched (track `onObjectSearchStart`/`End`); after 15 seconds, call `done(false, "Waiting for <names> to let go of cards")` with nothing changed. Then apply `change` to a copy of the state, plan, hide, lock, move objects and hands, `Board.sync`, wait for everything to rest, unlock only what was unlocked before, unhide, replace the live state with the copy, and call `done(true)`. If any step errors, put objects back at their recorded poses, unlock, unhide, keep the old state and call `done(false, message)`.
- [ ] **Step 4: Check in the game.** Repeat Task 1 Steps 1 and 2 through `Mover.resize`, for four to five round seats and for rect to round and back, five times each. Same pass marks.
- [ ] **Step 5: Check the queue.** Call `resize` with `addSeat` twice in the same frame. Expected: two new seats with different colours. Hold a card for 20 seconds during a resize. Expected: the message appears and nothing changes.
- [ ] **Step 6: Commit** `feat: move live boards when the table changes`

### Task 7: Seat panel, turns and everyday tools

**Files:** Create `Global/mtg/panels/seat.lua`. Modify `Global/global.lua`, `Global/mtg/board.lua`.

**Interfaces:**
- Consumes: everything above; mat and ring methods from the findings
- Produces: `SeatPanel.document(s, colour) -> document`, `SeatPanel.update(s, colour)` (edits only what changed), `setTurn(colour)` in Global, control IDs of the form `name` or `name:arg:arg`

- [ ] **Step 1: Build the panel,** matching the mockup. Mat area 30 x 16 inches: Cmdr 1 and Cmdr 2 spots on the left with their tax under them, Deck, Grave and Exile on the right. Below it, three rows:
  1. colour and name, turn timer, average
  2. life with − and + and a typed number, Draw, Untap, Playmat, Add partner, End turn
  3. commander damage taken: one chip per other seat, in turn order, sharing the width equally. Each has that seat's colour and `− 14 +`, with a second number when that player has a partner. A number is red at 21 or more
- [ ] **Step 2: Validate** the document for 2 and 8 seats with `tts_ui_authoring_validate`. Expected: no errors or warnings.
- [ ] **Step 3: Route actions** in `onPanelAction`: check `State.canEdit`, call the matching `State` function, then update the panels it affects. A refused action tells only the person who clicked: "Only Red or the host can change that."
- [ ] **Step 4: Commander names.** When a card comes to rest on a command spot, store its name and show it there. Cards leaving the spot keep the name, since a commander that is in play is still that player's commander.
- [ ] **Step 5: Draw and Untap.** Draw deals one card to that colour from the deck or single card on the Deck spot; if it is empty, tell that player "Your deck spot is empty." Untap sets each card on the mat area to the seat's yaw, keeps its flip, and skips the five card spots.
- [ ] **Step 6: Turns.** `setTurn(colour)` is the only way a turn changes: it calls `Clocks.startTurn`, sets `Turns.turn_color`, and moves the ring. Set `Turns.enable = true`, `Turns.type = 2` and `Turns.order` to the occupied seats whenever seats or players change. `onPlayerTurn` calls `setTurn` only if the colour differs. End turn works for the current player or the host and uses `State.nextTurn`. The ring pulses once for about a second, then stays solid.
- [ ] **Step 7: Check in a hotseat game with four players.** Each button as owner, non-owner and host; damage to 21 and back; a partner added and removed; a full round with the ring and the native turn control both used; the current player leaving, then the host ending their turn. Untap with face-down and flipped cards. Capture the ring from the opposite seat.
- [ ] **Step 8: Commit** `feat: seat controls, turn ring and commander tracking`

### Task 8: Console, settings and the reminder

**Files:** Create `Global/mtg/panels/console.lua`. Modify `Global/global.lua`.

**Interfaces:**
- Consumes: `Clocks.*`, `State.*`, `Mover.resize`, `Mover.gameInProgress`, `setTurn`
- Produces: `Console.update(s)`, `Console.tick(s)` (clock text only), `LifePanel.update(s)`

- [ ] **Step 1: Build the console:** game clock, current player with their timer, a Start/Pause/Resume button, a Settings button. Start, with no current turn, calls `setTurn` for the first occupied seat in order. Only the host's clicks do anything.
- [ ] **Step 2: Tick** once a second with `Wait.time(tick, 1, -1)`, advancing by the real time passed (`Time.time`). Each tick edits only the console, the current seat's timer and late state.
- [ ] **Step 3: Reminder.** While `isLate`, "HURRY UP" repeats across the current seat's timer row and the console's turn row, with the time still visible. On the tick `advance` returns true, send that player one `broadcastToColor("HURRY UP! Your turn has passed 10 minutes.", ...)`, using the set number.
- [ ] **Step 4: Settings panel** over the middle of the table, with `visibleTo` set to the host's current colour and updated when the host changes colour. Rows: Shape, Players (− and +), Starting life, Turn reminder, Remind after, Clocks, New game. Changing starting life affects the next new game or new seat, not current totals. A shape change or, in Round, an added seat asks the host to confirm when `gameInProgress()`. New game always asks.
- [ ] **Step 5: Round life totals:** one panel per seat at `Layout.compute(s).life`, number and ring in the seat's colour, display only. Hidden in rect.
- [ ] **Step 6: Check in the game.** Set the reminder to 1 minute and wait: the message arrives once, the timer shows HURRY UP, and End turn clears it. Pause stops both clocks. Over five real minutes the clock drifts less than 2 seconds. From a non-host hotseat player, settings cannot be seen or used.
- [ ] **Step 7: Commit** `feat: console, settings and turn reminder`

### Task 9: Joining, scoreboard and playmats

**Files:** Create `Global/mtg/panels/screen.lua`, `assets/mats/*.png`. Modify `Global/global.lua`.

**Interfaces:**
- Consumes: `State.addSeat`, `Mover.resize`, `SeatPanel.update`
- Produces: `Screen.update(s)`, `Playmats.check(url, callback(ok, message))`, `GALLERY = { {name, url} }` with eight entries

- [ ] **Step 1: Join.** Spectators see **Join table**, or "Table is full" at eight seats. If an existing seat is unoccupied and unused (no cards on it or in its hand, no turns taken), the button seats them there. A seat with someone's board is never given away. Otherwise it queues a resize with `addSeat` and then calls `player.changeColor`. In a Round game in progress, the host gets one confirmation first, and the joiner sees "Waiting for the host." If the host declines, tell the joiner. A returning player can still pick their old colour from TTS's own menu.
- [ ] **Step 2: Scoreboard.** Top-right, below the game's own controls. One row per seat in turn order: colour, Steam name (or colour name if empty), life, and a marker on the current turn. A collapse button uses `setProperty(..., {player_color = colour})` so it affects only that player.
- [ ] **Step 3: Gallery.** Make eight original 1920 x 1024 images (30 x 16 inches) using the mockup's names and colours: Ember, Tide, Dune, Grove, Dusk, Slate, Moss, Frost. No Magic artwork.
- [ ] **Step 4: Playmat picker.** A screen panel shown only to the player who pressed Playmat: eight thumbnails, a link field and Use. `Playmats.check` refuses anything not starting with `http://` or `https://`, requests it from the host, and refuses errors and `text/html` replies. Message: "That link didn't load as an image, so your playmat wasn't changed." Set `seat.mat` only after a pass.
- [ ] **Step 5: Check in the game.** Two joins at once; a join while a disconnected player's board is still on the table (it must be left alone); a join during a Round game with the host accepting, then declining. Scoreboard equals table life after ten changes, and collapses for one hotseat player only. Mats: gallery, good link, dead link, a web page link, the text "hello". Cards on the mat do not move, and the mat follows its seat after a resize.
- [ ] **Step 6: Commit** `feat: join button, scoreboard and playmats`

### Task 10: Leaving, importing and saving

**Files:** Create `assets/importer.json`. Modify `Global/global.lua`, `Global/mtg/board.lua`, `Global/mtg/panels/console.lua`.

**Interfaces:** Consumes everything above. Produces `Board.bagSeat(s, colour)`, `onSave`, the final `onLoad`.

- [ ] **Step 1: Remove a seat.** Players − asks the host which seat, listing empty ones first, then confirms. `Board.bagSeat` puts everything on that seat and in its hand into a bag named "<player name or colour>'s cards", placed just outside the table. It runs inside the same queued move, before the seat goes. A player still sitting there becomes a spectator.
- [ ] **Step 2: Importer.** Spawn `assets/importer.json` beside the console and keep it there when the table changes. Its name and description, which credit rikrassen, stay as they are.
- [ ] **Step 3: Save and load.** `onSave` returns `JSON.encode(State.save(s))`. `onLoad` decodes it, finds objects by tag, calls `Board.sync` and redraws all panels. A first load with no saved state makes two empty seats.
- [ ] **Step 4: Check in the game.** Remove a seat holding a deck, loose cards and a hand: the bag's card count matches, and no card shows on the way. Save, reload and rewind mid-game: compare `State.save` before and after. Import a 100-card Commander deck at a seat in Round, and again after the table has grown.
- [ ] **Step 5: Commit** `feat: seat removal, deck importer and saving`

### Task 11: Full check with a friend

**Files:** Create `README.md` (how to run the tests, link the folder, credits). Update `ASSETS` in `board.lua` and `GALLERY` in `screen.lua`.

- [ ] **Step 1: Run** `lua tests/run.lua` and `tts_scripts_diagnostics`. Expected: all tests pass, no problems.
- [ ] **Step 2: Upload the meshes and gallery images to Steam Cloud, after asking the owner.** Friends cannot load files from the owner's computer. Replace the local paths with the returned addresses.
- [ ] **Step 3: Go through every line of the spec's "Done when"** in hotseat and record pass or fail in `docs/superpowers/findings.md`.
- [ ] **Step 4: Play with at least one friend connected.** From their side: joining, hidden hands during a Round resize, changing a playmat, the ring, the scoreboard, and not seeing settings.
- [ ] **Step 5: Commit** `docs: readme and final checks`. Publishing to the Workshop is separate and needs the owner's OK, plus rikrassen's permission for the importer.
