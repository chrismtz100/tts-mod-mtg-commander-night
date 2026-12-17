local Dice = require("mtg.dice")
local Cannon = require("mtg.cannon")
local Layout = require("mtg.layout")
local State = require("mtg.state")
local Avatars = require("mtg.avatars")

test("a shot comes down where it should", function()
  for _, d in ipairs({8, 15, 25, 40, 75}) do
    local v, y, x = Cannon.speed(d) * math.sqrt(0.5), 4.17, 0
    local up = v
    while y > 1.4 do x, y, up = x + v / 1000, y + up / 1000, up - 25 / 1000 end
    near(x, d, 0.3)
  end
end)

test("every cannon faces its landing place from its own side board", function()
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
        if far < 6 or far > 75 then error(shape .. n .. " " .. c .. " shoots " .. far) end
      end
    end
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

test("only pictures on Steam's own servers are used", function()
  local good = "https://avatars.akamai.steamstatic.com/c5d56249_full.jpg"
  eq(Avatars.read("<x><avatarFull><![CDATA[" .. good .. "]]></avatarFull>"), good)
  eq(Avatars.read("<avatarFull><![CDATA[https://evil.com/steamstatic.com/a.jpg]]></avatarFull>"), nil)
  eq(Avatars.read("<html>"), nil); eq(Avatars.read(nil), nil)
end)
