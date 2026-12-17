-- The playmat picker: the gallery, or a pasted link that the player checks in a preview first.
local Kit = require("mtg.panels.kit")
local Board = require("mtg.board")
local Mats = require("mtg.mats")
local Picker = {}

local WIDTH, HEIGHT = 900, 600

-- choosing = {[colour of the person choosing] = {seat = colour, link = checked link or nil}}
-- tries: how many links have been entered. A box keeps its text while focused, so each try gets a new one.
function Picker.document(choosing, tries)
  local all, linked = {}, {}
  for _, c in ipairs(Kit.VIEWERS) do
    if choosing[c] then
      all[#all + 1] = c
      if choosing[c].link then linked[#linked + 1] = c end
    end
  end
  local d = Kit.new("picker", WIDTH, HEIGHT, {background = "#1b2322", radius = 16, borderWidth = 5, borderColor = "#6a4a34"})
  Kit.only(d.nodes.root, all)
  Kit.text(d, "title", 30, 18, 500, 50, "Choose a playmat", 30, {fontStyle = "bold"})
  Kit.button(d, "close", 770, 22, 100, 42, "Close", 20)
  for i, mat in ipairs(Mats.GALLERY) do
    local x, y = 30 + ((i - 1) % 4) * 214, 84 + math.floor((i - 1) / 4) * 150
    Kit.add(d, "thumb." .. mat.name, "tts.image", x, y, 198, 106, {image = mat.url, scale = "crop"}, {radius = 8})
    Kit.button(d, "mat." .. mat.name, x, y + 110, 198, 32, mat.name, 18)
  end
  Kit.text(d, "linklabel", 30, 392, 600, 34, "Or paste a link to a picture, then press Enter", 19, {color = "#c9c7bb"})
  local input = Kit.add(d, "link." .. (tries or 0), "tts.input", 30, 430, 600, 46, {value = "", placeholder = "https://", keepValue = false},
    {fontSize = 18, background = "#111617", color = "#ffffff", radius = 8}, "change")
  input.parts = {input = {style = {fontSize = 18, padding = 8, background = "#111617", color = "#ffffff"}}}
  Kit.text(d, "hint", 30, 486, 600, 60, "Pictures 30 wide by 16 high fit best. If the preview stays empty,\nthe link isn't a picture that everyone can open.", 16,
    {color = "#a9aca3"})
  d.nodes.hint.style.top, d.nodes.hint.style.height = 486, 60
  Kit.only(Kit.add(d, "preview", "tts.image", 650, 398, 220, 118, {image = "", scale = "crop"}, {background = "#111617", radius = 8}), linked)
  Kit.only(Kit.button(d, "use", 650, 526, 220, 44, "Use this picture", 20, {background = "#2f6f5b"}), linked)
  return d
end

function Picker.update(choosing, tries)
  local o = Board.panelObject("picker")
  if not o then return end
  if not next(choosing) then return Kit.hide(o.VisualUI, o.guid) end
  Kit.show(o.VisualUI, o.guid, Picker.document(choosing, tries), {space = "screen-fit", anchor = "center", width = WIDTH, height = HEIGHT})
  for colour, choice in pairs(choosing) do
    if choice.link then o.VisualUI.setProperty("preview", "image", choice.link, {player_color = colour}) end
  end
end

return Picker
