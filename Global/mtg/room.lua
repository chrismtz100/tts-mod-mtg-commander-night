-- Finds clear places on a mat for new piles. Pure maths in seat inches, no TTS calls.
local SeatPanel = require("mtg.panels.seat")
local Layout = require("mtg.layout")
local Cards = require("mtg.cards")
local Room = {}

local HX, HZ, GAP = Cards.W / 2 + 0.05, Cards.D / 2 + 0.1, 0.35 -- half a card, and the space left around it
Room.HX, Room.HZ = HX, HZ
Room.TOKENS = {lx = Layout.TOKENS.x, lz = Layout.TOKENS.z} -- the marked place in the left column
-- Where a new pile's middle may be: on the mat. Every marked place is in a column beside it.
local LEFT = Layout.MAT_LEFT + 0.3 + HX
local RIGHT = Layout.MAT_RIGHT - 0.3 - HX
local TOP = Layout.D / 2 - 0.3 - HZ
local BOTTOM = SeatPanel.MAT_BOTTOM + 0.85 + HZ
local STEP = 0.5

local SNUG = 0.05 -- the gap kept around a marked place: those in the columns are close together
local function clear(things, lx, lz, gap)
  gap = gap or GAP
  for _, t in ipairs(things) do
    if math.abs(lx - t.lx) < HX + t.hx + gap and math.abs(lz - t.lz) < HZ + t.hz + gap then return false end
  end
  return true
end

-- The clear place nearest to this one.
local function nearest(things, lx, lz)
  local found, best = nil, nil
  for x = RIGHT, LEFT, -STEP do -- from the deck spot's side, so most places are ruled out by distance alone
    for z = TOP, BOTTOM, -STEP do
      local d = (x - lx) * (x - lx) + (z - lz) * (z - lz)
      if (not best or d < best) and clear(things, x, z) then found, best = {lx = x, lz = z}, d end
    end
  end
  return found
end

-- things: what lies on the board, as {lx, lz, hx, hz} (centre and half size).
-- want: {deck = bool, commanders = 0 to 2, zone = may the command zone be used, tokens = bool,
-- near = {lx, lz}, where new cards should be close to; the deck spot if not given}
-- Returns {deck, commanders, tokens, zone} with places {lx, lz}, or nil if something has no room.
function Room.plan(things, want)
  local taken, spots = {}, SeatPanel.SPOTS
  for i, t in ipairs(things) do taken[i] = t end
  local tokensFree = clear(things, Room.TOKENS.lx, Room.TOKENS.lz, SNUG)
  local function take(place)
    if place then taken[#taken + 1] = {lx = place.lx, lz = place.lz, hx = HX, hz = HZ} end
    return place
  end
  local function at(spot) return {lx = spot.lx, lz = spot.lz} end

  local plan = {commanders = {}, zone = want.zone and want.commanders > 0 and clear(things, spots.cmdr1.lx, spots.cmdr1.lz, SNUG)
    and (want.commanders < 2 or clear(things, spots.cmdr2.lx, spots.cmdr2.lz, SNUG))}
  local centre = want.near or spots.deck
  if want.deck then
    plan.deck = take(clear(taken, centre.lx, centre.lz, SNUG) and at(centre) or nearest(taken, centre.lx, centre.lz))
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
