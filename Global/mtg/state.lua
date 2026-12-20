-- Seats, turn order, life and commander rules. Pure data, no TTS calls.
local Layout = require("mtg.layout")
local State = {}

State.COLORS = {"Red", "Blue", "White", "Green", "Orange", "Purple", "Yellow", "Pink"}
State.usesRound = Layout.usesRound

local LIFE_LIMIT = 99999
State.POISON, State.MOST_COUNTERS = "Poison", 7
State.MANA = {"W", "U", "B", "R", "G", "C"} -- white, blue, black, red, green, colorless

local function copy(v)
  if type(v) ~= "table" then return v end
  local out = {}
  for k, x in pairs(v) do out[k] = copy(x) end
  return out
end

local function newSeat(life)
  return {life = life, partner = false, cmdr = {"", ""}, tax = {0, 0}, dmg = {}, mat = "", ring = "", back = "",
    counters = {{name = State.POISON, n = 0}}, mana = {W = 0, U = 0, B = 0, R = 0, G = 0, C = 0}, die = "d20", dice = 1,
    low = "dmg", -- what the row below their life shows: commander damage, or "count" for their counters
    overlay = true, -- whether the cards on this board show their controls: see cardplay.lua
    opening = "new", mulligans = 0, -- their first hand: "new", then "open" until they keep it, then "kept": see library.lua
    last = 0, total = 0, turns = 0}
end

local function fill(target, defaults)
  for k, v in pairs(defaults) do
    if target[k] == nil then target[k] = copy(v)
    elseif type(v) == "table" and type(target[k]) == "table" then fill(target[k], v) end
  end
  return target
end

local function indexOf(list, value)
  for i, v in ipairs(list) do if v == value then return i end end
end

function State.new()
  return {
    board = 17, -- which size of board it is for: see upgrade.lua. 1 was not written in those saves
    shape = "rect", startLife = 40, turn = nil,
    seats = {}, order = {}, slots = {},
    round = 1, -- the board turn. Also starter: who went first, and passed: the last turn passed (see clocks.lua)
    clocks = {game = 0, turn = 0, running = false},
    alarm = {on = false, min = 10, fired = false},
    history = {}, -- everyone's life at the start and after each turn: see history.lua
    window = {show = "life", step = "turn"}, -- what the community board's window shows
    who = {}, -- colour -> Steam ID of whose seat it is, also while they are away
    saw = {}, -- "s" and a Steam ID -> true: Game Masters of this game. The letter keeps JSON from making it a number
    piles = {}, -- the cards in each pile on the community board, once Scryfall has said: see piles.lua
  }
end

local function freeColour(s)
  for _, c in ipairs(State.COLORS) do if not s.seats[c] then return c end end
end

local function freeSlot(s)
  local used = {}
  for _, slot in pairs(s.slots) do used[slot] = true end
  for slot = 0, 7 do if not used[slot] then return slot end end
end

-- Rect keeps every seat where it is, so its slots lead. Round's order leads.
local function syncOrder(s)
  if s.shape == "rect" then s.order = Layout.rectOrder(s.slots)
  else s.slots = Layout.rectSlots(s.order) end
end

function State.addSeat(s, colour)
  colour = colour or freeColour(s)
  if not colour or s.seats[colour] or not indexOf(State.COLORS, colour) then return nil end
  s.seats[colour] = newSeat(s.startLife)
  s.slots[colour] = freeSlot(s)
  s.order[#s.order + 1] = colour
  syncOrder(s)
  return colour
end

function State.removeSeat(s, colour)
  local at = indexOf(s.order, colour)
  if not at then return end
  if s.turn == colour then
    s.turn = s.order[at % #s.order + 1]
    if s.turn == colour then s.turn = nil end
    s.clocks.turn, s.alarm.fired = 0, false
  end
  if s.starter == colour then -- the next in line marks where a round begins
    s.starter = s.order[at % #s.order + 1]
    if s.starter == colour then s.starter = nil end
  end
  table.remove(s.order, at)
  s.seats[colour], s.slots[colour], s.who[colour] = nil, nil, nil
  for _, seat in pairs(s.seats) do seat.dmg[colour] = nil end
  for _, point in ipairs(s.history) do point.life[colour] = nil end
  syncOrder(s)
end

-- Two seats trade places. Each keeps its colour and all that belongs to it.
function State.swap(s, a, b)
  local i, j = indexOf(s.order, a), indexOf(s.order, b)
  if not i or not j or i == j then return false end
  s.order[i], s.order[j] = b, a
  s.slots[a], s.slots[b] = s.slots[b], s.slots[a]
  syncOrder(s)
  return true
end

-- A seat a newcomer may have: nobody has it and nobody has played from it.
function State.unusedSeat(s, taken, hasCards)
  for _, c in ipairs(s.order) do
    if not taken[c] and s.turn ~= c and s.seats[c].turns == 0 and not hasCards(c) then return c end
  end
end

function State.setShape(s, shape)
  if shape ~= "rect" and shape ~= "round" then return end
  s.shape = shape
  if shape == "rect" then s.slots = Layout.rectSlots(s.order) end
  syncOrder(s)
end

function State.nextTurn(s, occupied)
  local at = s.turn and indexOf(s.order, s.turn) or 0
  for i = 1, #s.order do
    local c = s.order[(at + i - 1) % #s.order + 1]
    if occupied[c] then return c end
  end
end

-- How many turns until this seat's: 0 if it is now, nil if nobody has one. Empty seats don't count.
function State.place(s, colour, occupied)
  local at = s.turn and indexOf(s.order, s.turn)
  if not at or not s.seats[colour] then return nil end
  local place = 0
  for i = 0, #s.order - 1 do
    local c = s.order[(at + i - 1) % #s.order + 1]
    if c == colour then return place end
    if i == 0 or occupied[c] then place = place + 1 end
  end
end

-- Counters. The first is always poison. Some can't go past a number, and whoever gets one of those has the first at once.
local MOST = {["the ring"] = 4, speed = 4, ["city's blessing"] = 1}

function State.mostOf(name) return MOST[name:lower()] or LIFE_LIMIT end

function State.addCounter(s, colour, name)
  local seat = s.seats[colour]
  name = State.cut(tostring(name or ""):gsub("%s+", " "):gsub("^ ", ""), 24):gsub(" $", "")
  if not seat or name == "" or #seat.counters >= State.MOST_COUNTERS then return false end
  for _, c in ipairs(seat.counters) do if c.name:lower() == name:lower() then return false end end
  seat.counters[#seat.counters + 1] = {name = name, n = MOST[name:lower()] and 1 or 0}
  return true
end

-- Returns how much it changed by.
function State.count(s, colour, i, by)
  local counter = s.seats[colour] and s.seats[colour].counters[i]
  if not counter or not by then return 0 end
  local before = counter.n
  counter.n = math.max(0, math.min(State.mostOf(counter.name), before + by))
  return counter.n - before
end

-- The most commander damage from one commander.
function State.worstDamage(seat)
  local most = 0
  for _, pair in pairs(seat.dmg) do most = math.max(most, pair[1] or 0, pair[2] or 0) end
  return most
end

function State.dropCounter(s, colour, i)
  if s.seats[colour] and i and i > 1 and s.seats[colour].counters[i] then table.remove(s.seats[colour].counters, i) end
end

function State.addMana(s, colour, kind, by)
  local mana = s.seats[colour] and s.seats[colour].mana
  if mana and mana[kind] and by then mana[kind] = math.max(0, math.min(999, mana[kind] + by)) end
end

-- How many cards of their first hand a player puts on the bottom when they keep it: one for each mulligan after the first.
State.HAND = 7
function State.owed(seat) return math.max(0, math.min(State.HAND, seat.mulligans - 1)) end

function State.poison(seat) return seat.counters[1] and seat.counters[1].n or 0 end

-- The first few letters of a text, without cutting one in half. TTS counts letters, other Luas bytes.
function State.cut(text, most)
  if #"é" == 1 then return text:sub(1, most) end
  local out, n = {}, 0
  for letter in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
    n = n + 1
    if n > most then break end
    out[n] = letter
  end
  return table.concat(out)
end

-- Returns how much it changed by.
function State.setLife(s, colour, value)
  local seat, n = s.seats[colour], tonumber(value)
  if not seat or not n or n ~= n then return 0 end
  local before = seat.life
  seat.life = math.floor(math.max(-LIFE_LIMIT, math.min(LIFE_LIMIT, n)))
  return seat.life - before
end

function State.isDead(s, colour) return s.seats[colour].life <= 0 end

-- How low someone's life is, against what they started with: 0 fine, 1 at a half, 2 at a quarter, 3 at an eighth.
function State.danger(s, colour)
  local part = s.seats[colour].life / s.startLife
  return part <= 1 / 8 and 3 or part <= 1 / 4 and 2 or part <= 1 / 2 and 1 or 0
end

function State.addTax(s, colour, i, steps)
  local seat = s.seats[colour]
  if seat then seat.tax[i] = math.max(0, seat.tax[i] + 2 * steps) end
end

-- Returns how much it changed by: it never goes below 0.
function State.addDamage(s, victim, source, i, delta)
  local seat = s.seats[victim]
  if not seat or not s.seats[source] then return 0 end
  local dmg = seat.dmg[source] or {0, 0}
  seat.dmg[source] = dmg
  local after = math.max(0, dmg[i] + delta)
  local change = after - dmg[i]
  State.setLife(s, victim, seat.life - change)
  dmg[i] = after
  return change
end

function State.setPartner(s, colour, on)
  if s.seats[colour] then s.seats[colour].partner = on and true or false end
end

function State.setOverlay(s, colour, on)
  if s.seats[colour] then s.seats[colour].overlay = on and true or false end
end

-- The colour around a board on its player's turn. "" means the seat's own colour.
function State.setRing(s, colour, hex)
  if s.seats[colour] and type(hex) == "string" and (hex == "" or hex:find("^#%x%x%x%x%x%x$")) then
    s.seats[colour].ring = hex
  end
end

-- From a TTS colour, whose parts run from 0 to 1.
function State.hex(c)
  local function part(v) return math.floor(math.max(0, math.min(1, v)) * 255 + 0.5) end
  return string.format("#%02x%02x%02x", part(c.r), part(c.g), part(c.b))
end

-- TTS runs the same event for loading and rewinding. Its own clock (time) runs on through both, so
-- after a rewind it has moved about as far as the real clock has. Loading screens pause it a little.
-- A save from more than ten minutes ago is taken as loaded: people rarely rewind that far.
local REWIND_MAX = 600
function State.isRewind(stamp, time, clock)
  if type(stamp) ~= "table" or not stamp.time or not stamp.clock or time < stamp.time then return false end
  local paused = (clock - stamp.clock) - (time - stamp.time)
  return paused > -5 and paused < 300 and time - stamp.time <= REWIND_MAX
end

local KEPT = {overlay = true, mat = true, ring = true, back = true, die = true, dice = true} -- a player's own settings
function State.newGame(s)
  for _, seat in pairs(s.seats) do
    for k, v in pairs(newSeat(s.startLife)) do if not KEPT[k] then seat[k] = v end end
  end
  s.turn, s.alarm.fired = nil, false
  s.round, s.starter, s.passed = 1, nil, nil
  s.history = {}
  s.who, s.saw = {}, {}
  s.clocks = {game = 0, turn = 0, running = false}
end

-- For saves from when the columns of a rectangle were filled in another order: keeps the turn order.
function State.reslot(s)
  s.slots, s.board = Layout.rectSlots(s.order), State.new().board
end

function State.save(s) return copy(s) end

function State.load(saved)
  local s = fill(copy(saved or {}), State.new())
  for _, seat in pairs(s.seats) do fill(seat, newSeat(s.startLife)) end
  s.held = nil -- older saves: who was the monarch and so on. There are cards for that now
  return s
end

return State
