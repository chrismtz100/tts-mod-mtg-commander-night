local State = require("mtg.state")
local Layout = require("mtg.layout")
local Board = require("mtg.board")

local s = State.new()

function onLoad(saved)
  Tables.setTable("None")
  State.addSeat(s); State.addSeat(s)
  Wait.frames(function() Board.sync(s) end, 1) -- saved hand zones are not listed yet in onLoad
end

function onPanelAction(a)
end

-- A handle for checks from the console and tools. Nothing in the table uses it.
MTG = {State = State, Layout = Layout, Board = Board,
  state = function() return s end,
  set = function(next) s = next; Board.sync(s) end}
