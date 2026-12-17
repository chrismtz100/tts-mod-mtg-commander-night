local State = require("mtg.state")
local Layout = require("mtg.layout")
local Clocks = require("mtg.clocks")
local Board = require("mtg.board")
local Mover = require("mtg.mover")
local Tools = require("mtg.tools")
local Kit = require("mtg.panels.kit")
local SeatPanel = require("mtg.panels.seat")
local Console = require("mtg.panels.console")
local Settings = require("mtg.panels.settings")
local LifePanel = require("mtg.panels.life")
local Scores = require("mtg.panels.scores")
local Seats = require("mtg.panels.seats")
local Picker = require("mtg.panels.picker")
local Mats = require("mtg.mats")
local View = require("mtg.view")

local s = State.new()
local flash = false -- flips each second while someone is late
local settingsOpen, removing = false, false -- removing: the panel is asking which seat should go
local collapsed = {} -- colours that folded their scoreboard away
local choosing = {}  -- colour -> {seat, link} while their Board Settings are open
local linkTries = 0  -- links entered so far
local promised = {}  -- seats held for someone who is about to sit down
local choosers = {}  -- steam id -> true while that person's seat window is open
local joining = {}   -- steam id -> true from asking for a new seat until it is settled
local asking = {}    -- people waiting for the host's answer, first come first

Mover.init(function() return s end, function(new) s = new end)

local function occupied()
  local out = {}
  for _, colour in ipairs(getSeatedPlayers()) do if s.seats[colour] then out[colour] = true end end
  return out
end

local function host()
  for _, p in ipairs(Player.getPlayers()) do if p.host then return p end end
end

-- A seat a newcomer can take without touching anyone's board.
local function freeSeat()
  local taken = occupied()
  for colour in pairs(promised) do taken[colour] = true end
  return State.unusedSeat(s, taken, function(colour) return #Mover.cardsAt(colour) > 0 end)
end

local function context()
  local names, h = {}, host()
  for colour in pairs(occupied()) do names[colour] = Player[colour].steam_name end
  local choosingSeat, hasCards, watchers = {}, {}, false
  for _, p in ipairs(Player.getPlayers()) do
    if choosers[p.steam_id] then choosingSeat[p.color] = true end
    if p.color == "Grey" then watchers = true end
  end
  if next(choosingSeat) then -- only then: it looks at every object
    for colour in pairs(s.seats) do hasCards[colour] = not names[colour] and #Mover.cardsAt(colour) > 0 end
  end
  return {names = names, flash = flash, host = h and h.color or "Black", settingsOpen = settingsOpen, removing = removing,
    people = #Player.getPlayers(), collapsed = collapsed, asking = asking[1] and asking[1].name,
    choosingSeat = choosingSeat, hasCards = hasCards, watchers = watchers, promised = promised}
end

local function refreshSeat(colour) SeatPanel.update(s, colour, context()) end

local function refresh()
  local ctx = context()
  for colour in pairs(s.seats) do SeatPanel.update(s, colour, ctx) end
  Console.update(s, ctx)
  Settings.update(s, ctx)
  LifePanel.update(s, ctx)
  Scores.update(s, ctx)
  Seats.update(s, ctx)
  Picker.update(choosing, linkTries, function(c) return s.seats[c] and SeatPanel.ringColour(s, c) end)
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
  -- It also can't hold an empty seat's turn: it would push the turn on to someone else.
  if not s.turn or not here[s.turn] then Turns.enable = false return end
  Turns.type, Turns.order = 2, order
  Turns.enable = true
  if Turns.turn_color ~= s.turn then Turns.turn_color = s.turn end
end

-- Brings the clocks up to this moment. Anything that starts, stops or resets them calls it first.
local lastTime
local function catchUp()
  local now = Time.time
  local passed = now - (lastTime or now)
  lastTime = now
  if not Clocks.advance(s, passed) then return end
  for _, p in ipairs(Player.getPlayers()) do
    if p.color == s.turn then
      p.broadcast("HURRY UP! Your turn has passed " .. s.alarm.min .. (s.alarm.min == 1 and " minute." or " minutes."),
        {r = 1, g = 0.3, b = 0.25})
    end
  end
end

-- The only way a turn changes.
function setTurn(colour)
  if not s.seats[colour] then return end
  catchUp()
  if not s.turn then Clocks.setRunning(s, true) end
  Clocks.startTurn(s, colour, true)
  syncTurns()
  refresh()
  SeatPanel.pulse(colour, SeatPanel.ringColour(s, colour), function() return s.turn == colour end)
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
  board = function(a, c) choosing[a.actor] = {seat = c} end,
  endturn = endTurn,
}

-- Clocks

local function toggleClocks(a)
  catchUp()
  if s.clocks.running then return Clocks.setRunning(s, false) end
  if s.turn then return Clocks.setRunning(s, true) end
  local first = State.nextTurn(s, occupied())
  if first then setTurn(first) else tell(a.actor, "Nobody is sitting at the table yet.") end
end

local function tick()
  catchUp()
  if not s.clocks.running then return end
  flash = Clocks.isLate(s) and not flash
  local ctx = context()
  if s.turn then SeatPanel.update(s, s.turn, ctx) end
  Console.update(s, ctx)
end

-- Table settings

local function resize(change, done, before)
  local old
  Mover.resize(function(new)
    old = Layout.compute(s).seats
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

-- Runs the action, after asking the host first when `ask` is true.
local function confirmed(ask, question, action)
  local h = host()
  if not ask or not h then return action() end
  h.showConfirmDialog(question, action)
end

local function setShape(a, shape)
  if shape == s.shape then return end
  confirmed(Mover.gameInProgress(), "Switch the table's shape? Every board moves with its cards.",
    function() resize(function(new) State.setShape(new, shape) end) end)
end

local function changePlayers(a, by)
  if by == "-1" then
    if #s.order > 1 then removing = true end
    return
  end
  if #s.order >= #State.COLORS then return tell(a.actor, "The table is full at eight players.") end
  confirmed(s.shape == "round" and Mover.gameInProgress(), "Add a seat? Every board moves with its cards.",
    function() resize(function(new) State.addSeat(new) end) end)
end

-- Choosing a seat

-- The person who asked, if they are still where they asked from.
local function findPerson(steam, from)
  for _, p in ipairs(Player.getPlayers()) do
    if p.steam_id == steam and p.color == from then return p end
  end
end

-- The promise outlasts the move to the seat, in case TTS takes a moment to seat them.
local function give(p, colour)
  local steam = p.steam_id
  promised[colour], choosers[steam] = true, nil
  p.changeColor(colour)
  Wait.time(function() promised[colour], joining[steam] = nil, nil end, 1)
end

local function sitAfter(steam, from, colour)
  local p = findPerson(steam, from)
  if p and not occupied()[colour] then return give(p, colour) end
  promised[colour], joining[steam] = nil, nil
end

local function addSeatFor(steam, from)
  local added
  resize(function(new)
    if not findPerson(steam, from) then return end -- they left, or found a seat
    added = State.addSeat(new)
    if added then promised[added] = true end -- the seat is live before the move ends
  end, function(ok)
    if ok and added then
      sitAfter(steam, from, added)
    else
      if added then promised[added] = nil end
      joining[steam] = nil
      local p = findPerson(steam, from)
      if p then p.print("The table couldn't make room just now. Try again in a moment.", {r = 1, g = 0.9, b = 0.6}) end
    end
  end)
end

local function newSeat(a)
  local person = findPerson(a.steam, a.actor)
  if not person or joining[a.steam] then return end
  if #s.order >= #State.COLORS then return person.print("The table is full.", {r = 1, g = 0.9, b = 0.6}) end
  joining[a.steam], choosers[a.steam] = true, nil
  if s.shape == "round" and Mover.gameInProgress() and not a.host then
    asking[#asking + 1] = {steam = a.steam, name = person.steam_name, from = a.actor}
    return person.print("Waiting for the host to let you in.", {r = 1, g = 0.9, b = 0.6})
  end
  addSeatFor(a.steam, a.actor)
end

local function sitAt(a, colour)
  local person = findPerson(a.steam, a.actor)
  if not person or colour == a.actor then return end
  if not s.seats[colour] or promised[colour] or occupied()[colour] then
    return person.print("Someone just took that seat.", {r = 1, g = 0.9, b = 0.6})
  end
  give(person, colour)
end

-- TTS treats all spectators as one, so one of them closing the window closes it for the others.
local function stay(a)
  choosers[a.steam] = nil
  if a.actor == "Grey" then
    for _, p in ipairs(Player.getPlayers()) do if p.color == "Grey" then choosers[p.steam_id] = nil end end
  end
end

local function answer(yes)
  return function(a)
    if not a.host or #asking == 0 then return end
    local who = table.remove(asking, 1)
    if yes then return addSeatFor(who.steam, who.from) end
    joining[who.steam] = nil
    local p = findPerson(who.steam, who.from)
    if p then p.print("The host said not now.", {r = 1, g = 0.9, b = 0.6}) end
  end
end

-- TTS can seat people at colours this table has no seat for. Give them a free seat, or let them watch.
local function seatStrays()
  for _, p in ipairs(Player.getPlayers()) do
    if p.color ~= "Grey" and p.color ~= "Black" and not s.seats[p.color] then
      local seat = freeSeat()
      if seat then give(p, seat) else p.changeColor("Grey") end
    end
  end
end

-- Board Settings

local function setMat(a, mat)
  local choice = choosing[a.actor]
  if not choice then return end
  if s.seats[choice.seat] then s.seats[choice.seat].mat = mat end
  if choice.link then choice.link, linkTries = nil, linkTries + 1 end
end

local function setRing(a, hex)
  if choosing[a.actor] then State.setRing(s, choosing[a.actor].seat, hex) end
end

local function customRing(a)
  local choice, person = choosing[a.actor], findPerson(a.steam, a.actor)
  if not choice or not person or not s.seats[choice.seat] then return end
  person.showColorDialog(Color.fromHex(SeatPanel.ringColour(s, choice.seat)), function(colour)
    State.setRing(s, choice.seat, State.hex(colour)) -- does nothing if the seat has gone
    refresh()
  end)
end

local screenActions = {
  sit = sitAt, newseat = newSeat, stay = stay, letin = answer(true), notnow = answer(false),
  chooseseat = function(a) choosers[a.steam] = true end,
  changeseat = function(a) choosing[a.actor], choosers[a.steam] = nil, true end,
  ring = function(a, i) setRing(a, Picker.COLOURS[tonumber(i)]) end,
  ringreset = function(a) setRing(a, "") end,
  ringcustom = customRing,
  scores = function(a, what) collapsed[a.actor] = what == "hide" or nil end,
  close = function(a) choosing[a.actor] = nil end,
  mat = setMat,
  link = function(a)
    local choice, link = choosing[a.actor], Mats.trim(a.value)
    if not choice or link == "" then return end
    linkTries = linkTries + 1
    choice.link = Mats.isLink(link) and link or nil
    if not choice.link then tell(a.actor, "That isn't a web link, so your playmat wasn't changed. It should start with https://") end
  end,
  use = function(a) if choosing[a.actor] and choosing[a.actor].link then setMat(a, choosing[a.actor].link) end end,
}

local function removeSeat(a, colour)
  if not s.seats[colour] or #s.order < 2 then return end
  local name = Player[colour].seated and Player[colour].steam_name or colour
  confirmed(true, "Remove " .. name .. "'s seat? Everything on it goes into a bag on the table.", function()
    resize(function(new) if #new.order > 1 then State.removeSeat(new, colour) end end, nil, function(go)
      if not s.seats[colour] or #s.order < 2 then return go() end
      Tools.bagSeat(s, colour, name) -- first: if it fails, nothing else has changed
      if s.turn == colour then
        local others = occupied()
        others[colour] = nil
        local nextUp = State.nextTurn(s, others)
        if nextUp then setTurn(nextUp) end
      end
      if Player[colour].seated then Player[colour].changeColor("Grey") end
      Wait.frames(go, 5)
    end)
  end)
  removing = false
end

local hostActions = {
  clocks = toggleClocks,
  settings = function() settingsOpen, removing = not settingsOpen, false end,
  close = function() settingsOpen, removing = false, false end,
  back = function() removing = false end,
  remove = removeSeat,
  shape = setShape,
  players = changePlayers,
  startlife = function(a, life) s.startLife = tonumber(life) end,
  alarm = function(a, on) Clocks.setAlarm(s, on == "on", s.alarm.min) end,
  minutes = function(a, by) Clocks.setAlarm(s, s.alarm.on, s.alarm.min + tonumber(by)) end,
  newgame = function()
    confirmed(true, "Start a new game? Life, tax, damage, commanders and clocks reset. Cards stay where they are.",
      function() catchUp(); State.newGame(s); syncTurns(); refresh() end)
  end,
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
  elseif (a.object.hasTag("mtg-console") or a.object.hasTag("mtg-settings")) and hostActions[name] then
    if not a.host then return tell(a.actor, "Only the host can use these.") end
    hostActions[name](a, parts[1])
    refresh()
  elseif screenActions[name] and (a.object.hasTag("mtg-scores") or a.object.hasTag("mtg-join") or a.object.hasTag("mtg-picker")) then
    screenActions[name](a, parts[1])
    refresh()
  end
end

function onObjectDrop(colour, object)
  if object.type ~= "Card" then return end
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
  return Tools.mayMerge(s, container, object)
end

-- Forgets open Board Settings and seat requests of people who have left their colour.
local function dropLeavers()
  local here = {}
  for _, p in ipairs(Player.getPlayers()) do here[p.color] = true end
  for _, colour in ipairs(Kit.VIEWERS) do if not here[colour] then choosing[colour] = nil end end
  for i = #asking, 1, -1 do
    if not findPerson(asking[i].steam, asking[i].from) then joining[table.remove(asking, i).steam] = nil end
  end
end

local function peopleChanged()
  Wait.frames(function() dropLeavers(); seatStrays(); syncTurns(); refresh() end, 2)
end

function onPlayerChangeColor(colour)
  Mover.setSearching(colour, false) -- whoever sat here before may have left mid-search
  peopleChanged()
  Wait.time(function() -- after TTS's own camera reset for a new colour
    if s.seats[colour] and Player[colour].seated then View.center(s, Player[colour]) end
  end, 0.5)
end
function onPlayerConnect(player)
  choosers[player.steam_id] = true
  peopleChanged()
end
function onPlayerDisconnect(player)
  Mover.setSearching(player.color, false)
  choosing[player.color] = nil
  for i = #asking, 1, -1 do if asking[i].steam == player.steam_id then table.remove(asking, i) end end
  joining[player.steam_id], choosers[player.steam_id] = nil, nil
  peopleChanged()
end

function onObjectSpawn(object)
  if object.type ~= "Card" and object.type ~= "Deck" then return end
  Wait.frames(function() if not object.isDestroyed() then Tools.liftImported(s, object) end end, 2)
end

function onObjectSearchStart(object, colour) Mover.setSearching(colour, true) end
function onObjectSearchEnd(object, colour) Mover.setSearching(colour, false) end

function onSave()
  local saved = State.save(s)
  saved.stamp = {time = Time.time, clock = os.time()}
  return JSON.encode(saved)
end

function onLoad(saved)
  -- Only when needed: setting the table throws away every saved hand zone, and the hands spill out.
  if not tostring(Tables.getTable()):find("None") then Tables.setTable("None") end
  local ok, old = pcall(function() return saved and saved ~= "" and JSON.decode(saved) end)
  if not ok or type(old) ~= "table" then old = nil end
  local stamp = old and old.stamp
  local rewound = State.isRewind(stamp, Time.time, os.time())
  if old then s = State.load(old); s.stamp = nil end
  if #s.order == 0 then State.addSeat(s); State.addSeat(s) end
  Mover.recover()
  Wait.frames(function() -- after setTable, the new zones are listed a frame later
    Board.sync(s, true)
    if old and not stamp then Tools.moveOldCommanders(s) end
    if not rewound then
      for _, p in ipairs(Player.getPlayers()) do choosers[p.steam_id] = true end
    end
    peopleChanged()
    Wait.time(function()
      if rewound then return end
      for colour in pairs(occupied()) do View.center(s, Player[colour]) end
    end, 1)
  end, 1)
  View.addHotkey(function() return s end)
  View.background()
  Wait.time(tick, 1, -1)
end

-- A handle for checks from the console and tools. Nothing in the table uses it.
MTG = {State = State, Layout = Layout, Board = Board, Mover = Mover, SeatPanel = SeatPanel, Clocks = Clocks, Tools = Tools, Mats = Mats, Kit = Kit,
  context = context, refresh = refresh,
  state = function() return s end,
  set = function(next) s = next; Board.sync(s); refresh() end}
