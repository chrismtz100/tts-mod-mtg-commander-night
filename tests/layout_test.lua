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

test("rect order is clockwise", function()
  eq(Layout.rectOrder(FOUR), {"White", "Red", "Blue", "Green"})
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
  eq(seats.Red, {x = -22.5, z = -17, yaw = 0})
  eq(seats.Blue, {x = -22.5, z = 17, yaw = 180})
end)

test("round faces the middle", function()
  local seats = Layout.compute(round(6)).seats
  eq(seats.Red.yaw, 0); near(seats.Red.x, 0); near(seats.Red.z, -50.97)
  eq(seats.Blue.yaw, 60)
  for c, p in pairs(seats) do
    local x, z = Layout.toWorld(p, 0, 50.97)
    near(x, 0, 0.02); near(z, 0, 0.02)
  end
end)

test("round seats never overlap", function()
  for n = 3, 8 do
    local seats = Layout.compute(round(n)).seats
    for c, p in pairs(seats) do
      for sx = -1, 1 do for sz = -1, 1 do
        local x, z = Layout.toWorld(p, sx * 21.5, sz * 12)
        for other, q in pairs(seats) do
          if other ~= c then
            local lx, lz = Layout.toLocal(q, x, z)
            if math.abs(lx) < 21.5 - 0.001 and math.abs(lz) < 12 - 0.001 then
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
  eq(l.life, nil); eq(l.table.sides, 4)
end)

test("table size", function()
  local r8, o8 = Layout.compute(rect(8)), Layout.compute(round(8))
  near(r8.table.scaleX, 91.2); near(r8.table.scaleZ, 30.8); near(r8.table.x, 0)
  eq(o8.table.sides, 8); near(o8.table.scaleX, 80.12); near(o8.table.scaleZ, 80.12)
end)

test("rect table covers only the columns in use", function()
  local l = Layout.compute(rect(5))
  near(l.table.x, -22.5); near(l.table.scaleX, 68.7); near(l.console.x, -22.5)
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
  eq(Layout.seatAt(seats, -16, -16.2), "Red")
  eq(Layout.seatAt(seats, -2, -6), "Red") -- on the side board
  eq(Layout.seatAt(seats, 0, 0), nil)
  eq(Layout.seatAt(seats, -16, -40), nil)
end)

test("spare places in the middle are clear of seats, life totals and the console", function()
  for _, shape in ipairs({"rect", "round"}) do
    for n = 2, 8 do
      local s = State.new()
      for i = 1, n do State.addSeat(s) end
      State.setShape(s, shape)
      local l = Layout.compute(s)
      local places = {{l.chest.x, l.chest.z, 2.9, 2.4}} -- x, z and half the size: the chest with its buttons
      for k = 1, 2 do
        local x, z = Layout.spare(s, k)
        places[#places + 1] = {x, z, 1.2, 1.2}
      end
      for _, c in ipairs(s.order) do
        local x, z = Layout.target(s, c)
        places[#places + 1] = {x, z, 2, 2}
        if math.abs(x - l.chest.x) < 4.9 and math.abs(z - l.chest.z) < 4.4 then error(shape .. n .. ": dice land on the chest") end
      end
      for k, place in ipairs(places) do
        local x, z, w, h = place[1], place[2], place[3], place[4]
        for _, p in pairs(l.seats) do
          local lx, lz = Layout.toLocal(p, x, z)
          if math.abs(lx) < 21.5 + w and math.abs(lz) < 12 + h then error(shape .. n .. " spare " .. k .. " on a seat") end
        end
        for _, p in pairs(l.life or {}) do
          local lx, lz = Layout.toLocal(p, x, z)
          if math.abs(lx) < 1.2 * l.lifeSize + w and math.abs(lz) < 0.78 * l.lifeSize + h then
            error(shape .. n .. " spare " .. k .. " on a life total")
          end
        end
        if math.abs(x - l.console.x) < 6.8 * l.console.scale + w and math.abs(z) < 3.3 * l.console.scale + h then
          error(shape .. n .. " spare " .. k .. " on the console")
        end
      end
    end
  end
end)

test("spare places are always on the table", function()
  for n = 1, 8 do
    local s = State.new()
    for i = 1, n do State.addSeat(s) end
    local t = Layout.compute(s).table
    for k = 1, 8 do
      local x = Layout.spare(s, k)
      if math.abs(x - t.x) > t.scaleX - 2.4 then error(n .. " seats, spare " .. k .. " is off the table") end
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
        near(lx, 0); near(lz, -1.8); eq(v.yaw, pose.yaw % 360)
      end
    end
  end
  eq(Layout.view(State.new(), "Grey"), nil)
end)

test("dice are aimed at open table near the player", function()
  local s = State.new()
  for _ = 1, 8 do State.addSeat(s) end
  local l = Layout.compute(s)
  for c, p in pairs(l.seats) do
    local x, z = Layout.target(s, c)
    if math.abs(x - p.x) > 32 then error(c .. " shoots " .. math.abs(x - p.x) .. " sideways") end
    eq(math.abs(x) < l.table.scaleX - 5 and z == 0, true)
  end
end)

test("the old places are those from before the side boards", function()
  local s = State.new()
  for _ = 1, 6 do State.addSeat(s) end
  local old = Layout.before(s)
  eq(old.Red.z, -16.2); eq(old.Blue.yaw, 180)
  State.setShape(s, "round")
  old = Layout.before(s)
  near(math.sqrt(old.Blue.x ^ 2 + old.Blue.z ^ 2), 39.71)
end)
