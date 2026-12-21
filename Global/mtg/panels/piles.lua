-- What lies under the piles on the community board: a frame and a name for each, and a button
-- to load those that aren't there yet.
local Kit = require("mtg.panels.kit")
local Board = require("mtg.board")
local Layout = require("mtg.layout")
local Piles = require("mtg/piles")
local PilesPanel = {}

local PART = Layout.HUB.parts.piles
local WIDTH, HEIGHT = PART[3], PART[4]

function PilesPanel.document(s)
  local d = Kit.new("piles", WIDTH, HEIGHT)
  for i, pile in ipairs(Piles.LIST) do
    local x, y = Piles.spot(i)
    local left, top = Piles.name(i)
    Kit.icon(d, "icon." .. pile.key, left, top, 26, Piles.LABEL, ({"flag", "castle", "shield", "cards"})[i], 22, "#e7dccd")
    Kit.text(d, "label." .. pile.key, left + 28, top, Piles.W, Piles.LABEL, pile.label, 20, {color = "#e7dccd", textAlign = "center"})
    Kit.box(d, "frame." .. pile.key, x, y, Piles.W, Piles.H, "#2f2620", {radius = 10, borderWidth = 3, borderColor = "#ffffff40"})
    if Piles.loading(pile.key) then
      Kit.text(d, "loading." .. pile.key, x, y, Piles.W, Piles.H, "Loading…", 22, {color = "#e7dccd", textAlign = "center"})
    elseif not s.piles[pile.key] then
      Kit.button(d, "load." .. pile.key, x + 3, y + 3, Piles.W - 6, Piles.H - 6, "Click to load", 22, {background = "#2f2620", color = "#e7dccd"},
        "Gets these cards from Scryfall")
    end
  end
  return d
end

function PilesPanel.update(s)
  local o = Board.panelObject("piles")
  if o then Kit.show(o.VisualUI, o.guid, PilesPanel.document(s), Kit.flat(WIDTH, HEIGHT, Layout.compute(s).hub.scale)) end
end

return PilesPanel
