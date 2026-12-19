-- The clock on the community board: game, turn, the host's buttons, and what the whole table shares.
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
local GOLD, MOON, CRATER, FLAG = "#f2cf63", "#c3cdf7", "#8f9cd6", "#e8e0d2"
local ICON, ICON_Y = 46, 244 -- of the three below the host's buttons

-- One of the host's buttons: a word and an icon beside it, on its right if `after`.
local function command(d, i, id, label, icon, after, background, help)
  local node = Kit.button(d, id, (i - 1) * STEP, 152, THIRD, 74, label, 24, {background = background}, help)
  node.props.icon = icon
  node.style.direction, node.style.align, node.style.justify = after and "row-reverse" or "row", "center", "center"
  node.parts = {icon = {style = {width = 26, height = 26, fontSize = 26, color = "#ffffff", marginLeft = 4, marginRight = 4}}}
end

local function sun(d, id, x, y) return Kit.icon(d, id, x, y, ICON, ICON, "white-balance-sunny", ICON, GOLD, "") end

-- TTS's own full moon is a plain disc, so this one has craters.
local function moon(d, id, x, y)
  local node, outer = Kit.box(d, id, x + 4, y + 4, ICON - 8, ICON - 8, MOON, {radius = (ICON - 8) / 2}), d.parent
  d.parent = id
  for i, c in ipairs({{21, 6, 10}, {7, 13, 7}, {19, 22, 8}, {27, 18, 4}}) do
    Kit.box(d, id .. ".crater" .. i, c[1], c[2], c[3], c[3], CRATER, {radius = c[3] / 2})
  end
  d.parent = outer
  return node
end

-- Half of a picture: the left half if side is 0, the right if it is 1.
local function half(d, id, x, side, draw)
  local node = Kit.box(d, id, x + side * ICON / 2, ICON_Y, ICON / 2, ICON, "#00000000", {overflow = "hidden"})
  d.parent = id
  draw(d, id .. ".icon", -side * ICON / 2, 0)
  d.parent = nil
  return node
end

-- One of the three below the host's buttons: what it is, and who has it. Left click takes it, right click gives it up.
-- icon(x), if given, draws what stands above the name.
local function shared(d, i, id, title, value, colour, help, icon)
  local x, y, h = (i - 1) * STEP, 236, HEIGHT - 236
  Kit.box(d, id .. ".box", x, y, THIRD, h, "#4a3d33", {radius = 8, borderWidth = 4, borderColor = colour or "#4a3d33"})
  Kit.text(d, id .. ".title", x + 6, y + 56, THIRD - 12, 34, title, 21, {textAlign = "center", fontStyle = "bold"})
  Kit.text(d, id .. ".value", x + 8, y + 92, THIRD - 16, 34, value, 20,
    {textAlign = "center", color = "#d3c7b5", overflow = "hidden", textOverflow = "ellipsis"})
  icon(x + (THIRD - ICON) / 2)
  local button = Kit.button(d, id, x, y, THIRD, h, "", 20, {background = "#00000000", borderWidth = 0}, help)
  button.events = {["pointer-down"] = {callback = "act"}} -- it says which button was pressed
end

function Console.document(s, ctx)
  local late = Clocks.isLate(s)
  local d = Kit.new("console", WIDTH, HEIGHT)
  local game, turn = Clocks.format(s.clocks.game), Clocks.format(s.clocks.turn)
  Kit.text(d, "game", 0, 0, 268, 74, game, #game > 7 and 50 or 56, {fontStyle = "bold"})
  Kit.text(d, "roundlabel", 270, 0, 130, 32, "Board turn", 24, {color = DIM, textAlign = "right"})
  Kit.text(d, "round", 270, 28, 130, 48, s.turn and tostring(s.round) or "–", 40, {fontStyle = "bold", textAlign = "right"})

  Kit.box(d, "dot", 0, 98, 30, 30, s.turn and HEX[s.turn] or "#00000000", {radius = 15})
  Kit.text(d, "name", 42, 84, 218, 58, s.turn and (ctx.names[s.turn] or s.turn) or "No turn yet", 36,
    {fontStyle = "bold", overflow = "hidden", textOverflow = "ellipsis"}).props.visible = not late
  Kit.box(d, "hurry", 40, 86, 218, 54, ctx.flash and "#e8352c" or "#b3140f", {radius = 8}).props.visible = late
  Kit.text(d, "hurrytext", 44, 86, 210, 54, "HURRY UP", 34,
    {fontStyle = "bold", textAlign = "center", overflow = "hidden"}).props.visible = late
  Kit.text(d, "timer", 262, 84, 138, 58, turn, #turn > 5 and 35 or 46,
    {fontStyle = "bold", textAlign = "right", color = late and "#ff8b7e" or "#ffffff"})

  if s.clocks.running then command(d, 1, "clocks", "Pause", "pause", false, Console.RED)
  elseif s.turn then command(d, 1, "clocks", "Resume", "play", false, Console.GREEN)
  else command(d, 1, "clocks", ctx.rolling and "Rolling" or "Start", "sword-cross", true, Console.GREEN) end
  Kit.button(d, "setturn", STEP, 152, THIRD, 74, "Set turn", 30, nil, "Choose whose turn it is")
  command(d, 3, "settings", "Settings", "cog", false, Console.GREY)

  local function holder(what)
    local who = s.held[what]
    return who and (ctx.names[who] or who) or "No one", who and HEX[who]
  end
  local function one(id, name, colour)
    return function(x) Kit.icon(d, id .. ".icon", x, ICON_Y, ICON, ICON, name, ICON, colour, "") end
  end
  local monarch, crown = holder("monarch")
  shared(d, 1, "monarch", "Monarch", monarch, crown, "Left-click to become the monarch, right-click for no one",
    one("monarch", "crown", GOLD))
  local first, flag = holder("initiative")
  shared(d, 2, "initiative", "Initiative", first, flag, "Left-click to take the initiative, right-click for no one",
    one("initiative", "flag", FLAG))
  local day = s.held.day
  shared(d, 3, "day", "Day/Night", day or "Neither", day == "Day" and "#f2cf63" or day == "Night" and "#7d8fd8" or nil,
    "Left-click to change between day and night, right-click for neither",
    function(x) -- all are there and all but one hidden, because an icon's colour can't be changed later
      sun(d, "day.sun", x, ICON_Y).props.visible = day == "Day"
      moon(d, "day.moon", x, ICON_Y).props.visible = day == "Night"
      half(d, "day.halfsun", x, 0, sun).props.visible = not day
      half(d, "day.halfmoon", x, 1, moon).props.visible = not day
    end)
  return d
end

function Console.update(s, ctx)
  local o = Board.panelObject("console")
  if not o then return end
  Kit.show(o.VisualUI, o.guid, Console.document(s, ctx), Kit.flat(WIDTH, HEIGHT, Layout.compute(s).hub.scale))
end

return Console
