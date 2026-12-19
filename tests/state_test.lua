local State = require("mtg.state")
local Layout = require("mtg.layout")
local COLORS = {"Red","Blue","White","Green","Orange","Purple","Yellow","Pink"}

local function seated(n, shape)
  local s = State.new()
  for i = 1, n do State.addSeat(s) end
  if shape then State.setShape(s, shape) end
  return s
end
local function from(order, start) -- the same circle, read from `start`
  local at, out = nil, {}
  for i, c in ipairs(order) do if c == start then at = i end end
  for i = 0, #order - 1 do out[#out + 1] = order[(at - 1 + i) % #order + 1] end
  return out
end
local function all(s) local o = {} for c in pairs(s.seats) do o[c] = true end return o end

test("new seats use the colour list", function()
  local s = State.new()
  eq(State.addSeat(s), "Red"); eq(State.addSeat(s), "Blue")
  eq(State.addSeat(s, "Pink"), "Pink"); eq(State.addSeat(s), "White")
  eq(s.seats.Red.life, 40)
end)

test("a taken or unknown colour is refused", function()
  local s = seated(2)
  local before = State.save(s)
  eq(State.addSeat(s, "Red"), nil); eq(State.addSeat(s, "Black"), nil)
  eq(s, before)
end)

test("rect joiner takes the lowest free slot", function()
  local s = seated(4)
  State.removeSeat(s, "Blue")
  local c = State.addSeat(s)
  eq(s.slots[c], 1)
end)

test("rect removal leaves a gap", function()
  local s = seated(4)
  State.removeSeat(s, "Blue")
  eq(s.slots, {Red = 0, White = 2, Green = 3})
  eq(s.order, Layout.rectOrder(s.slots))
end)

test("round joiner goes last", function()
  local s = seated(4, "round")
  local c = State.addSeat(s)
  eq(s.order[#s.order], c); eq(#s.order, 5)
end)

test("ninth seat is refused", function()
  for _, shape in ipairs({"rect", "round"}) do
    local s = seated(8, shape)
    local before = State.save(s)
    eq(State.addSeat(s), nil); eq(s, before)
  end
end)

test("shape switch keeps the turn order", function()
  for n = 3, 8 do
    local s = seated(n)
    local order = from(s.order, "Red")
    State.setShape(s, "round"); eq(from(s.order, "Red"), order)
    State.setShape(s, "rect"); eq(from(s.order, "Red"), order)
    eq(s.order, Layout.rectOrder(s.slots))
  end
end)

test("slots stay valid in round", function()
  local s = seated(5, "round")
  State.removeSeat(s, s.order[2]); State.addSeat(s)
  eq(Layout.rectOrder(s.slots), s.order)
end)

test("an unknown shape is ignored", function()
  local s = seated(3); State.setShape(s, "star"); eq(s.shape, "rect")
end)

test("round needs three seats", function()
  eq(State.usesRound(seated(2, "round")), false); eq(State.usesRound(seated(3, "round")), true)
end)

test("removing a seat clears damage from it", function()
  local s = seated(3)
  State.addDamage(s, "Red", "Blue", 1, 5)
  State.removeSeat(s, "Blue")
  eq(s.seats.Red.dmg.Blue, nil); eq(s.seats.Blue, nil); eq(#s.order, 2)
end)

test("removing the current player passes the turn", function()
  local s = seated(4)
  s.turn = s.order[2]
  local nextUp = s.order[3]
  State.removeSeat(s, s.order[2]); eq(s.turn, nextUp)
  s = seated(1); s.turn = "Red"; State.removeSeat(s, "Red"); eq(s.turn, nil)
end)

test("next turn skips empty seats", function()
  local s = seated(4, "round")
  local a, b, c, d = s.order[1], s.order[2], s.order[3], s.order[4]
  s.turn = a
  eq(State.nextTurn(s, {[a] = true, [c] = true, [d] = true}), c)
  s.turn = d
  eq(State.nextTurn(s, {[c] = true, [d] = true}), c)
end)

test("next turn works when the current seat is empty", function()
  local s = seated(3, "round")
  s.turn = s.order[2]
  eq(State.nextTurn(s, {[s.order[1]] = true, [s.order[3]] = true}), s.order[3])
end)

test("next turn with one person returns them", function()
  local s = seated(3)
  s.turn = "Red"
  eq(State.nextTurn(s, {Red = true}), "Red"); eq(State.nextTurn(s, {}), nil)
end)

test("first turn goes to the first person seated", function()
  local s = seated(3)
  eq(State.nextTurn(s, all(s)), s.order[1])
end)

test("life takes whole numbers only", function()
  local s = seated(1)
  State.setLife(s, "Red", "33"); eq(s.seats.Red.life, 33)
  State.setLife(s, "Red", "abc"); eq(s.seats.Red.life, 33)
  State.setLife(s, "Red", -3); eq(s.seats.Red.life, -3)
  State.setLife(s, "Red", 1e300); eq(s.seats.Red.life, 99999)
end)

test("damage lowers life", function()
  local s = seated(2)
  State.addDamage(s, "Red", "Blue", 1, 14)
  eq(s.seats.Red.dmg.Blue[1], 14); eq(s.seats.Red.life, 26)
  State.addDamage(s, "Red", "Blue", 1, -4)
  eq(s.seats.Red.dmg.Blue[1], 10); eq(s.seats.Red.life, 30)
end)

test("damage stops at zero", function()
  local s = seated(2)
  State.addDamage(s, "Red", "Blue", 1, 2); State.addDamage(s, "Red", "Blue", 1, -5)
  eq(s.seats.Red.dmg.Blue[1], 0); eq(s.seats.Red.life, 40)
end)

test("commanders are separate", function()
  local s = seated(2)
  State.addDamage(s, "Red", "Blue", 1, 14); State.addDamage(s, "Red", "Blue", 2, 14)
  eq(s.seats.Red.dmg.Blue, {14, 14})
end)

test("tax moves by 2, never below 0", function()
  local s = seated(1)
  State.addTax(s, "Red", 1, 1); State.addTax(s, "Red", 1, 1); eq(s.seats.Red.tax, {4, 0})
  State.addTax(s, "Red", 1, -1); eq(s.seats.Red.tax, {2, 0})
  State.addTax(s, "Red", 1, -5); eq(s.seats.Red.tax, {0, 0})
end)

test("removing a partner hides but keeps its numbers", function()
  local s = seated(2)
  State.setPartner(s, "Red", true); State.addTax(s, "Red", 2, 2); State.addDamage(s, "Blue", "Red", 2, 7)
  State.setPartner(s, "Red", false); eq(s.seats.Red.partner, false)
  State.setPartner(s, "Red", true)
  eq(s.seats.Red.tax[2], 4); eq(s.seats.Blue.dmg.Red[2], 7)
end)

test("two seats trade places and keep their own numbers, in both shapes", function()
  for _, shape in ipairs({"rect", "round"}) do
    local s = seated(4, shape)
    local before = Layout.compute(s).seats
    local order = {}
    for i, c in ipairs(s.order) do order[i] = c == "Red" and "Green" or c == "Green" and "Red" or c end
    State.setLife(s, "Red", 12)
    eq(State.swap(s, "Red", "Green"), true)
    local after = Layout.compute(s).seats
    eq(after.Red, before.Green); eq(after.Green, before.Red); eq(after.Blue, before.Blue); eq(after.White, before.White)
    eq(s.order, order); eq(s.seats.Red.life, 12)
    eq(State.swap(s, "Red", "Red"), false); eq(State.swap(s, "Red", "Pink"), false)
  end
end)

test("who had a seat goes with the seat and with the game", function()
  local s = seated(3); s.who = {Red = "a", Blue = "b"}; s.saw = {sc = true}
  State.removeSeat(s, "Red"); eq(s.who, {Blue = "b"})
  State.newGame(s); eq({s.who, s.saw}, {{}, {}})
end)

test("new game resets numbers, keeps seats, shape and mats", function()
  local s = seated(4, "round")
  local order = State.save(s).order
  local r = s.seats.Red
  r.mat, r.partner, r.cmdr, r.last, r.total, r.turns = "http://x/a.png", true, {"A", "B"}, 5, 50, 4
  State.addTax(s, "Red", 1, 1); State.addDamage(s, "Red", "Blue", 1, 3)
  s.turn, s.startLife, s.clocks = "Red", 20, {game = 99, turn = 9, running = true}
  s.alarm = {on = true, min = 7, fired = true}
  State.newGame(s)
  r = s.seats.Red
  eq({r.life, r.partner, r.cmdr, r.tax, r.dmg, r.last, r.total, r.turns}, {20, false, {"", ""}, {0, 0}, {}, 0, 0, 0})
  eq(r.mat, "http://x/a.png"); eq(s.order, order); eq(s.shape, "round"); eq(s.turn, nil)
  eq(s.clocks, {game = 0, turn = 0, running = false}); eq(s.alarm, {on = true, min = 7, fired = false})
end)

test("load fills missing fields", function()
  local want = State.new(); want.shape = "round"
  eq(State.load({shape = "round"}), want); eq(State.load(nil), State.new())
  local s = State.load({seats = {Red = {life = 12}}, order = {"Red"}, slots = {Red = 0}})
  eq(s.seats.Red.life, 12); eq(s.seats.Red.tax, {0, 0})
end)

test("save and load give the same table back, unshared", function()
  local s = seated(5, "round"); State.addDamage(s, "Red", "Blue", 2, 3); s.turn = "Red"
  local copy = State.load(State.save(s))
  eq(copy, s)
  copy.seats.Red.life = 1; eq(s.seats.Red.life, 37)
end)

test("removing the current player starts the next player's turn at zero", function()
  local s = State.new()
  for i = 1, 3 do State.addSeat(s) end
  s.turn, s.clocks.turn, s.alarm.fired = s.order[1], 500, true
  local nextUp = s.order[2]
  State.removeSeat(s, s.order[1])
  eq(s.turn, nextUp); eq(s.clocks.turn, 0); eq(s.alarm.fired, false)
end)

test("a saved game without some newer fields still loads", function()
  local s = State.load({order = {"Red"}, slots = {Red = 0}, seats = {Red = {life = 12}}})
  eq(s.seats.Red.life, 12); eq(s.seats.Red.tax, {0, 0}); eq(s.clocks.game, 0); eq(s.shape, "rect")
end)

test("the highlight takes only colours and outlives a new game, saving and older saves", function()
  local s = State.new(); State.addSeat(s)
  eq(s.seats.Red.ring, "")
  for _, bad in ipairs({"red", "#12345", "#1234567", "#zzzzzz"}) do State.setRing(s, "Red", bad); eq(s.seats.Red.ring, "") end
  State.setRing(s, "Red", nil); State.setRing(s, "Blue", "#ffffff")
  State.setRing(s, "Red", "#A0b1c2"); State.newGame(s)
  eq(State.load(State.save(s)).seats.Red.ring, "#A0b1c2")
  s.seats.Red.ring = nil
  eq(State.load(s).seats.Red.ring, "")
end)

test("TTS colours turn into hex", function()
  eq(State.hex({r = 1, g = 0, b = 0.5}), "#ff0080"); eq(State.hex({r = 2, g = -1, b = 1}), "#ff00ff")
end)

test("a rewind is told from loading", function()
  local stamp = {time = 1000, clock = 50000}
  eq(State.isRewind(stamp, 1060, 50060), true)      -- a minute later
  eq(State.isRewind(stamp, 1060, 50075), true)      -- with a loading screen
  eq(State.isRewind(stamp, 40, 50300), false)       -- TTS was started again
  eq(State.isRewind(stamp, 2000, 60000), false)     -- and has run for longer than before
  eq(State.isRewind(stamp, 1660, 50660), false)     -- an earlier save from the same evening
  eq(State.isRewind(nil, 1060, 50060), false)       -- an older save
end)

test("places in line count only seats with someone in them", function()
  local s = State.new()
  for _ = 1, 4 do State.addSeat(s) end -- in order: Red, White, Green, Blue
  local all = {White = true, Red = true, Blue = true, Green = true}
  eq(State.place(s, "Red", all), nil)
  s.turn = "Red"
  eq({State.place(s, "Red", all), State.place(s, "White", all), State.place(s, "Green", all), State.place(s, "Blue", all)}, {0, 1, 2, 3})
  eq(State.place(s, "Blue", {White = true, Red = true, Blue = true}), 2)
  eq(State.place(s, "Blue", {Blue = true}), 1)
end)

test("counters", function()
  local s = State.new()
  State.addSeat(s)
  local list = s.seats.Red.counters
  eq(list, {{name = "Poison", n = 0}})
  State.count(s, "Red", 1, -1); eq(list[1].n, 0)
  State.dropCounter(s, "Red", 1); eq(#list, 1)
  eq({State.addCounter(s, "Red", " poison "), State.addCounter(s, "Red", "  "), State.addCounter(s, "Red", nil)}, {false, false, false})
  eq(State.addCounter(s, "Red", ("long name "):rep(9)), true); eq(list[2].name, "long name long name long")
  for i = 1, 9 do State.addCounter(s, "Red", "c" .. i) end
  eq(#list, 7)
  State.count(s, "Red", 7, 3); State.count(s, "Red", 99, 1); State.dropCounter(s, "Red", 2); eq({#list, list[6].n}, {6, 3})
  State.newGame(s); eq(s.seats.Red.counters, {{name = "Poison", n = 0}})
end)

test("some counters start at one and can't go past a number", function()
  local s = State.new()
  State.addSeat(s)
  for _, name in ipairs({"Speed", "city's blessing", "Energy"}) do State.addCounter(s, "Red", name) end
  local list = s.seats.Red.counters
  eq({list[2].n, list[3].n, list[4].n}, {1, 1, 0})
  eq({State.count(s, "Red", 2, 9), State.count(s, "Red", 3, 1), State.count(s, "Red", 3, -1), State.count(s, "Red", 9, 1)}, {3, 0, -1, 0})
end)

test("who was the monarch is dropped from an older save, and a new game keeps the piles' cards", function()
  local s = State.load({held = {monarch = "Red", day = "Day"}})
  eq({s.held, s.piles}, {nil, {}})
  s.piles.status = {{id = "a"}}
  State.newGame(s); eq(s.piles.status, {{id = "a"}})
end)

test("older saves get a poison counter, and keep theirs if they have them", function()
  local s = State.load({seats = {Red = {life = 3}, Blue = {counters = {{name = "Poison", n = 4}, {name = "Rad", n = 2}}}}})
  eq(s.seats.Red.counters[1].n, 0); eq(s.seats.Blue.counters, {{name = "Poison", n = 4}, {name = "Rad", n = 2}})
end)

test("mana goes up and down but not below none, and a new game clears it", function()
  local s = State.new(); State.addSeat(s)
  State.addMana(s, "Red", "G", 1); State.addMana(s, "Red", "G", 1); State.addMana(s, "Red", "W", -1)
  State.addMana(s, "Red", "X", 1); State.addMana(s, "Red", "U", nil); State.addMana(s, "Blue", "U", 1)
  eq(s.seats.Red.mana, {W = 0, U = 0, B = 0, R = 0, G = 2, C = 0})
  s.round, s.starter = 4, "Red"
  State.newGame(s)
  eq(s.seats.Red.mana.G, 0); eq({s.round, s.starter == nil, s.passed == nil}, {1, true, true})
  s.seats.Red.mana = nil
  eq(State.load(s).seats.Red.mana.G, 0) -- an older save
end)
