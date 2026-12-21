local Window = require("mtg/panels/window")
local Kit = require("mtg.panels.kit")
local State = require("mtg.state")
local TurnsLogic = require("mtg/turns")
local Console = require("mtg.panels.console")
local Shelf = require("mtg/panels/shelf")
local DicePanel = require("mtg.panels.dice")
local PilesPanel = require("mtg/panels/piles")

local function game(n, turns)
  local s = State.new()
  for _ = 1, n do State.addSeat(s) end
  TurnsLogic.startTurn(s, s.order[1], false)
  for t = 1, turns or 0 do
    for i, c in ipairs(s.order) do State.setLife(s, c, s.seats[c].life - (t * i) % 4) end
    TurnsLogic.startTurn(s, s.order[t % n + 1], true)
  end
  return s
end
local ctx = {names = {Red = "Somebody with a long name"}}

local function check(d, name)
  local root, n, cut = d.nodes.root.style, 0, {}
  for _, node in pairs(d.nodes) do -- what lies in a control that cuts off its content can't stick out
    if node.style.overflow == "hidden" then for _, id in ipairs(node.children or {}) do cut[id] = true end end
  end
  for id, node in pairs(d.nodes) do
    n = n + 1
    if not id:match("^[%w%._%-]+$") then error("bad name " .. id) end
    local b = node.style
    if id ~= "root" and not cut[id] and not b.rotateZ and (b.left < -0.01 or b.top < -0.01 or b.left + b.width > root.width + 0.01 or b.top + b.height > root.height + 0.01) then
      error(name .. ": " .. id .. " is outside its panel")
    end
  end
  if n > 1024 then error(name .. " has " .. n .. " controls, more than TTS takes") end
end

test("everything on the community board fits its part, also with eight players and a long game", function()
  for _, n in ipairs({1, 2, 8}) do
    for _, turns in ipairs({0, 1, 60}) do
      for _, step in ipairs({"turn", "round"}) do
        local s = game(n, turns)
        s.window.step = step
        check(Window.document(s, ctx), n .. " players, " .. turns .. " turns, " .. step)
        s.window.show = "count"
        for i, c in ipairs(s.order) do for k = 1, 6 do State.addCounter(s, c, "Kind " .. i .. " " .. k); State.count(s, c, k + 1, 120) end end
        check(Window.document(s, ctx), "counters")
      end
    end
  end
  check(Console.document(game(8, 3), ctx), "console"); check(Shelf.document(), "shelf"); check(DicePanel.document(), "dice"); check(PilesPanel.document(State.new()), "piles")
end)

test("a line runs from each point to the next, and level stretches are one piece", function()
  local s = game(2)
  TurnsLogic.startTurn(s, "Blue", true); TurnsLogic.startTurn(s, "Red", true)
  State.setLife(s, "Blue", 20); TurnsLogic.startTurn(s, "Blue", true)
  local n, reds, blues = Window.document(s, ctx).nodes, 0, {}
  for id, node in pairs(n) do
    if id:find("^line%.1%.") then reds = reds + 1; eq(node.style.rotateZ, 0) end
    if id:find("^line%.2%.") then blues[#blues + 1] = node.style end
  end
  eq({reds, #blues}, {1, 2}) -- level for two turns, then down
  local down = blues[1].rotateZ ~= 0 and blues[1] or blues[2]
  eq(down.rotateZ > 0, true)
  local a = math.rad(down.rotateZ)
  local x, y = down.left + down.width / 2 + down.width / 2 * math.cos(a), down.top + 2 + down.width / 2 * math.sin(a)
  near(x, n["end.2"].style.left + 7); near(y, n["end.2"].style.top + 7)
end)

test("names at the end of the lines never touch", function()
  local s = game(8, 1)
  local n, tops = Window.document(s, ctx).nodes, {}
  for k = 1, 8 do tops[k] = n["who." .. k].style.top end
  table.sort(tops)
  for k = 2, 8 do eq(tops[k] - tops[k - 1] >= 26, true) end
end)

test("pointing at the graph tells the turn and everyone's life", function()
  local s = game(2)
  State.setLife(s, "Blue", 33); TurnsLogic.startTurn(s, "Blue", true)
  eq(Window.document(s, {names = {Red = "Sam"}}).nodes["point.2"].props.help, "After Sam's turn, board turn 1\nSam: 40\nBlue: 33 (−7)")
end)

test("the counters of all players: poison first, the same kind in one row, nothing that is at 0", function()
  local s = game(3)
  State.addCounter(s, "Red", "Energy"); State.addCounter(s, "Blue", "energy"); State.addCounter(s, "White", "Rad")
  State.count(s, "Red", 2, 5); State.count(s, "Blue", 2, 3)
  eq(Window.kinds(s), {{name = "Poison"}, {name = "Energy", Red = 5, Blue = 3}})
end)

test("a clock tick changes nothing in the window", function()
  local s = game(4, 9)
  local before = Window.document(s, ctx)
  TurnsLogic.advance(s, 1)
  eq(Kit.diff(before, Window.document(s, ctx)), {})
end)

-- In TTS a bare "local x" keeps whatever its place held before, such as a table from an earlier loop.
test("every local in the mod starts with a value", function()
  local files, bare = io.popen(package.config:sub(1, 1) == "\\" and "dir /s /b Global\\*.lua" or "find Global -name '*.lua'"), {}
  for path in files:lines() do
    local n = 0
    for line in io.lines(path) do
      n = n + 1
      local code = line:gsub("%-%-.*", "")
      if code:match("^%s*local%s+[%w_,%s]+$") and not code:match("local%s+function") then bare[#bare + 1] = path .. ":" .. n end
    end
  end
  files:close()
  eq(bare, {})
end)
