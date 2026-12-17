local Mover = require("mtg.mover")
local Layout = require("mtg.layout")
local State = require("mtg.state")

local function seats(n, shape)
  local s = State.new()
  for i = 1, n do State.addSeat(s) end
  State.setShape(s, shape)
  return s, Layout.compute(s).seats
end

test("a card keeps its place on its seat", function()
  local s, old = seats(4, "round")
  State.addSeat(s)
  local new = Layout.compute(s).seats
  for colour, pose in pairs(old) do
    local x, z = Layout.toWorld(pose, -9, 4)
    local plan = Mover.plan({{x = x, z = z}}, old, new)
    if colour == s.order[1] and new[colour].x == pose.x and new[colour].z == pose.z then
      eq(#plan, 0)
    else
      local lx, lz = Layout.toLocal(new[colour], plan[1].x, plan[1].z)
      near(lx, -9, 1e-6); near(lz, 4, 1e-6)
      eq(plan[1].index, 1)
    end
  end
end)

test("a tapped card stays tapped", function()
  local s, old = seats(4, "round")
  State.addSeat(s)
  local new = Layout.compute(s).seats
  local c = s.order[3]
  local plan = Mover.plan({{x = old[c].x, z = old[c].z}}, old, new)
  near(plan[1].dyaw, new[c].yaw - old[c].yaw)
end)

test("a card in the middle stays put", function()
  local s, old = seats(4, "round")
  State.addSeat(s)
  eq(Mover.plan({{x = 0, z = 0}, {x = 500, z = 0}}, old, Layout.compute(s).seats), {})
end)

test("a card over the edge follows its centre", function()
  local s, old = seats(4, "round")
  State.addSeat(s)
  local new, c = Layout.compute(s).seats, s.order[2]
  local x, z = Layout.toWorld(old[c], 21.4, 0)
  eq(#Mover.plan({{x = x, z = z}}, old, new), 1)
  x, z = Layout.toWorld(old[c], 21.6, 0)
  eq(#Mover.plan({{x = x, z = z}}, old, new), 0)
end)

test("rect to five seats moves nothing", function()
  local s, old = seats(4, "rect")
  State.addSeat(s)
  local objects = {}
  for _, p in pairs(old) do objects[#objects + 1] = {x = p.x + 3, z = p.z} end
  eq(Mover.plan(objects, old, Layout.compute(s).seats), {})
end)

test("a card on a seat that is going away is left out", function()
  local s, old = seats(4, "round")
  local gone = s.order[4]
  State.removeSeat(s, gone)
  eq(Mover.plan({{x = old[gone].x, z = old[gone].z}}, old, Layout.compute(s).seats), {})
end)

local function inside(layout, x, z)
  local t = layout.table
  if not layout.life then return math.abs(x - t.x) <= t.scaleX - 1 and math.abs(z) <= t.scaleZ - 1 end
  for i = 0, t.sides - 1 do
    local a = math.rad(360 / t.sides * i)
    if -x * math.sin(a) - z * math.cos(a) > t.scaleX - 1 then return false end
  end
  return true
end

test("things lying loose never end up off the table", function()
  for n = 8, 3, -1 do
    for _, shape in ipairs({"rect", "round"}) do
      local s, old = seats(n, shape)
      local before = Layout.compute(s)
      local spots = {}
      for x = -90, 90, 5 do for z = -90, 90, 5 do
        if inside(before, x, z) and not Layout.seatAt(old, x, z) then spots[#spots + 1] = {x = x, z = z} end
      end end
      for _, c in ipairs({s.order[1], s.order[n]}) do
        for _, to in ipairs({shape, shape == "rect" and "round" or "rect"}) do
          local after = State.load(State.save(s))
          State.removeSeat(after, c); State.setShape(after, to)
          local layout, at = Layout.compute(after), {}
          for _, step in ipairs(Mover.plan(spots, old, layout.seats, layout)) do at[step.index] = step end
          for i, o in ipairs(spots) do
            local p = at[i] or o
            if not inside(layout, p.x, p.z) then
              error(string.format("%s %d to %s: %.0f,%.0f ends at %.0f,%.0f", shape, n, to, o.x, o.z, p.x, p.z))
            end
          end
        end
      end
    end
  end
end)

test("things brought back onto the table don't land on each other", function()
  for _, to in ipairs({"rect", "round"}) do
    local s, old = seats(8, "rect")
    local after = State.load(State.save(s))
    for i = 8, 4, -1 do State.removeSeat(after, s.order[i]) end
    State.setShape(after, to)
    local layout = Layout.compute(after)
    local plan = Mover.plan({{x = 64, z = 0}, {x = 60, z = 0}, {x = 62, z = 1}, {x = 64, z = 2}}, old, layout.seats, layout)
    for i, a in ipairs(plan) do for j, b in ipairs(plan) do
      if i < j and math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2) < 2.9 then error(to .. " overlap") end
    end end
    eq(#plan > 1, true)
  end
end)

test("a new bag gets a spot clear of the others", function()
  local s = seats(2, "rect")
  local taken = {}
  for i = 1, 4 do
    local x, z = Layout.clearSpare(s, taken)
    for _, p in ipairs(taken) do if math.abs(p.x - x) < 2.9 and math.abs(p.z - z) < 2.9 then error("bag " .. i .. " on another") end end
    taken[#taken + 1] = {x = x, z = z}
  end
end)

test("something already put in its new place is not carried along", function()
  local s, old = seats(4, "round")
  State.addSeat(s)
  local c = s.order[2]
  local layout = Layout.compute(s)
  eq(Mover.plan({{x = old[c].x, z = old[c].z, stay = true}}, old, layout.seats, layout), {})
end)

test("boards from before the side boards are only 30 wide", function()
  local s = seats(4, "rect")
  local old, new = Layout.before(s), Layout.compute(s).seats
  local plan = Mover.plan({{x = old.White.x - 14, z = old.White.z}, {x = old.Red.x + 14, z = old.Red.z}}, old, new, nil, 15)
  near(plan[1].x, new.White.x - 14); near(plan[2].x, new.Red.x + 14)
end)
