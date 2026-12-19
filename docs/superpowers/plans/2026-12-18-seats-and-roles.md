# Seats and Roles Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans. Steps use checkbox syntax.

**Goal:** one-click joining, clear roles, and swapping places until the game starts.

**Architecture:** `mtg/roles.lua` holds the rules without TTS calls. `mtg/seating.lua` holds the people: joining, approvals, swaps, and putting back those who change color when they may not. `global.lua` passes it the live state and asks Roles before every panel action.

**Tech Stack:** TTS Lua, VisualUI documents, `lua tests/run.lua`.

**Spec:** `docs/superpowers/specs/2026-12-18-seats-and-roles-design.md`

## Measured in TTS first

- `changeColor("Black")` from a script seats a Game Master (tried with the host only).
- TTS's camera reset beats a `lookAt` in the same frame and one frame later. Two frames later ours stays. We use three.

## Global Constraints

- New files are required with slashes. No `//`, bitwise operators, `goto` or `unpack`; write `local x = nil`.
- Locked means: a turn is set, or the cannons are rolling.
- Swap requests last 30 seconds. One per person.
- Steam IDs used as keys in the save get a letter in front, so JSON can't turn them into numbers.

## Review Focus

- Game saved before this change, with a turn set: nobody seated is put off their seat.
- TTS seats the host at someone else's color when loading: they are moved to their own seat, or watch.
- Hotseat, where everyone shares one Steam ID: nobody is put back.
- The game starts while a swap waits for someone to let go of a card: the swap is dropped.
- The one asked to swap leaves before answering: the question goes away.

### Task 1: Rules (`state.lua`, `roles.lua`; `state_test.lua`, `roles_test.lua`)
- [x] `State.swap(s, a, b) -> boolean`, in both shapes; `s.who`, `s.saw`, cleared by `newGame`, `who` by `removeSeat`
- [x] `Roles.board/cannon(actor, isHost, seat)`, `Roles.table(s, actor)`, `Roles.console(actor, isHost)`, `Roles.locked(s, rolling)`; `State.canEdit` goes

### Task 2: Panels (`panels/seats.lua`, `board.lua`, `panels/settings.lua`, `panels/picker.lua`; `screen_test.lua`)
- [x] Welcome, list, swap question, host question; `Seats.strip` on its own panel object `mtg-strip`

### Task 3: Seating and wiring (`seating.lua`, `global.lua`, `mover.lua`; `global_test.lua`)
- [x] `Seating.init(deps)`, `.actions`, `.context()`, `.changed()`, `.joined(p)`, `.left(p)`, `.loaded(rewound)`, `.mark()`
- [x] Every panel action goes through Roles; camera after three frames; Start waits for moving boards

### Task 4: Check in TTS, then README and findings
- [x] Join, watch, Game Master, a swap with hands and decks in both shapes, saving and loading
