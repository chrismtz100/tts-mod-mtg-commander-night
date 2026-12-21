local Layout = require("mtg.layout")
local State = require("mtg.state")
local ALL = {"Red","Blue","White","Green","Orange","Purple","Yellow","Pink"}
local FOUR = {Red = 0, Blue = 1, White = 2, Green = 3}

local function first(n) local o = {} for i = 1, n do o[i] = ALL[i] end return o end
local function rect(n)
  local s = {}
  for i = 1, n do s[ALL[i]] = i - 1 end
  return {shape = "rect", slots = s, order = Layout.rectOrder(s)}
end
local function round(n) return {shape = "round", order = first(n), slots = Layout.rectSlots(first(n))} end

test("life panels face each seat and clear the board in every layout", function()
  for n = 2, 8 do
    for _, make in ipairs({rect, round}) do
      local layout = Layout.compute(make(n))
      for colour, seat in pairs(layout.seats) do
        local life = layout.life[colour]
        local x, z = Layout.toLocal(seat, life.x, life.z)
        near(x, 0); near(life.yaw, seat.yaw)
        eq(z - layout.lifeSize * 0.78 > Layout.D / 2, true)
      end
    end
  end
end)

test("rect order is clockwise", function()
  eq(Layout.rectOrder(FOUR), {"Red", "White", "Green", "Blue"})
end)

test("rect slots keep the turn order", function()
  for n = 2, 8 do eq(Layout.rectOrder(Layout.rectSlots(first(n))), first(n)) end
end)

test("rect slots are 0 to n-1", function()
  for n = 1, 8 do
    local seen = {}
    for _, slot in pairs(Layout.rectSlots(first(n))) do seen[slot] = true end
    for i = 0, n - 1 do eq(seen[i], true) end
  end
end)

test("adding a rect seat moves nobody", function()
  local four, five = Layout.compute(rect(4)), Layout.compute(rect(5))
  for _, c in ipairs(first(4)) do eq(five.seats[c], four.seats[c]) end
end)

test("rect rows face each other", function()
  local seats = Layout.compute(rect(2)).seats
  local x, z = Layout.HALF + Layout.GAP / 2, Layout.RECT_HALF_GAP + Layout.D / 2
  eq(seats.Red, {x = x, z = -z, yaw = 0})
  eq(seats.Blue, {x = x, z = z, yaw = 180})
end)

test("round faces the middle", function()
  local seats = Layout.compute(round(6)).seats
  local out = (2 * Layout.HALF + Layout.GAP) / (2 * math.tan(math.pi / 6)) + Layout.D / 2
  eq(seats.Red.yaw, 0); near(seats.Red.x, 0); near(seats.Red.z, -out)
  eq(seats.Blue.yaw, 60)
  for c, p in pairs(seats) do
    local x, z = Layout.toWorld(p, 0, out)
    near(x, 0, 0.02); near(z, 0, 0.02)
  end
end)

test("round seats never overlap", function()
  for n = 3, 8 do
    local seats = Layout.compute(round(n)).seats
    for c, p in pairs(seats) do
      for sx = -1, 1 do for sz = -1, 1 do
        local x, z = Layout.toWorld(p, sx * Layout.HALF, sz * Layout.D / 2)
        for other, q in pairs(seats) do
          if other ~= c then
            local lx, lz = Layout.toLocal(q, x, z)
            if math.abs(lx) < Layout.HALF - 0.001 and math.abs(lz) < Layout.D / 2 - 0.001 then
              error(n .. " seats: " .. c .. " overlaps " .. other)
            end
          end
        end
      end end
    end
  end
end)

test("two players round uses rect", function()
  local l = Layout.compute(round(2))
  eq(l.rectangular, true); eq(l.table.sides, 4)
end)

test("table size", function()
  local r8, o8 = Layout.compute(rect(8)), Layout.compute(round(8))
  near(r8.table.scaleX, 101.6); near(r8.table.scaleZ, 35); near(r8.table.x, -10)
  eq(o8.table.sides, 8); near(o8.table.scaleX, 81.56); near(o8.table.scaleZ, 81.56)
end)

local function inBox(x, z, box, edge) return math.abs(x - box.x) <= box.w - edge and math.abs(z - box.z) <= box.d - edge end

test("the community board uses the empty seat, or a strip added on the left", function()
  for n = 1, 8 do
    local l = Layout.compute(rect(n))
    local e, left = l.extras, math.huge
    for _, p in pairs(l.seats) do left = math.min(left, p.x) end
    eq(e.added == true, n % 2 == 0)
    if e.added then eq(e.x + e.w < left - Layout.HALF, true) -- nothing further left but the rim
    elseif n ~= 7 then eq(e.x <= left, true) end
    for _, sx in ipairs({-1, 1}) do for _, sz in ipairs({-1, 1}) do -- every corner of it
      local x, z = Layout.toWorld(l.hub, sx * Layout.HUB.hw, sz * Layout.HUB.hd)
      eq(inBox(x, z, e, 0.2), true)
    end end
    for _, p in pairs(l.seats) do
      local dx, dz = math.abs(p.x - e.x), math.abs(p.z - e.z)
      if dx < Layout.HALF + e.w and dz < Layout.D / 2 + e.d then error(n .. ": a seat is on the extras") end
    end
    for _, side in ipairs({-1, 1}) do -- on the table, and where TTS leaves things alone
      eq(math.abs(e.x + side * e.w - l.table.x) < l.table.scaleX, true)
      eq(math.abs(l.table.x + side * l.table.scaleX) < 140, true)
    end
  end
end)

test("a gap left by someone who went is used before the table grows", function()
  local s = State.new()
  for _ = 1, 5 do State.addSeat(s) end
  State.removeSeat(s, "Red")
  eq(Layout.compute(s).extras.added, nil)
  for _ = 1, 2 do State.addSeat(s) end
  eq(Layout.compute(s).extras.added, true)
end)

test("round life totals sit between the console and the seats", function()
  for n = 3, 8 do
    local l = Layout.compute(round(n))
    for c, p in pairs(l.life) do
      eq(p.yaw, l.seats[c].yaw)
      local life = math.sqrt(p.x * p.x + p.z * p.z)
      local seat = math.sqrt(l.seats[c].x ^ 2 + l.seats[c].z ^ 2) - 12
      if life + 0.78 * l.lifeSize > seat then error(n .. ": life total runs into the seat") end
    end
  end
end)

test("an empty table still has a size", function()
  local l = Layout.compute({shape = "rect", slots = {}, order = {}})
  eq(l.seats, {}); eq(l.table.sides, 4)
end)

test("local and world undo each other", function()
  for _, yaw in ipairs({0, 60, 180, 315}) do
    local p = {x = 7, z = -3, yaw = yaw}
    local lx, lz = Layout.toLocal(p, Layout.toWorld(p, 4, 9))
    near(lx, 4, 1e-9); near(lz, 9, 1e-9)
  end
end)

test("seatAt uses the centre point", function()
  local seats = Layout.compute(rect(4)).seats
  eq(Layout.seatAt(seats, 25.5, -16.2), "Red")
  eq(Layout.seatAt(seats, 2, -9), "Red") -- on the side board
  eq(Layout.seatAt(seats, 0, 0), nil)
  eq(Layout.seatAt(seats, -16, -40), nil)
end)

test("the community board and places for bags are clear of seats, life totals and each other", function()
  for _, shape in ipairs({"rect", "round"}) do
    for n = 2, 8 do
      local s = State.new()
      for i = 1, n do State.addSeat(s) end
      State.setShape(s, shape)
      local l = Layout.compute(s)
      local places, bags = {}, {} -- x, z and half the size
      for k = 1, l.life and 2 or 8 do
        local x, z = Layout.spare(l, bags)
        bags[k] = {x = x, z = z}
        places[#places + 1] = {x, z, 1.2, 1.2}
        if not l.life and not inBox(x, z, l.extras, 1.2) then error(n .. " spare " .. k .. " is off the extras") end
      end
      for k, place in ipairs(places) do
        local x, z, w, h = place[1], place[2], place[3], place[4]
        for _, p in pairs(l.seats) do
          local lx, lz = Layout.toLocal(p, x, z)
          if math.abs(lx) < Layout.HALF + w and math.abs(lz) < Layout.D / 2 + h then error(shape .. n .. " spare " .. k .. " on a seat") end
        end
        for _, p in pairs(l.life or {}) do
          local lx, lz = Layout.toLocal(p, x, z)
          if math.abs(lx) < 1.2 * l.lifeSize + w and math.abs(lz) < 0.78 * l.lifeSize + h then
            error(shape .. n .. " spare " .. k .. " on a life total")
          end
        end
        local lx, lz = Layout.toLocal(l.hub, x, z)
        if math.abs(lx) < Layout.HUB.hw * l.hub.scale + w and math.abs(lz) < Layout.HUB.hd * l.hub.scale + h then
          error(shape .. n .. " spare " .. k .. " on the community board")
        end
      end
      for _, p in pairs(l.life or {}) do -- the board's corners are clear of the life totals
        for _, sx in ipairs({-1, 1}) do for _, sz in ipairs({-1, 1}) do
          local lx, lz = Layout.toLocal(p, Layout.toWorld(l.hub, sx * Layout.HUB.hw * l.hub.scale, sz * Layout.HUB.hd * l.hub.scale))
          if math.abs(lx) < 1.2 * l.lifeSize and math.abs(lz) < 0.78 * l.lifeSize then error(shape .. n .. ": the community board is on a life total") end
        end end
      end
    end
  end
end)

test("the camera looks at the player's own seat from their side", function()
  local State = require("mtg.state")
  for _, shape in ipairs({"rect", "round"}) do
    for _, n in ipairs({2, 6, 8}) do
      local s = State.new(); State.setShape(s, shape)
      for _ = 1, n do State.addSeat(s) end
      for colour, pose in pairs(Layout.compute(s).seats) do
        local v = Layout.view(s, colour)
        local lx, lz = Layout.toLocal(pose, v.position[1], v.position[3])
        near(lx, 0); near(lz, -2); eq(v.yaw, pose.yaw % 360)
      end
    end
  end
  eq(Layout.view(State.new(), "Grey"), nil)
end)

test("dice land in the middle of the seat's own mat, and the cannon faces there", function()
  for _, shape in ipairs({"rect", "round"}) do
    local s = State.new()
    for _ = 1, 8 do State.addSeat(s) end
    State.setShape(s, shape)
    for c, p in pairs(Layout.compute(s).seats) do
      local lx, lz = Layout.toLocal(p, Layout.target(s, c))
      near(lx, Layout.MAT_X); near(lz, Layout.D / 2 - Layout.MAT_D / 2)
      local cannon = Layout.cannon(s, c)
      local tx, tz = Layout.target(s, c)
      local a = math.rad(cannon.yaw)
      local along, across = (tx - cannon.x) * math.sin(a) + (tz - cannon.z) * math.cos(a), (tx - cannon.x) * math.cos(a) - (tz - cannon.z) * math.sin(a)
      eq(along > 12, true); near(across, 0)
    end
  end
  -- Down the right column: deck, grave, exile, Import, the cannon, then what it rolled at the bottom, each
  -- inside the column, on the board and clear of the others.
  local SeatPanel = require("mtg.panels.seat")
  local SPOTS, t, c, roll = SeatPanel.SPOTS, Layout.TOKENS, Layout.CANNON, Layout.ROLLED
  local column = {
    {SPOTS.deck.lx, SPOTS.deck.lz, t.hx, t.hz}, {SPOTS.grave.lx, SPOTS.grave.lz, t.hx, t.hz}, {SPOTS.exile.lx, SPOTS.exile.lz, t.hx, t.hz},
    {Layout.IMPORT.x, Layout.IMPORT.z, Layout.IMPORT.size / 100, Layout.IMPORT.size / 100},
    {c.x, c.z, Layout.CORNER.w, Layout.CORNER.d}, {roll.x, roll.z, roll.w / 2, roll.d / 2},
  }
  for i, b in ipairs(column) do
    eq(b[1] - b[3] >= Layout.MAT_RIGHT and b[1] + b[3] <= Layout.HALF and b[2] + b[4] <= Layout.D / 2 and b[2] - b[4] >= -Layout.D / 2, true)
    if i > 1 then eq(b[2] + b[4] <= column[i - 1][2] - column[i - 1][4], true) end -- below the one before
  end
  local Cards = require("mtg.cards") -- the places are the size of a card, with a thin edge, and evenly spaced
  for _, spot in ipairs({{SeatPanel.SPOT_W / 50, SeatPanel.SPOT_H / 50}, {2 * t.hx, 2 * t.hz}}) do
    for _, over in ipairs({spot[1] - Cards.W, spot[2] - Cards.D}) do eq(over > 0.1 and over < 0.25, true) end
  end
  near(SPOTS.deck.lz - SPOTS.grave.lz, SPOTS.grave.lz - SPOTS.exile.lz)
  near(Layout.D / 2 - SPOTS.deck.lz - t.hz, SPOTS.deck.lx - t.hx - Layout.MAT_RIGHT) -- as much space above the deck as beside it
  eq(Layout.MAT_X, 0) -- a column on each side of the mat, equally wide
  near(Layout.MAT_LEFT + Layout.HALF, Layout.SIDE); near(Layout.HALF - Layout.MAT_RIGHT, Layout.SIDE)
  eq(Layout.seatAt({Red = {x = 0, z = 0, yaw = 0}}, -Layout.HALF + 0.5, 0), "Red") -- the left column is part of the board
  near(Layout.W / Layout.D, 12 / 7)
  for _, b in ipairs({{SPOTS.cmdr1.lx, t.hx}, {SPOTS.cmdr2.lx, t.hx}, {t.x, t.hx}}) do -- in the left column
    eq(b[1] - b[2] >= -Layout.HALF and b[1] + b[2] <= Layout.MAT_LEFT, true)
  end
end)

test("the old places are those of the smaller boards", function()
  local s = State.new()
  for _ = 1, 6 do State.addSeat(s) end
  local one, two = Layout.before(s, 1), Layout.before(s, 2)
  eq(one.seats.Red, {x = -16, z = -16.2, yaw = 0}); eq(two.seats.Red, {x = -22.5, z = -17, yaw = 0}); eq(two.seats.Blue.yaw, 180)
  eq(Layout.before(s, 3).seats.Red, {x = 25.5, z = -15, yaw = 0}); eq(Layout.before(s, 3).seats.Orange, {x = -76.5, z = -15, yaw = 0})
  State.setShape(s, "round")
  local old = Layout.before(s, 1).seats
  near(math.sqrt(old.Blue.x ^ 2 + old.Blue.z ^ 2), 39.71)
  old = Layout.before(s, 2).seats
  near(math.sqrt(old.Blue.x ^ 2 + old.Blue.z ^ 2), 50.97)
  for _, shape in ipairs({"rect", "round"}) do -- boards 6 and 7 had no left column, 5.4 inches narrower
    State.setShape(s, shape)
    local six, seven, now = Layout.before(s, 6).seats, Layout.before(s, 7), Layout.compute(s).seats
    eq(seven.half, 18.7); eq(seven.seats, six)
    if shape == "rect" then for c, p in pairs(six) do near(p.x * 45.2 / 39.4, now[c].x); near(math.abs(p.z - now[c].z), 7.26) end end
  end
end)

test("the community board faces the side with more players, and is turned a quarter when there are as many on both", function()
  for n, yaw in pairs({270, 270, 0, 270, 0, 270, 0, 270}) do if n > 1 then eq({n, Layout.compute(rect(n)).hub.yaw}, {n, yaw}) end end
  eq(Layout.compute({shape = "rect", slots = {Red = 0}, order = {"Red"}}).hub.yaw, 0)
  local far = {shape = "rect", slots = {Red = 1, Blue = 3, White = 2}, order = {}} -- someone on the near side has left
  eq(Layout.compute(far).hub.yaw, 180)
  for n = 2, 8, 2 do -- turned: its near edge is the one towards the seats
    local l = Layout.compute(rect(n))
    local x = Layout.toWorld(l.hub, 0, -1)
    eq(x > l.hub.x, true)
  end
  for n = 3, 8 do eq(Layout.compute(round(n)).hub.yaw, 0) end
end)

test("the parts of the community board fit on it, clear of each other", function()
  local parts, list = Layout.HUB.parts, {}
  for name, p in pairs(parts) do
    eq(p[1] >= 20 and p[2] >= 20 and p[1] + p[3] <= Layout.HUB.w - 20 and p[2] + p[4] <= Layout.HUB.h - 20, true)
    list[#list + 1] = p
  end
  for i, p in ipairs(list) do for j, q in ipairs(list) do
    if i < j and p[1] < q[1] + q[3] and q[1] < p[1] + p[3] and p[2] < q[2] + q[4] and q[2] < p[2] + p[4] then error("parts overlap") end
  end end
  local hub = {x = 10, z = 5, yaw = 0, scale = 1}
  local a, b = Layout.hubPart(hub, "console"), Layout.hubPart(hub, "dice")
  eq({a.x < 10, a.z > 5, b.x > 10, b.z < 5}, {true, true, true, true})
end)

test("something loose under the community board moves off it when the table changes", function()
  local l = Layout.compute(rect(2))
  local x, z = Layout.loose({seats = {}}, l, l.hub.x, l.hub.z + 2, {})
  local lx, lz = Layout.toLocal(l.hub, x, z)
  eq(math.abs(lx) > Layout.HUB.hw or math.abs(lz) > Layout.HUB.hd, true)
end)

test("at a round table there is clear space between the community board and every life total", function()
  for n = 3, 8 do
    local l = Layout.compute(round(n))
    for _, at in pairs(l.life) do
      local inner = math.sqrt(at.x * at.x + at.z * at.z) - 0.78 * l.lifeSize
      for _, sx in ipairs({-1, 1}) do
        for _, sz in ipairs({-1, 1}) do
          local x, z = Layout.toWorld(l.hub, sx * Layout.HUB.hw * l.hub.scale, sz * Layout.HUB.hd * l.hub.scale)
          local _, towards = Layout.toLocal({x = 0, z = 0, yaw = at.yaw}, x, z)
          if -towards > inner - 0.25 then error(n .. " players: " .. -towards .. " of " .. inner) end
        end
      end
    end
  end
end)
