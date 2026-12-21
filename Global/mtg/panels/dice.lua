-- Take a die from the community center.
local Kit = require("mtg.panels.kit")
local Board = require("mtg.board")
local Dice = require("mtg.dice")
local Layout = require("mtg.layout")
local DicePanel = {}

local PART = Layout.HUB.parts.dice
local WIDTH, HEIGHT = PART[3], PART[4]
local TOP = 44

function DicePanel.document()
  local d = Kit.new("dice", WIDTH, HEIGHT)
  Kit.icon(d, "icon", 0, 0, 30, 34, "dice-d20", 24, "#e7dccd")
  Kit.text(d, "label", 36, 0, WIDTH - 36, 34, "Dice", 24, {color = "#e7dccd"})
  for i, kind in ipairs(Dice.KINDS) do
    local what = kind == "d2" and "coin" or kind
    Kit.button(d, "take." .. kind, (i - 1) % 2 * 92, TOP + math.floor((i - 1) / 2) * 89, i == #Dice.KINDS and WIDTH or 84, 82, what, 25, nil,
      "Put a " .. what .. " on your mat")
  end
  return d
end

function DicePanel.update(s)
  local o = Board.diceObject()
  if o then Kit.show(o.VisualUI, o.guid, DicePanel.document(), Kit.flat(WIDTH, HEIGHT, Layout.compute(s).hub.scale)) end
end

return DicePanel
