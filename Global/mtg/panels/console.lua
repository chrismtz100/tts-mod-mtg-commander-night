-- Turn controls and shared tools.
local Kit = require("mtg.panels.kit")
local TurnsLogic = require("mtg/turns")
local Board = require("mtg.board")
local Layout = require("mtg.layout")
local HEX = require("mtg.panels.seat").HEX
local Console = {}

local PART = Layout.HUB.parts.console
local WIDTH, HEIGHT = PART[3], PART[4]
local function command(d, i, id, label, icon, background)
  local node = Kit.button(d, id, 396 + (i - 1) * 180, 26, 172, 122, label, 26, {background = background or "#4a3d33"})
  node.props.icon = icon
  node.style.direction, node.style.align, node.style.justify = "column", "center", "center"
end

function Console.document(s, ctx)
  local d = Kit.new("console", WIDTH, HEIGHT)
  local late = TurnsLogic.isLate(s)
  Kit.icon(d, "turnicon", 0, 20, 36, 40, "rotate-right", 28, "#e7dccd")
  Kit.text(d, "round", 44, 20, 340, 40, "Board turn " .. s.round, 26)
  Kit.box(d, "dot", 0, 93, 34, 34, s.turn and HEX[s.turn] or "#00000000", {radius = 17})
  Kit.text(d, "name", 48, 70, 330, 80, s.turn and (ctx.names[s.turn] or s.turn) or "No turn yet", 38,
    {fontStyle = "bold", overflow = "hidden", textOverflow = "ellipsis", color = late and "#ff8b7e" or "#ffffff"})
  if s.turn then command(d, 1, "nudge", "Nudge player", "bell", "#2f7d3b")
  else command(d, 1, "start", ctx.rolling and "Rolling" or "Start", "sword-cross", "#2f7d3b") end
  command(d, 2, "setturn", "Set turn", "rotate-right")
  command(d, 3, "graphs", "Graphs", "chart-line")
  command(d, 4, "settings", "Settings", "cog", "#5d6268")
  return d
end

function Console.update(s, ctx)
  local o = Board.panelObject("console")
  if not o then return end
  Kit.show(o.VisualUI, o.guid, Console.document(s, ctx), Kit.flat(WIDTH, HEIGHT, Layout.compute(s).hub.scale))
end

return Console
