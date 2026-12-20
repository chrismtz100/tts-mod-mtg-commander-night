-- The Import window, with a tab for a deck (a link, a card back and whether to bring tokens), one to find a
-- card by its name, and one with the decks Wizards has sold. Only the people who opened it see it, and each sees their own.
local Kit = require("mtg.panels.kit")
local Board = require("mtg.board")
local Cards = require("mtg.cards")
local Finder = require("mtg/finder") -- new files need slashes in this save: see findings
local Prebuilts = require("mtg/prebuilts")
local ImportPanel = {}

local BORDER = 5
local WIDTH = 680 + 2 * BORDER -- positions count from inside the border
local PAGE_TOP, PAGE_W = 100, 620
local DIM, TAB_ON = "#d3c7b5", "#4f6f3a"
local TABS = {{key = "deck", label = "Import a deck"}, {key = "card", label = "Find a card"}, {key = "prebuilt", label = "Prebuilts"}}
local ROW_H = 50
local ART_W = 76 -- a deck's picture in the Prebuilts tab
local COLS, GAP = 4, 12
local CARD_W = (PAGE_W - (COLS - 1) * GAP) / COLS
local CARD_H = math.floor(CARD_W * Cards.D / Cards.W)
local CELL_H = CARD_H + 44

ImportPanel.HINT = "Type part of a card's name, then press Enter. Small typing mistakes are fine."

function ImportPanel.isTab(key)
  for _, t in ipairs(TABS) do if t.key == key then return true end end
  return false
end

-- A text box for each viewer, so that renewing one doesn't touch what someone else is typing.
local function field(d, id, y, w, placeholder)
  for _, colour in ipairs(Kit.VIEWERS) do
    local input = Kit.only(Kit.add(d, id .. "." .. colour, "tts.input", 0, y, w, 46, {value = "", placeholder = placeholder, keepValue = false},
      {fontSize = 18, background = "#1a1512", color = "#ffffff", radius = 8}, "change"), {colour})
    input.parts = {input = {style = {fontSize = 18, padding = 8, background = "#1a1512", color = "#ffffff"}}}
  end
end

-- Each draws its tab and gives its height.
local pages = {}

function pages.deck(d)
  Kit.text(d, "linklabel", 0, 0, 620, 30, "Archidekt or Moxfield link", 19, {color = DIM})
  field(d, "importlink", 32, 620, "https://")
  Kit.text(d, "backlabel", 0, 90, 510, 30, "Card back: a link to a picture (optional)", 19, {color = DIM})
  field(d, "importback", 122, 510, "https://")
  Kit.add(d, "backpreview", "tts.image", 530, 92, 90, 126, {image = "", scale = "crop"}, {background = "#1a1512", radius = 6})
  local toggle = Kit.add(d, "importtokens", "tts.toggle", 0, 182, 300, 40, {label = "Include tokens", value = true, keepValue = false},
    {fontSize = 19, color = "#ffffff"}, "change")
  toggle.parts = {label = {style = {fontSize = 19, color = "#ffffff"}}}
  local status = Kit.text(d, "importstatus", 0, 236, 440, 50, "", 17, {color = DIM})
  status.style.top, status.style.height, status.style.whiteSpace = 236, 50, "wrap"
  Kit.button(d, "importgo", 460, 236, 160, 50, "Import", 22, {background = "#4f6f3a"})
  return 286
end

function pages.card(d)
  field(d, "findname", 0, 480, "For example: Omnath")
  Kit.button(d, "findgo", 492, 0, 128, 46, "Search", 20, {background = "#4f6f3a"})
  Kit.text(d, "findstatus", 0, 52, 620, 30, "", 17, {color = DIM})
  for i = 1, Finder.MOST do
    local x, y = ((i - 1) % COLS) * (CARD_W + GAP), 90 + math.floor((i - 1) / COLS) * CELL_H
    local cell = Kit.box(d, "found." .. i, x, y, CARD_W, CELL_H, "#00000000")
    cell.props.visible = false -- until there is a card for it
    d.parent = "found." .. i
    Kit.add(d, "findpic." .. i, "tts.image", 0, 0, CARD_W, CARD_H, {image = "", scale = "crop"}, {background = "#1a1512", radius = 8})
    Kit.button(d, "findpick." .. i .. ".pic", 0, 0, CARD_W, CARD_H, " ", 14, {background = "#00000000", borderWidth = 0})
    local name = Kit.button(d, "findpick." .. i, 0, CARD_H + 4, CARD_W, 30, "", 13)
    name.style.textOverflow, name.style.overflow = "ellipsis", "hidden"
    d.parent = "page.card"
  end
  return 90 + math.ceil(Finder.MOST / COLS) * CELL_H - 10
end

function pages.prebuilt(d)
  field(d, "prefind", 0, 480, "A deck or set, for example: Tarkir")
  Kit.button(d, "prego", 492, 0, 128, 46, "Search", 20, {background = "#4f6f3a"})
  local status = Kit.text(d, "prestatus", 0, 52, 620, 44, "", 16, {color = DIM})
  status.style.top, status.style.height, status.style.whiteSpace = 52, 44, "wrap"
  for i = 1, Prebuilts.MOST do
    local row = Kit.box(d, "prerow." .. i, 0, 100 + (i - 1) * ROW_H, PAGE_W, ROW_H - 4, "#1a1512", {radius = 8})
    row.props.visible = false -- until there is a deck for it
    d.parent = "prerow." .. i
    Kit.add(d, "prepic." .. i, "tts.image", 4, 4, ART_W, ROW_H - 12, {image = "", scale = "crop"}, {background = "#2a221c", radius = 6})
    local x = ART_W + 14
    for _, text in ipairs({Kit.text(d, "prename." .. i, x, 2, 504 - x, 24, "", 17), Kit.text(d, "preset." .. i, x, 25, 504 - x, 18, "", 13, {color = DIM})}) do
      text.style.textOverflow, text.style.overflow = "ellipsis", "hidden"
    end
    Kit.button(d, "preimport." .. i, 514, 5, 100, 36, "Import", 17, {background = "#4f6f3a"})
    d.parent = "page.prebuilt"
  end
  local y = 100 + Prebuilts.MOST * ROW_H + 4
  Kit.button(d, "prepage.back", 0, y, 120, 40, "Back", 18)
  Kit.text(d, "prepages", 240, y, 200, 40, "", 17, {color = DIM})
  Kit.button(d, "prepage.next", 500, y, 120, 40, "Next", 18)
  return y + 40
end

-- windows = {[colour of the person importing] = {tab = the key of one of TABS}}. The window is as tall as the tallest tab in use.
function ImportPanel.document(windows)
  local open, on, off = {}, {}, {}
  for _, t in ipairs(TABS) do on[t.key], off[t.key] = {}, {} end
  for _, c in ipairs(Kit.VIEWERS) do
    if windows[c] then
      open[#open + 1] = c
      for _, t in ipairs(TABS) do
        local list = ((windows[c].tab or "deck") == t.key and on or off)[t.key]
        list[#list + 1] = c
      end
    end
  end
  local d = Kit.new("import", WIDTH, 0, {background = "#241d18", radius = 16, borderWidth = BORDER, borderColor = "#6a4a34"})
  Kit.only(d.nodes.root, open)
  for i, t in ipairs(TABS) do
    local x = 30 + (i - 1) * 168
    Kit.only(Kit.button(d, "importtab." .. t.key, x, 20, 160, 46, t.label, 20), off[t.key])
    Kit.only(Kit.button(d, "importtab." .. t.key .. ".on", x, 20, 160, 46, t.label, 20, {background = TAB_ON, fontStyle = "bold"}), on[t.key])
  end
  Kit.button(d, "importclose", 550, 22, 100, 42, "Close", 20)
  Kit.box(d, "line", 30, 80, PAGE_W, 2, "#4a3d33")
  local tallest = 0
  for _, t in ipairs(TABS) do
    local page = Kit.only(Kit.box(d, "page." .. t.key, 30, PAGE_TOP, PAGE_W, 0, "#00000000"), on[t.key])
    d.parent = "page." .. t.key
    page.style.height = pages[t.key](d)
    d.parent = nil
    if on[t.key][1] then tallest = math.max(tallest, page.style.height) else page.style.height = 0 end
  end
  d.nodes.root.style.height = PAGE_TOP + tallest + 24 + 2 * BORDER
  return d
end

-- What each person was last sent, so that only changes go out: colour -> {["id|name"] = value}. TTS takes 10 to 60 ms
-- for each setProperty, but one edit carries many changes for little more (measured 2026-12-20). A text box is sent
-- what the script has for it when that changes, as before, not each time.
local sent, drawnAt = {}, nil

-- Sends one person's changes as one edit. If TTS refuses it (a picture it won't take), each goes alone, and a
-- refused picture is left blank.
local function send(ui, colour, edits, was)
  if #edits == 0 then return end
  local only = {player_color = colour}
  local ok = #edits <= 128 and pcall(ui.edit, edits, only)
  if ok then return end
  for _, e in ipairs(edits) do
    if not pcall(ui.setProperty, e.id, e.name, e.value, only) then
      pcall(ui.setProperty, e.id, e.name, "", only)
      was[e.id .. "|" .. e.name] = ""
    end
  end
end

-- view(window) gives what that person sees: {link, back, preview, tokens, status, busy, find, found, findNote, pre}. pre is the
-- Prebuilts tab: {find, note, decks (those on this page), page, pages}. Only the tab someone has open is filled in.
function ImportPanel.update(windows, view)
  local o = Board.panelObject("import")
  if not o then return end
  if not next(windows) then sent = {}; return Kit.hide(o.VisualUI, o.guid) end
  local d = ImportPanel.document(windows)
  Kit.show(o.VisualUI, o.guid, d, {space = "screen-fit", anchor = "center", width = WIDTH, height = d.nodes.root.style.height})
  if Kit.timesDrawn(o.guid) ~= drawnAt then sent, drawnAt = {}, Kit.timesDrawn(o.guid) end -- drawn anew: send everything
  for colour in pairs(sent) do if not windows[colour] then sent[colour] = nil end end
  for colour, window in pairs(windows) do
    local v, tab, edits = view(window), window.tab or "deck", {}
    local was = sent[colour] or {}
    sent[colour] = was
    local function set(id, name, value)
      local key = id .. "|" .. name
      if was[key] == value then return end
      was[key] = value
      edits[#edits + 1] = {op = "property", id = id, name = name, value = value}
    end
    if tab == "deck" then
      set("importlink." .. colour, "value", v.link); set("importback." .. colour, "value", v.back)
      set("importtokens", "value", v.tokens)
      set("importstatus", "text", v.status); set("importgo", "enabled", not v.busy)
      if was["backpreview|image"] ~= v.preview then -- alone, since TTS refuses some links
        local ok = pcall(o.VisualUI.setProperty, "backpreview", "image", v.preview, {player_color = colour})
        if not ok then pcall(o.VisualUI.setProperty, "backpreview", "image", "", {player_color = colour}) end
        was["backpreview|image"] = v.preview
      end
    elseif tab == "card" then
      set("findname." .. colour, "value", v.find); set("findstatus", "text", v.findNote)
      for i = 1, Finder.MOST do
        local card = v.found[i]
        set("found." .. i, "visible", card ~= nil)
        set("findpic." .. i, "image", card and card.front or "")
        set("findpick." .. i, "label", card and card.name or "")
      end
    elseif tab == "prebuilt" then
      set("prefind." .. colour, "value", v.pre.find); set("prestatus", "text", v.pre.note)
      for i = 1, Prebuilts.MOST do
        local deck = v.pre.decks[i]
        set("prerow." .. i, "visible", deck ~= nil)
        set("prename." .. i, "text", deck and deck.name or ""); set("preset." .. i, "text", deck and deck.set or "")
        set("prepic." .. i, "image", deck and Prebuilts.picture(deck) or "")
        set("preimport." .. i, "enabled", not v.busy)
      end
      set("prepages", "text", v.pre.pages > 0 and "Page " .. v.pre.page .. " of " .. v.pre.pages or "")
      set("prepage.back", "enabled", v.pre.page > 1); set("prepage.next", "enabled", v.pre.page < v.pre.pages)
    end
    send(o.VisualUI, colour, edits, was)
  end
end

-- After Enter, TTS never lets the same text box be typed in again (tested 2026-12-18). Putting it in anew
-- does, without drawing the rest of the window again. field: a key of PAGE_OF.
local PAGE_OF = {importlink = "page.deck", importback = "page.deck", findname = "page.card", prefind = "page.prebuilt"}
function ImportPanel.renew(windows, field, colour)
  local o, id = Board.panelObject("import"), field .. "." .. colour
  if not o or not windows[colour] then return end
  if sent[colour] then sent[colour][id .. "|value"] = nil end -- the new box is empty until it is sent its text
  o.VisualUI.edit({{op = "remove", id = id}, {op = "add", id = id, parent = PAGE_OF[field], value = ImportPanel.document(windows).nodes[id]}})
end

return ImportPanel
