-- For saves from when the boards were smaller: where things on them belong today. Pure maths.
-- board 1: 30 x 24 inches. board 2: the same with side boards. Today's is board 3.
local Layout = require("mtg.layout")
local SeatPanel = require("mtg.panels.seat")
local Upgrade = {}

local PILES = {deck = {12.95, 9.65}, grave = {12.95, 4.65}, exile = {12.95, -0.35}}
local ZONES = { -- the command zone moved twice
  first = {cmdr1 = {-12.95, 9.65}, cmdr2 = {-12.95, 3.25}},
  [1] = {cmdr1 = {-12.95, 7.49}, cmdr2 = {-12.95, 8.39}},
  [2] = {cmdr1 = {-13.41, 9.05}, cmdr2 = {-13.41, 9.95}},
}
local LOWEST = SeatPanel.MAT_BOTTOM + 1.8 -- for the middle of a card on the mat

-- board: 1 or 2; first: is it one of the very first saves? partner(colour): has that seat two commanders?
function Upgrade.new(board, first, partner)
  local zone = ZONES[board == 1 and first and "first" or board]
  local up = {hand = Layout.D / 2 - 12} -- the hand is this much further from the board's middle
  function up.place(colour, lx, lz)
    local name, best
    local function try(spot, at)
      local dx, dz = math.abs(lx - at[1]), math.abs(lz - at[2])
      if dx <= 1.35 and dz <= 1.85 and (not best or dz < best) then name, best = spot, dz end
    end
    for spot, at in pairs(PILES) do try(spot, at) end
    try("cmdr1", zone.cmdr1)
    if partner(colour) then try("cmdr2", zone.cmdr2) end
    if name then
      local spot = SeatPanel.SPOTS[name]
      return spot.lx, spot.lz, name == "cmdr1" and 0.1 or 0
    end
    local side = lx > 15 and 1 or lx < -15 and -1 or 0
    if side ~= 0 then return lx + side * 3, lz + (side > 0 and lz < -5 and -3 or 2), 0 end -- the token bag's place went down
    return lx, math.max(LOWEST, lz + 2), 0
  end
  return up
end

return Upgrade
