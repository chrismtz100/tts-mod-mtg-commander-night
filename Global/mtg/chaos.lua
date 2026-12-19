-- Chaos Aim: one shot that destroys everything on one board. A dark orb opens a hole that pulls it all in; a nuke
-- counts down first and blows it up. Runs while the table is held still (see Mover.alone). What goes is up to
-- global.lua; here it is only made to look good.
local Board = require("mtg.board")
local Cannon = require("mtg.cannon")
local Flight = require("mtg/flight")
local Ghost = require("mtg/ghost")
local Chaos = {}

local MEMO = "chaos" -- on its ghosts, to tell them from Free Aim's
local GROUND = Board.SURFACE_Y + 0.01
local LOADING = 8 -- seconds to wait for the models, at most
local AWAY = -10  -- where they wait, under the floor
local FLAME = {1, 0.5, 0.12}
local PROPS = {orb = {"orb", "hole"}, nuke = {"nuke", "blast", "cloud"}}
function Chaos.isKind(kind) return PROPS[kind] ~= nil end

-- Removes what a shot left behind, whether it ended well or not. What it had begun to destroy goes too.
function Chaos.tidy()
  Ghost.clear(MEMO)
  for _, o in ipairs(getObjectsWithTag(Ghost.DOOMED)) do if not o.isDestroyed() then o.destruct() end end
end

-- job: kind ("orb" or "nuke"), seat, cannon {x, z, yaw}, x and z (where to), radius (of the hole), inside(x, z): whether
-- it is on that board, things(): what to destroy, asked for when it lands, alarm(n, lit): the countdown, nil at its end.
-- Calls release() when all is over.
function Chaos.fire(job, release)
  local props, over = {}, false
  local function finish()
    if over then return end
    over = true
    job.alarm(nil)
    Chaos.tidy()
    release()
  end
  -- Every later step goes through this: if one fails, the shot ends and the table is free.
  local function safely(step)
    return function(...)
      if over then return end
      local ok, err = pcall(step, ...)
      if not ok then print("Chaos Aim: " .. tostring(err)); finish() end
    end
  end
  local function after(seconds, step) Wait.time(safely(step), seconds) end
  local function animate(seconds, step, done) Ghost.animate(seconds, safely(step), safely(done or function() end)) end
  -- A model that never loaded is simply not seen.
  local function show(name, at, scale, yaw, pitch, tall)
    local o = props[name]
    if not o or o.isDestroyed() then return end
    o.setPosition(at); o.setScale({scale, tall or scale, scale}); o.setRotation({(pitch or 0) % 360, (yaw or 0) % 360, 0})
  end
  local function tint(name, c, a)
    local o = props[name]
    if o and not o.isDestroyed() then o.setColorTint({c[1], c[2], c[3], a}) end
  end
  local function hide(name) show(name, {job.x, AWAY, job.z}, 1) end

  -- Everything on the board, the nearest first, with how it lies now.
  local function seize()
    local list = {}
    for _, o in ipairs(job.things()) do
      local p, r, size = o.getPosition(), o.getRotation(), o.getScale()
      local dx, dz = p.x - job.x, p.z - job.z
      o.addTag(Ghost.DOOMED)
      Ghost.make(o)
      list[#list + 1] = {o = o, at = {p.x, p.y, p.z}, turned = {r.x, r.y, r.z}, size = {size.x, size.y, size.z}, far = math.sqrt(dx * dx + dz * dz)}
    end
    table.sort(list, function(a, b) return a.far < b.far end)
    return list
  end
  local function move(thing, at, scale, spin, tilt)
    if thing.o.isDestroyed() then return end
    thing.o.setPosition(at)
    thing.o.setRotation({thing.turned[1] + tilt, thing.turned[2] + spin, thing.turned[3]})
    thing.o.setScale({thing.size[1] * scale, thing.size[2] * scale, thing.size[3] * scale})
  end
  local function destroy(thing) if not thing.o.isDestroyed() then thing.o.destruct() end end

  local function fly(name, seconds, peak, scale, landed)
    local aimed = Cannon.toward(job.seat, job.cannon, job.x, job.z)
    Cannon.recoil(job.seat, aimed)
    local mx, my, mz = Cannon.mouth(aimed)
    local from, to = {mx, my, mz}, {job.x, GROUND, job.z}
    local far = math.sqrt((job.x - mx) * (job.x - mx) + (job.z - mz) * (job.z - mz))
    animate(seconds, function(t)
      local p, pitch = Flight.arc(from, to, t, peak), 85
      if t < 0.99 then pitch = math.deg(math.atan((p[2] - Flight.arc(from, to, t + 0.01, peak)[2]) / math.max(0.001, far * 0.01))) end
      show(name, p, scale, aimed.yaw, pitch)
    end, landed)
  end

  local function swallow()
    local things, R, PULL, TRAVEL = seize(), job.radius, 3, 1.5
    local most = math.max(1, things[1] and things[#things].far or 1)
    animate(0.3, function(t) show("orb", {job.x, GROUND - 2 * t, job.z}, 1.2) end, function() hide("orb") end)
    animate(PULL, function(t)
      show("hole", {job.x, GROUND, job.z}, math.max(0.05, R * math.min(1, t * 1.25)), t * 900, 0, 1)
      for _, thing in ipairs(things) do
        local k = (t * PULL - (PULL - TRAVEL) * thing.far / most) / TRAVEL
        if k >= 1 then destroy(thing)
        elseif k > 0 then
          local at, scale = Flight.spiral(thing.at, {job.x, GROUND + 0.1, job.z}, k)
          move(thing, at, scale, -540 * k * k, 0)
        end
      end
    end, function()
      for _, thing in ipairs(things) do destroy(thing) end
      animate(0.6, function(t) show("hole", {job.x, GROUND, job.z}, math.max(0.05, R * (1 - t * t)), 900 + 400 * t, 0, 1) end, finish)
    end)
  end

  local function explode()
    local things = seize()
    hide("nuke")
    animate(1.4, function(t) -- a white flash, then a growing ball of fire
      local scale = t < 0.1 and 2 + 40 * t or 6 + 5 * (t - 0.1) / 0.9
      show("blast", {job.x, GROUND - scale * 0.6, job.z}, scale, 60 * t)
      tint("blast", t < 0.1 and {1, 1, 1} or FLAME, t < 0.5 and 1 or 2 - 2 * t)
      for i, thing in ipairs(things) do
        move(thing, Flight.blast(thing.at, {job.x, GROUND, job.z}, t, job.inside), 1 - 0.7 * t * t, (i % 2 == 0 and 500 or -500) * t, 35 * t)
      end
    end, function()
      hide("blast")
      for _, thing in ipairs(things) do destroy(thing) end
    end)
    after(0.5, function()
      animate(2.6, function(t)
        local grown = 1 - (1 - t) * (1 - t)
        show("cloud", {job.x, GROUND + 1.5 * t, job.z}, 1 + 4 * grown, 40 * t)
        tint("cloud", {1, 1, 1}, t < 0.6 and 1 or (1 - t) / 0.4)
      end, finish)
    end)
  end

  local function countdown(half) -- in half seconds, so that it flashes
    if half == 10 then
      job.alarm(nil)
      return fly("nuke", 2.5, 22, 1.5, explode)
    end
    job.alarm(5 - math.floor(half / 2), half % 2 == 0)
    after(0.5, function() countdown(half + 1) end)
  end

  local began = false
  local begin = safely(function()
    if began then return end
    began = true
    if job.kind == "nuke" then countdown(0) else fly("orb", 1.5, 9, 1.2, swallow) end
  end)
  local left = #PROPS[job.kind]
  for _, name in ipairs(PROPS[job.kind]) do
    Ghost.spawn(name, {job.x, AWAY, job.z}, {memo = MEMO}, function(o)
      if over then return Ghost.remove(o) end
      props[name], left = o, left - 1
      if left == 0 then begin() end
    end)
  end
  Wait.time(begin, LOADING)
end

return Chaos
