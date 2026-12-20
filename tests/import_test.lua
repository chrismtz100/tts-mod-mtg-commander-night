-- Reading decks and tokens, building cards, and finding room on a mat.
local Archidekt = require("mtg.archidekt")
local Moxfield = require("mtg/moxfield")
local Prebuilts = require("mtg/prebuilts")
local Tokens = require("mtg.tokens")
local Cards = require("mtg.cards")
local Room = require("mtg.room")
local Layout = require("mtg.layout")
JSON = {encode = function(v) return v end} -- TTS's, enough to look inside

local function uid(n) return string.format("ab%06d-1111-2222-3333-444444444444", n) end
local function entry(n, name, category, more)
  local e = {quantity = 1, categories = category and {category} or nil,
    card = {uid = uid(n), oracleCard = {name = name, layout = "normal", superTypes = {}, types = {"Creature"}, subTypes = {"Elf"}, faces = {}}}}
  for k, v in pairs(more or {}) do
    if k == "layout" or k == "faces" or k == "subTypes" then e.card.oracleCard[k] = v else e[k] = v end
  end
  return e
end
local function deck(cards, more)
  local d = {name = "Test", customCards = {}, cards = cards, categories = {
    {name = "Boss", isPremier = true, includedInDeck = true}, {name = "Ramp", isPremier = false, includedInDeck = true},
    {name = "Maybeboard", isPremier = false, includedInDeck = false}}}
  for k, v in pairs(more or {}) do d[k] = v end
  return Archidekt.read(d)
end
local function names(cards)
  local out = {}
  for i, c in ipairs(cards) do out[i] = c.name end
  return out
end

test("Archidekt deck links are recognised in the forms people paste", function()
  for _, link in ipairs({"https://archidekt.com/decks/123/my_deck", "http://www.archidekt.com/decks/123", "archidekt.com/decks/123#x",
    "https://archidekt.com/decks/123?view=1", "https://Archidekt.com/decks/123/", "https://archidekt.com/api/decks/123/"}) do
    eq(link .. tostring(Archidekt.deckId(link)), link .. "123")
  end
  for _, link in ipairs({"", "https://moxfield.com/decks/123", "https://archidekt.com/folders/123", "https://evil.com/archidekt.com/decks/123",
    "https://archidekt.com/decks/abc", "123"}) do
    eq(link .. tostring(Archidekt.deckId(link)), link .. "nil")
  end
end)

test("a deck is split into commanders and the rest, with quantities", function()
  local d = deck({entry(1, "Chief", "Boss"), entry(2, "Forest", "Ramp", {quantity = 3}), entry(3, "Loose"), entry(4, "Odd", "Gone"),
    entry(5, "Maybe", "Maybeboard"), entry(6, "Cut", "Ramp", {deletedAt = "2026-01-01"})})
  eq(names(d.commanders), {"Chief"}); eq(names(d.cards), {"Forest", "Forest", "Forest", "Loose", "Odd"})
  eq(d.odd, nil); eq(d.name, "Test"); eq(d.commanders[1].type, "Creature — Elf")
end)

test("a Background goes behind the commander it belongs to", function()
  local d = deck({entry(1, "Past", "Boss", {subTypes = {"Background"}}), entry(2, "Chief", "Boss")})
  eq(names(d.commanders), {"Chief", "Past"})
end)

test("no commander, or more than two, puts every card in the deck", function()
  local none, many = deck({entry(1, "A", "Ramp")}), deck({entry(1, "A", "Boss"), entry(2, "B", "Boss", {quantity = 2})})
  eq({none.odd, #none.commanders, #none.cards}, {"none", 0, 1})
  eq({many.odd, #many.commanders, #many.cards}, {"many", 0, 3})
end)

test("custom cards and cards without a printing are skipped by name", function()
  local broken = entry(1, "No print", "Ramp")
  broken.card.uid = nil
  local d = deck({broken, entry(2, "Fine", "Ramp")}, {customCards = {{name = "Mine"}, {}}})
  eq(d.skipped, {"No print", "Mine", "a custom card"}); eq(names(d.cards), {"Fine"})
end)

test("only cards with two real sides get a second picture", function()
  local faces = {{name = "Day", types = {"Creature"}}, {name = "Night", types = {"Artifact"}}}
  local d = deck({entry(1, "Day // Night", "Ramp", {layout = "transform", faces = faces}), entry(2, "Fire // Ice", "Ramp", {layout = "split", faces = faces})})
  local two, one = d.cards[1], d.cards[2]
  eq({two.name, two.backName, one.name, one.back}, {"Day", "Night", "Fire // Ice"})
  eq(two.front, "https://card-images.archidekt.com/large/front/a/b/" .. uid(1) .. ".jpg")
  eq(two.back, "https://card-images.archidekt.com/large/back/a/b/" .. uid(1) .. ".jpg")
end)

test("imported cards and tokens keep their facts, for each side", function()
  local faces = {{name = "Day", types = {"Creature"}, power = "2", toughness = "2"}, {name = "Night", types = {"Creature"}, power = "3", toughness = "3"}}
  local card = deck({entry(1, "Day // Night", "Ramp", {layout = "transform", faces = faces}), entry(2, "Elf", "Ramp")}).cards[1]
  eq({card.facts.name, card.facts.power, card.backFacts.name, card.backFacts.power}, {"Day", "2", "Night", "3"})
  local t = Tokens.unique({{data = {{id = uid(1), oracle_id = "e", name = "Elf", type_line = "Token Creature — Elf", power = "1", toughness = "1", layout = "token"}}}})[1]
  eq({t.facts.power, t.facts.parts, t.backFacts}, {"1", {}})
end)

test("something that isn't a deck reads as nothing", function()
  eq(Archidekt.read(nil), nil); eq(Archidekt.read("x"), nil); eq(Archidekt.read({detail = "Not found."}), nil)
end)

test("Moxfield deck links are recognised, and their capitals kept", function()
  for _, link in ipairs({"https://moxfield.com/decks/RT6Ka5-_9", "http://www.moxfield.com/decks/RT6Ka5-_9/", "Moxfield.com/decks/RT6Ka5-_9/primer",
    "HTTPS://WWW.Moxfield.com/Decks/RT6Ka5-_9?view=1", "https://moxfield.com/decks/RT6Ka5-_9#x"}) do
    eq(link .. tostring(Moxfield.deckId(link)), link .. "RT6Ka5-_9")
  end
  for _, link in ipairs({"", "https://archidekt.com/decks/123", "https://moxfield.com/users/Bo", "https://moxfield.com/decks/",
    "https://evil.com/moxfield.com/decks/abc", "https://moxfield.com.evil.com/decks/abc"}) do
    eq(link .. tostring(Moxfield.deckId(link)), link .. "nil")
  end
  eq(Moxfield.deckId(nil), nil); eq(Moxfield.url("Ab"), "https://api2.moxfield.com/v3/decks/all/Ab")
end)

-- boards = {[board] = {{n, name, more about the card, quantity}}}, as Moxfield sends them: cards by a key, in no order.
local function mox(boards)
  local d = {name = "Test", boards = {}}
  for board, cards in pairs(boards) do
    local into = {}
    for _, c in ipairs(cards) do
      local card = {id = "own" .. c[1], scryfall_id = uid(c[1]), name = c[2], layout = "normal", type_line = "Creature — Elf", card_faces = {}}
      for k, v in pairs(c[3] or {}) do card[k] = v end
      into["key" .. c[1]] = {quantity = c[4] or 1, boardType = board, card = card}
    end
    d.boards[board] = {count = #cards, cards = into}
  end
  return Moxfield.read(d)
end

test("a Moxfield deck is its commanders and main deck, nothing else", function()
  local d = mox({commanders = {{1, "Chief"}}, mainboard = {{2, "Forest", nil, 3}, {3, "Elf", {power = "1", toughness = "2"}}},
    sideboard = {{4, "Side"}}, maybeboard = {{5, "Maybe"}}, companions = {{6, "Friend"}}, tokens = {{7, "Token"}}})
  eq(names(d.commanders), {"Chief"}); eq(names(d.cards), {"Elf", "Forest", "Forest", "Forest"})
  eq({d.name, d.odd, #d.skipped}, {"Test", nil, 0})
  local elf = d.cards[1]
  eq({elf.id, elf.type, elf.front}, {uid(3), "Creature — Elf", Archidekt.picture(uid(3), "front")})
  eq({elf.facts.id, elf.facts.kind, elf.facts.power, elf.facts.toughness}, {uid(3), "creature", "1", "2"})
  eq(elf.facts.parts, nil) -- not known yet, so the card's window looks it up
end)

test("a Moxfield deck's commanders follow the same rules as Archidekt's", function()
  eq(names(mox({commanders = {{1, "A Past", {type_line = "Legendary Enchantment — Background"}}, {2, "Chief"}}}).commanders), {"Chief", "A Past"})
  local none, many = mox({mainboard = {{1, "A"}}}), mox({commanders = {{1, "A"}, {2, "B"}, {3, "C"}}})
  eq({none.odd, #none.commanders, #none.cards}, {"none", 0, 1}); eq({many.odd, #many.commanders, #many.cards}, {"many", 0, 3})
end)

test("two-sided Moxfield cards keep both sides, and cards without a printing are skipped by name", function()
  local faces = {{name = "Delver", type_line = "Creature — Human", power = "1", toughness = "1"}, {name = "Insect", type_line = "Creature — Insect", power = "3", toughness = "2"}}
  local d = mox({mainboard = {{1, "Delver // Insect", {layout = "transform", card_faces = faces}}, {2, "Mine", {scryfall_id = false}}}})
  local c = d.cards[1]
  eq({c.name, c.backName, c.backType, c.back}, {"Delver", "Insect", "Creature — Insect", Archidekt.picture(uid(1), "back")})
  eq({c.facts.power, c.backFacts.power, c.backFacts.side}, {"1", "3", "back"})
  eq({d.skipped, #d.cards}, {{"Mine"}, 1})
end)

test("something that isn't a Moxfield deck reads as nothing", function()
  eq(Moxfield.read(nil), nil); eq(Moxfield.read("x"), nil); eq(Moxfield.read({title = "Not Found"}), nil)
end)

test("prebuilt decks are read with their set, and found by words of either", function()
  local data = {totalPages = 3, data = {}}
  for i, name in ipairs({"Temur Roar (Tarkir Dragonstorm Commander Precon Decklist)", "Klingon Fury (Star Trek Collector's Edition Commander Decklist)",
    "Blood Rites  (The Lost Caverns of Ixalan Commander Precon Decklist)", "Merciless Rage (Commander 2019 Precon Decklist)", "No set"}) do
    data.data[i] = {publicId = "id" .. i, name = name}
  end
  data.data[6] = {name = "No id"}
  data.data[1].mainCardId, data.data[2].mainCardId = "d6ywG", "../x"
  local decks, pages = Prebuilts.read(data)
  local seen = {}
  for i, d in ipairs(decks) do seen[i] = d.name .. "/" .. d.set end
  eq({seen, pages}, {{"Temur Roar/Tarkir Dragonstorm", "Klingon Fury/Star Trek Collector's Edition", "Blood Rites/The Lost Caverns of Ixalan",
    "Merciless Rage/Commander 2019", "No set/"}, 3})
  eq(names(Prebuilts.search(decks, " TARKIR roar")), {"Temur Roar"}); eq(names(Prebuilts.search(decks, "collectors")), {"Klingon Fury"})
  eq({#Prebuilts.search(decks, ""), #Prebuilts.search(decks, "%w zzz")}, {5, 0})
  eq(Moxfield.deckId(Prebuilts.link({id = "RT6Ka5-_9"})), "RT6Ka5-_9")
  eq({Prebuilts.picture(decks[1]), Prebuilts.picture(decks[2]), Prebuilts.picture(decks[3])},
    {"https://assets.moxfield.net/cards/card-d6ywG-art_crop.jpg", "", ""})
end)

test("something that isn't a list of decks reads as nothing", function()
  eq(Prebuilts.read(nil), nil); eq(Prebuilts.read({title = "x"}), nil)
end)

test("cards are asked about once each, 75 at a time", function()
  local cards = {}
  for i = 1, 80 do cards[i] = {id = uid(i)}; cards[i + 80] = {id = uid(i)} end
  local b = Tokens.batches(cards)
  eq({#b, #b[1], #b[2]}, {2, 75, 5}); eq(Tokens.body({"a"}), {identifiers = {{id = "a"}}}); eq(Tokens.batches({}), {})
end)

test("tokens and emblems are found, the cards themselves are not", function()
  local ids = Tokens.made({{data = {{all_parts = {{id = "me", component = "combo_piece", type_line = "Creature — Elf"},
    {id = "t1", component = "token", type_line = "Token Artifact — Treasure"}, {id = "e", component = "combo_piece", type_line = "Emblem — Elspeth"}}}, {}}},
    {data = {{all_parts = {{id = "t1", component = "token", type_line = "x"}}}}}})
  eq(ids, {"t1", "e"})
end)

test("printings of one token count once, but different tokens with one name don't", function()
  local cards = Tokens.unique({{data = {{id = uid(1), oracle_id = "treasure", name = "Treasure", type_line = "Token Artifact", layout = "token"},
    {id = uid(2), oracle_id = "treasure", name = "Treasure", type_line = "Token Artifact", layout = "token"},
    {id = uid(3), oracle_id = "elf1", name = "Elf", layout = "token"}, {id = uid(4), oracle_id = "elf2", name = "Elf", layout = "token"},
    {id = uid(5), oracle_id = "inc", name = "Incubator // Phyrexian", layout = "double_faced_token",
      card_faces = {{name = "Incubator", type_line = "Token Artifact"}, {name = "Phyrexian", type_line = "Token Creature"}}}}}})
  eq(names(cards), {"Treasure", "Elf", "Elf", "Incubator"})
  eq(cards[4].backName, "Phyrexian"); eq(cards[4].back ~= nil, true); eq(cards[1].back, nil)
end)

local AT = {x = 1, y = 2, z = 3, yaw = 180, down = true}
local function sample(n)
  local out = {}
  for i = 1, n do out[i] = {name = "C" .. i, type = "Land", front = "f" .. i} end
  return out
end

test("a pile is a deck whose pictures match its cards", function()
  local cards = sample(3)
  cards[2].back, cards[2].backName, cards[2].backType = "b2", "Other", "Artifact"
  local d = Cards.pile(cards, "BACK", AT)
  eq({d.Name, #d.ContainedObjects, #d.DeckIDs}, {"Deck", 3, 3})
  eq({d.Transform.posX, d.Transform.rotY, d.Transform.rotZ}, {1, 180, 180})
  local seen = {}
  for i, o in ipairs(d.ContainedObjects) do
    eq(o.CardID, d.DeckIDs[i])
    local key = tostring(math.floor(o.CardID / 100))
    eq({o.CustomDeck[key].FaceURL, d.CustomDeck[key].FaceURL, o.CustomDeck[key].BackURL}, {"f" .. i, "f" .. i, "BACK"})
    eq(seen[key], nil); seen[key] = true
    eq(o.Nickname, "C" .. i .. "\nLand")
    if o.States then
      local s = o.States["2"]
      local k2 = tostring(math.floor(s.CardID / 100))
      eq({i, s.Nickname, s.CustomDeck[k2].FaceURL, s.CustomDeck[k2].BackURL}, {2, "Other\nArtifact", "b2", "BACK"})
      eq(seen[k2], nil); seen[k2] = true
    end
  end
  eq(d.ContainedObjects[2].States ~= nil, true)
end)

test("one card is a card, face up unless asked", function()
  local d = Cards.pile(sample(1), "", {x = 0, y = 1, z = 0, yaw = 0})
  eq({d.Name, d.Transform.rotZ, d.CustomDeck["1"].BackURL}, {"Card", 0, Cards.BACK})
end)

test("a card carries its facts, and its other side its own", function()
  local o = Cards.pile({{id = "a", name = "Kuja", front = "f", back = "b", backName = "Trance Kuja", facts = {name = "Kuja"}, backFacts = {name = "Trance Kuja"}}}, "", AT)
  eq({o.LuaScript, o.LuaScriptState.facts.name, o.States["2"].LuaScript, o.States["2"].LuaScriptState.facts.name}, {Cards.SCRIPT, "Kuja", Cards.SCRIPT, "Trance Kuja"})
  local old = Cards.pile({{name = "Old", front = "f"}}, "", AT)
  eq({old.LuaScript, old.LuaScriptState}, {}) -- nothing is known about it
end)

test("a card's script keeps what it is given, and passes presses on", function()
  local sent, me, later = {}, {}, {}
  local card = {self = me, Wait = {frames = function(fn) later[#later + 1] = fn end}, Global = {call = function(name, t) sent[#sent + 1] = {name, t} end}}
  load(Cards.SCRIPT, "card", "t", card)()
  card.onLoad("one"); eq(card.onSave(), "one"); eq(#sent, 0)
  later[1](); eq(sent[1], {"onCardReady", {card = me}})
  card.keep({saved = "two"}); eq({card.onSave(), me.script_state, card.saved}, {"two", "two", "two"})
  card.act({color = "Red", steam_id = "1", host = true}, {id = "more", event = "activate"})
  eq(sent[2], {"onCardAction", {object = me, actor = "Red", steam = "1", host = true, id = "more", event = "activate"}})
end)

test("shuffling keeps every card", function()
  local list = Cards.shuffle(sample(99))
  local seen, moved = {}, 0
  for i, c in ipairs(list) do seen[c.name] = true; if c.name ~= "C" .. i then moved = moved + 1 end end
  local n = 0
  for _ in pairs(seen) do n = n + 1 end
  eq({#list, n, moved > 50}, {99, 99, true})
end)

local SPOTS, MAT_BOTTOM = require("mtg.panels.seat").SPOTS, require("mtg.panels.seat").MAT_BOTTOM
local ALL = {deck = true, commanders = 2, zone = true, tokens = true}
local function clear(p, t) return math.abs(p.lx - t.lx) >= 1.1 + t.hx or math.abs(p.lz - t.lz) >= 1.55 + t.hz end
local function check(plan, things)
  local piles = {plan.deck}
  if plan.tokens and plan.tokens.lx ~= Layout.TOKENS.x then piles[2] = plan.tokens end -- not in the bag's own place
  local before = #piles
  for _, c in ipairs(plan.commanders) do piles[#piles + 1] = c end
  for i, p in ipairs(piles) do
    for _, t in ipairs(things) do if not clear(p, t) then error("lands on something") end end
    for j, q in ipairs(piles) do
      local zone = plan.zone and i > before and j > before
      if i ~= j and not zone and not clear(p, {lx = q.lx, lz = q.lz, hx = 1.1, hz = 1.55}) then error("piles touch") end
    end
    if math.abs(p.lx) + Room.HX > Layout.HALF or p.lz + Room.HZ > Layout.D / 2 or p.lz - Room.HZ < MAT_BOTTOM then error("off the mat") end
  end
end

test("on an empty board everything gets its own spot", function()
  for _, name in ipairs({"grave", "exile"}) do -- piles on the spots beside them don't push the deck or the tokens away
    local beside = Room.plan({{lx = SPOTS[name].lx, lz = SPOTS[name].lz, hx = 1.54, hz = 2.142}}, ALL)
    eq({beside.deck.lz, beside.tokens.lz}, {SPOTS.deck.lz, Layout.TOKENS.z})
  end
  eq(Room.plan({{lx = Layout.TOKENS.x, lz = Layout.TOKENS.z, hx = 1.54, hz = 2.142}}, ALL).zone, true) -- nor do tokens the commander above them
  local p = Room.plan({}, ALL)
  eq({p.deck.lx, p.deck.lz}, {SPOTS.deck.lx, SPOTS.deck.lz}); eq(p.zone, true)
  eq({p.commanders[1].lz, p.commanders[2].lz}, {SPOTS.cmdr1.lz, SPOTS.cmdr2.lz})
  eq(p.tokens, {lx = Layout.TOKENS.x, lz = Layout.TOKENS.z}) -- in its place, in the left column
  check(p, {})
end)

test("a taken deck spot sends the new deck to clear mat, clear of tapped cards and dice", function()
  local things = {{lx = SPOTS.deck.lx, lz = SPOTS.deck.lz, hx = 1.1, hz = 1.55}, {lx = 18.5, lz = 12.5, hx = 1.55, hz = 1.1}, {lx = 4, lz = 5, hx = 0.4, hz = 0.4}}
  local p = Room.plan(things, ALL)
  eq(p.deck.lx + Room.HX <= Layout.MAT_RIGHT, true); check(p, things) -- on the mat
end)

test("a taken command spot sends the commanders beside the deck", function()
  local things = {{lx = SPOTS.cmdr1.lx, lz = SPOTS.cmdr1.lz, hx = 1.1, hz = 1.55}}
  local p = Room.plan(things, ALL)
  eq(p.zone, false); check(p, things)
  p = Room.plan({}, {deck = true, commanders = 1, zone = false})
  eq({p.zone, #p.commanders, p.tokens}, {false, 1})
  eq(math.abs(p.commanders[1].lx - p.deck.lx) < 9, true) -- near the deck
end)

test("a second pile of tokens goes on the mat", function()
  local things = {{lx = Layout.TOKENS.x, lz = Layout.TOKENS.z + 0.5, hx = 1.3, hz = 1.3}}
  local p = Room.plan(things, ALL)
  eq(p.tokens.lz > MAT_BOTTOM, true); check(p, things)
end)

test("the token pile has every token, the first on top, and enough cards to stay a pile", function()
  local function pile(n) return Cards.tokens(sample(n), "", {x = 1, y = 2, z = 3, yaw = 0}, "Tokens") end
  local small, large = pile(3), pile(12)
  eq({small.Name, small.Nickname, #small.ContainedObjects, small.Memo, small.Transform.rotZ}, {"Deck", "Tokens", 12, "tokens:4", 0})
  eq({#pile(1).ContainedObjects, #large.ContainedObjects, large.Memo}, {10, 12, "tokens:1"})
  for i = 0, 11 do -- TTS takes from the end of a face-up deck
    eq(small.ContainedObjects[12 - i].Memo, sample(3)[i % 3 + 1].id); eq(large.ContainedObjects[12 - i].Memo, sample(12)[i + 1].id)
  end
end)

test("a full mat has no room", function()
  local things = {}
  for x = -23, 23, 2 do for z = -10, 16, 2 do things[#things + 1] = {lx = x, lz = z, hx = 1.1, hz = 1.55} end end
  eq(Room.plan(things, ALL), nil)
end)

-- Finding a card by its name

local Finder = require("mtg/finder")
local function plain(url) return (url:match("&q=(.*)$"):gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end)) end
local function search(text, list, guessing)
  local data = {}
  for i, name in ipairs(list) do data[i] = {id = uid(i), oracle_id = "o" .. i, name = name, layout = "normal", type_line = ""} end
  return names(Finder.best(text, {data = data}, guessing))
end

test("a search asks for the words as typed, then for how they start", function()
  local urls = Finder.urls("Urza's  Sagq")
  eq({plain(urls[1]), plain(urls[2]), plain(urls[3]), #urls},
    {'name:"Urza\'s" name:"Sagq" game:paper', "name:/\\burz/ name:/\\bsag/ game:paper", "name:/\\bur/ game:paper", 3})
  eq(urls[1]:find("[ \"']"), nil); eq(urls[1]:find("order=edhrec", 1, true) ~= nil, true)
  eq(plain(Finder.urls('x" or t:goblin')[1]), 'name:"x" name:"or" name:"t:goblin" game:paper') -- can't turn into another search
  eq({#Finder.urls(""), #Finder.urls("a"), #Finder.urls("?!"), #Finder.urls("//")}, {0, 0, 0, 0})
end)

test("the exact name comes first, then names with a word that starts like it, then the rest", function()
  eq(search("opt", {"Adopted", "Optimus", "Opt"}), {"Opt", "Optimus", "Adopted"})
  eq(search("bolt", {"Firebolt", "Lightning Bolt", "Bolt Bend"}), {"Lightning Bolt", "Bolt Bend", "Firebolt"})
  eq(search("urzas saga", {"Urza's Saga"}), {"Urza's Saga"})
  eq(search("ice", {"Iceman", "Fire // Ice"}), {"Fire // Ice", "Iceman"})
  eq(#search("a", {"A1", "A2", "A3", "A4", "A5", "A6", "A7", "A8", "A9"}), 8)
end)

test("after a typing mistake the closest names come first and far ones are dropped", function()
  eq(search("omnth", {"Omniscience", "Omnath, Locus of Rage", "Hydra Omnivore"}, true)[1], "Omnath, Locus of Rage")
  eq(search("atraxia", {"Ulalek, Fused Atrocity", "Atraxa, Grand Unifier"}, true), {"Atraxa, Grand Unifier"})
  eq(search("sol rng", {"Solemn Simulacrum", "Sol Ring"}, true), {"Sol Ring"})
  eq(search("xxxxxxxx", {"Sol Ring"}, true), {})
end)

test("a found card has both sides, and art cards are left out", function()
  local found = Finder.best("delver", {data = {{id = uid(1), name = "Delver // Delver", layout = "art_series"},
    {id = uid(2), oracle_id = "o", name = "Delver of Secrets // Insectile Aberration", layout = "transform",
      card_faces = {{name = "Delver of Secrets", type_line = "A"}, {name = "Insectile Aberration", type_line = "B"}}}}})
  eq(#found, 1); eq({found[1].name, found[1].backName, found[1].back}, {"Delver of Secrets", "Insectile Aberration", Archidekt.picture(uid(2), "back")})
end)
