-- On-demand player statistics.
local Kit = require("mtg.panels.kit")
local Board = require("mtg.board")
local State = require("mtg.state")
local History = require("mtg/history")
local SeatPanel = require("mtg.panels.seat")
local HEX = SeatPanel.HEX
local Window = {}

local WIDTH, HEIGHT = 690, 374
local TOP = 52 -- below the tabs
local INK, DIM, GRID, BACK = "#e7dccd", "#a8998a", "#33291f", "#120e0b"
local ON, OFF = {background = "#e7dccd", color = "#1a1512"}, {background = "#4a3d33", color = "#ffffff"}

Window.TABS = {life = true, count = true}
Window.STEPS = {turn = true, round = true}
Window.ROWS = 7 -- kinds of counter that fit

local function tab(d, id, x, w, label, size, on, help)
  Kit.button(d, id, x, 0, w, 44, label, size, {background = (on and ON or OFF).background, color = (on and ON or OFF).color}, help)
end

-- The graph's inside: life goes up, turns go right, and the names are in the space on its right.
local LEFT, RIGHT, HIGH, LOW = 50, WIDTH - 196, TOP + 18, HEIGHT - 36

-- The distance between two lines across, so that there are at most five of them above 0.
local function stepFor(most)
  local step = 10
  while most / step > 5 do step = step == 10 and 20 or step == 20 and 50 or step * 2 end
  return step
end

local function signed(n) return (n > 0 and "+" or "−") .. math.abs(n) end

-- What you read when you point at one point of the graph.
local function story(s, ctx, point, i, step)
  local title = not point.by and "Start of the game" or step == "round" and "After board turn " .. point.round
    or "After " .. (ctx.names[point.by] or point.by) .. "'s turn, board turn " .. point.round
  local lines = {title}
  for _, c in ipairs(s.order) do
    local life, change = point.life[c], point.change[c]
    if life then lines[#lines + 1] = (ctx.names[c] or c) .. ": " .. life .. (i > 1 and change ~= 0 and " (" .. signed(change) .. ")" or "") end
  end
  return table.concat(lines, "\n")
end

local function drawGraph(d, s, ctx)
  local points, step = History.points(s, s.window.step), s.window.step
  if #points == 0 then -- before the first turn: what they have now
    local now = {life = {}, change = {}}
    for c, seat in pairs(s.seats) do now.life[c], now.change[c] = seat.life, 0 end
    points[1] = now
  end
  local most = 1
  for _, p in ipairs(points) do for _, c in ipairs(s.order) do most = math.max(most, p.life[c] or 0) end end
  local up = stepFor(most)
  local roof = math.ceil(most / up) * up
  local function X(i) -- a single point is beside the names
    if #points == 1 then return RIGHT end
    return LEFT + (i - 1) / (#points - 1) * (RIGHT - LEFT)
  end
  local function Y(life) return LOW - math.max(0, life) / roof * (LOW - HIGH) end

  for n = 0, roof / up do
    local life = n * up
    Kit.box(d, "grid." .. n, LEFT, Y(life) - 1, RIGHT - LEFT, 2, n == 0 and "#7a6a5a" or GRID)
    Kit.text(d, "gridn." .. n, 0, Y(life) - 12, LEFT - 9, 24, tostring(life), 17, {textAlign = "right", color = DIM})
  end
  -- Below it, the number of each board turn where it ended, as many as there is space for.
  local ends = {}
  for i, p in ipairs(points) do if not p.by or p.last then ends[#ends + 1] = {i = i, n = p.by and p.round or 0} end end
  local every = math.ceil(#ends / 12)
  for k, at in ipairs(ends) do
    if (k - 1) % every == 0 then
      Kit.text(d, "turn." .. at.i, X(at.i) - 20, LOW + 7, 40, 24, tostring(at.n), 17, {textAlign = "center", color = DIM})
    end
  end
  Kit.text(d, "turns", RIGHT + 24, LOW + 7, 150, 24, "Board turn", 17, {color = DIM})

  local names = {}
  for k, c in ipairs(s.order) do
    local from = nil -- where the piece being drawn starts. Level pieces are drawn as one
    for i = 1, #points do
      local life, after = points[i].life[c], points[i + 1] and points[i + 1].life[c]
      if life and after then
        from = from or i
        local level = points[from].life[c] == life and life == after
        local more = points[i + 2] and points[i + 2].life[c]
        if not (level and more == after) then
          Kit.line(d, "line." .. k .. "." .. i, X(from), Y(points[from].life[c]), X(i + 1), Y(after), 4, HEX[c])
          from = nil
        end
      else from = nil end
    end
    local last = points[#points]
    if last.life[c] then names[#names + 1] = {c = c, k = k, life = last.life[c], change = last.change[c], y = Y(last.life[c])} end
  end

  -- Names at the right end of the lines, moved apart where they would touch.
  table.sort(names, function(a, b) if a.y ~= b.y then return a.y < b.y end return a.k < b.k end)
  for i, n in ipairs(names) do n.at = i > 1 and math.max(n.y, names[i - 1].at + 28) or n.y end
  local floor = LOW
  for i = #names, 1, -1 do names[i].at = math.min(names[i].at, floor); floor = names[i].at - 28 end
  for _, n in ipairs(names) do
    Kit.line(d, "lead." .. n.k, X(#points), n.y, RIGHT + 20, n.at, 2, HEX[n.c])
    Kit.box(d, "end." .. n.k, X(#points) - 7, n.y - 7, 14, 14, HEX[n.c], {radius = 7, borderWidth = 2, borderColor = BACK})
    Kit.text(d, "who." .. n.k, RIGHT + 26, n.at - 13, 86, 26, ctx.names[n.c] or n.c, 18, {color = INK, overflow = "hidden", textOverflow = "ellipsis"})
    Kit.text(d, "life." .. n.k, RIGHT + 112, n.at - 13, 40, 26, tostring(n.life), #tostring(n.life) > 3 and 13 or 19, {color = INK, fontStyle = "bold", textAlign = "right"})
    Kit.text(d, "change." .. n.k, RIGHT + 154, n.at - 13, 40, 26, n.change ~= 0 and signed(n.change) or "", 15, {color = DIM})
  end

  -- Over it all: clear places to point at, one for each point.
  if #points > 1 then
    local w = (RIGHT - LEFT) / (#points - 1)
    for i, p in ipairs(points) do
      local x1, x2 = math.max(LEFT, X(i) - w / 2), math.min(RIGHT, X(i) + w / 2)
      local place = Kit.button(d, "point." .. i, x1, HIGH, x2 - x1, LOW - HIGH, "", 10, {background = "#00000000", borderWidth = 0, radius = 0}, story(s, ctx, p, i, step))
      place.events = nil
    end
  end
end

-- The kinds of counter in use, poison first: {name, [colour] = how many}.
function Window.kinds(s)
  local out, at = {{name = State.POISON}}, {[State.POISON:lower()] = 1}
  for _, c in ipairs(s.order) do
    for _, counter in ipairs(s.seats[c].counters) do
      local key = counter.name:lower()
      if counter.n > 0 then
        if not at[key] then out[#out + 1] = {name = counter.name}; at[key] = #out end
        out[at[key]][c] = counter.n
      end
    end
  end
  return out
end

local function drawCounters(d, s, ctx)
  local first, row = 156, 39
  local w = (WIDTH - first - 10) / math.max(1, #s.order)
  for i, c in ipairs(s.order) do
    local x = first + (i - 1) * w
    Kit.text(d, "head." .. i, x + 3, TOP + 6, w - 6, 26, ctx.names[c] or c, 18, {textAlign = "center", color = INK, overflow = "hidden", textOverflow = "ellipsis"})
    Kit.box(d, "headc." .. i, x + 6, TOP + 34, w - 12, 4, HEX[c])
  end
  local kinds = Window.kinds(s)
  local shown = #kinds > Window.ROWS and Window.ROWS - 1 or #kinds
  for r = 1, shown do
    local y, kind = TOP + 44 + (r - 1) * row, kinds[r]
    Kit.box(d, "rule." .. r, 12, y + row - 2, WIDTH - 24, 1, GRID)
    Kit.text(d, "kind." .. r, 14, y, first - 18, row - 2, kind.name, #kind.name > 13 and 16 or 20, {color = INK, overflow = "hidden", textOverflow = "ellipsis"})
    for i, c in ipairs(s.order) do
      local n = kind[c]
      Kit.text(d, "n." .. r .. "." .. i, first + (i - 1) * w, y, w, row - 2, n and SeatPanel.counted(kind.name, n) or "–", 23,
        {textAlign = "center", fontStyle = n and "bold" or "normal", color = not n and "#6f6356" or r == 1 and n >= SeatPanel.WARN and SeatPanel.LETHAL or "#ffffff"})
    end
  end
  if shown < #kinds then
    Kit.text(d, "more", 14, TOP + 44 + shown * row, 400, row - 2, "and " .. #kinds - shown .. " more kinds", 18, {color = DIM})
  end
end

function Window.document(s, ctx)
  local d, life = Kit.new("window", WIDTH, HEIGHT), s.window.show ~= "count"
  tab(d, "window.life", 0, 90, "Life", 23, life, "Everyone's life over the game")
  tab(d, "window.count", 96, 130, "Counters", 23, not life, "Everyone's poison, energy and other counters")
  if life then
    tab(d, "step.turn", WIDTH - 306, 124, "Every turn", 19, s.window.step ~= "round", "A point at the end of each player's turn")
    tab(d, "step.round", WIDTH - 176, 176, "Every board turn", 19, s.window.step == "round", "A point once everyone has had a turn")
  end
  Kit.box(d, "back", 0, TOP, WIDTH, HEIGHT - TOP, BACK, {radius = 10})
  if life then drawGraph(d, s, ctx) else drawCounters(d, s, ctx) end
  return d
end

function Window.update(s, ctx, viewers)
  local o = Board.panelObject("window")
  if not o then return end
  local colours = {}
  for _, c in ipairs(s.order) do if viewers[c] then colours[#colours + 1] = c end end
  if viewers.Black then colours[#colours + 1] = "Black" end
  if #colours == 0 then return Kit.hide(o.VisualUI, o.guid) end
  local d = Window.document(s, ctx)
  Kit.only(d.nodes.root, colours)
  d.nodes.root.style.background = "#241d18"
  Kit.button(d, "graphclose", 244, 0, 120, 44, "Close", 21)
  Kit.show(o.VisualUI, o.guid, d, {space = "screen-fit", anchor = "center", width = WIDTH, height = HEIGHT})
end

return Window
