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
  eq(Extras.view(HERO, x), {corner = "3 / 4", tone = "plain", turn = false, dead = false})
  Extras.boost(x, 1, 1); Extras.boost(x, 2, 0, true)
  eq(Extras.view(HERO, x), {corner = "6 / 5", tone = "up", pill = "+3 / +1", turn = true, dead = false})
  eq(Extras.endTurn(x), true); eq(Extras.view(HERO, x).corner, "4 / 5"); eq(Extras.endTurn(x), false)
end)

test("the colour follows the sum of both changes", function()
  local x = Extras.new(HERO)
  Extras.boost(x, 2, -1); eq({Extras.view(HERO, x).tone, Extras.view(HERO, x).pill}, {"up", "+2 / −1"})
  Extras.boost(x, -1, 0); eq({Extras.view(HERO, x).tone, Extras.view(HERO, x).pill}, {"plain", "+1 / −1"})
  Extras.boost(x, -4, 0); eq({Extras.view(HERO, x).tone, Extras.view(HERO, x).corner}, {"down", "0 / 3"})
  Extras.boost(x, -1, 0); eq(Extras.view(HERO, x).corner, "−1 / 3")
end)

test("a power of * stays * until someone gives it a number", function()
  local x = Extras.new(ADELINE)
  eq(Extras.view(ADELINE, x).corner, "* / 4")
  Extras.boost(x, 1, 1); eq(Extras.view(ADELINE, x).corner, "*+1 / 5")
  Extras.boost(x, -2, 0); eq(Extras.view(ADELINE, x).corner, "*−1 / 5")
  Extras.boost(x, 2, 0); Extras.set(x, "p", 6); eq(Extras.view(ADELINE, x).corner, "7 / 5")
  Extras.set(x, "p", nil); eq(Extras.view(ADELINE, x).corner, "*+1 / 5")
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
  Extras.damage(x, 1); eq({Extras.view(HERO, x).dead, Extras.view(HERO, x).corner, Extras.view(HERO, x).damage}, {true, "3 / 4", 4})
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

test("a note is cut at 60 letters, not in the middle of one", function()
  local x = Extras.new(HERO)
  Extras.note(x, ("é"):rep(70)); eq(x.note, ("é"):rep(60))
  Extras.note(x, ""); eq(x.note, nil)
end)

test("a card that is neither has no number", function() eq(Extras.view({kind = "other"}, Extras.new({kind = "other"})).corner, nil) end)
