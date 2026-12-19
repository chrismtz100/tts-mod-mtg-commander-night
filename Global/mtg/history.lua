-- Everyone's life over the game, for the graph on the community board. No TTS calls.
-- s.history is a list of points: {life = {colour -> life}}, the first from before the first turn. The others also
-- have by (whose turn had just ended), round (which board turn it was in) and last (it was the last turn of that one).
local History = {}

History.MOST = 400 -- points kept: some fifty board turns with eight players
History.SHOWN = 40 -- points drawn at once, the latest

local function lives(s)
  local out = {}
  for colour, seat in pairs(s.seats) do out[colour] = seat.life end
  return out
end

-- Before the first turn. Also for a game from an older save, whose earlier turns weren't kept.
function History.begin(s)
  if #s.history == 0 then s.history[1] = {life = lives(s)} end
end

-- The turn of `by` has just ended. last: it was the last one of this board turn.
function History.record(s, by, last)
  History.begin(s)
  s.history[#s.history + 1] = {life = lives(s), by = by, round = s.round, last = last or nil}
  if #s.history > History.MOST then table.remove(s.history, 1) end
end

-- The last turn wasn't over after all.
function History.undo(s)
  if #s.history > 1 then table.remove(s.history) end
end

-- The points to draw. step: "turn" for all of them, "round" for only those that end a board turn. Each is
-- {life, change = {colour -> since the point before it}, by, round, last}.
function History.points(s, step)
  local all, before = {}, nil
  for i, point in ipairs(s.history) do
    if step ~= "round" or i == 1 or point.last then
      local change = {}
      for colour, life in pairs(point.life) do change[colour] = before and before[colour] and life - before[colour] or 0 end
      all[#all + 1] = {life = point.life, change = change, by = point.by, round = point.round, last = point.last}
      before = point.life
    end
  end
  local out = {}
  for i = math.max(1, #all - History.SHOWN + 1), #all do out[#out + 1] = all[i] end
  return out
end

return History
