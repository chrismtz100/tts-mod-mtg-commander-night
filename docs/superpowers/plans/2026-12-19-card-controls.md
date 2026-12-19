# Card Controls Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Every card the table brings in shows its power and toughness or loyalty, has buttons for +1/+1 and its tokens, and a window for everything else.

**Architecture:** Cards carry a small relay script and their data in their saved state; every rule lives in Global's modules. Two modules without TTS calls read card data (`facts`) and change what was added to a card (`extras`). `cardplay` ties them to TTS objects; two panel modules only draw.

**Tech Stack:** Tabletop Simulator 2.0 Lua and VisualUI; plain Lua for tests.

**Spec:** `docs/superpowers/specs/2026-12-19-card-controls-design.md`

## Global Constraints

- Nothing shows on a card that is face down, in a hand, or in a deck or bag.
- Nothing about printings is asked for before **View Printings** is pressed. Nine a page, newest first, paper only.
- The counters on the community board (`marker.lua`, `stock.lua`) don't change.
- May press: `Roles.board(actor, host, seat)` for the seat whose board the card lies on; off the boards, `Roles.shared(s, actor)`.
- Websites: only `archidekt.com` and `api.scryfall.com`, with the importer's `HEADERS`, `PATIENCE` and `PAUSE`. Pictures come from `Archidekt.picture`, never from Scryfall.
- Words on screen are exactly the spec's: "Tokens", "More", "Until removed", "This turn only", "View Printings", "Newer", "Older", "Other counter", "Damage this turn", "Boost all my creatures", "Oracle text", "Rulings", "Flip", "Copy", "Note".
- TTS Lua has no `//`, bitwise operators, `goto` or `unpack`. Write `local x = nil`, never a bare `local x`.
- Require new files with slashes: `require("mtg/facts")`. Tags on our own objects start with `mtg-`; cards get none, because TTS keeps untagged cards out of tagged decks.
- Panel control names: letters, digits, dots, underscores and hyphens only.
- `lua tests/run.lua` passes at the end of every task (355 do today).
- Work on a branch. Commit per task. Push, and update the Workshop, only with the owner's yes.

## Review Focus

1. Scryfall answers after the window was closed or moved to another card: the answer is dropped. (Task 7)
2. The card goes into a hand or deck, or is removed, while someone has its window open: the window closes, without an error. (Task 6)
3. A card from an older save, or from another mod, has no data: pointing at it does nothing. (Task 4)
4. The Monarch is in someone's hand, or its pile was never loaded: the player gets a message, and no second one is made. (Task 5)
5. The turn passes while a boosted card is being carried: its boost ends too. (Task 8)

## Files

| File | Job |
|---|---|
| `Global/mtg/facts.lua` (new) | Card data from Archidekt and Scryfall, as facts. No TTS calls |
| `Global/mtg/extras.lua` (new) | What players added to a card, and the numbers that gives. No TTS calls |
| `Global/mtg/cardplay.lua` (new) | Cards on the table: state, pointing, presses, tokens, turn end |
| `Global/mtg/panels/card.lua` (new) | Draws the panel on a card |
| `Global/mtg/panels/cardwindow.lua` (new) | Draws the window and its pages |
| `Global/mtg/archidekt.lua`, `tokens.lua`, `piles.lua` | Attach facts to the cards they read |
| `Global/mtg/cards.lua` | Gives each card its script and saved state |
| `Global/mtg/importer.lua` | Notes related cards; lookups for tokens, printings and rulings |
| `Global/mtg/board.lua`, `Global/global.lua` | The window's panel object; events passed on to `cardplay` |
| `tests/card_test.lua` (new) | Tests of the new modules; add to the list in `tests/run.lua` before `panels_test` |

---

### Task 1: Read the facts

**Files:** Create `Global/mtg/facts.lua`, `tests/card_test.lua`. Modify `archidekt.lua` (`readCard`), `tokens.lua` (`Tokens.unique`), `tests/run.lua`.

**Interfaces — produces:**
- Facts: `{id, oracle, name, kind, power, toughness, loyalty, defense, text, parts}`. `id` is the printing, `oracle` Scryfall's oracle id. Numbers stay strings ("3", "*", "1+*"); what a card doesn't have is nil, never "". `kind` is "creature", "walker", "battle" or "other", from the type line. `parts` is nil until known, `{}` if there are none.
- `Facts.archidekt(entry.card, side) -> facts`, side 1 or 2; `Facts.scryfall(card, side) -> facts`. For two-sided layouts numbers, text and type come from the face.
- `Facts.parts(card) -> {{id, name, one}}` from Scryfall's `all_parts`. `one` is true for The Monarch, Undercity // The Initiative and Day // Night.
- `Facts.costs(text) -> {"+1", "−3", "−X"}`: one per line that starts with a loyalty cost and a colon; "0" too.
- The importer's card gains `facts`, and `backFacts` if two-sided.

- [ ] **Step 1: Write the failing tests** in `tests/card_test.lua`

```lua
test("a creature's numbers come from Archidekt, and empty ones are left out", function()
  local f = Facts.archidekt({uid = "u", oracleCard = {uid = "o", name = "Psychosis Crawler", layout = "normal", power = "*", toughness = "*",
    loyalty = nil, text = "Text", types = {"Artifact", "Creature"}, superTypes = {}, subTypes = {"Horror"}, faces = {}}}, 1)
  eq({f.id, f.oracle, f.kind, f.power, f.toughness, f.loyalty}, {"u", "o", "creature", "*", "*", nil})
end)
test("each side of a two-sided card has its own numbers", function() -- top level is "" for these
  eq({Facts.archidekt(KUJA, 1).power, Facts.archidekt(KUJA, 2).power}, {"3", "4"})
  eq(Facts.archidekt(WESTVALE, 1).power, nil); eq(Facts.archidekt(WESTVALE, 1).kind, "other"); eq(Facts.archidekt(WESTVALE, 2).kind, "creature")
end)
test("a planeswalker's costs are read from its text", function()
  eq(Facts.costs("+1: Create three tokens.\n−3: Destroy.\n−7: You get an emblem."), {"+1", "−3", "−7"})
  eq(Facts.costs("[+2]: A.\n0: B.\n−X: C.\nWhenever +1: no"), {"+2", "0", "−X"}) -- with and without brackets, hyphen or minus sign
  eq(Facts.costs("{T}: Add {C}."), {})
end)
test("tokens, emblems and statuses are parts; the card itself, meld halves and other cards aren't", function()
  eq(Facts.parts(BLADEHOLD), {{id = "s", name = "Soldier"}})
  eq(Facts.parts(JAILER), {{id = "m", name = "The Monarch", one = true}})
  eq(Facts.parts({all_parts = {{component = "combo_piece", name = "Night's Whisper", type_line = "Sorcery", id = "x"}}}), {})
end)
```

  `KUJA`, `WESTVALE`, `BLADEHOLD` and `JAILER` are fixtures at the top of the file. `JAILER`'s part is `{component = "combo_piece", name = "The Monarch", type_line = "Card", id = "m"}`. Parts to keep: component "token", or a type line that starts with "Emblem", "Dungeon" or "Card".

- [ ] **Step 2:** Run `lua tests/run.lua`. Expected: FAIL loading card_test.
- [ ] **Step 3:** Implement `facts.lua`; set `facts` and `backFacts` in `readCard` and `Tokens.unique`.
- [ ] **Step 4:** Add to `import_test.lua`: a two-sided Archidekt entry gives a card whose `facts.name` and `backFacts.name` are its two sides; `Tokens.unique` gives facts with `parts`.
- [ ] **Step 5:** Run tests; all pass. Commit `feat: keep power, toughness, loyalty and text of imported cards`.

### Task 2: What was added to a card

**Files:** Create `Global/mtg/extras.lua`. Test: `tests/card_test.lua`.

**Interfaces — produces:**
- Extras: `{p, t, tp, tt, loyalty, damage, words = {}, counters = {{name, n}}, note, setP, setT}`. `tp` and `tt` end with the turn.
- `Extras.new(facts) -> extras` (loyalty or defense from the facts if it is a number)
- `Extras.boost(x, dp, dt, turnOnly)`, `Extras.loyalty(x, d)` (never under 0), `Extras.word(x, name)` (adds or removes), `Extras.counter(x, name, d)` (made at 1, gone at 0, names cut to 24, at most 8 kinds), `Extras.damage(x, d)` (never under 0), `Extras.note(x, text)` (60), `Extras.set(x, "p" or "t", n)` (the number in place of the printed one, for `*`)
- `Extras.endTurn(x) -> bool` whether anything changed: clears tp, tt, damage.
- `Extras.can(x, cost) -> bool`; false for "−X" and when the loyalty is too low.
- `Extras.view(facts, x) -> {corner, tone, pill, turn, damage, dead}`: tone "up", "down" or "plain"; pill nil if nothing was added; turn true if part of it ends with the turn; corner nil for kind "other".

- [ ] **Step 1: Write the failing tests**

```lua
test("boosts add up, and those for the turn end with it", function()
  local x = Extras.new(HERO) -- 3/4
  Extras.boost(x, 1, 1); Extras.boost(x, 2, 0, true)
  eq(Extras.view(HERO, x), {corner = "6 / 5", tone = "up", pill = "+3 / +1", turn = true, dead = false})
  eq(Extras.endTurn(x), true); eq(Extras.view(HERO, x).corner, "4 / 5"); eq(Extras.endTurn(x), false)
end)
test("a power of * stays * until someone gives it a number", function()
  local x = Extras.new(ADELINE) -- */4
  eq(Extras.view(ADELINE, x).corner, "* / 4")
  Extras.boost(x, 1, 1); eq(Extras.view(ADELINE, x).corner, "*+1 / 5")
  Extras.set(x, "p", 6); eq(Extras.view(ADELINE, x).corner, "7 / 5")
end)
test("a cost can be paid only with enough loyalty", function()
  local x = Extras.new(ELSPETH) -- 4
  eq({Extras.can(x, "+1"), Extras.can(x, "−3"), Extras.can(x, "−7"), Extras.can(x, "−X")}, {true, true, false, false})
end)
test("damage up to the toughness marks the card and nothing else", function()
  local x = Extras.new(HERO); Extras.damage(x, 4)
  eq({Extras.view(HERO, x).dead, Extras.view(HERO, x).corner}, {true, "3 / 4"})
end)
test("a counter goes away at 0", function()
  local x = Extras.new(HERO); Extras.counter(x, "Burden", 1); Extras.counter(x, "Burden", 1); eq(x.counters, {{name = "Burden", n = 2}})
  Extras.counter(x, "Burden", -2); eq(x.counters, {})
end)
```

  Also: mixed signs give tone "up" if the sum of both changes is over 0, "down" if under, "plain" if 0.

- [ ] **Step 2:** Run; fails. **Step 3:** Implement. **Step 4:** Run; passes. **Step 5:** Commit `feat: rules for what is added to a card`.

### Task 3: Cards carry their data

Starts with the three things the spec left open, tried in TTS on a clean table and removed afterwards.

**Files:** Modify `cards.lua`, `docs/superpowers/findings.md`, `tests/import_test.lua`.

**Interfaces — produces:**
- The saved state of a card: JSON of `{facts, x}`; `x` is nil until something is added.
- `Cards.SCRIPT`, the relay: `onLoad(saved)` keeps the text and calls Global's `onCardReady({card = self})` a frame later; `act(player, event)` calls Global's `onCardAction` with the same fields as `FORWARDER` in `board.lua`; `keep({saved})` stores new text, also as `script_state`; `held()` returns it; `onSave` returns it.
- `Cards.pile` gives `LuaScript` and `LuaScriptState` to each card that has `facts`, and state 2 its own from `backFacts`.

- [ ] **Step 1: In TTS**, answer and write in findings under "Card controls": does `setCustomObject` plus `reload` keep `script_state`, position, rotation and lock; does `States["2"]` keep its own `LuaScriptState` when flipped, and which events fire; how does a panel at 0.3 look while its card is carried, and above a stacked card.
- [ ] **Step 2: Write the failing test**

```lua
test("a card carries its facts, and its other side its own", function()
  local o = Cards.pile({{id = "a", name = "Kuja", front = "f", back = "b", backName = "Trance Kuja", facts = {name = "Kuja"}, backFacts = {name = "Trance Kuja"}}}, "", AT)
  eq(decode(o.LuaScriptState).facts.name, "Kuja"); eq(decode(o.States["2"].LuaScriptState).facts.name, "Trance Kuja")
  eq(Cards.pile({{name = "Old", front = "f"}}, "", AT).LuaScript, nil)
end)
```

  `JSON` is TTS's; `card_test.lua` and `import_test.lua` use the stand-in from `global_test.lua`. Move it to `tests/json.lua` and share it.

- [ ] **Step 3:** Implement. If step 1 shows that state 2 loses its state, `cardplay` (Task 4) hands it over on `onObjectStateChange` instead; write which in findings.
- [ ] **Step 4:** Tests pass. A 100-card import in TTS still lands in one go. **Step 5:** Commit `feat: cards carry their own data`.

### Task 4: The numbers and buttons on the card

**Files:** Create `panels/card.lua`, `cardplay.lua`. Modify `global.lua`. Test: `card_test.lua`, `global_test.lua`.

**Interfaces — produces:**
- `CardPanel.document(facts, x, viewers) -> doc, placement`. `viewers`: the colours who see the buttons. Placement: `space = "object"`, `rotation = {90, 180, 0}`, `position = {0, 0.3, 0}`, `units_per_pixel = 0.01`. The buttons are right of the card and shown with `Kit.only`.
- Control names: `corner`, `pill`, `word.<i>`, `counter.<i>`, `damage`, `note`, `boost.up`, `boost.down`, `cost.<i>`, `tokens`, `more`, `part.<i>`.
- `Cardplay.init(get)`, `.ready(card)`, `.hover(colour, object)`, `.action(a)`, `.refresh(card)`, `.read(card) -> facts, x`, `.write(card, x)`, `.seatOf(card) -> colour or nil`, `.may(actor, host, card) -> bool`.
- Global's `onCardReady(t)`, `onCardAction(a)` and `onObjectHover(colour, object)` only pass on.

Rules for the builder: draw with `Kit.show`, keyed by the card's GUID. Remove the document when the card is face down, in a hand zone or held in a container; look again in `onObjectDrop`, `onObjectPickUp`, `onObjectSpawn`, `onObjectStateChange`, and when a card is flipped (`onObjectRotate`) or enters or leaves a zone. Keep buttons open while the hover is on the card or the pointer is in the panel; close 0.35 s after both end. The root has `pointer-enter` and `pointer-exit`.

Clearing: entering a deck, bag or hand, or coming to rest on the grave, exile or deck spot (`SeatPanel.spotAt`), sets `x` to nil. Facts stay.

- [ ] **Step 1: Write the failing tests.** In `card_test.lua`: Hero gives `corner` "3 / 4" and no `pill`; Elspeth gives `cost.1` to `cost.3`, with `cost.3` not enabled; a card of kind "other" without parts has only `more`; one part that is `one` labels the button "The Monarch"; `viewers = {}` hides every button and leaves `corner`. In `global_test.lua`, with a card on Red's mat:

```lua
-- test names, and what each asserts
"plus one on your own card changes its number"              -- corner "4 / 5", pill "+1 / +1", saved in script_state
"someone else can't press a card's buttons, but the host can"
"a face-down card and a card in a hand show nothing"        -- doc is nil
"turning a card face up shows its numbers again"
"buttons stay while the pointer goes from the card to a button, and close after it leaves"  -- w.pass(0.3) open, w.pass(0.4) closed
"a card that goes to a deck, a hand or the graveyard loses what was added"
"a card without data is left alone"                         -- Review Focus 3
"flipping a two-sided card keeps its counters and shows the other side's numbers"
```

  Extend the stand-in with `is_face_down`, `script_state`, `setState` and hands that hold cards.
- [ ] **Step 2:** Run; fails. **Step 3:** Implement. **Step 4:** Passes.
- [ ] **Step 5:** In TTS: import `https://archidekt.com/decks/14178733/ff_joker_deck`; look at a creature upright, tapped, carried, stacked, face down and in hand. **Step 6:** Commit `feat: numbers and buttons on cards`.

### Task 5: The Tokens button

**Files:** Modify `importer.lua`, `cardplay.lua`, `piles.lua`. Test: `global_test.lua`, `import_test.lua`.

**Interfaces — produces:**
- `findTokens` also sets `facts.parts` on every card it looked up.
- `Importer.parts(ids, reply)` -> replies with parts for each id; `Importer.token(id, reply)` -> one card with facts. Both keep answers for the session.
- `Importer.place(job)` takes `job.count` (default 1) and lays copies next to each other; they don't merge into a deck. `job.card.id` may already be known, so nothing is asked twice.
- `Piles.one(name) -> object or nil, where`: the only Monarch, Initiative or Day/Night, found by the name in `state.piles.status` and its memo. The id differs from the card's part, because that is another printing. `where` is "pile", "table" or "hand".

- [ ] **Step 1: Write the failing tests** in `global_test.lua`

```lua
"one kind of token: a click puts it on your mat, with its own numbers"
"several kinds: a click lists them, and clicking one puts it down"
"a token from a card on Blue's board lands on Blue's mat, also when the host presses"
"the Monarch comes from its pile, and from another mat, and there is never a second"
"the Monarch in a hand stays there, and the player is told"         -- Review Focus 4: "Someone has The Monarch in their hand."
"without the pile the player is told, and nothing is made"          -- "The Game status pile isn't on the table yet."
"a deck imported without tokens looks up a card's parts once, when it is first pointed at"
"no room: the importer's own message"
```

- [ ] **Step 2:** Run; fails. **Step 3:** Implement; a card from a pile keeps its memo, so it still goes back. **Step 4:** Passes.
- [ ] **Step 5:** In TTS: The Monarch from its pile and from the other mat; a token creature shows 1 / 1 and takes +1/+1. **Step 6:** Commit `feat: a card brings out its own tokens and markers`.

### Task 6: The window

**Files:** Create `panels/cardwindow.lua`. Modify `board.lua` (panel object `cardwindow`), `cardplay.lua`, `global.lua` (tag `mtg-cardwindow`, `dropLeavers`, `onPlayerDisconnect`). Test: `card_test.lua`, `global_test.lua`.

**Interfaces — produces:**
- `windows[colour] = {guid, page, turnOnly, name, amount}`; `page` is nil for the first page.
- `CardWindow.document(view) -> doc`, anchor `"top-right"`, under the scoreboard, one panel object with a part per viewer as in `panels/import.lua`.
- `CardWindow.PAGES[name](doc, view) -> height`; Tasks 7 and 8 add to it.
- Controls: `win.close`, `win.back`, `win.p.up/.down`, `win.t.up/.down`, `win.both.up/.down`, `win.setp.<colour>`, `win.sett.<colour>`, `win.turn`, `win.loyal.up/.down`, `win.cost.<i>`, `win.part.<i>.<n>`, `win.word.<i>`, `win.page.<name>`.

- [ ] **Step 1: Write the failing tests.** Document: first page has sections in the spec's order; fifteen keywords, from `Marker.KEYWORDS`; a part that is `one` has only ×1; no picture of a printing anywhere on it; "Flip" only for two-sided cards. Global:

```lua
"More opens the window for who pressed it only"
"More on another card moves the window to that card"
"the window closes when its card goes into a deck or hand, or is removed"   -- Review Focus 2
"the switch makes the next boosts end with the turn"
"typing a number gives a * creature its power"
"someone who may no longer press the card can't change it from an open window"
```

- [ ] **Step 2:** Run; fails. **Step 3:** Implement; after a box is used, renew it as `ImportPanel.renew` does. **Step 4:** Passes. **Step 5:** Look at it in TTS at 1920 x 1200 with the scoreboard open. **Step 6:** Commit `feat: a window for each card`.

### Task 7: View Printings

**Files:** Modify `importer.lua`, `panels/cardwindow.lua`, `cardplay.lua`. Test: `card_test.lua`, `global_test.lua`.

**Interfaces — produces:**
- `Importer.printings(oracle, batch, wanted, reply)` -> `reply({total, cards}, message)`; 175 a batch, from `https://api.scryfall.com/cards/search?unique=prints&order=released&dir=desc&page=<batch>&q=` plus `Finder.encode("oracleid:<oracle> game:paper")`. Tokens add `include:extras`. Kept for the session, per oracle id.
- `CardWindow.pageOf(total) -> pages`, 9 a page; `CardWindow.batchOf(page) -> {batches}`: page 20 needs items 172 to 180, so batches 1 and 2.
- `Cardplay.reprint(card, printing)`: new picture and `facts.id`, for both sides of a two-sided card; keeps `x`, place, turn and lock. Uses what Task 3 found.

- [ ] **Step 1: Write the failing tests**

```lua
test("printings come nine to a page, from batches of 175", function()
  eq({CardWindow.pageOf(138), CardWindow.pageOf(809), CardWindow.pageOf(9), CardWindow.pageOf(1)}, {16, 90, 1, 1})
  eq(CardWindow.batchOf(1), {1}); eq(CardWindow.batchOf(20), {1, 2}); eq(CardWindow.batchOf(21), {2})
end)
-- in global_test.lua
"opening the window asks Scryfall for nothing; View Printings asks once"
"Older and Newer turn pages, and the next batch is asked for only when a page needs it"
"an answer for a window that was closed or shows another card is dropped"   -- Review Focus 1
"picking a printing keeps the counters, and the gold border moves"
"Scryfall refused: the importer's message, and pressing again retries"
```

- [ ] **Step 2:** Run; fails. **Step 3:** Implement. Under each picture: set and year, such as "Dominaria 2018", cut with an ellipsis. **Step 4:** Passes.
- [ ] **Step 5:** In TTS: Sol Ring shows "Page 1 of" its total; change a tapped card with counters; change Kuja and flip it. **Step 6:** Commit `feat: choose a card's printing`.

### Task 8: The extras

**Files:** Modify `panels/cardwindow.lua`, `cardplay.lua`, `importer.lua`, `global.lua` (`setTurn`). Test: `global_test.lua`.

**Interfaces — produces:** pages `counter`, `damage`, `all`, `oracle`, `rulings`, `note`; actions `win.flip`, `win.copy`; `Cardplay.endTurn()`, called by `setTurn` when the turn goes to someone; `Importer.rulings(id, wanted, reply)` from `https://api.scryfall.com/cards/<id>/rulings`.

Kinds under **Other counter**: "Burden", then the names in `Marker.KINDS` without "+1/+1", "−1/−1", "X/X" and "Loyalty", then a box.

- [ ] **Step 1: Write the failing tests**

```lua
"a boost for the turn ends when the turn passes, on every board, also on a card being carried"   -- Review Focus 5
"boost all reaches every face-up creature on that board, tokens too, and not the commander places, a land or another board"
"damage ends with the turn"
"left-click adds to a counter on the card, right-click takes away"
"a copy has the same printing and side, and no counters"
"Flip shows the other side and keeps the window open on it"
"a note shows on the card, cut at 60 letters"
"no rulings: the page says there are none"
```

- [ ] **Step 2:** Run; fails. **Step 3:** Implement. **Step 4:** Passes. **Step 5:** Commit `feat: counters, damage, copies, rulings and notes on cards`.

### Task 9: Try it all in TTS, and write it down

**Files:** Modify `README.md` (feature list, a "Card controls" section, the file table), `docs/superpowers/findings.md`, `assets/mtg-commander-night.json` only if the save must change.

- [ ] **Step 1:** Import `https://archidekt.com/decks/14178733/ff_joker_deck` for one seat and `https://archidekt.com/decks/19337625/dying_vengefully` for the other. Between them: Liliana of the Veil (planeswalker), Psychosis Crawler and Adeline (`*`), Kuja, Kefka and Dion (two-sided creatures), Norman Osborn and Sink into Stupor (two-sided, not transforming), Elesh Norn (its back isn't a creature), Emeritus of Woe (one picture, two names).
- [ ] **Step 2:** Go through the spec's "Done when" line by line, and write each result in findings, with what was not checked. Include: look at the same cards from the other seat; save and load; change the table's shape; Rewind; frames per second with both decks on the table.
- [ ] **Step 3:** Run `tts_scripts_diagnostics`: no errors, no new warnings. Put the save back to two clean seats.
- [ ] **Step 4:** Update the README. Run the tests. Commit `docs: card controls`.
- [ ] **Step 5:** Ask the owner before pushing. After a push, update Workshop item 3858446375 from a clean table, as the standing rule says.
