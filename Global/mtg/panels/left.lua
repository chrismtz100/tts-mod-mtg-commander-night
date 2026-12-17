-- The side board on a player's left: their own counters. Poison is always the first.
local Kit = require("mtg.panels.kit")
local Board = require("mtg.board")
local State = require("mtg.state")
local LETHAL = require("mtg.panels.seat").LETHAL
local LeftPanel = {}

local WIDTH, HEIGHT, ROW = 300, 1200, 128
LeftPanel.DEADLY = 10 -- poison counters

function LeftPanel.document(s, colour)
  local counters = s.seats[colour].counters
  local d = Kit.new("left", WIDTH, HEIGHT)
  Kit.text(d, "title", 14, 12, 272, 56, "Counters", 36, {fontStyle = "bold", color = "#d3c7b5"})
  for i, c in ipairs(counters) do
    local y, deadly = 78 + (i - 1) * ROW, i == 1 and c.n >= LeftPanel.DEADLY
    Kit.box(d, "row." .. i, 10, y, 280, ROW - 10, deadly and "#5c1a15" or "#2f2620", {radius = 8})
    Kit.text(d, "cname." .. i, 24, y + 4, i > 1 and 212 or 256, 36, c.name, 26, {overflow = "hidden", textOverflow = "ellipsis", color = "#d3c7b5"})
    if i > 1 then Kit.button(d, "uncount." .. i, 250, y + 5, 34, 34, "×", 26, {radius = 6, background = "#00000000"}, "Remove this counter") end
    Kit.button(d, "count." .. i .. ".-1", 18, y + 44, 72, 66, "−", 44)
    Kit.text(d, "cn." .. i, 92, y + 44, 116, 66, tostring(c.n), #tostring(c.n) > 3 and 34 or 50,
      {textAlign = "center", fontStyle = "bold", color = deadly and LETHAL or "#ffffff"})
    Kit.button(d, "count." .. i .. ".1", 210, y + 44, 72, 66, "+", 44)
  end
  Kit.button(d, "counters", 10, 78 + #counters * ROW, 280, 74, "+ Add counter", 32, nil, "Counters for you or for a card, or with your own name")
  return d
end

function LeftPanel.update(s, colour)
  local o = Board.sideObject("left", colour)
  if o then Kit.show(o.VisualUI, o.guid, LeftPanel.document(s, colour), Kit.flat(WIDTH, HEIGHT)) end
end

return LeftPanel
