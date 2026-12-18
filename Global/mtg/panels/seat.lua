-- The panel on each board: card spots and controls. 50 pixels are one inch. The playmat and the
-- highlight under it are solid objects, made in board.lua. Below the mat, from the left: life and turns,
-- commander damage and counters in three rows. Down the side column right of the mat: deck, grave,
-- exile, the place for the token bag and the cannon. What the cannon last showed is in the mat's corner.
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
local HEX, DIM = SeatPanel.HEX, "#b9ab98"

local WIDTH, HEIGHT, MAT = 50 * Layout.W, 50 * Layout.D, 50 * Layout.MAT_D
local MAT_W = 50 * Layout.MAT_W -- the mat and the rows below it are this wide; the side column is right of them
local FACE = Layout.FACE.size
local SPOT_W, SPOT_H = 180, 248 -- a card with a little room around it
SeatPanel.SPOT_W, SeatPanel.SPOT_H = SPOT_W, SPOT_H

-- Where cards go, in pixels from the top left of the seat. The partner's card lies behind the
-- commander's, with its top edge showing. Deck, grave and exile are down the side column, each with
-- its name below it.
local SIDE_COLUMN, STEP, LABEL_H = MAT_W + (50 * Layout.SIDE - SPOT_W) / 2, SPOT_H + 34, 32
local BOXES = {
  cmdr2 = {12, 10}, cmdr1 = {12, 55},
  deck = {SIDE_COLUMN, 10, "Deck"}, grave = {SIDE_COLUMN, 10 + STEP, "Grave"}, exile = {SIDE_COLUMN, 10 + 2 * STEP, "Exile"},
}
local IMPORT = {MAT_W - 12 - SPOT_W, 12, SPOT_W, 34} -- the Import button, in the mat's top right corner
SeatPanel.SPOTS = {} -- the same centres in seat inches
for name, b in pairs(BOXES) do
  SeatPanel.SPOTS[name] = {lx = (b[1] + SPOT_W / 2 - WIDTH / 2) / 50, lz = (HEIGHT / 2 - b[2] - SPOT_H / 2) / 50}
end
SeatPanel.MAT_BOTTOM = (HEIGHT / 2 - MAT) / 50
SeatPanel.IMPORT = {lx = (IMPORT[1] + IMPORT[3] / 2 - WIDTH / 2) / 50, lz = (HEIGHT / 2 - IMPORT[2] - IMPORT[4] / 2) / 50,
  hx = IMPORT[3] / 100, hz = IMPORT[4] / 100} -- in seat inches: its middle and half its size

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

local function drawSpot(d, name, label)
  local b = BOXES[name]
  Kit.box(d, "spot." .. name, b[1], b[2], SPOT_W, SPOT_H, "#00000048",
    {borderWidth = 3, borderColor = "#ffffff80", radius = 10})
  if label then Kit.text(d, "label." .. name, b[1] - 30, b[2] + SPOT_H + 2, SPOT_W + 60, LABEL_H, label, 28, OUTLINED) end
end

local TAX_H = 34
local function drawTax(d, seat, i, y)
  local x = BOXES.cmdr1[1]
  Kit.box(d, "taxbox." .. i, x, y, SPOT_W, TAX_H, "#1a1512d0", {radius = 6})
  Kit.button(d, "tax." .. i .. ".-1", x, y, 34, TAX_H, "−", 26, {radius = 6}, "Lower tax by 2")
  Kit.text(d, "taxn." .. i, x + 34, y, SPOT_W - 68, TAX_H, "Tax " .. seat.tax[i], 20, {textAlign = "center"})
  Kit.button(d, "tax." .. i .. ".1", x + SPOT_W - 34, y, 34, TAX_H, "+", 26, {radius = 6}, "Raise tax by 2")
end

-- In the corner: the partner's card, the commander's card on it, then the tax and the button that
-- adds or removes a partner. Without a partner, the tax takes the strip where the partner's card shows.
local function drawCommandZone(d, seat)
  local front, back = BOXES.cmdr1, BOXES.cmdr2
  local y = front[2] + SPOT_H + 8
  if seat.partner then
    drawTax(d, seat, 1, y); drawTax(d, seat, 2, y + TAX_H + 4)
    y = y + 2 * (TAX_H + 4)
    drawSpot(d, "cmdr2")
    Kit.text(d, "label.cmdr2", back[1], back[2] + 4, SPOT_W, 36, "Partner", 24, OUTLINED)
  else
    drawTax(d, seat, 1, back[2] + 3)
  end
  drawSpot(d, "cmdr1")
  Kit.text(d, "label.cmdr1", front[1], front[2], SPOT_W, SPOT_H, "Commander", 23, OUTLINED) -- under the card
  Kit.button(d, "partner", front[1], y, SPOT_W, TAX_H, seat.partner and "− Partner" or "+ Partner", 22,
    {radius = 6, background = "#1a1512d0"}, seat.partner and "Remove the partner commander's spot and tax" or "Add a second commander")
end

local CHIP = {textAlign = "center", fontStyle = "bold"}
local LEFT_END = MAT_W - 12 -- the rows below the mat end here
local function drawDamage(d, s, colour, ctx)
  local seat, others, at = s.seats[colour], {}, 0
  for i, c in ipairs(s.order) do if c == colour then at = i end end
  for i = 1, #s.order - 1 do others[i] = s.order[(at + i - 1) % #s.order + 1] end
  local y = MAT + 102
  Kit.text(d, "dmglabel", 20, y, 160, 92, "Commander\ndamage", 26, {color = DIM})
  d.nodes.dmglabel.style.top, d.nodes.dmglabel.style.height = y + 11, 74
  local w = math.min(300, (LEFT_END - 180 + 10) / math.max(1, #others) - 10)
  for i, c in ipairs(others) do
    local x = 180 + (i - 1) * (w + 10)
    Kit.box(d, "chip." .. c, x, y, w, 92, "#2f2620", {radius = 8})
    Kit.box(d, "chipc." .. c, x, y, 10, 92, HEX[c])
    Kit.text(d, "dmgname." .. c, x + 14, y + 1, w - 18, 28, ctx.names[c] or c, 22,
      {textAlign = "center", color = "#d3c7b5", overflow = "hidden", textOverflow = "ellipsis"})
    local rows = s.seats[c].partner and 2 or 1
    local h = rows == 2 and 30 or 60
    for k = 1, rows do
      local top, id = y + 29 + (k - 1) * 31, c .. "." .. k
      local n = (seat.dmg[c] or {0, 0})[k]
      local from = "Damage from " .. (ctx.names[c] or c) .. "'s " .. (k == 1 and "commander" or "second commander")
      Kit.button(d, "dmg." .. id .. ".-1", x + 14, top, 48, h, "−", 30, nil, from)
      Kit.text(d, "dmgn." .. id, x + 64, top, w - 116, h, tostring(n), rows == 2 and 26 or 42, CHIP)
      d.nodes["dmgn." .. id].style.color = n >= 21 and SeatPanel.LETHAL or SeatPanel.PLAIN
      Kit.button(d, "dmg." .. id .. ".1", x + w - 50, top, 48, h, "+", 30, nil, from)
    end
  end
end

-- The third row: the seat's own counters. Poison is always the first and turns red at DEADLY.
local COUNTER_W = 176
local function drawCounters(d, seat)
  local y = MAT + 202
  Kit.text(d, "countlabel", 20, y, 160, 90, "Counters", 26, {color = DIM})
  for i, c in ipairs(seat.counters) do
    local x, deadly = 180 + (i - 1) * (COUNTER_W + 8), i == 1 and c.n >= SeatPanel.DEADLY
    Kit.box(d, "row." .. i, x, y, COUNTER_W, 90, deadly and "#5c1a15" or "#2f2620", {radius = 8})
    Kit.text(d, "cname." .. i, x + 6, y + 2, i > 1 and COUNTER_W - 34 or COUNTER_W - 12, 28, c.name, 19,
      {textAlign = "center", overflow = "hidden", textOverflow = "ellipsis", color = "#d3c7b5"})
    if i > 1 then Kit.button(d, "uncount." .. i, x + COUNTER_W - 28, y + 3, 26, 26, "×", 22, {radius = 6, background = "#00000000"}, "Remove this counter") end
    Kit.button(d, "count." .. i .. ".-1", x + 4, y + 32, 40, 54, "−", 32, nil, "One less " .. c.name)
    Kit.text(d, "cn." .. i, x + 44, y + 32, COUNTER_W - 88, 54, tostring(c.n), #tostring(c.n) > 2 and 26 or 38,
      {textAlign = "center", fontStyle = "bold", color = deadly and SeatPanel.LETHAL or "#ffffff"})
    Kit.button(d, "count." .. i .. ".1", x + COUNTER_W - 44, y + 32, 40, 54, "+", 32, nil, "One more " .. c.name)
  end
  Kit.button(d, "counters", 180 + #seat.counters * (COUNTER_W + 8), y, 112, 90, "+ Add", 26, nil,
    "Counters for you or for a card, or with your own name").props.visible = #seat.counters < State.MOST_COUNTERS
end

-- At the foot of the side column: the place for the token bag and a click area over the cannon, which
-- opens the cannon's window. In the mat's bottom right corner: what the last shot was, and what it showed.
local function corner(spot) return 50 * spot.x + WIDTH / 2, HEIGHT / 2 - 50 * spot.z end
local CORNER = 50 * 2 * Layout.CORNER
local function drawDice(d, rolled, what)
  local cx, cy = corner(Layout.CANNON)
  Kit.button(d, "cannon", cx - CORNER / 2, cy - CORNER / 2, CORNER, CORNER, "", 20, {background = "#00000000"},
    "Dice cannon: choose dice and fire")
  local tx, ty = corner(Layout.TOKENS)
  local tw, th = 100 * Layout.TOKENS.hx, 100 * Layout.TOKENS.hz
  Kit.box(d, "tokenspot", tx - tw / 2, ty - th / 2, tw, th, "#00000048", {borderWidth = 3, borderColor = "#ffffff80", radius = 10})
  Kit.text(d, "tokenlabel", tx - tw / 2 - 30, ty + th / 2 + 2, tw + 60, LABEL_H, "Tokens", 28, OUTLINED)
  local rx, ry = corner(Layout.LAST_ROLL)
  local w, h = 50 * Layout.LAST_ROLL.w, 50 * Layout.LAST_ROLL.d
  rx, ry = rx - w / 2, ry - h / 2
  rolled = rolled or ""
  Kit.box(d, "rolledbox", rx, ry, w, h, "#1a1512d0", {radius = 10})
  Kit.text(d, "rolledlabel", rx + 8, ry + 4, w - 16, 28, what and "Last roll: " .. what or "Last roll", 20, {textAlign = "center", color = DIM})
  Kit.text(d, "rolled", rx + 8, ry + 32, w - 16, h - 38, rolled, #rolled <= 4 and 56 or #rolled <= 14 and 34 or 22,
    {textAlign = "center", fontStyle = "bold", overflow = "hidden", textOverflow = "ellipsis"})
end

-- What stands on the End turn button. place: how many turns until this seat's, or nil before the first.
function SeatPanel.turnLabel(place)
  if not place then return "Not started" end
  if place == 0 then return "End turn" end
  if place == 1 then return "You're next" end
  return place .. (place == 2 and "nd" or place == 3 and "rd" or "th") .. " in line"
end

-- ctx: names and pictures = {[colour] = the player sitting there}, flash = true on every other
-- second, places = {[colour] = how many turns until theirs}, rolled = {[colour] = what their last shot showed},
-- rolledWhat = {[colour] = what it was, such as "6 d10"}
function SeatPanel.document(s, colour, ctx)
  local seat, mine = s.seats[colour], s.turn == colour
  local late = mine and Clocks.isLate(s)
  local d = Kit.new("seat", WIDTH, HEIGHT)

  drawCommandZone(d, seat)
  for _, name in ipairs({"deck", "grave", "exile"}) do drawSpot(d, name, BOXES[name][3]) end
  Kit.button(d, "import", IMPORT[1], IMPORT[2], IMPORT[3], IMPORT[4], "Import", 22,
    {radius = 6, background = "#1a1512d0"}, "Bring in a deck from Archidekt")

  local y, h = MAT + 8, 86 -- one row: who, their time, life and the buttons
  local name, picture = ctx.names[colour] or colour, (ctx.pictures or {})[colour]
  local fx, fy = 50 * Layout.FACE.x + (WIDTH - FACE) / 2, (HEIGHT - FACE) / 2 - 50 * Layout.FACE.z
  Kit.box(d, "dot", fx, fy, FACE, FACE, HEX[colour], {radius = FACE / 2}).props.visible = not picture
  Kit.text(d, "letter", fx, fy, FACE, FACE, State.cut(name, 1), 44,
    {textAlign = "center", fontStyle = "bold", textOutlineWidth = 2, textOutlineColor = "#000000c0"}).props.visible = not picture
  Kit.text(d, "name", 108, y, 260, 50, name, 36,
    {fontStyle = "bold", overflow = "hidden", textOverflow = "ellipsis"}).props.visible = not late
  local average = Clocks.average(seat)
  Kit.text(d, "average", 108, y + 48, 260, 36, "avg " .. (average and Clocks.format(average) or "–"), 25,
    {color = "#d3c7b5"}).props.visible = not late
  Kit.box(d, "hurry", 108, y + 3, 260, h - 6, ctx.flash and "#e8352c" or "#b3140f",
    {radius = 8, overflow = "hidden"}).props.visible = late
  Kit.text(d, "hurrytext", 112, y + 3, 252, h - 6, "HURRY UP", 44,
    {fontStyle = "bold", textAlign = "center", overflow = "hidden"}).props.visible = late
  Kit.text(d, "timer", 378, y, 160, h, Clocks.format(mine and s.clocks.turn or seat.last), 50,
    {fontStyle = "bold", textAlign = "center", color = late and "#ff8b7e" or mine and "#ffffff" or "#978a7a"})

  Kit.button(d, "addlife.-1", 550, y, 64, h, "−", 50, nil, "Lose 1 life")
  local life = Kit.add(d, "life", "tts.input", 620, y, 132, h, {value = tostring(seat.life), keepValue = false},
    {fontSize = 60, fontStyle = "bold", textAlign = "center", background = "#2f2620", color = "#ffffff", radius = 8}, "change")
  life.parts = {input = {style = {fontSize = 60, textAlign = "center", padding = 0, background = "#2f2620", color = "#ffffff"}}}
  Kit.button(d, "addlife.1", 758, y, 64, h, "+", 50, nil, "Gain 1 life")
  local x = 842
  for _, b in ipairs({{"draw", "Draw", 160}, {"untap", "Untap", 160}, {"board", "", 86, "Board Settings"}, {"endturn", "", 300}}) do
    Kit.button(d, b[1], x, y, b[3], h, b[2], 36, nil, b[4])
    x = x + b[3] + 10
  end
  local turn = d.nodes.endturn
  turn.props.label, turn.props.enabled = SeatPanel.turnLabel((ctx.places or {})[colour]), mine
  turn.style.background, turn.style.opacity = mine and "#8c1f17" or "#2f2620", 1
  d.nodes.board.props.label, d.nodes.board.props.icon, d.nodes.board.props.iconOnly = "Board Settings", "cog", true
  d.nodes.board.parts = {icon = {style = {width = 56, height = 56, fontSize = 56, color = "#ffffff"}}}
  drawDamage(d, s, colour, ctx)
  drawCounters(d, seat)
  drawDice(d, (ctx.rolled or {})[colour], (ctx.rolledWhat or {})[colour])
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
