-- The panel on each board: card spots and controls. 50 pixels are one inch. The playmat and the
-- highlight under it are solid objects, made in board.lua. Below the mat, in two rows: life and turns, then
-- commander damage. Down the column left of the mat: the command zone, counters, mana, the place for the
-- token pile and Import. Down the column right of it: deck, grave, exile, the cannon and what it rolled.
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
SeatPanel.DEADLY = 10 -- poison counters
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
local COUNTERS_Y, MANA_Y, IMPORT_Y = 289, 734, 1160

-- Where cards go. The command zone is in the middle of the left column, in line with the token pile's place.
-- The partner's card lies behind the commander's, with its top edge showing. Deck, grave
-- and exile are down the right column, each with its name in the middle, under the cards.
local SIDE_COLUMN = MAT_R + (50 * Layout.SIDE - PILE.w) / 2
local function pile(i, label) return {SIDE_COLUMN, PILE.top + (i - 1) * PILE.step, label} end
local ZONE = (MAT_L - SPOT_W) / 2
local BOXES = {
  cmdr2 = {ZONE, 10}, cmdr1 = {ZONE, 55, "Commander"},
  deck = pile(1, "Deck"), grave = pile(2, "Grave"), exile = pile(3, "Exile"),
}
SeatPanel.SPOTS = {} -- the same centres in seat inches
for name, b in pairs(BOXES) do
  SeatPanel.SPOTS[name] = {lx = (b[1] + SPOT_W / 2 - WIDTH / 2) / 50, lz = (HEIGHT / 2 - b[2] - SPOT_H / 2) / 50}
end
SeatPanel.MAT_BOTTOM = (HEIGHT / 2 - MAT) / 50

-- The spot at this place. Where the two commander spots overlap, the nearer one.
function SeatPanel.spotAt(lx, lz, partner)
  local found, best
  for name, spot in pairs(SeatPanel.SPOTS) do
    local dx, dz = lx - spot.lx, lz - spot.lz
    if math.abs(dx) <= SPOT_W / 100 and math.abs(dz) <= SPOT_H / 100 and (name ~= "cmdr2" or partner) then
      local d = dx * dx + dz * dz
      if not best or d < best then found, best = name, d end
    end
  end
  return found
end

-- For the seat's object, so they move with it. Cards turn to face the seat's player.
function SeatPanel.snapPoints(partner)
  local points = {}
  for _, name in ipairs({"deck", "grave", "exile", "cmdr1", "cmdr2"}) do
    if name ~= "cmdr2" or partner then
      local spot = SeatPanel.SPOTS[name]
      points[#points + 1] = {position = {spot.lx, 0.6, spot.lz}, rotation = {0, 180, 0}, rotation_snap = true}
    end
  end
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

-- At the top of the left column. Of the partner's spot, only what shows above the commander's is drawn, with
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

local CHIP = {textAlign = "center", fontStyle = "bold"}
local ROW_H = 120
local ROW_START, LEFT_END = MAT_L + 20, MAT_R - 12 -- the rows below the mat start and end here
local function drawDamage(d, s, colour, ctx)
  local seat, others, at = s.seats[colour], {}, 0
  for i, c in ipairs(s.order) do if c == colour then at = i end end
  for i = 1, #s.order - 1 do others[i] = s.order[(at + i - 1) % #s.order + 1] end
  local y = MAT + 10 + ROW_H + 10
  local w = math.min(300, (LEFT_END - ROW_START + 10) / math.max(1, #others) - 10)
  for i, c in ipairs(others) do
    local x = ROW_START + (i - 1) * (w + 10)
    Kit.box(d, "chip." .. c, x, y, w, ROW_H, "#2f2620", {radius = 8})
    Kit.box(d, "chipc." .. c, x, y, 10, ROW_H, HEX[c])
    Kit.text(d, "dmgname." .. c, x + 14, y + 1, w - 18, 34, ctx.names[c] or c, 26,
      {textAlign = "center", color = "#d3c7b5", overflow = "hidden", textOverflow = "ellipsis"})
    local rows = s.seats[c].partner and 2 or 1
    local h = rows == 2 and 39 or 80
    for k = 1, rows do
      local top, id = y + 36 + (k - 1) * 41, c .. "." .. k
      local n = (seat.dmg[c] or {0, 0})[k]
      local from = "Damage from " .. (ctx.names[c] or c) .. "'s " .. (k == 1 and "commander" or "second commander")
      Kit.button(d, "dmg." .. id .. ".-1", x + 14, top, 48, h, "−", 34, nil, from)
      Kit.text(d, "dmgn." .. id, x + 64, top, w - 116, h, tostring(n), rows == 2 and 30 or 50, CHIP)
      d.nodes["dmgn." .. id].style.color = n >= 21 and SeatPanel.LETHAL or SeatPanel.PLAIN
      Kit.button(d, "dmg." .. id .. ".1", x + w - 50, top, 48, h, "+", 34, nil, from)
    end
  end
end

-- In the left column, below the counters: one symbol for each kind of mana, with how much there is under it.
-- Left click adds one, right click takes one away, on the symbol or its number.
local PIP, PIP_STEP, PIP_DOWN = 82, 86, 92
local PIPS = {
  W = {"white", "white-balance-sunny", "#f8f3cf", "#2a2112"}, U = {"blue", "water", "#a9dcf5", "#0f3a5c"},
  B = {"black", "skull", "#bdb3ae", "#17120f"}, R = {"red", "fire", "#f5a384", "#5c1508"},
  G = {"green", "pine-tree", "#9ad0ac", "#0d3b1f"}, C = {"colorless", "rhombus-outline", "#cbc5c1", "#2b2624"},
}
local function drawMana(d, seat)
  for i, kind in ipairs(State.MANA) do
    local x, y = LEFT + (i - 1) % 3 * PIP_STEP, MANA_Y + math.floor((i - 1) / 3) * PIP_DOWN
    local n, pip = seat.mana[kind], PIPS[kind]
    local help = pip[1]:sub(1, 1):upper() .. pip[1]:sub(2) .. " mana: left-click to add one, right-click to take one away"
    local symbol = Kit.button(d, "mana." .. kind, x + (PIP - 54) / 2, y, 54, 54, pip[1], 20, {radius = 27, background = pip[3]}, help)
    symbol.props.icon, symbol.props.iconOnly = pip[2], true
    symbol.parts = {icon = {style = {width = 40, height = 40, fontSize = 40, color = pip[4]}}}
    local number = Kit.button(d, "mana." .. kind .. ".n", x, y + 54, PIP, 38, tostring(n), 32,
      {background = "#00000000", color = n > 0 and "#ffffff" or "#978a7a", fontStyle = "bold"}, help)
    symbol.events = {["pointer-down"] = {callback = "act"}} -- it says which button was pressed
    number.events = {["pointer-down"] = {callback = "act"}}
  end
end

-- In the left column: the seat's own counters, two across, then the button for more. Poison is always the
-- first and turns red at DEADLY.
local COUNTER_W, COUNTER_H = 125, 103
local function drawCounters(d, seat)
  local function place(i) return LEFT + (i - 1) % 2 * (COUNTER_W + 4), COUNTERS_Y + math.floor((i - 1) / 2) * (COUNTER_H + 6) end
  local w = COUNTER_W
  for i, c in ipairs(seat.counters) do
    local x, y = place(i)
    local n, deadly = tostring(c.n), i == 1 and c.n >= SeatPanel.DEADLY
    Kit.box(d, "row." .. i, x, y, w, COUNTER_H, deadly and "#5c1a15" or "#2f2620", {radius = 8})
    Kit.text(d, "cname." .. i, x + 6, y + 3, i > 1 and w - 34 or w - 12, 30, c.name, #c.name > 9 and 16 or 19,
      {textAlign = "center", overflow = "hidden", textOverflow = "ellipsis", color = "#d3c7b5"})
    if i > 1 then Kit.button(d, "uncount." .. i, x + w - 28, y + 4, 26, 26, "×", 22, {radius = 6, background = "#00000000"}, "Remove this counter") end
    Kit.button(d, "count." .. i .. ".-1", x + 3, y + 36, 35, 63, "−", 32, nil, "One less " .. c.name)
    Kit.text(d, "cn." .. i, x + 39, y + 36, w - 78, 63, n, math.min(36, math.floor((w - 78) / (0.6 * #n))),
      {textAlign = "center", fontStyle = "bold", color = deadly and SeatPanel.LETHAL or "#ffffff"})
    Kit.button(d, "count." .. i .. ".1", x + w - 38, y + 36, 35, 63, "+", 32, nil, "One more " .. c.name)
  end
  local full = #seat.counters >= State.MOST_COUNTERS
  local x, y = place(full and State.MOST_COUNTERS or #seat.counters + 1)
  Kit.button(d, "counters", x, y, w, COUNTER_H, "+ Add", 26, nil,
    "Counters for you or for a card, or with your own name").props.visible = not full
end

-- At the foot of the left column: the place for the token pile, and Import.
local function drawTokens(d)
  local top = HEIGHT / 2 - 50 * Layout.TOKENS.z - SPOT_H / 2
  drawSpot(d, "tokenspot", "tokenlabel", {WIDTH / 2 + 50 * Layout.TOKENS.x - SPOT_W / 2, top, "Tokens"})
  Kit.button(d, "import", LEFT, IMPORT_Y, LEFT_R - LEFT, 34, "Import", 22, nil, "Bring in a deck from Archidekt")
end

-- Near the foot of the right column: a click area over the cannon, which opens the cannon's window. Below it,
-- what the last shot showed: the total, and under it the dice, if there were several.
local function corner(spot) return 50 * spot.x + WIDTH / 2, HEIGHT / 2 - 50 * spot.z end
local CORNER = 50 * 2 * Layout.CORNER
local function drawDice(d, rolled)
  local cx, cy = corner(Layout.CANNON)
  Kit.button(d, "cannon", cx - CORNER / 2, cy - CORNER / 2, CORNER, CORNER, "", 20, {background = "#00000000"},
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

-- ctx: names and pictures = {[colour] = the player sitting there}, flash = true on every other
-- second, places = {[colour] = how many turns until theirs}, rolled = {[colour] = what their last shot showed}
function SeatPanel.document(s, colour, ctx)
  local seat, mine = s.seats[colour], s.turn == colour
  local late = mine and Clocks.isLate(s)
  local d = Kit.new("seat", WIDTH, HEIGHT)

  drawCommandZone(d, seat)
  for _, name in ipairs({"deck", "grave", "exile"}) do drawSpot(d, "spot." .. name, "label." .. name, BOXES[name]) end
  local y, h = MAT + 10, ROW_H -- one row: who and the gear, in the middle time and life, on the right the buttons
  local name, picture = ctx.names[colour] or colour, (ctx.pictures or {})[colour]
  local fx, fy = 50 * Layout.FACE.x + (WIDTH - FACE) / 2, (HEIGHT - FACE) / 2 - 50 * Layout.FACE.z
  Kit.box(d, "dot", fx, fy, FACE, FACE, HEX[colour], {radius = FACE / 2}).props.visible = not picture
  Kit.text(d, "letter", fx, fy, FACE, FACE, State.cut(name, 1), 54,
    {textAlign = "center", fontStyle = "bold", textOutlineWidth = 2, textOutlineColor = "#000000c0"}).props.visible = not picture
  Kit.text(d, "name", MAT_L + 122, y + 12, 248, 52, name, 38,
    {fontStyle = "bold", overflow = "hidden", textOverflow = "ellipsis"}).props.visible = not late
  local average = Clocks.average(seat)
  Kit.text(d, "average", MAT_L + 122, y + 66, 248, 38, "Turn " .. (Clocks.turnNumber(s, colour) or "–") .. " · avg " .. (average and Clocks.format(average) or "–"), 25,
    {color = "#d3c7b5"}).props.visible = not late
  Kit.box(d, "hurry", MAT_L + 122, y + 3, 246, h - 6, ctx.flash and "#e8352c" or "#b3140f",
    {radius = 8, overflow = "hidden"}).props.visible = late
  Kit.text(d, "hurrytext", MAT_L + 124, y + 3, 242, h - 6, "HURRY UP", 43,
    {fontStyle = "bold", textAlign = "center", overflow = "hidden"}).props.visible = late
  Kit.text(d, "timer", MAT_L + 578, y, 160, h, Clocks.format(mine and s.clocks.turn or seat.last), 52,
    {fontStyle = "bold", textAlign = "center", color = late and "#ff8b7e" or mine and "#ffffff" or "#978a7a"})

  Kit.button(d, "addlife.-1", MAT_L + 750, y, 64, h, "−", 56, nil, "Lose 1 life")
  local life = Kit.add(d, "life", "tts.input", MAT_L + 820, y, 132, h, {value = tostring(seat.life), keepValue = false},
    {fontSize = 66, fontStyle = "bold", textAlign = "center", background = "#2f2620", color = "#ffffff", radius = 8}, "change")
  life.parts = {input = {style = {fontSize = 66, textAlign = "center", padding = 0, background = "#2f2620", color = "#ffffff"}}}
  Kit.button(d, "addlife.1", MAT_L + 958, y, 64, h, "+", 56, nil, "Gain 1 life")
  Kit.button(d, "board", MAT_L + 378, y, 86, h, "", 36, nil, "Board Settings")
  Kit.button(d, "draw", LEFT_END - 550, y, 130, h, "Draw", 40)
  Kit.button(d, "untap", LEFT_END - 410, y, 140, h, "Untap", 40)
  Kit.button(d, "endturn", LEFT_END - 260, y, 260, h, "", 40)
  local turn = d.nodes.endturn
  turn.props.label, turn.props.enabled = SeatPanel.turnLabel((ctx.places or {})[colour]), mine
  turn.style.background, turn.style.opacity = mine and "#8c1f17" or "#2f2620", 1
  d.nodes.board.props.label, d.nodes.board.props.icon, d.nodes.board.props.iconOnly = "Board Settings", "cog", true
  d.nodes.board.parts = {icon = {style = {width = 64, height = 64, fontSize = 64, color = "#ffffff"}}}
  drawDamage(d, s, colour, ctx)
  drawCounters(d, seat)
  drawMana(d, seat)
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
