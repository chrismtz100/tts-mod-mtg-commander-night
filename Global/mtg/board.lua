-- Creates and places the tabletop, seat objects and hand zones to match the state.
-- Objects are found by tag and memo, never by GUID, so saves and rewinds keep working.
-- TTS draws its measuring line under any panel that is nearer to the camera, but over solid things.
-- So whatever lies behind cards is a solid object, and the panels only hold controls. From below:
-- felt, turn highlight, board back, playmat, the surface cards rest on (not drawn), panels.
local Layout = require("mtg.layout")
local Dice = require("mtg.dice")
local Board = {}

Board.SURFACE_Y = 1 -- what cards rest on. Panels must be above it, or their buttons don't work
Board.BASE = "https://raw.githubusercontent.com/chrismtz100/tts-mod-mtg-commander-night/main/assets/"

local HAND_BACK = Layout.D / 2 + Layout.RIM + 3.4 -- hand zone centre, behind the seat's centre
local RISE = 0.05 -- the surface is this much above the drawn tabletop
local TOPS = { -- the rim sits a hair lower, so cards lie flat across the join
  {tag = "mtg-table", colour = {r = 0.02, g = 0.02, b = 0.02}, inset = 1.2, drop = 0},
  {tag = "mtg-rim", colour = {r = 0.3, g = 0.18, b = 0.1}, inset = 0, drop = 0.02},
}
local LIT, UNLIT, BASE_Y, MAT_Y = 0.96, 0.5, 0.97, 0.98 -- the highlight hides inside the tabletop
local RING = 0.7 -- how far the highlight reaches beyond the seat
local BASE_COLOUR = {r = 0.11, g = 0.085, b = 0.065}
local WHITE = {r = 1, g = 1, b = 1}
local FORWARDER = [[
function act(player, event)
  Global.call("onPanelAction", {object = self, actor = player.color, steam = player.steam_id, host = player.host,
    id = event.id, event = event.event, value = event.value})
end]]

Board.CHEST = {Layout.HUB.parts.dice[1] + 88, Layout.HUB.parts.dice[2] + 94} -- the middle of the dice chest, in pixels of the community board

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
  local position = {t.x, Board.SURFACE_Y - RISE - top.drop, 0}
  local scale = {t.scaleX - top.inset, t.scaleZ - top.inset}
  local o = tagged(top.tag, sides)
  local url, bed = Board.BASE .. "mesh/top" .. sides .. ".obj", Board.BASE .. "mesh/bed" .. sides .. ".obj"
  if o and o.getCustomObject().collider ~= bed then o.setTags({"mtg-old"}); o = nil end -- from an older save
  if not o then
    o = spawnObjectData({data = {Name = "Custom_Model", Transform = transform(position, 0, scale),
      ColorDiffuse = top.colour, Locked = true, Grid = false, Snap = false, Tags = {top.tag}, Memo = sides,
      CustomMesh = {MeshURL = url, DiffuseURL = "", NormalURL = "", ColliderURL = bed, Convex = true,
        MaterialIndex = 3, TypeIndex = 0, CastShadows = true}}})
  end
  -- Keep the old top until the new one can hold cards.
  for _, old in ipairs(getObjectsWithTag(top.tag)) do
    if old ~= o and old.memo ~= sides then
      old.setTags({"mtg-old"})
    end
  end
  o.setScale({scale[1], 1, scale[2]})
  o.setColorTint(top.colour)
  place(o, position)
end

-- A model from this project's own files. bag: what is in it, if it is a bag. solid: the mesh that
-- things bump into, if it isn't simply the outline of the model.
local function model(tag, memo, mesh, picture, pose, y, scale, colour, bag, solid)
  local url = Board.BASE .. "mesh/" .. mesh .. ".obj"
  return spawnObjectData({data = {Name = bag and "Custom_Model_Bag" or "Custom_Model", Transform = transform({pose.x, y, pose.z}, pose.yaw, scale),
    ColorDiffuse = colour, Locked = true, Grid = false, Snap = false, Tags = {tag}, Memo = memo, ContainedObjects = bag,
    Bag = bag and {Order = 1} or nil, -- first in, first out
    CustomMesh = {MeshURL = url, DiffuseURL = picture, NormalURL = "",
      ColliderURL = solid and Board.BASE .. "mesh/" .. solid .. ".obj" or url, Convex = not solid,
      MaterialIndex = 3, TypeIndex = bag and 6 or 0, CastShadows = true}}})
end

local function syncModel(tag, memo, pose, y, make)
  local o = tagged(tag, memo) or make()
  place(o, {pose.x, y, pose.z}, pose.yaw)
  return o
end

local function slab(tag, memo, pose, y, w, d, colour, mesh, picture)
  local o = syncModel(tag, memo, pose, y, function() return model(tag, memo, mesh or "slab", picture or "", pose, y, {w, d}, colour) end)
  o.setScale({w, 1, d}) -- it may be from an older save
  return o
end

local MAT_X, MAT_Z = Layout.MAT_X, (Layout.D - Layout.MAT_D) / 2 -- the playmat's middle on the board

-- The playmat. TTS can't change a model's picture, so another picture means another model.
function Board.syncMat(colour, url)
  local base, o = tagged("mtg-base", colour), tagged("mtg-mat", colour)
  if not base then return end
  if o then
    local now = o.getCustomObject()
    -- Mats in older saves are on slab.obj, which mirrors the picture.
    if now.diffuse ~= url or now.collider ~= Board.BASE .. "mesh/mat.obj" then o.destruct(); o = nil end
  end
  if o then return end
  local p = base.getPosition()
  local pose = {x = p.x, z = p.z, yaw = base.getRotation().y}
  pose.x, pose.z = Layout.toWorld(pose, MAT_X, MAT_Z)
  slab("mtg-mat", colour, pose, MAT_Y, Layout.MAT_W, Layout.MAT_D, WHITE, "mat", url)
end

local rings = {} -- highlight object -> the colour it shows, or false
function Board.setRing(colour, hex)
  local o = tagged("mtg-ring", colour)
  if not o or rings[o.guid] == (hex or false) then return end
  rings[o.guid] = hex or false
  local p = o.getPosition()
  o.setPosition({p.x, hex and LIT or UNLIT, p.z})
  if hex then o.setColorTint(Color.fromHex(hex)) end
end

-- One of each die, and never empty: see refill.lua.
local function syncChest(hub)
  local at = {yaw = hub.yaw}
  at.x, at.z = Layout.onHub(hub, Board.CHEST[1], Board.CHEST[2])
  local o = syncModel("mtg-chest", "chest", at, Board.SURFACE_Y + 0.02, function()
    local dice = {}
    for i, kind in ipairs(Dice.KINDS) do dice[i] = Dice.data(kind, {0, 0, 0}) end
    local new = model("mtg-chest", "chest", "chest", Board.BASE .. "mesh/palette.png", at,
      Board.SURFACE_Y + 0.02, nil, WHITE, dice)
    new.addTag("refill"); new.setName("Dice chest"); new.setDescription("Drag a die out, or right-click and Search. It never runs out.")
    return new
  end)
  o.setScale({hub.scale, hub.scale, hub.scale})
  o.interactable = true
end

-- The community board: something solid to look at and to lie things on, then a panel for each part.
local WOOD, HUB_RIM, HUB_Y = {r = 0.42, g = 0.29, b = 0.2}, 0.2, 0.96
local function syncHub(hub)
  local w, d = 2 * Layout.HUB.hw * hub.scale, 2 * Layout.HUB.hd * hub.scale
  slab("mtg-hubrim", "hub", hub, HUB_Y, w + 2 * HUB_RIM, d + 2 * HUB_RIM, WOOD)
  slab("mtg-hub", "hub", hub, BASE_Y, w, d, BASE_COLOUR)
  for name in pairs(Layout.HUB.parts) do Board.syncPanel("mtg-" .. name, name, Layout.hubPart(hub, name)) end
  syncChest(hub)
end

local function syncSeat(s, colour, pose)
  local function side(x, z)
    local wx, wz = Layout.toWorld(pose, x, z or 0)
    return {x = wx, z = wz, yaw = pose.yaw}
  end
  slab("mtg-ring", colour, pose, UNLIT, 2 * (Layout.HALF + RING), Layout.D + 2 * RING, WHITE)
  slab("mtg-base", colour, pose, BASE_Y, 2 * Layout.HALF, Layout.D, BASE_COLOUR)
  local mat = tagged("mtg-mat", colour)
  if mat then
    local x, z = Layout.toWorld(pose, MAT_X, MAT_Z)
    mat.setScale({Layout.MAT_W, 1, Layout.MAT_D})
    place(mat, {x, MAT_Y, z}, pose.yaw)
  end
  Board.syncPanel("mtg-seat", colour, pose)
  Board.syncPanel("mtg-face", colour, side(Layout.FACE.x, Layout.FACE.z)) -- over the disc on the seat panel
  Board.syncPanel("mtg-importer", colour, side(Layout.IMPORT.x, Layout.IMPORT.z)) -- the Import button
  Board.syncPanel("mtg-mana", colour, side(Layout.MANA.x, Layout.MANA.z)) -- the mana symbols
  local cannon = Layout.cannon(s, colour)
  local size = Layout.CANNON_SIZE
  local o = syncModel("mtg-cannon", colour, cannon, Board.SURFACE_Y + 0.02, function()
    return model("mtg-cannon", colour, "cannon", Board.BASE .. "mesh/palette.png", cannon, Board.SURFACE_Y + 0.02, nil, WHITE)
  end)
  o.setScale({size, size, size}) -- it may be from an older save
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

function Board.syncPanel(tag, memo, pose, renew)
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
  return {position = {x, Board.SURFACE_Y + 3.84, z}, rotation = {0, pose.yaw, 0}, scale = {Layout.W - 2, 9, 6.5}}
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
  rings = {}
  for colour, pose in pairs(layout.seats) do syncSeat(s, colour, pose) end
  for _, tag in ipairs({"seat", "face", "importer", "mana", "ring", "base", "mat", "cannon"}) do removeExtra("mtg-" .. tag, s.seats) end
  for _, tag in ipairs({"mtg-left", "mtg-right", "mtg-tray", "mtg-decktools"}) do removeExtra(tag, {}) end -- from older saves
  syncHub(layout.hub)
  if Board.stock then Board.stock(layout.hub) end
  if Board.piles then Board.piles(layout.hub) end
  for colour, pose in pairs(layout.life or {}) do Board.syncPanel("mtg-life", colour, pose) end
  removeExtra("mtg-life", layout.life or {})
  local at, owners = {x = layout.hub.x, z = layout.hub.z, yaw = 0}, {Black = true} -- the Game Master has no seat
  for colour in pairs(s.seats) do owners[colour] = true end
  for _, tag in ipairs({"mtg-cardwindow", "mtg-libwindow"}) do
    for colour in pairs(owners) do Board.syncPanel(tag, colour, at, loading) end
    removeExtra(tag, owners)
  end
  for _, name in ipairs({"settings", "join", "strip", "picker", "import", "counters", "cannonwin", "aimlayer", "alarm"}) do
    Board.syncPanel("mtg-" .. name, name, {x = layout.hub.x, z = layout.hub.z, yaw = 0}, loading)
  end
  removeExtra("mtg-scores", {}) -- the scoreboard, from older saves
end

function Board.seatObject(colour) return tagged("mtg-seat", colour) end
function Board.sideObject(which, colour) return tagged("mtg-" .. which, colour) end -- face, importer, mana or cannon
function Board.diceObject() return tagged("mtg-dice", "dice") end
function Board.lifeObject(colour) return tagged("mtg-life", colour) end
function Board.cardWindow(colour) return tagged("mtg-cardwindow", colour) end
function Board.libraryWindow(colour) return tagged("mtg-libwindow", colour) end
-- name: console, window, shelf or piles (on the community board), settings, join (the seat window), strip (for those without a seat), picker (Board Settings),
-- import, counters, cannonwin (the cannon window), aimlayer or alarm (see panels/alarm.lua)
function Board.panelObject(name) return tagged("mtg-" .. name, name) end

return Board
