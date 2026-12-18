-- Round only: each player's life in the middle of the table, facing its owner.
local Kit = require("mtg.panels.kit")
local Board = require("mtg.board")
local Layout = require("mtg.layout")
local SeatPanel = require("mtg.panels.seat")
local State = require("mtg.state")
local HEX = SeatPanel.HEX
local LifePanel = {}

local WIDTH, HEIGHT = 480, 312

function LifePanel.document(s, colour, ctx)
  local low = SeatPanel.HEALTH[State.danger(s, colour)]
  local d = Kit.new("life", WIDTH, HEIGHT, {background = low and low.back .. "e6" or "#1a1512e6", radius = 60, borderWidth = 16, borderColor = HEX[colour]})
  Kit.text(d, "name", 40, 28, WIDTH - 80, 60, ctx.names[colour] or colour, 40,
    {textAlign = "center", color = "#d3c7b5", overflow = "hidden", textOverflow = "ellipsis"})
  local life = tostring(s.seats[colour].life)
  local number = Kit.text(d, "life", 30, 84, WIDTH - 60, 200, life, #life > 4 and 110 or 170,
    {textAlign = "center", fontStyle = "bold", color = low and low.text or HEX[colour]}) -- the border keeps their colour
  SeatPanel.skull(d, "skull", 30, 84, WIDTH - 60, 200, 180, number, State.isDead(s, colour), ctx.blink)
  return d
end

function LifePanel.update(s, ctx)
  local layout = Layout.compute(s)
  for colour in pairs(layout.life or {}) do
    local o = Board.lifeObject(colour)
    if o then Kit.show(o.VisualUI, o.guid, LifePanel.document(s, colour, ctx), Kit.flat(WIDTH, HEIGHT, layout.lifeSize / 4)) end
  end
end

return LifePanel
