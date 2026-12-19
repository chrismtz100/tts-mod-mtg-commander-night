-- The Counters window: for the player (from + Add on their board) or for a card (from Other on the community
-- board). Only the people who opened it see it, each with what they opened it for.
local Kit = require("mtg.panels.kit")
local Board = require("mtg.board")
local Marker = require("mtg.marker")
local CountersPanel = {}

CountersPanel.PLAYER = {"Energy", "Experience", "Rad", "Tickets", "The Ring", "Speed", "City's blessing", "Storm", "Treasure", "Cards drawn"}

local BORDER = 5
local WIDTH, HEIGHT = 680 + 2 * BORDER, 400 + 2 * BORDER -- positions count from inside the border
local DIM = "#d3c7b5"

-- windows = {[colour of the person choosing] = {card = true if it is for a card}}; tries: names used so far. A box
-- keeps its text while focused, so each use gets a new one.
function CountersPanel.document(windows, tries)
  local open, sorts = {}, {player = {}, card = {}}
  for _, c in ipairs(Kit.VIEWERS) do
    if windows[c] then
      open[#open + 1] = c
      local list = windows[c].card and sorts.card or sorts.player
      list[#list + 1] = c
    end
  end
  local d = Kit.new("counters", WIDTH, HEIGHT, {background = "#241d18", radius = 16, borderWidth = BORDER, borderColor = "#6a4a34"})
  Kit.only(d.nodes.root, open)
  Kit.button(d, "countersclose", 550, 22, 100, 42, "Close", 20)
  local function grid(names, id, viewers)
    for i, name in ipairs(names) do
      Kit.only(Kit.button(d, id .. "." .. i, 30 + ((i - 1) % 4) * 157, 112 + math.floor((i - 1) / 4) * 48, 149, 42, name, 19), viewers)
    end
  end
  Kit.only(Kit.text(d, "playertitle", 30, 18, 500, 50, "Add a counter to your board", 28, {fontStyle = "bold"}), sorts.player)
  Kit.only(Kit.text(d, "cardtitle", 30, 18, 500, 50, "A counter for a card", 28, {fontStyle = "bold"}), sorts.card)
  Kit.only(Kit.text(d, "playerlabel", 30, 72, 620, 30, "For you, the player. Everyone can see them on the community board.", 18, {color = DIM}), sorts.player)
  Kit.only(Kit.text(d, "cardlabel", 30, 72, 620, 30, "A small marker. It lands on your mat, and you drop it on the card.", 18, {color = DIM}), sorts.card)
  grid(CountersPanel.PLAYER, "forplayer", sorts.player)
  grid(Marker.MORE, "forcard", sorts.card)
  Kit.text(d, "ownlabel", 30, 306, 620, 28, "Any other name", 18, {color = DIM})
  local input = Kit.add(d, "ownname." .. (tries or 0), "tts.input", 30, 338, 300, 42, {value = "", placeholder = "Type a name", keepValue = false},
    {fontSize = 18, background = "#1a1512", color = "#ffffff", radius = 8}, "change")
  input.parts = {input = {style = {fontSize = 18, padding = 8, background = "#1a1512", color = "#ffffff"}}}
  local green = {background = "#4f6f3a"}
  Kit.only(Kit.button(d, "ownplayer", 344, 338, 149, 42, "Add it", 19, green), sorts.player)
  Kit.only(Kit.button(d, "owncard", 344, 338, 149, 42, "With a number", 19, green), sorts.card)
  Kit.only(Kit.button(d, "ownword", 501, 338, 149, 42, "Only the name", 19, green), sorts.card)
  return d
end

function CountersPanel.update(windows, tries)
  local o = Board.panelObject("counters")
  if not o then return end
  if not next(windows) then return Kit.hide(o.VisualUI, o.guid) end
  Kit.show(o.VisualUI, o.guid, CountersPanel.document(windows, tries), {space = "screen-fit", anchor = "center", width = WIDTH, height = HEIGHT})
end

return CountersPanel
