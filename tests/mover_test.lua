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
  local x, z = Layout.toWorld(old[c], 14.9, 0)
  eq(#Mover.plan({{x = x, z = z}}, old, new), 1)
  x, z = Layout.toWorld(old[c], 15.1, 0)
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
