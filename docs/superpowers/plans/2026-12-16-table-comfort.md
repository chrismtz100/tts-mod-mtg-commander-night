# Seats, Camera, Snapping and Settings Windows: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [x]`) syntax for tracking.

**Goal:** Let players choose seats, center on their own board, snap cards into place, and change settings in popup windows, on a table in a fireplace room.

**Architecture:** Unchanged: one Global script owns the state, pure modules hold the rules, panels turn state into VisualUI documents. New pure helpers go in `state.lua` and `layout.lua`; new panel `panels/seats.lua` replaces `panels/join.lua`; new module `view.lua` owns the camera and the background.

**Tech Stack:** TTS Lua (MoonSharp), VisualUI documents, standalone Lua for tests.

**Spec:** [2026-12-16-table-comfort-design.md](../specs/2026-12-16-table-comfort-design.md)

## What the tests in TTS settled

| Question | Answer |
|---|---|
| Space | It always goes to the world center. No script can change that per player. A Game Key bound to Space also fires, and aiming 3 frames later wins. The binding survives reloading |
| `attachCameraToObject` | Never use it: it locks the camera and leaves the player in first person, even after a reload |
| Commanders 0.9 inch apart | Snap exactly and don't merge. Setting the primary to y 1.08 and the partner to y 1.0136 puts the primary on top with no visible jump |
| Load or rewind | `Time.time` runs on across loads, so a save can store it with `os.time()` |
| Fireplace | Loads through `Backgrounds.setCustomURL`. `getBackground()` keeps its old answer; `getCustomURL()` is nil when none is set. The picture is turned so the fire is straight ahead |
| Gear | Buttons take built-in icons: `icon = "cog"`, `iconOnly = true` |

## Global Constraints

- All constraints of the first plan hold: VisualUI only, state in Global, no `//`, bitwise operators, `goto` or `unpack`.
- Loading or rewinding never unseats anyone.
- Saves from before this change load, with defaults for new values.
- Test on `mtg-scratch-test.json` only. Never save over `mtg-game-in-progress-2026-12-16.json`.

## Review Focus

1. Two people press Sit on the same seat: the first gets it, the second is told. (Task 3)
2. The primary is dropped onto a partner already there: still two cards, primary on top. (Task 2)
3. A partner is removed while its card is there: the card stays, and Untap no longer skips its old spot unless it is under the primary's. (Task 2)
4. Someone's seat is removed while they have Board Settings or the seat window open: the window closes or updates without an error. (Tasks 3, 5)
5. The color window is answered after the seat is gone: ignored. (Task 5)

### Task 1: Camera and background

**Files:** Create `Global/mtg/view.lua`, `assets/fireplace.jpg`. Modify `Global/mtg/layout.lua`, `Global/global.lua`. Test `tests/layout_test.lua`, `tests/global_test.lua`.

**Interfaces:** Produces `Layout.view(state, colour) -> {position = {x, y, z}, yaw, pitch = 65, distance = 45}` or nil; `View.center(state, player)`; `View.background()`.

- [x] Tests: the view is centered 1.8 inches behind the seat's middle with the seat's yaw, for rect and round with 2, 6 and 8 seats; the hotkey aims at the presser's seat; nothing happens for a spectator; a seat that moves re-aims its player, others are left alone.
- [x] Implement. The hotkey "Center on my seat" is added in `onLoad` and waits 3 frames. `resize` compares each seated player's pose before and after. `onPlayerChangeColor` aims at the new seat.
- [x] `View.background()` sets the fireplace only when there is no custom URL and the background is `Sky_Sunset`.
- [x] Run `lua tests/run.lua`, commit.

### Task 2: Command zone and snapping

**Files:** Modify `Global/mtg/panels/seat.lua`, `Global/mtg/tools.lua`, `Global/mtg/board.lua`, `Global/global.lua`. Test `tests/panels_test.lua`, `tests/global_test.lua`.

**Interfaces:** Produces `SeatPanel.spotAt(lx, lz, partner) -> name or nil` (nearest center when spots overlap; `cmdr2` only with a partner); `SeatPanel.snapPoints(seat) -> list`; `Tools.stackCommanders(state, colour)`.

- [x] Tests: partner spot is 0.9 inch behind the primary; a point in both goes to the nearer; no `cmdr2` spot or snap point without a partner; tax rows sit above the cards and are narrower than before; `partner` is a small button under the commander's name; `draw`, `untap`, `board` and `endturn` fill the bottom row.
- [x] Implement. Snap points are set on the seat object, face the player (local yaw 180), and are sent only when they change. `tryObjectEnterContainer` refuses to merge two single cards when one lies on a commander spot of a seat with a partner. `stackCommanders` runs when a card comes to rest on either commander spot.
- [x] Run tests, commit.

### Task 3: Choosing a seat

**Files:** Create `Global/mtg/panels/seats.lua`. Delete `Global/mtg/panels/join.lua`. Modify `Global/global.lua`, `Global/mtg/board.lua`, `Global/mtg/state.lua`. Test `tests/screen_test.lua`, `tests/global_test.lua`, `tests/state_test.lua`.

**Interfaces:** Produces `Seats.document(state, ctx)`, with `ctx.choosingSeat = {[colour] = true}` and `ctx.hasCards = {[colour] = true}`; actions `sit.<colour>`, `newseat`, `stay`, `chooseseat`, plus `letin` and `notnow` as before; `State.isRewind(stamp, time, clock) -> boolean`, where `stamp = {time, clock}`.

- [x] Tests: opens for everyone on loading and for a newcomer; taken seats have no Sit; an empty seat with cards says so and can be taken; Stay closes it for that color only; the second of two Sit presses is told "Someone just took that seat."; New seat follows today's Join rules; it doesn't open after a rewind.
- [x] `isRewind`: true when `time >= stamp.time` and the clock moved on by no more than 300 s beyond the time that passed. Older saves have no stamp: false.
- [x] Implement. The object keeps the tag `mtg-join`. A save made while the window is open comes back closed and is opened again by the rules above.
- [x] Run tests, commit.

### Task 4: Table settings window

**Files:** Modify `Global/mtg/panels/settings.lua`. Test `tests/console_test.lua`.

- [x] Test: the placement is `screen-fit`, centered, at 630 x 560.
- [x] Implement by scaling the existing sizes by 0.7. Remove the code that turned the panel to face the host.
- [x] Run tests, commit.

### Task 5: Board Settings

**Files:** Modify `Global/mtg/panels/picker.lua`, `Global/mtg/panels/seat.lua`, `Global/mtg/state.lua`, `Global/global.lua`. Test `tests/screen_test.lua`, `tests/panels_test.lua`, `tests/state_test.lua`, `tests/global_test.lua`.

**Interfaces:** Seat field `ring = ""` (a `#rrggbb` color, or "" for the seat color); `State.setRing(state, colour, hex)`; `SeatPanel.ringColour(state, colour) -> hex`; actions `ring.<number>`, `ringcustom`, `ringreset`, `changeseat`.

- [x] Tests: the ring uses the custom color only on that player's turn; bad values are refused; it survives New game, saving and older saves; picking a mat leaves the window open; the gear opens it; a color chosen after the seat is gone is ignored.
- [x] Implement. Custom uses `player.showColorDialog`.
- [x] Run tests, commit.

### Task 6: Check in TTS and publish

- [x] Push `main` so the fireplace loads. Save & Play on the scratch table.
- [x] Walk the spec's "Done when" list, in both shapes at 2, 6 and 8 seats.
- [x] Open a copy of the game in progress and compare its cards, life, commanders and mats.
- [x] Update README, HANDOFF, findings and `assets/mtg-dynamic-table.json`. Commit and push.
