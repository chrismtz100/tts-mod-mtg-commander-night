-- Card controls: reading card data, what is added to a card, and how both are drawn.
local Facts = require("mtg/facts")

-- As Archidekt sends them. A two-sided card has "" at the top level, and its numbers on its faces.
local function archidekt(name, types, more)
  local o = {uid = "o-" .. name, name = name, layout = "normal", superTypes = {}, types = types, subTypes = {}, faces = {}, text = "", power = "", toughness = ""}
  for k, v in pairs(more or {}) do o[k] = v end
  return {uid = "p-" .. name, oracleCard = o}
end
local KUJA = archidekt("Kuja, Genome Sorcerer // Trance Kuja, Fate Defied", {"Creature"}, {layout = "transform", faces = {
  {name = "Kuja, Genome Sorcerer", types = {"Creature"}, power = "3", toughness = "4", text = "Front"},
  {name = "Trance Kuja, Fate Defied", types = {"Creature"}, power = "4", toughness = "6", text = "Back"}}})
local WESTVALE = archidekt("Westvale Abbey // Ormendahl, Profane Prince", {"Land"}, {layout = "transform", faces = {
  {name = "Westvale Abbey", types = {"Land"}, power = "", toughness = "", text = ""},
  {name = "Ormendahl, Profane Prince", types = {"Creature"}, power = "9", toughness = "7", text = "Flying"}}})
local BLADEHOLD = {id = "h", name = "Hero of Bladehold", all_parts = {
  {component = "combo_piece", name = "Hero of Bladehold", type_line = "Creature — Human Knight", id = "h"},
  {component = "token", name = "Soldier", type_line = "Token Creature — Soldier", id = "s"}}}
local JAILER = {id = "j", name = "Palace Jailer", all_parts = {
  {component = "combo_piece", name = "Palace Jailer", type_line = "Creature — Human Soldier", id = "j"},
  {component = "combo_piece", name = "The Monarch", type_line = "Card", id = "m"}}}

test("a creature's numbers come from Archidekt, and empty ones are left out", function()
  local f = Facts.archidekt(archidekt("Psychosis Crawler", {"Artifact", "Creature"}, {power = "*", toughness = "*", text = "Text"}), 1)
  eq({f.id, f.oracle, f.name, f.kind, f.power, f.toughness, f.text}, {"p-Psychosis Crawler", "o-Psychosis Crawler", "Psychosis Crawler", "creature", "*", "*", "Text"})
  eq(f.loyalty, nil); eq(f.parts, nil)
  local w = Facts.archidekt(archidekt("Liliana", {"Planeswalker"}, {loyalty = 3}), 1)
  eq({w.kind, w.loyalty, w.power}, {"walker", "3"})
end)

test("each side of a two-sided card has its own numbers", function()
  eq({Facts.archidekt(KUJA, 1).power, Facts.archidekt(KUJA, 2).power, Facts.archidekt(KUJA, 2).name}, {"3", "4", "Trance Kuja, Fate Defied"})
  eq(Facts.archidekt(WESTVALE, 1).power, nil); eq(Facts.archidekt(WESTVALE, 1).kind, "other"); eq(Facts.archidekt(WESTVALE, 2).kind, "creature")
end)

test("a card from Scryfall gives the same facts", function()
  local f = Facts.scryfall({id = "t", oracle_id = "o", name = "Soldier", type_line = "Token Creature — Soldier", power = "1", toughness = "1", oracle_text = "", layout = "token"}, 1)
  eq({f.id, f.oracle, f.kind, f.power, f.toughness, f.text}, {"t", "o", "creature", "1", "1"}); eq(f.parts, {})
  local two = {id = "t", oracle_id = "o", name = "A // B", layout = "transform", card_faces = {{name = "A", type_line = "Battle — Siege", defense = "5"}, {name = "B", type_line = "Legendary Planeswalker — X", loyalty = "4"}}}
  eq({Facts.scryfall(two, 1).kind, Facts.scryfall(two, 1).defense, Facts.scryfall(two, 2).kind, Facts.scryfall(two, 2).loyalty}, {"battle", "5", "walker", "4"})
end)

test("a planeswalker's costs are read from its text", function()
  eq(Facts.costs("+1: Create three tokens.\n−3: Destroy.\n−7: You get an emblem."), {"+1", "−3", "−7"})
  eq(Facts.costs("[+2]: A.\n0: B.\n-X: C.\nWhenever +1: no"), {"+2", "0", "−X"})
  eq(Facts.costs("{T}: Add {C}."), {}); eq(Facts.costs(nil), {})
end)

test("tokens, emblems and statuses are parts; the card itself and other cards aren't", function()
  eq(Facts.parts(BLADEHOLD), {{id = "s", name = "Soldier"}})
  eq(Facts.parts(JAILER), {{id = "m", name = "The Monarch", one = true}})
  eq(Facts.parts({all_parts = {{component = "combo_piece", name = "Night's Whisper", type_line = "Sorcery", id = "x"},
    {component = "meld_part", name = "Bruna", type_line = "Creature", id = "y"}}}), {})
  eq(Facts.parts({all_parts = {{component = "combo_piece", name = "Undercity // The Initiative", type_line = "Dungeon — Undercity // Card", id = "u"},
    {component = "combo_piece", name = "The Ring // The Ring Tempts You", type_line = "Emblem // Card", id = "r"}}}),
    {{id = "u", name = "Undercity // The Initiative", one = true}, {id = "r", name = "The Ring // The Ring Tempts You"}})
end)

-- What is added to a card

local Extras = require("mtg/extras")
local HERO = {name = "Hero of Bladehold", kind = "creature", power = "3", toughness = "4"}
local ADELINE = {name = "Adeline", kind = "creature", power = "*", toughness = "4"}
local ELSPETH = {name = "Elspeth", kind = "walker", loyalty = "4", text = "+1: A.\n−3: B.\n−7: C."}

test("boosts add up, and those for the turn end with it", function()
  local x = Extras.new(HERO)
  eq(Extras.view(HERO, x), {power = "3", toughness = "4", corner = "3/4", tone = "plain", turn = false, dead = false})
  Extras.boost(x, 1, 1); Extras.boost(x, 2, 0, true)
  eq(Extras.view(HERO, x), {power = "6", toughness = "5", corner = "6/5", tone = "up", pill = "+3 / +1", turn = true, dead = false})
  eq(Extras.endTurn(x), true); eq(Extras.view(HERO, x).corner, "4/5"); eq(Extras.endTurn(x), false)
end)

test("the colour follows the sum of both changes", function()
  local x = Extras.new(HERO)
  Extras.boost(x, 2, -1); eq({Extras.view(HERO, x).tone, Extras.view(HERO, x).pill}, {"up", "+2 / −1"})
  Extras.boost(x, -1, 0); eq({Extras.view(HERO, x).tone, Extras.view(HERO, x).pill}, {"plain", "+1 / −1"})
  Extras.boost(x, -4, 0); eq({Extras.view(HERO, x).tone, Extras.view(HERO, x).corner}, {"down", "0/3"})
  Extras.boost(x, -1, 0); eq(Extras.view(HERO, x).corner, "−1/3")
end)

test("a power of * stays * until someone gives it a number", function()
  local x = Extras.new(ADELINE)
  eq(Extras.view(ADELINE, x).corner, "*/4")
  Extras.boost(x, 1, 1); eq(Extras.view(ADELINE, x).corner, "*+1/5")
  Extras.boost(x, -2, 0); eq(Extras.view(ADELINE, x).corner, "*−1/5")
  Extras.boost(x, 2, 0); Extras.set(x, "p", 6); eq(Extras.view(ADELINE, x).corner, "7/5")
  Extras.set(x, "p", nil); eq(Extras.view(ADELINE, x).corner, "*+1/5")
end)

test("loyalty starts at the printed number and never goes below 0", function()
  local x = Extras.new(ELSPETH)
  eq(Extras.view(ELSPETH, x).corner, "4")
  eq({Extras.can(x, "+1"), Extras.can(x, "0"), Extras.can(x, "−3"), Extras.can(x, "−7"), Extras.can(x, "−X")}, {true, true, true, false, false})
  Extras.loyalty(x, -9); eq(Extras.view(ELSPETH, x).corner, "0")
  eq(Extras.view({kind = "battle", defense = "5"}, Extras.new({kind = "battle", defense = "5"})).corner, "5")
  eq({Extras.amount("+1"), Extras.amount("−3"), Extras.amount("0")}, {1, -3, 0})
end)

test("damage up to the toughness marks the card and nothing else", function()
  local x = Extras.new(HERO)
  Extras.damage(x, 3); eq(Extras.view(HERO, x).dead, false)
  Extras.damage(x, 1); eq({Extras.view(HERO, x).dead, Extras.view(HERO, x).corner, Extras.view(HERO, x).damage}, {true, "3/4", 4})
  Extras.damage(x, -9); eq(Extras.view(HERO, x).damage, nil)
  local star = Extras.new(ADELINE); Extras.damage(star, 1); Extras.endTurn(star); eq(star.damage, 0)
end)

test("a counter goes away at 0, and there are at most eight kinds", function()
  local x = Extras.new(HERO)
  Extras.counter(x, "Burden", 1); Extras.counter(x, "Burden", 1); eq(x.counters, {{name = "Burden", n = 2}})
  Extras.counter(x, "Burden", -2); eq(x.counters, {}); Extras.counter(x, "Burden", -1); eq(x.counters, {})
  for i = 1, 9 do Extras.counter(x, "Kind " .. i, 1) end
  eq(#x.counters, 8)
  x = Extras.new(HERO); Extras.counter(x, ("n"):rep(40), 1); eq(#x.counters[1].name, 24)
end)

test("a keyword is added, and taken away again", function()
  local x = Extras.new(HERO)
  Extras.word(x, "Flying"); Extras.word(x, "Reach"); eq(x.words, {"Flying", "Reach"})
  Extras.word(x, "Flying"); eq(x.words, {"Reach"})
end)

test("the other side keeps what was added, and loyalty only if it has some itself", function()
  local x = Extras.new({kind = "walker", loyalty = "4"})
  Extras.loyalty(x, 2); Extras.counter(x, "Burden", 1); Extras.set(x, "p", 7)
  local same = Extras.carry(x, {kind = "walker", loyalty = "5"}, "walker")
  eq({same.loyalty, same.counters[1].n, same.setP}, {6, 1, nil})
  eq(Extras.carry(x, {kind = "creature", power = "1", toughness = "1"}, "walker").loyalty, nil)
  eq(Extras.carry(Extras.new({kind = "creature"}), {kind = "walker", loyalty = "5"}, "creature").loyalty, 5)
end)
test("a defeated battle's other side starts with its own loyalty", function()
  local x = Extras.new({kind = "battle", defense = "5"}); Extras.loyalty(x, -5)
  eq(Extras.carry(x, {kind = "walker", loyalty = "4"}, "battle").loyalty, 4)
end)
test("a planeswalker whose loyalty is X starts at 0, so that it can be set", function()
  eq(Extras.new({kind = "walker", loyalty = "X"}).loyalty, 0); eq(Extras.new({kind = "other"}).loyalty, nil)
end)
test("a typed number counts for the colour, if there is a printed one to compare with", function()
  local x = Extras.new(HERO)
  Extras.make(x, "p", 9); eq({Extras.view(HERO, x).corner, Extras.view(HERO, x).tone, Extras.view(HERO, x).pill}, {"9/4", "up"})
  Extras.make(x, "p", 1); eq(Extras.view(HERO, x).tone, "down")
  local star = Extras.new(ADELINE); Extras.make(star, "p", 9); eq(Extras.view(ADELINE, star).tone, "plain")
end)
test("a note is cut at 60 letters, not in the middle of one", function()
  local x = Extras.new(HERO)
  Extras.note(x, ("é"):rep(70)); eq(x.note, ("é"):rep(60))
  Extras.note(x, ""); eq(x.note, nil)
end)

test("a card that is neither has no number", function() eq(Extras.view({kind = "other"}, Extras.new({kind = "other"})).corner, nil) end)

test("a stat that is printed shows, whatever the card's type", function()
  local function corner(facts) return Extras.view(facts, Extras.new(facts)).corner end
  eq(corner({kind = "other", power = "3", toughness = "3"}), "3/3") -- a Vehicle
  eq(corner({kind = "other", loyalty = "5"}), "5"); eq(corner({kind = "other", defense = "4"}), "4")
end)
test("a land shows power and toughness once it is given some, and not before", function()
  local land = {kind = "other"}
  local x = Extras.new(land)
  eq(Extras.view(land, x).corner, nil); eq(Extras.creature(land, x), false)
  Extras.boost(x, 1, 1); eq({Extras.view(land, x).corner, Extras.view(land, x).pill, Extras.creature(land, x)}, {"1/1", "+1 / +1", false})
  Extras.boost(x, -1, -1); eq(Extras.view(land, x).corner, nil)
  Extras.make(x, "p", 4); Extras.make(x, "t", 5); eq({Extras.view(land, x).corner, Extras.creature(land, x)}, {"4/5", true})
  Extras.make(x, "p", nil); Extras.make(x, "t", nil); eq(Extras.view(land, x).corner, nil)
end)
test("a planeswalker that is a creature too shows both", function()
  local x = Extras.new(ELSPETH)
  Extras.make(x, "p", 4); Extras.make(x, "t", 4); Extras.loyalty(x, 1)
  local v = Extras.view(ELSPETH, x)
  eq({v.corner, v.count, v.second}, {"5", "5", "4/4"})
end)

-- The panel on a card

local CardPanel = require("mtg/panels/card")
local CardWindow = require("mtg/panels/cardwindow")
local Marker = require("mtg.marker")
local function window(facts, x, more)
  local view = {colour = "Red", facts = facts, x = x or Extras.new(facts)}
  for k, v in pairs(more or {}) do view[k] = v end
  return CardWindow.document(view)
end
local function panel(facts, x, viewers, listing) return CardPanel.document(facts, x or Extras.new(facts), viewers or {"Red"}, listing or {}).nodes end
local function says(nodes, id) local n = nodes[id .. ".t"] or nodes[id]; return n and (n.props.text or n.props.label) end

test("a creature shows its numbers, and what was added above them", function()
  local n = panel(HERO)
  eq({says(n, "corner"), n.pill, n.damage, n.note}, {"3/4"})
  local x = Extras.new(HERO)
  Extras.boost(x, 1, 1, true); Extras.damage(x, 2); Extras.word(x, "Flying"); Extras.counter(x, "Burden", 3); Extras.note(x, "Mine")
  n = panel(HERO, x)
  eq({says(n, "corner"), says(n, "pill"), says(n, "pill.turn"), says(n, "damage"), says(n, "word.1"), says(n, "counter.1"), says(n, "note")},
    {"4/5", "+1 / +1", "this turn", "Damage 2", "Flying", "Burden 3", "Mine"})
end)

test("the numbers are about as large as the printed ones, and lie over them", function()
  for _, facts in ipairs({HERO, ELSPETH, {kind = "creature", power = "12", toughness = "12"}}) do
    local at = panel(facts).corner.style
    local left, top = at.left - 176, at.top - 60 -- of the card, which is 220 by 306; the printed box is 41 by 22, at 167, 271
    eq({at.width <= 56, at.height <= 26, left <= 167, left + at.width >= 208, left + at.width <= 220, top <= 271, top + at.height >= 293, top + at.height <= 306},
      {true, true, true, true, true, true, true, true})
  end
end)
test("power and toughness can each be clicked, and loyalty as a whole", function()
  local n = panel(HERO)
  eq({n["stat.p"].events["pointer-down"] ~= nil, n["stat.t"] ~= nil, n["stat.l"]}, {true, true})
  eq(n["stat.p"].style.left + n["stat.p"].style.width, n["stat.t"].style.left) -- they don't overlap
  n = panel(ELSPETH); eq({n["stat.p"], n["stat.l"] ~= nil}, {nil, true})
  eq(panel({kind = "other"})["stat.p"], nil)
end)

test("loyalty stays in the corner, with power and toughness above it, each with its own clicks", function()
  local x = Extras.new(ELSPETH); Extras.boost(x, 1, 1)
  local n = panel(ELSPETH, x)
  eq({says(n, "corner"), says(n, "second"), says(n, "pill")}, {"4", "1/1", "+1 / +1"})
  eq(n["stat.p"].style.top + n["stat.p"].style.height <= n["stat.l"].style.top, true)
  eq(n.pill.style.top + n.pill.style.height <= n["stat.p"].style.top, true)
end)
test("the buttons beside a card end where the card does, whatever it has", function()
  local facts = {kind = "walker", loyalty = "4", text = "+1: a\n0: b\n−2: c\n−3: d\n−9: e", parts = {{id = "s", name = "Soldier"}}}
  local more = panel(facts).more.style
  eq(more.top + more.height <= 306, true)
end)
test("every card can have every kind of counter", function()
  local function kinds(facts)
    local out = {}
    for id, node in pairs(window(facts, nil, {page = "counter"}).nodes) do if id:find("^win%.kind") then out[node.props.label] = true end end
    return out
  end
  local land = kinds({kind = "other", name = "Forest", parts = {}})
  eq({land.Loyalty, land.Defense, land.Burden}, {true, true, true})
  local walker = kinds({kind = "walker", name = "Jace", loyalty = "3", parts = {}})
  eq({walker.Loyalty, walker.Defense}, {nil, true}) -- its loyalty is on the first page
  eq(window({kind = "other", name = "Forest", parts = {}}).nodes["win.both.up"] ~= nil, true)
end)

test("a planeswalker has a button for each cost, grey if it can't be paid", function()
  local n = panel(ELSPETH)
  eq({says(n, "cost.1"), says(n, "cost.2"), says(n, "cost.3"), n["boost.up"] ~= nil}, {"+1", "−3", "−7", true})
  eq({n["cost.1"].props.enabled, n["cost.2"].props.enabled, n["cost.3"].props.enabled}, {true, true, false})
  eq(panel({kind = "walker", loyalty = "3", text = "−X: A."})["cost.1"].props.enabled, true) -- opens the window
end)

test("Tokens is there only if the card has something to bring out", function()
  local other = {kind = "other", parts = {}}
  eq({panel(other).tokens, panel(other).corner, says(panel(other), "more")}, {nil, nil, "More"})
  eq(says(panel({kind = "other", parts = {{id = "s", name = "Soldier"}}}), "tokens"), "Tokens")
  eq(says(panel({kind = "other", parts = {{id = "m", name = "The Monarch", one = true}}}), "tokens"), "The Monarch")
  eq(says(panel({kind = "other", parts = {{id = "u", name = "Undercity // The Initiative", one = true}}}), "tokens"), "The Initiative")
  local two = {kind = "other", parts = {{id = "a", name = "Soldier"}, {id = "b", name = "Elf"}}}
  local n = panel(two, nil, {"Red", "Blue"}, {"Red"})
  eq({n.side.props.visibleTo, n.list.props.visibleTo, says(n, "part.2")}, {"Blue", "Red", "Elf"})
end)

test("the panel is higher while someone has its buttons, to be above the cards beside it", function()
  local facts = {kind = "creature", power = "1", toughness = "1"}
  local function height(viewers) local _, place = CardPanel.document(facts, Extras.new(facts), viewers, {}); return place.position[2] end
  eq(height({"Red"}) > height({}), true)
end)
test("those who may not press see the numbers and no buttons", function()
  local n = panel(HERO, nil, {})
  eq({n.side.props.visible, n.corner.props.visible}, {false})
  eq(panel(HERO, nil, {"Red"}).side.props.visibleTo, "Red")
end)

test("the pointer is on a card or its buttons, also when the card is tapped", function()
  local function over(yaw, x, z) return CardPanel.covers({x = 10, z = 5, yaw = yaw, size = 1.4}, x, z) end
  eq({over(180, 10, 5), over(180, 13, 6), over(180, 6, 5), over(180, 10, 9)}, {true, true, false, false}) -- the buttons are on its right
  eq({over(270, 10, 2), over(270, 10, 9), over(0, 7, 5), over(0, 14, 5)}, {true, false, true, false})
end)

test("a faint button left of the card hides its overlay; then only that button is left, for who points at it", function()
  local x = Extras.new(HERO); x.note = "Hi"
  local eye = panel(HERO, x, {"Red"}).overlay
  eq({eye.props.visibleTo, eye.style.opacity < 0.5, eye.props.help}, {"Red", true, "Hide the overlay of this card"})
  eq(panel(HERO, x, {}).overlay.props.visible, false)
  x.hidden = true
  local n, count = panel(HERO, x, {"Red"}, {"Red"}), 0
  for _ in pairs(n) do count = count + 1 end
  eq({count, n.overlay.props.visibleTo, n.overlay.props.help}, {2, "Red", "Show the overlay of this card"}) -- and the root
  eq(panel(HERO, x, {}).overlay.props.visible, false)
end)
test("the pointer is still on the card's controls on the way to that button", function()
  local function over(x) return CardPanel.covers({x = 0, z = 0, yaw = 180, size = 1}, x, 1.3) end
  eq({over(-1.3), over(-1.5), over(-2)}, {true, true, false})
end)

-- The window
local BEAR = {kind = "creature", name = "Bear", power = "2", toughness = "2", parts = {{id = "t", name = "Cub"}, {id = "m", name = "The Monarch", one = true}}}

test("the first page goes from the numbers to tokens, keywords, printings and the rest", function()
  local n = window(BEAR).nodes
  local parent = {}
  for id, node in pairs(n) do for _, child in ipairs(node.children or {}) do parent[child] = id end end
  local function top(id) local y = 0 while id ~= "root" do y = y + n[id].style.top; id = parent[id] end return y end
  local last = -1
  for _, id in ipairs({"win.close", "win.p.up", "win.both.up", "win.turn.on", "win.part.1.1", "win.word.1", "win.page.prints", "win.page.counter"}) do
    eq({id, n[id] ~= nil and top(id) > last}, {id, true}); last = top(id)
  end
  eq({n["win.part.1.3"] ~= nil, n["win.part.2.1"] ~= nil, n["win.part.2.2"]}, {true, true, nil}) -- one Monarch only
  for i = 1, 8 do eq(n["win.word." .. i].props.label, Marker.KEYWORDS[i]) end
  eq({n["win.word.9"], n["win.words.all"].props.label, n["win.words.few"]}, {nil, "View More"})
  local all = window(BEAR, nil, {words = true}).nodes
  for i, name in ipairs(Marker.KEYWORDS) do eq(all["win.word." .. i].props.label, name) end
  eq({all["win.words.all"], all["win.words.few"].props.label}, {nil, "View less"})
  eq({n["win.word.16"], n["win.flip"], n["win.loyal.up"]}, {}) -- nothing that isn't for this card
  for id in pairs(n) do eq(id:find("print.", 1, true), nil) end -- no printings until someone asks
end)
test("only who opened it sees a window", function() eq(window(BEAR).nodes.root.props.visibleTo, "Red") end)
test("a planeswalker's window has its loyalty and costs, and a two-sided card can be flipped", function()
  local n = window({kind = "walker", name = "Jace", loyalty = "3", text = "+2: a\n−12: b\n−X: c", parts = {}}, nil, {flips = true}).nodes
  eq({n["win.loyal.up"] ~= nil, n["win.cost.1"].props.label, n["win.cost.2"].props.enabled, n["win.cost.3"], n["win.flip"] ~= nil, n["win.p.up"] ~= nil},
    {true, "+2", false, nil, true, true})
end)
test("keywords on the card are marked, and so is the switch", function()
  local x = Extras.new(BEAR); Extras.word(x, "Haste")
  local n = window(BEAR, x, {turnOnly = true}).nodes
  eq(n["win.word.8"].style.background ~= n["win.word.1"].style.background, true)
  eq(n["win.turn.on"].style.background ~= n["win.turn.off"].style.background, true)
end)
test("a card that makes many things lists three, and the rest on a page of their own", function()
  local facts = {kind = "other", name = "Maker", parts = {}}
  for i = 1, 9 do facts.parts[i] = {id = "t" .. i, name = "Token " .. i} end
  local n = window(facts).nodes
  eq({n["win.part.3.1"] ~= nil, n["win.part.4.1"], n["win.page.parts"].props.label}, {true, nil, "All 9"})
  n = window(facts, nil, {page = "parts"}).nodes
  eq({n["win.part.9.3"] ~= nil, n["win.back"] ~= nil, n["win.word.1"]}, {true, true})
end)

test("the window never gets so tall that it slides under the menu of TTS", function()
  local parts = {}
  for i = 1, 9 do parts[i] = {id = "t" .. i, name = "Token " .. i} end
  for _, facts in ipairs({{kind = "walker", loyalty = "3", text = "+1: a\n−2: b"}, {kind = "creature", power = "1", toughness = "1"}, {kind = "other"}}) do
    facts.name, facts.parts = "Card", parts
    for _, words in ipairs({false, true}) do
      local n = window(facts, nil, {words = words, flips = true}).nodes
      eq({n.root.style.height <= 820, n["win.page.parts"] ~= nil}, {true, true}) -- seen in TTS: 84 from the top of about 906
    end
  end
end)

test("printings come nine to a page, from batches of 175", function()
  eq({CardWindow.pageOf(138), CardWindow.pageOf(809), CardWindow.pageOf(9), CardWindow.pageOf(1)}, {16, 90, 1, 1})
  eq(CardWindow.batchOf(1), {1}); eq(CardWindow.batchOf(20), {1, 2}); eq(CardWindow.batchOf(21), {2})
  eq(CardWindow.batchOf(20, 175), {1}) -- there is no second one
end)
test("the printings show nine with set and year, the one in use in gold, and which page this is", function()
  local found = {}
  for i = 1, 9 do found[i] = {id = "p" .. i, label = "Set " .. i .. " 2018"} end
  found[8].label = "Marvel Super Heroes Commander 2018"
  local facts = {kind = "other", id = "p2", name = "Sol Ring", parts = {}}
  local n = window(facts, nil, {page = "prints", at = 2, total = 138, found = found}).nodes
  eq({n["win.print.9"].props.label, n["printspage"].props.text, n["win.print.10"]}, {"Set 9 2018", "Page 2 of 16"})
  eq({n["win.print.8"].props.label, n["win.print.8"].props.help}, {"Marvel Super… 2018", "Marvel Super Heroes Commander 2018"}) -- the year stays
  eq({n["print.2"].style.borderColor == CardWindow.GOLD, n["print.1"].style.borderColor == CardWindow.GOLD}, {true, false})
  eq({n["win.prints.newer"].props.enabled ~= false, n["win.prints.older"].props.enabled ~= false}, {true, true})
  n = window(facts, nil, {page = "prints", at = 16, total = 138, found = {found[1]}}).nodes
  eq({n["win.prints.newer"].props.enabled ~= false, n["win.prints.older"].props.enabled ~= false, n["win.print.2"]}, {true, false})
  n = window(facts, nil, {page = "prints", at = 1, note = "Scryfall is busy.", failed = true}).nodes
  eq({n["printsnote"].props.text, n["win.prints.again"] ~= nil}, {"Scryfall is busy.", true})
end)
