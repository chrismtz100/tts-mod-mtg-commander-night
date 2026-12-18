-- For saves from when the boards were smaller: where things on them belong today. Pure maths.
-- board 1: 30 x 24 inches. board 2: the same with side boards. board 3: 36 x 28 with side boards.
-- Today's is board 4: 48 x 34, with no side boards.
local Layout = require("mtg.layout")
local SeatPanel = require("mtg.panels.seat")
local Room = require("mtg.room")
local Upgrade = {}

local PILES = {
  [1] = {deck = {12.95, 9.65}, grave = {12.95, 4.65}, exile = {12.95, -0.35}},
  [3] = {deck = {15.88, 11.56}, grave = {15.88, 6.26}, exile = {15.88, 0.96}},
}
PILES[2] = PILES[1]
local ZONES = { -- the command zone moved a few times
  first = {cmdr1 = {-12.95, 9.65}, cmdr2 = {-12.95, 3.25}},
  [1] = {cmdr1 = {-12.95, 7.49}, cmdr2 = {-12.95, 8.39}},
  [2] = {cmdr1 = {-13.41, 9.05}, cmdr2 = {-13.41, 9.95}},
  [3] = {cmdr1 = {-16.3, 10.96}, cmdr2 = {-16.3, 11.86}},
}
-- The old mat: half its width, and its bottom and top edges, in seat inches.
local MATS = {{x = 15, low = -8, high = 12}, {x = 15, low = -8, high = 12}, {x = 18, low = -10, high = 14}}
local DEEP = {12, 12, 14} -- half the old board's depth
local LOWEST = SeatPanel.MAT_BOTTOM + 1.8 -- for the middle of a card on the mat
local MAT_TOP = Layout.D / 2

-- board: 1 to 3; first: is it one of the very first saves? partner(colour): has that seat two commanders?
function Upgrade.new(board, first, partner)
  local zone, piles, mat = ZONES[board == 1 and first and "first" or board], PILES[board], MATS[board]
  local up = {hand = Layout.D / 2 - DEEP[board]} -- the hand is this much further from the board's middle
  function up.place(colour, lx, lz)
    local name, best
    local function try(spot, at)
      local dx, dz = math.abs(lx - at[1]), math.abs(lz - at[2])
      if dx <= 1.35 and dz <= 1.85 and (not best or dz < best) then name, best = spot, dz end
    end
    for spot, at in pairs(piles) do try(spot, at) end
    try("cmdr1", zone.cmdr1)
    if partner(colour) then try("cmdr2", zone.cmdr2) end
    if name then
      local spot = SeatPanel.SPOTS[name]
      return spot.lx, spot.lz, name == "cmdr1" and 0.1 or 0
    end
    if math.abs(lx) > mat.x + 0.5 then -- on a side board: the token bag, a marker or a die
      if lx > 0 and lz < (board == 3 and -5 or 0) then return Room.TOKENS.lx, Room.TOKENS.lz, 0 end
      return lx > 0 and Layout.HALF - 3 or -(Layout.HALF - 3), math.max(LOWEST, math.min(MAT_TOP - 3, lz)), 0
    end
    if board < 3 then return lx, math.max(LOWEST, lz + 2), 0 end
    -- The same place on the larger mat, in proportion.
    local scale = (MAT_TOP - SeatPanel.MAT_BOTTOM) / (mat.high - mat.low)
    local nz = SeatPanel.MAT_BOTTOM + (lz - mat.low) * scale
    return lx * Layout.HALF / mat.x, math.max(LOWEST, math.min(MAT_TOP - 1.8, nz)), 0
  end
  return up
end

return Upgrade
