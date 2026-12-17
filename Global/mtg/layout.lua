-- Where seats, life totals and the table go. Pure maths, no TTS calls.
-- x is right, z runs from the bottom row to the top row, yaw is clockwise from above.
-- A seat with yaw 0 is at the bottom, facing +z. A pose is {x, z, yaw}.
-- A seat is a board of W x D with a side board on each side; HALF is half of all that.
local Layout = {}

Layout.W, Layout.D, Layout.GAP, Layout.RIM = 30, 24, 2, 1.8
Layout.HALF, Layout.SIDE_X = 21.5, 18.5 -- the side boards are 6 wide, half an inch from the board
Layout.RECT_HALF_GAP, Layout.MIN_R = 5, 16.5
local D, GAP, RIM, HALF = Layout.D, Layout.GAP, Layout.RIM, Layout.HALF

local COLUMN_X = {[0] = -HALF - GAP / 2, HALF + GAP / 2, -3 * HALF - 1.5 * GAP, 3 * HALF + 1.5 * GAP}
local LEFT_TO_RIGHT = {2, 0, 1, 3}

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

-- half: half the width of a seat, if it isn't today's.
function Layout.seatAt(seats, x, z, half)
  for colour, pose in pairs(seats) do
    local lx, lz = Layout.toLocal(pose, x, z)
    if math.abs(lx) <= (half or HALF) and math.abs(lz) <= D / 2 then return colour end
  end
end

local function rect(state)
  local seats, low, high = {}, nil, nil
  for colour, slot in pairs(state.slots) do
    local x = COLUMN_X[math.floor(slot / 2)]
    local top = slot % 2 == 1
    local z = Layout.RECT_HALF_GAP + D / 2
    seats[colour] = {x = x, z = top and z or -z, yaw = top and 180 or 0}
    low, high = math.min(low or x, x), math.max(high or x, x)
  end
  low, high = low or COLUMN_X[0], high or COLUMN_X[0]
  local middle = (low + high) / 2
  return {
    seats = seats,
    table = {sides = 4, x = middle, scaleX = (high - low) / 2 + HALF + 2.2, scaleZ = Layout.RECT_HALF_GAP + D + RIM},
    console = {x = middle, scale = 1}, chest = {x = middle + 10.6, z = 0},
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
  local scale, middle = r + D + RIM, math.min(2.2, (r - 1.56 * size - 1.2) / 9)
  return {
    seats = seats, life = life, lifeSize = size,
    table = {sides = n, x = 0, scaleX = scale, scaleZ = scale},
    console = {x = 0, scale = middle}, chest = {x = 0, z = 6 * middle},
  }
end

-- The nearest sensible place on the table for a loose thing: where it is, if that is on the table.
function Layout.keepOn(layout, x, z)
  local t, edge = layout.table, 2.4
  if not layout.life then
    local away = t.scaleX - edge
    if math.abs(x - t.x) <= away and math.abs(z) <= t.scaleZ - edge then return x, z end
    return math.max(t.x - away, math.min(t.x + away, x)), 0 -- the strip between the rows
  end
  local furthest = 0 -- how far it is towards the side it is nearest to
  for i = 0, t.sides - 1 do
    local a = math.rad(360 / t.sides * i)
    furthest = math.max(furthest, -x * math.sin(a) - z * math.cos(a))
  end
  local shrink = math.min(1, (t.scaleX - edge) / math.max(furthest, 1))
  return x * shrink, z * shrink
end

-- Open places in the middle for loose things, from k = 1: bags of removed cards. They are further
-- out than the chest and the places where dice land.
function Layout.spare(state, k)
  local layout = Layout.compute(state)
  if not layout.life then
    local away = math.min(20.5 + 4.5 * math.floor((k - 1) / 2), layout.table.scaleX - 2.4)
    return layout.console.x + (k % 2 == 0 and 1 or -1) * away, 0
  end
  local n, first = #state.order, layout.life[state.order[1]]
  local r = math.sqrt(first.x * first.x + first.z * first.z)
  return Layout.toWorld({x = 0, z = 0, yaw = 360 / n * (k + 0.5)}, 0, -r)
end

local function near(taken, x, z)
  for _, p in ipairs(taken) do
    if (p.x - x) * (p.x - x) + (p.z - z) * (p.z - z) < 9 then return true end
  end
  return false
end

-- The first of those places with none of the taken points within 3 inches.
function Layout.clearSpare(state, taken)
  local x, z
  for k = 1, 8 do
    x, z = Layout.spare(state, k)
    if not near(taken, x, z) then return x, z end
  end
  -- All in use: step in towards the middle from the last one.
  local t = Layout.compute(state).table
  for _ = 1, 10 do
    if not near(taken, x, z) then break end
    x = x + (x > t.x and -3 or 3)
  end
  return x, z
end

-- Like keepOn, but also steps inwards until it is clear of the taken points.
function Layout.bringBack(layout, x, z, taken)
  x, z = Layout.keepOn(layout, x, z)
  for _ = 1, 10 do
    if not near(taken, x, z) then break end
    local dx, dz = layout.table.x - x, -z
    local d = math.max(1, math.sqrt(dx * dx + dz * dz))
    x, z = x + 3 * dx / d, z + 3 * dz / d
  end
  return x, z
end

-- Where a player's camera looks: their whole board, with the hand below it. Nil without a seat.
function Layout.view(state, colour)
  local pose = Layout.compute(state).seats[colour]
  if not pose then return nil end
  local x, z = Layout.toWorld(pose, 0, -1.8)
  return {position = {x, 1, z}, pitch = 65, yaw = pose.yaw % 360, distance = 45}
end

function Layout.compute(state)
  return Layout.usesRound(state) and round(state) or rect(state)
end

-- Where a seat's cannon aims: open table in the middle, clear of the console, the chest and the boards.
function Layout.target(state, colour)
  local layout = Layout.compute(state)
  if layout.life then return 0, -6 * layout.console.scale end
  local x, middle = layout.seats[colour].x, layout.console.x
  local side = x > middle and 1 or -1
  local spot = middle + (side > 0 and 17 or -13)
  if math.abs(x - spot) > 32 then spot = x - side * 18 end -- far from the console: nearer to their own board
  return spot, 0
end

local atan2 = math.atan2 or math.atan -- TTS's Lua has only the first, newer Luas only the second

-- Where a seat's cannon stands, at the middle's end of the right side board, and which way it faces.
function Layout.cannon(state, colour)
  local x, z = Layout.toWorld(Layout.compute(state).seats[colour], Layout.SIDE_X, 9)
  local tx, tz = Layout.target(state, colour)
  return {x = x, z = z, yaw = math.deg(atan2(tx - x, tz - z)) % 360}
end

-- Where the seats were before they had side boards, for saves from then.
function Layout.before(state)
  local seats, columns = {}, {[0] = -16, 16, -48, 48}
  if not Layout.usesRound(state) then
    for colour, slot in pairs(state.slots) do
      local top = slot % 2 == 1
      seats[colour] = {x = columns[math.floor(slot / 2)], z = top and 16.2 or -16.2, yaw = top and 180 or 0}
    end
    return seats
  end
  local n = #state.order
  local r = math.max(16.5, 32 / (2 * math.tan(math.pi / n)))
  for i, colour in ipairs(state.order) do
    local yaw = 360 / n * (i - 1)
    local x, z = Layout.toWorld({x = 0, z = 0, yaw = yaw}, 0, -(r + D / 2))
    seats[colour] = {x = x, z = z, yaw = yaw}
  end
  return seats
end

return Layout
