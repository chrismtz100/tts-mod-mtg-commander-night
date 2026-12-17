-- The Import window: a deck link, a card back and whether to bring tokens. Only the people who
-- opened it see it, and each sees their own.
local Kit = require("mtg.panels.kit")
local Board = require("mtg.board")
local ImportPanel = {}

local BORDER = 5
local WIDTH, HEIGHT = 680 + 2 * BORDER, 388 + 2 * BORDER -- positions count from inside the border
local DIM = "#c9c7bb"

local function field(d, id, y, w, placeholder)
  local input = Kit.add(d, id, "tts.input", 30, y, w, 46, {value = "", placeholder = placeholder, keepValue = false},
    {fontSize = 18, background = "#111617", color = "#ffffff", radius = 8}, "change")
  input.parts = {input = {style = {fontSize = 18, padding = 8, background = "#111617", color = "#ffffff"}}}
end

-- windows = {[colour of the person importing] = anything}
function ImportPanel.document(windows)
  local open = {}
  for _, c in ipairs(Kit.VIEWERS) do if windows[c] then open[#open + 1] = c end end
  local d = Kit.new("import", WIDTH, HEIGHT, {background = "#1b2322", radius = 16, borderWidth = BORDER, borderColor = "#6a4a34"})
  Kit.only(d.nodes.root, open)
  Kit.text(d, "title", 30, 18, 400, 50, "Import a deck", 30, {fontStyle = "bold"})
  Kit.button(d, "importclose", 550, 22, 100, 42, "Close", 20)
  Kit.text(d, "linklabel", 30, 80, 620, 30, "Archidekt link", 19, {color = DIM})
  field(d, "importlink", 112, 620, "https://archidekt.com/decks/...")
  Kit.text(d, "backlabel", 30, 170, 510, 30, "Card back: a link to a picture (optional)", 19, {color = DIM})
  field(d, "importback", 202, 510, "https://")
  Kit.add(d, "backpreview", "tts.image", 560, 172, 90, 126, {image = "", scale = "crop"}, {background = "#111617", radius = 6})
  local toggle = Kit.add(d, "importtokens", "tts.toggle", 30, 262, 300, 40, {label = "Include tokens", value = true, keepValue = false},
    {fontSize = 19, color = "#ffffff"}, "change")
  toggle.parts = {label = {style = {fontSize = 19, color = "#ffffff"}}}
  local status = Kit.text(d, "importstatus", 30, 316, 440, 50, "", 17, {color = DIM})
  status.style.top, status.style.height, status.style.whiteSpace = 316, 50, "wrap"
  Kit.button(d, "importgo", 490, 316, 160, 50, "Import", 22, {background = "#2f6f5b"})
  return d
end

-- view(window) gives what that person sees: {link, back, preview, tokens, status, busy}
function ImportPanel.update(windows, view)
  local o = Board.panelObject("import")
  if not o then return end
  if not next(windows) then return Kit.hide(o.VisualUI, o.guid) end
  Kit.show(o.VisualUI, o.guid, ImportPanel.document(windows), {space = "screen-fit", anchor = "center", width = WIDTH, height = HEIGHT})
  for colour, window in pairs(windows) do
    local v, only = view(window), {player_color = colour}
    local function set(id, name, value) o.VisualUI.setProperty(id, name, value, only) end
    set("importlink", "value", v.link); set("importback", "value", v.back); set("importtokens", "value", v.tokens)
    set("importstatus", "text", v.status)
    if not pcall(set, "backpreview", "image", v.preview) then set("backpreview", "image", "") end -- TTS refuses some links
    set("importgo", "enabled", not v.busy)
  end
end

return ImportPanel
