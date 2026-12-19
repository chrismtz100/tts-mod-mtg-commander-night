local Kit = require("mtg.panels.kit")
local Console = require("mtg.panels.console")
local Settings = require("mtg.panels.settings")
local LifePanel = require("mtg.panels.life")
local State = require("mtg.state")
local Clocks = require("mtg.clocks")

local function game(n)
  local s = State.new()
  for i = 1, n do State.addSeat(s) end
  return s
end
local ctx = {names = {Red = "Sam"}, host = "Blue"}
local function console(s) return Console.document(s, ctx).nodes end
local function settings(s) return Settings.document(s, ctx).nodes end

test("the clock button says what it will do", function()
  local s = game(2)
  eq(console(s).clocks.props.label, "Start")
  Clocks.startTurn(s, "Red", false); Clocks.setRunning(s, true)
  eq(console(s).clocks.props.label, "Pause")
  Clocks.setRunning(s, false)
  eq(console(s).clocks.props.label, "Resume")
end)

test("the host's buttons have a colour and an icon for what they do", function()
  local s = game(2)
  local function look() local b = console(s).clocks; return {b.props.icon, b.style.background, b.style.direction} end
  eq(look(), {"sword-cross", Console.GREEN, "row-reverse"}) -- the swords are to the right of the word
  Clocks.startTurn(s, "Red", false); Clocks.setRunning(s, true)
  eq(look(), {"pause", Console.RED, "row"})
  Clocks.setRunning(s, false)
  eq(look(), {"play", Console.GREEN, "row"})
  local settings = console(s).settings
  eq({settings.props.icon, settings.style.background}, {"cog", Console.GREY})
end)

test("the monarch has a crown, the initiative a flag, and day and night a sun, a moon or half of each", function()
  local s = game(2)
  local function shown()
    local n, out = console(s), {}
    for _, id in ipairs({"day.sun", "day.moon", "day.halfsun", "day.halfmoon"}) do if n[id].props.visible then out[#out + 1] = id end end
    return out
  end
  eq({console(s)["monarch.icon"].props.icon, console(s)["initiative.icon"].props.icon}, {"crown", "flag"})
  eq(shown(), {"day.halfsun", "day.halfmoon"})
  State.turnDay(s); eq({s.held.day, shown()}, {"Day", {"day.sun"}})
  State.turnDay(s); eq({s.held.day, shown()}, {"Night", {"day.moon"}})
end)

test("changing between day and night never draws the whole console again", function()
  local s = game(2)
  local before = Console.document(s, ctx)
  State.turnDay(s)
  eq(Kit.diff(before, Console.document(s, ctx)) ~= nil, true)
end)

test("the console shows the game clock and whose turn it is", function()
  local s = game(2)
  Clocks.startTurn(s, "Red", false); Clocks.setRunning(s, true); Clocks.advance(s, 3700)
  Clocks.startTurn(s, "Red", false); Clocks.advance(s, 5)
  local n = console(s)
  eq(n.game.props.text, "1:01:45"); eq(n.name.props.text, "Sam"); eq(n.timer.props.text, "0:05")
end)

test("the console hurries with the time still shown", function()
  local s = game(2)
  Clocks.setAlarm(s, true, 1); Clocks.startTurn(s, "Red", false); Clocks.setRunning(s, true); Clocks.advance(s, 60)
  local n = console(s)
  eq(n.hurrytext.props.visible, true); eq(n.name.props.visible, false); eq(n.timer.props.text, "1:00")
  Clocks.startTurn(s, "Blue", true)
  n = console(s)
  eq(n.hurrytext.props.visible, false); eq(n.name.props.visible, true)
end)

test("a tick changes only a few things on the console", function()
  local s = game(2)
  Clocks.startTurn(s, "Red", false); Clocks.setRunning(s, true)
  local before = Console.document(s, ctx)
  Clocks.advance(s, 1)
  eq(#Kit.diff(before, Console.document(s, ctx)), 2)
end)

test("only the host's colour can see the settings", function()
  eq(settings(game(2)).root.props.visibleTo, "Blue")
end)

test("settings show the current choices", function()
  local s = game(3)
  Clocks.setAlarm(s, true, 12)
  local n = settings(s)
  eq(n.players.props.text, "3"); eq(n.minutes.props.text, "12 min")
  eq(n["shape.rect"].style.background, Settings.ON); eq(n["shape.round"].style.background, Settings.OFF)
  eq(n["alarm.on"].style.background, Settings.ON); eq(n["startlife.40"].style.background, Settings.ON)
  eq(n["startlife.20"].style.background, Settings.OFF)
end)

test("panel names are ones TTS accepts", function()
  for _, nodes in ipairs({console(game(8)), settings(game(8)), LifePanel.document(game(8), "Red", ctx).nodes}) do
    for id in pairs(nodes) do if not id:match("^[%w%._%-]+$") then error("bad name " .. id) end end
  end
end)

test("the life panel shows that seat's life and name", function()
  local s = game(3)
  State.setLife(s, "Red", -5)
  local n = LifePanel.document(s, "Red", ctx).nodes
  eq(n.life.props.text, "-5"); eq(n.name.props.text, "Sam")
  eq({n.life.props.visible, n.skull.props.visible}, {false, true}) -- out of the game
  State.setLife(s, "Red", 5)
  n = LifePanel.document(s, "Red", ctx).nodes
  eq({n.life.props.visible, n.skull.props.visible}, {true, false})
end)

test("choosing a seat to remove lists empty seats first", function()
  local s = game(4)
  local n = Settings.document(s, {names = {Red = "Sam"}, host = "Blue", removing = true}).nodes
  local function place(c) local b = n["remove." .. c].style return b.top * 10 + b.left end
  for _, c in ipairs({"Blue", "White", "Green"}) do eq(place(c) < place("Red"), true) end
  eq(n["remove.Red"].props.label:find("Sam") ~= nil, true); eq(n.players, nil)
end)

test("a scaled document keeps its proportions", function()
  local d = Kit.scale({nodes = {a = {style = {left = 10, width = 100, fontSize = 20, color = "#fff"}}}}, 0.5)
  eq(d.nodes.a.style, {left = 5, width = 50, fontSize = 10, color = "#fff"})
end)
