-- A small counter to put on a card. Each one looks after itself with its own script, so copies,
-- saves and bags all work. There are three sorts: with a number, with two (power and toughness), and
-- with only a name, for the keywords a counter can give.
local Board = require("mtg.board")
local Marker = {}

Marker.TAG = "counter-marker"
Marker.KINDS = { -- name, colour and, if it isn't a number, which sort. These lie on the community board
  {"+1/+1", "#3f7d3a"}, {"−1/−1", "#9c2f2a"}, {"X/X", "#7a4a12", "pair"}, {"Loyalty", "#3a5d8f"},
  {"Charge", "#a8781f"}, {"Shield", "#6f7f86"}, {"Stun", "#6d4a94"}, {"Time", "#2f7f86"},
  {"Oil", "#4a423d"}, {"Finality", "#54303a"}, {"Lore", "#7a5a34"}, {"Quest", "#8a6a1c"},
  {"Age", "#5f6b3a"}, {"Level", "#a3562a"}, {"Defense", "#7d3350"},
}
Marker.KEYWORD = "#2d5360"
-- All the keywords that can be counters: rule 122.1b of 19 June 2026. Variants, such as "hexproof from black", are typed.
Marker.KEYWORDS = {"Flying", "First strike", "Double strike", "Deathtouch", "Lifelink", "Trample", "Vigilance", "Haste",
  "Menace", "Reach", "Hexproof", "Indestructible", "Exalted", "Shadow", "Decayed"}
-- In the window for other kinds.
Marker.MORE = {"+1/+0", "+0/+1", "+2/+2", "Spore", "Storage", "Verse", "Fade", "Ki", "Divinity", "Ice", "Growth", "Flood", "Page", "Bounty", "Brick", "Blood"}
Marker.OWN = "#5a4a3c" -- for those and for names people type

Marker.HELP = {number = "Press − or +, or point at it and type a number.", pair = "Press − or + for power and toughness, or point at it and type a number for both.",
  word = "A card with this counter has this ability."}

-- KIND is put in front of it. One that still lies on the community board only shows its name.
local SCRIPT = [[
local n, m = 1, 1
local function limit(value) return math.max(-9999, math.min(9999, math.floor(value))) end
local function show()
  self.script_state = n .. "/" .. m
  self.VisualUI.setProperty("n", "text", tostring(n))
  if KIND == "pair" then self.VisualUI.setProperty("m", "text", tostring(m)) end
end
local function stocked() return self.hasTag("mtg-stock") end
function less() n = limit(n - 1); show() end
function more() n = limit(n + 1); show() end
function less2() m = limit(m - 1); show() end
function more2() m = limit(m + 1); show() end
function onNumberTyped(_, typed)
  if KIND == "word" or stocked() then return true end
  n = limit(typed)
  if KIND == "pair" then m = n end
  show()
  return true
end
function onSave() return n .. "/" .. m end
local function draw()
  local nodes, children = {}, {}
  local function add(id, node) nodes[id] = node; children[#children + 1] = id end
  local function button(id, x, y, w, h, label)
    add(id, {component = "tts.button", props = {label = label}, events = {activate = {callback = id}},
      style = {position = "absolute", left = x, top = y, width = w, height = h, padding = 0, fontSize = 34, radius = 8,
        background = "#00000060", color = "#ffffff"}})
  end
  local function text(id, value, x, y, w, size)
    add(id, {component = "tts.text", props = {text = value}, style = {position = "absolute", left = x, top = y, width = w,
      height = size * 1.3, fontSize = size, fontStyle = "bold", textAlign = "center", whiteSpace = "nowrap", color = "#ffffff",
      overflow = "hidden", textOverflow = "ellipsis"}})
  end
  local name = self.getName()
  if KIND == "word" or stocked() then
    local first, second = name:match("^(%S+) (%S+)$") -- two words go under each other
    local lines = first and #name > 9 and {first, second} or {name}
    local longest = 1
    for _, line in ipairs(lines) do longest = math.max(longest, #line) end
    local size = math.min(34, math.floor(150 / (0.52 * longest)))
    for i, line in ipairs(lines) do
      text("name" .. i, line, 2, 55 - size * 1.2 * #lines / 2 + (i - 1) * size * 1.2, 156, size)
    end
  elseif KIND == "pair" then
    button("more", 5, 4, 70, 28, "+"); button("more2", 85, 4, 70, 28, "+")
    text("n", tostring(n), 4, 30, 70, 38); text("m", tostring(m), 86, 30, 70, 38); text("slash", "/", 70, 32, 20, 34)
    button("less", 5, 79, 70, 28, "−"); button("less2", 85, 79, 70, 28, "−")
  else
    button("less", 5, 6, 40, 62, "−"); button("more", 115, 6, 40, 62, "+")
    text("n", tostring(n), 44, 3, 72, 50); text("name", name, 5, 74, 150, #name > 12 and 17 or 24)
  end
  nodes.root = {component = "tts.stack", props = {gap = 0}, children = children, style = {width = 160, height = 110, padding = 0}}
  self.VisualUI.setDocument({format = "tts-ui", version = 1, id = "marker", root = "root", nodes = nodes},
    {space = "object", width = 160, height = 110, position = {0, 0.13, 0}, rotation = {90, 0, 0}, units_per_pixel = 0.01})
end
function taken() draw() end
function onLoad(saved)
  local a, b = tostring(saved):match("^(%-?%d+)/?(%-?%d*)")
  n = tonumber(a) or 1; m = tonumber(b) or n
  self.max_typed_number = 9999 -- without it TTS ignores typed numbers
  draw()
end]]

-- What TTS spawns one from. hex: its colour; at = {x, y, z, yaw}; kind: "number", "pair" or "word"
function Marker.data(name, hex, at, kind)
  local function part(i) return tonumber(hex:sub(i, i + 1), 16) / 255 end
  local url = Board.BASE .. "mesh/marker.obj"
  kind = kind or "number"
  return {Name = "Custom_Model", Nickname = name, Description = Marker.HELP[kind],
    Tags = {Marker.TAG}, ColorDiffuse = {r = part(2), g = part(4), b = part(6)}, LuaScript = 'local KIND = "' .. kind .. '"\n' .. SCRIPT, Grid = false, Snap = false,
    Transform = {posX = at.x, posY = at.y, posZ = at.z, rotX = 0, rotY = at.yaw, rotZ = 0, scaleX = 1, scaleY = 1, scaleZ = 1},
    CustomMesh = {MeshURL = url, DiffuseURL = "", NormalURL = "", ColliderURL = url, Convex = true, MaterialIndex = 3,
      TypeIndex = 0, CastShadows = true}}
end

return Marker
