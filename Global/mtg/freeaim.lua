-- Free Aim: silly things shot from a cannon to wherever someone points. They touch nothing (see ghost.lua).
local Board = require("mtg.board")
local Cannon = require("mtg.cannon")
local Flight = require("mtg/flight")
local Ghost = require("mtg/ghost")
local FreeAim = {}

FreeAim.KINDS = {"slime", "paper", "fireball", "arrow", "rock", "sheep", "cat", "dog"}
FreeAim.NAMES = {slime = "Slime", paper = "Paper ball", fireball = "Fireball", arrow = "Arrow", rock = "Rock", sheep = "Sheep", cat = "Cat", dog = "Dog"}
local MOST = 12     -- of one person's, at once
local PAUSE = 0.25  -- seconds between one person's shots
local FLY, LAND, STAY, FADE = 1, 0.5, 3, 1 -- seconds. STAY starts with the landing
local GROUND = Board.SURFACE_Y + 0.01

-- scale: how large it is drawn. middle: how high the middle is that it turns about in the air, before scaling;
-- without one it flies nose first. after: what it turns into.
local SORTS = {
  slime = {scale = 1.4, middle = 0.4, after = "splat"}, fireball = {scale = 1.4, after = "scorch"},
  arrow = {scale = 2}, paper = {scale = 1.2, middle = 0.6, rolls = true}, rock = {scale = 1.3, middle = 0.5, rolls = true},
  sheep = {scale = 1.5, middle = 0.9, hops = true}, cat = {scale = 1.5, middle = 0.9, hops = true}, dog = {scale = 1.5, middle = 0.9, hops = true},
}
function FreeAim.isKind(kind) return SORTS[kind] ~= nil end

local last = {}  -- colour of a person -> when they last shot
local lying = {} -- colour of a person -> their shots, the oldest first: {object, over}

local function retire(shot)
  shot.over = true
  if shot.object then Ghost.remove(shot.object) end
end

-- Puts it down with its middle at `at`, tipped forward by `pitch` degrees.
local function tip(o, at, high, pitch, yaw)
  local p, y = math.rad(pitch), math.rad(yaw)
  o.setPosition({at[1] - high * math.sin(p) * math.sin(y), at[2] - high * math.cos(p), at[3] - high * math.sin(p) * math.cos(y)})
  o.setRotation({pitch % 360, yaw, 0})
end

local function land(shot, sort, at, yaw, high)
  local o = shot.object
  local function alive() return not shot.over and not shot.object.isDestroyed() end
  Wait.time(function()
    shot.fading = true
    if alive() then Ghost.fade(shot.object, FADE) end
  end, STAY)
  if sort.after then -- it swells or flattens, and becomes the mark it leaves
    Ghost.animate(0.2, function(t)
      if not alive() then return end
      local wide, tall = sort.scale * (1 + 0.6 * t), sort.scale * (sort.after == "splat" and 1 - 0.8 * t or 1 + 0.6 * t)
      o.setScale({wide, tall, wide})
    end, function()
      if not alive() then return end
      Ghost.spawn(sort.after, at, {yaw = yaw, scale = 0.8, memo = o.memo}, function(mark)
        if shot.fading or not alive() then return Ghost.remove(mark) end -- it took too long to load
        Ghost.remove(o)
        shot.object = mark
        Ghost.animate(LAND - 0.2, function(t) if alive() then mark.setScale({0.8 + 0.8 * t, 1, 0.8 + 0.8 * t}) end end)
      end)
    end)
  elseif sort.rolls then
    local a = math.rad(yaw)
    Ghost.animate(LAND, function(t)
      local d = 0.8 * (1 - (1 - t) * (1 - t))
      if alive() then tip(o, {at[1] + d * math.sin(a), at[2] + high, at[3] + d * math.cos(a)}, high, 120 * d, yaw) end
    end)
  elseif sort.hops then
    Ghost.animate(LAND, function(t)
      local up = math.abs(math.sin(2 * math.pi * t)) * (t < 0.5 and 0.8 or 0.35)
      if alive() then o.setPosition({at[1], at[2] + up, at[3]}); o.setRotation({0, yaw + 180, 0}) end
    end)
  else
    o.setPosition({at[1], at[2] - 0.1 * sort.scale, at[3]}) -- it sticks in the table
    o.setRotation({60, yaw, 0})
  end
end

-- job: who (the colour of the person), seat, kind, cannon {x, z, yaw}, x and z (where to). False if it is too soon.
function FreeAim.fire(job)
  if Time.time - (last[job.who] or -1) < PAUSE - 0.01 then return false end
  last[job.who] = Time.time
  local mine = {}
  for _, shot in ipairs(lying[job.who] or {}) do
    if not shot.over and not (shot.object and shot.object.isDestroyed()) then mine[#mine + 1] = shot end
  end
  while #mine >= MOST do retire(table.remove(mine, 1)) end
  local shot, sort = {}, SORTS[job.kind]
  mine[#mine + 1], lying[job.who] = shot, mine

  local aimed = Cannon.toward(job.seat, job.cannon, job.x, job.z)
  Cannon.recoil(job.seat, aimed)
  local mx, my, mz = Cannon.mouth(aimed)
  local from, to, yaw, high = {mx, my, mz}, {job.x, GROUND, job.z}, aimed.yaw, (sort.middle or 0) * sort.scale
  local dx, dz = job.x - mx, job.z - mz
  local far = math.sqrt(dx * dx + dz * dz)
  local peak = 3 + far * 0.2
  Ghost.spawn(job.kind, from, {yaw = yaw, scale = sort.scale, memo = job.who}, function(o)
    if shot.over then return Ghost.remove(o) end
    shot.object = o
    Ghost.animate(FLY, function(t)
      if shot.over or o.isDestroyed() then return end
      local p = Flight.arc(from, to, t, peak)
      if sort.middle then return tip(o, {p[1], p[2] + high * t, p[3]}, high, 720 * t, yaw) end
      local ahead = Flight.arc(from, to, t + 0.01, peak)
      o.setPosition(p)
      local pitch = math.deg(math.atan((p[2] - ahead[2]) / math.max(0.001, far * 0.01))) % 360
      if job.kind == "fireball" then
        -- Turn about the flight axis and let the flames stretch in short, uneven pulses.
        local pulse = math.sin(43*t) + .5*math.sin(73*t)
        local width = sort.scale * (1 - .037*pulse)
        o.setScale({width, width, sort.scale * (1 + .123*pulse)})
        o.setRotation({pitch, yaw, (411*t + 8*math.sin(17*t)) % 360})
      elseif t < 0.99 then o.setRotation({pitch, yaw, 0}) end
    end, function()
      if not shot.over and not o.isDestroyed() then land(shot, sort, to, yaw, high) end
    end)
  end)
  return true
end

-- Takes away this person's shots.
function FreeAim.clear(who)
  for _, shot in ipairs(lying[who] or {}) do retire(shot) end
  lying[who] = nil
end

return FreeAim
