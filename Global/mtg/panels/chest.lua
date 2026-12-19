-- The dice on the community board: a place for the chest, and a button for each kind.
local Kit = require("mtg.panels.kit")
local Board = require("mtg.board")
local Dice = require("mtg.dice")
local Layout = require("mtg.layout")
local ChestPanel = {}

local PART = Layout.HUB.parts.dice
local WIDTH, HEIGHT = PART[3], PART[4]
local TOP = 154 -- the chest stands above the buttons

function ChestPanel.document()
  local d = Kit.new("dice", WIDTH, HEIGHT)
  Kit.text(d, "label", 0, 0, WIDTH, 34, "Dice", 24, {color = "#e7dccd"})
  for i, kind in ipairs(Dice.KINDS) do
    local what = kind == "d2" and "coin" or kind
    Kit.button(d, "take." .. kind, (i - 1) % 2 * 92, TOP + math.floor((i - 1) / 2) * 61, i == #Dice.KINDS and WIDTH or 84, 54, what, 25, nil,
      "Put a " .. what .. " on your mat")
  end
  return d
end

function ChestPanel.update(s)
  local o = Board.diceObject()
  if o then Kit.show(o.VisualUI, o.guid, ChestPanel.document(), Kit.flat(WIDTH, HEIGHT, Layout.compute(s).hub.scale)) end
end

return ChestPanel
