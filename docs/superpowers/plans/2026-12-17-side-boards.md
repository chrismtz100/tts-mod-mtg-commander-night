# Side boards, dice, counters and turns: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Wider seats with a counters side and a dice side, a line that isn't cut off, warm colours, and the turn, token, damage and name changes the owner listed.

**Architecture:** Seat coordinates stay centred on the mat; the seat is only wider. Solid slabs replace the panels' own backgrounds. New rules (counters, places in line, where things go, how fast a shot leaves) are pure functions in `state.lua`, `layout.lua` and `cannon.lua`; Global connects them to buttons and events.

**Tech Stack:** TTS Lua (MoonSharp), VisualUI, plain Lua 5.4 for the tests, models written by a Lua script.

**Spec:** [the design](../specs/2026-12-17-side-boards-design.md)

## Global Constraints

- VisualUI only. All state lives in Global. Every module also loads outside TTS. No `//`, bitwise operators, `goto` or `unpack`.
- Older saves must load, with every card on the board it was on.
- Control names use letters, digits, `.`, `_` and `-` only.
- Models and pictures are served from `main` on GitHub, so they must be pushed before the table that uses them.
- A player's Steam ID is sent to `steamcommunity.com` only. No name or ID is written to the repository.
- Test command: `lua tests/run.lua`, ending in `0 failed`.

## Review Focus

1. A save from before the change, with cards in hands and on boards: nothing ends up on someone else's board (Task 2).
2. A token is put back into its bag, or two are pulled in one moment: each kind stays in the bag exactly once (Task 5).
3. The player leaves, or the seat is removed, while dice are in the air: no error, and no result for a seat that is gone (Task 4).
4. The Steam page is refused, slow or has no picture: the name row still looks right (Task 6).
5. Empty seats are skipped when counting places in line, and a lone player isn't "2nd" (Task 6).

---

### Task 1: Models and solid layers

**Files:** Create `assets/make_things.lua`, `assets/make_palette.py`, `assets/mesh/{bed3..8,slab,marker,cannon,chest}.obj`, `assets/mesh/palette.png`; modify `Global/mtg/board.lua`, `panels/seat.lua`; tests in `tests/mesh_test.lua`, `tests/panels_test.lua`.

**Produces:** `Board.SURFACE_Y` stays 1 (what cards rest on). Felt is drawn at 0.95, ring 0.96, base 0.97, mat 0.98, panels 1.01. `Board.syncMat(colour, url)`, `Board.setRing(colour, hex | nil)`.

- [x] Tests: committed models match the generator; a seat's panel has no background, no `mat` and no `strip`; the ring is on only for the seat whose turn it is.
- [x] Build; a tabletop from an older save is replaced, because its surface is in the wrong place. Push the models.

### Task 2: Wider seats

**Files:** Modify `layout.lua`, `mover.lua`, `tools.lua`, `importer.lua`, `state.lua`, `global.lua`; tests in `layout_test.lua`, `mover_test.lua`, `global_test.lua`.

**Produces:** `Layout.W = 30` (mat), `Layout.HALF = 21.5` (half the seat), `Layout.SIDE_X = 18.5` (centre of a side board), `Layout.compute(state) -> {…, chest = {x, z}}`, `Layout.before(state) -> seats` (the old places), `Layout.target(state, colour) -> x, z`, `Mover.carry(oldSeats)`, `state.board = 2`.

- [x] Tests: seats don't overlap at any size; a side board counts as the seat's; chest, landing places and bags are clear of boards, the console and life totals; an old save's card keeps its place on its own board; a save made after the change is not moved again.

### Task 3: Counters

**Files:** Create `panels/left.lua`, `panels/counters.lua`, `marker.lua`; modify `state.lua`, `global.lua`, `panels/scores.lua`; test in `tests/counters_test.lua`.

**Produces:** `seat.counters = {{name, n}, …}` with Poison first; `State.addCounter(s, colour, name) -> bool`, `State.count(s, colour, i, by)`, `State.dropCounter(s, colour, i)`, `State.poison(seat)`; `Marker.data(name, tint, at)`.

- [x] Tests: never below 0; Poison can't be removed; the same name isn't added twice; seven at most; names are trimmed and cut at 24 characters; older saves get Poison; a new game leaves Poison at 0.

### Task 4: Cannon, dice and chest

**Files:** Create `dice.lua`, `cannon.lua`, `panels/right.lua`, `panels/chest.lua`; modify `board.lua`, `global.lua`; test in `tests/dice_test.lua`.

**Produces:** `Dice.KINDS`, `Dice.data(kind, at, extra)`, `Dice.read(object)`; `Cannon.speed(distance)`, `Cannon.pose(pose, x, z)`, `Cannon.fire(job)`, `Cannon.shoot(object, …)`, `Cannon.clear(s, colour)`.

- [x] Tests: the computed shot lands on the target at 15, 25 and 40 inches; the cannon faces it from every seat; results add up; a coin gives heads or tails; only dice in the middle are cleared.

### Task 5: Token bag

**Files:** Create `refill.lua`; modify `cards.lua`, `room.lua`, `importer.lua`, `global.lua`; tests in `tests/import_test.lua`, `tests/global_test.lua`.

**Produces:** objects tagged `refill` keep one of each thing inside, told apart by `Memo`. `Cards.bag(cards, back, at, name)`, `Refill.left(container, object)`, `Room.TOKENS` (the marked place).

- [x] Tests: one of each in the bag; a copy goes back when one leaves; none when the kind is still inside; a taken place moves the bag to a clear one.

### Task 6: Turns, names, pictures, command zone, colours

**Files:** Create `avatars.lua`; modify `state.lua`, `view.lua`, `panels/{seat,console,settings,life,scores,picker,import,seats}.lua`, `global.lua`; tests in the matching files.

**Produces:** `State.place(s, colour, occupied) -> number | nil`, `SeatPanel.turnLabel(place)`, `Avatars.want(player)`, `Avatars.url(steam)`, `Avatars.read(xml)`, `View.light()`, `Kit.COLOURS`.

- [x] Tests: places in line with empty seats; the list of seats under **Set turn**; names on damage; the command zone in the corner, with no name under it and nothing overlapping; a picture address is taken only if it is on Steam's picture servers; light chosen by the host is kept.

### Task 7: In the game

- [x] Every "Done when" in the design, on Rectangle and Round, with screenshots.
- [x] The owner's three decks, spaced out.
- [x] A save from before the change.
- [x] Update README, HANDOFF, findings and the shipped save. Search the save for player names first. Push.
