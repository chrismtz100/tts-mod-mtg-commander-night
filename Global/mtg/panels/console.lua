-- The clock on the community board: game, turn and the host's buttons.
local Kit = require("mtg.panels.kit")
local Clocks = require("mtg.clocks")
local Board = require("mtg.board")
local Layout = require("mtg.layout")
local HEX = require("mtg.panels.seat").HEX
local Console = {}

local PART = Layout.HUB.parts.console
local WIDTH, HEIGHT = PART[3], PART[4]
local DIM = "#b9ab98"
local THIRD, STEP = 128, 136 -- three buttons side by side

Console.GREEN, Console.RED, Console.GREY = "#2f7d3b", "#a3261d", "#5d6268"
local BUTTON_Y, BUTTON_H = 250, HEIGHT - 250

-- One of the host's buttons: a word and an icon beside it, on its right if `after`.
local function command(d, i, id, label, icon, after, background, help)
  local node = Kit.button(d, id, (i - 1) * STEP, BUTTON_Y, THIRD, BUTTON_H, label, 24, {background = background}, help)
  node.props.icon = icon
  node.style.direction, node.style.align, node.style.justify = after and "row-reverse" or "row", "center", "center"
  node.parts = {icon = {style = {width = 26, height = 26, fontSize = 26, color = "#ffffff", marginLeft = 4, marginRight = 4}}}
end

function Console.document(s, ctx)
  local late = Clocks.isLate(s)
  local d = Kit.new("console", WIDTH, HEIGHT)
  local game, turn = Clocks.format(s.clocks.game), Clocks.format(s.clocks.turn)
  Kit.text(d, "game", 0, 0, 272, 116, game, #game > 7 and 62 or #game > 5 and 72 or 88, {fontStyle = "bold"})
  Kit.text(d, "roundlabel", 270, 8, 130, 32, "Board turn", 24, {color = DIM, textAlign = "right"})
  Kit.text(d, "round", 270, 42, 130, 70, s.turn and tostring(s.round) or "–", 58, {fontStyle = "bold", textAlign = "right"})

  Kit.box(d, "dot", 0, 161, 38, 38, s.turn and HEX[s.turn] or "#00000000", {radius = 19})
  Kit.text(d, "name", 50, 140, 200, 80, s.turn and (ctx.names[s.turn] or s.turn) or "No turn yet", s.turn and 38 or 32,
    {fontStyle = "bold", overflow = "hidden", textOverflow = "ellipsis"}).props.visible = not late
  Kit.box(d, "hurry", 48, 144, 202, 72, ctx.flash and "#e8352c" or "#b3140f", {radius = 8}).props.visible = late
  Kit.text(d, "hurrytext", 52, 144, 194, 72, "HURRY UP", 34,
    {fontStyle = "bold", textAlign = "center", overflow = "hidden"}).props.visible = late
  Kit.text(d, "timer", 254, 140, 146, 80, turn, #turn > 5 and 38 or 52,
    {fontStyle = "bold", textAlign = "right", color = late and "#ff8b7e" or "#ffffff"})

  if s.clocks.running then command(d, 1, "clocks", "Pause", "pause", false, Console.RED)
  elseif s.turn then command(d, 1, "clocks", "Resume", "play", false, Console.GREEN)
  else command(d, 1, "clocks", ctx.rolling and "Rolling" or "Start", "sword-cross", true, Console.GREEN) end
  Kit.button(d, "setturn", STEP, BUTTON_Y, THIRD, BUTTON_H, "Set turn", 30, nil, "Choose whose turn it is")
  command(d, 3, "settings", "Settings", "cog", false, Console.GREY)
  return d
end

function Console.update(s, ctx)
  local o = Board.panelObject("console")
  if not o then return end
  Kit.show(o.VisualUI, o.guid, Console.document(s, ctx), Kit.flat(WIDTH, HEIGHT, Layout.compute(s).hub.scale))
end

return Console
