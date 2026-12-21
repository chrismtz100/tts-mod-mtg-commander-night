-- What the rules let you do with a pile: Scry, Surveil, Mill and Look are in the right-click menu of every deck on the table,
-- also one of two cards. And the opening hand, from the pile on the Deck spot: Draw 7, Keep and Mulligan, buttons on the board.
-- A pile on a board is its player's: only they and the Game Master may look at its cards. Any other pile is everyone's who plays.
-- Taking a card out and putting it in elsewhere is done within one frame, so nobody sees a card move.
local Archidekt = require("mtg.archidekt")
local Board = require("mtg.board")
local Cardplay = require("mtg/cardplay") -- new files need slashes in this save: see findings
local Kit = require("mtg.panels.kit")
local Layout = require("mtg.layout")
local LibraryPanel = require("mtg/panels/library")
local Mover = require("mtg.mover")
local Refill = require("mtg.refill")
local Roles = require("mtg/roles")
local SeatPanel = require("mtg.panels.seat")
local State = require("mtg.state")
local Library = {}

local HAND, MOST, MOST_SEEN = State.HAND, 99, LibraryPanel.MOST_SEEN
local NUMBERS = 5 -- in the menu, and then X
local getState, tell, tellAll, nameOf, refresh = nil, nil, nil, nil, nil

local flying = 0 -- cards in the air: see "Moving cards"
local whereIs = nil -- see "Who may do what"
local windows = {} -- colour -> what they see in their window: {pile, mode, cards = {{name, picture, to}}, names}; with Keep: {seat, mode, cards, bottom}

function Library.init(by) getState, tell, tellAll, nameOf, refresh = by.state, by.tell, by.tellAll, by.nameOf, by.refresh end

-- The piles

-- The highest card or deck on this spot of a board: "deck" or "grave". things: what is on the table, if that is known.
function Library.pile(seat, spot, things)
  local pose, found = Layout.compute(getState()).seats[seat], nil
  if not pose then return nil end
  for _, o in ipairs(things or Mover.looseObjects()) do
    if (o.type == "Card" or o.type == "Deck") and not o.isDestroyed() then
      local p = o.getPosition()
      local lx, lz = Layout.toLocal(pose, p.x, p.z)
      if SeatPanel.spotAt(lx, lz) == spot and (not found or p.y > found.getPosition().y) then found = o end
    end
  end
  return found
end

local function size(pile) return not pile and 0 or pile.type == "Deck" and #pile.getObjects() or 1 end

-- Why this pile can't be used now, or nil.
local function problem(pile)
  if pile.isDestroyed() then return "That pile is gone." end
  if flying > 0 then return "Wait a moment: cards are still moving." end
  if not Refill.ready(pile) then return "Someone is holding or searching that pile. Try again in a moment." end
end

-- "Island\nBasic Land" is called Island.
local function short(name) return (name or ""):match("^[^\n]+") or "A card" end

local function pictureOf(facts) return facts and facts.id and Archidekt.picture(facts.id, facts.side or "front") or nil end
local function factsIn(saved)
  if not saved or saved == "" then return nil end
  local ok, kept = pcall(function() return JSON.decode(saved) end)
  return ok and type(kept) == "table" and type(kept.facts) == "table" and kept.facts or nil
end

-- A card that didn't come from this table's importer: its own picture, if that isn't one of many on a sheet.
local function plainPicture(data)
  for _, sheet in pairs(data and data.CustomDeck or {}) do
    if sheet.NumWidth == 1 and sheet.NumHeight == 1 and (sheet.FaceURL or ""):find("^https?://") then return sheet.FaceURL end
  end
end

-- Where TTS lists the card that is i-th from the top, from 1: a face-down deck from the top, a face-up one from the bottom.
local function listed(pile, total, i) return pile.is_face_down and i or total + 1 - i end

-- The top n cards, as {name, picture}.
local function top(pile, n)
  if pile.type ~= "Deck" then return {{name = short(pile.getName()), picture = pictureOf(Cardplay.read(pile)) or plainPicture(pile.getData())}} end
  local out, data, list = {}, nil, pile.getObjects()
  for i = 1, math.min(n, #list) do
    local k = listed(pile, #list, i)
    out[i] = {name = short(list[k].nickname), picture = pictureOf(factsIn(list[k].lua_script_state))}
    if not out[i].picture then
      data = data or pile.getData()
      out[i].picture = plainPicture((data.ContainedObjects or {})[k])
    end
  end
  return out
end

-- To see whether the deck is still as it was: its names, in order.
local function names(pile)
  if pile.type ~= "Deck" then return short(pile.getName()) end
  local out = {}
  for i, c in ipairs(pile.getObjects()) do out[i] = (c.nickname or "") .. "|" .. (c.guid or "") end
  return table.concat(out, "\n")
end

-- Moving cards so that everyone sees them go. A card in the air is locked: else it falls, and joins a deck it falls on
-- by itself. Before it goes into a pile it is let go of again, or TTS won't put it in.

local STEP, PAUSE, ABOVE = 0.08, 0.35, 3 -- seconds between cards that set off, seconds in the air before they go on; inches high

local function lift(card) card.locked = true; flying = flying + 1 end

-- When it has arrived, or after a while anyway: andThen().
local function arrive(card, andThen)
  Wait.condition(andThen, function() return card.isDestroyed() or not card.isSmoothMoving() end, 3, andThen)
end

-- A place for cards: {pile, at, turn, down}. pile changes as cards go in, and can be a new object by then, whose own
-- is_face_down can be out of date: down says whether it is face down. at and turn: where a first card lies, and how.
local function into(place, card, where)
  card.locked, flying = false, flying - 1
  if card.isDestroyed() then return end
  local p = place.pile
  if not p or p.isDestroyed() then
    card.setPosition(place.at); card.setRotation(place.turn)
    place.pile = card
  elseif p.type == "Deck" then
    p.putObject(card, (where == "top") == place.down and 0 or #p.getObjects())
  elseif where == "top" then -- what is put on a loose card goes on top, and the two make a new deck
    place.pile = p.putObject(card) or p
  else
    card.setPosition(place.at); card.setRotation(place.turn)
    place.pile = card.putObject(p) or p
  end
end

-- Takes the top card of a pile into the air, to fly to at. source: {pile, down}, as for a place.
local function takeTop(source, at, turn)
  local p, card = source.pile, nil
  if not p or p.isDestroyed() then return nil end
  if p.type == "Deck" then
    local n = #p.getObjects()
    card = p.takeObject({index = source.down and 0 or n - 1, position = at, rotation = turn, smooth = true})
    source.pile = p.remainder or (n > 1 and p or nil)
  else
    card, source.pile = p, nil
    card.setPositionSmooth(at, false, false)
    if turn then card.setRotationSmooth(turn, false, false) end
  end
  if card then lift(card) end
  return card
end

-- Sends cards that are in the air into a place: list = {{card, "top" or "bottom"}}. They set off one after another, and each
-- goes in once it is there, in this order. done(): when they all are.
local function land(place, list, done)
  for i, step in ipairs(list) do
    Wait.time(function()
      if step[1].isDestroyed() then return end
      step[1].setPositionSmooth({place.at[1], place.at[2] + (step[2] == "top" and 1.2 or 0.4), place.at[3]}, false, false)
      step[1].setRotationSmooth(place.turn, false, false)
    end, (i - 1) * STEP)
  end
  local function put(i)
    local step = list[i]
    if not step then return done and done() end
    arrive(step[1], function() into(place, step[1], step[2]); put(i + 1) end)
  end
  Wait.time(function() put(1) end, STEP)
end

-- The graveyard of a seat, as a place for cards.
local function graveOf(seat)
  local pose, spot = Layout.compute(getState()).seats[seat], SeatPanel.SPOTS.grave
  local x, z = Layout.toWorld(pose, spot.lx, spot.lz)
  local pile = Library.pile(seat, "grave")
  local at = pile and pile.getPosition() or {x = x, y = Board.SURFACE_Y + 0.1, z = z}
  return {pile = pile, at = {at.x, at.y, at.z}, turn = {0, (pose.yaw + 180) % 360, 0}, down = false}
end

local function placeOf(pile)
  local p, r = pile.getPosition(), pile.getRotation()
  return {pile = pile, at = {p.x, p.y, p.z}, turn = {r.x, r.y, r.z}, down = pile.is_face_down}
end

-- Where the k-th card shown lies in the air: in a row from beside the pile, toward the middle of its board.
local function shown(at, k)
  local owner, gap = whereIs({getPosition = function() return {x = at[1], z = at[3]} end}), 2.6
  if not owner then return {at[1] - k * gap, Board.SURFACE_Y + ABOVE, at[3]} end
  local pose = Layout.compute(getState()).seats[owner]
  local lx, lz = Layout.toLocal(pose, at[1], at[3])
  local x, z = Layout.toWorld(pose, lx - (lx >= 0 and 1 or -1) * k * gap, lz)
  return {x, Board.SURFACE_Y + ABOVE, z}
end

local function deal(seat, pile, n)
  if n < 1 then return end
  if pile.type == "Deck" then pile.deal(math.min(n, size(pile)), seat) else pile.deal(1, seat) end
end

-- Who may do what

-- What lies under this pile: whose board, and which spot of it ("deck", "grave"), if any.
function whereIs(pile)
  local seats, p = Layout.compute(getState()).seats, pile.getPosition()
  local owner = Layout.seatAt(seats, p.x, p.z)
  if not owner then return nil, nil end
  return owner, SeatPanel.spotAt(Layout.toLocal(seats[owner], p.x, p.z))
end

-- May they use this pile? looking: do they see its cards? Says why not.
local function may(a, pile, looking)
  local owner, why = whereIs(pile), nil
  if a.actor == Roles.WATCHER then why = "You're watching, so you can't change anything."
  elseif not owner then why = not Roles.shared(getState(), a.actor) and "Take a seat first." or nil
  elseif looking and a.actor ~= owner and a.actor ~= Roles.MASTER then why = "Only " .. owner .. " can look at those cards."
  elseif not Roles.board(a.actor, a.host, owner) then why = "Only " .. owner .. " or the host can change that." end
  if why then tell(a.actor, why) end
  return why == nil
end

-- Whose graveyard and hand the cards of this pile go to: those of the board it is on, else those of who asks.
local function seatFor(a, pile) return whereIs(pile) or getState().seats[a.actor] and a.actor or nil end

-- Does it once no board is moving: act(). Says why if the pile can't be used.
local function with(a, pile, act)
  Mover.whenIdle(function()
    local why = problem(pile)
    if why then return tell(a.actor, why) end
    act()
    refresh()
  end)
end

local function cards(n) return n == 1 and "a card" or n .. " cards" end
local CALLED = {deck = "library", grave = "graveyard", exile = "exile pile"}
local function whose(a, pile)
  local owner, spot = whereIs(pile)
  if not CALLED[spot or ""] then return "a pile" end
  return (a.actor == owner and "their " or nameOf(owner) .. "'s ") .. CALLED[spot]
end

-- The window

local function draw(colour)
  local o, window = Board.libraryWindow(colour), windows[colour]
  if not o then return end
  if not window then return Kit.hide(o.VisualUI, o.guid) end
  local d = LibraryPanel.window({colour = colour, mode = window.mode, cards = window.cards, bottom = window.bottom, homeless = window.homeless,
    zoom = window.zoom, held = window.held, over = window.over})
  window.scale, d.scale = d.scale, nil -- not part of the document
  Kit.scale(d, window.scale)
  Kit.show(o.VisualUI, o.guid, d, {space = "screen-fit", anchor = "center", width = d.nodes.root.style.width, height = d.nodes.root.style.height})
end

local function close(colour)
  windows[colour] = nil
  draw(colour)
end

local VERB = {scry = "scries ", surveil = "surveils "}
local ON_GRAVE = "That pile is the graveyard already."
local NO_GRAVE = "Put the pile on someone's board first, so it's clear whose graveyard to use."

-- Says why its cards can't go to a graveyard, if so.
local function noGrave(a, pile)
  local _, spot = whereIs(pile)
  local why = spot == "grave" and ON_GRAVE or not seatFor(a, pile) and NO_GRAVE or nil
  if why then tell(a.actor, why) end
  return why ~= nil
end

-- Shows someone the top n cards, to choose where each goes. mode: see LibraryPanel.MODES.
local function look(a, pile, mode, n)
  if not may(a, pile, true) or mode == "surveil" and noGrave(a, pile) then return end
  if n > MOST_SEEN then tell(a.actor, "You can look at " .. MOST_SEEN .. " cards at once.") end
  n = math.min(n, MOST_SEEN, size(pile))
  local window = {pile = pile, mode = mode, cards = top(pile, n), names = names(pile), homeless = not seatFor(a, pile)}
  windows[a.actor] = window
  for i, card in ipairs(window.cards) do card.to, card.key, card.was = "top", i, i end -- was: its place in the pile
  local what = mode == "look" and "looks at the top " .. (n == 1 and "card" or n .. " cards") .. " of " .. whose(a, pile) or VERB[mode] .. n
  if mode ~= "look" and whose(a, pile) ~= "their library" then what = what .. " with " .. whose(a, pile) end
  tellAll(nameOf(a.actor) .. " " .. what .. ".")
  draw(a.actor)
end

local PLACES = {{"top", "on top"}, {"bottom", "on the bottom"}, {"grave", "in the graveyard"}, {"hand", "in hand"}}

-- Puts the cards where they were sent.
local function settle(a, window)
  local pile = window.pile
  with(a, pile, function()
    if not may(a, pile, true) then return close(a.actor) end
    if names(pile) ~= window.names then
      close(a.actor)
      return tell(a.actor, "The pile has changed since you looked, so nothing was moved. Look again.")
    end
    local to, seat = {top = {}, bottom = {}, grave = {}, hand = {}}, seatFor(a, pile)
    for i, card in ipairs(window.cards) do table.insert(to[card.to], card.was or i) end
    if #to.top + #to.bottom + #to.grave + #to.hand ~= #window.cards then return close(a.actor) end
    if #to.grave > 0 and noGrave(a, pile) then return end
    if #to.hand > 0 and not seat then return end
    close(a.actor)
    local said = {}
    for _, p in ipairs(PLACES) do if #to[p[1]] > 0 then said[#said + 1] = #to[p[1]] .. " " .. p[2] end end
    tellAll(nameOf(a.actor) .. " put " .. table.concat(said, ", ") .. ".")
    -- They all rise from the pile into a row and stay there a moment. Then each goes where it was sent: the first for the
    -- top goes in last.
    local home, source, up = placeOf(pile), {pile = pile, down = pile.is_face_down}, {}
    for k = 1, #window.cards do up[k] = takeTop(source, shown(home.at, k)) end
    home.pile = source.pile
    Wait.time(function()
      local back, grave = {}, {}
      for _, i in ipairs(to.bottom) do back[#back + 1] = {up[i], "bottom"} end
      for k = #to.top, 1, -1 do back[#back + 1] = {up[to.top[k]], "top"} end
      for _, i in ipairs(to.grave) do grave[#grave + 1] = {up[i], "top"} end
      for _, i in ipairs(to.hand) do
        flying = flying - 1
        if not up[i].isDestroyed() then up[i].locked = false; up[i].deal(1, seat) end
      end
      land(home, back)
      if #grave > 0 then land(graveOf(seat), grave) end
    end, 0.75 + PAUSE)
  end)
end

local function mill(a, pile, n)
  if not may(a, pile) or noGrave(a, pile) then return end
  local seat, from = seatFor(a, pile), whose(a, pile)
  local _, spot = whereIs(pile)
  local place, source, list, steps = graveOf(seat), {pile = pile, down = pile.is_face_down}, {}, {}
  local p = pile.getPosition()
  for k = 1, math.min(n, size(pile)) do
    local card = takeTop(source, {p.x, Board.SURFACE_Y + ABOVE, p.z}, place.turn)
    if not card then break end
    list[k], steps[k] = short(card.getName()), {card, "top"}
  end
  Wait.time(function() land(place, steps) end, 0.4)
  tellAll(nameOf(seat) .. " mills " .. cards(#list) .. (spot == "deck" and "" or " from " .. from) .. (#list <= 10 and ": " .. table.concat(list, ", ") or "") .. ".")
end

-- The menu

local TOOLS = {
  {"Scry", "crystal-ball", "Scry how many?", function(a, pile, n) look(a, pile, "scry", n) end},
  {"Surveil", "grave-stone", "Surveil how many?", function(a, pile, n) look(a, pile, "surveil", n) end},
  {"Mill", "arrow-down-bold-box-outline", "Mill how many?", mill},
  {"Look", "eye-outline", "Look at how many from the top?", function(a, pile, n) look(a, pile, "look", n) end},
}

local function use(tool, colour, pile, n)
  local person = Player[colour]
  local a, steam = {actor = colour, host = person.host}, person.steam_id
  local function go(many) with(a, pile, function() tool[4](a, pile, many) end) end
  if n then return go(n) end
  person.showInputDialog(tool[3], "", function(text) -- X: whoever has changed places by the time they answer can't go on
    local many = tonumber((tostring(text or ""):match("%d+")))
    if not many or many < 1 then return tell(colour, "Type a number of 1 or more.") end
    if Player[colour].steam_id == steam then go(math.min(MOST, many)) end
  end)
end

-- Gives a deck its tools. Not a pile that refills itself: tokens, and those on the community board.
function Library.offer(pile)
  if pile.type ~= "Deck" or pile.isDestroyed() or Refill.keeps(pile) then return end
  for _, tool in ipairs(TOOLS) do
    local numbers = {}
    for i = 1, NUMBERS do numbers[i] = {label = tostring(i), callback = function(colour, _, object) use(tool, colour, object, i) end} end
    numbers[#numbers + 1] = {label = "X", callback = function(colour, _, object) use(tool, colour, object) end}
    pile.addContextMenuItem({label = tool[1], icon = tool[2], children = numbers})
  end
end

-- The opening hand. seat.opening is "new" until Draw 7, "open" until Keep, then "kept". The first mulligan is free.

-- Does it with the pile on this seat's Deck spot: act(pile).
local function withDeck(a, seat, act)
  Mover.whenIdle(function()
    local pile = getState().seats[seat] and Library.pile(seat, "deck")
    if not pile then return tell(a.actor, "Put your deck on the Deck spot first.") end
    if not pile.is_face_down then return tell(a.actor, "Turn your deck face down first.") end
    with(a, pile, function() act(pile) end)
  end)
end

-- Cards of a hand fly to the bottom of a deck, face down. done(the deck): when they are all in.
local function intoDeck(pile, hand, done)
  local home, steps = placeOf(pile), {}
  for k, card in ipairs(hand) do
    card.setRotation(home.turn) -- while it is in the hand, where nobody else sees it
    lift(card)
    steps[k] = {card, "bottom"}
  end
  land(home, steps, done and function() if home.pile and not home.pile.isDestroyed() then done(home.pile) end end)
end

local function handOf(colour)
  local out = {}
  for _, o in ipairs(Player[colour].getHandObjects(1)) do if o.type == "Card" and not o.isDestroyed() then out[#out + 1] = o end end
  return out
end

local function keeps(seat, n)
  local tries = getState().seats[seat].mulligans
  getState().seats[seat].opening = "kept"
  tellAll(nameOf(seat) .. " keeps " .. cards(n) .. (tries > 0 and " after " .. tries .. (tries == 1 and " mulligan" or " mulligans") or "") .. ".")
end

local openings = {
  draw = function(a, colour)
    withDeck(a, colour, function(pile)
      local seat = getState().seats[colour]
      if seat.opening ~= "new" then return end
      deal(colour, pile, HAND - #handOf(colour))
      seat.opening, seat.mulligans = "open", 0
    end)
  end,
  mulligan = function(a, colour)
    withDeck(a, colour, function(pile)
      local seat, hand = getState().seats[colour], handOf(colour)
      if seat.opening ~= "open" then return end
      if pile.type ~= "Deck" then return tell(a.actor, "There aren't enough cards in that deck.") end
      for _, card in ipairs(hand) do if card.held_by_color then return tell(a.actor, "Let go of the card first.") end end
      for c, window in pairs(windows) do if window.seat == colour then close(c) end end
      seat.mulligans = seat.mulligans + 1
      intoDeck(pile, hand, function(now) now.shuffle(); deal(colour, now, HAND) end)
      tellAll(nameOf(colour) .. " takes a mulligan" .. (seat.mulligans == 1 and " (the first is free)." or " and will keep " .. cards(HAND - State.owed(seat)) .. "."))
    end)
  end,
  keep = function(a, colour)
    local seat, hand = getState().seats[colour], handOf(colour)
    if seat.opening ~= "open" then return end
    local back = math.min(State.owed(seat), #hand)
    if back == 0 then return keeps(colour, #hand) end
    if a.actor ~= colour and a.actor ~= Roles.MASTER then return tell(a.actor, "Only " .. colour .. " can look at those cards.") end
    local list = {}
    for i, card in ipairs(hand) do
      list[i] = {name = short(card.getName()), picture = pictureOf(Cardplay.read(card)) or plainPicture(card.getData()), to = "hand", guid = card.guid, key = i}
    end
    windows[a.actor] = {seat = colour, mode = "keep", cards = list, bottom = back}
    draw(a.actor)
  end,
}

-- Puts the chosen cards of a hand on the bottom.
local function settleHand(a, window)
  withDeck(a, window.seat, function(pile)
    if getState().seats[window.seat].opening ~= "open" then return close(a.actor) end
    local held, back = {}, {}
    for _, card in ipairs(handOf(window.seat)) do held[card.guid] = card end
    for _, card in ipairs(window.cards) do
      if card.to == "bottom" then
        if not held[card.guid] or held[card.guid].held_by_color then
          close(a.actor)
          return tell(a.actor, "Your hand has changed, so nothing was moved. Press Keep again.")
        end
        back[#back + 1] = held[card.guid]
      end
    end
    if #back ~= window.bottom then return end
    if pile.type ~= "Deck" then return tell(a.actor, "There aren't enough cards in that deck.") end
    local kept = #handOf(window.seat) - #back
    intoDeck(pile, back)
    close(a.actor)
    keeps(window.seat, kept)
  end)
end

-- Pressing

-- The opening hand's buttons on the board.
function Library.opening(a, seat, what) if openings[what] then openings[what](a, seat) end end

-- Moves cards to a zone, keeping their order: before the card with this key, or last in the zone.
local function moveTo(window, moving, zone, before)
  local going, rest = {}, {}
  for _, card in ipairs(window.cards) do
    if moving[card.key] then going[#going + 1] = card else rest[#rest + 1] = card end
  end
  if #going == 0 or before and moving[before] then return end
  local at = #rest + 1
  for i, card in ipairs(rest) do
    if before and card.key == before then at = i; break end
    if not before and card.to == zone then at = i + 1 end
  end
  for k, card in ipairs(going) do card.to = zone; table.insert(rest, at + k - 1, card) end
  window.cards = rest
end

local function keyed(window, key)
  for _, card in ipairs(window.cards) do if card.key == key then return card end end
end

local function isZone(window, zone)
  for _, z in ipairs(LibraryPanel.zones(window)) do if z == zone then return true end end
  return false
end

-- A drag ends on a card or a zone: what was held goes there. The cards selected go along if it was one of them.
local function drop(window, target)
  local held = keyed(window, window.held)
  window.held, window.over, window.edge = nil, nil, nil
  if not held then return end
  local moving = {[held.key] = true}
  if held.picked then
    for _, card in ipairs(window.cards) do if card.picked then moving[card.key] = true end end
  end
  local before = target.card and keyed(window, target.card)
  if before and before.key == held.key then held.picked = not held.picked or nil; return end -- a click
  moveTo(window, moving, before and before.to or target.zone, before and before.key)
  if held.picked then for _, card in ipairs(window.cards) do card.picked = nil end end
end

local function button(a) return tonumber(a.value) or 0 end

-- Scrolling a zone while a card is held at its edge. TTS doesn't say how far a zone is scrolled, so window.scrolled
-- (zone -> how far) is what was asked last. The mouse reaches an edge over the cards that show there, so the last card
-- it went over tells how far it is better, if the zone was scrolled by hand since.
local EVERY = 0.15 -- seconds between steps
local STEP = math.floor(LibraryPanel.PITCH / 3)

local function scrollOn(colour, window)
  if window.scrolling then return end
  window.scrolling = true
  local sent = nil
  local function step()
    local edge = windows[colour] == window and window.held and window.edge
    local o = Board.libraryWindow(colour)
    if not edge or not o then window.scrolling = nil; return end
    window.scrolled = window.scrolled or {}
    local at = window.scrolled[edge.zone] or 0
    local y = math.max(0, math.min(LibraryPanel.room(window, edge.zone), at + edge.way * STEP))
    window.scrolled[edge.zone] = y
    if y ~= sent then o.VisualUI.scrollTo("scroll." .. edge.zone, 0, y * (window.scale or 1), {player_color = colour}); sent = y end
    Wait.time(step, EVERY)
  end
  step()
end
local QUIET = "quiet" -- nothing changed: the window needn't be looked at again

local inWindow = {
  close = function(a) if a.event then return QUIET end close(a.actor) end,
  -- lib.card.<key>: pressed, let go of, or the mouse went over it or off it.
  card = function(a, window, key)
    local card = keyed(window, tonumber(key))
    if not card then return QUIET end
    if a.event == "pointer-enter" then window.last = {zone = card.to, y = LibraryPanel.depth(window, card.key)} end
    if a.event == "pointer-down" then
      if button(a) == 1 then window.zoom = card.key elseif button(a) == 0 then window.held, window.over = card.key, nil end
    elseif a.event == "pointer-up" then
      if button(a) ~= 0 or not window.held then return QUIET end
      -- TTS tells the card that was pressed, not what is under the mouse: that is where the mouse went last.
      drop(window, card.key == window.held and window.over or {card = card.key})
    elseif not window.held then
      return QUIET
    elseif a.event == "pointer-enter" then
      window.over = {card = card.key}
    elseif a.event == "pointer-exit" and window.over and window.over.card == card.key then
      window.over = {zone = card.to} -- back onto its zone, which the card is in
    else
      return QUIET
    end
  end,
  -- The cards are in their zone, so the mouse going onto a card is in both, and a card's release is the zone's too.
  zone = function(a, window, zone)
    if not isZone(window, zone) or not window.held then return QUIET end
    local over = window.over
    local onCard = over and over.card and (keyed(window, over.card) or {}).to == zone
    if a.event == "pointer-up" then
      if button(a) ~= 0 or not over then return QUIET end -- with nowhere to go it is a click, which the card has
      drop(window, over)
    elseif a.event == "pointer-enter" and not onCard then
      window.over = {zone = zone}
    elseif a.event == "pointer-exit" and over and (over.zone == zone or onCard) then
      window.over = nil
    else
      return QUIET
    end
  end,
  bring = function(a, window, zone)
    if a.event or not isZone(window, zone) then return QUIET end
    local moving = {}
    for _, card in ipairs(window.cards) do if card.picked and (window.mode ~= "scry" or card.to ~= zone) then moving[card.key] = true end end
    if not next(moving) then return QUIET end
    moveTo(window, moving, zone)
    for _, card in ipairs(window.cards) do card.picked = nil end
  end,
  -- lib.random.<zone>: the cards of a zone in a random order.
  random = function(a, window, zone)
    if a.event or not isZone(window, zone) or not (LibraryPanel.MODES[window.mode] or {}).randomize then return QUIET end
    local at, cards = {}, {}
    for i, card in ipairs(window.cards) do if card.to == zone then at[#at + 1], cards[#cards + 1] = i, card end end
    for i = #cards, 2, -1 do local j = math.random(i); cards[i], cards[j] = cards[j], cards[i] end
    for k, i in ipairs(at) do window.cards[i] = cards[k] end
  end,
  all = function(a, window) if a.event then return QUIET end for _, card in ipairs(window.cards) do card.picked = true end end,
  none = function(a, window) if a.event then return QUIET end for _, card in ipairs(window.cards) do card.picked = nil end end,
  invert = function(a, window) if a.event then return QUIET end for _, card in ipairs(window.cards) do card.picked = not card.picked or nil end end,
  zoom = function(a, window) if a.event ~= "pointer-up" then window.zoom = nil end end, -- off, or the large card
  done = function(a, window)
    if a.event then return QUIET end
    if window.mode == "keep" then settleHand(a, window) elseif window.mode then settle(a, window) end
  end,
}

-- lib.edge.<zone>.<up or down>: a held card at a zone's edge scrolls it. Letting go there drops it on the zone.
inWindow.edge = function(a, window, zone, way)
  if not isZone(window, zone) or not window.held then return QUIET end
  if a.event == "pointer-up" then return inWindow.zone(a, window, zone) end
  if a.event == "pointer-enter" then
    window.edge = {zone = zone, way = way == "up" and -1 or 1}
    local last = window.last
    if last and last.zone == zone then -- a card at the top or bottom of what shows
      window.scrolled = window.scrolled or {}
      local at = way == "up" and last.y or last.y + LibraryPanel.TALL - LibraryPanel.SEEN
      window.scrolled[zone] = math.max(0, math.min(LibraryPanel.room(window, zone), at))
    end
    scrollOn(a.actor, window)
  elseif a.event == "pointer-exit" and window.edge and window.edge.zone == zone then
    window.edge = nil
  end
  return QUIET
end

function Library.action(a)
  local window, parts = windows[a.actor], {}
  for part in a.id:gmatch("[^%.]+") do parts[#parts + 1] = part end
  if not window or a.object.memo ~= a.actor or parts[1] ~= "lib" or not inWindow[parts[2]] then return end
  if window.seat and not getState().seats[window.seat] then return close(a.actor) end
  if window.pile and window.pile.isDestroyed() then
    if parts[2] ~= "close" then tell(a.actor, "That pile is gone.") end
    return close(a.actor)
  end
  if a.event == "activate" then a.event = nil end
  if inWindow[parts[2]](a, window, parts[3], parts[4]) ~= QUIET then draw(a.actor) end
end

-- Someone has left this colour.
function Library.left(colour)
  if windows[colour] then close(colour) end
end

function Library.reset() for _, colour in ipairs(Kit.VIEWERS) do Library.left(colour) end end

function Library.update(s)
  for colour, window in pairs(windows) do
    if window.seat and not s.seats[window.seat] then windows[colour] = nil end
    draw(colour)
  end
end

return Library
