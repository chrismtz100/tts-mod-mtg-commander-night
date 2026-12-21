-- Things the script moves by itself and that touch nothing: what the cannon shoots for fun, and its effects.
-- They are locked, can't be picked up and have no colliders, so cards and dice don't notice them.
local Board = require("mtg.board")
local Ghost = {}

Ghost.TAG = "mtg-ghost"     -- on every one of them
Ghost.DOOMED = "mtg-doomed" -- on players' things that are being destroyed
local HIDDEN = -10 -- where new ones wait, under the floor. TTS gives them a collider, and another once the model has loaded
local WHITE = {1, 1, 1}
local painted = {} -- guid -> {r, g, b}

-- Makes anything touch nothing.
function Ghost.make(object)
  object.locked, object.interactable = true, false
  for _, c in ipairs(object.getComponentsInChildren()) do
    if c.name:find("Collider") then c.set("enabled", false) end
  end
end

-- mesh: a model in assets/mesh/arcane. at = {x, y, z}. options: yaw, scale, colour {r, g, b}, memo. ready(object) is
-- called once it is in its place.
function Ghost.spawn(mesh, at, options, ready)
  local yaw, scale, colour = options.yaw or 0, options.scale or 1, options.colour or WHITE
  local url = Board.BASE .. "mesh/"
  local custom = mesh == "fireball" or mesh == "rock"
  local file = custom and mesh .. "-v2" or mesh
  local texture = custom and file or "enamel"
  spawnObjectData({data = {Name = "Custom_Model", Tags = {Ghost.TAG}, Memo = options.memo or "", Locked = true, Grid = false, Snap = false,
    ColorDiffuse = {r = colour[1], g = colour[2], b = colour[3]},
    Transform = {posX = at[1], posY = HIDDEN, posZ = at[3], rotX = 0, rotY = yaw, rotZ = 0, scaleX = scale, scaleY = scale, scaleZ = scale},
    CustomMesh = {MeshURL = url .. "arcane/" .. file .. ".obj", DiffuseURL = url .. "arcane/" .. texture .. ".png", NormalURL = "", ColliderURL = url .. "marker.obj",
      Convex = true, MaterialIndex = 3, TypeIndex = 0, CastShadows = true}}, callback_function = function(o)
    Wait.condition(function()
      if o.isDestroyed() then return end
      Ghost.make(o)
      painted[o.guid] = colour
      o.setPosition(at)
      ready(o)
    end, function() return o.isDestroyed() or not (o.spawning or o.loading_custom) end)
  end})
end

-- Calls step(t) every frame, t going from 0 to 1, and then done().
function Ghost.animate(seconds, step, done)
  local began = Time.time
  local function frame()
    local t = math.min(1, (Time.time - began) / seconds)
    step(t)
    if t < 1 then return Wait.frames(frame, 1) end
    if done then done() end
  end
  Wait.frames(frame, 1)
end

-- Lets it fade, then removes it.
function Ghost.fade(object, seconds)
  if object.isDestroyed() then return end
  local c = painted[object.guid] or WHITE
  Ghost.animate(seconds, function(t)
    if not object.isDestroyed() then object.setColorTint({c[1], c[2], c[3], 1 - t}) end
  end, function() Ghost.remove(object) end)
end

function Ghost.remove(object)
  if object.isDestroyed() then return end
  painted[object.guid] = nil
  object.destruct()
end

-- Removes them all, or those with this memo.
function Ghost.clear(memo)
  for _, o in ipairs(getObjectsWithTag(Ghost.TAG)) do if not memo or o.memo == memo then Ghost.remove(o) end end
end

-- For loading: removes what was saved in the middle of a shot.
function Ghost.recover()
  for _, tag in ipairs({Ghost.TAG, Ghost.DOOMED}) do
    for _, o in ipairs(getObjectsWithTag(tag)) do if not o.isDestroyed() then o.destruct() end end
  end
end

return Ghost
