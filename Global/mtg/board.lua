-- Creates and places the tabletop, seat objects and hand zones to match the state.
-- Objects are found by tag and memo, never by GUID, so saves and rewinds keep working.
local Layout = require("mtg.layout")
local Board = {}

Board.SURFACE_Y = 1
Board.BASE = "https://raw.githubusercontent.com/chrismtz100/tts-mod/main/assets/"

local HAND_BACK = Layout.D / 2 + Layout.RIM + 2.7 -- hand zone centre, behind the seat's centre
local TOPS = { -- the rim sits a hair lower, so cards lie flat across the join
  {tag = "mtg-table", colour = {r = 0.15, g = 0.2, b = 0.18}, inset = 1.2, drop = 0},
  {tag = "mtg-rim", colour = {r = 0.3, g = 0.19, b = 0.12}, inset = 0, drop = 0.02},
}
local FORWARDER = [[
function act(player, event)
  Global.call("onPanelAction", {object = self, actor = player.color, steam = player.steam_id, host = player.host,
    id = event.id, event = event.event, value = event.value})
end]]

local function tagged(tag, memo)
  for _, o in ipairs(getObjectsWithTag(tag)) do
    if (memo == nil or o.memo == memo) and not o.isDestroyed() then return o end
  end
end

local function transform(position, yaw, scale)
  return {posX = position[1], posY = position[2], posZ = position[3], rotX = 0, rotY = yaw or 0, rotZ = 0,
    scaleX = scale and scale[1] or 1, scaleY = 1, scaleZ = scale and scale[2] or 1}
end

local function place(o, position, yaw)
  o.setPosition(position); o.setRotation({0, yaw or 0, 0})
  o.locked, o.interactable = true, false
end

local function syncTop(top, layout)
  local t, sides = layout.table, tostring(layout.table.sides)
  local position = {t.x, Board.SURFACE_Y - top.drop, 0}
  local scale = {t.scaleX - top.inset, t.scaleZ - top.inset}
  local o = tagged(top.tag, sides)
  if not o then
    local url = Board.BASE .. "mesh/top" .. sides .. ".obj"
    o = spawnObjectData({data = {Name = "Custom_Model", Transform = transform(position, 0, scale),
      ColorDiffuse = top.colour, Locked = true, Grid = false, Snap = false, Tags = {top.tag}, Memo = sides,
      CustomMesh = {MeshURL = url, DiffuseURL = "", NormalURL = "", ColliderURL = url, Convex = true,
        MaterialIndex = 3, TypeIndex = 0, CastShadows = true}}})
  end
  -- Keep the old top until the new one can hold cards.
  for _, old in ipairs(getObjectsWithTag(top.tag)) do
    if old ~= o and old.memo ~= sides then
      old.setTags({"mtg-old"})
    end
  end
  o.setScale({scale[1], 1, scale[2]})
  place(o, position)
end

function Board.tableReady()
  for _, top in ipairs(TOPS) do
    local o = tagged(top.tag)
    if not o or o.spawning or o.loading_custom then return false end
  end
  return true
end

local function clearOld()
  for _, o in ipairs(getObjectsWithTag("mtg-old")) do o.destruct() end
end

local function syncPanel(tag, memo, pose, renew)
  local position = {pose.x, Board.SURFACE_Y - 0.6, pose.z}
  local o = tagged(tag, memo)
  if o and (renew or o.getLuaScript() ~= FORWARDER) then o.destruct(); o = nil end -- the script may be from an older save
  if not o then
    o = spawnObjectData({data = {Name = "BlockSquare", Nickname = "MTG panel", Transform = transform(position, pose.yaw),
      ColorDiffuse = {r = 0.1, g = 0.1, b = 0.1}, Locked = true, Grid = false, Snap = false,
      Tags = {tag}, Memo = memo, LuaScript = FORWARDER}})
  end
  place(o, position, pose.yaw)
  return o
end

local function removeExtra(tag, keep)
  for _, o in ipairs(getObjectsWithTag(tag)) do
    if not keep[o.memo] then o.destruct() end
  end
end

function Board.handPose(pose)
  local x, z = Layout.toWorld(pose, 0, -HAND_BACK)
  return {position = {x, Board.SURFACE_Y + 3.84, z}, rotation = {0, pose.yaw, 0}, scale = {24, 9, 5}}
end

function Board.hand(colour)
  for _, h in ipairs(Hands.getHands()) do
    if h.getValue() == colour and not h.isDestroyed() then return h end
  end
end

-- Hands move before cards do: a zone swallows any loose card it lands on.
function Board.syncHands(s)
  local seen = {}
  for _, h in ipairs(Hands.getHands()) do
    local colour = h.getValue()
    if not s.seats[colour] or seen[colour] then h.destruct() end
    seen[colour] = true
  end
  for colour, pose in pairs(Layout.compute(s).seats) do
    local h, p = Board.hand(colour), Board.handPose(pose)
    if h then
      h.setPosition(p.position); h.setRotation(p.rotation); h.setScale(p.scale)
    else
      spawnObject({type = "HandTrigger", position = p.position, rotation = p.rotation, scale = p.scale,
        sound = false}).setValue(colour)
    end
  end
end

-- loading: TTS saves what each panel shows, so pop-ups left open in the save are made again, closed.
function Board.sync(s, loading)
  local layout = Layout.compute(s)
  for _, top in ipairs(TOPS) do syncTop(top, layout) end
  Wait.condition(clearOld, Board.tableReady, 60, clearOld)
  Board.syncHands(s)
  for colour, pose in pairs(layout.seats) do syncPanel("mtg-seat", colour, pose) end
  removeExtra("mtg-seat", s.seats)
  for colour, pose in pairs(layout.life or {}) do syncPanel("mtg-life", colour, pose) end
  removeExtra("mtg-life", layout.life or {})
  Board.placeImporter(s)
  for _, name in ipairs({"console", "settings", "scores", "join", "picker"}) do
    syncPanel("mtg-" .. name, name, {x = layout.console.x, z = 0, yaw = 0}, loading and (name == "settings" or name == "picker" or name == "join"))
  end
end

-- The deck importer is an ordinary object in the save; we only keep it in its place.
function Board.placeImporter(s)
  local o = tagged("mtg-importer")
  if not o then return end
  local x, z = Layout.spare(s, 0)
  o.setPosition({x, Board.SURFACE_Y + 0.1, z}); o.setRotation({0, 180, 0})
  o.locked = true
end

function Board.seatObject(colour) return tagged("mtg-seat", colour) end
function Board.lifeObject(colour) return tagged("mtg-life", colour) end
-- name: console, settings, scores, join (the seat window) or picker (Board Settings)
function Board.panelObject(name) return tagged("mtg-" .. name, name) end

return Board
