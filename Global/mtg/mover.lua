-- Carries whole boards when seats move: cards, decks, counters and hands, with nothing revealed.
local Layout = require("mtg.layout")
local State = require("mtg.state")
local Board = require("mtg.board")
local Mover = {}

Mover.MOVING = "seat-moving"
local WAIT_SECONDS = 15  -- how long to wait for people to let go of cards
local UNHIDE_AFTER = 0.6
local MOVING = Mover.MOVING -- marks what we froze or hid, so a save made mid-move can be put right

local queue, busy = {}, false
local waiting = {}       -- what to run when no move is under way
local searching = {}     -- player colour -> true while they look through a deck or bag
local getState, setState = nil, nil -- given by Global, which owns the live state

function Mover.init(get, set) getState, setState = get, set end

-- Where each object goes. Listed are objects whose centre is on a seat that moves, and, if `keep`,
-- loose ones that can't stay where they are. before and after are layouts. remap, for older saves:
-- remap(colour, lx, lz) gives the place on today's board, and how much higher it lies.
function Mover.plan(objects, before, after, keep, remap)
  local plan, taken = {}, {}
  for _, o in ipairs(objects) do if o.stay then taken[#taken + 1] = {x = o.x, z = o.z} end end
  for i, o in ipairs(objects) do
    local colour = not o.stay and Layout.seatAt(before.seats, o.x, o.z, before.half, before.deep)
    local from, to = before.seats[colour or ""], after.seats[colour or ""]
    if from and to then
      if remap or from.x ~= to.x or from.z ~= to.z or from.yaw ~= to.yaw then
        local lx, lz = Layout.toLocal(from, o.x, o.z)
        local up = 0
        if remap then lx, lz, up = remap(colour, lx, lz) end
        local x, z = Layout.toWorld(to, lx, lz)
        plan[#plan + 1] = {index = i, x = x, z = z, dyaw = to.yaw - from.yaw, up = up}
      end
    elseif keep and not o.stay then
      local x, z = Layout.loose(before, after, o.x, o.z, taken)
      if x ~= o.x or z ~= o.z then
        taken[#taken + 1] = {x = x, z = z}
        plan[#plan + 1] = {index = i, x = x, z = z, dyaw = 0, up = 0}
      end
    end
  end
  return plan
end

-- Part of the table itself, not something players brought or took.
local function isPile(o) return (o.memo or ""):sub(1, 9) == "mtg-pile:" end -- on the community board: see piles.lua
local function isOurs(o)
  if isPile(o) then return true end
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

-- Leaves only the table itself: takes away every card, marker, die and bag, also those in hands.
-- The piles on the community board go too, so that Board.sync makes full ones.
function Mover.clearTable()
  for _, o in ipairs(getObjects()) do
    if o.type ~= "Hand" and (isPile(o) or not isOurs(o)) and not o.isDestroyed() then o.destruct() end
  end
end

-- Cards and decks on a seat, plus its hand.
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
    if (o.type == "Card" or o.type == "Deck") and (o.spawning or o.isSmoothMoving()) then return true end
  end
  return false
end

local function everyoneBut(colour)
  local out = {"Grey"} -- the Game Master sees every hand anyway
  for _, c in ipairs(State.COLORS) do if c ~= colour then out[#out + 1] = c end end
  return out
end

local function pose(o)
  local p, r = o.getPosition(), o.getRotation()
  return {o = o, x = p.x, y = p.y, z = p.z, rx = r.x, ry = r.y, rz = r.z, stay = o.hasTag(MOVING)}
end

local function put(q, x, z, dyaw, up)
  q.o.setPosition({x, q.y + (up or 0), z}); q.o.setRotation({q.rx, q.ry + dyaw, q.rz})
end

-- Puts the seats and all that is on them in the places for the new state. before: the layout as it
-- is now. upgrade, when it is from an older save: see upgrade.lua.
local function relocate(old, new, before, upgrade)
  local after = Layout.compute(new)
  local from, to = before.seats, after.seats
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
    o.addTag(MOVING); o.setHiddenFrom(everyoneBut(colour)); hidden[#hidden + 1] = o
  end

  local ok, err = pcall(function()
    local plan = Mover.plan(loose, before, after, true, upgrade and upgrade.place)
    for _, step in ipairs(plan) do
      local q = loose[step.index]
      local owner = Layout.seatAt(from, q.x, q.z, before.half, before.deep)
      if q.o.is_face_down and owner then hide(q.o, owner) end
    end
    for _, q in ipairs(hands) do hide(q.o, q.colour) end
    for _, q in ipairs(loose) do
      if not q.o.locked then q.o.addTag(MOVING); q.o.locked = true; unlock[#unlock + 1] = q.o end
    end
    Board.syncHands(new)
    for _, step in ipairs(plan) do put(loose[step.index], step.x, step.z, step.dyaw, step.up) end
    for _, q in ipairs(hands) do
      local a, b = from[q.colour], to[q.colour]
      if b then
        local lx, lz = Layout.toLocal(a, q.x, q.z)
        local x, z = Layout.toWorld(b, lx, lz - (upgrade and upgrade.hand or 0))
        put(q, x, z, b.yaw - a.yaw)
      end
    end
    Board.sync(new, upgrade ~= nil)
  end)

  if ok then setState(new) else
    pcall(Board.sync, old)
    for _, q in ipairs(loose) do put(q, q.x, q.z, 0) end
    for _, q in ipairs(hands) do put(q, q.x, q.z, 0) end
  end
  return ok, err, unlock, hidden
end

local function move(change)
  local old = getState()
  local new = State.load(State.save(old))
  local changed, problem = pcall(change, new)
  if not changed then return false, problem, {}, {} end
  return relocate(old, new, Layout.compute(old))
end

-- Saves a rewind point, then holds further ones back until the move is over.
local function rewindPoint(continue)
  local went = false
  local function once()
    if not went then went = true; continue() end
  end
  storeRewindState(once, true)
  Wait.time(once, 2) -- carry on even if TTS never answers
end

local function finish(job, ok, message)
  busy = false
  allowRewindStore()
  if job.done then job.done(ok, message) end
  local now = waiting
  waiting = {}
  for _, fn in ipairs(now) do fn() end
  Mover.next()
end

-- Holds the table still for something else that takes a while: saves a rewind point, then calls work(release), which
-- must call release() at its end. It doesn't wait until people let go of their cards. After ALONE_MOST seconds the table
-- is free again anyway. done(ok) runs once, after that. Unlike a move, the work can't be undone by hand, so without a
-- rewind point within STORE_MOST seconds it isn't done at all, and ok is false. Returns false, and does nothing, if a
-- move is under way.
local ALONE_MOST, STORE_MOST = 30, 10
function Mover.alone(work, done)
  if busy or #queue > 0 then return false end
  busy = true
  local over, begun = false, false
  local function release()
    if over then return end
    over = true
    finish({done = done}, begun)
  end
  storeRewindState(function()
    if over or begun then return end
    begun = true
    Wait.time(release, ALONE_MOST)
    local ok, err = pcall(work, release)
    if not ok then print(tostring(err)); release() end
  end, true)
  Wait.time(function() if not begun then release() end end, STORE_MOST)
  return true
end

-- Whether boards are moving or about to.
function Mover.moving() return busy or #queue > 0 end

-- Runs fn now, or as soon as the move under way is over.
function Mover.whenIdle(fn)
  if busy then waiting[#waiting + 1] = fn else fn() end
end

local function settle(job, ok, err, unlock, hidden)
  local started = Time.time
  local function release()
    for _, o in ipairs(getObjectsWithTag(MOVING)) do
      if o.hasTag("removed-seat") and o.locked then -- a new bag, waiting above the table
        local p = o.getPosition()
        o.setPosition({p.x, Board.SURFACE_Y + 0.3, p.z}); o.locked = false
      end
    end
    for _, o in ipairs(unlock) do if not o.isDestroyed() then o.locked = false end end
    Wait.time(function()
      for _, o in ipairs(hidden) do if not o.isDestroyed() then o.setHiddenFrom({}) end end
      for _, o in ipairs(getObjectsWithTag(MOVING)) do o.removeTag(MOVING) end
      finish(job, ok, not ok and tostring(err) or nil)
    end, UNHIDE_AFTER)
  end
  Wait.condition(release, function() return Time.time - started > 0.3 and Board.tableReady() end, 30, release)
end

function Mover.next()
  if busy or #queue == 0 then return end
  busy = true
  local job = table.remove(queue, 1)
  local function quiet() return #busyNames() == 0 and not cardsInFlight() end
  local function go() settle(job, move(job.change)) end
  local function begin()
    if not job.before then return go() end
    local ok, err = pcall(job.before, go)
    if not ok then settle(job, false, err, {}, {}) end
  end
  local function tooLong()
    local names = busyNames()
    local who = #names > 0 and table.concat(names, " and ") or "everyone"
    finish(job, false, "Waiting for " .. who .. " to let go of cards")
  end
  Wait.condition(function()
    -- Saving the rewind point takes a moment, so check again that nobody has picked anything up.
    rewindPoint(function() Wait.condition(begin, quiet, WAIT_SECONDS, tooLong) end)
  end, quiet, WAIT_SECONDS, tooLong)
end

-- For loading an older save: brings everything from the old places to today's.
function Mover.carry(before, upgrade, done)
  busy = true
  settle({done = done}, relocate(getState(), getState(), before, upgrade))
end

-- For loading: frees anything that was saved or rewound to in the middle of a move.
function Mover.recover()
  for _, o in ipairs(getObjectsWithTag(MOVING)) do
    o.locked = false; o.setHiddenFrom({}); o.removeTag(MOVING)
  end
end

-- Queues change(state), which edits a copy of the state. `before`, if given, runs once the table
-- is quiet and must call the function it is passed to go on, as its last step.
function Mover.resize(change, done, before)
  queue[#queue + 1] = {change = change, done = done, before = before}
  Mover.next()
end

return Mover
