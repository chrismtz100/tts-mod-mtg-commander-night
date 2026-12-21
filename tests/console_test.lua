local Kit = require("mtg.panels.kit")
local Console = require("mtg.panels.console")
local Settings = require("mtg.panels.settings")
local LifePanel = require("mtg.panels.life")
local State = require("mtg.state")
local TurnsLogic = require("mtg/turns")

local function game(n)
  local s = State.new()
  for i = 1, n do State.addSeat(s) end
  return s
end
local ctx = {names = {Red = "Sam"}, host = "Blue"}
local function console(s) return Console.document(s, ctx).nodes end
local function settings(s) return Settings.document(s, ctx).nodes end

test("Start gives way to a nudge and the active player", function()
  local s = game(2)
  eq(console(s).start.props.label, "Start")
  TurnsLogic.startTurn(s, "Red")
  eq(console(s).name.props.text, "Sam")
  eq(console(s).nudge.props.icon, "bell")
  eq(settings(s).clocks, nil)
end)

test("a tick changes only a few things on the console", function()
  local s = game(2)
  TurnsLogic.startTurn(s, "Red", false)
  local before = Console.document(s, ctx)
  TurnsLogic.advance(s, 1)
  eq(#Kit.diff(before, Console.document(s, ctx)), 0)
end)

test("only the host's colour can see the settings", function()
  eq(settings(game(2)).root.props.visibleTo, "Blue")
end)

test("settings show the current choices", function()
  local s = game(3)
  TurnsLogic.setAlarm(s, true, 12)
  local n = settings(s)
  eq(n.players.props.text, "3"); eq(n.minutes.props.text, "12 min")
  eq(n["shape.rect"].style.background, Settings.ON); eq(n["shape.round"].style.background, Settings.OFF)
  eq(n["alarm.on"].style.background, Settings.ON); eq(n["startlife.40"].style.background, Settings.ON)
  eq(n["startlife.20"].style.background, Settings.OFF)
end)

test("every background has its pictures in the repository, and the settings offer them all", function()
  local View = require("mtg.view")
  local n = settings(game(2))
  eq(#View.BACKGROUNDS, 5)
  for _, b in ipairs(View.BACKGROUNDS) do
    eq(n["background." .. b.key].props.label, b.name)
    eq(n["backgroundthumb." .. b.key].props.image, b.thumb)
    for _, url in ipairs({b.url, b.thumb}) do
      local file = io.open("assets/" .. url:match("/main/assets/(.+)$"), "rb")
      if not file then error("no file for " .. url) end
      file:close()
    end
  end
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

test("a scaled document's icons shrink with it", function()
  local d = Kit.scale({nodes = {a = {style = {}, parts = {icon = {style = {width = 18, height = 18, fontSize = 18, marginLeft = 6}}}}}}, 0.5)
  eq(d.nodes.a.parts.icon.style, {width = 9, height = 9, fontSize = 9, marginLeft = 3})
end)
