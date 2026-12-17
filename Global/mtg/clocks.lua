-- The game clock, turn timers, averages and the hurry-up reminder. No TTS calls.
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

function Clocks.startTurn(s, colour, record)
  local seat = s.turn and s.seats[s.turn]
  if record and seat then
    seat.last = s.clocks.turn
    seat.total = seat.total + s.clocks.turn
    seat.turns = seat.turns + 1
  end
  s.turn, s.clocks.turn, s.alarm.fired = colour, 0, false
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
