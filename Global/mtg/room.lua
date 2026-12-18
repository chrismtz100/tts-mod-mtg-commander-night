-- Finds clear places on a mat for new piles. Pure maths in seat inches, no TTS calls.
local SeatPanel = require("mtg.panels.seat")
local Layout = require("mtg.layout")
local Room = {}

local HX, HZ, GAP = 1.2, 1.67, 0.35 -- half a card, and the space left around it
Room.HX, Room.HZ = HX, HZ
Room.TOKENS = {lx = Layout.TOKENS.x, lz = Layout.TOKENS.z} -- the marked place in the bottom left corner of the mat
local STEP, LEFT, RIGHT, BOTTOM, TOP = 0.5, -19, 18.5, -8.5, 13 -- between the columns of marked spots, below the Import button

local function clear(things, lx, lz)
  for _, t in ipairs(things) do
    if math.abs(lx - t.lx) < HX + t.hx + GAP and math.abs(lz - t.lz) < HZ + t.hz + GAP then return false end
  end
  return true
end

-- The clear place nearest to this one.
local function nearest(things, lx, lz)
  local found, best
  for x = RIGHT, LEFT, -STEP do -- from the deck spot's side, so most places are ruled out by distance alone
    for z = TOP, BOTTOM, -STEP do
      local d = (x - lx) * (x - lx) + (z - lz) * (z - lz)
      if (not best or d < best) and clear(things, x, z) then found, best = {lx = x, lz = z}, d end
    end
  end
  return found
end

-- things: what lies on the board, as {lx, lz, hx, hz} (centre and half size).
-- want: {deck = bool, commanders = 0 to 2, zone = may the command zone be used, tokens = bool}
-- Returns {deck, commanders, tokens, zone} with places {lx, lz}, or nil if something has no room.
function Room.plan(things, want)
  local taken, spots = {}, SeatPanel.SPOTS
  for i, t in ipairs(things) do taken[i] = t end
  local tokensFree = clear(things, Room.TOKENS.lx, Room.TOKENS.lz)
  -- New piles keep off the cannon, the token bag's place and the last roll.
  for _, corner in ipairs({Layout.CANNON, Layout.TOKENS}) do
    taken[#taken + 1] = {lx = corner.x, lz = corner.z, hx = Layout.CORNER, hz = Layout.CORNER}
  end
  local roll = Layout.LAST_ROLL
  taken[#taken + 1] = {lx = roll.x, lz = roll.z, hx = roll.w / 2, hz = roll.d / 2}
  local function take(place)
    if place then taken[#taken + 1] = {lx = place.lx, lz = place.lz, hx = HX, hz = HZ} end
    return place
  end
  local function at(spot) return {lx = spot.lx, lz = spot.lz} end

  local plan = {commanders = {}, zone = want.zone and want.commanders > 0 and clear(things, spots.cmdr1.lx, spots.cmdr1.lz)
    and (want.commanders < 2 or clear(things, spots.cmdr2.lx, spots.cmdr2.lz))}
  local centre = spots.deck
  if want.deck then
    plan.deck = take(clear(taken, centre.lx, centre.lz) and at(centre) or nearest(taken, centre.lx, centre.lz))
    if not plan.deck then return nil end
    centre = plan.deck
  end
  for i = 1, want.commanders do
    plan.commanders[i] = plan.zone and at(spots["cmdr" .. i]) or take(nearest(taken, centre.lx, centre.lz))
    if not plan.commanders[i] then return nil end
  end
  if want.tokens then
    plan.tokens = take(tokensFree and at(Room.TOKENS) or nearest(taken, centre.lx, centre.lz))
    if not plan.tokens then return nil end
  end
  return plan
end

return Room
