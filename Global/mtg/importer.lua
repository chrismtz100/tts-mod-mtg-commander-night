-- Brings a deck from Archidekt or Moxfield, or one card found on Scryfall, onto a board: asks for it, finds clear
-- places, and puts the cards down. Nothing that is already on the board is touched.
local Archidekt = require("mtg.archidekt")
local Board = require("mtg.board")
local Cards = require("mtg.cards")
local Facts = require("mtg/facts") -- new files need slashes in this save: see findings
local Finder = require("mtg/finder")
local Layout = require("mtg.layout")
local Mover = require("mtg.mover")
local Moxfield = require("mtg/moxfield")
local Prebuilts = require("mtg/prebuilts")
local Room = require("mtg.room")
local State = require("mtg.state")
local Tokens = require("mtg.tokens")
local Importer = {}

local PATIENCE = 60 -- seconds to wait for an answer, including the host's OK for a new website
local PAUSE = 0.15  -- between questions, as Scryfall asks
local HEADERS = {["User-Agent"] = "MTG-commander-night/1.0", Accept = "application/json", ["Content-Type"] = "application/json"}

local NO_ROOM = "There's no room on your mat. Clear some space, then try again."

local TOKEN_PROBLEMS = {silent = "Scryfall couldn't be reached. The host may need to allow it.", busy = "Scryfall is busy.",
  broken = "Scryfall isn't working right now.", refused = "Scryfall wouldn't answer."}
TOKEN_PROBLEMS.missing = TOKEN_PROBLEMS.refused

local running = {} -- seat colour -> the import on its way there
local getState = nil

function Importer.init(get) getState = get end

-- What the import to this seat is doing, or nil if there is none.
function Importer.status(seat) return running[seat] and running[seat].status end

local function say(job, text)
  job.status = text
  job.say(text)
end

local function finish(job, ok, message)
  if running[job.seat] ~= job then return end
  running[job.seat] = nil
  job.done(ok, message)
end

function Importer.cancel(seat)
  if running[seat] then finish(running[seat], false) end
end

-- What came back, or nil and why not: "silent", "busy" (too many requests), "broken", "missing" or "refused".
local function open(response)
  if not response or response.is_error then return nil, "silent" end
  local code = response.response_code or 0
  if code == 429 then return nil, "busy" end
  if code >= 500 then return nil, "broken" end
  if code == 404 then return nil, "missing" end
  if code >= 400 then return nil, "refused" end
  local ok, data = pcall(JSON.decode, response.text)
  if not ok or type(data) ~= "table" then return nil, "broken" end
  return data
end

-- Is the answer still wanted? A search says so itself; an import, while it runs.
local function wanted(job)
  if job.wanted then return job.wanted() end
  return running[job.seat] == job
end

-- Calls back once, unless nobody is waiting for it by then.
local function ask(job, method, url, body, reply)
  local over = false
  local function once(response)
    if over or not wanted(job) then return end
    over = true
    reply(open(response))
  end
  WebRequest.custom(url, method, true, body and JSON.encode(body) or "", HEADERS, once)
  Wait.time(function() once(nil) end, PATIENCE)
end

local function askAll(job, batches, reply)
  local replies = {}
  local function nextOne()
    local ids = batches[#replies + 1]
    if not ids then return reply(replies) end
    ask(job, "POST", Tokens.URL, Tokens.body(ids), function(data, problem)
      if not data then return reply(nil, problem) end
      replies[#replies + 1] = data
      Wait.time(nextOne, PAUSE)
    end)
  end
  nextOne()
end

-- What Scryfall has said, kept for as long as the table is open. Someone who asks for what is already on its way
-- waits for the same answer. A question that failed can be asked again.
local function store() return {known = {}, waiting = {}} end
local partsOf, tokens, printings, rulings = store(), store(), store(), store()

local function always() return true end

-- reply(what read(answer) gives), or reply(nil, why not, in words).
local function lookUp(from, key, method, url, body, read, reply)
  if from.known[key] then return reply(from.known[key]) end
  if from.waiting[key] then from.waiting[key][#from.waiting[key] + 1] = reply return end
  from.waiting[key] = {reply}
  ask({wanted = always}, method, url, body, function(data, problem)
    local list = from.waiting[key]
    from.known[key] = data and read(data)
    from.waiting[key] = nil
    for _, each in ipairs(list) do each(from.known[key], TOKEN_PROBLEMS[problem or "refused"]) end
  end)
end

local function learn(answer)
  for _, card in ipairs(type(answer.data) == "table" and answer.data or {}) do
    if card.id then partsOf.known[card.id] = Facts.parts(card) end
  end
end

-- What the card with this id brings out.
function Importer.parts(id, reply)
  lookUp(partsOf, id, "POST", Tokens.URL, Tokens.body({id}), function(data)
    learn(data)
    return partsOf.known[id] or {} -- Scryfall may not know the card
  end, reply)
end

-- The token, emblem or other card with this id.
function Importer.token(id, reply)
  lookUp(tokens, id, "POST", Tokens.URL, Tokens.body({id}), function(data) return Tokens.unique({data})[1] end, reply)
end

-- The printings on paper of the card with this oracle id, newest first, 175 at a time: {total, cards = {{id, label}}}.
function Importer.printings(oracle, batch, reply)
  local url = "https://api.scryfall.com/cards/search?unique=prints&order=released&dir=desc&page=" .. batch
    .. "&q=" .. Finder.encode("oracleid:" .. oracle .. " game:paper")
  lookUp(printings, oracle .. " " .. batch, "GET", url, nil, function(data)
    local out = {total = data.total_cards or 0, cards = {}}
    for i, card in ipairs(type(data.data) == "table" and data.data or {}) do
      out.cards[i] = {id = card.id, label = (card.set_name or "") .. " " .. (card.released_at or ""):sub(1, 4)}
    end
    return out
  end, reply)
end

-- What Wizards has said about the card with this id: {{date, text}}.
function Importer.rulings(id, reply)
  lookUp(rulings, id, "GET", "https://api.scryfall.com/cards/" .. id .. "/rulings", nil, function(data)
    local out = {}
    for i, r in ipairs(type(data.data) == "table" and data.data or {}) do out[i] = {date = r.published_at or "", text = r.comment or ""} end
    return out
  end, reply)
end

local function findTokens(job, deck, reply)
  local cards = {}
  for _, list in ipairs({deck.commanders, deck.cards}) do
    for _, card in ipairs(list) do cards[#cards + 1] = card end
  end
  askAll(job, Tokens.batches(cards), function(replies, problem)
    if not replies then return reply({}, problem) end
    for _, answer in ipairs(replies) do learn(answer) end
    for _, card in ipairs(cards) do
      for _, facts in pairs({card.facts, card.backFacts}) do facts.parts = partsOf.known[card.id] end
    end
    local made = {}
    for i, id in ipairs(Tokens.made(replies)) do made[i] = {id = id} end
    askAll(job, Tokens.batches(made), function(found, why)
      if found then reply(Tokens.unique(found)) else reply({}, why) end
    end)
  end)
end

-- Everything lying on or near a board, for Room.
local function thingsOn(pose)
  local out = {}
  for _, o in ipairs(Mover.looseObjects()) do
    local isCard = o.type == "Card" or o.type == "Deck"
    local p = o.getPosition()
    local lx, lz = Layout.toLocal(pose, p.x, p.z)
    if (isCard or not o.locked) and math.abs(lx) < Layout.HALF + 2 and math.abs(lz) < Layout.D / 2 + 2 then
      local size, turn = o.getBoundsNormalized().size, math.rad(o.getRotation().y - pose.yaw)
      local c, s = math.abs(math.cos(turn)) / 2, math.abs(math.sin(turn)) / 2
      out[#out + 1] = {lx = lx, lz = lz, hx = c * size.x + s * size.z, hz = s * size.x + c * size.z}
    end
  end
  return out
end

-- Is a card with this name on the table? A commander that has been cast still owns its spot.
local function onTable(name)
  local function matches(text) return text and text:match("^[^\n]+") == name end
  for _, o in ipairs(getObjects()) do
    if o.type == "Card" and matches(o.getName()) then return true end
    if o.type == "Deck" then
      for _, inside in ipairs(o.getObjects()) do
        if matches(inside.nickname) or matches(inside.name) then return true end
      end
    end
  end
  return false
end

local function zoneIsFree(seat)
  for i = 1, seat.partner and 2 or 1 do
    if seat.cmdr[i] ~= "" and onTable(seat.cmdr[i]) then return false end
  end
  return true
end

local function count(n, what) return n .. " " .. what .. (n == 1 and "" or "s") end

local function summary(site, deck, tokens, plan, problem)
  local out = {"Imported " .. count(#deck.cards + #deck.commanders, "card")
    .. (#tokens > 0 and " and a pile with " .. count(#tokens, "token") or "") .. " from \"" .. deck.name .. "\"."}
  if deck.odd == "none" then out[#out + 1] = site .. " doesn't mark a commander for this deck, so every card is in the deck." end
  if deck.odd == "many" then out[#out + 1] = site .. " marks more than two commanders, so every card is in the deck." end
  if #deck.commanders > 0 and not plan.zone then
    out[#out + 1] = "Your command zone is in use, so the new commander" .. (#deck.commanders == 2 and "s are" or " is") .. " beside the new deck."
  end
  if #deck.skipped > 0 then out[#out + 1] = "Left out, because they have no printing: " .. table.concat(deck.skipped, ", ") .. "." end
  if problem then out[#out + 1] = "No tokens: " .. TOKEN_PROBLEMS[problem] end
  return table.concat(out, " ")
end

-- Runs only while the table isn't moving, and in one go, so the board can't change in between.
local function land(job, deck, tokens, problem)
  if running[job.seat] ~= job then return end
  local s = getState()
  local seat, pose = s.seats[job.seat], Layout.compute(s).seats[job.seat]
  if not seat or not job.allowed() then return finish(job, false) end
  local plan = Room.plan(thingsOn(pose),
    {deck = #deck.cards > 0, commanders = #deck.commanders, zone = zoneIsFree(seat), tokens = #tokens > 0})
  if not plan then return finish(job, false, NO_ROOM) end

  local function put(cards, place, y, down)
    local x, z = Layout.toWorld(pose, place.lx, place.lz)
    spawnObjectData({data = Cards.pile(cards, seat.back,
      {x = x, y = Board.SURFACE_Y + y, z = z, yaw = (pose.yaw + 180) % 360, down = down})})
  end
  if plan.zone then
    if #deck.commanders == 2 then State.setPartner(s, job.seat, true) end -- first, so the two can't merge
    for i, card in ipairs(deck.commanders) do seat.cmdr[i] = card.name end
  end
  for i = #deck.commanders, 1, -1 do put({deck.commanders[i]}, plan.commanders[i], i == 1 and 0.15 or 0.05) end
  if plan.deck then put(Cards.shuffle(deck.cards), plan.deck, 1.2, true) end
  if plan.tokens then
    local x, z = Layout.toWorld(pose, plan.tokens.lx, plan.tokens.lz)
    spawnObjectData({data = Cards.tokens(tokens, seat.back, {x = x, y = Board.SURFACE_Y + 0.5, z = z, yaw = (pose.yaw + 180) % 360},
      "Tokens: " .. deck.name)})
  end
  finish(job, true, summary(job.site, deck, tokens, plan, problem))
end

local SITES = {Archidekt, Moxfield}

-- %s: the site.
local DECK_PROBLEMS = {silent = "Couldn't reach %s. The host may need to allow it.", busy = "%s is busy. Try again in a minute.",
  broken = "%s isn't working right now. Try again later.", missing = "%s can't open that deck. Check that it isn't private.",
  refused = "%s wouldn't send that deck. Check that it isn't private, or try again later."}

-- The site a link belongs to, and the deck's id there.
local function siteOf(link)
  for _, site in ipairs(SITES) do
    local id = site.deckId(link)
    if id then return site, id end
  end
end

-- job: seat (colour), link, tokens (bool), allowed() (may this person still do it?), say(text) for
-- progress, done(ok, message). done is called once; without a message, there is nobody to tell.
function Importer.run(job)
  if running[job.seat] then return end
  local site, id = siteOf(job.link)
  if not site then
    return job.done(false, "That isn't an Archidekt or Moxfield deck link. Copy the link of the deck's page.")
  end
  running[job.seat], job.site = job, site.NAME
  say(job, "Reading the deck. The host may need to allow " .. site.NAME .. "...")
  ask(job, "GET", site.url(id), nil, function(data, problem)
    local deck = data and site.read(data)
    if not deck then return finish(job, false, DECK_PROBLEMS[problem or "missing"]:format(site.NAME)) end
    if #deck.cards + #deck.commanders == 0 then return finish(job, false, "That deck has no cards this table can bring in.") end
    local function ready(tokens, why)
      say(job, "Putting the cards down...")
      Mover.whenIdle(function() land(job, deck, tokens, why) end)
    end
    if not job.tokens then return ready({}) end
    say(job, "Looking up its tokens. The host may need to allow Scryfall...")
    findTokens(job, deck, ready)
  end)
end

local LIST_PROBLEMS = {silent = DECK_PROBLEMS.silent, busy = DECK_PROBLEMS.busy, broken = DECK_PROBLEMS.broken,
  missing = "%s wouldn't send the list. Try again later.", refused = "%s wouldn't send the list. Try again later."}
local prebuilts = {known = nil, waiting = nil}

-- The prebuilt decks, newest first, or nil if they haven't been asked for.
function Importer.prebuiltList() return prebuilts.known end

-- Asks for them, once for everyone while the table is open. reply(decks), or reply(nil, why not, in words).
function Importer.prebuilts(reply)
  if prebuilts.known then return reply(prebuilts.known) end
  if prebuilts.waiting then prebuilts.waiting[#prebuilts.waiting + 1] = reply return end
  prebuilts.waiting = {reply}
  local all, seen = {}, {}
  local function over(decks, problem)
    local list = prebuilts.waiting
    prebuilts.known, prebuilts.waiting = decks, nil
    for _, each in ipairs(list) do each(decks, problem and LIST_PROBLEMS[problem]:format(Moxfield.NAME)) end
  end
  local function page(n)
    ask({wanted = always}, "GET", Prebuilts.url(n), nil, function(data, problem)
      local decks, pages = Prebuilts.read(data)
      if not decks then return over(nil, problem or "broken") end
      for _, deck in ipairs(decks) do -- one can come twice, if a deck is added in between
        if not seen[deck.id] then seen[deck.id], all[#all + 1] = true, deck end
      end
      if n < pages then Wait.time(function() page(n + 1) end, PAUSE) else over(all) end
    end)
  end
  page(1)
end

-- Looks for cards by part of a name. job: text, wanted() (is anyone still waiting?), and
-- done(cards, message), called once while it is wanted, with the best guess first.
function Importer.find(job)
  local urls = Finder.urls(job.text)
  if #urls == 0 then return job.done({}, "Type at least two letters of the card's name.") end
  local function try(n)
    if not urls[n] then return job.done({}, "No card looks like that. Check the spelling, or type less of the name.") end
    ask(job, "GET", urls[n], nil, function(data, problem)
      if not data and problem ~= "missing" then return job.done({}, TOKEN_PROBLEMS[problem]) end
      local cards = data and Finder.best(job.text, data, n > 1) or {}
      if #cards > 0 then return job.done(cards, n > 1 and "Nothing has exactly that name. Did you mean one of these?" or nil) end
      Wait.time(function() if wanted(job) then try(n + 1) end end, PAUSE)
    end)
  end
  try(1)
end

-- All cards of a search on Scryfall, page after page. reply(cards), or reply(nil, why not, in words).
function Importer.list(url, reply)
  local cards = {}
  local function page(address)
    ask({wanted = function() return true end}, "GET", address, nil, function(data, problem)
      if not data then return reply(nil, TOKEN_PROBLEMS[problem]) end
      for _, card in ipairs(data.data or {}) do cards[#cards + 1] = card end
      Wait.time(function()
        if data.has_more and data.next_page then page(data.next_page) else reply(cards) end
      end, PAUSE)
    end)
  end
  page(url)
end

-- Clear places on this seat's mat: {{x, y, z, yaw}}, for cards that face it. Nil if there aren't as many.
-- near: a card they should be close to, if any.
function Importer.spots(colour, count, near)
  local pose, at = Layout.compute(getState()).seats[colour], nil
  if near then
    local p = near.getPosition()
    local lx, lz = Layout.toLocal(pose, p.x, p.z)
    at = {lx = lx, lz = lz}
  end
  local plan = Room.plan(thingsOn(pose), {commanders = count, zone = false, near = at})
  if not plan then return nil, NO_ROOM end
  local out = {}
  for i, spot in ipairs(plan.commanders) do
    local x, z = Layout.toWorld(pose, spot.lx, spot.lz)
    out[i] = {x = x, y = Board.SURFACE_Y + 0.15, z = z, yaw = (pose.yaw + 180) % 360}
  end
  return out
end

-- Puts a card face up on a clear part of the mat. job: seat, card, count (1 if not given), near (a card),
-- allowed(), done(ok, message).
function Importer.place(job)
  Mover.whenIdle(function()
    local seat = getState().seats[job.seat]
    if not seat or not job.allowed() then return job.done(false) end
    local spots, problem = Importer.spots(job.seat, job.count or 1, job.near)
    if not spots then return job.done(false, problem) end
    for _, at in ipairs(spots) do spawnObjectData({data = Cards.pile({job.card}, seat.back, at)}) end
    job.done(true, job.card.name .. " is on your mat.")
  end)
end

return Importer
