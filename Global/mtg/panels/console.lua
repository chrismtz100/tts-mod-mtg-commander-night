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

-- One of the three below the host's buttons: what it is, and who has it. Left click takes it, right click gives it up.
local function shared(d, i, id, title, value, colour, help)
  local x, y, h = (i - 1) * STEP, 236, HEIGHT - 236
  Kit.box(d, id .. ".box", x, y, THIRD, h, "#4a3d33", {radius = 8, borderWidth = 4, borderColor = colour or "#4a3d33"})
  Kit.text(d, id .. ".title", x + 6, y + 30, THIRD - 12, 34, title, 21, {textAlign = "center", fontStyle = "bold"})
  Kit.text(d, id .. ".value", x + 8, y + 68, THIRD - 16, 34, value, 20,
    {textAlign = "center", color = "#d3c7b5", overflow = "hidden", textOverflow = "ellipsis"})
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

  Kit.button(d, "clocks", 0, 152, THIRD, 74, s.clocks.running and "Pause" or s.turn and "Resume" or ctx.rolling and "Rolling" or "Start", 30)
  Kit.button(d, "setturn", STEP, 152, THIRD, 74, "Set turn", 30, nil, "Choose whose turn it is")
  Kit.button(d, "settings", 2 * STEP, 152, THIRD, 74, "Settings", 30)

  local function holder(what)
    local who = s.held[what]
    return who and (ctx.names[who] or who) or "No one", who and HEX[who]
  end
  local monarch, crown = holder("monarch")
  shared(d, 1, "monarch", "Monarch", monarch, crown, "Left-click to become the monarch, right-click for no one")
  local first, flag = holder("initiative")
  shared(d, 2, "initiative", "Initiative", first, flag, "Left-click to take the initiative, right-click for no one")
  local day = s.held.day
  shared(d, 3, "day", "Day/Night", day or "Neither", day == "Day" and "#f2cf63" or day == "Night" and "#7d8fd8" or nil,
    "Left-click to change between day and night, right-click for neither")
  return d
end

function Console.update(s, ctx)
  local o = Board.panelObject("console")
  if not o then return end
  Kit.show(o.VisualUI, o.guid, Console.document(s, ctx), Kit.flat(WIDTH, HEIGHT, Layout.compute(s).hub.scale))
end

return Console
