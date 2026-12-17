# Card importer Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Paste an Archidekt link and get the deck, its commanders and its tokens on your own board.

**Architecture:** Pure modules read Archidekt's and Scryfall's data, build TTS spawn data and find free room on a mat. One flow module makes the web requests and lands the cards when the table isn't moving. A popup panel, drawn by Global like Board Settings, starts it.

**Tech Stack:** TTS Lua (MoonSharp), VisualUI, plain Lua 5.4 for the tests.

**Spec:** [the design](../specs/2026-12-17-card-importer-design.md)

## Global Constraints

- VisualUI only. All state lives in Global. Every module also loads outside TTS. No `//`, bitwise operators, `goto` or `unpack`.
- Older saves must load. Nothing on a board may be moved, removed or merged with.
- None of rikrassen's code or pictures. No real Magic card back.
- Requests carry `User-Agent: MTG-dynamic-table/1.0` and nothing about the player.
- Built on the branch `card-importer`. Not pushed or merged before the in-game tests.
- Test command: `lua tests/run.lua`, ending in `0 failed`.

## Review Focus

1. The commander has been cast, so its spot is empty: a second import must not take over its name (Task 4).
2. A tapped card or a die beside the deck spot: nothing lands on it (Task 3).
3. The host never answers the website question: the button must come back on (Task 4).
4. The table is resized during a download: the deck lands at the seat's new place (Task 4).
5. A seat is removed and made again during a download: nothing lands on the new one (Task 5).

---

### Task 1: Reading decks and tokens

**Files:** Create `Global/mtg/archidekt.lua`, `Global/mtg/tokens.lua`, `tests/import_test.lua`; modify `tests/run.lua`.

**Produces:** a card is `{id, name, type, front, back, backName}`; `back` only for two-sided cards.
- `Archidekt.deckId(link) -> string | nil`, `Archidekt.url(id)`, `Archidekt.picture(id, side)`
- `Archidekt.read(data) -> {name, commanders, cards, skipped, odd}`; `odd` is `"none"` or `"many"` when the commanders couldn't be told
- `Tokens.batches(ids) -> lists of at most 75`, `Tokens.body(ids)`, `Tokens.made(replies) -> ids`, `Tokens.unique(replies) -> cards`

- [x] Failing tests: links with and without `https://`, `www.`, a name or a query; other sites and folders give nil; quantities; a premier category with any name; excluded categories; null categories; deleted cards; custom cards named in `skipped`; a Background goes second; none or three premier cards; pictures for transform and split; three Treasure printings give one; emblems count, the card itself doesn't.
- [x] Implement, run, commit.
- [x] Check against two real decks fetched outside TTS: 100 cards each, one and two commanders.

### Task 2: Spawn data

**Files:** Create `Global/mtg/cards.lua`, `assets/cardback.jpg`; test in `tests/import_test.lua`.

**Produces:** `Cards.BACK`, `Cards.shuffle(list)`, `Cards.pile(cards, back, at)` with `at = {x, y, z, yaw, down}`. Returns a `Card` for one card and a `Deck` for more.

- [x] Failing tests: deck ids and pictures match card by card; face down is `rotZ = 180`; a two-sided card has state 2 with the other face and the same back; no id is used twice in a pile; a shuffle keeps every card.
- [x] Implement, draw the card back, run, commit.

### Task 3: Finding room

**Files:** Create `Global/mtg/room.lua`; test in `tests/import_test.lua`.

**Produces:** `Room.plan(things, want) -> {deck, commanders, tokens} | nil`. A thing is `{lx, lz, hx, hz}` (centre and half size in seat inches). `want = {deck, commanders = 0..2, zone = may the command zone be used, tokens}`. Places are `{lx, lz}`.

- [x] Failing tests: an empty board uses the marked spots, with tokens below the Import button; a taken deck spot moves the deck to clear mat; a taken command spot sends commanders beside the deck; nothing planned touches a thing or another planned pile; a full mat gives nil.
- [x] Implement, run, commit.

### Task 4: The import itself

**Files:** Create `Global/mtg/importer.lua`; modify `Global/mtg/mover.lua`, `Global/mtg/state.lua`; tests in `tests/importer_test.lua` and `tests/state_test.lua`.

**Produces:**
- `Mover.whenIdle(fn)`: now, or right after the move that is running. Mover also waits for objects that are still spawning.
- `seat.back` (`""` means the default), kept by `State.newGame`
- `Importer.init(getState)`, `Importer.run(job)` with `job = {seat, link, tokens, allowed(), say(text), done(ok, message)}`, `Importer.status(seat) -> text | nil`, `Importer.cancel(seat)`

- [x] Failing tests with a fake `WebRequest`: the happy path, each message in the design's table, Scryfall refused, no answer for 60 seconds, a late answer ignored, a move during the download, a cast commander, cancel.
- [x] Implement, run, commit.

### Task 5: The button and the popup

**Files:** Create `Global/mtg/panels/import.lua`; modify `Global/mtg/panels/seat.lua`, `Global/mtg/board.lua`, `Global/global.lua`, `tests/global_test.lua`, `tests/screen_test.lua`, `tests/layout_test.lua`.

- [x] Failing tests: only the presser sees the popup; margins; pressing Import twice brings one deck; a bad back link changes nothing; the back is saved; the popup closes on landing; a guest can't import to another board; it doesn't come back open from a save; removing the seat cancels.
- [x] Implement. Remove `Board.placeImporter`. Run, commit.

### Task 6: In the game, when the owner says TTS is free

- [ ] Check that a link typed into the box counts when Import is pressed without Enter first.
- [ ] Until `assets/cardback.jpg` is on GitHub, point `MTG.Cards.BACK` at the local file from the console.
- [ ] The design's "Test these first", then "Done when", on a scratch table.
- [ ] Update README, HANDOFF, findings and the shipped save. Remove the old importer from the owner's clean save, after keeping a copy.
- [ ] Merge to `main` and push. Check that the default card back loads from GitHub.
