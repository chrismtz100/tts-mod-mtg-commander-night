local TurnsLogic = require("mtg/turns")
local State = require("mtg.state")

local function game(min)
  local s = State.new()
  State.addSeat(s); State.addSeat(s)
  if min then TurnsLogic.setAlarm(s, true, min) end
  TurnsLogic.startTurn(s, "Red", false)
  return s
end


test("start turn records the old one", function()
  local s = game(); TurnsLogic.advance(s, 90); TurnsLogic.startTurn(s, "Blue", true)
  local r = s.seats.Red
  eq(r.turns, 1); eq(s.alarm.elapsed, 0); eq(s.turn, "Blue")
end)

test("start turn without recording", function()
  local s = game(); TurnsLogic.advance(s, 90); TurnsLogic.startTurn(s, "Blue", false)
  local r = s.seats.Red
  eq(r.turns, 0); eq(s.alarm.elapsed, 0)
end)


test("new tables remind once after ten minutes, old settings survive loading", function()
  local s = game()
  eq(TurnsLogic.advance(s, 599), false)
  eq(TurnsLogic.advance(s, 1), true)
  eq(TurnsLogic.advance(s, 1), false)
  local old = State.load({clocks = {turn = 50}, alarm = {on = false, min = 4}})
  eq({old.alarm.elapsed, old.alarm.on, old.alarm.min}, {50, false, 4})
  eq(old.clocks, nil)
end)

test("reminder fires once", function()
  local s = game(10)
  eq(TurnsLogic.advance(s, 599), false); eq(TurnsLogic.isLate(s), false)
  eq(TurnsLogic.advance(s, 1), true); eq(TurnsLogic.advance(s, 1), false); eq(TurnsLogic.isLate(s), true)
end)

test("reminder clears on the next turn", function()
  local s = game(10); TurnsLogic.advance(s, 600); TurnsLogic.startTurn(s, "Blue", true)
  eq(TurnsLogic.isLate(s), false); eq(TurnsLogic.advance(s, 600), true)
end)

test("reminder off never fires", function()
  local s = game(); TurnsLogic.setAlarm(s, false, 10); eq(TurnsLogic.advance(s, 9999), false); eq(TurnsLogic.isLate(s), false)
end)

test("changing minutes mid-turn", function()
  local s = game(10); TurnsLogic.advance(s, 700); TurnsLogic.setAlarm(s, true, 20)
  eq(TurnsLogic.isLate(s), false); eq(TurnsLogic.advance(s, 499), false); eq(TurnsLogic.advance(s, 1), true)
end)

test("changing minutes while still late does not fire twice", function()
  local s = game(10); TurnsLogic.advance(s, 700); TurnsLogic.setAlarm(s, true, 5)
  eq(TurnsLogic.isLate(s), true); eq(TurnsLogic.advance(s, 1), false)
end)

test("minutes are kept between 1 and 60", function()
  local s = game(0); eq(s.alarm.min, 1)
  TurnsLogic.setAlarm(s, true, 99); eq(s.alarm.min, 60)
  TurnsLogic.setAlarm(s, true, 7.6); eq(s.alarm.min, 7)
  TurnsLogic.setAlarm(s, true, "abc"); eq(s.alarm.min, 7)
end)


local function four()
  local s = State.new()
  for _ = 1, 4 do State.addSeat(s) end
  TurnsLogic.startTurn(s, s.order[1])
  return s, s.order
end

test("the board turn goes up when play is back with whoever went first", function()
  local s, o = four()
  TurnsLogic.startTurn(s, o[3]) -- the host lets someone else go first
  eq(s.round, 1)
  for _, i in ipairs({4, 1, 2}) do TurnsLogic.startTurn(s, o[i], true); eq(s.round, 1) end
  TurnsLogic.startTurn(s, o[3], true); eq(s.round, 2)
  eq({TurnsLogic.turnNumber(s, o[3]), TurnsLogic.turnNumber(s, o[2])}, {2, 1})
end)

test("the board turn counts past an empty seat, and with one player", function()
  local s, o = four()
  TurnsLogic.startTurn(s, o[4], true); eq(s.round, 1)
  TurnsLogic.startTurn(s, o[2], true); eq(s.round, 2) -- the first player's seat is empty now
  local one = State.new(); State.addSeat(one)
  TurnsLogic.startTurn(one, "Red"); TurnsLogic.startTurn(one, "Red", true); eq(one.round, 2)
end)

test("when the first player's seat goes, the next in line marks the round", function()
  local s, o = four()
  local second, last = o[2], o[4]
  TurnsLogic.startTurn(s, last, true)
  State.removeSeat(s, o[1]); eq(s.starter, second); eq(s.round, 1)
  TurnsLogic.startTurn(s, second, true); eq(s.round, 2)
end)

test("handing the turn back undoes the pass", function()
  local s, o = four()
  TurnsLogic.startTurn(s, o[4], true); TurnsLogic.advance(s, 70)
  TurnsLogic.startTurn(s, o[1], true); eq(s.round, 2); TurnsLogic.advance(s, 3)
  TurnsLogic.startTurn(s, o[4]) -- the last player pressed End turn too early
  eq({s.round, s.seats[o[4]].turns, s.alarm.elapsed}, {1, 0, 70})
  TurnsLogic.startTurn(s, o[1], true); eq(s.round, 2); eq(s.seats[o[4]].turns, 1)
  TurnsLogic.startTurn(s, o[3]); TurnsLogic.startTurn(s, o[4]) -- only the very last pass can be undone
  eq({s.round, s.seats[o[4]].turns}, {2, 1})
end)

test("a game from an older save counts rounds from whoever is playing", function()
  local s, o = four()
  s.starter, s.round, s.seats[o[2]].turns = nil, nil, 3
  s.turn = o[2]
  s = State.load(s); eq(s.round, 1)
  for _, i in ipairs({3, 4, 1}) do TurnsLogic.startTurn(s, o[i], true); eq(s.round, 1) end
  TurnsLogic.startTurn(s, o[2], true); eq(s.round, 2)
end)
