-- The Counters window. Only the people who opened it see it.
local Kit = require("mtg.panels.kit")
local Board = require("mtg.board")
local Marker = require("mtg.marker")
local CountersPanel = {}

CountersPanel.PLAYER = {"Energy", "Experience", "Rad", "Storm", "Treasure", "Tickets", "Mana", "Cards drawn"}

local BORDER = 5
local WIDTH, HEIGHT = 680 + 2 * BORDER, 490 + 2 * BORDER -- positions count from inside the border
local DIM = "#d3c7b5"

-- windows = {[colour of the person choosing] = anything}; tries: names used so far. A box keeps its
-- text while focused, so each use gets a new one.
function CountersPanel.document(windows, tries)
  local open = {}
  for _, c in ipairs(Kit.VIEWERS) do if windows[c] then open[#open + 1] = c end end
  local d = Kit.new("counters", WIDTH, HEIGHT, {background = "#241d18", radius = 16, borderWidth = BORDER, borderColor = "#6a4a34"})
  Kit.only(d.nodes.root, open)
  Kit.text(d, "title", 30, 18, 400, 50, "Add a counter", 30, {fontStyle = "bold"})
  Kit.button(d, "countersclose", 550, 22, 100, 42, "Close", 20)
  local function grid(y, names, id, colour)
    for i, name in ipairs(names) do
      Kit.button(d, id .. "." .. i, 30 + ((i - 1) % 4) * 157, y + math.floor((i - 1) / 4) * 48, 149, 42, name, 19, {background = colour(i)})
    end
  end
  Kit.text(d, "playerlabel", 30, 76, 620, 30, "On your board", 19, {color = DIM})
  grid(108, CountersPanel.PLAYER, "forplayer", function() return "#4a3d33" end)
  local kinds = {}
  for i, kind in ipairs(Marker.KINDS) do kinds[i] = kind[1] end
  Kit.text(d, "cardlabel", 30, 210, 620, 30, "On a card: a small marker you can drop on it", 19, {color = DIM})
  grid(242, kinds, "forcard", function(i) return Marker.KINDS[i][2] end)
  Kit.text(d, "ownlabel", 30, 392, 620, 30, "Your own", 19, {color = DIM})
  local input = Kit.add(d, "ownname." .. (tries or 0), "tts.input", 30, 420, 300, 42, {value = "", placeholder = "Any name", keepValue = false},
    {fontSize = 18, background = "#1a1512", color = "#ffffff", radius = 8}, "change")
  input.parts = {input = {style = {fontSize = 18, padding = 8, background = "#1a1512", color = "#ffffff"}}}
  Kit.button(d, "ownplayer", 344, 420, 149, 42, "On my board", 19, {background = "#4f6f3a"})
  Kit.button(d, "owncard", 501, 420, 149, 42, "On a card", 19, {background = "#4f6f3a"})
  return d
end

function CountersPanel.update(windows, tries)
  local o = Board.panelObject("counters")
  if not o then return end
  if not next(windows) then return Kit.hide(o.VisualUI, o.guid) end
  Kit.show(o.VisualUI, o.guid, CountersPanel.document(windows, tries), {space = "screen-fit", anchor = "center", width = WIDTH, height = HEIGHT})
end

return CountersPanel
