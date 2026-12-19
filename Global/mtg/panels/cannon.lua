-- The cannon's window, opened by clicking a cannon. Only the people who opened it see it, each with
-- the die and the number of dice of the seat whose cannon they clicked. It sits in the bottom right
-- corner of the screen, so the mat stays in view while the dice land.
local Kit = require("mtg.panels.kit")
local Board = require("mtg.board")
local Dice = require("mtg.dice")
local CannonPanel = {}

local BORDER = 5
local WIDTH, HEIGHT = 520 + 2 * BORDER, 300 + 2 * BORDER -- positions count from inside the border
local ON, OFF = "#4f6f3a", "#4a3d33"
local SIZE = 0.75 -- drawn smaller than designed, so it leaves more of the table in view

-- aiming = {[colour of the person aiming] = {seat = colour}}
function CannonPanel.document(aiming)
  local open = {}
  for _, c in ipairs(Kit.VIEWERS) do if aiming[c] then open[#open + 1] = c end end
  local d = Kit.new("cannonwin", WIDTH, HEIGHT, {background = "#241d18", radius = 16, borderWidth = BORDER, borderColor = "#6a4a34"})
  Kit.only(d.nodes.root, open)
  Kit.text(d, "aimtitle", 24, 14, 370, 44, "Dice cannon", 28, {fontStyle = "bold", overflow = "hidden", textOverflow = "ellipsis"})
  Kit.button(d, "aimclose", 406, 16, 90, 40, "Close", 20)
  for i, kind in ipairs(Dice.KINDS) do
    Kit.button(d, "aimdie." .. kind, 24 + (i - 1) * 68, 70, 62, 54, kind, 22, {background = OFF},
      kind == "d2" and "A coin" or kind == "d10" and "Load the cannon with a d10. Its 0 counts as 10" or "Load the cannon with a " .. kind)
  end
  Kit.text(d, "aimhow", 24, 136, 140, 54, "How many", 22, {color = "#d3c7b5"})
  Kit.button(d, "aimdice.-1", 164, 136, 54, 54, "−", 32, nil, "Fewer dice")
  Kit.text(d, "aimn", 218, 136, 72, 54, "× 1", 28, {textAlign = "center", fontStyle = "bold"})
  Kit.button(d, "aimdice.1", 290, 136, 54, 54, "+", 32, nil, "More dice")
  Kit.button(d, "aimfire", 24, 204, 300, 76, "Fire!", 42, {background = "#8c1f17", fontStyle = "bold"},
    "Shoot onto the middle of the mat. You can also drop a die of your own on the cannon.")
  Kit.button(d, "aimclear", 336, 204, 160, 76, "Clear dice", 22, nil, "Take away the dice on this board that came out of a cannon")
  return Kit.scale(d, SIZE)
end

-- seats: the state's seats, for each seat's die and number of dice.
function CannonPanel.update(aiming, seats)
  local o = Board.panelObject("cannonwin")
  if not o then return end
  if not next(aiming) then return Kit.hide(o.VisualUI, o.guid) end
  Kit.show(o.VisualUI, o.guid, CannonPanel.document(aiming),
    {space = "screen-fit", anchor = "bottom-right", width = WIDTH * SIZE, height = HEIGHT * SIZE})
  for colour, window in pairs(aiming) do
    local seat = seats[window.seat]
    if seat then
      local to = {player_color = colour}
      o.VisualUI.setProperty("aimtitle", "text", "Dice cannon · " .. window.seat, to)
      o.VisualUI.setProperty("aimn", "text", "× " .. seat.dice, to)
      for _, kind in ipairs(Dice.KINDS) do o.VisualUI.setStyle("aimdie." .. kind, "background", seat.die == kind and ON or OFF, to) end
    end
  end
end

return CannonPanel
