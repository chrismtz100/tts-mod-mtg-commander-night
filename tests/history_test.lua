local History = require("mtg/history")
local State = require("mtg.state")
local TurnsLogic = require("mtg/turns")

local function game(n)
  local s = State.new()
  for _ = 1, n do State.addSeat(s) end
  TurnsLogic.startTurn(s, "Red", false)
  return s
end

test("a point for everyone at the end of each turn, with what changed", function()
  local s = game(2)
  State.setLife(s, "Blue", 34); TurnsLogic.startTurn(s, "Blue", true)
  State.setLife(s, "Red", 43); TurnsLogic.startTurn(s, "Red", true)
  local p = History.points(s, "turn")
  eq(#p, 3)
  eq({p[2].by, p[2].round, p[2].life, p[2].change}, {"Red", 1, {Red = 40, Blue = 34}, {Red = 0, Blue = -6}})
  eq({p[3].by, p[3].last, p[3].change}, {"Blue", true, {Red = 3, Blue = 0}})
end)

test("by board turn: only the points that end one, with all its changes added up", function()
  local s = game(3)
  for _ = 1, 2 do
    for _, c in ipairs({"White", "Blue", "Red"}) do State.setLife(s, "Blue", s.seats.Blue.life - 1); TurnsLogic.startTurn(s, c, true) end
  end
  local p = History.points(s, "round")
  eq({#p, p[2].round, p[2].change.Blue, p[3].life.Blue}, {3, 1, -3, 34})
end)

test("handing the turn back takes the point away, and Set turn makes none", function()
  local s = game(2)
  TurnsLogic.startTurn(s, "Blue", true); eq(#s.history, 2)
  TurnsLogic.startTurn(s, "Red", false); eq(#s.history, 1)
  TurnsLogic.startTurn(s, "Blue", false); eq(#s.history, 1)
end)

test("someone who joins late starts late, and a seat that goes takes its line along", function()
  local s = game(2)
  TurnsLogic.startTurn(s, "Blue", true)
  State.addSeat(s); TurnsLogic.startTurn(s, "Red", true)
  eq({s.history[2].life.White, s.history[3].life.White, History.points(s, "turn")[3].change.White}, {nil, 40, 0})
  State.removeSeat(s, "Blue"); eq(s.history[1].life, {Red = 40})
end)

test("a game from an older save starts its graph now, and a long one keeps a limited number", function()
  local s = State.load({seats = {Red = {life = 12}, Blue = {life = 30}}, order = {"Red", "Blue"}, slots = {Red = 0, Blue = 1}, turn = "Red", round = 6})
  TurnsLogic.startTurn(s, "Blue", true)
  eq({#s.history, s.history[1].life.Red, s.history[2].round}, {2, 12, 6})
  for i = 1, 500 do TurnsLogic.startTurn(s, i % 2 == 1 and "Red" or "Blue", true) end
  eq({#s.history, #History.points(s, "turn")}, {History.MOST, History.SHOWN})
end)
