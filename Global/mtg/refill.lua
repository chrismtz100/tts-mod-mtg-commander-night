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

local function keeps(container)
  return tonumber((container.memo or ""):match("^tokens:(%d+)$")) or container.hasTag("refill") and 1
end

function Refill.left(container, thing)
  local kind, wanted = thing.memo, keeps(container)
  if not wanted or not kind or kind == "" then return end
  local data, key = thing.getData(), container.guid .. " " .. kind
  Wait.frames(function()
    if container.isDestroyed() or holds(container, kind) + (coming[key] or 0) >= wanted then return end
    coming[key] = (coming[key] or 0) + 1
    local p, r, t = container.getPosition(), container.getRotation(), data.Transform
    t.posX, t.posY, t.posZ = p.x, -5, p.z -- under the table, so nobody sees it and it joins a pile at the bottom
    t.rotX, t.rotY, t.rotZ = r.x, r.y, r.z
    data.GUID, data.Locked = nil, false
    spawnObjectData({data = data, callback_function = function(copy)
      coming[key] = coming[key] > 1 and coming[key] - 1 or nil
      if container.isDestroyed() then copy.destruct() else container.putObject(copy) end
    end})
  end, 1)
end

return Refill
