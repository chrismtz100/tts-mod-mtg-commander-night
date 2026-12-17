-- A small counter to put on a card. Each one looks after itself with its own script, so copies,
-- saves and bags all work.
local Board = require("mtg.board")
local Marker = {}

Marker.TAG = "counter-marker"
Marker.KINDS = { -- name and colour
  {"+1/+1", "#3f7d3a"}, {"−1/−1", "#9c2f2a"}, {"Loyalty", "#3a5d8f"}, {"Charge", "#a8781f"},
  {"Shield", "#6f7f86"}, {"Stun", "#6d4a94"}, {"Lore", "#7a5a34"}, {"Time", "#2f7f86"},
  {"Oil", "#2c2724"}, {"Finality", "#54303a"}, {"Quest", "#8a6a1c"}, {"Level", "#a3562a"},
}
Marker.OWN = "#5a4a3c" -- for names people type

local SCRIPT = [[
local n = 1
local function show() self.VisualUI.setProperty("n", "text", tostring(n)) end
local function set(value) n = math.max(-9999, math.min(9999, math.floor(value))); self.script_state = tostring(n); show() end
function less() set(n - 1) end
function more() set(n + 1) end
function onNumberTyped(_, typed) set(typed); return true end
function onSave() return tostring(n) end
function onLoad(saved)
  n = tonumber(saved) or 1
  self.max_typed_number = 9999 -- without it TTS ignores typed numbers
  local name = self.getName()
  local function button(id, x, label)
    return {component = "tts.button", props = {label = label}, events = {activate = {callback = id}},
      style = {position = "absolute", left = x, top = 6, width = 40, height = 62, padding = 0, fontSize = 34, radius = 8,
        background = "#00000060", color = "#ffffff"}}
  end
  local function text(value, x, y, w, size)
    return {component = "tts.text", props = {text = value}, style = {position = "absolute", left = x, top = y, width = w,
      height = size * 1.3, fontSize = size, fontStyle = "bold", textAlign = "center", whiteSpace = "nowrap", color = "#ffffff",
      overflow = "hidden", textOverflow = "ellipsis"}}
  end
  self.VisualUI.setDocument({format = "tts-ui", version = 1, id = "marker", root = "root", nodes = {
    root = {component = "tts.stack", props = {gap = 0}, children = {"less", "n", "more", "name"}, style = {width = 160, height = 110, padding = 0}},
    less = button("less", 5, "−"), more = button("more", 115, "+"),
    n = text(tostring(n), 44, 3, 72, 50), name = text(name, 5, 74, 150, #name > 12 and 17 or 24)}},
    {space = "object", width = 160, height = 110, position = {0, 0.13, 0}, rotation = {90, 0, 0}, units_per_pixel = 0.01})
end]]

-- What TTS spawns one from. hex: its colour; at = {x, y, z, yaw}
function Marker.data(name, hex, at)
  local function part(i) return tonumber(hex:sub(i, i + 1), 16) / 255 end
  local url = Board.BASE .. "mesh/marker.obj"
  return {Name = "Custom_Model", Nickname = name, Description = "Press − or +, or point at it and type a number.",
    Tags = {Marker.TAG}, ColorDiffuse = {r = part(2), g = part(4), b = part(6)}, LuaScript = SCRIPT, Grid = false, Snap = false,
    Transform = {posX = at.x, posY = at.y, posZ = at.z, rotX = 0, rotY = at.yaw, rotZ = 0, scaleX = 1, scaleY = 1, scaleZ = 1},
    CustomMesh = {MeshURL = url, DiffuseURL = "", NormalURL = "", ColliderURL = url, Convex = true, MaterialIndex = 3,
      TypeIndex = 0, CastShadows = true}}
end

return Marker
