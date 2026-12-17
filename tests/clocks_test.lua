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
