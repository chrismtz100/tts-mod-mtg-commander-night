-- For saves from when the boards were smaller: where things on them belong today. Pure maths.
-- board 1: 30 x 24 inches. board 2: the same with side boards. board 3: 36 x 28 with side boards.
-- board 4: 48 x 34, with no side boards and smaller cards. board 5: 32 x 24.68, the mat as wide as the board.
-- board 6: the same mat and strip, with a column down the right for the piles, tokens and cannon.
-- board 7: board 6 with the places in that column the size of a card and closer together.
-- board 8: board 7 with an empty column down the left as well, so the mat is in the middle.
-- board 9: the command zone and the tokens are in the left column, and the strip is less deep.
-- board 10: the command zone is in the middle of that column.
-- board 11: the command zone is lower, with the player's time above it.
-- board 12: deck, grave and exile are lower, with Import above them.
-- board 13: those three are back where they were in board 11, with Import below them.
-- board 14: all four are a little lower, with space above the deck.
-- board 15: the boards are the same, but the community board takes the place of the console and the chest.
-- board 16: the community board is wider, with piles of cards on its right.
-- Board 17: the tokens are just below the command zone, with mana below them.
-- Board 18 widens the columns and deepens the control strip.
local Layout = require("mtg.layout")
local SeatPanel = require("mtg.panels.seat")
local Room = require("mtg.room")
local Upgrade = {}

local PILES = {
  [1] = {deck = {12.95, 9.65}, grave = {12.95, 4.65}, exile = {12.95, -0.35}},
  [3] = {deck = {15.88, 11.56}, grave = {15.88, 6.26}, exile = {15.88, 0.96}},
  [4] = {deck = {21.88, 14.56}, grave = {21.88, 9.26}, exile = {21.88, 3.96}},
  [5] = {deck = {13.5, 9.62}, grave = {13.5, 3.78}, exile = {9.42, 3.78}},
  [6] = {deck = {16, 9.66}, grave = {16, 4.02}, exile = {16, -1.62}},
  [7] = {deck = {16, 9.9}, grave = {16, 5.18}, exile = {16, 0.46}},
  [8] = {deck = {18.7, 9.9}, grave = {18.7, 5.18}, exile = {18.7, 0.46}},
  [9] = {deck = {18.7, 9.6}, grave = {18.7, 4.88}, exile = {18.7, 0.16}},
  [12] = {deck = {18.7, 8.52}, grave = {18.7, 3.8}, exile = {18.7, -0.92}},
  [14] = {deck = {18.7, 8.74}, grave = {18.7, 4.02}, exile = {18.7, -0.7}},
}
PILES[2], PILES[10], PILES[11], PILES[13] = PILES[1], PILES[9], PILES[9], PILES[9]
local ZONES = { -- the command zone moved a few times
  first = {cmdr1 = {-12.95, 9.65}, cmdr2 = {-12.95, 3.25}},
  [1] = {cmdr1 = {-12.95, 7.49}, cmdr2 = {-12.95, 8.39}},
  [2] = {cmdr1 = {-13.41, 9.05}, cmdr2 = {-13.41, 9.95}},
  [3] = {cmdr1 = {-16.3, 10.96}, cmdr2 = {-16.3, 11.86}},
  [4] = {cmdr1 = {-22.34, 13.96}, cmdr2 = {-22.34, 14.86}},
  [5] = {cmdr1 = {-13.96, 8.76}, cmdr2 = {-13.96, 9.66}},
  [6] = {cmdr1 = {-16.66, 8.76}, cmdr2 = {-16.66, 9.66}},
  [7] = {cmdr1 = {-16.66, 8.76}, cmdr2 = {-16.66, 9.66}},
  [8] = {cmdr1 = {-13.96, 8.76}, cmdr2 = {-13.96, 9.66}},
  [9] = {cmdr1 = {-19.6, 8.7}, cmdr2 = {-19.6, 9.6}},
  [10] = {cmdr1 = {-18.7, 8.7}, cmdr2 = {-18.7, 9.6}},
  [11] = {cmdr1 = {-18.7, 7.7}, cmdr2 = {-18.7, 8.6}},
  [12] = {cmdr1 = {-18.7, 7.7}, cmdr2 = {-18.7, 8.6}},
  [13] = {cmdr1 = {-18.7, 7.7}, cmdr2 = {-18.7, 8.6}},
  [14] = {cmdr1 = {-18.7, 7.7}, cmdr2 = {-18.7, 8.6}},
}
-- The old mat: half its width, and its bottom and top edges, in seat inches.
local MATS = {{x = 15, low = -8, high = 12}, {x = 15, low = -8, high = 12}, {x = 18, low = -10, high = 14}, {x = 24, low = -11, high = 17},
  {x = 16, low = -6.34, high = 12.34}}
local DEEP = {12, 12, 14, 17, 12.34, 12.34, 12.34, 12.34, 12.04, 12.04, 12.04, 12.04, 12.04, 12.04} -- half the old board's depth
local OLD_TOKENS = {[4] = {-21.2, -8.7}, [5] = {-13.2, -4.04}, [6] = {16, -6.24}, [7] = {16, -4.26}, [8] = {18.7, -4.26}, [9] = {-18.7, -8.76}, [10] = {-18.7, -8.76}, [11] = {-18.7, -8.76}, [12] = {-18.7, -8.76}, [13] = {-18.7, -8.76}, [14] = {-18.7, -8.76}, [15] = {-18.7, -8.76}, [16] = {-18.7, -8.76}} -- where the token bag went since board 4
local MAT_HALF = Layout.MAT_W / 2
local SHIFT = {[6] = 2.7, [7] = 2.7, [8] = 0, [9] = 0, [10] = 0, [11] = 0, [12] = 0, [13] = 0, [14] = 0} -- how far left of the board's middle the mat's was
local LOWEST = SeatPanel.MAT_BOTTOM + 1.8 -- for the middle of a card on the mat
local MAT_TOP = Layout.D / 2

-- board: 1 to 17; first: is it one of the very first saves? partner(colour): has that seat two commanders?
local function onTokens(board, lx, lz)
  local at = OLD_TOKENS[board]
  return at and math.abs(lx - at[1]) <= 1.7 and math.abs(lz - at[2]) <= 1.7
end

function Upgrade.new(board, first, partner)
  if board >= 15 then
    local shift = Layout.D / 2 - 12.04
    return {hand = shift, place = function(_, lx, lz)
      if onTokens(board, lx, lz) then return Room.TOKENS.lx, Room.TOKENS.lz, 0 end
      if math.abs(lx) > 16 then lx = lx + (lx > 0 and 1 or -1) * (Layout.SIDE_X - 18.7) end
      return lx, lz + shift - (lx > 16 and 0.1 or 0), 0
    end}
  end
  local zone, piles, mat = ZONES[board == 1 and first and "first" or board], PILES[board], MATS[board]
  local up = {hand = Layout.D / 2 - DEEP[board]} -- the hand and the mat's top edge are this much further from the board's middle
  function up.place(colour, lx, lz)
    local name, best = nil, nil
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
    if onTokens(board, lx, lz) then return Room.TOKENS.lx, Room.TOKENS.lz, 0 end
    if SHIFT[board] then return lx + SHIFT[board], lz + up.hand, 0 end -- the same mat: the rest keeps its place on it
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
