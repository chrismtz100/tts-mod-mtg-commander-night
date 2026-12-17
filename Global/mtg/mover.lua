-- Carries whole boards when seats move: cards, decks, counters and hands, with nothing revealed.
local Layout = require("mtg.layout")
local State = require("mtg.state")
local Board = require("mtg.board")
local Mover = {}

local WAIT_SECONDS = 15  -- how long to wait for people to let go of cards
local UNHIDE_AFTER = 0.6

local queue, busy = {}, false
local searching = {}     -- player colour -> true while they look through a deck or bag
local getState, setState -- given by Global, which owns the live state

function Mover.init(get, set) getState, setState = get, set end

-- Where each object goes. Only objects whose centre is on a seat that moves are listed.
function Mover.plan(objects, oldSeats, newSeats)
  local plan = {}
  for i, o in ipairs(objects) do
    local colour = Layout.seatAt(oldSeats, o.x, o.z)
    local from, to = oldSeats[colour or ""], newSeats[colour or ""]
    if from and to and (from.x ~= to.x or from.z ~= to.z or from.yaw ~= to.yaw) then
      local x, z = Layout.toWorld(to, Layout.toLocal(from, o.x, o.z))
      plan[#plan + 1] = {index = i, x = x, z = z, dyaw = to.yaw - from.yaw}
    end
  end
  return plan
end

local function isOurs(o)
  for _, tag in ipairs(o.getTags()) do if tag:sub(1, 4) == "mtg-" then return true end end
  return false
end

-- Everything on the table that belongs to the players.
function Mover.looseObjects()
  local inHand, out = {}, {}
  for colour in pairs(getState().seats) do
    for _, o in ipairs(Player[colour].getHandObjects(1)) do inHand[o.guid] = true end
  end
  for _, o in ipairs(getObjects()) do
    if o.type ~= "Hand" and not inHand[o.guid] and not isOurs(o) then out[#out + 1] = o end
  end
  return out
end

-- Cards and decks on a seat's 30 x 24 area, plus its hand.
function Mover.cardsAt(colour)
  local seats, out = Layout.compute(getState()).seats, {}
  for _, o in ipairs(Mover.looseObjects()) do
    local p = o.getPosition()
    if (o.type == "Card" or o.type == "Deck") and Layout.seatAt(seats, p.x, p.z) == colour then out[#out + 1] = o end
  end
  for _, o in ipairs(Player[colour].getHandObjects(1)) do out[#out + 1] = o end
  return out
end

function Mover.gameInProgress()
  for colour in pairs(getState().seats) do
    if #Mover.cardsAt(colour) > 0 then return true end
  end
  return false
end

function Mover.setSearching(colour, on) searching[colour] = on or nil end

local function busyNames()
  local names = {}
  for _, p in ipairs(Player.getPlayers()) do
    local held = p.getHoldingObjects() or {} -- nil for spectators
    if searching[p.color] or #held > 0 then names[#names + 1] = p.steam_name or p.color end
  end
  return names
end

local function cardsInFlight()
  for _, o in ipairs(Mover.looseObjects()) do
    if (o.type == "Card" or o.type == "Deck") and o.isSmoothMoving() then return true end
  end
  return false
end

local function everyoneBut(colour)
  local out = {"Grey", "Black"}
  for _, c in ipairs(State.COLORS) do if c ~= colour then out[#out + 1] = c end end
  return out
end

local function pose(o)
  local p, r = o.getPosition(), o.getRotation()
  return {o = o, x = p.x, y = p.y, z = p.z, rx = r.x, ry = r.y, rz = r.z}
end

local function put(q, x, z, dyaw)
  q.o.setPosition({x, q.y, z}); q.o.setRotation({q.rx, q.ry + dyaw, q.rz})
end

local function move(change)
  local old = getState()
  local new = State.load(State.save(old))
  local changed, problem = pcall(change, new)
  if not changed then return false, problem, {}, {} end
  local from, to = Layout.compute(old).seats, Layout.compute(new).seats

  local loose, hands, unlock, hidden = {}, {}, {}, {}
  for i, o in ipairs(Mover.looseObjects()) do loose[i] = pose(o) end
  for colour in pairs(old.seats) do
    for _, o in ipairs(Player[colour].getHandObjects(1)) do
      local q = pose(o)
      q.colour = colour
      hands[#hands + 1] = q
    end
  end
  local function hide(o, colour)
    o.setHiddenFrom(everyoneBut(colour)); hidden[#hidden + 1] = o
  end

  local ok, err = pcall(function()
    local plan = Mover.plan(loose, from, to)
    for _, step in ipairs(plan) do
      local q = loose[step.index]
      if q.o.is_face_down then hide(q.o, Layout.seatAt(from, q.x, q.z)) end
    end
    for _, q in ipairs(hands) do hide(q.o, q.colour) end
    for _, q in ipairs(loose) do
      if not q.o.locked then q.o.locked = true; unlock[#unlock + 1] = q.o end
    end
    Board.syncHands(new)
    for _, step in ipairs(plan) do put(loose[step.index], step.x, step.z, step.dyaw) end
    for _, q in ipairs(hands) do
      local a, b = from[q.colour], to[q.colour]
      if b then
        local x, z = Layout.toWorld(b, Layout.toLocal(a, q.x, q.z))
        put(q, x, z, b.yaw - a.yaw)
      end
    end
    Board.sync(new)
  end)

  if ok then setState(new) else
    pcall(Board.sync, old)
    for _, q in ipairs(loose) do put(q, q.x, q.z, 0) end
    for _, q in ipairs(hands) do put(q, q.x, q.z, 0) end
  end
  return ok, err, unlock, hidden
end

local function finish(job, ok, message)
  busy = false
  if job.done then job.done(ok, message) end
  Mover.next()
end

local function settle(job, ok, err, unlock, hidden)
  local started = Time.time
  local function release()
    for _, o in ipairs(unlock) do if not o.isDestroyed() then o.locked = false end end
    Wait.time(function()
      for _, o in ipairs(hidden) do if not o.isDestroyed() then o.setHiddenFrom({}) end end
      finish(job, ok, not ok and tostring(err) or nil)
    end, UNHIDE_AFTER)
  end
  Wait.condition(release, function() return Time.time - started > 0.3 and Board.tableReady() end, 30, release)
end

function Mover.next()
  if busy or #queue == 0 then return end
  busy = true
  local job = table.remove(queue, 1)
  local function start()
    local function go() settle(job, move(job.change)) end
    if job.before then job.before(go) else go() end
  end
  local function tooLong()
    local names = busyNames()
    local who = #names > 0 and table.concat(names, " and ") or "everyone"
    finish(job, false, "Waiting for " .. who .. " to let go of cards")
  end
  Wait.condition(start, function() return #busyNames() == 0 and not cardsInFlight() end, WAIT_SECONDS, tooLong)
end

-- Queues change(state), which edits a copy of the state. `before`, if given, runs once the table
-- is quiet and must call the function it is passed to go on.
function Mover.resize(change, done, before)
  queue[#queue + 1] = {change = change, done = done, before = before}
  Mover.next()
end

return Mover
