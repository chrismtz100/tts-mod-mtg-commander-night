-- Shoots dice from a seat's cannon onto the middle of its mat and reads them when they stop.
local Board = require("mtg.board")
local Dice = require("mtg.dice")
local Layout = require("mtg.layout")
local Flight = require("mtg/flight")
local Cannon = {}

Cannon.SHOT = "cannon-shot" -- on dice that came out of a cannon and that nobody has picked up since
Cannon.FIRED = "cannon-fired" -- on every die that a cannon has fired, for good: what Clear dice takes away
local GRAVITY = 25          -- TTS's, in inches
local SLOPE = math.sqrt(0.5) -- the barrel points up by 45 degrees
local SIZE = Layout.CANNON_SIZE
local CLEAR = 0.42          -- how far beyond the mouth a shot starts, forward and up, so that it doesn't touch the barrel
-- Where a shot starts: this far in front of the cannon, and this high. The mouth is at 1.33, 2.73 in the model.
local OUT, UP = 1.33 * SIZE + CLEAR, Board.SURFACE_Y + 0.02 + 2.73 * SIZE + CLEAR
local DROP = UP - Board.SURFACE_Y - 0.4
local ROLL = 1              -- dice stop about where they land on the mat, so aim the whole way
local SLOW = 2              -- inches and radians a second: below both, a die has too little left to tip over
local HOLD = 0.25           -- seconds every die must be that slow, its number unchanged, before they are read
local PATIENCE = 6          -- seconds to wait for that

local painted = {} -- seat -> the place in Dice.COLOURS of its last shot's colour

-- The colour of this seat's next shot, never the same twice in a row. All the dice in a shot share it.
function Cannon.colour(seat)
  painted[seat] = Dice.nextColour(painted[seat])
  return Dice.COLOURS[painted[seat]]
end

-- How fast a shot must leave to land `distance` away.
function Cannon.speed(distance)
  return math.sqrt(GRAVITY * distance * distance / (distance + DROP))
end

function Cannon.mouth(cannon)
  local a = math.rad(cannon.yaw)
  return cannon.x + OUT * math.sin(a), UP, cannon.z + OUT * math.cos(a)
end

local function wobble(most) return (math.random() * 2 - 1) * most end

-- Sends a die or coin on its way from the mouth of the cannon. cannon = {x, z, yaw}.
function Cannon.shoot(object, cannon, x, z)
  object.addTag(Cannon.FIRED)
  local mx, my, mz = Cannon.mouth(cannon)
  local a = math.rad(cannon.yaw + wobble(3))
  local far = math.sqrt((x - mx) * (x - mx) + (z - mz) * (z - mz))
  local v = Cannon.speed(far * ROLL) * (1 + wobble(0.03)) * SLOPE
  object.setPosition({mx, my, mz})
  object.setVelocity({v * math.sin(a), v, v * math.cos(a)})
  object.setAngularVelocity({wobble(18), wobble(18), wobble(18)})
end

-- Turns this seat's cannon to x, z, and back a moment after its last shot. Returns it as it then stands.
local turns = {} -- seat -> a number that each turn changes
function Cannon.toward(colour, cannon, x, z)
  local aimed = {x = cannon.x, z = cannon.z, yaw = Flight.heading(x - cannon.x, z - cannon.z)}
  local o = Board.sideObject("cannon", colour)
  if not o then return aimed end
  local turn = (turns[colour] or 0) + 1
  turns[colour] = turn
  o.setRotation({0, aimed.yaw, 0})
  Wait.time(function()
    if turns[colour] ~= turn or o.isDestroyed() then return end
    local p = o.getPosition()
    if math.abs(p.x - cannon.x) < 1 and math.abs(p.z - cannon.z) < 1 then o.setRotation({0, cannon.yaw, 0}) end -- or its seat has moved
  end, 1.5)
  return aimed
end

-- The cannon jumps back and rolls forward again.
function Cannon.recoil(colour, cannon)
  local o = Board.sideObject("cannon", colour)
  if not o then return end
  local a, y = math.rad(cannon.yaw), o.getPosition().y
  for i, step in ipairs({0.45, 0.3, 0.15, 0}) do
    local back = step * SIZE
    Wait.time(function()
      if not o.isDestroyed() then o.setPosition({cannon.x - back * math.sin(a), y, cannon.z - back * math.cos(a)}) end
    end, 0.01 + (i - 1) * 0.09)
  end
end

local function slow(v) return v.x * v.x + v.y * v.y + v.z * v.z < SLOW * SLOW end

-- Calls done(values) when these dice have stopped. Dice that were taken away are left out.
function Cannon.whenStill(dice, done)
  local function report()
    local values = {}
    for _, o in ipairs(dice) do
      if not o.isDestroyed() and not o.held_by_color then values[#values + 1] = Dice.read(o) end
    end
    done(values)
  end
  -- TTS's own `resting` comes about a second after a die's number stops changing: too late to wait for.
  local since, shown = nil, {}
  local function stopped()
    local still = true
    for i, o in ipairs(dice) do
      if not o.isDestroyed() then
        local value = o.getValue()
        if value ~= shown[i] or not slow(o.getVelocity()) or not slow(o.getAngularVelocity()) then still = false end
        shown[i] = value
      end
    end
    if not still then since = nil return false end
    since = since or Time.time
    return Time.time - since >= HOLD
  end
  Wait.time(function() Wait.condition(report, stopped, PATIENCE, report) end, 0.5) -- let the last one leave the barrel
end

-- job: seat, kind, count, cannon {x, z, yaw}, x and z (where to), done(values).
function Cannon.fire(job)
  local dice, launched, colour = {}, 0, Cannon.colour(job.seat)
  for i = 1, job.count do
    Wait.time(function()
      local x, y, z = Cannon.mouth(job.cannon)
      spawnObjectData({data = Dice.data(job.kind, {x, y, z}, {Cannon.SHOT}, job.seat, colour), callback_function = function(o)
        dice[#dice + 1] = o
        Wait.condition(function()
          Wait.frames(function() -- a new object can't be pushed at once
            launched = launched + 1
            if not o.isDestroyed() then
              Cannon.shoot(o, job.cannon, job.x, job.z)
              Cannon.recoil(job.seat, job.cannon)
            end
            if launched == job.count then Cannon.whenStill(dice, job.done) end
          end, 2)
        end, function() return o.isDestroyed() or not o.spawning end, 5)
      end})
    end, 0.02 + (i - 1) * 0.25)
  end
end

local function take(dice, colour)
  for _, o in ipairs(dice) do
    if not o.isDestroyed() and o.hasTag(Cannon.SHOT) and (not colour or o.memo == colour) and not o.held_by_color then o.destruct() end
  end
end

-- Takes away the dice this seat shot, or everyone's, except those someone has picked up since.
function Cannon.clear(colour) take(getObjectsWithTag(Cannon.SHOT), colour) end

-- The same for everyone's, in a moment. Dice fired in the meantime stay.
function Cannon.clearAfter(seconds)
  local dice = getObjectsWithTag(Cannon.SHOT)
  Wait.time(function() take(dice) end, seconds)
end

return Cannon
