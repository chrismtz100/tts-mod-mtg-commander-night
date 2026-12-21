-- Where seats, life totals and the table go. Pure maths, no TTS calls.
-- x is right, z runs from the bottom row to the top row, yaw is clockwise from above.
-- A seat with yaw 0 is at the bottom, facing +z. A pose is {x, z, yaw}.
-- A seat is a board of W x D; HALF is half its width. The playmat (12:7) is at the end
-- nearest the middle, between two columns, and the strip below it,  holds the controls
-- and commander damage or counters. Down the left column, from the top: the command zone, the token pile's
-- place and mana. Down the right one: the deck, the grave, exile, Import, the dice cannon and what it rolled.
local Layout = {}

-- The mat is a real 24 x 14 inch playmat in proportion to the cards (see Cards.SCALE): about ten
-- cards across and four deep. 18.68 rather than 18.67 keeps the panel's pixels whole.
Layout.MAT_W, Layout.MAT_D = 32, 18.68 -- the playmat, at the end nearest the middle
Layout.SIDE = 5.6 -- each side column
Layout.W, Layout.D, Layout.GAP, Layout.RIM = Layout.MAT_W + 2 * Layout.SIDE, (Layout.MAT_W + 2 * Layout.SIDE) * 7 / 12, 2, 1.8
Layout.HALF = Layout.W / 2
Layout.MAT_X = 0 -- the playmat's middle is the board's
Layout.MAT_LEFT = Layout.MAT_X - Layout.MAT_W / 2 -- its left edge, where the left column ends
Layout.MAT_RIGHT = Layout.MAT_X + Layout.MAT_W / 2 -- its right edge, where the right column starts
Layout.SIDE_X = Layout.HALF - Layout.SIDE / 2 -- the middle of the right column
Layout.MAT_BOTTOM = Layout.D / 2 - Layout.MAT_D -- its bottom edge; the strip is below it
Layout.RECT_HALF_GAP, Layout.MIN_R = 8, 16.5
Layout.EXTRAS_W = 18 -- the strip added on the left for the community board and loose pieces
Layout.FACE = {size = 96, x = Layout.MAT_LEFT + 3.28, z = Layout.MAT_BOTTOM - 1.76} -- the player's picture: pixels across, and its middle on the board
local W, D, GAP, RIM, HALF = Layout.W, Layout.D, Layout.GAP, Layout.RIM, Layout.HALF

-- Columns of seats, in the order they are filled. The third to sixth seats go on the left, so that
-- the empty seat is there too. All of them can't: TTS pulls things back that are 155 from its middle.
local STEP = 2 * HALF + GAP
local COLUMN_X = {[0] = STEP / 2, -STEP / 2, -3 * STEP / 2, 3 * STEP / 2}
local LEFT_TO_RIGHT = {2, 1, 0, 3}

local function slotOrder(used)
  local out = {}
  for i = #LEFT_TO_RIGHT, 1, -1 do
    local slot = LEFT_TO_RIGHT[i] * 2
    if used[slot] then out[#out + 1] = slot end
  end
  for i = 1, #LEFT_TO_RIGHT do
    local slot = LEFT_TO_RIGHT[i] * 2 + 1
    if used[slot] then out[#out + 1] = slot end
  end
  return out
end

function Layout.rectOrder(slots)
  local bySlot, order = {}, {}
  for colour, slot in pairs(slots) do bySlot[slot] = colour end
  for i, slot in ipairs(slotOrder(bySlot)) do order[i] = bySlot[slot] end
  return order
end

function Layout.rectSlots(order)
  local used, slots = {}, {}
  for slot = 0, #order - 1 do used[slot] = true end
  for i, slot in ipairs(slotOrder(used)) do slots[order[i]] = slot end
  return slots
end

function Layout.usesRound(state)
  return state.shape == "round" and #state.order > 2
end

function Layout.toLocal(pose, x, z)
  local a = math.rad(pose.yaw)
  local dx, dz = x - pose.x, z - pose.z
  return dx * math.cos(a) - dz * math.sin(a), dx * math.sin(a) + dz * math.cos(a)
end

function Layout.toWorld(pose, lx, lz)
  local a = math.rad(pose.yaw)
  return pose.x + lx * math.cos(a) + lz * math.sin(a), pose.z - lx * math.sin(a) + lz * math.cos(a)
end

-- Returns the colour and local coordinates. half, deep: half the width and depth of a seat, if they aren't today's.
function Layout.locate(seats, x, z, half, deep)
  for colour, pose in pairs(seats) do
    local lx, lz = Layout.toLocal(pose, x, z)
    if math.abs(lx) <= (half or HALF) and math.abs(lz) <= (deep or D / 2) then return colour, lx, lz end
  end
end

function Layout.seatAt(seats, x, z, half, deep)
  local colour = Layout.locate(seats, x, z, half, deep)
  return colour
end

-- Where the community board and loose pieces go on a rectangle: the empty seat furthest to
-- the left, or a strip added at the left end when every seat is used. Half sizes are w and d.
local function extrasPlace(state)
  local used, left, right = {}, nil, nil
  for _, slot in pairs(state.slots) do used[slot] = true end
  for i, column in ipairs(LEFT_TO_RIGHT) do
    if used[2 * column] or used[2 * column + 1] then left, right = left or i, i end
  end
  left, right = left or 3, right or 3 -- nobody: the first column
  for i = left, right do
    local column = LEFT_TO_RIGHT[i]
    for _, top in ipairs({1, 0}) do
      if not used[2 * column + top] then
        local z = Layout.RECT_HALF_GAP + D / 2
        return {x = COLUMN_X[column], z = top == 1 and z or -z, w = HALF, d = D / 2}, left, right
      end
    end
  end
  local x = COLUMN_X[LEFT_TO_RIGHT[left]] - HALF - GAP - Layout.EXTRAS_W / 2
  return {x = x, z = 0, w = Layout.EXTRAS_W / 2, d = Layout.RECT_HALF_GAP + D, added = true}, left, right
end

-- Community center sections in pixels, at 50 pixels per inch.
local HUB = {w = 1578, h = 630, parts = {
  console = {26, 24, 1108, 174}, shelf = {26, 212, 918, 394}, dice = {958, 212, 176, 394},
  piles = {1152, 24, 400, 582},
}}
HUB.hw, HUB.hd = HUB.w / 100, HUB.h / 100
Layout.HUB = HUB

-- Where a point of the community board is, given in its pixels.
function Layout.onHub(hub, px, py)
  return Layout.toWorld(hub, (px - HUB.w / 2) / 50 * hub.scale, (HUB.h / 2 - py) / 50 * hub.scale)
end

function Layout.hubPart(hub, name)
  local part = HUB.parts[name]
  local x, z = Layout.onHub(hub, part[1] + part[3] / 2, part[2] + part[4] / 2)
  return {x = x, z = z, yaw = hub.yaw, scale = hub.scale}
end

-- Which way it faces on a rectangle: the side with more players. With as many on both, it is turned a quarter,
-- with its near edge to the seats, so that nobody reads it upside down.
local function hubYaw(state, extras)
  local near, far, beside = 0, 0, 0
  for _, slot in pairs(state.slots) do
    if slot % 2 == 0 then near = near + 1 else far = far + 1 end
    beside = beside + COLUMN_X[math.floor(slot / 2)] - extras.x
  end
  if near ~= far then return near > far and 0 or 180 end
  return beside >= 0 and 270 or 90
end

-- Open places for bags of removed cards: beyond the end of the community board on an added strip, beside it at an empty seat.
local function rectSpares(extras)
  local out = {}
  for i = 0, 7 do
    local across, along = i % 4, math.floor(i / 4)
    out[i + 1] = extras.added and {x = extras.x - 6.9 + 4.6 * across, z = -17.5 - 3.4 * along}
      or {x = extras.x + 17.1 + 3.05 * along, z = extras.z - 6.9 + 4.6 * across}
  end
  return out
end

local function rect(state)
  local seats, life = {}, {}
  for colour, slot in pairs(state.slots) do
    local top = slot % 2 == 1
    local z = Layout.RECT_HALF_GAP + D / 2
    life[colour] = {x = COLUMN_X[math.floor(slot / 2)], z = top and 4 or -4, yaw = top and 180 or 0}
    seats[colour] = {x = COLUMN_X[math.floor(slot / 2)], z = top and z or -z, yaw = top and 180 or 0}
  end
  local extras, left, right = extrasPlace(state)
  local low = extras.added and extras.x - extras.w or COLUMN_X[LEFT_TO_RIGHT[left]] - HALF
  local high = COLUMN_X[LEFT_TO_RIGHT[right]] + HALF
  return {
    seats = seats, life = life, lifeSize = 4, rectangular = true, extras = extras, spares = rectSpares(extras),
    table = {sides = 4, x = (low + high) / 2, scaleX = (high - low) / 2 + 2.2, scaleZ = Layout.RECT_HALF_GAP + D + RIM},
    hub = {x = extras.x, z = extras.z, yaw = hubYaw(state, extras), scale = 1},
  }
end

local function round(state)
  local n = #state.order
  local r = math.max(Layout.MIN_R, (2 * HALF + GAP) / (2 * math.tan(math.pi / n)))
  local size = math.min(6, 2.4 + 0.11 * r)
  local seats, life = {}, {}
  for i, colour in ipairs(state.order) do
    local yaw = 360 / n * (i - 1)
    local x, z = Layout.toWorld({x = 0, z = 0, yaw = yaw}, 0, -(r + D / 2))
    seats[colour] = {x = x, z = z, yaw = yaw}
    x, z = Layout.toWorld({x = 0, z = 0, yaw = yaw}, 0, -(r - 0.78 * size - 1.2))
    life[colour] = {x = x, z = z, yaw = yaw}
  end
  local spares, out = {}, r - 0.78 * size - 1.2
  for k = 1, 8 do
    local x, z = Layout.toWorld({x = 0, z = 0, yaw = 360 / n * (k + 0.5)}, 0, -out)
    spares[k] = {x = x, z = z}
  end
  -- No side has more players than another, so the community board stays still, as large as the middle allows.
  local scale, middle = r + D + RIM, math.min(1.6, (r - 1.56 * size - 1.2) / 18)
  -- With three, its far corners would come close to two life totals, and there is space on the near side.
  local near = 0
  if n == 3 then middle, near = middle * 1.1, -2.2 end
  return {
    seats = seats, life = life, lifeSize = size, spares = spares,
    table = {sides = n, x = 0, scaleX = scale, scaleZ = scale},
    hub = {x = 0, z = near, yaw = 0, scale = middle},
  }
end

local function onTable(layout, x, z)
  local t, edge = layout.table, 2.4
  if layout.rectangular then return math.abs(x - t.x) <= t.scaleX - edge and math.abs(z) <= t.scaleZ - edge end
  for i = 0, t.sides - 1 do
    local a = math.rad(360 / t.sides * i)
    if -x * math.sin(a) - z * math.cos(a) > t.scaleX - edge then return false end
  end
  return true
end

-- This place if it is on the table, or else the edge on the way to the table's middle.
function Layout.onto(layout, x, z)
  if onTable(layout, x, z) then return x, z end
  local mx, good, bad = layout.table.x, 0, 1
  for _ = 1, 20 do
    local k = (good + bad) / 2
    if onTable(layout, mx + (x - mx) * k, z * k) then good = k else bad = k end
  end
  return mx + (x - mx) * good, z * good
end

local function near(taken, x, z)
  for _, p in ipairs(taken) do
    if (p.x - x) * (p.x - x) + (p.z - z) * (p.z - z) < 9 then return true end
  end
  return false
end

-- Is this on the community board, or would a bag there touch it?
local function onFittings(layout, x, z)
  local lx, lz = Layout.toLocal(layout.hub, x, z)
  return math.abs(lx) < HUB.hw * layout.hub.scale + 1.4 and math.abs(lz) < HUB.hd * layout.hub.scale + 1.4
end

-- The first place for a bag of removed cards with none of the taken points within 3 inches.
function Layout.spare(layout, taken)
  for _, p in ipairs(layout.spares) do if not near(taken, p.x, p.z) then return p.x, p.z end end
  local last = layout.spares[#layout.spares] -- all in use
  if layout.extras then return Layout.open(layout, last.x, last.z, taken) end
  for k = 1, 10 do -- step out from the middle, between the seats
    for _, p in ipairs(layout.spares) do
      local by = 1 + 3 * k / math.sqrt(p.x * p.x + p.z * p.z)
      local x, z = p.x * by, p.z * by
      if onTable(layout, x, z) and not near(taken, x, z) and not Layout.seatAt(layout.seats, x, z, HALF + 1.2, D / 2 + 1.2) then return x, z end
    end
  end
  return last.x, last.z
end

-- An open place for a loose thing that can't stay where it was, at least 3 inches from the taken
-- points. On a rectangle it is among the extra pieces, as near to x, z as can be.
function Layout.open(layout, x, z, taken)
  local e, found, best = layout.extras, nil, nil
  if not e then return Layout.spare(layout, taken) end
  for dx = -e.w + 1.5, e.w - 1.5, 1.5 do
    for dz = -e.d + 1.5, e.d - 1.5, 1.5 do
      local px, pz = e.x + dx, e.z + dz
      local d = (px - x) * (px - x) + (pz - z) * (pz - z)
      if (not best or d < best) and not near(taken, px, pz) and not onFittings(layout, px, pz) then
        found, best = {x = px, z = pz}, d
      end
    end
  end
  if found then return found.x, found.z end
  return e.x, e.z - e.d + 1.5
end

-- Where a loose thing goes when the table changes. Extra pieces travel with their place; others stay,
-- unless that would leave them on someone's board or off the table.
function Layout.loose(before, after, x, z, taken)
  local a, b = before.extras, after.extras
  if a and math.abs(x - a.x) <= a.w + 1 and math.abs(z - a.z) <= a.d + 1 then
    if b and a.x == b.x and a.z == b.z and not onFittings(after, x, z) then return x, z end
    if not b then return Layout.open(after, x, z, taken) end
    local px, pz = b.x + x - a.x, b.z + z - a.z
    if math.abs(px - b.x) <= b.w - 1.2 and math.abs(pz - b.z) <= b.d - 1.2 and not near(taken, px, pz)
      and not onFittings(after, px, pz) then return px, pz end
    return Layout.open(after, px, pz, taken)
  end
  local edge = (a == nil) ~= (b == nil) and 1.2 or 0 -- another kind of table: also clear of the boards' edges
  if onTable(after, x, z) and not Layout.seatAt(after.seats, x, z, HALF + edge, D / 2 + edge)
    and not onFittings(after, x, z) then return x, z end
  return Layout.open(after, x, z, taken)
end

-- Where a player's camera looks: their whole board, with the hand below it. Nil without a seat.
function Layout.view(state, colour)
  local pose = Layout.compute(state).seats[colour]
  if not pose then return nil end
  local x, z = Layout.toWorld(pose, 0, -2)
  return {position = {x, 1, z}, pitch = 65, yaw = pose.yaw % 360, distance = 48}
end

function Layout.compute(state)
  local layout = Layout.usesRound(state) and round(state) or rect(state)
  layout.hub.hidden = state.hideHub
  return layout
end

-- The places for cards. In panel pixels, 50 to the inch: each is a card (154 x 214) with 5 around it.
-- Down the right column are deck, grave, exile and the square Import button, and each starts 12 below the last.
-- The space above the deck is the same as between it and the playmat.
Layout.PILE = {w = 164, h = 224, top = 58, step = 236}
-- The token pile's place (hx, hz: half its size) is in the left column, 12 below the commander's. At the
-- foot of the right column is the cannon, with its result below it, which fires at the middle of the mat. Clicking the cannon opens its window.
local PILE = Layout.PILE
Layout.TOKENS = {x = -Layout.SIDE_X, z = Layout.D / 2 - (341 + PILE.h / 2) / 50, hx = PILE.w / 100, hz = PILE.h / 100}
-- The mana symbols, 12 below the tokens' place. In pixels: the panel's size, how wide a symbol is, and
-- the circle they are on, with its middle this far below the panel's top. assets/make_mana.py has the same numbers.
Layout.MANA = {w = 256, h = 280, pip = 64, radius = 100, middle = 166, x = -Layout.SIDE_X, z = Layout.D / 2 - (577 + 280 / 2) / 50}
Layout.IMPORT = {size = PILE.w, x = Layout.SIDE_X, z = Layout.D / 2 - (PILE.top + 3 * PILE.step + PILE.w / 2) / 50} -- size in pixels
Layout.CANNON = {x = Layout.SIDE_X, z = 3.96 - Layout.D / 2}
Layout.LANDING = {x = Layout.MAT_X, z = Layout.D / 2 - Layout.MAT_D / 2}
Layout.CORNER = {w = 1.5, d = 1.25} -- half the size of the cannon's place: just around the model
Layout.CANNON_SIZE = 0.75 -- how big the model is drawn, so that it fits inside its place
local AHEAD = 0.36 * Layout.CANNON_SIZE -- the model is longer behind its axle than in front: this centres it
-- What the last shot showed: below the cannon.
Layout.ROLLED = {x = Layout.SIDE_X, z = 1.18 - Layout.D / 2, w = 5, d = 1.96}

-- Where a seat's dice land: the middle of its own mat.
function Layout.target(state, colour)
  return Layout.toWorld(Layout.compute(state).seats[colour], Layout.LANDING.x, Layout.LANDING.z)
end

-- Which way the cannon faces on the board, clockwise from straight ahead: at the landing place.
Layout.CANNON.yaw = math.deg(math.atan((Layout.LANDING.x - Layout.CANNON.x) / (Layout.LANDING.z - Layout.CANNON.z)))

-- Where a seat's cannon stands, and which way it faces.
function Layout.cannon(state, colour)
  local pose = Layout.compute(state).seats[colour]
  local a = math.rad(Layout.CANNON.yaw)
  local x, z = Layout.toWorld(pose, Layout.CANNON.x + AHEAD * math.sin(a), Layout.CANNON.z + AHEAD * math.cos(a))
  return {x = x, z = z, yaw = (pose.yaw + Layout.CANNON.yaw) % 360}
end

-- The table as it was in older saves. board 1: seats of 30 x 24; board 2: with side boards, 43 wide;
-- board 3: 36 x 28 with side boards, 49 wide; board 4: 48 x 34 with no side boards; board 5: 32 x 24.68,
-- all mat and strip; board 6: the same with a column on the right for the piles; board 7: the piles closer together; board 8: an empty column on the left;
-- board 9: as today, with the command zone at the left edge of its column; board 10: at the top of it;
-- board 11: lower; board 12: with the piles on the right lower too;
-- board 13: at the top of their column; board 14: as today, with a small console and a chest in place of the community board; board 15: as today, with a narrower community board; board 16: with mana above the tokens. Call it before the slots are changed to today's.
local OLD = {
  {half = 15, deep = 12, step = 32, z = 16.2},
  {half = 21.5, deep = 12, step = 45, z = 17},
  {half = 24.5, deep = 14, step = 51, z = 15},
  {half = 24, deep = 17, step = 50, z = 18},
  {half = 16, deep = 12.34, step = 34, z = 13.34},
  {half = 18.7, deep = 12.34, step = 39.4, z = 13.34},
  {half = 18.7, deep = 12.34, step = 39.4, z = 13.34},
  {half = 21.4, deep = 12.34, step = 44.8, z = 13.34},
  {half = 21.4, deep = 12.04, step = 44.8, z = 13.04},
  {half = 21.4, deep = 12.04, step = 44.8, z = 13.04},
  {half = 21.4, deep = 12.04, step = 44.8, z = 13.04},
  {half = 21.4, deep = 12.04, step = 44.8, z = 13.04},
  {half = 21.4, deep = 12.04, step = 44.8, z = 13.04},
  {half = 21.4, deep = 12.04, step = 44.8, z = 13.04},
  {half = 21.4, deep = 12.04, step = 44.8, z = 13.04},
  {half = 21.4, deep = 12.04, step = 44.8, z = 13.04},
  {half = 21.4, deep = 12.04, step = 44.8, z = 13.04},
}
function Layout.before(state, board)
  local old = OLD[board]
  local deep, step = old.deep, old.step
  local columns = {[0] = step / 2, -step / 2, -3 * step / 2, 3 * step / 2}
  if board < 3 then columns[0], columns[1] = -step / 2, step / 2 end -- the first two columns swapped places
  local out = {seats = {}, half = old.half, deep = deep}
  if not Layout.usesRound(state) then
    local z = old.z
    for colour, slot in pairs(state.slots) do
      local top = slot % 2 == 1
      out.seats[colour] = {x = columns[math.floor(slot / 2)], z = top and z or -z, yaw = top and 180 or 0}
    end
    return out
  end
  local n = #state.order
  local r = math.max(16.5, step / (2 * math.tan(math.pi / n)))
  for i, colour in ipairs(state.order) do
    local yaw = 360 / n * (i - 1)
    local x, z = Layout.toWorld({x = 0, z = 0, yaw = yaw}, 0, -(r + deep))
    out.seats[colour] = {x = x, z = z, yaw = yaw}
  end
  return out
end

return Layout
