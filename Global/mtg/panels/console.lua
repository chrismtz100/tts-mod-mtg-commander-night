-- The console on the left of the table (in the middle of a round one): clock, turn, and the host's buttons.
local Kit = require("mtg.panels.kit")
local Clocks = require("mtg.clocks")
local Board = require("mtg.board")
local Layout = require("mtg.layout")
local HEX = require("mtg.panels.seat").HEX
local Console = {}

local WIDTH, HEIGHT = 680, 330

function Console.document(s, ctx)
  local late = Clocks.isLate(s)
  local d = Kit.new("console", WIDTH, HEIGHT, {background = "#1a1512", radius = 26, borderWidth = 10, borderColor = "#6a4a34"})
  Kit.text(d, "gamelabel", 34, 22, 130, 84, "Game", 42, {color = "#b9ab98"})
  Kit.text(d, "game", 180, 22, 290, 84, Clocks.format(s.clocks.game), 76, {fontStyle = "bold"})
  Kit.text(d, "roundlabel", 480, 20, 170, 34, "Board turn", 28, {color = "#b9ab98", textAlign = "right"})
  Kit.text(d, "round", 480, 52, 170, 56, s.turn and tostring(s.round) or "–", 50, {fontStyle = "bold", textAlign = "right"})

  Kit.box(d, "dot", 34, 135, 34, 34, s.turn and HEX[s.turn] or "#00000000", {radius = 17})
  Kit.text(d, "name", 82, 112, 370, 80, s.turn and (ctx.names[s.turn] or s.turn) or "No turn yet", 48,
    {fontStyle = "bold", overflow = "hidden", textOverflow = "ellipsis"}).props.visible = not late
  Kit.box(d, "hurry", 82, 116, 372, 72, ctx.flash and "#e8352c" or "#b3140f", {radius = 8}).props.visible = late
  Kit.text(d, "hurrytext", 90, 116, 356, 72, "HURRY UP  HURRY UP", 31,
    {fontStyle = "bold", textAlign = "center", overflow = "hidden"}).props.visible = late
  Kit.text(d, "timer", 466, 112, 184, 80, Clocks.format(s.clocks.turn), 54,
    {fontStyle = "bold", textAlign = "right", color = late and "#ff8b7e" or "#ffffff"})

  Kit.button(d, "clocks", 30, 212, 196, 88, s.clocks.running and "Pause" or s.turn and "Resume" or ctx.rolling and "Rolling" or "Start", 40)
  Kit.button(d, "setturn", 236, 212, 198, 88, "Set turn", 40, nil, "Choose whose turn it is")
  Kit.button(d, "settings", 444, 212, 206, 88, "Settings", 40)
  return d
end

function Console.update(s, ctx)
  local o = Board.panelObject("console")
  if not o then return end
  local scale = Layout.compute(s).console.scale
  Kit.show(o.VisualUI, o.guid, Console.document(s, ctx), Kit.flat(WIDTH, HEIGHT, scale))
end

return Console
