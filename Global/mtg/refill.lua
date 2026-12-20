-- Token piles and the dice chest never run out: when something leaves, a copy goes back in. Things of
-- one kind share a memo. A pile is an ordinary deck whose own memo says how many of each kind it keeps
-- (TTS doesn't put untagged cards into a tagged deck); anything else is tagged "refill" and keeps one.
local Refill = {}

local coming = {} -- container and kind -> how many copies are on their way

local function holds(container, kind)
  local n = 0
  for _, inside in ipairs(container.getObjects()) do if inside.memo == kind then n = n + 1 end end
  return n
end

Refill.PILE = "mtg-pile:" -- how the memo of a pile on the community board starts: see piles.lua
-- How many of each kind it keeps, or nothing if it doesn't refill.
function Refill.keeps(container)
  local memo = container.memo or ""
  return tonumber(memo:match("^tokens:(%d+)$") or memo:match("^mtg%-pile:%a+:(%d+)$")) or container.hasTag("refill") and 1
end

local function single(kind) return kind:match("^%a+:one:") ~= nil end

-- Has it as many of this kind as it should, counting those on their way?
function Refill.full(container, kind)
  return holds(container, kind) + (coming[container.guid .. " " .. kind] or 0) >= (single(kind) and 1 or Refill.keeps(container))
end

local searched = {} -- player colour -> the container they look through
-- container: nil when they are done, or have left.
function Refill.searching(colour, container) searched[colour] = container and container.guid or nil end

-- TTS throws a card out again if the container is being searched or held.
function Refill.ready(container)
  if container.isDestroyed() then return true end
  for _, guid in pairs(searched) do if guid == container.guid then return false end end
  return not container.held_by_color
end

function Refill.left(container, thing)
  local kind, wanted = thing.memo, Refill.keeps(container)
  if not wanted or not kind or kind == "" or single(kind) then return end
  local data, key = thing.getData(), container.guid .. " " .. kind
  local function refill()
    if container.isDestroyed() or holds(container, kind) + (coming[key] or 0) >= wanted then return end
    coming[key] = (coming[key] or 0) + 1
    local p, r, t = container.getPosition(), container.getRotation(), data.Transform
    t.posX, t.posY, t.posZ = p.x, -5, p.z -- under the table, so nobody sees it and it joins a pile at the bottom
    t.rotX, t.rotY, t.rotZ = r.x, r.y, r.z
    data.GUID, data.Locked = nil, false
    spawnObjectData({data = data, callback_function = function(copy)
      coming[key] = coming[key] > 1 and coming[key] - 1 or nil
      if container.isDestroyed() then return copy.destruct() end
      if Refill.ready(container) then return container.putObject(copy) end
      copy.destruct() -- someone opened or took it meanwhile
      Wait.condition(refill, function() return Refill.ready(container) end)
    end})
  end
  Wait.frames(function()
    if Refill.ready(container) then refill() else Wait.condition(refill, function() return Refill.ready(container) end) end
  end, 1)
end

return Refill
