local Flight = require("mtg/flight")
local Layout = require("mtg.layout")
local State = require("mtg.state")

test("an arc starts at the mouth, ends on the spot and never dips below the table", function()
  local a, b = {0, 2.8, 0}, {20, 1, 10}
  eq(Flight.arc(a, b, 0, 6), a); eq(Flight.arc(a, b, 1, 6), b)
  local top = 0
  for i = 0, 100 do local p = Flight.arc(a, b, i / 100, 6); top = math.max(top, p[2]); eq(p[2] >= 1, true) end
  near(top, 8.8, 0.05)
end)

test("a spiral starts where a thing lies and ends small in the middle", function()
  local p, scale = Flight.spiral({10, 1, 3}, {0, 1, 0}, 0)
  near(p[1], 10); near(p[3], 3); near(scale, 1)
  p, scale = Flight.spiral({10, 1, 0}, {0, 1, 0}, 1)
  near(p[1], 0); near(p[3], 0); near(scale, 0.05)
end)

test("a blast never leaves the place it may use", function()
  local function inside(x, z) return math.abs(x) <= 5 and math.abs(z) <= 5 end
  for i = 0, 100 do local p = Flight.blast({4, 1, 3}, {0, 1, 0}, i / 100, inside); eq(inside(p[1], p[3]), true) end
  local p = Flight.blast({2, 1, 0}, {0, 1, 0}, 0.5, inside)
  eq({p[1] > 2, p[2] > 1}, {true, true}) -- outwards and up
  p = Flight.blast({0, 1, 0}, {0, 1, 0}, 1, inside) -- right in the middle: no division by zero
  eq(p[1] == p[1], true)
end)

test("a point off the table moves to its edge", function()
  for _, shape in ipairs({"rect", "round"}) do
    local s = State.new(); for _ = 1, 4 do State.addSeat(s) end
    State.setShape(s, shape)
    local layout = Layout.compute(s)
    local mx, mz = Layout.target(s, s.order[1])
    eq({Layout.onto(layout, mx, mz)}, {mx, mz})
    local x, z = Layout.onto(layout, 1000, 0)
    eq(x > 10 and x < 200, true)
    local x2, z2 = Layout.onto(layout, x, z); near(x2, x, 0.01); near(z2, z, 0.01)
  end
end)
