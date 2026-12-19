-- Reads decks from Archidekt. Pure data, no TTS calls.
-- A card is {id, name, type, front, facts, back, backName, backType, backFacts}; back only if it has a second side.
local Facts = require("mtg/facts") -- new files need slashes in this save: see findings
local Archidekt = {NAME = "Archidekt"}

function Archidekt.deckId(link)
  local rest = tostring(link or ""):lower():gsub("^https?://", ""):gsub("^www%.", "")
  return rest:match("^archidekt%.com/decks/(%d+)") or rest:match("^archidekt%.com/api/decks/(%d+)")
end

function Archidekt.url(id) return "https://archidekt.com/api/decks/" .. id .. "/" end

-- side: "front" or "back". The id is Scryfall's for that printing, so it works for tokens too.
function Archidekt.picture(id, side)
  return "https://card-images.archidekt.com/large/" .. side .. "/" .. id:sub(1, 1) .. "/" .. id:sub(2, 2) .. "/" .. id .. ".jpg"
end

local function list(v) return type(v) == "table" and v or {} end

local function typeLine(o)
  local words, sub = {}, table.concat(list(o.subTypes), " ")
  for _, part in ipairs({list(o.superTypes), list(o.types)}) do
    for _, word in ipairs(part) do words[#words + 1] = word end
  end
  return table.concat(words, " ") .. (sub ~= "" and " — " .. sub or "")
end

local function readCard(entry)
  local card = list(entry.card)
  local o = list(card.oracleCard)
  local name = o.name or card.displayName or "a custom card"
  if type(card.uid) ~= "string" or not card.uid:find("^%x%x%x%x%x%x%x%x%-") then return nil, name end
  local out = {id = card.uid, name = name, type = typeLine(o), front = Archidekt.picture(card.uid, "front"),
    facts = Facts.archidekt(card, 1)}
  local faces = list(o.faces)
  if Facts.twoSided(o.layout) and faces[1] and faces[2] then
    out.name, out.type = faces[1].name or name, typeLine(faces[1])
    out.back, out.backName, out.backType = Archidekt.picture(card.uid, "back"), faces[2].name or name, typeLine(faces[2])
    out.backFacts = Facts.archidekt(card, 2)
  end
  for _, sub in ipairs(list(o.subTypes)) do if sub == "Background" then out.background = true end end
  return out
end

-- Puts a Background behind its commander. With no commander, or more than two, every card goes in the deck, and
-- deck.odd says why: "none" or "many".
function Archidekt.settle(deck)
  local bosses = deck.commanders
  if #bosses == 0 or #bosses > 2 then
    deck.odd = #bosses == 0 and "none" or "many"
    for _, card in ipairs(bosses) do deck.cards[#deck.cards + 1] = card end
    deck.commanders = {}
  elseif #bosses == 2 and bosses[1].background and not bosses[2].background then
    deck.commanders = {bosses[2], bosses[1]}
  end
  return deck
end

-- Returns {name, commanders, cards, skipped, odd}, or nil if this isn't a deck. A card belongs to the
-- first of its categories.
function Archidekt.read(data)
  if type(data) ~= "table" or type(data.cards) ~= "table" then return nil end
  local categories = {}
  for _, c in ipairs(list(data.categories)) do categories[c.name] = c end
  local deck = {name = data.name or "Deck", commanders = {}, cards = {}, skipped = {}}
  for _, entry in ipairs(data.cards) do
    local category = categories[list(entry.categories)[1] or ""] or {}
    if not entry.deletedAt and category.includedInDeck ~= false then
      local card, name = readCard(entry)
      local into = category.isPremier and deck.commanders or deck.cards
      if not card then deck.skipped[#deck.skipped + 1] = name end
      for _ = 1, card and entry.quantity or 0 do into[#into + 1] = card end
    end
  end
  for _, c in ipairs(list(data.customCards)) do
    deck.skipped[#deck.skipped + 1] = type(c) == "table" and c.name or "a custom card"
  end
  return Archidekt.settle(deck)
end

return Archidekt
