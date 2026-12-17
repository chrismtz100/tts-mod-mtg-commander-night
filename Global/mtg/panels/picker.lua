-- Board Settings: the playmat (from the gallery, or a pasted link that the player checks in a preview
-- first) and the colour of the highlight around the board.
local Kit = require("mtg.panels.kit")
local Board = require("mtg.board")
local Mats = require("mtg.mats")
local Picker = {}

local BORDER = 5
local WIDTH, HEIGHT = 900 + 2 * BORDER, 764 + 2 * BORDER -- positions count from inside the border

Picker.COLOURS = {"#ff3b3b", "#ff8a3d", "#ffd24a", "#6be04b", "#2fe0c8", "#3da5ff", "#a66bff", "#ff5fc4"}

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
  local d = Kit.new("picker", WIDTH, HEIGHT, {background = "#241d18", radius = 16, borderWidth = BORDER, borderColor = "#6a4a34"})
  Kit.only(d.nodes.root, all)
  Kit.text(d, "title", 30, 18, 500, 50, "Board Settings", 30, {fontStyle = "bold"})
  Kit.button(d, "close", 770, 22, 100, 42, "Close", 20)
  for i, mat in ipairs(Mats.GALLERY) do
    local x, y = 30 + ((i - 1) % 4) * 214, 112 + math.floor((i - 1) / 4) * 150
    Kit.add(d, "thumb." .. mat.name, "tts.image", x, y, 198, 106, {image = mat.url, scale = "crop"}, {radius = 8})
    Kit.button(d, "mat." .. mat.name, x, y + 110, 198, 32, mat.name, 18)
  end
  Kit.text(d, "matlabel", 30, 72, 600, 34, "Playmat", 21, {fontStyle = "bold"})
  Kit.text(d, "linklabel", 30, 412, 600, 34, "Or paste a link to a picture, then press Enter", 19, {color = "#d3c7b5"})
  local input = Kit.add(d, "link." .. (tries or 0), "tts.input", 30, 450, 600, 46, {value = "", placeholder = "https://", keepValue = false},
    {fontSize = 18, background = "#1a1512", color = "#ffffff", radius = 8}, "change")
  input.parts = {input = {style = {fontSize = 18, padding = 8, background = "#1a1512", color = "#ffffff"}}}
  Kit.text(d, "hint", 30, 504, 600, 60, "Pictures are stretched to fit, so 30 wide by 16 high is best. If the\npreview stays empty, the link isn't a picture that everyone can open.", 16,
    {color = "#b9ab98"})
  d.nodes.hint.style.top, d.nodes.hint.style.height = 504, 60
  Kit.only(Kit.add(d, "preview", "tts.image", 650, 416, 220, 106, {image = "", scale = "crop"}, {background = "#1a1512", radius = 8}), linked)
  Kit.only(Kit.button(d, "use", 650, 530, 220, 40, "Use this picture", 20, {background = "#4f6f3a"}), linked)

  Kit.box(d, "line", 30, 586, 840, 2, "#4a3d33")
  Kit.text(d, "ringlabel", 30, 598, 190, 34, "Highlight color", 21, {fontStyle = "bold"})
  Kit.text(d, "ringhint", 215, 598, 480, 34, "The border around your board on your turn", 17, {color = "#b9ab98"})
  for i, hex in ipairs(Picker.COLOURS) do
    Kit.button(d, "ring." .. i, 30 + (i - 1) * 58, 640, 48, 48, " ", 18, {background = hex, radius = 24})
  end
  Kit.button(d, "ringcustom", 506, 640, 130, 48, "Custom...", 20)
  Kit.button(d, "ringreset", 648, 640, 148, 48, "Seat color", 20)
  Kit.box(d, "ringnow", 812, 640, 58, 48, "#4a3d33", {radius = 8, borderWidth = 2, borderColor = "#ffffff80"})
  Kit.button(d, "changeseat", 30, 702, 230, 42, "Change seat", 19)
  Kit.text(d, "spacehint", 280, 702, 590, 42, "Space can center on your seat: bind it once in Menu > Game Options > Game Keys.", 16, {color = "#b9ab98"})
  return d
end

-- ringOf(colour) gives the highlight colour of a seat, or nil if it is gone.
function Picker.update(choosing, tries, ringOf)
  local o = Board.panelObject("picker")
  if not o then return end
  if not next(choosing) then return Kit.hide(o.VisualUI, o.guid) end
  Kit.show(o.VisualUI, o.guid, Picker.document(choosing, tries), {space = "screen-fit", anchor = "center", width = WIDTH, height = HEIGHT})
  for colour, choice in pairs(choosing) do
    if choice.link then o.VisualUI.setProperty("preview", "image", choice.link, {player_color = colour}) end
    o.VisualUI.setStyle("ringnow", "background", ringOf(choice.seat) or "#4a3d33", {player_color = colour})
  end
end

return Picker
