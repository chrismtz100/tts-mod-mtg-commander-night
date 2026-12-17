-- The side board on a player's right. From the middle of the table: room for the cannon, which dice
-- to shoot and what they showed, and the place for the bag of tokens.
local Kit = require("mtg.panels.kit")
local Board = require("mtg.board")
local Dice = require("mtg.dice")
local RightPanel = {}

local WIDTH, HEIGHT = 300, 1200
local ON, OFF = "#4f6f3a", "#4a3d33"

-- rolled: what the last shot showed, as text, or nil
function RightPanel.document(s, colour, rolled)
  local seat, d = s.seats[colour], Kit.new("right", WIDTH, HEIGHT)
  for i, kind in ipairs(Dice.KINDS) do
    local x, y = 10 + ((i - 1) % 3) * 95, 310 + math.floor((i - 1) / 3) * 74
    Kit.button(d, "die." .. kind, x, y, 90, 68, kind, 34, {background = seat.die == kind and ON or OFF},
      kind == "d2" and "A coin" or "Load the cannon with a " .. kind)
  end
  Kit.button(d, "dice.-1", 105, 458, 52, 68, "−", 38, nil, "Fewer dice")
  Kit.text(d, "dicen", 157, 458, 76, 68, "× " .. seat.dice, 34, {textAlign = "center", fontStyle = "bold"})
  Kit.button(d, "dice.1", 233, 458, 52, 68, "+", 38, nil, "More dice")
  Kit.button(d, "fire", 10, 540, 280, 96, "Fire!", 50, {background = "#8c1f17", fontStyle = "bold"},
    "Shoot into the middle. You can also drop a die of your own on the cannon.")
  rolled = rolled or ""
  Kit.box(d, "rolledbox", 10, 648, 280, 96, "#2f2620", {radius = 8})
  Kit.text(d, "rolled", 14, 648, 272, 96, rolled, #rolled <= 4 and 66 or #rolled <= 14 and 34 or 20, {textAlign = "center", fontStyle = "bold"})
  Kit.button(d, "cleardice", 10, 756, 280, 50, "Clear dice", 26, nil, "Take away the dice you shot")
  Kit.box(d, "tokenspot", 50, 900, 200, 200, "#00000048", {borderWidth = 3, borderColor = "#ffffff60", radius = 14})
  Kit.text(d, "tokenlabel", 10, 1106, 280, 44, "Tokens", 30, {textAlign = "center", color = "#d3c7b5"})
  return d
end

function RightPanel.update(s, colour, rolled)
  local o = Board.sideObject("right", colour)
  if o then Kit.show(o.VisualUI, o.guid, RightPanel.document(s, colour, rolled), Kit.flat(WIDTH, HEIGHT)) end
end

return RightPanel
