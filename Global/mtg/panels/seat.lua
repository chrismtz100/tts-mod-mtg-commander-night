-- The panel on each board: card spots and controls. 50 pixels are one inch. The playmat and the
-- highlight under it are solid objects, made in board.lua.
local Kit = require("mtg.panels.kit")
local Clocks = require("mtg.clocks")
local Mats = require("mtg.mats")
local Board = require("mtg.board")
local State = require("mtg.state")
local SeatPanel = {}

SeatPanel.HEX = {Red = "#da1918", Blue = "#1f87ff", White = "#ffffff", Green = "#31b32b", Orange = "#f4641d",
  Purple = "#a020f0", Yellow = "#e7e52c", Pink = "#f570ce"}
SeatPanel.PLAIN, SeatPanel.LETHAL = "#ffffff", "#ff6a5c"
local HEX, DIM = SeatPanel.HEX, "#b9ab98"

local WIDTH, HEIGHT, MAT = 1500, 1200, 800
local FACE = 94
local SPOT_W, SPOT_H = 135, 185

-- Where cards go, in pixels from the top left of the seat. The partner's card lies behind the
-- commander's, with its top edge showing.
local BOXES = {
  cmdr2 = {12, 10}, cmdr1 = {12, 55},
  deck = {1330, 25, "Deck"}, grave = {1330, 275, "Grave"}, exile = {1330, 525, "Exile"},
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

local function drawSpot(d, name, label)
  local b = BOXES[name]
  Kit.box(d, "spot." .. name, b[1], b[2], SPOT_W, SPOT_H, "#00000048",
    {borderWidth = 3, borderColor = "#ffffff80", radius = 10})
  if label then Kit.text(d, "label." .. name, b[1] - 30, b[2] + SPOT_H + 2, SPOT_W + 60, 36, label, 28, OUTLINED) end
end

local TAX_H = 34
local function drawTax(d, seat, i, y)
  local x = BOXES.cmdr1[1]
  Kit.box(d, "taxbox." .. i, x, y, SPOT_W, TAX_H, "#1a1512d0", {radius = 6})
  Kit.button(d, "tax." .. i .. ".-1", x, y, 34, TAX_H, "−", 26, {radius = 6}, "Lower tax by 2")
  Kit.text(d, "taxn." .. i, x + 34, y, 67, TAX_H, "Tax " .. seat.tax[i], 20, {textAlign = "center"})
  Kit.button(d, "tax." .. i .. ".1", x + 101, y, 34, TAX_H, "+", 26, {radius = 6}, "Raise tax by 2")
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
local function drawDamage(d, s, colour, ctx)
  local seat, others, at = s.seats[colour], {}, 0
  for i, c in ipairs(s.order) do if c == colour then at = i end end
  for i = 1, #s.order - 1 do others[i] = s.order[(at + i - 1) % #s.order + 1] end
  local y = 1072
  Kit.text(d, "dmglabel", 20, y, 190, 112, "Commander\ndamage", 32, {color = DIM})
  d.nodes.dmglabel.style.top, d.nodes.dmglabel.style.height = y + 14, 90
  local w = math.min(330, (1480 - 215 + 10) / math.max(1, #others) - 10)
  for i, c in ipairs(others) do
    local x = 215 + (i - 1) * (w + 10)
    Kit.box(d, "chip." .. c, x, y, w, 112, "#2f2620", {radius = 8})
    Kit.box(d, "chipc." .. c, x, y, 12, 112, HEX[c])
    Kit.text(d, "dmgname." .. c, x + 16, y + 1, w - 20, 34, ctx.names[c] or c, 27,
      {textAlign = "center", color = "#d3c7b5", overflow = "hidden", textOverflow = "ellipsis"})
    local rows = s.seats[c].partner and 2 or 1
    local h = rows == 2 and 37 or 76
    for k = 1, rows do
      local top, id = y + 36 + (k - 1) * 38, c .. "." .. k
      local n = (seat.dmg[c] or {0, 0})[k]
      local from = "Damage from " .. (ctx.names[c] or c) .. "'s " .. (k == 1 and "commander" or "second commander")
      Kit.button(d, "dmg." .. id .. ".-1", x + 16, top, 48, h, "−", 36, nil, from)
      Kit.text(d, "dmgn." .. id, x + 64, top, w - 116, h, tostring(n), rows == 2 and 32 or 50, CHIP)
      d.nodes["dmgn." .. id].style.color = n >= 21 and SeatPanel.LETHAL or SeatPanel.PLAIN
      Kit.button(d, "dmg." .. id .. ".1", x + w - 50, top, 48, h, "+", 36, nil, from)
    end
  end
end

-- What stands on the End turn button. place: how many turns until this seat's, or nil before the first.
function SeatPanel.turnLabel(place)
  if not place then return "Not started" end
  if place == 0 then return "End turn" end
  if place == 1 then return "You're next" end
  return place .. (place == 2 and "nd" or place == 3 and "rd" or "th") .. " in line"
end

-- ctx: names and pictures = {[colour] = the player sitting there}, flash = true on every other
-- second, places = {[colour] = how many turns until theirs}
function SeatPanel.document(s, colour, ctx)
  local seat, mine = s.seats[colour], s.turn == colour
  local late = mine and Clocks.isLate(s)
  local d = Kit.new("seat", WIDTH, HEIGHT)

  drawCommandZone(d, seat)
  for _, name in ipairs({"deck", "grave", "exile"}) do drawSpot(d, name, BOXES[name][3]) end
  Kit.button(d, "import", BOXES.deck[1] - SPOT_W - 12, BOXES.deck[2], SPOT_W, 34, "Import", 22,
    {radius = 6, background = "#1a1512d0"}, "Bring in a deck from Archidekt")

  local y = MAT + 10
  local name, picture = ctx.names[colour] or colour, (ctx.pictures or {})[colour]
  Kit.box(d, "dot", 20, y + 8, FACE, FACE, HEX[colour], {radius = FACE / 2}).props.visible = not picture
  Kit.text(d, "letter", 20, y + 8, 94, 94, State.cut(name, 1), 54,
    {textAlign = "center", fontStyle = "bold", textOutlineWidth = 2, textOutlineColor = "#000000c0"}).props.visible = not picture
  Kit.text(d, "name", 132, y, 396, 110, name, 52,
    {fontStyle = "bold", overflow = "hidden", textOverflow = "ellipsis"})
  Kit.text(d, "timer", 540, y, 320, 110, Clocks.format(mine and s.clocks.turn or seat.last), 84,
    {fontStyle = "bold", color = late and "#ff8b7e" or mine and "#ffffff" or "#978a7a"})
  local average = Clocks.average(seat)
  Kit.text(d, "average", 1080, y, 400, 110, "avg " .. (average and Clocks.format(average) or "–"), 50,
    {textAlign = "right", color = "#d3c7b5"}).props.visible = not late
  Kit.box(d, "hurry", 850, y + 5, 630, 100, ctx.flash and "#e8352c" or "#b3140f",
    {radius = 8, overflow = "hidden"}).props.visible = late
  Kit.text(d, "hurrytext", 862, y + 5, 606, 100, "HURRY UP  HURRY UP", 58,
    {fontStyle = "bold", overflow = "hidden"}).props.visible = late

  y = 937
  Kit.button(d, "addlife.-1", 20, y, 90, 118, "−", 70, nil, "Lose 1 life")
  local life = Kit.add(d, "life", "tts.input", 118, y, 184, 118, {value = tostring(seat.life), keepValue = false},
    {fontSize = 80, fontStyle = "bold", textAlign = "center", background = "#2f2620", color = "#ffffff", radius = 8}, "change")
  life.parts = {input = {style = {fontSize = 80, textAlign = "center", padding = 0, background = "#2f2620", color = "#ffffff"}}}
  Kit.button(d, "addlife.1", 310, y, 90, 118, "+", 70, nil, "Gain 1 life")
  local x = 418
  for _, b in ipairs({{"draw", "Draw", 240}, {"untap", "Untap", 260}, {"board", "", 130, "Board Settings"}, {"endturn", "", 396}}) do
    Kit.button(d, b[1], x, y, b[3], 118, b[2], 46, nil, b[4])
    x = x + b[3] + 12
  end
  local turn = d.nodes.endturn
  turn.props.label, turn.props.enabled = SeatPanel.turnLabel((ctx.places or {})[colour]), mine
  turn.style.background, turn.style.opacity = mine and "#8c1f17" or "#2f2620", 1
  d.nodes.board.props.label, d.nodes.board.props.icon, d.nodes.board.props.iconOnly = "Board Settings", "cog", true
  d.nodes.board.parts = {icon = {style = {width = 76, height = 76, fontSize = 76, color = "#ffffff"}}}
  drawDamage(d, s, colour, ctx)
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
