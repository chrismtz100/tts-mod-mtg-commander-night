local State = require("mtg.state")
local Layout = require("mtg.layout")
local Board = require("mtg.board")
local Mover = require("mtg.mover")

local s = State.new()

Mover.init(function() return s end, function(new) s = new end)

function onLoad(saved)
  Tables.setTable("None")
  State.addSeat(s); State.addSeat(s)
  Wait.frames(function() Board.sync(s) end, 1) -- saved hand zones are not listed yet in onLoad
end

function onPanelAction(a)
end

function onObjectSearchStart(object, colour) Mover.setSearching(colour, true) end
function onObjectSearchEnd(object, colour) Mover.setSearching(colour, false) end
function onPlayerDisconnect(player) Mover.setSearching(player.color, false) end

-- A handle for checks from the console and tools. Nothing in the table uses it.
MTG = {State = State, Layout = Layout, Board = Board, Mover = Mover,
  state = function() return s end,
  set = function(next) s = next; Board.sync(s) end}
