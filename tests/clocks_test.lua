local Clocks = require("mtg.clocks")
local State = require("mtg.state")

local function game(min)
  local s = State.new()
  State.addSeat(s); State.addSeat(s)
  if min then Clocks.setAlarm(s, true, min) end
  Clocks.startTurn(s, "Red", false); Clocks.setRunning(s, true)
  return s
end

test("advance moves both clocks only while running", function()
  local s = game()
  Clocks.advance(s, 5); eq(s.clocks.game, 5); eq(s.clocks.turn, 5)
  Clocks.setRunning(s, false); Clocks.advance(s, 5); eq(s.clocks.game, 5); eq(s.clocks.turn, 5)
end)

test("start turn records the old one", function()
  local s = game(); Clocks.advance(s, 90); Clocks.startTurn(s, "Blue", true)
  local r = s.seats.Red
  eq({r.last, r.total, r.turns}, {90, 90, 1}); eq(s.clocks.turn, 0); eq(s.turn, "Blue"); eq(s.clocks.game, 90)
end)

test("start turn without recording", function()
  local s = game(); Clocks.advance(s, 90); Clocks.startTurn(s, "Blue", false)
  local r = s.seats.Red
  eq({r.last, r.total, r.turns}, {0, 0, 0}); eq(s.clocks.turn, 0)
end)

test("average counts finished turns only", function()
  local s = game()
  eq(Clocks.average(s.seats.Red), nil)
  Clocks.advance(s, 60); Clocks.startTurn(s, "Blue", true)
  Clocks.startTurn(s, "Red", true); Clocks.advance(s, 120); Clocks.startTurn(s, "Blue", true)
  eq(Clocks.average(s.seats.Red), 90)
  Clocks.startTurn(s, "Red", true); Clocks.advance(s, 500); eq(Clocks.average(s.seats.Red), 90)
end)

test("reminder fires once", function()
  local s = game(10)
  eq(Clocks.advance(s, 599), false); eq(Clocks.isLate(s), false)
  eq(Clocks.advance(s, 1), true); eq(Clocks.advance(s, 1), false); eq(Clocks.isLate(s), true)
end)

test("reminder clears on the next turn", function()
  local s = game(10); Clocks.advance(s, 600); Clocks.startTurn(s, "Blue", true)
  eq(Clocks.isLate(s), false); eq(Clocks.advance(s, 600), true)
end)

test("reminder off never fires", function()
  local s = game(); eq(Clocks.advance(s, 9999), false); eq(Clocks.isLate(s), false)
end)

test("changing minutes mid-turn", function()
  local s = game(10); Clocks.advance(s, 700); Clocks.setAlarm(s, true, 20)
  eq(Clocks.isLate(s), false); eq(Clocks.advance(s, 499), false); eq(Clocks.advance(s, 1), true)
end)

test("changing minutes while still late does not fire twice", function()
  local s = game(10); Clocks.advance(s, 700); Clocks.setAlarm(s, true, 5)
  eq(Clocks.isLate(s), true); eq(Clocks.advance(s, 1), false)
end)

test("minutes are kept between 1 and 60", function()
  local s = game(0); eq(s.alarm.min, 1)
  Clocks.setAlarm(s, true, 99); eq(s.alarm.min, 60)
  Clocks.setAlarm(s, true, 7.6); eq(s.alarm.min, 7)
  Clocks.setAlarm(s, true, "abc"); eq(s.alarm.min, 7)
end)

test("format", function()
  for seconds, text in pairs({[0] = "0:00", [65] = "1:05", [600] = "10:00", [4325] = "1:12:05", [59.9] = "0:59"}) do
    eq(Clocks.format(seconds), text)
  end
end)

local function four()
  local s = State.new()
  for _ = 1, 4 do State.addSeat(s) end
  Clocks.startTurn(s, s.order[1]); Clocks.setRunning(s, true)
  return s, s.order
end

test("the board turn goes up when play is back with whoever went first", function()
  local s, o = four()
  Clocks.startTurn(s, o[3]) -- the host lets someone else go first
  eq(s.round, 1)
  for _, i in ipairs({4, 1, 2}) do Clocks.startTurn(s, o[i], true); eq(s.round, 1) end
  Clocks.startTurn(s, o[3], true); eq(s.round, 2)
  eq({Clocks.turnNumber(s, o[3]), Clocks.turnNumber(s, o[2])}, {2, 1})
end)

test("the board turn counts past an empty seat, and with one player", function()
  local s, o = four()
  Clocks.startTurn(s, o[4], true); eq(s.round, 1)
  Clocks.startTurn(s, o[2], true); eq(s.round, 2) -- the first player's seat is empty now
  local one = State.new(); State.addSeat(one)
  Clocks.startTurn(one, "Red"); Clocks.startTurn(one, "Red", true); eq(one.round, 2)
end)

test("when the first player's seat goes, the next in line marks the round", function()
  local s, o = four()
  local second, last = o[2], o[4]
  Clocks.startTurn(s, last, true)
  State.removeSeat(s, o[1]); eq(s.starter, second); eq(s.round, 1)
  Clocks.startTurn(s, second, true); eq(s.round, 2)
end)

test("handing the turn back undoes the pass", function()
  local s, o = four()
  Clocks.startTurn(s, o[4], true); Clocks.advance(s, 70)
  Clocks.startTurn(s, o[1], true); eq(s.round, 2); Clocks.advance(s, 3)
  Clocks.startTurn(s, o[4]) -- the last player pressed End turn too early
  eq({s.round, s.seats[o[4]].turns, s.seats[o[4]].total, s.clocks.turn}, {1, 0, 0, 70})
  Clocks.startTurn(s, o[1], true); eq(s.round, 2); eq(s.seats[o[4]].turns, 1)
  Clocks.startTurn(s, o[3]); Clocks.startTurn(s, o[4]) -- only the very last pass can be undone
  eq({s.round, s.seats[o[4]].turns}, {2, 1})
end)

test("a game from an older save counts rounds from whoever is playing", function()
  local s, o = four()
  s.starter, s.round, s.seats[o[2]].turns = nil, nil, 3
  s.turn = o[2]
  s = State.load(s); eq(s.round, 1)
  for _, i in ipairs({3, 4, 1}) do Clocks.startTurn(s, o[i], true); eq(s.round, 1) end
  Clocks.startTurn(s, o[2], true); eq(s.round, 2)
end)
