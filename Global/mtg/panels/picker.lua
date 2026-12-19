-- Board Settings, in tabs: the playmat (from the gallery, or a pasted link that the player checks in a preview
-- first), the colour of the highlight around the board, and a way to change seat.
local Kit = require("mtg.panels.kit")
local Board = require("mtg.board")
local Mats = require("mtg.mats")
local Picker = {}

local BORDER = 5
local WIDTH = 900 + 2 * BORDER -- positions count from inside the border
local PAGE_TOP, FOOT = 158, 24 -- where a tab's page starts, and the room left below it

Picker.COLOURS = {"#ff3b3b", "#ff8a3d", "#ffd24a", "#6be04b", "#2fe0c8", "#3da5ff", "#a66bff", "#ff5fc4"}
Picker.TABS = {{key = "mat", label = "Playmat"}, {key = "ring", label = "Highlight"}, {key = "cards", label = "Cards"}, {key = "seat", label = "Seat"}}
local TAB_ON = "#6a4a34"

function Picker.isTab(key)
  for _, t in ipairs(Picker.TABS) do if t.key == key then return true end end
  return false
end

-- Each page draws inside its own box, from its top left corner, and returns its height.
local pages = {}

-- The gallery, PER_PAGE mats at a time: COLS across, each a picture with its name below it.
Picker.PER_PAGE, Picker.COLS = 10, 5
local THUMB_W, THUMB_H, GAP = 156, 91, 15
local CELL_H = THUMB_H + 4 + 28 + 14
local PICKED = "#ffd24a"

function Picker.pageCount() return math.ceil(#Mats.GALLERY / Picker.PER_PAGE) end

-- The gallery page with this seat's mat on it, or the first for a link.
function Picker.pageOf(mat, colour)
  local m = Mats.entry(mat, colour)
  for i, g in ipairs(Mats.GALLERY) do if g == m then return math.ceil(i / Picker.PER_PAGE) end end
  return 1
end

-- viewers: {[page number] = colours on that page}; picked: {[gallery key] = colours whose seat uses it}
local function gallery(d, viewers, picked)
  for p = 1, Picker.pageCount() do
    Kit.only(Kit.box(d, "gallery." .. p, 0, 0, 840, 2 * CELL_H + 48), viewers[p] or {})
    d.parent = "gallery." .. p
    for n = 1, Picker.PER_PAGE do
      local i = (p - 1) * Picker.PER_PAGE + n
      local mat = Mats.GALLERY[i]
      if not mat then break end
      local x, y = ((n - 1) % Picker.COLS) * (THUMB_W + GAP), math.floor((n - 1) / Picker.COLS) * CELL_H
      Kit.only(Kit.box(d, "picked." .. mat.key, x - 4, y - 4, THUMB_W + 8, THUMB_H + 8, PICKED, {radius = 10}), picked[mat.key] or {})
      Kit.add(d, "thumb." .. mat.key, "tts.image", x, y, THUMB_W, THUMB_H, {image = mat.thumb, scale = "crop"}, {radius = 8})
      Kit.button(d, "mat." .. mat.key, x, y + THUMB_H + 4, THUMB_W, 28, mat.name, 13, nil, mat.name .. ", art by " .. mat.artist)
    end
    local y = 2 * CELL_H
    Kit.button(d, "matpage.prev." .. p, 0, y, 120, 40, "< Back", 18)
    Kit.text(d, "matpage." .. p, 130, y, 580, 40, "Page " .. p .. " of " .. Picker.pageCount() ..
      "  ·  official Magic art by Wizards of the Coast", 16, {color = "#b9ab98", textAlign = "center"})
    Kit.button(d, "matpage.next." .. p, 720, y, 120, 40, "Next >", 18)
    d.parent = "page.mat"
  end
  return 2 * CELL_H + 48
end

function pages.mat(d, tries, linked, viewers, picked)
  local top = gallery(d, viewers or {}, picked or {}) + 14
  Kit.text(d, "linklabel", 0, top, 600, 34, "Or paste a link to a picture, then press Enter", 19, {color = "#d3c7b5"})
  local input = Kit.add(d, "link." .. (tries or 0), "tts.input", 0, top + 38, 600, 46, {value = "", placeholder = "https://", keepValue = false},
    {fontSize = 18, background = "#1a1512", color = "#ffffff", radius = 8}, "change")
  input.parts = {input = {style = {fontSize = 18, padding = 8, background = "#1a1512", color = "#ffffff"}}}
  local hint = Kit.text(d, "hint", 0, top + 92, 600, 60, "Pictures are stretched to fit, so 12 wide by 7 high is best. If the\n" ..
    "preview stays empty, the link isn't a picture that everyone can open.", 16, {color = "#b9ab98"})
  hint.style.top, hint.style.height = top + 92, 60
  Kit.only(Kit.add(d, "preview", "tts.image", 620, top + 4, 220, 106, {image = "", scale = "crop"}, {background = "#1a1512", radius = 8}), linked)
  Kit.only(Kit.button(d, "use", 620, top + 118, 220, 40, "Use this picture", 20, {background = "#4f6f3a"}), linked)
  return top + 158
end

function pages.ring(d)
  Kit.text(d, "ringhint", 0, 0, 840, 34, "The border around your board on your turn", 18, {color = "#b9ab98"})
  for i, hex in ipairs(Picker.COLOURS) do
    Kit.button(d, "ring." .. i, (i - 1) * 58, 46, 48, 48, " ", 18, {background = hex, radius = 24})
  end
  Kit.button(d, "ringcustom", 476, 46, 130, 48, "Custom...", 20)
  Kit.button(d, "ringreset", 618, 46, 148, 48, "Seat color", 20)
  Kit.box(d, "ringnow", 782, 46, 58, 48, "#4a3d33", {radius = 8, borderWidth = 2, borderColor = "#ffffff80"})
  return 94
end

-- on, off: those whose board shows the controls on its cards, and those whose board doesn't.
function pages.cards(d, _, _, _, _, on, off)
  Kit.only(Kit.button(d, "overlay.off", 0, 0, 230, 46, "Overlay: on", 20, {background = "#4f6f3a"}), on)
  Kit.only(Kit.button(d, "overlay.on", 0, 0, 230, 46, "Overlay: off", 20), off)
  Kit.text(d, "overlayhint", 250, 0, 590, 46, "The numbers, counters and buttons on the cards on this board.", 18, {color = "#b9ab98"})
  Kit.text(d, "overlayhint2", 0, 58, 840, 34, "Off hides them for everyone. Nothing is lost: turn it on and they are back.", 16, {color = "#b9ab98"})
  return 92
end

function pages.seat(d)
  Kit.button(d, "changeseat", 0, 0, 230, 46, "Change seat", 20)
  Kit.text(d, "seathint", 250, 0, 590, 46, "Swap places before the game starts, watch, or be Game Master.", 18, {color = "#b9ab98"})
  Kit.text(d, "spacehint", 0, 58, 840, 34, "Space can center on your seat: bind it once in Menu > Game Options > Game Keys.", 16, {color = "#b9ab98"})
  return 92
end

-- choosing = {[colour of the person choosing] = {seat = colour, tab = key or nil, page = gallery page or nil,
-- link = checked link or nil}}
-- tries: how many links have been entered. A box keeps its text while focused, so each try gets a new one.
-- matOf(seat) gives a seat's mat setting, to mark the one it uses; without it nothing is marked.
-- overlayOf(seat) tells whether its cards show their controls; without it they do.
-- Everyone choosing shares one window: each sees the tab they are on, and it is as tall as the tallest tab in use.
function Picker.document(choosing, tries, matOf, overlayOf)
  local with, without = {}, {}
  local all, linked, on, tabOf, viewers, picked = {}, {}, {}, {}, {}, {}
  for _, t in ipairs(Picker.TABS) do on[t.key] = {} end
  for _, c in ipairs(Kit.VIEWERS) do
    local choice = choosing[c]
    if choice then
      all[#all + 1] = c
      if choice.link then linked[#linked + 1] = c end
      tabOf[c] = Picker.isTab(choice.tab) and choice.tab or "mat"
      local list = on[tabOf[c]]
      list[#list + 1] = c
      local page = math.max(1, math.min(Picker.pageCount(), tonumber(choice.page) or 1))
      viewers[page] = viewers[page] or {}
      table.insert(viewers[page], c)
      local whose = overlayOf and not overlayOf(choice.seat) and without or with
      whose[#whose + 1] = c
      local m = matOf and Mats.entry(matOf(choice.seat) or "", choice.seat)
      if m then picked[m.key] = picked[m.key] or {}; table.insert(picked[m.key], c) end
    end
  end
  local d = Kit.new("picker", WIDTH, 0, {background = "#241d18", radius = 16, borderWidth = BORDER, borderColor = "#6a4a34"})
  Kit.only(d.nodes.root, all)
  Kit.text(d, "title", 30, 18, 500, 50, "Board Settings", 30, {fontStyle = "bold"})
  Kit.button(d, "close", 770, 22, 100, 42, "Close", 20)

  local tallest = 0
  for i, t in ipairs(Picker.TABS) do
    local x, others = 30 + (i - 1) * 210, {}
    for _, c in ipairs(all) do if tabOf[c] ~= t.key then others[#others + 1] = c end end
    Kit.only(Kit.button(d, "tab." .. t.key, x, 80, 200, 50, t.label, 22), others)
    Kit.only(Kit.button(d, "tab." .. t.key .. ".on", x, 80, 200, 50, t.label, 22, {background = TAB_ON, fontStyle = "bold"}), on[t.key])
  end
  Kit.box(d, "line", 30, 142, 840, 2, "#4a3d33")
  for _, t in ipairs(Picker.TABS) do
    local page = Kit.only(Kit.box(d, "page." .. t.key, 30, PAGE_TOP, 840, 0), on[t.key])
    d.parent = "page." .. t.key
    page.style.height = pages[t.key](d, tries, linked, viewers, picked, with, without)
    d.parent = nil
    if on[t.key][1] then tallest = math.max(tallest, page.style.height) end
  end
  d.nodes.root.style.height = PAGE_TOP + tallest + FOOT + 2 * BORDER
  return d
end

-- ringOf(colour) gives the highlight colour of a seat, or nil if it is gone; matOf and overlayOf are as for document.
function Picker.update(choosing, tries, ringOf, matOf, overlayOf)
  local o = Board.panelObject("picker")
  if not o then return end
  if not next(choosing) then return Kit.hide(o.VisualUI, o.guid) end
  local d = Picker.document(choosing, tries, matOf, overlayOf)
  Kit.show(o.VisualUI, o.guid, d, {space = "screen-fit", anchor = "center", width = WIDTH, height = d.nodes.root.style.height})
  for colour, choice in pairs(choosing) do
    if choice.link then o.VisualUI.setProperty("preview", "image", choice.link, {player_color = colour}) end
    o.VisualUI.setStyle("ringnow", "background", ringOf(choice.seat) or "#4a3d33", {player_color = colour})
  end
end

return Picker
