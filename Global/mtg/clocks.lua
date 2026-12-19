-- The game clock, turn timers, averages and the hurry-up reminder. No TTS calls.
local History = require("mtg/history") -- a slash: see findings
local Clocks = {}

function Clocks.isLate(s)
  return s.alarm.on and s.turn ~= nil and s.clocks.turn >= s.alarm.min * 60
end

-- Returns true only on the tick the reminder first fires.
function Clocks.advance(s, seconds)
  if not s.clocks.running then return false end
  s.clocks.game = s.clocks.game + seconds
  if s.turn then s.clocks.turn = s.clocks.turn + seconds end
  if Clocks.isLate(s) and not s.alarm.fired then
    s.alarm.fired = true
    return true
  end
  return false
end

-- Does play reach or pass whoever went first, on its way round to this seat?
local function comesAround(s, colour)
  local at = 0
  for i, c in ipairs(s.order) do if c == s.turn then at = i end end
  for i = 1, #s.order do
    local c = s.order[(at + i - 1) % #s.order + 1]
    if c == s.starter then return true end
    if c == colour then return false end
  end
  return false
end

local function nobodyFinished(s)
  for _, seat in pairs(s.seats) do if seat.turns > 0 then return false end end
  return true
end

-- record: the turn was played and passed on, so it counts for the player and perhaps for the board.
-- Without it the host is only putting the turn right. Handing it back to whoever just passed it
-- undoes that pass, so nothing is counted twice, and their timer goes on from where it was.
function Clocks.startTurn(s, colour, record)
  local seat, passed, resumed = s.turn and s.seats[s.turn], s.passed, 0
  s.passed = nil
  if record and seat then
    s.starter = s.starter or s.turn -- none in a game from an older save
    seat.last = s.clocks.turn
    seat.total = seat.total + s.clocks.turn
    seat.turns = seat.turns + 1
    s.passed = {from = s.turn, round = s.round}
    local around = comesAround(s, colour)
    History.record(s, s.turn, around)
    if around then s.round = s.round + 1 end
  else
    local back = passed and passed.from == colour and s.seats[colour]
    if back then
      back.turns, back.total = back.turns - 1, back.total - back.last
      s.round, resumed = passed.round, back.last
      History.undo(s)
    end
    if not s.starter or nobodyFinished(s) then s.starter = colour end
  end
  History.begin(s)
  s.turn, s.clocks.turn = colour, resumed
  s.alarm.fired = Clocks.isLate(s)
end

-- The turn this player is on, or their last one while they wait. nil before their first.
function Clocks.turnNumber(s, colour)
  local n = s.seats[colour].turns + (s.turn == colour and 1 or 0)
  return n > 0 and n or nil
end

function Clocks.setRunning(s, on) s.clocks.running = on and true or false end

function Clocks.setAlarm(s, on, min)
  s.alarm.on = on and true or false
  local n = tonumber(min)
  if n and n == n then s.alarm.min = math.floor(math.max(1, math.min(60, n))) end
  s.alarm.fired = s.alarm.fired and Clocks.isLate(s)
end

function Clocks.average(seat)
  if seat.turns > 0 then return seat.total / seat.turns end
end

function Clocks.format(seconds)
  local t = math.floor(seconds)
  local h, m, sec = math.floor(t / 3600), math.floor(t % 3600 / 60), t % 60
  if h > 0 then return string.format("%d:%02d:%02d", h, m, sec) end
  return string.format("%d:%02d", m, sec)
end

return Clocks
