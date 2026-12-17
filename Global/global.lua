local State = require("mtg.state")
local Layout = require("mtg.layout")
local Clocks = require("mtg.clocks")
local Board = require("mtg.board")
local Mover = require("mtg.mover")
local Tools = require("mtg.tools")
local Kit = require("mtg.panels.kit")
local SeatPanel = require("mtg.panels.seat")

local s = State.new()
local flash = false -- flips each second while someone is late

Mover.init(function() return s end, function(new) s = new end)

local function occupied()
  local out = {}
  for _, colour in ipairs(getSeatedPlayers()) do if s.seats[colour] then out[colour] = true end end
  return out
end

local function context()
  local names = {}
  for colour in pairs(occupied()) do names[colour] = Player[colour].steam_name end
  return {names = names, flash = flash}
end

local function refreshSeat(colour) SeatPanel.update(s, colour, context()) end

local function refresh()
  local ctx = context()
  for colour in pairs(s.seats) do SeatPanel.update(s, colour, ctx) end
end

local function tell(colour, message)
  for _, p in ipairs(Player.getPlayers()) do -- they may have left since they clicked
    if p.color == colour then p.print(message, {r = 1, g = 0.9, b = 0.6}) end
  end
end

-- TTS's own turn control follows ours: only people at seats, in our order.
local function syncTurns()
  local here, order = occupied(), {}
  for _, colour in ipairs(s.order) do if here[colour] then order[#order + 1] = colour end end
  if not s.turn or #order == 0 then Turns.enable = false return end
  Turns.type, Turns.order = 2, order
  Turns.enable = true
  if here[s.turn] and Turns.turn_color ~= s.turn then Turns.turn_color = s.turn end
end

-- The only way a turn changes.
function setTurn(colour)
  if not s.seats[colour] then return end
  if not s.turn then Clocks.setRunning(s, true) end
  Clocks.startTurn(s, colour, true)
  syncTurns()
  refresh()
  SeatPanel.pulse(colour, function() return s.turn == colour end)
end

function onPlayerTurn(player, previous)
  local colour = player and player.color
  if colour and colour ~= s.turn and s.seats[colour] then setTurn(colour) end
end

local function endTurn(a, colour)
  if s.turn ~= colour then return tell(a.actor, "It isn't " .. colour .. "'s turn.") end
  local nextUp = State.nextTurn(s, occupied())
  if nextUp then setTurn(nextUp) end
end

local seatActions = {
  addlife = function(a, c, by) State.setLife(s, c, s.seats[c].life + tonumber(by)) end,
  life = function(a, c)
    State.setLife(s, c, a.value)
    Kit.resend(a.object.guid, "life", "value")
  end,
  tax = function(a, c, i, steps) State.addTax(s, c, tonumber(i), tonumber(steps)) end,
  dmg = function(a, c, source, i, by) State.addDamage(s, c, source, tonumber(i), tonumber(by)) end,
  partner = function(a, c) State.setPartner(s, c, not s.seats[c].partner) end,
  draw = function(a, c) if not Tools.draw(s, c) then tell(a.actor, "Your deck spot is empty.") end end,
  untap = function(a, c) Tools.untap(s, c) end,
  endturn = endTurn,
}

function onPanelAction(a)
  local parts = {}
  for part in a.id:gmatch("[^%.]+") do parts[#parts + 1] = part end
  local name = table.remove(parts, 1)
  local colour = a.object.memo
  if a.object.hasTag("mtg-seat") and seatActions[name] and s.seats[colour] then
    if State.canEdit(a.actor, a.host, colour) then
      seatActions[name](a, colour, parts[1], parts[2], parts[3])
    else
      if name == "life" then Kit.resend(a.object.guid, "life", "value") end
      tell(a.actor, "Only " .. colour .. " or the host can change that.")
    end
    refresh()
  end
end

function onObjectDrop(colour, object)
  if object.type ~= "Card" then return end
  Wait.condition(function()
    if object.isDestroyed() then return end
    local seat, i, name = Tools.commanderAt(s, object)
    if seat then s.seats[seat].cmdr[i] = name; refreshSeat(seat) end
  end, function() return object.isDestroyed() or object.resting end, 5)
end

function onPlayerChangeColor(colour)
  Wait.frames(function() syncTurns(); refresh() end, 2)
end

function onObjectSearchStart(object, colour) Mover.setSearching(colour, true) end
function onObjectSearchEnd(object, colour) Mover.setSearching(colour, false) end
function onPlayerDisconnect(player)
  Mover.setSearching(player.color, false)
  Wait.frames(function() syncTurns(); refresh() end, 2)
end

function onLoad(saved)
  Tables.setTable("None")
  State.addSeat(s); State.addSeat(s)
  Wait.frames(function() Board.sync(s); refresh() end, 1) -- saved hand zones are not listed yet in onLoad
end

-- A handle for checks from the console and tools. Nothing in the table uses it.
MTG = {State = State, Layout = Layout, Board = Board, Mover = Mover, SeatPanel = SeatPanel, Clocks = Clocks, Tools = Tools,
  context = context, refresh = refresh,
  state = function() return s end,
  set = function(next) s = next; Board.sync(s); refresh() end}
