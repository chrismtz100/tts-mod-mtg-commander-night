local Mover = require("mtg.mover")
local Layout = require("mtg.layout")
local State = require("mtg.state")

local function seats(n, shape)
  local s = State.new()
  for i = 1, n do State.addSeat(s) end
  State.setShape(s, shape)
  return s, Layout.compute(s)
end

test("a card keeps its place on its seat", function()
  local s, old = seats(4, "round")
  State.addSeat(s)
  local after = Layout.compute(s)
  local new = after.seats
  for colour, pose in pairs(old.seats) do
    local x, z = Layout.toWorld(pose, -9, 4)
    local plan = Mover.plan({{x = x, z = z}}, old, after)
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
  local new = Layout.compute(s)
  local c = s.order[3]
  local plan = Mover.plan({{x = old.seats[c].x, z = old.seats[c].z}}, old, new)
  near(plan[1].dyaw, new.seats[c].yaw - old.seats[c].yaw)
end)

test("a card in the middle stays put", function()
  local s, old = seats(4, "round")
  State.addSeat(s)
  eq(Mover.plan({{x = 0, z = 0}, {x = 500, z = 0}}, old, Layout.compute(s)), {})
end)

test("a card over the edge follows its centre", function()
  local s, old = seats(4, "round")
  State.addSeat(s)
  local new, c = Layout.compute(s), s.order[2]
  local x, z = Layout.toWorld(old.seats[c], Layout.HALF - 0.1, 0)
  eq(#Mover.plan({{x = x, z = z}}, old, new), 1)
  x, z = Layout.toWorld(old.seats[c], Layout.HALF + 0.1, 0)
  eq(#Mover.plan({{x = x, z = z}}, old, new), 0)
end)

test("rect to five seats moves nothing", function()
  local s, old = seats(4, "rect")
  State.addSeat(s)
  local objects = {}
  for _, p in pairs(old.seats) do objects[#objects + 1] = {x = p.x + 3, z = p.z} end
  eq(Mover.plan(objects, old, Layout.compute(s)), {})
end)

test("a card on a seat that is going away is left out", function()
  local s, old = seats(4, "round")
  local gone = s.order[4]
  State.removeSeat(s, gone)
  eq(Mover.plan({{x = old.seats[gone].x, z = old.seats[gone].z}}, old, Layout.compute(s)), {})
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

test("things lying loose never end up off the table or on someone's board", function()
  for n = 8, 1, -1 do
    for _, shape in ipairs({"rect", "round"}) do
      local s, old = seats(n, shape)
      local spots = {}
      for x = -125, 125, 4 do for z = -90, 90, 5 do
        if inside(old, x, z) and not Layout.seatAt(old.seats, x, z) then spots[#spots + 1] = {x = x, z = z} end
      end end
      local changes = {function(a) State.addSeat(a) end, function(a) State.removeSeat(a, s.order[1]) end, function(a) State.removeSeat(a, s.order[n]) end}
      for _, change in ipairs(changes) do
        for _, to in ipairs({shape, shape == "rect" and "round" or "rect"}) do
          local after = State.load(State.save(s))
          change(after); State.setShape(after, to)
          local layout = Layout.compute(after)
          for i, o in ipairs(spots) do -- one at a time: there isn't room for them all
            local p = Mover.plan({o}, old, layout, true)[1] or o
            if not inside(layout, p.x, p.z) or Layout.seatAt(layout.seats, p.x, p.z) then
              error(string.format("%s %d to %s %d: %.0f,%.0f ends at %.0f,%.0f", shape, n, to, #after.order, o.x, o.z, p.x, p.z))
            end
          end
        end
      end
    end
  end
end)

test("extra pieces travel with their place, and don't land on each other or the community board", function()
  for n = 2, 7 do
    for _, to in ipairs({"rect", "round"}) do
      local s, old = seats(n, "rect")
      local after = State.load(State.save(s))
      State.addSeat(after); State.setShape(after, to)
      local layout, e = Layout.compute(after), old.extras
      local things = {{x = e.x - 7, z = e.z - 10}, {x = e.x + 7, z = e.z - 10}, {x = e.x + 6, z = e.z - 5}, {x = e.x, z = e.z - e.d + 2}, {x = e.x - e.w + 2, z = e.z + e.d - 2}}
      local plan = Mover.plan(things, old, layout, true)
      eq(#plan, 5)
      for i, a in ipairs(plan) do
        local lx, lz = Layout.toLocal(layout.hub, a.x, a.z)
        if math.abs(lx) < Layout.HUB.hw * layout.hub.scale + 1.2 and math.abs(lz) < Layout.HUB.hd * layout.hub.scale + 1.2 then error(to .. n .. " on the community board") end
        if to == "rect" and not (math.abs(a.x - layout.extras.x) <= layout.extras.w - 1 and math.abs(a.z - layout.extras.z) <= layout.extras.d - 1) then error(n .. ": left behind") end
        for j, b in ipairs(plan) do
          if i < j and math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2) < 2.9 then error(to .. n .. " overlap") end
        end
      end
    end
  end
end)

test("a new bag gets a spot clear of the others", function()
  for _, shape in ipairs({"rect", "round"}) do
    for n = 2, 8 do
      local _, l = seats(n, shape)
      local taken = {}
      for i = 1, 4 do
        local x, z = Layout.spare(l, taken)
        for _, p in ipairs(taken) do if math.sqrt((p.x - x) ^ 2 + (p.z - z) ^ 2) < 2.9 then error(shape .. n .. " bag " .. i .. " on another") end end
        taken[#taken + 1] = {x = x, z = z}
      end
    end
  end
end)

test("something already put in its new place is not carried along", function()
  local s, old = seats(4, "round")
  State.addSeat(s)
  local c = s.order[2]
  local layout = Layout.compute(s)
  eq(Mover.plan({{x = old.seats[c].x, z = old.seats[c].z, stay = true}}, old, layout, true), {})
end)

test("things on the smaller boards of older saves go to the same spot today", function()
  local Upgrade, SPOTS = require("mtg/upgrade"), require("mtg.panels.seat").SPOTS
  local s = seats(4, "rect")
  local after = Layout.compute(s)
  local function go(board, lx, lz, partner, first)
    local before = Layout.before(s, board)
    local x, z = Layout.toWorld(before.seats.Blue, lx, lz)
    local step = Mover.plan({{x = x, z = z}}, before, after, true, Upgrade.new(board, first, function() return partner end).place)[1]
    lx, lz = Layout.toLocal(after.seats.Blue, step.x, step.z)
    return {lx = lx, lz = lz, up = step.up}
  end
  local function on(name, p) near(p.lx, SPOTS[name].lx); near(p.lz, SPOTS[name].lz) end
  for board = 1, 2 do on("deck", go(board, 12.9, 9.5)); on("grave", go(board, 13, 4.6)); on("exile", go(board, 13, -0.3)) end
  on("cmdr1", go(1, -12.95, 9.65, true, true)); on("cmdr2", go(1, -12.95, 3.25, true, true))
  on("cmdr1", go(1, -12.95, 7.49, true)); on("cmdr2", go(1, -12.95, 8.39, true))
  on("cmdr1", go(2, -13.41, 9.05, true)); on("cmdr2", go(2, -13.41, 9.95, true)); on("cmdr1", go(2, -13.41, 9.95, false))
  eq({go(2, -13.41, 9.05, true).up > 0, go(2, -13.41, 9.95, true).up}, {true, 0})
  local tokens, p = require("mtg.room").TOKENS, go(2, 18.5, -8)
  near(p.lx, tokens.lx); near(p.lz, tokens.lz)
  p = go(2, 3, 1); near(p.lx, Layout.MAT_X + 3); near(p.lz, 3)
  p = go(2, 3, -11); eq(p.lz >= require("mtg.panels.seat").MAT_BOTTOM + 1.67, true) -- it was on the buttons
  -- From board 3, 36 x 28 with side boards: the spots, the token bag, and the rest in proportion on the larger mat.
  on("deck", go(3, 15.9, 11.5)); on("grave", go(3, 15.88, 6.26)); on("exile", go(3, 15.88, 0.96))
  on("cmdr1", go(3, -16.3, 10.96, true)); on("cmdr2", go(3, -16.3, 11.86, true))
  p = go(3, 21.5, -11); near(p.lx, tokens.lx); near(p.lz, tokens.lz)
  p = go(3, 9, 2); near(p.lx, Layout.MAT_X + 9 * Layout.MAT_W / 2 / 18); near(p.lz, 2.7)
  p = go(3, -21.5, 6); eq(p.lx > -Layout.HALF and p.lx < Layout.MAT_RIGHT and p.lz > -8, true) -- from the left side board, onto the mat
  -- From board 4, 48 x 34 with smaller cards: the spots, the token bag, and the rest in proportion on today's mat.
  on("deck", go(4, 21.88, 14.56)); on("grave", go(4, 21.9, 9.2)); on("exile", go(4, 21.88, 3.96))
  on("cmdr1", go(4, -22.34, 13.96, true)); on("cmdr2", go(4, -22.34, 14.86, true)); on("cmdr1", go(4, -22.34, 14.86, false))
  p = go(4, -21.2, -8.7); near(p.lx, tokens.lx); near(p.lz, tokens.lz)
  p = go(4, 12, 3); near(p.lx, Layout.MAT_X + 12 * Layout.MAT_W / 2 / 24); near(p.lz, (3 + 11) / 28 * Layout.MAT_D + require("mtg.panels.seat").MAT_BOTTOM)
  p = go(4, 5, -14); eq(p.lz >= require("mtg.panels.seat").MAT_BOTTOM + 1.67, true) -- it was on the buttons
  -- From board 5, 32 x 24.68 with the piles on the mat: the piles go to the side column, the rest moves with the mat.
  on("deck", go(5, 13.5, 9.62)); on("grave", go(5, 13.5, 3.78)); on("exile", go(5, 9.42, 3.78))
  on("cmdr1", go(5, -13.96, 8.76, true)); on("cmdr2", go(5, -13.96, 9.66, true))
  p = go(5, -13.2, -4.04); near(p.lx, tokens.lx); near(p.lz, tokens.lz)
  p = go(5, 4, 2); near(p.lx, Layout.MAT_X + 4); near(p.lz, 1.7)
  -- From board 6, no left column and the piles further apart.
  on("deck", go(6, 16, 9.66)); on("grave", go(6, 16, 4.02)); on("exile", go(6, 16, -1.62))
  on("cmdr1", go(6, -16.66, 8.76, true)); on("cmdr2", go(6, -16.66, 9.66, true))
  p = go(6, 16, -6.24); near(p.lx, tokens.lx); near(p.lz, tokens.lz)
  p = go(6, 4, 2); near(p.lx, 6.7); near(p.lz, 1.7)
  -- From board 7, with no left column: the rest keeps its place on the mat, whose top edge is 0.3 nearer the middle.
  on("deck", go(7, 16, 9.9)); on("grave", go(7, 16, 5.18)); on("exile", go(7, 16, 0.46))
  on("cmdr1", go(7, -16.66, 8.76, true)); on("cmdr2", go(7, -16.66, 9.66, true))
  p = go(7, 16, -4.26); near(p.lx, tokens.lx); near(p.lz, tokens.lz)
  p = go(7, 4, 2); near(p.lx, 6.7); near(p.lz, 1.7)
  -- From board 8, with an empty left column and the commander on the mat.
  on("deck", go(8, 18.7, 9.9)); on("grave", go(8, 18.7, 5.18)); on("exile", go(8, 18.7, 0.46))
  on("cmdr1", go(8, -13.96, 8.76, true)); on("cmdr2", go(8, -13.96, 9.66, true))
  p = go(8, 18.7, -4.26); near(p.lx, tokens.lx); near(p.lz, tokens.lz)
  p = go(8, 4, 2); near(p.lx, 4); near(p.lz, 1.7)
  -- From board 9, with the command zone at the left edge of its column: nothing else moves.
  on("deck", go(9, 18.7, 9.6)); on("grave", go(9, 18.7, 4.88)); on("exile", go(9, 18.7, 0.16))
  on("cmdr1", go(9, -19.6, 8.7, true)); on("cmdr2", go(9, -19.6, 9.6, true))
  p = go(9, -18.7, -8.76); near(p.lx, tokens.lx); near(p.lz, tokens.lz)
  p = go(9, 4, 2); near(p.lx, 4); near(p.lz, 2)
  -- From board 10, with the command zone at the top of its column: nothing else moves.
  on("deck", go(10, 18.7, 9.6)); on("grave", go(10, 18.7, 4.88)); on("exile", go(10, 18.7, 0.16))
  on("cmdr1", go(10, -18.7, 8.7, true)); on("cmdr2", go(10, -18.7, 9.6, true)); on("cmdr1", go(10, -18.7, 9.6, false))
  p = go(10, -18.7, -8.76); near(p.lx, tokens.lx); near(p.lz, tokens.lz)
  p = go(10, 4, 2); near(p.lx, 4); near(p.lz, 2)
  -- From board 11, with the piles at the top of their column.
  on("deck", go(11, 18.7, 9.6)); on("grave", go(11, 18.7, 4.88)); on("exile", go(11, 18.7, 0.16))
  on("cmdr1", go(11, -18.7, 7.7, true)); on("cmdr2", go(11, -18.7, 8.6, true))
  p = go(11, -18.7, 7.7); near(p.lz, 7.7)
  p = go(11, -18.7, -8.76); near(p.lx, tokens.lx); near(p.lz, tokens.lz)
  p = go(11, 4, 2); near(p.lx, 4); near(p.lz, 2)
  -- From board 12, with Import above the deck: only the three piles below it move.
  on("deck", go(12, 18.7, 8.52)); on("grave", go(12, 18.7, 3.8)); on("exile", go(12, 18.7, -0.92))
  on("cmdr1", go(12, -18.7, 7.7, true)); on("cmdr2", go(12, -18.7, 8.6, true))
  p = go(12, -18.7, -8.76); near(p.lx, tokens.lx); near(p.lz, tokens.lz)
  p = go(12, 4, 2); near(p.lx, 4); near(p.lz, 2)
  -- From board 13, with the deck close to the board's top edge: only the three piles move.
  on("deck", go(13, 18.7, 9.6)); on("grave", go(13, 18.7, 4.88)); on("exile", go(13, 18.7, 0.16))
  on("cmdr1", go(13, -18.7, 7.7, true)); on("cmdr2", go(13, -18.7, 8.6, true))
  p = go(13, -18.7, -8.76); near(p.lx, tokens.lx); near(p.lz, tokens.lz)
  p = go(13, 4, 2); near(p.lx, 4); near(p.lz, 2)
  -- From boards 15 and 16, with the tokens at the foot of the left column: only they move.
  for board = 15, 16 do
    p = go(board, -18.7, -8.76); near(p.lx, tokens.lx); near(p.lz, tokens.lz)
    on("deck", go(board, SPOTS.deck.lx, SPOTS.deck.lz)); on("cmdr1", go(board, SPOTS.cmdr1.lx, SPOTS.cmdr1.lz))
    p = go(board, 4, 2); near(p.lx, 4); near(p.lz, 2)
  end
end)

test("what lay between the rows of an older table isn't left on a board", function()
  local s = seats(4, "rect")
  local before, after = Layout.before(s, 2), Layout.compute(s)
  local plan = Mover.plan({{x = 20, z = 0}, {x = -20, z = 0}, {x = 0, z = 0}}, before, after, true, function(_, x, z) return x, z, 0 end)
  eq(#plan, 3)
  for _, p in ipairs(plan) do eq(math.abs(p.x - after.extras.x) < after.extras.w, true) end
end)
