-- The cards on the table that have controls: what was added to each, when its panel shows, and what its buttons do.
-- A card keeps its own state, {facts, x}, as text (see Cards.SCRIPT); x is what was added (see extras.lua), if anything.
local Archidekt = require("mtg.archidekt")
local CardPanel = require("mtg/panels/card") -- new files need slashes in this save: see findings
local CardWindow = require("mtg/panels/cardwindow")
local Cards = require("mtg.cards")
local Extras = require("mtg/extras")
local Facts = require("mtg/facts")
local Importer = require("mtg.importer")
local Kit = require("mtg.panels.kit")
local Layout = require("mtg.layout")
local Marker = require("mtg.marker")
local Mats = require("mtg.mats")
local Mover = require("mtg.mover")
local Piles = require("mtg/piles")
local Roles = require("mtg/roles")
local SeatPanel = require("mtg.panels.seat")
local State = require("mtg.state")
local Cardplay = {}

local CLOSE_AFTER, SWITCH_AFTER, LOOK_EVERY = 0.35, 0.3, 0.1 -- seconds
local getState, tell = nil, nil

local live = {}    -- guid -> {card, facts, x, shown} for every card with controls that isn't in a deck or bag
local open = {}    -- colour -> {guid, away = since when the pointer is elsewhere, list = true for the list of tokens}
local over = {}    -- colour -> guid of the card under their pointer
local windows = {} -- colour -> what they see in their window: {guid, page, turnOnly, and what the pages keep}
local carried = {} -- guid of the side a card was flipped to -> {x = what was added, id = its printing, kind}

function Cardplay.init(get, say) getState, tell = get, say end

local function inHand(card)
  for _, zone in ipairs(card.getZones()) do if zone.type == "Hand" then return true end end
  return false
end

-- Whether the card lies on a board whose player turned the controls off. Boards are looked up once for each moment.
local boards, boardsAt = nil, nil
local function turnedOff(card)
  local s, some = getState(), false
  for _, seat in pairs(s.seats) do some = some or seat.overlay == false end
  if not some then return false end
  if boardsAt ~= Time.time then boards, boardsAt = Layout.compute(s).seats, Time.time end
  local p = card.getPosition()
  local seat = Layout.seatAt(boards, p.x, p.z)
  return seat ~= nil and s.seats[seat] ~= nil and s.seats[seat].overlay == false
end

-- A panel stays while its card is carried over the table. It doesn't appear on one that is on its way
-- somewhere: that may be a hand.
local function mayShow(it)
  if it.card.is_face_down or inHand(it.card) or turnedOff(it.card) then return false end
  return it.shown or (it.card.resting and not it.card.held_by_color)
end

function Cardplay.seatOf(card)
  local p = card.getPosition()
  return Layout.seatAt(Layout.compute(getState()).seats, p.x, p.z)
end

function Cardplay.may(actor, isHost, card)
  local seat = Cardplay.seatOf(card)
  if seat then return Roles.board(actor, isHost, seat), seat end
  return Roles.shared(getState(), actor), nil
end

local function allowed(a, card)
  local may, seat = Cardplay.may(a.actor, a.host, card)
  if not may then tell(a.actor, seat and "Only " .. seat .. " or the host can change that." or "Take a seat first.") end
  return may
end

-- The card with this guid, or nil. One that was just deleted is in live until the next sweep.
local function alive(guid)
  local it = live[guid or ""]
  return it and not it.card.isDestroyed() and it or nil
end

local function viewOf(colour)
  local window, view = windows[colour], {colour = colour}
  local it = live[window.guid]
  for k, v in pairs(window) do view[k] = v end
  view.facts, view.x, view.flips = it.facts, it.x or Extras.new(it.facts), it.card.getStateId() ~= -1
  return view
end

local function closeWindow(colour)
  windows[colour] = nil
  CardWindow.hide(colour)
end

local function closeWindowsOf(guid)
  for _, colour in ipairs(Kit.VIEWERS) do if windows[colour] and windows[colour].guid == guid then closeWindow(colour) end end
end

local function drawWindows(guid)
  for colour, window in pairs(windows) do if window.guid == guid then CardWindow.update(viewOf(colour)) end end
end

local function draw(it)
  local card = it.card
  drawWindows(card.guid)
  it.shown = mayShow(it)
  if not it.shown then return Kit.hide(card.VisualUI, card.guid) end
  local viewers, listing = {}, {}
  for _, colour in ipairs(Kit.VIEWERS) do
    local mine = open[colour]
    if mine and mine.guid == card.guid then
      viewers[#viewers + 1] = colour
      if mine.list then listing[#listing + 1] = colour end
    end
  end
  Kit.show(card.VisualUI, card.guid, CardPanel.document(it.facts, it.x or Extras.new(it.facts), viewers, listing))
end

-- What this card has, or nil if it has no controls.
local function of(card)
  if not card or card.isDestroyed() then return nil end
  return live[card.guid]
end

function Cardplay.read(card)
  local it = of(card)
  if it then return it.facts, it.x or Extras.new(it.facts) end
end

local function save(it) it.card.call("keep", {saved = JSON.encode({facts = it.facts, x = it.x})}) end

-- x: what was added by now, or nil for nothing
function Cardplay.write(card, x)
  local it = of(card)
  if not it then return end
  it.x = x
  save(it)
  draw(it)
end

function Cardplay.refresh(card)
  local it = of(card)
  if it then draw(it) end
end

-- The card's own script has started: it is new, or came out of a deck, or the table was loaded.
function Cardplay.ready(card)
  if not card or card.isDestroyed() then return end
  local ok, saved = pcall(function() return JSON.decode(card.getVar("saved")) end)
  if not ok or type(saved) ~= "table" or type(saved.facts) ~= "table" then return end
  local it = {card = card, facts = saved.facts, x = saved.x}
  live[card.guid] = it
  local from = carried[card.guid]
  carried[card.guid] = nil
  if from then
    it.x = from.x and Extras.carry(from.x, it.facts, from.kind)
    save(it)
    if from.id ~= it.facts.id then return Cardplay.reprint(card, {id = from.id}) end -- the other side was given another printing
  end
  Kit.forget(card.guid) -- TTS may have kept an older panel with the card
  card.VisualUI.setDocument("")
  draw(it)
end

-- A card was flipped to its other side, which is another object to TTS.
function Cardplay.flipped(card, old)
  local before = live[old]
  live[old] = nil
  for _, window in pairs(windows) do if window.guid == old then window.guid = card.guid end end
  if before then carried[card.guid] = {x = before.x, id = before.facts.id, kind = before.facts.kind} end
end

-- Gives a card the picture of another of its printings. It stays where and as it is. Its other side, if it has one,
-- follows when the card is turned to it: see ready. It is a new object then, so not while boards are moving: the
-- mover would unlock the old one. still(): may they do it, also by the time it happens?
function Cardplay.reprint(card, printing, still)
  Mover.whenIdle(function()
    local it = of(card)
    if not it or still and not still() then return end
    it.facts.id = printing.id
    save(it)
    card.setCustomObject({face = Archidekt.picture(printing.id, it.facts.side or "front"), back = card.getCustomObject().back})
    it.card = card.reload() -- its script starts anew, and calls ready
  end)
end

local function clear(it)
  if it.x then it.x = nil; save(it) end
end

-- The turn passes: what was added for the turn ends, wherever the card is.
function Cardplay.endTurn()
  for _, it in pairs(live) do
    if it.x and not it.card.isDestroyed() and Extras.endTurn(it.x) then save(it); draw(it) end
  end
end

local function conceal(it)
  closeWindowsOf(it.card.guid)
  it.shown = false
  Kit.hide(it.card.VisualUI, it.card.guid)
end

-- Takes the panel off and what was added away: the card leaves the table.
function Cardplay.leave(card)
  local it = of(card)
  if not it then return end
  clear(it)
  conceal(it)
end

-- A card came out of a deck or bag, where nothing stays added. Its own script may not have started yet.
function Cardplay.came(card)
  if card.type ~= "Card" then return end
  local function tidy() local it = of(card); if it then clear(it); draw(it) end end
  tidy()
  Wait.frames(tidy, 3)
end

local CLEARS = {grave = true, exile = true, deck = true}
function Cardplay.dropped(card)
  if not of(card) then return end
  Wait.condition(function()
    local it = of(card)
    if not it then return end
    local s, p = getState(), card.getPosition()
    local seats = Layout.compute(s).seats
    local seat = Layout.seatAt(seats, p.x, p.z)
    if seat then
      local lx, lz = Layout.toLocal(seats[seat], p.x, p.z)
      if CLEARS[SeatPanel.spotAt(lx, lz, s.seats[seat].partner)] then clear(it) end
    end
    draw(it)
  end, function() return card.isDestroyed() or card.resting and not card.held_by_color end, 5)
end

-- A hand hides a card at once, but one that is only carried across it keeps what was added.
function Cardplay.entered(zone, card)
  local it = zone.type == "Hand" and of(card)
  if not it then return end
  if not card.held_by_color then return Cardplay.leave(card) end
  conceal(it)
  Wait.condition(function() if of(card) and inHand(card) then Cardplay.leave(card) end end,
    function() return card.isDestroyed() or not card.held_by_color end)
end

-- Pointing

local function close(colour)
  local it = open[colour] and live[open[colour].guid]
  open[colour] = nil
  if it and not it.card.isDestroyed() then draw(it) end
end

local function openFor(colour, it)
  if not it or not it.shown or open[colour] and open[colour].guid == it.card.guid then return end
  if not Cardplay.may(colour, Player[colour].host, it.card) then return end
  close(colour)
  open[colour] = {guid = it.card.guid}
  draw(it)
  if it.facts.parts or not it.facts.id then return end
  Importer.parts(it.facts.id, function(parts) -- its deck was imported without tokens
    local now = of(it.card) -- another printing may have been chosen since
    if not parts or not now then return end
    now.facts.parts = parts
    save(now)
    draw(now)
  end)
end

local function near(colour, it)
  local person = Player[colour]
  local at = person.seated and person.getPointerPosition() or colour == Roles.MASTER and person.getPointerPosition()
  if not at then return false end
  local p = it.card.getPosition()
  return CardPanel.covers({x = p.x, z = p.z, yaw = it.card.getRotation().y, size = it.card.getScale().x}, at.x, at.z)
end

-- object: what is under their pointer now, or nil. A button beside the card isn't part of the card to TTS.
function Cardplay.hover(colour, object)
  local it = object and of(object)
  over[colour] = it and object.guid or nil
  local mine = open[colour]
  if mine then mine.other = nil end
  -- It may only cross this card on its way to a button of the one that is open
  if it and mine and alive(mine.guid) and mine.guid ~= object.guid and near(colour, live[mine.guid]) then mine.other = Time.time return end
  openFor(colour, it)
end

local function watchPointers()
  for _, colour in ipairs(Kit.VIEWERS) do
    local mine = open[colour]
    local it = mine and live[mine.guid]
    if not it or it.card.isDestroyed() or not it.shown then
      open[colour] = nil
      openFor(colour, alive(over[colour])) -- it may have come to rest under the pointer
    elseif mine.other and Time.time - mine.other >= SWITCH_AFTER - 0.01 then
      mine.other = nil
      openFor(colour, alive(over[colour]))
    elseif over[colour] == it.card.guid or near(colour, it) then mine.away = nil
    else
      mine.away = mine.away or Time.time
      if Time.time - mine.away >= CLOSE_AFTER - 0.01 then close(colour) end
    end
  end
end

-- Some changes come without an event, such as a script turning a card over.
local function sweep()
  for guid, it in pairs(live) do
    if it.card.isDestroyed() then live[guid] = nil; closeWindowsOf(guid)
    elseif mayShow(it) ~= (it.shown == true) then draw(it) end
  end
end

-- Someone turned the controls of their board on or off.
function Cardplay.redraw() boardsAt = nil; sweep() end

function Cardplay.start()
  Wait.time(watchPointers, LOOK_EVERY, -1)
  Wait.time(sweep, 0.5, -1)
end

function Cardplay.left(colour)
  close(colour)
  over[colour] = nil
  if windows[colour] then closeWindow(colour) end
end

-- Bringing out what a card makes

-- still(): may they do it, also by the time it happens?
local function stillMay(a, card)
  return function() return Player[a.actor].steam_id == a.steam and not card.isDestroyed() and Cardplay.may(a.actor, Player[a.actor].host, card) end
end

-- The board something new goes to: the one the card lies on; off the boards, the presser's own. Nil, and they are
-- told, if there is none. And still, as above.
local function target(a, card)
  local colour = Cardplay.seatOf(card) or a.actor
  if not getState().seats[colour] then tell(a.actor, "Put the card on a board first.") return nil end
  return colour, stillMay(a, card)
end

function Cardplay.bring(a, card, part, count)
  local colour, still = target(a, card)
  if not colour then return end
  local function done(ok, message) if not ok and message then tell(a.actor, message) end end
  if not part.one then
    return Importer.token(part.id, function(token, problem)
      if not token then return done(false, problem) end
      Importer.place({seat = colour, card = token, count = count, near = card, allowed = still, done = done})
    end)
  end
  Mover.whenIdle(function()
    if not still() or not getState().seats[colour] then return end
    local name = CardPanel.partName(part)
    local where, move, object = Piles.one(part.name)
    if where == "missing" then return done(false, "Load Game status on the community board first: click its place there.") end
    if where == "hand" then return done(false, "Someone has " .. name .. " in their hand.") end
    if where == "table" and Cardplay.seatOf(object) == colour then return done(false, name .. " is already on this mat.") end
    local spots, problem = Importer.spots(colour, 1, card)
    if not spots then return done(false, problem) end
    move(spots[1])
  end)
end

-- Another one like it, beside it: the same printing and side, without what was added.
function Cardplay.copy(a, card)
  if (card.memo or ""):match("^%a+:one:") then return tell(a.actor, "There is only one of this card on the table.") end
  local colour, still = target(a, card)
  if not colour then return end
  Mover.whenIdle(function()
    if not still() or not getState().seats[colour] then return end
    if card.is_face_down then return tell(a.actor, "Turn the card face up first.") end -- the copy would show what it is
    local spots, problem = Importer.spots(colour, 1, card)
    if not spots then return tell(a.actor, problem) end
    spawnObjectData({data = Cards.copy(card.getData(), spots[1])})
  end)
end

-- Boosts every face-up creature (see Extras.creature) on this board that isn't in a marked place such as the commander's. Returns how many.
local function boostAll(colour, dp, dt, turnOnly)
  local s, n = getState(), 0
  local pose = Layout.compute(s).seats[colour]
  for _, it in pairs(live) do
    local card = it.card
    if Extras.creature(it.facts, it.x) and not card.isDestroyed() and not card.is_face_down and not inHand(card) and Cardplay.seatOf(card) == colour then
      local p = card.getPosition()
      local lx, lz = Layout.toLocal(pose, p.x, p.z)
      if not SeatPanel.spotAt(lx, lz, s.seats[colour].partner) then
        local x = it.x or Extras.new(it.facts)
        Extras.boost(x, dp, dt, turnOnly)
        Cardplay.write(card, x)
        n = n + 1
      end
    end
  end
  return n
end

-- Pressing

local function openWindow(a, it)
  local before = windows[a.actor]
  windows[a.actor] = {guid = it.card.guid, turnOnly = before and before.turnOnly}
  CardWindow.update(viewOf(a.actor))
end

local function cost(it, x, i)
  local what = Facts.costs(it.facts.text)[tonumber(i)]
  if what and Extras.can(x, what) then Extras.loyalty(x, Extras.amount(what)) end
  return what
end

-- Puts the printings of this page in someone's window: at once if they are known, or when Scryfall has answered,
-- if they still wait for them then.
local function showPrints(colour)
  local window, at = windows[colour], windows[colour].at
  local function shown() return windows[colour] == window and window.page == "prints" and window.at == at end
  local function show(found, note, failed)
    window.found, window.note, window.failed = found, note, failed
    if alive(window.guid) then CardWindow.update(viewOf(colour)) end
  end
  show(nil, "Looking up the printings...")
  local facts = live[window.guid].facts
  local function look(oracle)
    local batches, lists = CardWindow.batchOf(at, window.total), {}
    local function nextOne()
      local batch = batches[#lists + 1]
      if batch then
        return Importer.printings(oracle, batch, function(list, problem)
          if not shown() then return end
          if not list then return show(nil, problem, true) end
          lists[#lists + 1], window.total = list, list.total
          nextOne()
        end)
      end
      local found = {}
      for i = (at - 1) * CardWindow.NINE + 1, at * CardWindow.NINE do
        local batch = math.ceil(i / CardWindow.BATCH)
        for n, b in ipairs(batches) do if b == batch then found[#found + 1] = lists[n].cards[i - (batch - 1) * CardWindow.BATCH] end end
      end
      show(found)
    end
    nextOne()
  end
  if facts.oracle then return look(facts.oracle) end
  Importer.token(facts.id, function(card, problem)
    if not shown() then return end
    if not card then return show(nil, problem, true) end
    facts.oracle = card.facts.oracle
    look(facts.oracle)
  end)
end

-- Each gets the press, the card, what was added to it, and the rest of the control's name; it may change what was
-- added. Returns true if nothing of that is to be kept, "reloading" if the card isn't there for a moment.
local actions = {
  boost = function(_, _, x, way) local by = way == "up" and 1 or -1; Extras.boost(x, by, by) end,
  word = function(_, _, x, i) if x.words[tonumber(i)] then Extras.word(x, x.words[tonumber(i)]) end end,
  counter = function(a, _, x, i)
    local c, by = x.counters[tonumber(i)], tonumber(a.value)
    if c and (by == 0 or by == 1) then Extras.counter(x, c.name, by == 0 and 1 or -1) end
  end,
  stat = function(a, _, x, which)
    local by = ({[0] = 1, [1] = -1})[tonumber(a.value)]
    if not by then return true end
    if which == "l" then Extras.loyalty(x, by) else Extras.boost(x, which == "p" and by or 0, which == "t" and by or 0) end
  end,
  cost = function(a, it, x, i)
    local what = cost(it, x, i)
    if what and not Extras.amount(what) then openWindow(a, it) return true end -- "−X"
  end,
  tokens = function(a, it)
    local parts, mine = it.facts.parts or {}, open[a.actor]
    if #parts == 1 then Cardplay.bring(a, it.card, parts[1], 1) elseif mine then mine.list = true end
    return true
  end,
  part = function(a, it, _, i)
    local part = (it.facts.parts or {})[tonumber(i)]
    if part then Cardplay.bring(a, it.card, part, 1) end
    return true
  end,
  overlay = function(a, _, x)
    x.hidden = not x.hidden or nil
    if open[a.actor] then open[a.actor].list = nil end
  end,
  back = function(a) if open[a.actor] then open[a.actor].list = nil end; return true end,
  more = function(a, it, _, all)
    openWindow(a, it)
    if all == "list" then windows[a.actor].page = "parts" end
    return true
  end,
}

-- The same for the window's controls, with the window itself last.
local function stepped(which)
  return function(_, _, x, way, _, window)
    local by = way == "up" and 1 or -1
    Extras.boost(x, which ~= "t" and by or 0, which ~= "p" and by or 0, window.turnOnly)
  end
end
local function written(act) -- act(x, text, a)
  return function(a, _, x, _, _, window)
    local id, actor = a.id, a.actor
    act(x, Mats.trim(a.value or ""), a)
    -- A fresh box, so that it can be typed in again. Not at once: the click that left it must reach its button first.
    Wait.time(function() if windows[actor] == window and alive(window.guid) then CardWindow.renew(viewOf(actor), id) end end, 0.3)
  end
end
local function typed(act) -- act(x, number), without a number if the box is empty
  return written(function(x, text)
    local n = text:match("^%-?%d+$") and tonumber(text)
    if n or text == "" then act(x, n or nil) end
  end)
end
local function addCounter(a, x, name)
  if name == "" then return end
  local before = #x.counters
  Extras.counter(x, name, 1)
  if before < Extras.MOST_COUNTERS or #x.counters < before then return end
  for _, c in ipairs(x.counters) do if c.name == State.cut(name, 24) then return end end
  tell(a.actor, "A card can have eight kinds of counters.")
end
local function amount(key)
  return function(_, _, _, way, _, window)
    window[key] = math.max(-99, math.min(99, (window[key] or 1) + (way == "up" and 1 or -1)))
    window.said = nil
    return true
  end
end
local function showRulings(colour, id)
  local window = windows[colour]
  window.rulings, window.note = nil, "Looking up the rulings..."
  Importer.rulings(id, function(list, problem)
    window.rulings, window.note = list, problem
    if windows[colour] == window and window.page == "rulings" and alive(window.guid) then CardWindow.update(viewOf(colour)) end
  end)
end
local windowActions = {
  p = stepped("p"), t = stepped("t"), both = stepped("both"),
  setp = typed(function(x, n) Extras.make(x, "p", n) end), sett = typed(function(x, n) Extras.make(x, "t", n) end),
  setl = typed(function(x, n) if n then Extras.loyalty(x, n - (x.loyalty or 0)) end end),
  turn = function(_, _, _, way, _, window) window.turnOnly = way == "on"; return true end,
  loyal = function(_, _, x, way) Extras.loyalty(x, way == "up" and 1 or -1) end,
  cost = function(_, it, x, i) cost(it, x, i) end,
  part = function(a, it, _, i, n)
    local part = (it.facts.parts or {})[tonumber(i)]
    if part then Cardplay.bring(a, it.card, part, math.min(3, tonumber(n) or 1)) end
    return true
  end,
  word = function(_, _, x, i) if Marker.KEYWORDS[tonumber(i)] then Extras.word(x, Marker.KEYWORDS[tonumber(i)]) end end,
  words = function(_, _, _, which, _, window) window.words = which == "all"; return true end,
  page = function(a, it, _, name, _, window)
    window.page = CardWindow.PAGES[name] and name or nil
    window.said = nil
    if name == "rulings" then showRulings(a.actor, it.facts.id) end
    if name == "prints" then window.at, window.total = 1, nil; showPrints(a.actor) end
    return true
  end,
  prints = function(a, _, _, way, _, window)
    if window.page ~= "prints" then return true end
    if way == "older" and window.at < CardWindow.pageOf(window.total or 0) then window.at = window.at + 1 end
    if way == "newer" and window.at > 1 then window.at = window.at - 1 end
    showPrints(a.actor)
    return true
  end,
  print = function(a, it, _, i, _, window)
    local printing = window.page == "prints" and (window.found or {})[tonumber(i)]
    if printing and printing.id ~= it.facts.id then Cardplay.reprint(it.card, printing, stillMay(a, it.card)) return "reloading" end
    return true
  end,
  back = function(_, _, _, _, _, window) window.page = nil; return true end,
  kind = function(a, _, x, i) addCounter(a, x, CardWindow.KINDS[tonumber(i)] or "") end,
  count = function(_, _, x, i, way)
    local c = x.counters[tonumber(i)]
    if c then Extras.counter(x, c.name, way == "up" and 1 or -1) end
  end,
  own = written(function(x, text, a) addCounter(a, x, text) end),
  hurt = function(_, _, x, way) Extras.damage(x, way == "up" and 1 or -1) end,
  say = written(function(x, text) Extras.note(x, text) end),
  ap = amount("ap"), at = amount("atAll"),
  all = function(a, it, _, _, _, window)
    local colour = Cardplay.seatOf(it.card)
    if not colour then tell(a.actor, "Put the card on a board first.") return true end
    local dp, dt = window.ap or 1, window.atAll or 1
    local n = boostAll(colour, dp, dt, window.turnOnly)
    window.said = n .. (n == 1 and " creature" or " creatures") .. " got " .. CardWindow.signed(dp) .. "/" .. CardWindow.signed(dt) .. "."
    return true
  end,
  copy = function(a, it) Cardplay.copy(a, it.card) return true end,
  flip = function(a, it)
    local card, still = it.card, stillMay(a, it.card)
    local side = card.getStateId()
    if side == -1 then return true end
    Mover.whenIdle(function() if still() then card.setState(side == 1 and 2 or 1) end end) -- a new object: see flipped, and reprint
    return "reloading"
  end,
}

-- A control was pressed, on a card or in someone's window.
function Cardplay.action(a)
  local window = a.object.hasTag("mtg-cardwindow") and windows[a.actor]
  local parts = {}
  for part in a.id:gmatch("[^%.]+") do parts[#parts + 1] = part end
  if parts[1] == "win" then table.remove(parts, 1)
    if not window or a.object.memo ~= a.actor then return end
    if parts[1] == "close" then return closeWindow(a.actor) end
  end
  local it = nil
  if window then it = live[window.guid] else it = of(a.object) end
  local act = (window and windowActions or actions)[parts[1]]
  if not it or it.card.isDestroyed() or not act or not allowed(a, it.card) then return end
  local x = it.x or Extras.new(it.facts)
  local done = act(a, it, x, parts[2], parts[3], window)
  if done == "reloading" then return end
  if done then return draw(it) end
  Cardplay.write(it.card, x)
end

return Cardplay
