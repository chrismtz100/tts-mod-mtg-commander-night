-- People and their seats: joining, watching, being Game Master, swapping places, and who must wait for a yes.
local State = require("mtg.state")
local Mover = require("mtg.mover")
local Roles = require("mtg/roles")
local Seating = {}

local SWAP_LASTS = 30 -- seconds to answer someone who wants to swap
local T = nil -- what Global gives: state(), resize(change, done), refresh(), locked()

local promised = {} -- seats held for someone who is about to sit down
local choosers = {} -- steam id -> "welcome" or "list", while that person's window is open
local joining = {}  -- steam id -> true from asking for something until it is settled
local asking = {}   -- people waiting for the host's answer, first come first: {steam, name, from, what, seat}
local making = {}   -- names of those a seat is being made for
local swaps = {}    -- steam id of who asks -> {from, to, name, other}: two colours, a name and the other's steam id
local last = {}     -- steam id -> the colour they were last seen at

function Seating.init(given) T = given end

local function say(p, message) if p then p.print(message, {r = 1, g = 0.9, b = 0.6}) end end
local function occupied()
  local out, s = {}, T.state()
  for _, colour in ipairs(getSeatedPlayers()) do if s.seats[colour] then out[colour] = true end end
  return out
end

function Seating.person(steam, from)
  for _, p in ipairs(Player.getPlayers()) do
    if p.steam_id == steam and p.color == from then return p end
  end
end
local person = Seating.person

-- In hotseat everyone has the same Steam ID, so nobody can be told apart by it.
local function hotseat(steam)
  local n = 0
  for _, p in ipairs(Player.getPlayers()) do if p.steam_id == steam then n = n + 1 end end
  return n > 1
end

local function hasCards(colour) return #Mover.cardsAt(colour) > 0 end
local function free(colour) return not promised[colour] and not occupied()[colour] end
local function barred(steam) return T.locked() and T.state().saw["s" .. steam] == true and not hotseat(steam) end

-- The free seat that is theirs, first of all one with their cards.
local function ownSeat(steam)
  local s, found = T.state(), nil
  for _, colour in ipairs(s.order) do
    if s.who[colour] == steam and free(colour) then
      if hasCards(colour) then return colour end
      found = found or colour
    end
  end
  return found
end

-- A seat a newcomer can take without touching anyone's board.
local function unusedSeat()
  local s, taken = T.state(), occupied()
  for colour in pairs(promised) do taken[colour] = true end
  if T.locked() then for colour in pairs(s.who) do taken[colour] = true end end -- its player may come back
  return State.unusedSeat(s, taken, hasCards)
end

-- Someone else's seat: they may come back to it, or have a hand there.
local function othersSeat(colour, steam)
  local owner = T.state().who[colour]
  return owner ~= steam and (hasCards(colour) or (T.locked() and owner ~= nil))
end

-- The seat is theirs now. Others they had stay theirs only for the cards on them.
local function record(steam, colour)
  local who = T.state().who
  who[colour] = steam
  if hotseat(steam) then return end
  for c, owner in pairs(who) do if owner == steam and c ~= colour and not hasCards(c) then who[c] = nil end end
end

-- The promise outlasts the move to the seat, in case TTS takes a moment to seat them.
local function give(p, colour)
  local steam = p.steam_id
  promised[colour], choosers[steam] = true, nil
  record(steam, colour)
  p.changeColor(colour)
  Wait.time(function() promised[colour], joining[steam] = nil, nil end, 1)
end

local function settled(name) for i, n in ipairs(making) do if n == name then table.remove(making, i) return end end end

local function addSeatFor(steam, from)
  local p, added = person(steam, from), nil
  local name = p and p.steam_name or ""
  making[#making + 1] = name
  T.resize(function(new)
    if not person(steam, from) then return end -- they left, or found a seat
    added = State.addSeat(new)
    if added then promised[added] = true end -- the seat is live before the move ends
  end, function(ok)
    settled(name)
    local who = person(steam, from)
    if ok and added and who and not occupied()[added] then return give(who, added) end
    if added then promised[added] = nil end
    joining[steam] = nil
    say(who, "The table couldn't make room just now. Try again in a moment.")
  end)
end

local function askHost(a, p, what, seat)
  joining[a.steam], choosers[a.steam] = true, nil
  asking[#asking + 1] = {steam = a.steam, name = p.steam_name, from = a.actor, what = what, seat = seat}
  say(p, "Waiting for the host to say yes.")
end

-- Why they can't have a seat now, if so.
local function refused(steam)
  if barred(steam) then return "You've seen every hand as Game Master, so you can play again from the next game." end
end

local function newSeat(a)
  local p, s = person(a.steam, a.actor), T.state()
  if not p or joining[a.steam] or s.seats[a.actor] then return end
  local own = T.locked() and ownSeat(a.steam)
  if refused(a.steam) then return say(p, refused(a.steam)) end
  if own then return say(p, "Seats are locked until the next game. Press Play to go back to " .. own .. ".") end
  if #s.order >= #State.COLORS then return say(p, "The table is full.") end
  if s.shape == "round" and Mover.gameInProgress() and not a.host then return askHost(a, p, "seat") end
  joining[a.steam], choosers[a.steam] = true, nil
  addSeatFor(a.steam, a.actor)
end

local function stay(a) choosers[a.steam] = nil end

-- One click to a seat: their own, else an unused one, else a new one.
local function play(a)
  local p = person(a.steam, a.actor)
  if not p or joining[a.steam] then return end
  if T.state().seats[a.actor] then return stay(a) end
  if refused(a.steam) then return say(p, refused(a.steam)) end
  local seat = ownSeat(a.steam) or unusedSeat()
  if seat then return give(p, seat) end
  newSeat(a)
end

local function sit(a, colour)
  local p, s = person(a.steam, a.actor), T.state()
  if not p or joining[a.steam] or s.seats[a.actor] then return end
  if refused(a.steam) then return say(p, refused(a.steam)) end
  if not s.seats[colour] or not free(colour) then return say(p, "Someone just took that seat.") end
  local own = T.locked() and ownSeat(a.steam)
  if own and s.who[colour] ~= a.steam then
    return say(p, "Seats are locked until the next game. Press Play to go back to " .. own .. ".")
  end
  if othersSeat(colour, a.steam) and not a.host then return askHost(a, p, "sit", colour) end
  give(p, colour)
end

-- TTS treats all spectators as one, so one of them closing the window closes it for the others. The strip they get
-- instead has the same choices.
local function watch(a)
  local p = person(a.steam, a.actor)
  if not p then return end
  choosers[a.steam] = nil
  if a.actor ~= Roles.WATCHER then return p.changeColor(Roles.WATCHER) end
  for _, other in ipairs(Player.getPlayers()) do if other.color == Roles.WATCHER then choosers[other.steam_id] = nil end end
end

local function makeMaster(p)
  if Player[Roles.MASTER].seated then return say(p, "There is already a Game Master.") end
  choosers[p.steam_id] = nil
  p.changeColor(Roles.MASTER)
end

local function master(a)
  local p = person(a.steam, a.actor)
  if not p or joining[a.steam] or a.actor == Roles.MASTER then return end
  if Player[Roles.MASTER].seated then return say(p, "There is already a Game Master.") end
  local function go()
    local now = person(a.steam, a.actor)
    if not now or joining[a.steam] then return end
    if now.host then makeMaster(now) else askHost(a, now, "gm") end
    T.refresh()
  end
  if not (T.locked() and T.state().seats[a.actor]) then return go() end
  p.showConfirmDialog("Leave your seat to be Game Master? You will see every hand, so you can't play again until the next game.", go)
end

local function answer(yes)
  return function(a)
    if not a.host or #asking == 0 then return end
    local who = table.remove(asking, 1)
    local p = person(who.steam, who.from)
    if yes and p and who.what == "seat" then return addSeatFor(who.steam, who.from) end
    joining[who.steam] = nil
    if not yes then return say(p, "The host said not now.") end
    if not p then return end
    if who.what == "gm" then return makeMaster(p) end
    if not T.state().seats[who.seat] or not free(who.seat) then return say(p, "Someone just took that seat.") end
    give(p, who.seat)
  end
end

-- Swapping places

local LOCKED = "Seats are locked until the next game."

local function trade(a, b)
  local begun = false
  T.resize(function(new)
    if not T.locked() then begun = State.swap(new, a, b) end -- the game may have started while it waited
  end, function(ok)
    if ok and begun then return end
    for _, p in ipairs(Player.getPlayers()) do
      if p.color == a or p.color == b then say(p, T.locked() and LOCKED or "The boards couldn't move just now. Try again in a moment.") end
    end
  end)
end

local function move(a, colour)
  local p, s = person(a.steam, a.actor), T.state()
  if not p or not s.seats[a.actor] or not s.seats[colour] or colour == a.actor then return end
  if T.locked() then return say(p, LOCKED) end
  if not free(colour) then return say(p, "Someone just took that seat.") end
  choosers[a.steam] = nil
  trade(a.actor, colour)
end

local function accept(steam)
  local swap = swaps[steam]
  swaps[steam] = nil
  for id, other in pairs(swaps) do -- older questions to or from these two are about places they no longer have
    if other.from == swap.to or other.to == swap.to or other.to == swap.from then swaps[id] = nil end
  end
  trade(swap.from, swap.to)
end

local function askSwap(a, colour)
  local p, s = person(a.steam, a.actor), T.state()
  if not p or not s.seats[a.actor] or not s.seats[colour] or colour == a.actor then return end
  if T.locked() then return say(p, LOCKED) end
  if not occupied()[colour] then return move(a, colour) end
  choosers[a.steam] = nil
  for steam, swap in pairs(swaps) do -- they had asked the same
    if swap.from == colour and swap.to == a.actor then return accept(steam) end
  end
  local swap = {from = a.actor, to = colour, name = p.steam_name, other = Player[colour].steam_id}
  swaps[a.steam] = swap
  say(p, "Asked " .. Player[colour].steam_name .. " to swap places.")
  Wait.time(function()
    if swaps[a.steam] ~= swap then return end
    swaps[a.steam] = nil
    say(person(a.steam, swap.from), "No answer about swapping places.")
    T.refresh()
  end, SWAP_LASTS)
end

-- The question each person sees: of several, the one from the first seat in order.
local function askedOf(colour)
  for _, from in ipairs(T.state().order) do
    for steam, swap in pairs(swaps) do if swap.from == from and swap.to == colour then return steam, swap end end
  end
end

local function answerSwap(yes)
  return function(a)
    local steam, swap = askedOf(a.actor)
    if not steam then return end
    if yes and not T.locked() then return accept(steam) end
    swaps[steam] = nil
    say(person(steam, swap.from), yes and LOCKED or "They'd rather stay where they are.")
  end
end

-- What the buttons in the windows and on the strip do.
Seating.actions = {
  play = play, watch = watch, gm = master, sit = sit, newseat = newSeat, stay = stay,
  move = move, swap = askSwap, swapyes = answerSwap(true), swapno = answerSwap(false),
  letin = answer(true), notnow = answer(false),
  chooseseat = function(a) if a.actor ~= Roles.MASTER then choosers[a.steam] = "list" end end,
  back = function()
    for _, p in ipairs(Player.getPlayers()) do
      if p.color == Roles.WATCHER and choosers[p.steam_id] then choosers[p.steam_id] = "welcome" end
    end
  end,
}

-- From Board Settings.
function Seating.change(a) if T.state().seats[a.actor] then choosers[a.steam] = "list" end end

-- Adds what the windows show to what the panels are drawn from.
function Seating.context(ctx)
  ctx.choosingSeat, ctx.hasCards, ctx.promised, ctx.swaps, ctx.watchers = {}, {}, promised, {}, false
  ctx.locked, ctx.making = T.locked(), making[1]
  local first = asking[1]
  if first then ctx.asking, ctx.askingFor, ctx.askingSeat = first.name, first.what, first.seat end
  for _, p in ipairs(Player.getPlayers()) do
    local view = choosers[p.steam_id]
    if view and ctx.choosingSeat[p.color] ~= "list" then ctx.choosingSeat[p.color] = view end -- spectators share one window
    if p.color == Roles.WATCHER then ctx.watchers = true end
    if p.color == Roles.MASTER then ctx.gm = p.steam_name end
  end
  for colour in pairs(T.state().seats) do
    local _, swap = askedOf(colour)
    if swap and not ctx.locked then ctx.swaps[colour] = swap.name end
  end
  if next(ctx.choosingSeat) then -- only then: it looks at every object
    for colour in pairs(T.state().seats) do ctx.hasCards[colour] = not ctx.names[colour] and hasCards(colour) end
  end
end

-- Remembers who has been Game Master in a game under way. Before one it doesn't matter.
function Seating.mark()
  if not T.locked() then return end
  for _, p in ipairs(Player.getPlayers()) do
    if p.color == Roles.MASTER or last[p.steam_id] == Roles.MASTER then T.state().saw["s" .. p.steam_id] = true end
  end
end

local function forget()
  for i = #asking, 1, -1 do
    if not person(asking[i].steam, asking[i].from) then joining[table.remove(asking, i).steam] = nil end
  end
  for steam, swap in pairs(swaps) do
    if T.locked() or not person(steam, swap.from) or not person(swap.other, swap.to) then swaps[steam] = nil end
  end
end

-- People can also change colour with TTS's own menu, and TTS seats people by itself. Those who may not be where
-- they are go back to their own seat, or watch.
local function putRight(p)
  local steam, colour, s = p.steam_id, p.color, T.state()
  if colour == Roles.WATCHER or colour == Roles.MASTER then return end
  if not s.seats[colour] then
    local seat = not barred(steam) and (ownSeat(steam) or unusedSeat())
    if seat then give(p, seat) else p.changeColor(Roles.WATCHER) end
    return
  end
  if hotseat(steam) then return record(steam, colour) end
  local why, own = nil, ownSeat(steam)
  if barred(steam) then why, own = refused(steam), nil
  elseif s.who[colour] ~= steam then
    if T.locked() and own then why = LOCKED
    elseif othersSeat(colour, steam) and not (p.host and not T.locked()) then
      why = "That seat has someone else's cards. Pick it under Choose a color, and the host is asked."
    end
  end
  if not why then return record(steam, colour) end
  say(p, why)
  if own then return give(p, own) end
  choosers[steam] = choosers[steam] or "welcome"
  p.changeColor(Roles.WATCHER)
end

-- After anyone has come, gone or changed colour.
function Seating.changed()
  Seating.mark()
  forget()
  for _, p in ipairs(Player.getPlayers()) do putRight(p) end
  for _, p in ipairs(Player.getPlayers()) do last[p.steam_id] = p.color end
end

function Seating.joined(p) choosers[p.steam_id] = "welcome" end

function Seating.left(p)
  local steam = p.steam_id
  if T.locked() and last[steam] == Roles.MASTER then T.state().saw["s" .. steam] = true end
  for i = #asking, 1, -1 do if asking[i].steam == steam then table.remove(asking, i) end end
  joining[steam], choosers[steam], swaps[steam], last[steam] = nil, nil, nil, nil
end

-- TTS keeps people where they were through a rewind, so then they are right. Otherwise a save from before seats had
-- owners takes those who are sitting there.
function Seating.loaded(rewound)
  local s = T.state()
  for _, p in ipairs(Player.getPlayers()) do
    if s.seats[p.color] and (rewound or not s.who[p.color]) then record(p.steam_id, p.color) end
    if not rewound and not (T.locked() and s.who[p.color] == p.steam_id) then choosers[p.steam_id] = "welcome" end
  end
end

-- After New game, which forgets whose seats they were.
function Seating.fresh()
  for _, p in ipairs(Player.getPlayers()) do if T.state().seats[p.color] then record(p.steam_id, p.color) end end
end

return Seating
