local State = require("mtg.state")
local Layout = require("mtg.layout")
local TurnsLogic = require("mtg/turns")
local Board = require("mtg.board")
local Mover = require("mtg.mover")
local Tools = require("mtg.tools")
local Upgrade = require("mtg/upgrade") -- with a slash: TTS names new files that way in saves with the older script format
local Kit = require("mtg.panels.kit")
local SeatPanel = require("mtg.panels.seat")
local Console = require("mtg.panels.console")
local Settings = require("mtg.panels.settings")
local LifePanel = require("mtg.panels.life")
local Seats = require("mtg.panels.seats")
local Roles = require("mtg/roles") -- a slash, as for the other new files
local Seating = require("mtg/seating")
local Picker = require("mtg.panels.picker")
local ImportPanel = require("mtg.panels.import")
local DicePanel = require("mtg/panels/dice")
local CannonPanel = require("mtg/panels/cannon") -- new files need slashes in this save: see findings
local CountersPanel = require("mtg.panels.counters")
local Window = require("mtg/panels/window")
local Shelf = require("mtg/panels/shelf")
local Piles = require("mtg/piles")
local PilesPanel = require("mtg/panels/piles")
local Avatars = require("mtg.avatars")
local Cannon = require("mtg.cannon")
local FreeAim = require("mtg/freeaim")
local Ghost = require("mtg/ghost")
local Chaos = require("mtg/chaos")
local Alarm = require("mtg/panels/alarm")
local Dice = require("mtg.dice")
local Marker = require("mtg.marker")
local Stock = require("mtg/stock")
local Refill = require("mtg.refill")
local Importer = require("mtg.importer")
local Prebuilts = require("mtg/prebuilts") -- new files need slashes in this save: see findings
local Cards = require("mtg.cards")
local Cardplay = require("mtg/cardplay")
local Library = require("mtg/library")
local Mats = require("mtg.mats")
local Frame = require("mtg/frame") -- a slash, as for the other new files
local View = require("mtg.view")

local s = State.new()
local graphs, nextNudge = {}, 0
local flash = false -- flips each second while someone is late
local blink = false -- flips each half second while someone has no life left
local piles = {} -- colour -> how many cards lie on each marked pile: see Tools.pileCounts
local settingsOpen = false
local removing, turning = false, false -- the settings window is asking which seat should go, or have the turn
local choosing = {}  -- colour -> {seat, tab, page, link} while their Board Settings are open
local linkTries = 0  -- links entered so far
local importing = {} -- colour -> {seat, link, tokens, note, tab, find, found, findNote, search, preFind, prePage, preProblem, preFresh} while their Import window is open
local countering, nameTries = {}, 0 -- colour -> {seat, name, card = true if it is for a card} while their Counters window is open; names used so far
local shots = {}     -- seat -> {id, text}: their last shot, and what it showed
local recent = {}    -- seat -> {["Blue.1"] = {n, id}}: the sum of the latest clicks on that commander's damage, or on life
local rollOff = nil  -- {rolls = {colour -> number}} while the cannons roll for who goes first
local chaos = false  -- a Chaos Aim shot is under way
local aiming = {}    -- colour -> {seat, tab, shot, live = true while Free Aim catches their clicks, target} while their cannon window is open

Mover.init(function() return s end, function(new) s = new end)
Importer.init(function() return s end)
Piles.init(function() return s end)

local function occupied()
  local out = {}
  for _, colour in ipairs(getSeatedPlayers()) do if s.seats[colour] then out[colour] = true end end
  return out
end

local function host()
  for _, p in ipairs(Player.getPlayers()) do if p.host then return p end end
end

local function context()
  local names, pictures, places, h, here = {}, {}, {}, host(), occupied()
  for colour in pairs(here) do names[colour], pictures[colour] = Player[colour].steam_name, Avatars.url(Player[colour].steam_id) end
  for _, colour in ipairs(s.order) do places[colour] = State.place(s, colour, here) end
  local rolled = {}
  for colour, shot in pairs(shots) do rolled[colour] = shot.text end
  local sums = {}
  for colour, list in pairs(recent) do
    sums[colour] = {}
    for from, sum in pairs(list) do sums[colour][from] = sum.n end
  end
  local hostColour = h and h.color or "Black"
  local ctx = {names = names, pictures = pictures, places = places, turning = turning, flash = flash, blink = blink, host = hostColour,
    hosts = hostColour == Roles.MASTER and hostColour or hostColour .. ", " .. Roles.MASTER, settingsOpen = settingsOpen, removing = removing,
    rolled = rolled, recent = sums, rolling = rollOff ~= nil, background = View.shown(), piles = piles}
  Seating.context(ctx)
  return ctx
end

local function refreshSeat(colour) SeatPanel.update(s, colour, context()) end

-- The prebuilt decks someone has searched for, and how many pages they fill.
local function prebuiltsFor(window)
  local found = Prebuilts.search(Importer.prebuiltList() or {}, window.preFind)
  return found, math.ceil(#found / Prebuilts.MOST)
end

local function prebuiltView(window, status)
  local known, found, pages = Importer.prebuiltList(), prebuiltsFor(window)
  local note = #found .. (#found == 1 and " deck" or " decks") .. ", newest first."
  if not known then note = window.preProblem or "Getting the list. The host may need to allow Moxfield..."
  elseif #found == 0 then note = "No prebuilt deck has that in its name or set." end
  if status or window.note ~= "" then note = status or window.note end
  local decks = {}
  for i = 1, Prebuilts.MOST do decks[i] = found[(window.prePage - 1) * Prebuilts.MOST + i] end
  return {find = window.preFind, note = note, decks = decks, page = window.prePage, pages = pages}
end

-- What someone sees in their Import window.
local function importView(window)
  local back, status = s.seats[window.seat].back, Importer.status(window.seat)
  return {link = window.link, back = back, preview = back ~= "" and back or Cards.BACK, tokens = window.tokens,
    status = status or window.note, busy = status ~= nil, find = window.find, found = window.found, findNote = window.findNote,
    pre = prebuiltView(window, status)}
end

local function refresh()
  Mats.deal(s)
  local ctx = context()
  for colour, window in pairs(importing) do if not s.seats[window.seat] then importing[colour] = nil end end
  for colour, window in pairs(countering) do if not s.seats[window.seat] then countering[colour] = nil end end
  for colour, window in pairs(aiming) do if not s.seats[window.seat] then aiming[colour] = nil end end
  for colour in pairs(s.seats) do
    SeatPanel.update(s, colour, ctx)
  end
  DicePanel.update(s)
  Shelf.update(s)
  PilesPanel.update(s)
  Window.update(s, ctx, graphs)
  CountersPanel.update(countering, nameTries)
  CannonPanel.update(aiming, s, ctx.names, Alarm.layer(aiming))
  Console.update(s, ctx)
  Settings.update(s, ctx)
  LifePanel.update(s, ctx)
  Seats.update(s, ctx)
  Library.update(s)
  Picker.update(choosing, linkTries, function(c) return s.seats[c] and s.seats[c].mat end, function(c) return not s.seats[c] or s.seats[c].overlay end, s.hideHub)
  ImportPanel.update(importing, importView)
end

local function tell(colour, message)
  for _, p in ipairs(Player.getPlayers()) do -- they may have left since they clicked
    if p.color == colour then p.print(message, {r = 1, g = 0.9, b = 0.6}) end
  end
end
Cardplay.init(function() return s end, tell)

-- TTS's own turn control follows ours: only people at seats, in our order.
local function syncTurns()
  local here, order = occupied(), {}
  for _, colour in ipairs(s.order) do if here[colour] then order[#order + 1] = colour end end
  -- It also can't hold an empty seat's turn: it would push the turn on to someone else.
  if not s.turn or not here[s.turn] then Turns.enable = false return end
  Turns.type, Turns.order = 2, order
  -- The colour goes first: switched on without one, TTS gives the first in order the turn and says so,
  -- which would look as if the turn had been passed.
  if Turns.turn_color ~= s.turn then Turns.turn_color = s.turn end
  Turns.enable = true
end

-- Account for elapsed time before a turn or reminder setting changes.
local lastTime = nil
local function catchUp()
  local now = Time.time
  local passed = now - (lastTime or now)
  lastTime = now
  if not TurnsLogic.advance(s, passed) then return end
  for _, p in ipairs(Player.getPlayers()) do
    if p.color == s.turn then
      p.broadcast("HURRY UP! Your turn has passed " .. s.alarm.min .. (s.alarm.min == 1 and " minute." or " minutes."),
        {r = 1, g = 0.3, b = 0.25})
    end
  end
end

-- The only way a turn changes. passed: the last player finished theirs, so it counts.
function setTurn(colour, passed)
  if not s.seats[colour] then return end
  catchUp()
  rollOff = nil
  if passed or s.turn ~= colour then Cardplay.endTurn() end
  TurnsLogic.startTurn(s, colour, passed)
  syncTurns()
  refresh()
  SeatPanel.pulse(colour, function() return s.turn == colour end)
end

function onPlayerTurn(player, previous)
  local colour = player and player.color
  if colour and colour ~= s.turn and s.seats[colour] then setTurn(colour, true) end
end

local function endTurn(a, colour)
  if s.turn ~= colour then return tell(a.actor, "It isn't " .. colour .. "'s turn.") end
  local nextUp = State.nextTurn(s, occupied())
  if nextUp then setTurn(nextUp, true) end
end

-- Dice

local function nameOf(colour) return Player[colour].seated and Player[colour].steam_name or colour end

local function tellAll(message)
  for _, p in ipairs(Player.getPlayers()) do p.print(message, {r = 1, g = 0.9, b = 0.6}) end
end

Library.init({state = function() return s end, tell = tell, tellAll = tellAll, nameOf = nameOf, refresh = refresh})

-- Starts a new result for this seat. Returns what to call with the dice's values.
local function newShot(colour, what)
  local shot = {id = (shots[colour] and shots[colour].id or 0) + 1, text = "..."}
  shots[colour] = shot
  return function(values)
    if shots[colour] ~= shot or not s.seats[colour] then return end
    shot.text = Dice.sum(values)
    if #values > 0 then
      tellAll(nameOf(colour) .. " rolled " .. shot.text .. " (" .. what .. ").")
    end
    refresh()
  end
end

-- after(values), if given, is called once the dice have been read.
local function shoot(colour, kind, count, after, actor)
  Cannon.clear(colour)
  local report = newShot(colour, (count > 1 and count .. " " or "") .. kind)
  local shot = shots[colour]
  shot.loading = true
  Wait.time(function() shot.loading = nil end, 0.25 * count + 0.5) -- until they have all left the barrel
  local x, z = Layout.target(s, colour)
  Cannon.fire({actor = actor, seat = colour, kind = kind, count = count, cannon = Layout.cannon(s, colour), x = x, z = z, done = function(values)
    report(values)
    if after then after(values) end
  end})
end

local function fire(a, colour)
  if rollOff then return tell(a.actor, "Wait until the cannons have rolled for who goes first.") end
  if shots[colour] and shots[colour].loading then return end
  shoot(colour, s.seats[colour].die, s.seats[colour].dice, nil, a.actor)
end

-- A die or coin dropped on a cannon is fired from it.
local function loadCannon(player, object)
  if rollOff then return end
  local p = object.getPosition()
  for colour in pairs(s.seats) do
    local cannon = Layout.cannon(s, colour)
    local dx, dz = p.x - cannon.x, p.z - cannon.z
    if dx * dx + dz * dz < 3.2 and Roles.cannon(player, Player[player].host, colour) then
      local done, x, z = newShot(colour, "their own die"), Layout.target(s, colour)
      Wait.frames(function()
        if object.isDestroyed() then return end
        object.setColorTint(Cannon.colour(colour))
        Cannon.shoot(object, cannon, x, z)
        Cannon.recoil(colour, cannon)
        Cannon.whenStill({object}, done)
      end, 2)
      return
    end
  end
end

-- Takes away the dice and coins on this seat's board that came out of a cannon, except those someone
-- is holding. Those from the community board or anywhere else stay, unless a cannon has fired them.
local function clearBoard(a, colour)
  local seats = Layout.compute(s).seats
  for _, o in ipairs(getObjectsWithTag(Cannon.FIRED)) do
    if not o.held_by_color and not o.isDestroyed() then
      local p = o.getPosition()
      if Layout.seatAt(seats, p.x, p.z) == colour then o.destruct() end
    end
  end
  shots[colour] = nil
end

-- What a click on a number does: left adds 1, right takes 1 away, the middle button nothing.
local function clicked(a)
  local button = tonumber(a.value)
  return button == 0 and 1 or button == 1 and -1 or 0
end

-- The sum of the changes to a number shows beside it until there are none for RECENT seconds.
local RECENT = 2
local function changed(colour, from, change)
  if change == 0 then return end
  local list = recent[colour] or {}
  recent[colour] = list
  local sum = list[from] or {n = 0, id = 0}
  list[from] = sum
  sum.n, sum.id = sum.n + change, sum.id + 1
  local id = sum.id
  Wait.time(function()
    if list[from] ~= sum or sum.id ~= id then return end -- clicked again since
    list[from] = nil
    if recent[colour] == list and s.seats[colour] then refreshSeat(colour) end
  end, RECENT)
end

-- While someone holds a mouse button on a number, step() is done again and again, until they let go or move
-- off it, or step says false. TTS doesn't say a button was let go if the control was hidden or the board drawn
-- anew meanwhile, so that ends it too, and so does HOLD_MOST.
local HOLD_AFTER, HOLD_EVERY, HOLD_MOST = 0.4, 0.12, 120
local holds = {} -- steam id -> their hold
local function hold(a, step)
  if a.event ~= "pointer-down" then return end
  local held, drawn = {}, Kit.timesDrawn(a.object.guid)
  holds[a.steam] = held
  local function again(left)
    if holds[a.steam] ~= held then return end
    if left == 0 or Kit.timesDrawn(a.object.guid) ~= drawn or not step() then holds[a.steam] = nil; return end
    refresh()
    Wait.time(function() again(left - 1) end, HOLD_EVERY)
  end
  Wait.time(function() again(HOLD_MOST) end, HOLD_AFTER)
end

local seatActions = {
  count = function(a, c, i)
    local counter = s.seats[c].counters[tonumber(i)]
    if counter then changed(c, "count." .. counter.name, State.count(s, c, tonumber(i), clicked(a))) end
  end,
  low = function(a, c, what) if what == "dmg" or what == "count" then s.seats[c].low = what end end,
  mana = function(a, c, kind) -- left click adds one, right click takes one away
    local button = tonumber(a.value)
    State.addMana(s, c, kind, button == 0 and 1 or button == 1 and -1 or nil)
  end,
  uncount = function(a, c, i) State.dropCounter(s, c, tonumber(i)) end,
  counters = function(a, c) countering[a.actor] = {seat = c, name = ""} end,
  cannon = function(a, c) aiming[a.actor] = {seat = c, tab = "dice", shot = FreeAim.KINDS[1], live = false} end,
  die = function(a, c, kind) if Dice.isKind(kind) then s.seats[c].die = kind end end,
  dice = function(a, c, by) s.seats[c].dice = math.max(1, math.min(Dice.MOST, s.seats[c].dice + tonumber(by))) end,
  fire = fire,
  cleardice = clearBoard,
  life = function(a, c)
    local by, dead = clicked(a), State.isDead(s, c)
    if by == 0 then return end
    local function step()
      if not s.seats[c] or not Roles.board(a.actor, a.host, c) or Player[a.actor].steam_id ~= a.steam then return false end
      changed(c, "life", State.setLife(s, c, s.seats[c].life + by))
      return true
    end
    step()
    -- It stops where the skull and the number change places.
    if State.isDead(s, c) == dead then hold(a, function() return State.isDead(s, c) == dead and step() end) end
  end,
  tax = function(a, c, i) -- left click adds 2, right click takes 2 away
    local button = tonumber(a.value)
    State.addTax(s, c, tonumber(i), button == 0 and 1 or button == 1 and -1 or 0)
  end,
  dmg = function(a, c, source, i) changed(c, source .. "." .. i, State.addDamage(s, c, source, tonumber(i), clicked(a))) end,
  partner = function(a, c) State.setPartner(s, c, not s.seats[c].partner) end,
  draw = function(a, c) if not Tools.draw(s, c) then tell(a.actor, "Your deck spot is empty.") end end,
  untap = function(a, c) Tools.untap(s, c) end,
  opening = Library.opening, -- see library.lua
  board = function(a, c) choosing[a.actor] = {seat = c, page = Picker.pageOf(s.seats[c].mat, c)} end,
  ["import"] = function(a, c)
    if importing[a.actor] and importing[a.actor].seat == c then return end
    importing[a.actor] = {seat = c, link = "", tokens = true, note = "", tab = "deck", find = "", found = {}, findNote = ImportPanel.HINT,
      preFind = "", prePage = 1}
  end,
  endturn = endTurn,
}

-- Who goes first: every seated player's cannon fires a d20, and those tied for the highest roll again.
-- Set turn and New game call it off by setting rollOff to something else.

local SEEN = 1.5 -- seconds to see the dice before they are cleared, after a win, or fired again, after a tie

-- Fires this seat's die, again if it was taken away before it could be read. done() follows once
-- its number is in roll.rolls, or without one if they have left.
local function rollFor(roll, colour, done)
  Mover.whenIdle(function() -- a board on the move can't be rolled on
    if rollOff ~= roll then return end
    if not occupied()[colour] then return done() end
    shoot(colour, "d20", 1, function(values)
      if rollOff ~= roll then return end
      if not values[1] then return rollFor(roll, colour, done) end
      roll.rolls[colour] = values[1]
      done()
    end)
  end)
end

local function rollRound(roll, colours)
  local left = #colours
  roll.rolls = {}
  local function settle()
    local here = occupied()
    for colour in pairs(roll.rolls) do if not here[colour] then roll.rolls[colour] = nil end end
    local best, number = Dice.highest(s.order, roll.rolls)
    if #best == 0 then
      rollOff = nil
      tellAll("Everyone who rolled has left their seat. Press Start to roll again.")
      return refresh()
    end
    if #best == 1 then
      tellAll(nameOf(best[1]) .. " goes first with " .. number .. ".")
      Cannon.clearAfter(SEEN)
      return setTurn(best[1])
    end
    local names = {}
    for i, colour in ipairs(best) do names[i] = nameOf(colour) end
    tellAll(table.concat(names, ", ", 1, #names - 1) .. " and " .. names[#names] .. " tied with " .. number .. " and roll again.")
    Wait.time(function() if rollOff == roll then rollRound(roll, best) end end, SEEN)
  end
  for _, colour in ipairs(colours) do
    rollFor(roll, colour, function()
      left = left - 1
      if left == 0 then settle() end
    end)
  end
end

local function startGame(a)
  if s.turn or rollOff then return end
  if Mover.moving() then return tell(a.actor, "Wait until the boards have stopped moving, then press Start again.") end
  local here, colours = occupied(), {}
  for _, colour in ipairs(s.order) do if here[colour] then colours[#colours + 1] = colour end end
  if #colours == 0 then return tell(a.actor, "Nobody is sitting at the table yet.") end
  rollOff = {}
  rollRound(rollOff, colours)
end

local function pilesChanged(was, counts)
  if not was then return true end
  for name, n in pairs(counts) do if was[name] ~= n then return true end end
  return false
end

-- The active seat already needs a clock refresh. Update each other seat only if a pile changed.
local function tick()
  catchUp()
  local previous = piles
  piles = Tools.pileCounts(s)
  if s.turn then flash = TurnsLogic.isLate(s) and not flash end
  local ctx = nil
  for colour, counts in pairs(piles) do
    if colour == s.turn or pilesChanged(previous[colour], counts) then
      ctx = ctx or context()
      SeatPanel.update(s, colour, ctx)
    end
  end
  if s.turn then Console.update(s, ctx or context()) end
end

-- The skulls in place of life totals.
local function blinkSkulls()
  local dead = {}
  for colour in pairs(s.seats) do if State.isDead(s, colour) then dead[#dead + 1] = colour end end
  blink = #dead > 0 and not blink
  if #dead == 0 then return end
  local ctx = context()
  for _, colour in ipairs(dead) do SeatPanel.update(s, colour, ctx) end
  LifePanel.update(s, ctx)
end

-- Table settings

local function resize(change, done, before)
  local old = nil
  Mover.resize(function(new)
    old = Layout.compute(s).seats
    Cannon.clear() -- the middle moves, so fired dice would end up on someone's board
    Ghost.clear()
    change(new)
  end, function(ok, message)
    if not ok then
      local h = host()
      if h then tell(h.color, "The table didn't change. " .. (message or "")) end
    else
      local now = Layout.compute(s).seats
      for colour in pairs(occupied()) do -- follow only the seats that moved
        local a, b = old[colour], now[colour]
        if a and (a.x ~= b.x or a.z ~= b.z or a.yaw ~= b.yaw) then View.center(s, Player[colour]) end
      end
    end
    if done then done(ok) end
    syncTurns()
    refresh()
  end, before)
end

-- Runs the action, after asking whoever pressed the button first when `ask` is true.
local function confirmed(a, ask, question, action)
  local p = Seating.person(a.steam, a.actor) or host()
  if not ask or not p then return action() end
  p.showConfirmDialog(question, action)
end

local function setShape(a, shape)
  if shape == s.shape then return end
  confirmed(a, Mover.gameInProgress(), "Switch the table's shape? Every board moves with its cards.",
    function() resize(function(new) State.setShape(new, shape) end) end)
end

local removeSeat = nil
local function changePlayers(a, by)
  if by == "-1" then
    if #s.order == 3 then
      local free = State.unusedSeat(s, occupied(), function(c) return #Mover.cardsAt(c) > 0 end)
      if free then return removeSeat(a, free, true) end
      for _, c in ipairs(s.order) do
        if not Player[c].seated then return removeSeat(a, c, true) end
      end
    end
    if #s.order > 1 then removing = true end
    return
  end
  if #s.order >= #State.COLORS then return tell(a.actor, "The table is full at eight players.") end
  confirmed(a, s.shape == "round" and Mover.gameInProgress(), "Add a seat? Every board moves with its cards.",
    function() resize(function(new) State.addSeat(new) end) end)
end

-- Choosing a seat: see seating.lua

Seating.init({state = function() return s end, resize = resize, refresh = refresh,
  locked = function() return Roles.locked(s, rollOff ~= nil) end})

-- Board Settings

local function setMat(a, mat)
  local choice = choosing[a.actor]
  if not choice then return end
  if s.seats[choice.seat] then s.seats[choice.seat].mat = mat end
  if choice.link then choice.link, linkTries = nil, linkTries + 1 end
end

-- A picture frame on the mat that takes a picture from the player's computer (see mtg.frame).
local function uploadMat(a)
  local choice = choosing[a.actor]
  if not choice or not s.seats[choice.seat] then return end
  local at = Frame.place(s, choice.seat)
  local frame = Frame.of(choice.seat)
  local blank = a.host and not frame -- its Custom window opens on the host's screen: see mtg.frame
  if frame then
    frame.setPosition({at.x, at.y, at.z}); frame.setRotation({0, at.yaw, 0})
  else
    spawnObjectData({data = Frame.data(choice.seat, at, blank and "" or Mats.url(s.seats[choice.seat].mat, choice.seat))})
  end
  choosing[a.actor] = nil -- out of the way of the frame
  tell(a.actor, "A picture frame is on your playmat. " .. (blank and Frame.HOW_OPEN or Frame.HOW))
end

-- TTS spawns a frame again when someone gives it a picture in its Custom window.
local function framed(object)
  local seat, picture = object.memo, Frame.picture(object)
  if picture == "" or not s.seats[seat] or picture == Mats.url(s.seats[seat].mat, seat) then return end
  if not Mats.isLink(picture) then
    return tell(seat, "That picture is only on your computer, so nobody else could see it. Pick the file again in Edit Custom: TTS puts it in your Steam Cloud.")
  end
  s.seats[seat].mat = picture
  object.destruct()
  tell(seat, "Your playmat has its new picture.")
  refresh()
end

-- Importing a deck

-- Two functions: who this is, wherever they sit by now, and whether they may still change the seat.
local function watch(steam, seat)
  local function person()
    for _, p in ipairs(Player.getPlayers()) do if p.steam_id == steam then return p end end
  end
  return person, function()
    local p = person()
    return p ~= nil and Roles.board(p.color, p.host, seat)
  end
end

-- link: a prebuilt deck's. Without one, what is in the box.
local function startImport(a, link)
  local window = importing[a.actor]
  if not window or Importer.status(window.seat) then return end
  local seat, tab = window.seat, window.tab
  local person, allowed = watch(a.steam, seat)
  if not allowed() then return tell(a.actor, "Only " .. seat .. " or the host can change that.") end
  window.note = ""
  Importer.run({seat = seat, link = link or window.link, tokens = window.tokens, allowed = allowed, say = refresh,
    done = function(ok, message)
      local p, shown = person(), false
      for colour, w in pairs(importing) do
        if w.seat == seat then
          if not ok then w.note = message or ""
          elseif w.tab == tab then importing[colour] = nil
          else w.link, w.note = "", "" end -- they are doing something else by now
          shown = shown or (not ok and w.tab ~= "card" and p ~= nil and p.color == colour)
        end
      end
      if p and message and not shown then p.print(message, {r = 1, g = 0.9, b = 0.6}) end
      refresh()
    end})
end

-- Finding a card

-- The box reports on Enter and when it is left, so pressing Search comes right after the same text.
local function findCard(a, again)
  local window = importing[a.actor]
  if not window then return end
  local text = again and window.find or Mats.trim(a.value)
  if text == window.find and (window.search or not (again and window.failed)) then return end
  window.find, window.found, window.failed = text, {}, false
  if text == "" then window.search, window.findNote = nil, ImportPanel.HINT; return end
  local search = {}
  window.search, window.findNote = search, "Searching. The host may need to allow Scryfall..."
  Importer.find({text = text, wanted = function() return importing[a.actor] == window and window.search == search end,
    done = function(cards, message)
      window.search, window.found, window.failed = nil, cards, #cards == 0
      window.findNote = message or "Click a card to put it on your mat."
      refresh()
    end})
end

local function pickCard(a, i)
  local window = importing[a.actor]
  local card = window and window.found[tonumber(i)]
  if not card then return end
  local _, allowed = watch(a.steam, window.seat)
  if not allowed() then return tell(a.actor, "Only " .. window.seat .. " or the host can change that.") end
  Importer.place({seat = window.seat, card = card, allowed = allowed, done = function(_, message)
    window.findNote = message or ""
    refresh()
  end})
end

-- Prebuilt decks

local function loadPrebuilts(window)
  if Importer.prebuiltList() then return end
  window.preProblem = nil
  Importer.prebuilts(function(_, problem)
    window.preProblem = problem
    refresh()
  end)
end

local function openTab(a, key)
  local window = importing[a.actor]
  if not window or not ImportPanel.isTab(key) then return end
  window.tab = key
  if key == "prebuilt" then window.note = ""; loadPrebuilts(window) end
end

local function findPrebuilt(a)
  local window, text = importing[a.actor], Mats.trim(a.value)
  if text == window.preFind then return end
  window.preFind, window.prePage, window.note = text, 1, ""
  local fresh = {} -- the click that left the box was meant for the decks shown before
  window.preFresh = fresh
  Wait.time(function() if window.preFresh == fresh then window.preFresh = nil end end, 0.3)
end

local function pickPrebuilt(a, i)
  local window = importing[a.actor]
  if not window or window.preFresh then return end
  local deck = prebuiltsFor(window)[(window.prePage - 1) * Prebuilts.MOST + (tonumber(i) or 0)]
  if deck then startImport(a, Prebuilts.link(deck)) end
end

local function turnPrebuilts(a, way)
  local window = importing[a.actor]
  if not window or window.preFresh then return end
  local _, pages = prebuiltsFor(window)
  window.prePage = math.max(1, math.min(pages, window.prePage + (way == "next" and 1 or -1)))
end

local function setBack(a)
  local window, link = importing[a.actor], Mats.trim(a.value)
  if not window or not s.seats[window.seat] then return end
  if link ~= "" and not Mats.isLink(link) then
    window.note = "That card back isn't a web link, so it wasn't changed. It should start with https://"
  else
    s.seats[window.seat].back, window.note = link, ""
  end
end

-- Counters

local function counterSeat(a)
  local window = countering[a.actor]
  if not window or not s.seats[window.seat] then return end
  if Roles.board(a.actor, a.host, window.seat) then return window.seat end
  tell(a.actor, "Only " .. window.seat .. " or the host can change that.")
end

local function counterForPlayer(a, name)
  local seat = counterSeat(a)
  if not seat then return end
  if State.addCounter(s, seat, name) then countering[a.actor] = nil return end
  tell(a.actor, #s.seats[seat].counters >= State.MOST_COUNTERS and "That board is full. Remove a counter first."
    or "There is already a counter with that name.")
end

-- Where things taken from the community board go: the taker's seat, or for the Game Master that of whose turn it is.
local function takerSeat(colour)
  if s.seats[colour] then return colour end
  return colour == Roles.MASTER and (s.turn or s.order[1]) or nil
end

-- Where a new marker goes: at the left edge of the seat's mat, clear of other markers. but: one to overlook.
local function markerPlace(seat, but)
  local pose, x, z = Layout.compute(s).seats[seat], nil, nil
  local function free()
    for _, o in ipairs(getObjectsWithTag(Marker.TAG)) do
      local p = o.getPosition()
      if o ~= but and math.abs(p.x - x) < 1.2 and math.abs(p.z - z) < 1.2 then return false end
    end
    return true
  end
  for k = 0, 53 do
    x, z = Layout.toWorld(pose, Layout.MAT_LEFT + 1.5 + 1.9 * math.floor(k / 9), 4.6 - 1.3 * (k % 9))
    if free() then break end
  end
  return {x = x, y = Board.SURFACE_Y + 0.3, z = z, yaw = pose.yaw}
end

local function counterForCard(a, name, kind)
  local seat = counterSeat(a)
  if not seat then return end
  spawnObjectData({data = Marker.data(name, kind == "word" and Marker.KEYWORD or Marker.OWN, markerPlace(seat), kind)})
  countering[a.actor] = nil
end

-- One taken from the community board and let go of where it was: that was a click, so it goes to their mat.
local function markerDropped(colour, object)
  if not Stock.clicked(object) then return end
  local seat = takerSeat(colour)
  if not seat then return object.destruct() end
  local at = markerPlace(seat, object)
  object.setPosition({at.x, at.y, at.z}); object.setRotation({0, at.yaw, 0})
end

local function ownCounter(add, kind)
  return function(a)
    local window = countering[a.actor]
    if not window then return end
    local name = State.cut(window.name, 24)
    if name == "" then return tell(a.actor, "Type a name for your counter first.") end
    nameTries = nameTries + 1
    add(a, name, kind)
  end
end

-- The cannon window's buttons do what the seat's own would, for the seat whose cannon was clicked. name: which of
-- seatActions, or a function like those.
local function aimed(name)
  return function(a, ...)
    local window = aiming[a.actor]
    if not window or not s.seats[window.seat] then return end
    if not Roles.cannon(a.actor, a.host, window.seat) then return tell(a.actor, "Only " .. window.seat .. " or the host can fire that cannon.") end
    local act = type(name) == "string" and seatActions[name] or name
    act(a, window.seat, ...)
  end
end

-- For the Import window's text boxes: does the work, then puts in a fresh box (see ImportPanel.renew). Not at
-- once: leaving the box reports too, and the click that left it must reach its button first.
local function typed(field, act)
  return function(a)
    local window, colour = importing[a.actor], a.actor
    if not window then return end
    act(a)
    Wait.time(function()
      if importing[colour] ~= window then return end
      ImportPanel.renew(importing, field, colour)
      refresh()
    end, 0.3)
  end
end

-- The same for what only concerns the person at the window: act(window, a, ...).
local function atWindow(act)
  return aimed(function(a, _, ...) act(aiming[a.actor], a, ...) end)
end

-- A click on the layer that covers the screen while aiming: shoots at what is under the pointer.
local function shootAt(window, a)
  if not window.live or tonumber(a.value) ~= 0 then return end
  local p = Player[a.actor].getPointerPosition()
  if not p then return end
  local x, z = Layout.onto(Layout.compute(s), p.x, p.z)
  FreeAim.fire({who = a.actor, seat = window.seat, kind = window.shot, cannon = Layout.cannon(s, window.seat), x = x, z = z})
end

-- Destroys everything on the target's board, with a show. Hands, numbers and the board itself stay, and so does what
-- someone is holding. A rewind point is saved first.
local function fireChaos(window, a, kind)
  if window.tab ~= "chaos" or not Chaos.isKind(kind) then return end
  local target, seat = window.target, window.seat
  if not target or target == seat or not s.seats[target] then return tell(a.actor, "Choose a target first.") end
  if chaos then return tell(a.actor, "Wait until the last shot is over.") end
  if rollOff then return tell(a.actor, "Wait until the cannons have rolled for who goes first.") end
  local shooter, name = Player[a.actor].steam_name or a.actor, nameOf(target)
  local started = Mover.alone(function(release)
    tellAll(shooter .. (kind == "orb" and " fires a dark orb at " or " launches a nuke at ") .. name .. "!")
    local x, z = Layout.target(s, target)
    local seats = Layout.compute(s).seats -- nothing moves meanwhile
    local function onBoard(px, pz) return Layout.seatAt(seats, px, pz) == target end
    Chaos.fire({kind = kind, seat = seat, cannon = Layout.cannon(s, seat), x = x, z = z, radius = Layout.MAT_D / 2,
      inside = onBoard,
      things = function()
        Importer.cancel(target)
        local out = {}
        for _, o in ipairs(Mover.looseObjects()) do
          local p = o.getPosition()
          if not o.held_by_color and not o.isDestroyed() and onBoard(p.x, p.z) then out[#out + 1] = o end
        end
        return out
      end,
      alarm = function(n, lit) Alarm.countdown(n, name, lit) end}, release)
  end, function(ok)
    chaos = false
    if not ok then tell(a.actor, "TTS didn't save a rewind point, so nothing was fired. Try again.") end
    Alarm.countdown(nil)
    Chaos.tidy()
    refresh()
  end)
  if not started then return tell(a.actor, "Wait a moment, then try again.") end
  chaos = true
end

local screenActions = {
  aimclose = function(a) aiming[a.actor] = nil end,
  aimtab = atWindow(function(window, _, tab) if CannonPanel.isTab(tab) then window.tab, window.live = tab, false end end),
  aimshot = atWindow(function(window, _, kind) if FreeAim.isKind(kind) then window.shot = kind end end),
  aimlive = atWindow(function(window) window.live = window.tab == "free" and not window.live end),
  aimstop = atWindow(function(window) window.live = false end),
  aimat = atWindow(shootAt),
  aimtarget = atWindow(function(window, _, target) if s.seats[target] and target ~= window.seat then window.target = target end end),
  aimchaos = atWindow(fireChaos),
  aimclearmine = function(a) FreeAim.clear(a.actor) end,
  aimdie = aimed("die"), aimdice = aimed("dice"), aimfire = aimed("fire"), aimclear = aimed("cleardice"),
  countersclose = function(a) countering[a.actor] = nil end,
  forplayer = function(a, i) counterForPlayer(a, CountersPanel.PLAYER[tonumber(i)]) end,
  forcard = function(a, i) counterForCard(a, Marker.MORE[tonumber(i)]) end,
  ownname = function(a) if countering[a.actor] then countering[a.actor].name = Mats.trim(a.value) end end,
  ownplayer = ownCounter(counterForPlayer), owncard = ownCounter(counterForCard), ownword = ownCounter(counterForCard, "word"),
  importclose = function(a) importing[a.actor] = nil end,
  importlink = typed("importlink", function(a) importing[a.actor].link = Mats.trim(a.value) end),
  importback = typed("importback", setBack),
  importtokens = function(a) if importing[a.actor] then importing[a.actor].tokens = tostring(a.value):lower() == "true" end end,
  importgo = function(a) startImport(a) end, importtab = openTab,
  prefind = typed("prefind", findPrebuilt), prego = function(a) if importing[a.actor] then loadPrebuilts(importing[a.actor]) end end,
  preimport = pickPrebuilt, prepage = turnPrebuilts,
  findname = typed("findname", findCard), findgo = function(a) findCard(a, true) end, findpick = pickCard,
  hub = function(a)
    local choice = choosing[a.actor]
    if not choice or not s.seats[choice.seat] or not Roles.board(a.actor, a.host, choice.seat) then return end
    if Mover.moving() then return tell(a.actor, "Wait until the boards stop moving.") end
    s.hideHub = not s.hideHub
    Board.community(Layout.compute(s).hub)
  end,
  changeseat = function(a)
    choosing[a.actor] = nil
    if not s.seats[a.actor] then return tell(a.actor, "Press Stop at the bottom of the screen first.") end
    Seating.change(a)
  end,
  overlay = function(a, way)
    if not choosing[a.actor] then return end
    State.setOverlay(s, choosing[a.actor].seat, way == "on")
    Cardplay.redraw()
  end,
  close = function(a) choosing[a.actor] = nil end,
  tab = function(a, key) if choosing[a.actor] and Picker.isTab(key) then choosing[a.actor].tab = key end end,
  mat = setMat,
  matpage = function(a, way)
    local choice, count = choosing[a.actor], Picker.pageCount()
    if choice then choice.page = ((choice.page or 1) - 1 + (way == "next" and 1 or -1)) % count + 1 end
  end,
  link = function(a)
    local choice, link = choosing[a.actor], Mats.trim(a.value)
    if not choice or link == "" then return end
    linkTries = linkTries + 1
    choice.link = Mats.isLink(link) and link or nil
    if not choice.link then tell(a.actor, "That isn't a web link, so your playmat wasn't changed. It should start with https://") end
  end,
  use = function(a) if choosing[a.actor] and choosing[a.actor].link then setMat(a, choosing[a.actor].link) end end,
  upload = uploadMat,
}
for name, act in pairs(Seating.actions) do screenActions[name] = act end

removeSeat = function(a, colour, automatic)
  if not s.seats[colour] or #s.order < 2 then return end
  local occupant = Player[colour].seated and Player[colour].steam_id
  if occupant and (automatic or not a.host) then return tell(a.actor, "Only the host can remove a seated player.") end
  local function allowed()
    if not Player[colour].seated then return true end
    local h = host()
    return occupant and h and h.steam_id == a.steam and occupant == Player[colour].steam_id
  end
  local name = Player[colour].seated and Player[colour].steam_name or colour
  confirmed(a, not automatic, "Remove " .. name .. "'s seat? Everything on it goes into a bag on the table.", function()
    if not allowed() then return end
    local ready = false
    resize(function(new) if ready and not Player[colour].seated and #new.order > 1 then State.removeSeat(new, colour) end end, function()
      if not s.seats[colour] then Importer.cancel(colour) end -- before anyone can make the seat again
    end, function(go)
      if not allowed() or not s.seats[colour] or #s.order < 2 then return go() end
      ready = true
      Tools.bagSeat(s, colour, name) -- first: if it fails, nothing else has changed
      if s.turn == colour then
        local others = occupied()
        others[colour] = nil
        local nextUp = State.nextTurn(s, others)
        if nextUp then setTurn(nextUp, true) end
      end
      if Player[colour].seated then Player[colour].changeColor("Grey") end
      Wait.frames(go, 5)
    end)
  end)
  removing = false
end

local hostActions = {
  start = startGame,
  settings = function() settingsOpen, removing, turning = turning or not settingsOpen, false, false end,
  setturn = function() settingsOpen, removing, turning = not turning or not settingsOpen, false, true end,
  turn = function(a, colour) setTurn(colour); settingsOpen, turning = false, false end,
  close = function() settingsOpen, removing, turning = false, false, false end,
  back = function() removing = false end,
  remove = removeSeat,
  shape = setShape,
  players = changePlayers,
  startlife = function(a, life) s.startLife = tonumber(life) end,
  alarm = function(a, on) TurnsLogic.setAlarm(s, on == "on", s.alarm.min) end,
  background = function(a, key) View.setBackground(key) end,
  minutes = function(a, by) TurnsLogic.setAlarm(s, s.alarm.on, s.alarm.min + tonumber(by)) end,
  newgame = function(a)
    confirmed(a, true, "Start a new game? Every card, counter and die is taken off the table, also from hands, and life, tax, and damage reset. Seats and playmats stay. Rewind can bring it back.",
      function()
        resize(function(new) catchUp(); State.newGame(new) end, function(ok) if ok then Seating.fresh() end end, function(go) -- after the rewind point is saved
          for colour in pairs(s.seats) do Importer.cancel(colour) end -- or its deck would still arrive
          rollOff, shots, recent = nil, {}, {}
          Mover.clearTable(); Library.reset()
          go()
        end)
      end)
  end,
}

-- On the community board, for everyone with a seat and the Game Master.
local sharedActions = {
  graphs = function(a) graphs[a.actor] = true end,
  graphclose = function(a) graphs[a.actor] = nil end,
  nudge = function(a)
    if not s.turn or a.actor == s.turn or not Player[s.turn].seated then return end
    if Time.time < nextNudge then return tell(a.actor, "A reminder was sent recently.") end
    nextNudge = Time.time + 60
    tell(s.turn, "It's your turn. Please continue when you're ready.")
  end,
  window = function(a, what) if Window.TABS[what] then s.window.show = what end end,
  step = function(a, what) if Window.STEPS[what] then s.window.step = what end end,
  othercounter = function(a) countering[a.actor] = {seat = takerSeat(a.actor), name = "", card = true} end,
  load = function(a, key) -- a pile of shared cards
    Piles.load(key, function(problem)
      if problem then tell(a.actor, problem) end
      refresh()
    end)
  end,
  take = function(a, kind) -- a die for their own mat
    if not Dice.isKind(kind) then return end
    local x, z = Layout.target(s, takerSeat(a.actor))
    spawnObjectData({data = Dice.data(kind, {x + math.random() * 4 - 2, 2.5, z + math.random() * 4 - 2})})
  end,
}
local CANNON = {cannon = true, die = true, dice = true, fire = true, cleardice = true} -- of seatActions
local SHARED = {"mtg-console", "mtg-window", "mtg-shelf", "mtg-dice", "mtg-piles"}

function onPanelAction(a)
  if a.event == "pointer-up" or a.event == "pointer-exit" then holds[a.steam] = nil end
  if a.object.hasTag("mtg-libwindow") then return Library.action(a) end -- cards are dragged there
  if a.event == "pointer-up" or a.event == "pointer-exit" or a.event == "pointer-enter" then return end
  if a.object.hasTag("mtg-cardwindow") then return Cardplay.action(a) end
  local parts = {}
  for part in a.id:gmatch("[^%.]+") do parts[#parts + 1] = part end
  local name = table.remove(parts, 1)
  local colour = a.object.memo
  local onShared = false
  for _, tag in ipairs(SHARED) do onShared = onShared or a.object.hasTag(tag) end
  local onSeat = a.object.hasTag("mtg-seat") or a.object.hasTag("mtg-importer") or a.object.hasTag("mtg-mana")
  if onSeat and seatActions[name] and s.seats[colour] then
    local may = CANNON[name] and Roles.cannon or Roles.board
    if may(a.actor, a.host, colour) then
      seatActions[name](a, colour, parts[1], parts[2], parts[3])
    elseif a.actor == Roles.WATCHER then
      tell(a.actor, "You're watching, so you can't change anything.")
    elseif a.actor == Roles.MASTER then
      tell(a.actor, "The Game Master can't use the cannons.")
    else
      tell(a.actor, "Only " .. colour .. " or the host can change that.")
    end
    refresh()
  elseif (a.object.hasTag("mtg-console") or a.object.hasTag("mtg-settings")) and hostActions[name] then
    if not Roles.console(a.actor, a.host) then return tell(a.actor, "Only the host or the Game Master can use these.") end
    hostActions[name](a, parts[1])
    refresh()
  elseif screenActions[name] and (a.object.hasTag("mtg-join") or a.object.hasTag("mtg-strip") or a.object.hasTag("mtg-picker")
    or a.object.hasTag("mtg-import") or a.object.hasTag("mtg-counters") or a.object.hasTag("mtg-cannonwin")
    or a.object.hasTag("mtg-aimlayer")) then
    screenActions[name](a, parts[1])
    refresh()
  elseif onShared and sharedActions[name] then
    if not Roles.shared(s, a.actor) then return tell(a.actor, "Take a seat first.") end
    sharedActions[name](a, parts[1])
    refresh()
  end
end

function onObjectPickUp(colour, object)
  if object.hasTag(Stock.TAG) then Stock.take(object, function() return Layout.compute(s).hub end) end
  if object.hasTag(Cannon.SHOT) then object.removeTag(Cannon.SHOT) end -- it is theirs now
end

function onObjectLeaveContainer(container, object)
  Refill.left(container, object)
  Piles.left(container, object)
  Cardplay.came(object)
end

-- Cards with controls: see cardplay.lua. The first two are called by the cards' own script.
function onCardReady(t) Cardplay.ready(t.card) end
function onCardAction(a) Cardplay.action(a) end
function onObjectHover(colour, object) Cardplay.hover(colour, object) end
function onObjectEnterZone(zone, object) Cardplay.entered(zone, object) end
function onObjectRotate(object) Wait.frames(function() Cardplay.refresh(object) end, 2) end
function onObjectStateChange(object, old) Cardplay.flipped(object, old) end

function onObjectDrop(colour, object)
  if Dice.isDie(object) then return loadCannon(colour, object) end
  if object.hasTag(Marker.TAG) then return markerDropped(colour, object) end
  if Piles.dropped(object) or object.type ~= "Card" then return end
  Cardplay.dropped(object)
  Wait.condition(function()
    if object.isDestroyed() then return end
    local seat, i, name = Tools.commanderAt(s, object)
    if seat then
      s.seats[seat].cmdr[i] = name
      Tools.stackCommanders(s, seat)
      refreshSeat(seat)
    end
  end, function() return object.isDestroyed() or object.resting end, 5)
end

function tryObjectEnterContainer(container, object)
  local may = Piles.mayEnter(container, object)
  if may == nil then may = Tools.mayMerge(s, container, object) end
  if may then Cardplay.leave(object); Cardplay.leave(container) end -- two cards make a deck
  return may
end

-- Forgets open windows of people who have left their colour.
local function dropLeavers()
  for c in pairs(graphs) do if not Player[c].seated then graphs[c] = nil end end
  local here = {}
  for _, p in ipairs(Player.getPlayers()) do here[p.color] = true end
  for _, colour in ipairs(Kit.VIEWERS) do if not here[colour] then Cardplay.left(colour); Library.left(colour); choosing[colour], importing[colour], countering[colour], aiming[colour] = nil, nil, nil, nil end end
end

local function peopleChanged()
  Wait.frames(function()
    dropLeavers(); Seating.changed(); syncTurns(); refresh()
    for colour in pairs(occupied()) do Avatars.want(Player[colour].steam_id, refresh) end
  end, 2)
end

function onPlayerChangeColor(colour)
  Refill.searching(colour, nil)
  Mover.setSearching(colour, false) -- whoever sat here before may have left mid-search
  peopleChanged()
  Wait.frames(function() -- any sooner and TTS's own camera reset for a new colour wins: see findings
    if s.seats[colour] and Player[colour].seated then View.center(s, Player[colour]) end
  end, 3)
end
function onPlayerConnect(player)
  Seating.joined(player)
  peopleChanged()
end
function onPlayerDisconnect(player)
  Mover.setSearching(player.color, false); Refill.searching(player.color, nil)
  Cardplay.left(player.color); Library.left(player.color)
  choosing[player.color], importing[player.color], countering[player.color], aiming[player.color] = nil, nil, nil, nil
  Seating.left(player)
  peopleChanged()
end

function onObjectSpawn(object)
  if object.hasTag(Frame.TAG) then
    return Wait.frames(function() if not object.isDestroyed() then framed(object) end end, 1)
  end
  if object.type ~= "Card" and object.type ~= "Deck" then return end
  Wait.frames(function() 
    if object.isDestroyed() then return end
    Tools.fitCard(object); Tools.liftImported(s, object); Library.offer(object)
  end, 2)
end

function onObjectSearchStart(object, colour)
  Mover.setSearching(colour, true); Refill.searching(colour, object)
end
function onObjectSearchEnd(object, colour)
  Mover.setSearching(colour, false); Refill.searching(colour, nil)
end

function onSave()
  Seating.mark()
  local saved = State.save(s)
  saved.stamp = {time = Time.time, clock = os.time()}
  return JSON.encode(saved)
end

function onLoad(saved)
  -- Only when needed: setting the table throws away every saved hand zone, and the hands spill out.
  if not tostring(Tables.getTable()):find("None") then Tables.setTable("None") end
  local ok, old = pcall(function() return saved and saved ~= "" and JSON.decode(saved) end)
  if not ok or type(old) ~= "table" then old = nil end
  local stamp, board = old and old.stamp, old and (old.board or 1)
  local rewound = State.isRewind(stamp, Time.time, os.time())
  if old then s = State.load(old); s.stamp = nil end
  local before = nil -- the table as it lies there, if the save is from when the boards were smaller
  if board and board < State.new().board and #s.order > 0 then
    before = Layout.before(s, board)
    State.reslot(s)
  end
  if #s.order == 0 then State.addSeat(s); State.addSeat(s) end
  Mover.recover()
  Ghost.recover()
  allowRewindStore() -- Rewind may have been used during a move or a shot, which hold new points back
  Wait.frames(function() -- after setTable, the new zones are listed a frame later
    for _, o in ipairs(getObjects()) do Tools.fitCard(o); Library.offer(o) end
    if before then
      Mover.carry(before, Upgrade.new(board, not stamp, function(colour) return s.seats[colour].partner end))
    else
      Board.sync(s, true)
    end
    -- A table nobody has played on is a new one, however recently it was saved: a Workshop update loaded right away
    -- looks like a rewind.
    rewound = rewound and (Roles.locked(s) or Mover.gameInProgress())
    Seating.loaded(rewound)
    peopleChanged()
    Wait.time(function()
      if rewound then return end
      for colour in pairs(occupied()) do View.center(s, Player[colour]) end
    end, 1)
  end, 1)
  View.addHotkey(function() return s end)
  View.background()
  View.light()
  Wait.time(tick, 1, -1)
  Wait.time(blinkSkulls, 0.5, -1)
  Cardplay.start()
end

-- A handle for checks from the console and tools. Nothing in the table uses it.
MTG = {State = State, Cardplay = Cardplay, Library = Library, Archidekt = require("mtg.archidekt"), Seats = Seats, Layout = Layout, Board = Board, Mover = Mover, SeatPanel = SeatPanel, TurnsLogic = TurnsLogic, Tools = Tools, Mats = Mats, Frame = Frame, Kit = Kit,
  View = View, Importer = Importer, Prebuilts = Prebuilts, Cards = Cards, Cannon = Cannon, FreeAim = FreeAim, Ghost = Ghost, Chaos = Chaos, Alarm = Alarm, Dice = Dice, Marker = Marker, Stock = Stock, Piles = Piles, Window = Window, Avatars = Avatars, Refill = Refill,
  context = context, refresh = refresh,
  state = function() return s end,
  set = function(next) s = next; Board.sync(s); refresh() end}
