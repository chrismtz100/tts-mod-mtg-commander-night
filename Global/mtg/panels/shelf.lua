-- What lies under the counters on the community board: their places, and a button for other kinds.
local Kit = require("mtg.panels.kit")
local Board = require("mtg.board")
local Layout = require("mtg.layout")
local Stock = require("mtg/stock")
local Shelf = {}

local PART = Layout.HUB.parts.shelf
local WIDTH, HEIGHT = PART[3], PART[4]

function Shelf.document()
  local d = Kit.new("shelf", WIDTH, HEIGHT)
  for group, label in ipairs({"Counters", "Keyword counters"}) do
    local x = (group - 1) * (Stock.GROUP_W + Stock.GAP)
    Kit.icon(d, "icon." .. group, x, 0, 30, Stock.LABEL, group == 1 and "counter" or "tag", 24, "#e7dccd")
    Kit.text(d, "label." .. group, x + 36, 0, 250, Stock.LABEL, label, 24, {color = "#e7dccd"})
    for i = 1, 16 do
      local left, top, w, h = Stock.tile(group, i)
      if i < 16 then Kit.box(d, "tile." .. group .. "." .. i, left, top, w, h, "#2f2620", {radius = 8})
      else Kit.button(d, "othercounter." .. group, left, top, w, h, "Other…", 23, nil, "More kinds, or any name you type") end
    end
  end
  return d
end

function Shelf.update(s)
  local o = Board.panelObject("shelf")
  if o then Kit.show(o.VisualUI, o.guid, Shelf.document(), Kit.flat(WIDTH, HEIGHT, Layout.compute(s).hub.scale)) end
end

return Shelf
