-- The buttons in front of the dice chest: one click, one die.
local Kit = require("mtg.panels.kit")
local Board = require("mtg.board")
local Dice = require("mtg.dice")
local ChestPanel = {}

local WIDTH, HEIGHT = 290, 112

function ChestPanel.document()
  local d = Kit.new("dice", WIDTH, HEIGHT, {background = "#1a1512", radius = 10})
  for i, kind in ipairs(Dice.KINDS) do
    local row = i > 4 and 1 or 0
    Kit.button(d, "take." .. kind, row * 35 + 6 + ((i - 1) % 4) * 70, 6 + row * 51, 66, 48, kind, 26, nil, "Take a " .. (kind == "d2" and "coin" or kind))
  end
  return d
end

function ChestPanel.update()
  local o = Board.diceObject()
  if o then Kit.show(o.VisualUI, o.guid, ChestPanel.document(), Kit.flat(WIDTH, HEIGHT)) end
end

return ChestPanel
