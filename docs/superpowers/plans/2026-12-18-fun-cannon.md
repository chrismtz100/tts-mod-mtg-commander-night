# Free Aim and Chaos Aim Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a Free Aim tab (harmless silly shots at the pointer) and a Chaos Aim tab (dark orb and nuke that empty one player's board) to the dice cannon's window.

**Architecture:** Shots and effects are locked `Custom_Model` objects with their colliders off, moved every frame by script along paths from a pure maths module. A Chaos shot runs inside Mover's existing lock, after a rewind point. All screen parts are Kit documents on panel objects, as for the other windows.

**Tech Stack:** Tabletop Simulator 2.0 Lua and VisualUI; plain Lua for tests and model generation.

**Spec:** `docs/superpowers/specs/2026-12-18-fun-cannon-design.md`

## Global Constraints

- Free Aim: flight about 1 s; starts to disappear 3 s after landing; fades over 1 s; at most 12 objects per player, oldest goes first; at most four shots a second.
- Orb: grows for 3 s. Nuke: countdown 5, 4, 3, 2, 1; everything gone within 1.5 s of the blast.
- A Chaos shot never touches the hand, life and other numbers, playmat, seat, cannon, other boards, the community board, or anything being held.
- No sound. No confirmation. Firing, reading and clearing dice stays as it is.
- TTS Lua has no `//`, bitwise operators, `goto` or `unpack`. Write `local x = nil`, never a bare `local x`.
- Require new files with slashes: `require("mtg/ghost")`.
- Every tag on our own objects starts with `mtg-`, so Mover and New game leave them out of the players' things.
- Panel control names: letters, digits, dots, underscores and hyphens only.
- Run tests with `lua tests/run.lua`. All must pass at the end of every task (298 do today).
- `global.lua`, `cannon.lua`, `dice.lua`, the README and two test files hold the owner's uncommitted dice colour work. Commit that separately first, with the owner's yes. Never mix it into these commits.
- Push only with the owner's yes.

## Review Focus

1. Pointer off the table, or no pointer position at all: the shot goes to the nearest edge, or nothing is fired. No error. (Task 4)
2. Someone holds one of the target's cards as the shot lands: that card stays, and doesn't hold up the shot. (Task 5)
3. A neighbour's card reaches over the edge of the target's board: it stays, as its middle is outside. (Task 5)
4. The table is saved and loaded in the middle of a shot: nothing is left floating, shrunken or locked. (Task 5)
5. The target leaves, or New game or a change of seats is pressed, during a shot: the shot ends, then the change happens. (Task 5)

## Files

| File | Job |
|---|---|
| `Global/mtg/flight.lua` (new) | Paths: arc, spiral, blast. No TTS calls |
| `Global/mtg/ghost.lua` (new) | Spawning, moving, fading and removing things that touch nothing |
| `Global/mtg/freeaim.lua` (new) | Free Aim's shots, limits and landings |
| `Global/mtg/chaos.lua` (new) | The orb and the nuke |
| `Global/mtg/panels/alarm.lua` (new) | The aiming layer, and the countdown |
| `Global/mtg/panels/cannon.lua` | The three tabs |
| `Global/mtg/cannon.lua` | `Cannon.toward`: turns the cannon to a point |
| `Global/mtg/mover.lua` | `Mover.alone`: the lock, without waiting for hands |
| `Global/mtg/layout.lua` | `Layout.onto`: the nearest point on the table |
| `Global/mtg/board.lua`, `Global/global.lua` | New panel objects, actions, loading |
| `assets/make_things.lua`, `assets/make_palette.py` | Models and their colours |
| `tests/fun_test.lua` (new) | Tests of the new modules; add it to the list in `tests/run.lua` |

---

### Task 1: Find out what TTS allows

A throwaway check through the `tabletop-simulator` tools, on the open table. Save the table first, and put it back afterwards.

**Files:** Modify: `docs/superpowers/findings.md` (a new section, "Tenth round: the fun cannon")

**Produces:** answers that fix `Ghost.make`, the aiming layer and the model addresses.

- [ ] **Step 1: Colliders.** Spawn a `Custom_Model` with `cannon.obj`. List `getComponents()`, set `enabled` to false on each collider, lock it, and move it through a resting die and a deck for 2 s. Pass: neither moves more than 0.001, and the collider is still off after 5 s and after `setScale`. Repeat with a card and a deck as the moving thing.
- [ ] **Step 2: Hands.** Move a locked card with no collider through a hand zone. Record whether the hand swallows it.
- [ ] **Step 3: Pointer.** Show a see-through button over the whole screen, for one colour, with a `pointer-down` event. Compare `Player[colour].getPointerPosition()` in the handler with a known spot. Pass: within 0.2 inch. Also record: which placement fills the screen, whether the cannon window can stay above the layer, whether the camera still turns, and whether a control without events lets clicks through.
- [ ] **Step 4: Fading.** Lower `a` in `setColorTint` from 1 to 0 on a model. Record whether it fades smoothly, and with which `MaterialIndex`.
- [ ] **Step 5: Crowd.** Move 100 single cards every frame for 3 s. Pass: no visible stutter. If it stutters, record the largest group that doesn't.
- [ ] **Step 6: Local models.** Record whether `MeshURL = "file:///..."` loads, so that new models can be seen before a push.
- [ ] **Step 7: Write down the results, and commit.** If Step 3 fails, aiming uses `addHotkey("Fire the cannon here", fn)`, as `View.addHotkey` does, and the layer shows only the line of text. If Step 4 fails, `Ghost.fade` shrinks. If Step 1 fails, stop and talk to the owner: the promise to touch nothing depends on it.

### Task 2: Models

**Files:** Modify: `assets/make_things.lua`, `assets/make_palette.py`. Create: `assets/mesh/fun.png` and the `.obj` files. Test: `tests/mesh_test.lua`

**Produces:** meshes `slime, splat, paper, fireball, scorch, arrow, rock, sheep, cat, dog, orb, hole, nuke, blast, cloud`, coloured from `fun.png`. All stand on y = 0 and face +z. `splat`, `scorch` and `hole` are flat discs at most 0.1 high. `orb`, `hole` and `blast` have a radius of 1, so that their scale is their radius in inches. The Free Aim models are 1.2 to 2 inches long.

- [ ] **Step 1: Write the failing test**

```lua
test("the cannon's silly things stand on the table and are small enough for TTS", function()
  local files = Things.files()
  for _, name in ipairs({"slime", "splat", "paper", "fireball", "scorch", "arrow", "rock", "sheep", "cat", "dog", "orb", "hole", "nuke", "blast", "cloud"}) do
    local low, count = math.huge, 0
    for y in files[name]:gmatch("\nv %S+ (%S+)") do low, count = math.min(low, tonumber(y)), count + 1 end
    near(low, 0, 0.001)
    eq(count > 0 and count < 12000, true)
  end
end)
```

- [ ] **Step 2: Run `lua tests/run.lua`.** Expected: this test fails on a nil file.
- [ ] **Step 3: Add a ball helper, `Model:ball(centre, rx, ry, rz, rings, sides, colour, bumps)`.** `bumps` (0 to 1) moves each corner in or out by a fixed pattern, not `math.random`, so that the files are the same every time. Paper, rock and the sheep's wool use it.
- [ ] **Step 4: Add the fifteen `Things.<name>()` functions and list them in `Things.files()`.** Animals are balls and boxes with large heads. Keep each recognisable from above: the sheep is white wool with a black face, the cat has pointed ears and a raised tail, the dog has hanging ears and a red collar.
- [ ] **Step 5: Make `make_palette.py` write `fun.png` too**, nine colours in this order: slime green `5fd13a`, flame `ff7a1a`, yellow `ffd23f`, purple `7a2bd6`, stone `85817a`, tan `c98f55`, red `c8261c`, black `0b0910`, white `f5f1e8`. Give `Model:obj` the number of colours as an optional second argument. `palette.png` must come out unchanged.
- [ ] **Step 6: Run both generators and the tests.** Expected: all pass, and `git diff --stat assets/mesh` shows only new files.
- [ ] **Step 7: Commit** `feat: models for the cannon's silly shots`

### Task 3: Paths and ghosts

**Files:** Create: `Global/mtg/flight.lua`, `Global/mtg/ghost.lua`, `tests/fun_test.lua`. Modify: `Global/mtg/layout.lua`, `tests/run.lua`

**Produces:** (points are `{x, y, z}`; `t` runs from 0 to 1)
- `Flight.arc(from, to, t, height) -> point`: a parabola, `height` above the higher end at its top.
- `Flight.spiral(from, centre, t) -> point, scale`: one and a half turns inwards, scale from 1 to 0.05.
- `Flight.blast(from, centre, t, inside) -> point`: outwards and up; `inside(x, z)` says whether a place is allowed, and it stops at the last one that is.
- `Layout.onto(layout, x, z) -> x, z`: the same point if on the table, otherwise the edge on the line to the table's middle.
- `Ghost.TAG = "mtg-ghost"`, `Ghost.DOOMED = "mtg-doomed"`
- `Ghost.make(object)`: locks it, makes it non-interactable, turns its colliders off as found in Task 1.
- `Ghost.spawn(mesh, at, options, ready)`: options `{yaw, scale, colour, memo}`; calls `ready(object)` once made into a ghost.
- `Ghost.animate(seconds, step, done)`: calls `step(t)` every frame by `Time.time`, last with exactly 1, then `done()`.
- `Ghost.fade(object, seconds)`: fades or shrinks, then removes it.
- `Ghost.clear(memo)`: removes all ghosts, or those with this memo.
- `Ghost.recover()`: for loading; removes everything tagged `TAG` or `DOOMED`.

- [ ] **Step 1: Write the failing tests**

```lua
test("an arc starts at the mouth, ends on the spot and never dips below the table", function()
  local a, b = {0, 2.8, 0}, {20, 1, 10}
  eq(Flight.arc(a, b, 0, 6), a); eq(Flight.arc(a, b, 1, 6), b)
  local top = 0
  for i = 0, 100 do local p = Flight.arc(a, b, i / 100, 6); top = math.max(top, p[2]); eq(p[2] >= 1, true) end
  near(top, 8.8, 0.05)
end)

test("a spiral ends small in the middle", function()
  local p, scale = Flight.spiral({10, 1, 0}, {0, 1, 0}, 1)
  near(p[1], 0); near(p[3], 0); near(scale, 0.05)
end)

test("a blast never leaves the place it may use", function()
  local function inside(x, z) return math.abs(x) <= 5 and math.abs(z) <= 5 end
  for i = 0, 100 do local p = Flight.blast({4, 1, 3}, {0, 1, 0}, i / 100, inside); eq(inside(p[1], p[3]), true) end
  Flight.blast({0, 1, 0}, {0, 1, 0}, 1, inside) -- right in the middle: no division by zero
end)

test("a point off the table moves to its edge", function()
  local s = State.new(); State.addSeat(s); State.addSeat(s)
  local layout = Layout.compute(s)
  eq({Layout.onto(layout, 1, 2)}, {1, 2})
  local x, z = Layout.onto(layout, 1000, 0)
  eq(x < 200, true); eq({Layout.onto(layout, x, z)}, {x, z})
end)
```

- [ ] **Step 2: Run the tests.** Expected: loading `fun_test` fails.
- [ ] **Step 3: Write `flight.lua` and `Layout.onto`** (halve the distance along the line 20 times, using the file's own `onTable`). Run: these tests pass.
- [ ] **Step 4: Write `ghost.lua`.** Spawn data follows `model` in `board.lua`: `Custom_Model`, `Board.BASE .. "mesh/<mesh>.obj"`, `fun.png`, `Grid` and `Snap` false. Tests in the next tasks cover it.
- [ ] **Step 5: Run all tests, then commit** `feat: paths and ghosts for shots that touch nothing`

### Task 4: The tabs and Free Aim

**Files:** Create: `Global/mtg/freeaim.lua`, `Global/mtg/panels/alarm.lua`. Modify: `Global/mtg/panels/cannon.lua`, `Global/mtg/cannon.lua`, `Global/mtg/board.lua:249`, `Global/global.lua` (`refresh`, `screenActions`, the tag list in `onPanelAction`, `onLoad`, `newgame`). Test: `tests/fun_test.lua`, `tests/panels_test.lua`, `tests/global_test.lua`

**Consumes:** everything Task 3 produces.

**Produces:**
- `aiming[colour] = {seat, tab = "dice"|"free"|"chaos", shot = "slime", live = false, target = nil}`
- `CannonPanel.document(aiming, s, names)` and `CannonPanel.update(aiming, s, names)`. Each tab's controls are shown with `Kit.only` to those who have that tab open.
- Control names: `aimtab.<tab>`, `aimshot.<kind>`, `aimlive`, `aimclearmine`, `aimtarget.<colour>`, `aimchaos.orb`, `aimchaos.nuke`. The dice controls keep theirs.
- `FreeAim.KINDS = {"slime", "paper", "fireball", "arrow", "rock", "sheep", "cat", "dog"}`
- `FreeAim.fire(job) -> boolean`: job `{who, seat, kind, cannon, x, z}`; false if too soon. Ghosts carry `who` (the colour of the person) as memo.
- `FreeAim.clear(who)`
- `Cannon.toward(colour, cannon, x, z) -> {x, z, yaw}`: turns the model to the point, and back 1.5 s after the last shot.
- `Alarm.layer(aiming)`: panel object `aimlayer`, controls `aimat` (the whole screen) and `aimstop`.

- [ ] **Step 1: Make the stand-in in `global_test.lua` able to do it:** objects get `getComponents()` returning `{}` and keep `locked`; people get `getPointerPosition()` returning `p.pointer`.
- [ ] **Step 2: Write the failing tests** in `global_test.lua`, using `play`. `aimAt(w, p, x, z)` is a local helper that sets `p.pointer = {x = x, y = 1, z = z}` and clicks `aimat` on `mtg-aimlayer` with value `"0"` and event `"pointer-down"`.

```lua
play("Free Aim shoots where the pointer is, and it is gone 4 seconds after landing", function(w)
  local host = w.person("Host", "Red", true); start(w)
  w.click(host, "mtg-seat", "cannon"); w.click(host, "mtg-cannonwin", "aimtab.free")
  w.click(host, "mtg-cannonwin", "aimshot.sheep"); w.click(host, "mtg-cannonwin", "aimlive")
  aimAt(w, host, 5, 3); w.pass(1.5)
  local o = getObjectsWithTag("mtg-ghost")[1]
  near(o.at.x, 5, 0.5); near(o.at.z, 3, 0.5); eq(o.locked, true)
  w.pass(2); eq(#getObjectsWithTag("mtg-ghost"), 1)
  w.pass(2); eq(#getObjectsWithTag("mtg-ghost"), 0)
end)
```

  Write these the same way:
  - `"at most twelve of a player's shots lie there, and four a second"`: 5 clicks in one moment give 1 ghost; 20 clicks 0.25 s apart never give more than 12.
  - `"a pointer off the table or nowhere does no harm"`: `x = 1000` lands at `Layout.onto`'s point; `p.pointer = nil` gives 0 ghosts and no error.
  - `"aiming ends with Stop, another tab, Close and leaving the seat"`: after each, `aimlayer` has no document and `aimat` fires nothing.
  - `"a right click doesn't shoot"`: value `"1"` gives 0 ghosts.
  - `"New game and loading take all shots away"`: 0 ghosts after each.
  - `"dice are still fired and cleared as before"`: with a ghost on the board, `aimfire` then `aimclear` removes the dice and leaves the ghost.
  In `panels_test.lua`: each tab's controls are visible only to the colours on that tab, and no control reaches outside the window.
- [ ] **Step 3: Run them.** Expected: the new ones fail.
- [ ] **Step 4: Write the tabs.** Keep the window's width; the layout is the sketch in the spec. `aimclear` keeps its meaning, "Clear dice"; Free Aim's is `aimclearmine`, "Clear mine".
- [ ] **Step 5: Write `Alarm.layer` and the actions**, with the placement found in Task 1. Text: `Click anywhere to shoot. You can't pick things up while aiming.` and a button, `Stop aiming`. Add `aimlayer` and `alarm` to the names in `Board.sync`, and `mtg-aimlayer` to the tags in `onPanelAction`.
- [ ] **Step 6: Write `freeaim.lua` and `Cannon.toward`.** Landings, all within 0.5 s: slime becomes `splat` and spreads; the fireball flares to 1.6 times its size and becomes `scorch`; the arrow stops 30 degrees off upright, point down; paper and rock roll 0.8 inch on; animals hop twice, upright. The 3 s count from the moment of landing.
- [ ] **Step 7: Run all tests, then commit** `feat: Free Aim on the dice cannon`

### Task 5: Chaos Aim

**Files:** Create: `Global/mtg/chaos.lua`. Modify: `Global/mtg/mover.lua`, `Global/mtg/panels/alarm.lua`, `Global/global.lua`. Test: `tests/global_test.lua`

**Consumes:** Task 3's module, Task 4's window and `Cannon.toward`.

**Produces:**
- `Mover.alone(work, done) -> boolean`: false if a move is under way or queued. Otherwise takes the lock, saves a rewind point without waiting for hands, and calls `work(release)`. Releases by itself after 30 s or if `work` fails. `done()` runs once, after release.
- `Chaos.fire(job) -> boolean`: job `{kind = "orb"|"nuke", seat, target, cannon, things, alarm}`. `things()` is called at landing and returns the objects to destroy. `alarm(n)` is called with 5 to 1, then nil.
- `Alarm.countdown(n, name)`: panel object `alarm`, for everyone; `n = nil` hides it.

- [ ] **Step 1: Write the failing tests** in `global_test.lua`. `doom(w, p, target, kind)` is a local helper that opens the window, chooses the tab and target, and fires.

```lua
for kind, seconds in pairs({orb = 8, nuke = 14}) do
  play("the " .. kind .. " empties the target's board and nothing else", function(w)
    local host = w.person("Host", "Red", true); local bo = w.person("Bo", "Blue"); start(w)
    local seats = MTG.Layout.compute(MTG.state()).seats
    local function card(colour, lx, lz)
      local x, z = MTG.Layout.toWorld(seats[colour], lx, lz)
      return w.object({type = "Card", x = x, z = z})
    end
    local gone = {card("Blue", 0, 0), card("Blue", MTG.Layout.SIDE_X, 0), card("Blue", -MTG.Layout.SIDE_X, 0)}
    local mine, edge, held = card("Red", 0, 0), card("Blue", MTG.Layout.HALF + 0.1, 0), card("Blue", 2, 2)
    held.held_by_color = "Blue"; bo.held = {held}
    MTG.state().seats.Blue.life = 7
    doom(w, host, "Blue", kind); w.pass(seconds)
    for _, o in ipairs(gone) do eq(o.gone, true) end
    for _, o in ipairs({mine, edge, held}) do eq(o.gone, nil) end
    eq(MTG.state().seats.Blue.life, 7)
    eq({#getObjectsWithTag("mtg-ghost"), #getObjectsWithTag("mtg-doomed")}, {0, 0})
  end)
end
```

  Write these the same way:
  - `"a rewind point is saved before anything happens"`: count calls to `storeRewindState`; with `w.storeDelay = 1`, no ghost exists and no card is gone after 0.5 s.
  - `"the nuke counts down from 5 to 1 for everyone"`: the `alarm` document's number reads 5, 4, 3, 2, 1 a second apart, then the document is gone. Orb: never shown.
  - `"one Chaos shot at a time"`: a second one tells the player `Wait until the last shot is over.` and adds nothing. The same during `rollOff` and a change of table.
  - `"a change of seats or New game waits for the shot"`: `players.1` during the orb changes the number of seats only after it ends.
  - `"a save in the middle of a shot loads clean"`: save 1 s after landing, load; no object with `mtg-ghost` or `mtg-doomed` is left, and other cards are.
  - `"a shot that fails lets go of the table"`: make `setPosition` of one card raise an error; after 31 s `players.1` works and no ghost is left.
  - `"you can't fire without a target or at your own seat"`: nothing happens.
- [ ] **Step 2: Run them.** Expected: the new ones fail.
- [ ] **Step 3: Write `Mover.alone`,** from `rewindPoint` and `finish`.
- [ ] **Step 4: Write `Alarm.countdown`:** a red border that flashes twice a second, `WARNING`, `Nuke incoming: <name>` and the number, as large as the screen allows. Clicks must pass through it, as found in Task 1.
- [ ] **Step 5: Write `chaos.lua`.** The orb flies for 1.5 s and the nuke for 2.5 s, both in a high arc. At landing, tag all of `things()` as `DOOMED` and call `Ghost.make` on each. Orb: `hole` grows over 3 s to half the mat's shorter side, turning; things start in order of distance and are removed as they arrive. Nuke: a white `blast` for 0.15 s, then flame-coloured and growing, then `cloud`; things follow `Flight.blast` within the target's board, so no hand zone can swallow a card, and are removed within 1.5 s. If one step fails, remove all doomed things and ghosts, then release.
- [ ] **Step 6: Connect it in `global.lua`.** `things()` is `Mover.looseObjects()` whose middle is on the target by `Layout.seatAt`, without those held. Call `Importer.cancel(target)` at landing. Tell everyone `<name> fires a dark orb at <name>!` or `<name> launches a nuke at <name>!`. Call `Ghost.recover()` in `onLoad`, next to `Mover.recover()`.
- [ ] **Step 7: Run all tests, then commit** `feat: Chaos Aim, with a dark orb and a nuke`

### Task 6: In the game

**Files:** Modify: `README.md`, `docs/superpowers/findings.md`

- [ ] **Step 1: Make the models reachable:** local files if Task 1 found that they load, otherwise ask the owner for a push.
- [ ] **Step 2: Save & Play, then check the logs and script diagnostics.** Expected: no errors.
- [ ] **Step 3: Free Aim.** Put 40 cards, 3 decks and 10 dice on a board and record every position and rotation. Fire 20 shots of all kinds into them. Expected: no difference over 0.001.
- [ ] **Step 4: Look at each shot** in flight, landed and fading, and at all three tabs. Adjust sizes and times by eye, and record the final ones in the spec.
- [ ] **Step 5: Chaos Aim.** Fire each at a board with about 100 cards. Expected: the board is empty; the hand, life and other boards are unchanged; Rewind brings everything back.
- [ ] **Step 6: Update the README:** the feature list, the file table, and "Play with a friend" with aiming and the countdown on another person's screen.
- [ ] **Step 7: Put the save back to two clean seats, run all tests, then commit** `docs: Free Aim and Chaos Aim`
