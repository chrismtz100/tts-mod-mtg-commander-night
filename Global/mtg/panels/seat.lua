-- The panel on each board: card spots and controls. 50 pixels are one inch. The playmat and the
-- highlight under it are solid objects, made in board.lua. Below the mat, in two rows: life and turns, then
-- commander damage or the player's counters. Down the column left of the mat: the player's time, the command zone, the place for the
-- token pile and mana. Down the column right of it: deck, grave, exile, Import, the cannon and what it rolled.
local Kit = require("mtg.panels.kit")
local Clocks = require("mtg.clocks")
local Mats = require("mtg.mats")
local Board = require("mtg.board")
local Layout = require("mtg.layout")
local State = require("mtg.state")
local SeatPanel = {}

SeatPanel.HEX = {Red = "#da1918", Blue = "#1f87ff", White = "#ffffff", Green = "#31b32b", Orange = "#f4641d",
  Purple = "#a020f0", Yellow = "#e7e52c", Pink = "#f570ce"}
SeatPanel.PLAIN, SeatPanel.LETHAL = "#ffffff", "#ff6a5c"
SeatPanel.HEALTH = { -- low life, by State.danger: yellow, orange, red
  {text = "#ffd84a", back = "#3a3012"}, {text = "#ff9a3c", back = "#472810"}, {text = "#ff6a5c", back = "#5c1a15"},
}
SeatPanel.DEADLY, SeatPanel.WARN = 10, 8 -- poison counters
local HEX = SeatPanel.HEX

local WIDTH, HEIGHT, MAT = 50 * Layout.W, 50 * Layout.D, 50 * Layout.MAT_D
local MAT_L = 50 * Layout.SIDE -- the mat and the rows below it start here, right of the left column
local MAT_R = MAT_L + 50 * Layout.MAT_W -- and end here, where the right column starts
local FACE = Layout.FACE.size
local PILE = Layout.PILE
local SPOT_W, SPOT_H = PILE.w, PILE.h -- a card with a thin edge around it
SeatPanel.SPOT_W, SeatPanel.SPOT_H = SPOT_W, SPOT_H

-- The left column, in pixels from the top left of the seat: what is in it starts at LEFT and ends at LEFT_R.
local LEFT, LEFT_R = 8, MAT_L - 8

-- Where cards go. The command zone is in the middle of the left column, in line with the token pile's place.
-- The partner's card lies behind the commander's, with its top edge showing. Deck, grave
-- and exile are down the right column, each with its name in the middle, under the cards.
local SIDE_COLUMN = MAT_R + (50 * Layout.SIDE - PILE.w) / 2
local function pile(i, label) return {SIDE_COLUMN, PILE.top + (i - 1) * PILE.step, label} end
local ZONE = (MAT_L - SPOT_W) / 2
local BOXES = {
  cmdr2 = {ZONE, 60}, cmdr1 = {ZONE, 105, "Commander"},
  deck = pile(1, "Deck"), grave = pile(2, "Grave"), exile = pile(3, "Exile"),
}
SeatPanel.SPOTS = {} -- the same centres in seat inches
for name, b in pairs(BOXES) do
  SeatPanel.SPOTS[name] = {lx = (b[1] + SPOT_W / 2 - WIDTH / 2) / 50, lz = (HEIGHT / 2 - b[2] - SPOT_H / 2) / 50}
end
SeatPanel.MAT_BOTTOM = (HEIGHT / 2 - MAT) / 50

-- The spot at this place. Where the two commander spots overlap, the nearer one.
function SeatPanel.spotAt(lx, lz, partner)
  local found, best = nil, nil
  for name, spot in pairs(SeatPanel.SPOTS) do
    local dx, dz = lx - spot.lx, lz - spot.lz
    if math.abs(dx) <= SPOT_W / 100 and math.abs(dz) <= SPOT_H / 100 and (name ~= "cmdr2" or partner) then
      local d = dx * dx + dz * dz
      if not best or d < best then found, best = name, d end
    end
  end
  return found
end

-- For the seat's object, so they move with it: the piles, the commanders and the token pile. Cards turn to face the seat's player.
function SeatPanel.snapPoints(partner)
  local points = {}
  for _, name in ipairs({"deck", "grave", "exile", "cmdr1", "cmdr2"}) do
    if name ~= "cmdr2" or partner then
      local spot = SeatPanel.SPOTS[name]
      points[#points + 1] = {position = {spot.lx, 0.6, spot.lz}, rotation = {0, 180, 0}, rotation_snap = true}
    end
  end
  points[#points + 1] = {position = {Layout.TOKENS.x, 0.6, Layout.TOKENS.z}, rotation = {0, 180, 0}, rotation_snap = true}
  return points
end

function SeatPanel.ringColour(s, colour)
  local ring = s.seats[colour].ring
  return ring ~= "" and ring or HEX[colour]
end

local OUTLINED = {textAlign = "center", textOutlineWidth = 2, textOutlineColor = "#000000c0", textOverflow = "ellipsis", overflow = "hidden"}

local FRAME = {borderWidth = 3, borderColor = "#ffffff80", radius = 10}
local function drawSpot(d, id, labelId, b, size)
  Kit.box(d, id, b[1], b[2], SPOT_W, SPOT_H, "#00000048", FRAME)
  if b[3] then Kit.text(d, labelId, b[1], b[2], SPOT_W, SPOT_H, b[3], size or 28, OUTLINED) end -- under the card
end

-- Deck, grave and exile: one frame around the spot and a cell on its right with how many cards lie there,
-- as the command zone has its tax. The cell ends as far from the board's edge as LEFT.
SeatPanel.COUNT = 50 * Layout.SIDE - (SIDE_COLUMN - MAT_R) - SPOT_W - LEFT -- the cell's width, right of the spot
local function drawPile(d, name, b, n)
  local x, y, line = b[1], b[2], FRAME.borderWidth
  Kit.box(d, "zone." .. name, x, y, SPOT_W + SeatPanel.COUNT, SPOT_H, "#00000048", FRAME)
  Kit.box(d, "spot." .. name, x, y, SPOT_W, SPOT_H, "#00000000")
  Kit.box(d, "line." .. name, x + SPOT_W - line, y + line, line, SPOT_H - 2 * line, FRAME.borderColor)
  Kit.text(d, "label." .. name, x, y, SPOT_W, SPOT_H, b[3], 28, OUTLINED) -- under the card
  local text = tostring(n or 0)
  Kit.text(d, "count." .. name, x + SPOT_W, y, SeatPanel.COUNT - line, SPOT_H, text, #text >= 3 and 18 or 24,
    {textAlign = "center", fontStyle = "bold", color = (n or 0) > 0 and "#ffffff" or "#978a7a"})
end

-- The frame of each command spot is wider than the card: the cell on its left is that commander's tax. Left
-- click adds 2, right click takes 2 away, as for mana. TAX: how the words are placed in each cell.
-- The partner's cell is low, so its words are smaller and closer together, to be in the middle of it.
local TAX = {
  {word = 15, size = 30, top = 99, above = 82, gap = 0, below = 82},
  {word = 14, size = 21, top = 9, above = 0, gap = 4, below = 0},
}
local CELL, LINE = ZONE - LEFT, FRAME.borderWidth
local function divider(d, id, x, y, h) Kit.box(d, id, x, y, LINE, h, FRAME.borderColor) end
local function drawTax(d, seat, i, y, h)
  local whose = i == 1 and "Commander" or "Partner"
  local help = whose .. " tax: left-click to add 2, right-click to take 2 away"
  local x, w, at = LEFT + LINE, CELL - LINE, TAX[i]
  local label = Kit.button(d, "tax." .. i .. ".word", x, y, w, at.top, "Tax", at.word,
    {radius = 0, borderWidth = 0, background = "#00000000", color = "#d3c7b5", paddingTop = at.above}, help)
  local n = Kit.button(d, "tax." .. i, x, y + at.top, w, h - at.top, tostring(seat.tax[i]), at.size,
    {radius = 0, borderWidth = 0, background = "#00000000", fontStyle = "bold", paddingTop = at.gap, paddingBottom = at.below}, help)
  label.events = {["pointer-down"] = {callback = "act"}} -- it says which button was pressed
  n.events = {["pointer-down"] = {callback = "act"}}
end

-- Without a partner: a dashed outline of as much of their spot as shows above the commander's. Pressing it
-- makes the spot real. Panels have no dashed borders, so each dash is a box.
local DASH, DASH_W = 16, 3
local function drawPartnerOutline(d)
  local x, y, h = BOXES.cmdr2[1], BOXES.cmdr2[2], BOXES.cmdr1[2] - BOXES.cmdr2[2]
  local function dash(id, left, top, w, tall) Kit.box(d, "dash." .. id, left, top, w, tall, FRAME.borderColor) end
  for i = 0, 6 do dash("top." .. i, x + i * (SPOT_W - DASH) / 6, y, DASH, DASH_W) end
  for i = 0, 1 do
    local top = i == 0 and y + DASH_W or y + 26 -- the first starts below the dash along the top
    local tall = i == 0 and DASH - DASH_W or DASH
    dash("left." .. i, x, top, DASH_W, tall)
    dash("right." .. i, x + SPOT_W - DASH_W, top, DASH_W, tall)
  end
  Kit.button(d, "partner", x, y, SPOT_W, h, "+ Partner", 24, {background = "#00000048"},
    "Add a second commander: makes a place for their card here")
end

-- In the left column, below the time. Of the partner's spot, only what shows above the commander's is drawn, with
-- the button that removes it in a cell on its right: a card in the spot covers everything inside it.
local function drawCommandZone(d, seat)
  local front, back = BOXES.cmdr1, BOXES.cmdr2
  local strip, right = front[2] - back[2], ZONE + SPOT_W
  if seat.partner then
    Kit.box(d, "zone.cmdr2", LEFT, back[2], 2 * CELL + SPOT_W, strip + LINE, "#00000048", FRAME)
    Kit.box(d, "spot.cmdr2", ZONE, back[2], SPOT_W, strip, "#00000000")
    divider(d, "line.cmdr2", ZONE, back[2] + LINE, strip - LINE)
    divider(d, "line.remove", right - LINE, back[2] + LINE, strip - LINE)
    Kit.text(d, "label.cmdr2", ZONE, back[2] + 4, SPOT_W, 36, "Partner", 24, OUTLINED)
    drawTax(d, seat, 2, back[2] + LINE, strip - LINE)
    Kit.button(d, "partner", right, back[2] + LINE, CELL - LINE, strip - LINE, "×", 30, {radius = 0, background = "#00000000"},
      "Remove the partner's place and tax")
  else
    drawPartnerOutline(d)
  end
  Kit.box(d, "zone.cmdr1", LEFT, front[2], CELL + SPOT_W, SPOT_H, "#00000048", FRAME)
  Kit.box(d, "spot.cmdr1", ZONE, front[2], SPOT_W, SPOT_H, "#00000000")
  divider(d, "line.cmdr1", ZONE, front[2] + LINE, SPOT_H - 2 * LINE)
  Kit.text(d, "label.cmdr1", ZONE, front[2] + SPOT_H - 42, SPOT_W, 36, front[3], 23, OUTLINED) -- at the foot, under the card
  drawTax(d, seat, 1, front[2] + LINE, SPOT_H - 2 * LINE)
end

local ROW_H = 120
local ROW_START, LEFT_END = MAT_L + 20, MAT_R - 12 -- the rows below the mat start and end here

-- A cell beside a number, which takes the same clicks: the sum of the latest ones. by: that sum; good: the
-- sign of a change that is good news.
local RECENT_W = 54
local function drawRecent(d, id, x, y, h, by, size, good, help)
  local label = by > 0 and "+" .. by or by < 0 and "−" .. -by or ""
  local long = #tostring(math.abs(by)) + 1
  local sum = Kit.button(d, id, x, y, RECENT_W, h, label, math.min(size, math.floor(RECENT_W / (0.6 * long))),
    {background = "#00000000", fontStyle = "bold", borderWidth = 0, color = by * good > 0 and "#8fd694" or "#ffc46b"}, help)
  sum.events = {["pointer-down"] = {callback = "act"}} -- it says which button was pressed
  return sum
end

-- A number to click: left adds 1, right takes 1 away. Just after, the sum of those clicks shows on its right.
local function drawClicked(d, id, x, y, w, h, n, size, style, by, bySize, good, help)
  style.background, style.fontStyle, style.borderWidth = "#00000000", "bold", 0 -- the box behind both is the caller's
  local number = Kit.button(d, id, x, y, w - RECENT_W, h, tostring(n), size, style, help)
  number.events = {["pointer-down"] = {callback = "act"}}
  drawRecent(d, id .. ".recent", x + w - RECENT_W, y, h, by, bySize, good, help)
end

-- In place of a life total of 0 or less. number: the control it stands in for. blink: it is faint just now.
function SeatPanel.skull(d, id, x, y, w, h, size, number, dead, blink, help)
  local skull = Kit.icon(d, id, x, y, w, h, "skull", size, SeatPanel.LETHAL, "No life left", help)
  number.props.visible, skull.props.visible = not dead, dead
  skull.style.opacity = dead and blink and 0.15 or 1
  return skull
end

-- The row below shows the commander damage or the seat's own counters. These two buttons switch it. The one that
-- isn't shown says the number that could lose the game: the most damage from one commander, or the poison.
local SWITCH_W, CHIPS = 200, ROW_START + 210 -- where the row itself starts
local LOW_Y = MAT + 10 + ROW_H + 10
local function drawSwitch(d, seat)
  local counters, h = seat.low == "count", (ROW_H - 6) / 2
  local function one(id, y, on, label, hidden, danger, help)
    Kit.box(d, "lowbox." .. id, ROW_START, y, SWITCH_W, h, on and "#e7dccd" or danger and "#8c1f17" or "#4a3d33", {radius = 8})
    local ink = on and "#1a1512" or "#ffffff"
    Kit.text(d, "lowlabel." .. id, ROW_START, on and y or y + 3, SWITCH_W, on and h or 28, label, 18, {textAlign = "center", color = ink, fontStyle = "bold"})
    Kit.text(d, "lownote." .. id, ROW_START, y + 30, SWITCH_W, 22, hidden, 17, {textAlign = "center", color = ink}).props.visible = not on
    Kit.button(d, "low." .. id, ROW_START, y, SWITCH_W, h, "", 20, {background = "#00000000", borderWidth = 0}, help)
  end
  local worst, poison = State.worstDamage(seat), State.poison(seat)
  one("dmg", LOW_Y, not counters, "Commander damage", "Most: " .. worst, worst >= 18, "Damage from each commander")
  one("count", LOW_Y + h + 6, counters, "Counters", "Poison: " .. poison, poison >= SeatPanel.WARN, "Poison, energy and other counters you have")
end

local function drawDamage(d, s, colour, ctx)
  local recent = (ctx.recent or {})[colour] or {}
  local seat, others, at = s.seats[colour], {}, 0
  for i, c in ipairs(s.order) do if c == colour then at = i end end
  for i = 1, #s.order - 1 do others[i] = s.order[(at + i - 1) % #s.order + 1] end
  local y = LOW_Y
  local w = math.min(300, math.floor((LEFT_END - CHIPS + 10) / math.max(1, #others)) - 10)
  for i, c in ipairs(others) do
    local x = CHIPS + (i - 1) * (w + 10)
    Kit.box(d, "chip." .. c, x, y, w, ROW_H, "#2f2620", {radius = 8})
    Kit.box(d, "chipc." .. c, x, y, 10, ROW_H, HEX[c])
    Kit.text(d, "dmgname." .. c, x + 14, y + 1, w - 18, 34, ctx.names[c] or c, 26,
      {textAlign = "center", color = "#d3c7b5", overflow = "hidden", textOverflow = "ellipsis"})
    local rows = s.seats[c].partner and 2 or 1
    local h = rows == 2 and 39 or 80
    for k = 1, rows do
      local top, id = y + 36 + (k - 1) * 41, c .. "." .. k
      local n = (seat.dmg[c] or {0, 0})[k]
      local help = "Damage from " .. (ctx.names[c] or c) .. "'s " .. (k == 1 and "commander" or "second commander")
        .. ": left-click to add 1, right-click to take 1 away"
      Kit.box(d, "dmgbox." .. id, x + 14, top, w - 18, h, "#4a3d33", {radius = 8}) -- one button to look at, two to click
      drawClicked(d, "dmg." .. id, x + 14, top, w - 18, h, n, rows == 2 and 30 or math.min(50, math.floor((w - 18 - 2 * RECENT_W) / (0.6 * math.max(2, #tostring(n))))),
        {paddingLeft = RECENT_W, color = n >= 21 and SeatPanel.LETHAL or SeatPanel.PLAIN}, recent[id] or 0, rows == 2 and 22 or 26, -1, help)
    end
  end
end

-- How a counter's number is written. Nobody has two of the city's blessing.
function SeatPanel.counted(name, n)
  if State.mostOf(name) == 1 then return n > 0 and "Yes" or "No" end
  return tostring(n)
end

-- The seat's own counters, clicked like the damage, then the button for more. Poison is always the first and
-- turns red at DEADLY.
local function drawCounters(d, seat, recent)
  local w = math.floor((LEFT_END - CHIPS + 10) / State.MOST_COUNTERS) - 10
  for i, c in ipairs(seat.counters) do
    local x, deadly = CHIPS + (i - 1) * (w + 10), i == 1 and c.n >= SeatPanel.DEADLY
    local n = SeatPanel.counted(c.name, c.n)
    Kit.box(d, "row." .. i, x, LOW_Y, w, ROW_H, deadly and "#5c1a15" or "#2f2620", {radius = 8})
    Kit.box(d, "rowc." .. i, x, LOW_Y, 10, ROW_H, i == 1 and "#a5d16a" or "#6a4a34")
    Kit.text(d, "cname." .. i, x + 14, LOW_Y + 1, i > 1 and w - 48 or w - 18, 34, c.name, #c.name > 11 and 18 or 23,
      {textAlign = "center", overflow = "hidden", textOverflow = "ellipsis", color = "#d3c7b5"})
    if i > 1 then Kit.button(d, "uncount." .. i, x + w - 32, LOW_Y + 3, 28, 30, "×", 24, {radius = 6, background = "#00000000"}, "Remove this counter") end
    Kit.box(d, "countbox." .. i, x + 14, LOW_Y + 36, w - 18, 80, "#4a3d33", {radius = 8})
    drawClicked(d, "count." .. i, x + 14, LOW_Y + 36, w - 18, 80, n, math.min(50, math.floor((w - 18 - 2 * RECENT_W) / (0.6 * #n))),
      {paddingLeft = RECENT_W, color = deadly and SeatPanel.LETHAL or SeatPanel.PLAIN}, recent["count." .. c.name] or 0, 26, i == 1 and -1 or 1,
      c.name .. ": left-click to add 1, right-click to take 1 away")
  end
  if #seat.counters < State.MOST_COUNTERS then
    Kit.button(d, "counters", CHIPS + #seat.counters * (w + 10), LOW_Y, math.min(w, 130), ROW_H, "+ Add", 28, nil, "Energy, experience, rad, or any name you type")
  end
end

-- Between life and Draw, until the first hand is kept or the player's first turn is over.
local OPEN_X, OPEN_W = (WIDTH + 200) / 2 + 10, 118
local function drawOpening(d, seat, y, h)
  if seat.opening == "kept" or seat.turns > 0 then return end
  if seat.opening == "new" then
    Kit.button(d, "opening.draw", OPEN_X, y, OPEN_W, h, "Draw 7", 30, {background = "#4f6f3a", fontStyle = "bold"}, "Draw your opening hand")
    return
  end
  local half, owed = (h - 6) / 2, State.owed(seat)
  Kit.button(d, "opening.keep", OPEN_X, y, OPEN_W, half, owed > 0 and "Keep " .. State.HAND - owed or "Keep", 24, {background = "#4f6f3a", fontStyle = "bold"},
    owed > 0 and "Choose " .. owed .. " to put on the bottom, and keep the rest" or "Keep this hand")
  Kit.button(d, "opening.mulligan", OPEN_X, y + half + 6, OPEN_W, half, "Mulligan", 23, nil,
    seat.mulligans == 0 and "Shuffle this hand back and draw 7 more. The first one is free" or "Shuffle this hand back and draw 7 more. You keep one card fewer")
end

-- Your life, in the middle of the board: clicked like the damage, or held to go on. What was just lost shows on its left, what
-- was gained on its right, so the number stays in the middle.
local LIFE_W = 200
local function drawLife(d, s, colour, ctx, y, h)
  local x, w = (WIDTH - LIFE_W) / 2, LIFE_W - 2 * RECENT_W
  local nx, by = x + RECENT_W, ((ctx.recent or {})[colour] or {}).life or 0
  local n, low = tostring(s.seats[colour].life), SeatPanel.HEALTH[State.danger(s, colour)]
  Kit.box(d, "lifebox", x, y, LIFE_W, h, low and low.back or "#2f2620", {radius = 8})
  local help = "Life: left-click to add 1, right-click to take 1 away. Hold to keep going"
  local lost = drawRecent(d, "life.lost", x, y, h, math.min(by, 0), 32, 1, help)
  local number = Kit.button(d, "life", nx, y, w, h, n, math.min(66, math.floor(w / (0.6 * #n))),
    {background = "#00000000", fontStyle = "bold", borderWidth = 0, color = low and low.text or SeatPanel.PLAIN}, help)
  local gained = drawRecent(d, "life.gained", nx + w, y, h, math.max(by, 0), 32, 1, help)
  local skull = SeatPanel.skull(d, "life.skull", nx, y, w, h, 84, number, State.isDead(s, colour), ctx.blink, help)
  for _, node in ipairs({lost, number, gained, skull}) do -- they can be held, so they also say when that ends
    node.events = {["pointer-down"] = {callback = "act"}, ["pointer-up"] = {callback = "act"}, ["pointer-exit"] = {callback = "act"}}
  end
end

-- In the left column, below the command zone: the place for the token pile.
local function drawTokens(d)
  local top = HEIGHT / 2 - 50 * Layout.TOKENS.z - SPOT_H / 2
  drawSpot(d, "tokenspot", "tokenlabel", {WIDTH / 2 + 50 * Layout.TOKENS.x - SPOT_W / 2, top, "Tokens"})
end

-- Near the foot of the right column: a click area over the cannon, which opens the cannon's window. Below it,
-- what the last shot showed: the total, and under it the dice, if there were several.
local function corner(spot) return 50 * spot.x + WIDTH / 2, HEIGHT / 2 - 50 * spot.z end
local CORNER_W, CORNER_H = 100 * Layout.CORNER.w, 100 * Layout.CORNER.d
local function drawDice(d, rolled)
  local cx, cy = corner(Layout.CANNON)
  Kit.button(d, "cannon", cx - CORNER_W / 2, cy - CORNER_H / 2, CORNER_W, CORNER_H, "", 20, {background = "#00000000"},
    "Dice cannon: choose dice and fire")
  local rx, ry = corner(Layout.ROLLED)
  local w, h = 50 * Layout.ROLLED.w, 50 * Layout.ROLLED.d
  rx, ry = rx - w / 2, ry - h / 2
  rolled = rolled or ""
  local dice, total = rolled:match("^(.*) = (.-)$")
  local shown = total or rolled
  Kit.text(d, "rolled", rx, ry, w, 64, shown, #shown <= 4 and 56 or #shown <= 10 and 40 or 28,
    {textAlign = "center", fontStyle = "bold", overflow = "hidden", textOverflow = "ellipsis"})
  Kit.text(d, "rolleddice", rx, ry + 64, w, h - 64, dice or "", #(dice or "") <= 20 and 24 or 17,
    {textAlign = "center", overflow = "hidden", textOverflow = "ellipsis", color = "#d3c7b5"})
end

-- What stands on the End turn button. place: how many turns until this seat's, or nil before the first.
function SeatPanel.turnLabel(place)
  if not place then return "Not started" end
  if place == 0 then return "End turn" end
  if place == 1 then return "You're next" end
  return place .. (place == 2 and "nd" or place == 3 and "rd" or "th") .. " in line"
end

local WHO = ROW_START + 202 -- the name, right of the gear and the picture
local WHO_W = (WIDTH - LIFE_W) / 2 - 12 - WHO

-- ctx: names and pictures = {[colour] = the player sitting there}, flash = true on every other
-- second, places = {[colour] = how many turns until theirs}, rolled = {[colour] = what their last shot showed},
-- recent = {[colour] = {["Blue.1"] = how much the last clicks changed the damage from Blue's first commander, life = the same for life, ["count.Rad"] = for a counter}},
-- blink = true on every other half second while someone has no life left, piles = {[colour] = {deck = how many cards, grave = ..., exile = ...}}
function SeatPanel.document(s, colour, ctx)
  local seat, mine = s.seats[colour], s.turn == colour
  local late = mine and Clocks.isLate(s)
  local d = Kit.new("seat", WIDTH, HEIGHT)

  drawCommandZone(d, seat)
  local piles = (ctx.piles or {})[colour] or {}
  for _, name in ipairs({"deck", "grave", "exile"}) do
    drawPile(d, name, BOXES[name], piles[name])
  end
  local y, h = MAT + 10, ROW_H -- one row: the gear and who, life in the middle, on the right the buttons
  local name, picture = ctx.names[colour] or colour, (ctx.pictures or {})[colour]
  local fx, fy = 50 * Layout.FACE.x + (WIDTH - FACE) / 2, (HEIGHT - FACE) / 2 - 50 * Layout.FACE.z
  Kit.box(d, "dot", fx, fy, FACE, FACE, HEX[colour], {radius = FACE / 2}).props.visible = not picture
  Kit.text(d, "letter", fx, fy, FACE, FACE, State.cut(name, 1), 54,
    {textAlign = "center", fontStyle = "bold", textOutlineWidth = 2, textOutlineColor = "#000000c0"}).props.visible = not picture
  Kit.text(d, "name", WHO, y + 12, WHO_W, 52, name, 38,
    {fontStyle = "bold", overflow = "hidden", textOverflow = "ellipsis"}).props.visible = not late
  local average = Clocks.average(seat)
  Kit.text(d, "average", WHO, y + 66, WHO_W, 38, "Turn " .. (Clocks.turnNumber(s, colour) or "–") .. " · avg " .. (average and Clocks.format(average) or "–"), 25,
    {color = "#d3c7b5"}).props.visible = not late
  Kit.box(d, "hurry", WHO, y + 3, 246, h - 6, ctx.flash and "#e8352c" or "#b3140f",
    {radius = 8, overflow = "hidden"}).props.visible = late
  Kit.text(d, "hurrytext", WHO + 2, y + 3, 242, h - 6, "HURRY UP", 43,
    {fontStyle = "bold", textAlign = "center", overflow = "hidden"}).props.visible = late
  Kit.text(d, "timer", LEFT, 2, LEFT_R - LEFT, 56, Clocks.format(mine and s.clocks.turn or seat.last), 43, -- above the command zone
    {fontStyle = "bold", textAlign = "center", color = late and "#ff8b7e" or mine and "#ffffff" or "#978a7a"})

  drawLife(d, s, colour, ctx, y, h)
  drawOpening(d, seat, y, h)
  Kit.button(d, "board", ROW_START, y, 86, h, "", 36, nil, "Board Settings")
  Kit.button(d, "draw", LEFT_END - 550, y, 130, h, "Draw", 40)
  Kit.button(d, "untap", LEFT_END - 410, y, 140, h, "Untap", 40)
  Kit.button(d, "endturn", LEFT_END - 260, y, 260, h, "", 40)
  local turn = d.nodes.endturn
  turn.props.label, turn.props.enabled = SeatPanel.turnLabel((ctx.places or {})[colour]), mine
  turn.style.background, turn.style.opacity = mine and "#8c1f17" or "#2f2620", 1
  d.nodes.board.props.label, d.nodes.board.props.icon, d.nodes.board.props.iconOnly = "Board Settings", "cog", true
  d.nodes.board.parts = {icon = {style = {width = 64, height = 64, fontSize = 64, color = "#ffffff"}}}
  drawSwitch(d, seat)
  if seat.low == "count" then drawCounters(d, seat, (ctx.recent or {})[colour] or {}) else drawDamage(d, s, colour, ctx) end
  drawTokens(d)
  drawDice(d, (ctx.rolled or {})[colour])
  return d
end

-- The player's picture, in place of the disc with their letter. It has a small panel of its own:
-- on the table, TTS only draws a picture that covers the middle of its panel.
function SeatPanel.face(colour, picture)
  local d = Kit.new("face", FACE, FACE)
  Kit.box(d, "ring", 0, 0, FACE, FACE, HEX[colour], {radius = FACE / 2})
  Kit.add(d, "picture", "tts.image", 7, 7, FACE - 14, FACE - 14, {image = picture, scale = "crop"}, {radius = FACE / 2 - 7})
  return d
end

-- The Import button, below exile. Like the face, its picture needs a panel of its own. Until the picture is
-- there the button under it shows, with its name; the clear one on top takes the clicks.
function SeatPanel.importer()
  local size, help = Layout.IMPORT.size, "Bring in a deck from Archidekt"
  local d = Kit.new("importer", size, size)
  Kit.button(d, "import.plain", 0, 0, size, size, "Import", 34, nil, help)
  Kit.add(d, "picture", "tts.image", 0, 0, size, size, {image = Board.BASE .. "card-importer.png", scale = "crop"}, {radius = 8})
  Kit.button(d, "import", 0, 0, size, size, "", 34, {background = "#00000000", borderWidth = 0}, help)
  return d
end

-- The mana symbols, below the tokens: the pentagon on the back of a Magic card, clockwise from white at the top, with
-- colorless in its middle. Each has how much there is above it. Left click adds one, right click takes one away, on
-- the symbol or its number. Like Import they have a panel of their own, with one picture of all six, drawn by
-- assets/make_mana.py. Until the picture is there, the built-in icons under it show. The clear buttons on top take the clicks.
local NUMBER_W, NUMBER_H = 52, 34
local RING = {"W", "U", "B", "R", "G"}
local PIPS = { -- name, built-in icon, the disc's colour (as in make_mana.py), the icon's colour
  W = {"white", "white-balance-sunny", "#ecd36f", "#2a2112"}, U = {"blue", "water", "#3f9bdc", "#0f3a5c"},
  B = {"black", "skull", "#947fa3", "#17120f"}, R = {"red", "fire", "#e2552f", "#5c1508"},
  G = {"green", "pine-tree", "#3f9f58", "#0d3b1f"}, C = {"colorless", "rhombus-outline", "#a8a09a", "#2b2624"},
}
function SeatPanel.mana(seat)
  local at, places = Layout.MANA, {C = {Layout.MANA.w / 2, Layout.MANA.middle}}
  for i, kind in ipairs(RING) do
    local a = math.rad(72 * (i - 1))
    places[kind] = {at.w / 2 + at.radius * math.sin(a), at.middle - at.radius * math.cos(a)}
  end
  local d, clear = Kit.new("mana", at.w, at.h), {background = "#00000000", borderWidth = 0, radius = at.pip / 2}
  for _, kind in ipairs(State.MANA) do
    local pip, size = PIPS[kind], at.pip - 4 -- a little smaller, so nothing shows around the picture
    local plain = Kit.icon(d, "plain." .. kind, places[kind][1] - size / 2, places[kind][2] - size / 2, size, size, pip[2], 44, pip[4], pip[1])
    plain.style.background, plain.style.radius = pip[3], size / 2
  end
  Kit.add(d, "picture", "tts.image", 0, 0, at.w, at.h, {image = Board.BASE .. "mana.png", scale = "crop"})
  for _, kind in ipairs(State.MANA) do
    local x, y, n, name = places[kind][1], places[kind][2] - at.pip / 2, seat.mana[kind], PIPS[kind][1]
    local help = name:sub(1, 1):upper() .. name:sub(2) .. " mana: left-click to add one, right-click to take one away"
    local symbol = Kit.button(d, "mana." .. kind, x - at.pip / 2, y, at.pip, at.pip, "", 20, clear, help)
    local number = Kit.button(d, "mana." .. kind .. ".n", x - NUMBER_W / 2, y - NUMBER_H, NUMBER_W, NUMBER_H, tostring(n), 28,
      {background = "#00000000", borderWidth = 0, color = n > 0 and "#ffffff" or "#978a7a", fontStyle = "bold"}, help)
    symbol.events = {["pointer-down"] = {callback = "act"}} -- it says which button was pressed
    number.events = {["pointer-down"] = {callback = "act"}}
  end
  return d
end

local faced = {} -- panel -> true once it has been set; a save may still show who sat there last
local function showFace(colour, picture)
  local o = Board.sideObject("face", colour)
  if not o then return end
  if picture then Kit.show(o.VisualUI, o.guid, SeatPanel.face(colour, picture), Kit.flat(FACE, FACE))
  elseif faced[o.guid] then Kit.hide(o.VisualUI, o.guid)
  else o.VisualUI.setDocument("") end
  faced[o.guid] = true
end

local snapped = {} -- seat object -> whether its snap points include a partner
local PLACEMENT = Kit.flat(WIDTH, HEIGHT)

function SeatPanel.update(s, colour, ctx)
  local o = Board.seatObject(colour)
  if not o then return end
  Kit.show(o.VisualUI, o.guid, SeatPanel.document(s, colour, ctx), PLACEMENT)
  local importer = Board.sideObject("importer", colour)
  if importer then Kit.show(importer.VisualUI, importer.guid, SeatPanel.importer(), Kit.flat(Layout.IMPORT.size, Layout.IMPORT.size)) end
  local mana = Board.sideObject("mana", colour)
  if mana then Kit.show(mana.VisualUI, mana.guid, SeatPanel.mana(s.seats[colour]), Kit.flat(Layout.MANA.w, Layout.MANA.h)) end
  showFace(colour, (ctx.pictures or {})[colour])
  Board.syncMat(colour, Mats.url(s.seats[colour].mat, colour))
  Board.setRing(colour, s.turn == colour and SeatPanel.ringColour(s, colour) or nil)
  local partner = s.seats[colour].partner
  if snapped[o.guid] ~= partner then o.setSnapPoints(SeatPanel.snapPoints(partner)); snapped[o.guid] = partner end
end

-- Two quick blinks, then solid. Stops if the turn has already moved on.
function SeatPanel.pulse(colour, ring, stillCurrent)
  for i = 0, 3 do
    Wait.time(function()
      if stillCurrent() then Board.setRing(colour, i % 2 == 0 and "#ffe9a8" or ring) end
    end, 0.02 + i * 0.3)
  end
end

return SeatPanel
