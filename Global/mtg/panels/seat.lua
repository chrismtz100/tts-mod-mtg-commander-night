-- The panel on each seat: playmat, ring, card spots and controls. 50 pixels are one inch.
local Kit = require("mtg.panels.kit")
local Clocks = require("mtg.clocks")
local Mats = require("mtg.mats")
local Board = require("mtg.board")
local SeatPanel = {}

SeatPanel.HEX = {Red = "#da1918", Blue = "#1f87ff", White = "#ffffff", Green = "#31b32b", Orange = "#f4641d",
  Purple = "#a020f0", Yellow = "#e7e52c", Pink = "#f570ce"}
SeatPanel.PLAIN, SeatPanel.LETHAL, SeatPanel.NO_RING = "#ffffff", "#ff6a5c", "#00000000"
local HEX, DIM, STRIP = SeatPanel.HEX, "#a9aca3", "#111617"

local RING, WIDTH, HEIGHT, MAT = 35, 1500, 1200, 800
local SPOT_W, SPOT_H = 135, 185

-- Where cards go, in pixels from the top left of the seat. The partner's card lies behind the
-- commander's, with its top edge showing.
local BOXES = {
  cmdr2 = {35, 88}, cmdr1 = {35, 133, "Commander"},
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
  Kit.box(d, "spot." .. name, b[1] + RING, b[2] + RING, SPOT_W, SPOT_H, "#00000048",
    {borderWidth = 3, borderColor = "#ffffff80", radius = 10})
  if label then Kit.text(d, "label." .. name, b[1] + RING - 30, b[2] + RING + SPOT_H + 2, SPOT_W + 60, 36, label, 28, OUTLINED) end
end

local TAX_H = 34
local function drawTax(d, seat, i, top)
  local x, y = BOXES.cmdr1[1] + RING, top + RING
  Kit.box(d, "taxbox." .. i, x, y, SPOT_W, TAX_H, "#111617d0", {radius = 6})
  Kit.button(d, "tax." .. i .. ".-1", x, y, 34, TAX_H, "−", 26, {radius = 6}, "Lower tax by 2")
  Kit.text(d, "taxn." .. i, x + 34, y, 67, TAX_H, "Tax " .. seat.tax[i], 20, {textAlign = "center"})
  Kit.button(d, "tax." .. i .. ".1", x + 101, y, 34, TAX_H, "+", 26, {radius = 6}, "Raise tax by 2")
end

-- From the top: tax for the commander, tax for the partner, the partner's card, the commander's card
-- on it, the commander's name, and the button that adds or removes a partner.
local function drawCommandZone(d, seat)
  local front, back = BOXES.cmdr1, BOXES.cmdr2
  drawTax(d, seat, 1, seat.partner and 8 or front[2] - TAX_H - 8)
  if seat.partner then
    drawTax(d, seat, 2, 8 + TAX_H + 4)
    drawSpot(d, "cmdr2")
    Kit.text(d, "label.cmdr2", back[1] + RING, back[2] + RING + 4, SPOT_W, 36, "Partner", 24, OUTLINED)
  end
  drawSpot(d, "cmdr1", seat.cmdr[1] ~= "" and seat.cmdr[1] or front[3])
  Kit.button(d, "partner", front[1] + RING, front[2] + RING + SPOT_H + 42, SPOT_W, 34, seat.partner and "− Partner" or "+ Partner", 22,
    {radius = 6, background = "#111617d0"}, seat.partner and "Remove the partner commander's spot and tax" or "Add a second commander")
end

local function drawDamage(d, s, colour)
  local seat, others, at = s.seats[colour], {}, 0
  for i, c in ipairs(s.order) do if c == colour then at = i end end
  for i = 1, #s.order - 1 do others[i] = s.order[(at + i - 1) % #s.order + 1] end
  local y = RING + 1072
  Kit.text(d, "dmglabel", RING + 20, y, 190, 112, "Commander\ndamage", 32, {color = DIM})
  d.nodes.dmglabel.style.top, d.nodes.dmglabel.style.height = y + 14, 90
  local w = math.min(330, (1480 - 215 + 10) / math.max(1, #others) - 10)
  for i, c in ipairs(others) do
    local x = RING + 215 + (i - 1) * (w + 10)
    Kit.box(d, "chip." .. c, x, y, w, 112, "#222a2b", {radius = 8})
    Kit.box(d, "chipc." .. c, x, y, 12, 112, HEX[c])
    local rows = s.seats[c].partner and 2 or 1
    local h = rows == 2 and 54 or 112
    for k = 1, rows do
      local top, id = y + (k - 1) * 58, c .. "." .. k
      local n = (seat.dmg[c] or {0, 0})[k]
      local from = "Damage from " .. c .. "'s " .. (k == 1 and "commander" or "second commander")
      Kit.button(d, "dmg." .. id .. ".-1", x + 16, top, 48, h, "−", 40, nil, from)
      Kit.text(d, "dmgn." .. id, x + 64, top, w - 116, h, tostring(n), rows == 2 and 38 or 52,
        {textAlign = "center", fontStyle = "bold", color = n >= 21 and SeatPanel.LETHAL or SeatPanel.PLAIN})
      Kit.button(d, "dmg." .. id .. ".1", x + w - 50, top, 48, h, "+", 40, nil, from)
    end
  end
end

-- ctx: names = {[colour] = the player sitting there}, flash = true on every other second
function SeatPanel.document(s, colour, ctx)
  local seat, mine = s.seats[colour], s.turn == colour
  local late = mine and Clocks.isLate(s)
  local d = Kit.new("seat", WIDTH + 2 * RING, HEIGHT + 2 * RING,
    {background = mine and SeatPanel.ringColour(s, colour) or SeatPanel.NO_RING, radius = 30, transition = 0.25})

  Kit.add(d, "mat", "tts.image", RING, RING, WIDTH, MAT, {image = Mats.url(seat.mat, colour), scale = "crop"}, {background = STRIP})
  drawCommandZone(d, seat)
  for _, name in ipairs({"deck", "grave", "exile"}) do drawSpot(d, name, BOXES[name][3]) end
  Kit.button(d, "import", BOXES.deck[1] + RING - SPOT_W - 12, BOXES.deck[2] + RING, SPOT_W, 34, "Import", 22,
    {radius = 6, background = "#111617d0"}, "Bring in a deck from Archidekt")

  Kit.box(d, "strip", RING, RING + MAT, WIDTH, HEIGHT - MAT, STRIP)
  local y = RING + MAT + 10
  Kit.box(d, "dot", RING + 20, y + 33, 44, 44, HEX[colour], {radius = 22})
  Kit.text(d, "name", RING + 80, y, 440, 110, ctx.names[colour] or colour, 56,
    {fontStyle = "bold", overflow = "hidden", textOverflow = "ellipsis"})
  Kit.text(d, "timer", RING + 540, y, 320, 110, Clocks.format(mine and s.clocks.turn or seat.last), 84,
    {fontStyle = "bold", color = late and "#ff8b7e" or mine and "#ffffff" or "#8d918a"})
  local average = Clocks.average(seat)
  Kit.text(d, "average", RING + 1080, y, 400, 110, "avg " .. (average and Clocks.format(average) or "–"), 50,
    {textAlign = "right", color = "#c9c7bb"}).props.visible = not late
  Kit.box(d, "hurry", RING + 850, y + 5, 630, 100, ctx.flash and "#e8352c" or "#b3140f",
    {radius = 8, overflow = "hidden"}).props.visible = late
  Kit.text(d, "hurrytext", RING + 862, y + 5, 606, 100, "HURRY UP  HURRY UP", 58,
    {fontStyle = "bold", overflow = "hidden"}).props.visible = late

  y = RING + 937
  Kit.button(d, "addlife.-1", RING + 20, y, 90, 118, "−", 70, nil, "Lose 1 life")
  local life = Kit.add(d, "life", "tts.input", RING + 118, y, 184, 118, {value = tostring(seat.life), keepValue = false},
    {fontSize = 80, fontStyle = "bold", textAlign = "center", background = "#222a2b", color = "#ffffff", radius = 8}, "change")
  life.parts = {input = {style = {fontSize = 80, textAlign = "center", padding = 0, background = "#222a2b", color = "#ffffff"}}}
  Kit.button(d, "addlife.1", RING + 310, y, 90, 118, "+", 70, nil, "Gain 1 life")
  local x = RING + 418
  for _, b in ipairs({{"draw", "Draw", 240}, {"untap", "Untap", 260}, {"board", "", 130, "Board Settings"}, {"endturn", "End turn", 396}}) do
    Kit.button(d, b[1], x, y, b[3], 118, b[2], 46, b[1] == "endturn" and {background = mine and "#8c1f17" or "#394244"} or nil, b[4])
    x = x + b[3] + 12
  end
  d.nodes.board.props.label, d.nodes.board.props.icon, d.nodes.board.props.iconOnly = "Board Settings", "cog", true
  d.nodes.board.parts = {icon = {style = {width = 76, height = 76, fontSize = 76, color = "#ffffff"}}}
  drawDamage(d, s, colour)
  return d
end

local snapped = {} -- seat object -> whether its snap points include a partner
local PLACEMENT = Kit.flat(WIDTH + 2 * RING, HEIGHT + 2 * RING)

function SeatPanel.update(s, colour, ctx)
  local o = Board.seatObject(colour)
  if not o then return end
  Kit.show(o.VisualUI, o.guid, SeatPanel.document(s, colour, ctx), PLACEMENT)
  local partner = s.seats[colour].partner
  if snapped[o.guid] ~= partner then o.setSnapPoints(SeatPanel.snapPoints(partner)); snapped[o.guid] = partner end
end

-- Two quick blinks, then solid. Stops if the turn has already moved on.
function SeatPanel.pulse(colour, ring, stillCurrent)
  for i = 0, 3 do
    Wait.time(function()
      local o = Board.seatObject(colour)
      if o and stillCurrent() then o.VisualUI.setStyle("root", "background", i % 2 == 0 and "#ffe9a8" or ring) end
    end, 0.02 + i * 0.3)
  end
end

return SeatPanel
