local Dice = require("mtg.dice")
local Cannon = require("mtg.cannon")
local Layout = require("mtg.layout")
local State = require("mtg.state")
local Avatars = require("mtg.avatars")

test("a shot comes down where it should", function()
  for _, d in ipairs({4, 8, 15, 25}) do
    local v, y, x = Cannon.speed(d) * math.sqrt(0.5), select(2, Cannon.mouth({x = 0, z = 0, yaw = 0})), 0
    local up = v
    while y > 1.4 do x, y, up = x + v / 1000, y + up / 1000, up - 25 / 1000 end
    near(x, d, 0.3)
  end
end)

test("a shot's colour is never the one before it, and every colour comes up", function()
  local last, seen, kinds = nil, {}, 0
  for _ = 1, 1000 do
    local n = Dice.nextColour(last)
    eq({Dice.COLOURS[n] ~= nil, n ~= last}, {true, true})
    if not seen[n] then seen[n], kinds = true, kinds + 1 end
    last = n
  end
  eq(kinds, #Dice.COLOURS)
end)

test("every cannon faces the middle of its own mat", function()
  for _, shape in ipairs({"rect", "round"}) do
    for n = 1, 8 do
      local s = State.new()
      for _ = 1, n do State.addSeat(s) end
      State.setShape(s, shape)
      for _, c in ipairs(s.order) do
        local cannon, x, z = Layout.cannon(s, c), Layout.target(s, c)
        eq(Layout.seatAt(Layout.compute(s).seats, cannon.x, cannon.z), c)
        local far = math.sqrt((x - cannon.x) ^ 2 + (z - cannon.z) ^ 2)
        local a = math.rad(cannon.yaw)
        near(cannon.x + far * math.sin(a), x, 0.01); near(cannon.z + far * math.cos(a), z, 0.01)
        if far < 13 or far > 25 then error(shape .. n .. " " .. c .. " shoots " .. far) end
      end
    end
  end
end)

test("the cannon fits inside its place, in the middle", function()
  local s = State.new()
  State.addSeat(s)
  local colour = s.order[1]
  local pose, cannon = Layout.compute(s).seats[colour], Layout.cannon(s, colour)
  local a, size = math.rad(cannon.yaw), Layout.CANNON_SIZE
  local x1, x2, z1, z2 = math.huge, -math.huge, math.huge, -math.huge
  for line in io.lines("assets/mesh/cannon.obj") do
    local x, z = line:match("^v (%S+) %S+ (%S+)")
    if x then
      x, z = x * size, z * size
      local lx, lz = Layout.toLocal(pose, cannon.x + x * math.cos(a) + z * math.sin(a), cannon.z - x * math.sin(a) + z * math.cos(a))
      lx, lz = lx - Layout.CANNON.x, lz - Layout.CANNON.z
      x1, x2, z1, z2 = math.min(x1, lx), math.max(x2, lx), math.min(z1, lz), math.max(z2, lz)
    end
  end
  near((x1 + x2) / 2, 0, 0.05); near((z1 + z2) / 2, 0, 0.05)
  for _, room in ipairs({Layout.CORNER.w + x1, Layout.CORNER.w - x2, Layout.CORNER.d + z1, Layout.CORNER.d - z2}) do
    eq(room > 0.05 and room < 0.2, true) -- its place fits closely around it
  end
end)

test("what dice show", function()
  eq(Dice.sum({}), ""); eq(Dice.sum({14}), "14"); eq(Dice.sum({3, 5}), "3 + 5 = 8")
  eq(Dice.sum({"heads"}), "heads"); eq(Dice.sum({"heads", "tails", "heads"}), "2 heads, 1 tails")
  eq(Dice.read({type = "Coin", getValue = function() return 1 end}), "heads")
  eq(Dice.read({type = "Dice", getValue = function() return 1 end}), 1)
  for _, kind in ipairs(Dice.KINDS) do eq(Dice.isKind(kind), true); eq(Dice.data(kind, {1, 2, 3}).Transform.posY, 2) end
  eq(Dice.isKind("d7"), false)
end)

test("who rolled the highest, in seat order", function()
  local order = {"Red", "Blue", "White"}
  eq({Dice.highest(order, {Red = 4, Blue = 17, White = 9})}, {{"Blue"}, 17})
  eq({Dice.highest(order, {White = 17, Red = 17, Blue = 9})}, {{"Red", "White"}, 17})
  eq({Dice.highest(order, {White = 1})}, {{"White"}, 1})
  eq({Dice.highest(order, {})}, {{}})
end)

test("only pictures on Steam's own servers are used", function()
  local good = "https://avatars.akamai.steamstatic.com/c5d56249_full.jpg"
  eq(Avatars.read("<x><avatarFull><![CDATA[" .. good .. "]]></avatarFull>"), good)
  eq(Avatars.read("<avatarFull><![CDATA[https://evil.com/steamstatic.com/a.jpg]]></avatarFull>"), nil)
  eq(Avatars.read("<html>"), nil); eq(Avatars.read(nil), nil)
end)
