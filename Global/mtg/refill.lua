-- Bags tagged "refill" never run out: when something leaves, a copy goes back in. Things of one kind
-- share a memo, and one of each kind is enough.
local Refill = {}

local coming = {} -- bag and kind -> true while the copy is on its way

local function holds(bag, kind)
  for _, inside in ipairs(bag.getObjects()) do if inside.memo == kind then return true end end
  return false
end

function Refill.left(bag, thing)
  local kind = thing.memo
  if not bag.hasTag("refill") or not kind or kind == "" then return end
  local data, key = thing.getData(), bag.guid .. " " .. kind
  Wait.frames(function()
    if coming[key] or bag.isDestroyed() or holds(bag, kind) then return end
    coming[key] = true
    local p, t = bag.getPosition(), data.Transform
    t.posX, t.posY, t.posZ = p.x, -5, p.z -- under the table, so nobody sees it
    data.GUID, data.Locked = nil, false
    spawnObjectData({data = data, callback_function = function(copy)
      coming[key] = nil
      if bag.isDestroyed() then copy.destruct() else bag.putObject(copy) end
    end})
  end, 1)
end

return Refill
