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

-- Where cards go, in pixels from the top left of the seat.
local BOXES = {
  cmdr1 = {35, 25, "Cmdr 1"}, cmdr2 = {35, 345, "Cmdr 2"},
  deck = {1330, 25, "Deck"}, grave = {1330, 275, "Grave"}, exile = {1330, 525, "Exile"},
}
SeatPanel.SPOTS = {} -- the same centres in seat inches
for name, b in pairs(BOXES) do
  SeatPanel.SPOTS[name] = {lx = (b[1] + SPOT_W / 2 - WIDTH / 2) / 50, lz = (HEIGHT / 2 - b[2] - SPOT_H / 2) / 50}
end
SeatPanel.MAT_BOTTOM = (HEIGHT / 2 - MAT) / 50

function SeatPanel.spotAt(lx, lz)
  for name, spot in pairs(SeatPanel.SPOTS) do
    if math.abs(lx - spot.lx) <= SPOT_W / 100 and math.abs(lz - spot.lz) <= SPOT_H / 100 then return name end
  end
end

local function drawSpot(d, name, label)
  local b = BOXES[name]
  Kit.box(d, "spot." .. name, b[1] + RING, b[2] + RING, SPOT_W, SPOT_H, "#00000048",
    {borderWidth = 3, borderColor = "#ffffff80", radius = 10})
  local text = Kit.text(d, "label." .. name, b[1] + RING - 30, b[2] + RING + SPOT_H + 2, SPOT_W + 60, 36, label, 28,
    {textAlign = "center", textOutlineWidth = 2, textOutlineColor = "#000000c0", textOverflow = "ellipsis"})
  text.style.overflow = "hidden"
end

local function drawCommander(d, seat, i)
  local name = "cmdr" .. i
  local b = BOXES[name]
  drawSpot(d, name, seat.cmdr[i] ~= "" and seat.cmdr[i] or b[3])
  local x, y = b[1] + RING - 18, b[2] + RING + SPOT_H + 40
  Kit.box(d, "taxbox." .. i, x, y, 171, 50, "#111617d0", {radius = 8})
  Kit.button(d, "tax." .. i .. ".-1", x, y, 46, 50, "−", 36, nil, "Lower tax by 2")
  Kit.text(d, "taxn." .. i, x + 46, y, 79, 50, "Tax " .. seat.tax[i], 26, {textAlign = "center"})
  Kit.button(d, "tax." .. i .. ".1", x + 125, y, 46, 50, "+", 36, nil, "Raise tax by 2")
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
    {background = mine and HEX[colour] or SeatPanel.NO_RING, radius = 30, transition = 0.25})

  Kit.add(d, "mat", "tts.image", RING, RING, WIDTH, MAT, {image = Mats.url(seat.mat, colour), scale = "crop"}, {background = STRIP})
  drawCommander(d, seat, 1)
  if seat.partner then drawCommander(d, seat, 2) end
  for _, name in ipairs({"deck", "grave", "exile"}) do drawSpot(d, name, BOXES[name][3]) end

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
  for _, b in ipairs({{"draw", "Draw", 152}, {"untap", "Untap", 168}, {"playmat", "Playmat", 200},
    {"partner", seat.partner and "Remove partner" or "Add partner", 272}, {"endturn", "End turn", 222}}) do
    Kit.button(d, b[1], x, y, b[3], 118, b[2], b[1] == "partner" and 36 or 46,
      b[1] == "endturn" and {background = mine and "#8c1f17" or "#394244"} or nil)
    x = x + b[3] + 12
  end
  drawDamage(d, s, colour)
  return d
end

local PLACEMENT = Kit.flat(WIDTH + 2 * RING, HEIGHT + 2 * RING)

function SeatPanel.update(s, colour, ctx)
  local o = Board.seatObject(colour)
  if o then Kit.show(o.VisualUI, o.guid, SeatPanel.document(s, colour, ctx), PLACEMENT) end
end

-- Two quick blinks, then solid. Stops if the turn has already moved on.
function SeatPanel.pulse(colour, stillCurrent)
  for i = 0, 3 do
    Wait.time(function()
      local o = Board.seatObject(colour)
      if o and stillCurrent() then o.VisualUI.setStyle("root", "background", i % 2 == 0 and "#ffe9a8" or HEX[colour]) end
    end, 0.02 + i * 0.3)
  end
end

return SeatPanel
