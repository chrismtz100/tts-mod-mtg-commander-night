-- The counters for cards that lie on the community board. Each is a real marker. Take one, and another takes
-- its place. Click one, and it goes to your own mat (see global.lua).
local Layout = require("mtg.layout")
local Board = require("mtg.board")
local Marker = require("mtg.marker")
local Stock = {}

Stock.TAG = "mtg-stock"

-- The places, in pixels of the shelf: two groups of four across and four down, each with its name above.
local PART = Layout.HUB.parts.shelf
Stock.GROUP_W, Stock.GAP, Stock.LABEL = 452, 14, 34
local TILE_W, TILE_H = 107, 84
function Stock.tile(group, i) -- left, top, width, height
  return (group - 1) * (Stock.GROUP_W + Stock.GAP) + (i - 1) % 4 * (TILE_W + 8), Stock.LABEL + 2 + math.floor((i - 1) / 4) * (TILE_H + 7), TILE_W, TILE_H
end

Stock.ITEMS = {} -- memo -> {name, colour, kind, group, i}
for i, kind in ipairs(Marker.KINDS) do Stock.ITEMS["c" .. i] = {name = kind[1], hex = kind[2], kind = kind[3] or "number", group = 1, i = i} end
for i, name in ipairs(Marker.KEYWORDS) do Stock.ITEMS["k" .. i] = {name = name, hex = Marker.KEYWORD, kind = "word", group = 2, i = i} end

function Stock.place(hub, item)
  local x, y, w, h = Stock.tile(item.group, item.i)
  return Layout.onHub(hub, PART[1] + x + w / 2, PART[2] + y + h / 2)
end

local HEIGHT = Board.SURFACE_Y + 0.03

local function spawn(hub, memo, item)
  local x, z = Stock.place(hub, item)
  if hub.hidden then return end
  local data = Marker.data(item.name, item.hex, {x = x, y = HEIGHT, z = z, yaw = hub.yaw}, item.kind)
  data.Memo, data.Tags = memo, {Stock.TAG}
  data.Description = "Drag it to a card, or click it to put it on your mat."
  data.Transform.scaleX, data.Transform.scaleY, data.Transform.scaleZ = hub.scale, hub.scale, hub.scale
  spawnObjectData({data = data})
end

local function there(memo)
  for _, o in ipairs(getObjectsWithTag(Stock.TAG)) do if o.memo == memo and not o.isDestroyed() then return o end end
end

-- Puts every one in its place, and makes those that are missing.
function Stock.sync(hub)
  local seen = {}
  for _, o in ipairs(getObjectsWithTag(Stock.TAG)) do
    local item = Stock.ITEMS[o.memo]
    if hub.hidden or not item or seen[o.memo] then o.destruct()
    else
      seen[o.memo] = true
      local x, z = Stock.place(hub, item)
      o.setPosition({x, HEIGHT, z}); o.setRotation({0, hub.yaw, 0}); o.setScale({hub.scale, hub.scale, hub.scale})
    end
  end
  for memo, item in pairs(Stock.ITEMS) do if not seen[memo] then spawn(hub, memo, item) end end
end

Board.stock = Stock.sync -- board.lua can't ask for this file: this one needs it first

local from = {} -- guid -> where a marker someone is holding was taken
local RESTOCK = 0.5 -- seconds, so that the new one isn't made inside the one just lifted

-- Someone picked this one up: it is an ordinary marker from now on. hub(): where the board is by then.
function Stock.take(object, hub)
  local memo, item = object.memo, Stock.ITEMS[object.memo]
  object.removeTag(Stock.TAG); object.addTag(Marker.TAG)
  object.memo = ""
  object.setDescription(Marker.HELP[item and item.kind or "number"])
  object.setScale({1, 1, 1})
  object.call("taken")
  if not item then return end
  local x, z = Stock.place(hub(), item)
  from[object.guid] = {x = x, z = z}
  Wait.time(function()
    if not there(memo) then spawn(hub(), memo, item) end
  end, RESTOCK)
end

-- They let go of it. Was it only a click: is it still where it was taken?
function Stock.clicked(object)
  local at = from[object.guid]
  from[object.guid] = nil
  if not at then return false end
  local p = object.getPosition()
  return math.abs(p.x - at.x) < 0.8 and math.abs(p.z - at.z) < 0.8
end

return Stock
