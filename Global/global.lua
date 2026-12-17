local State = require("mtg.state")
local Board = require("mtg.board")

local s = State.new()

function onLoad(saved)
  Tables.setTable("None")
  State.addSeat(s); State.addSeat(s)
  Board.sync(s)
end

function onPanelAction(a)
end

-- Used by in-game checks.
function devState() return State.save(s) end
function devSet(next) s = State.load(next); Board.sync(s) end
