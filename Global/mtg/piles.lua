-- The piles of shared cards on the community board: game status, dungeons, emblems and common tokens. Anyone can
-- take a card from them. Scryfall says which cards there are, once for each table; the save keeps the answer.
-- A pile is an ordinary deck, known by its memo, "mtg-pile:<pile>:<copies>". Each card's memo is
-- "<pile>:one:<id>" or "<pile>:many:<id>": of the first there is one on the table, the others are refilled
-- (see refill.lua). Tags would not do: TTS keeps cards without a tag out of a deck that has one.
local Archidekt = require("mtg.archidekt")
local Board = require("mtg.board")
local Cards = require("mtg.cards")
local Finder = require("mtg/finder") -- new files need slashes in this save: see findings
local Importer = require("mtg.importer")
local Layout = require("mtg.layout")
local Mover = require("mtg.mover")
local Refill = require("mtg.refill")
local Tokens = require("mtg.tokens")
local Piles = {}

-- In the order of their places: two across, from the top.
Piles.LIST = {{key = "status", label = "Game status"}, {key = "dungeons", label = "Dungeons"},
  {key = "emblems", label = "Emblems"}, {key = "tokens", label = "Common tokens"}}

-- From the top of the pile. one: there is only one on the table. turned: its back is the side to show. plain: without its back.
local RING = "The Ring // The Ring Tempts You"
local NAMED = {
  status = {{name = "The Monarch", one = true}, {name = "Undercity // The Initiative", one = true, turned = true}, {name = "Day // Night", one = true},
    {name = "City's Blessing"}, {name = "Start Your Engines! // Max Speed"}, {name = RING}},
  dungeons = {{name = "Undercity // The Initiative", plain = true}, {name = "Dungeon of the Mad Mage"}, {name = "Lost Mine of Phandelver"},
    {name = "Tomb of Annihilation"}},
}
local TALL = 10 -- a deck that is down to one card is no longer a deck, so a small pile holds several of each

-- Places, in pixels of the board's part: a name, then a gap (a thick pile would hide it from most seats), then a card's frame.
local PART = Layout.HUB.parts.piles
Piles.LABEL, Piles.W, Piles.H = 30, Layout.PILE.w, Layout.PILE.h
local GAP = 26
function Piles.name(i) -- left and top of the name
  local x, y = Piles.spot(i)
  return x - 14, y - GAP - Piles.LABEL
end
function Piles.spot(i) -- left and top of the frame
  return 18 + (i - 1) % 2 * 200, 2 + math.floor((i - 1) / 2) * 300 + Piles.LABEL + GAP
end
local function place(hub, i)
  local x, y = Piles.spot(i)
  return Layout.onHub(hub, PART[1] + x + Piles.W / 2, PART[2] + y + Piles.H / 2)
end

-- What to ask Scryfall. Each question is for one or two piles.
local function search(query, order)
  return "https://api.scryfall.com/cards/search?unique=cards&order=" .. order .. "&q=" .. Finder.encode(query .. " include:extras game:paper -layout:art_series")
end
local function names()
  local out, seen = {}, {}
  for _, key in ipairs({"status", "dungeons"}) do
    for _, want in ipairs(NAMED[key]) do
      if not seen[want.name] then seen[want.name] = true; out[#out + 1] = '!"' .. want.name .. '"' end
    end
  end
  return "(" .. table.concat(out, " or ") .. ")"
end
Piles.QUESTIONS = {
  {keys = {"status", "dungeons"}, url = search(names(), "name")},
  {keys = {"emblems"}, url = search("t:emblem", "name")},
  {keys = {"tokens"}, url = search("t:token -t:creature -t:emblem", "name")},
}

-- The cards of a pile, from the top, out of Scryfall's answer. Nil if one that should be there isn't.
-- A card is {id, name, type, backName, backType, one}; the pictures' addresses follow from the id.
function Piles.pick(key, found)
  local function read(card)
    local c = Tokens.unique({{data = {card}}})[1]
    return {id = c.id, name = c.name, type = c.type, backName = c.backName, backType = c.backType}
  end
  local out = {}
  if NAMED[key] then
    local by = {}
    for _, card in ipairs(found) do by[card.name] = by[card.name] or card end
    for i, want in ipairs(NAMED[key]) do
      if not by[want.name] then return nil end
      local card = read(by[want.name])
      if want.plain then card.backName, card.backType = nil, nil end
      card.one, card.turned = want.one, want.turned
      out[i] = card
    end
    return out
  end
  local uses, seen = {}, {}
  for _, card in ipairs(found) do
    local same = card.oracle_id or card.name
    if card.name ~= RING and not seen[same] then
      seen[same] = true
      out[#out + 1] = read(card)
      uses[card.id] = #(card.all_parts or {})
    end
  end
  -- TTS's Search window lists a pile from the bottom: there, emblems go from A to Z, and the tokens that the most
  -- cards make come first. The very first of those is on top instead, to drag.
  table.sort(out, function(a, b)
    if key == "tokens" and uses[a.id] ~= uses[b.id] then return uses[a.id] < uses[b.id] end
    if a.name ~= b.name then return a.name > b.name end
    return a.id < b.id
  end)
  if key == "tokens" and #out > 0 then table.insert(out, 1, table.remove(out)) end
  return #out > 0 and out or nil
end

local function memoOf(key, card) return key .. (card.one and ":one:" or ":many:") .. card.id end

-- A card of a pile as Cards.pile wants it.
local function printed(card)
  local function side(name, kind, which)
    return {name = name, kind = kind, url = Archidekt.picture(card.id, which), facts = {id = card.id, side = which == "back" and which or nil, name = name, kind = "other", parts = {}}}
  end
  local sides = {side(card.name, card.type, "front"), card.backName and side(card.backName, card.backType, "back") or nil}
  if card.turned then sides[1], sides[2] = sides[2], sides[1] end
  local back = sides[2] or {}
  return {name = sides[1].name, type = sides[1].kind, front = sides[1].url, facts = sides[1].facts,
    back = back.url, backName = back.name, backType = back.kind, backFacts = back.facts}
end

local function remember(data, memo)
  data.Memo = memo
  if data.States then data.States["2"].Memo = memo end -- its other side is another object to TTS
  return data
end

-- The deck TTS is to make of these cards. taken: memos of cards of which the only one is somewhere on the table.
function Piles.data(key, label, cards, at, taken)
  local many = 0
  for _, card in ipairs(cards) do if not card.one then many = many + 1 end end
  local copies, list, memos = math.ceil(TALL / many), {}, {}
  for round = copies, 1, -1 do -- the last one is on top
    for i = #cards, 1, -1 do
      local card, memo = cards[i], memoOf(key, cards[i])
      if not card.one or round == 1 and not taken[memo] then
        list[#list + 1] = printed(card)
        memos[#memos + 1] = memo
      end
    end
  end
  local pile = Cards.pile(list, "", at)
  for i, card in ipairs(pile.ContainedObjects) do remember(card, memos[i]) end
  pile.Nickname, pile.Memo = label, Refill.PILE .. key .. ":" .. copies
  pile.Description = "Drag the top card off, or right-click and Search to pick one."
  return pile
end

local getState = nil
function Piles.init(get) getState = get end

function Piles.isPile(object) return Piles.keyOf(object) ~= nil end
function Piles.keyOf(object) return (object.memo or ""):match("^mtg%-pile:(%a+):%d+$") end

-- The cards there is only one of, wherever they are now.
local function taken()
  local out = {}
  local function note(memo) if (memo or ""):match("^%a+:one:") then out[memo] = true end end
  for _, o in ipairs(getObjects()) do
    if not o.isDestroyed() then
      note(o.memo)
      if o.type == "Deck" or o.type == "Bag" then for _, inside in ipairs(o.getObjects()) do note(inside.memo) end end
    end
  end
  return out
end

-- The Monarch, the Initiative or Day/Night, by its full name. The card's own idea of its id is of no use: that may
-- be another printing. Returns "missing" if the pile isn't known yet; otherwise where it is and
-- move(at): puts it face up there. where: "table", "hand", "pile" (or another deck or bag), or "gone".
function Piles.one(name)
  local card = nil
  for i, want in ipairs(NAMED.status) do if want.one and want.name == name then card = (getState().piles.status or {})[i] end end
  if not card then return "missing" end
  local memo = memoOf("status", card)
  for _, o in ipairs(getObjects()) do
    if not o.isDestroyed() then
      if o.type == "Card" and o.memo == memo then
        for _, zone in ipairs(o.getZones()) do if zone.type == "Hand" then return "hand", nil, o end end
        return "table", function(at) o.setPosition({at.x, at.y, at.z}); o.setRotation({0, at.yaw, 0}) end, o
      end
      if o.type == "Deck" or o.type == "Bag" then
        for i, inside in ipairs(o.getObjects()) do
          if inside.memo == memo then
            return "pile", function(at) o.takeObject({index = i - 1, position = {at.x, at.y, at.z}, rotation = {0, at.yaw, 0}, smooth = false}) end, o
          end
        end
      end
    end
  end
  return "gone", function(at) spawnObjectData({data = remember(Cards.pile({printed(card)}, "", at), memo)}) end
end

local HEIGHT = Board.SURFACE_Y + 0.3

local function settle(object, hub, i)
  local x, z = place(hub, i)
  local size = Cards.SCALE * hub.scale
  object.setScale({size, 1, size})
  object.setPosition({x, HEIGHT, z}); object.setRotation({0, (hub.yaw + 180) % 360, 0})
end

-- Puts every pile in its place, and makes those that are missing, if their cards are known.
function Piles.sync(hub)
  local mine, known = {}, getState().piles
  for _, o in ipairs(getObjects()) do
    local key = not o.isDestroyed() and Piles.keyOf(o)
    if key and mine[key] then o.memo = "" -- someone split the pile: one part is an ordinary deck
    elseif key then mine[key] = o end
  end
  for i, pile in ipairs(Piles.LIST) do
    local o = mine[pile.key]
    if not o and known[pile.key] then
      local x, z = place(hub, i)
      o = spawnObjectData({data = Piles.data(pile.key, pile.label, known[pile.key], {x = x, y = HEIGHT, z = z, yaw = (hub.yaw + 180) % 360}, taken())})
    end
    if o then
      settle(o, hub, i)
      o.locked = true -- a larger table may still be loading under it
      local function free() if not o.isDestroyed() then o.locked = false end end
      Wait.condition(free, Board.tableReady, 60, free)
    end
  end
end
Board.piles = Piles.sync -- board.lua can't ask for this file: this one needs it first

-- Someone let go of a whole pile: it goes back. Returns whether it was one.
function Piles.dropped(object)
  local key = Piles.keyOf(object)
  if not key then return false end
  for i, pile in ipairs(Piles.LIST) do if pile.key == key then settle(object, Layout.compute(getState()).hub, i) end end
  return true
end

-- May this join that pile? Nil if there is no pile in it. A card that the pile has enough of is taken away instead.
function Piles.mayEnter(container, object)
  if Piles.isPile(object) then return false end
  local key = Piles.keyOf(container)
  if not key then return nil end
  if object.type ~= "Card" or (object.memo or ""):match("^(%a+):%a+:") ~= key then return false end
  if not Refill.full(container, object.memo) then return true end
  Wait.frames(function() if not object.isDestroyed() and not object.held_by_color then object.destruct() end end, 1)
  return false
end

-- A card from a pile on a smaller or larger community board gets the size of all others.
function Piles.left(container, object)
  if not Piles.isPile(container) then return end
  Wait.frames(function()
    if not object.isDestroyed() and object.type == "Card" then object.setScale({Cards.SCALE, 1, Cards.SCALE}) end
  end, 1)
end

local asking = false
-- Asks Scryfall for the piles this table doesn't have yet. tell(message) is called if some can't be had.
function Piles.fetch(tell)
  if asking then return end
  asking = true
  local failed, problem = {}, nil
  local function nextOne(n)
    local question = Piles.QUESTIONS[n]
    if not question then
      asking = false
      if #failed > 0 then
        tell("The community board is missing some piles: " .. table.concat(failed, ", ") .. ". " .. problem .. " Load the table again to retry.")
      end
      return
    end
    local missing = false
    for _, key in ipairs(question.keys) do if not getState().piles[key] then missing = true end end
    if not missing then return nextOne(n + 1) end
    Importer.list(question.url, function(found, why)
      for _, pile in ipairs(Piles.LIST) do
        for _, key in ipairs(question.keys) do
          if pile.key == key then
            local cards = found and Piles.pick(key, found)
            if cards then getState().piles[key] = cards
            else failed[#failed + 1], problem = pile.label, why or "Scryfall's answer didn't have the cards." end
          end
        end
      end
      Mover.whenIdle(function() Piles.sync(Layout.compute(getState()).hub) end)
      nextOne(n + 1)
    end)
  end
  nextOne(1)
end

return Piles
