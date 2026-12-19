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
