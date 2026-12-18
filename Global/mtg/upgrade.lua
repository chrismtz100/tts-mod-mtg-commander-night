-- For saves from when the boards were smaller: where things on them belong today. Pure maths.
-- board 1: 30 x 24 inches. board 2: the same with side boards. board 3: 36 x 28 with side boards.
-- board 4: 48 x 34, with no side boards and smaller cards. board 5: 32 x 24.68, the mat as wide as the board.
-- Today's is board 6: the same mat and strip, with a column down the right for the piles, tokens and cannon.
local Layout = require("mtg.layout")
local SeatPanel = require("mtg.panels.seat")
local Room = require("mtg.room")
local Upgrade = {}

local PILES = {
  [1] = {deck = {12.95, 9.65}, grave = {12.95, 4.65}, exile = {12.95, -0.35}},
  [3] = {deck = {15.88, 11.56}, grave = {15.88, 6.26}, exile = {15.88, 0.96}},
  [4] = {deck = {21.88, 14.56}, grave = {21.88, 9.26}, exile = {21.88, 3.96}},
  [5] = {deck = {13.5, 9.62}, grave = {13.5, 3.78}, exile = {9.42, 3.78}},
}
PILES[2] = PILES[1]
local ZONES = { -- the command zone moved a few times
  first = {cmdr1 = {-12.95, 9.65}, cmdr2 = {-12.95, 3.25}},
  [1] = {cmdr1 = {-12.95, 7.49}, cmdr2 = {-12.95, 8.39}},
  [2] = {cmdr1 = {-13.41, 9.05}, cmdr2 = {-13.41, 9.95}},
  [3] = {cmdr1 = {-16.3, 10.96}, cmdr2 = {-16.3, 11.86}},
  [4] = {cmdr1 = {-22.34, 13.96}, cmdr2 = {-22.34, 14.86}},
  [5] = {cmdr1 = {-13.96, 8.76}, cmdr2 = {-13.96, 9.66}},
}
-- The old mat: half its width, and its bottom and top edges, in seat inches.
local MATS = {{x = 15, low = -8, high = 12}, {x = 15, low = -8, high = 12}, {x = 18, low = -10, high = 14}, {x = 24, low = -11, high = 17},
  {x = 16, low = -6.34, high = 12.34}}
local DEEP = {12, 12, 14, 17, 12.34} -- half the old board's depth
local OLD_TOKENS = {[4] = {-21.2, -8.7}, [5] = {-13.2, -4.04}} -- where the token bag went on boards 4 and 5
local MAT_HALF = Layout.MAT_W / 2
local LOWEST = SeatPanel.MAT_BOTTOM + 1.8 -- for the middle of a card on the mat
local MAT_TOP = Layout.D / 2

-- board: 1 to 5; first: is it one of the very first saves? partner(colour): has that seat two commanders?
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
    local tokens = OLD_TOKENS[board]
    if tokens and math.abs(lx - tokens[1]) <= 1.7 and math.abs(lz - tokens[2]) <= 1.7 then
      return Room.TOKENS.lx, Room.TOKENS.lz, 0
    end
    if math.abs(lx) > mat.x + 0.5 then -- on a side board: the token bag, a marker or a die
      if lx > 0 and lz < (board == 3 and -5 or 0) then return Room.TOKENS.lx, Room.TOKENS.lz, 0 end
      return Layout.MAT_X + (lx > 0 and 1 or -1) * (MAT_HALF - 3), math.max(LOWEST, math.min(MAT_TOP - 3, lz)), 0
    end
    if board < 3 then return Layout.MAT_X + lx, math.max(LOWEST, lz + 2), 0 end
    -- The same place on the larger mat, in proportion.
    local scale = (MAT_TOP - SeatPanel.MAT_BOTTOM) / (mat.high - mat.low)
    local nz = SeatPanel.MAT_BOTTOM + (lz - mat.low) * scale
    return Layout.MAT_X + lx * MAT_HALF / mat.x, math.max(LOWEST, math.min(MAT_TOP - 1.8, nz)), 0
  end
  return up
end

return Upgrade
