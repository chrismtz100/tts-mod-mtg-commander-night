-- Reads decks from Moxfield, in the same form as Archidekt.read gives them. Pure data, no TTS calls.
local Archidekt = require("mtg.archidekt")
local Tokens = require("mtg.tokens")
local Moxfield = {NAME = "Moxfield"}

-- Capitals matter in the id, but not in the rest of the link.
function Moxfield.deckId(link)
  local rest = tostring(link or ""):gsub("^%a+://", ""):gsub("^[wW][wW][wW]%.", "")
  local site, id = rest:match("^([^/]+/[^/]+/)([%w_%-]+)")
  return site and site:lower() == "moxfield.com/decks/" and id or nil
end

function Moxfield.url(id) return "https://api2.moxfield.com/v3/decks/all/" .. id end

local function list(v) return type(v) == "table" and v or {} end

-- Moxfield describes a card as Scryfall does, but under an id of its own.
local function readCard(from)
  if type(from.scryfall_id) ~= "string" or not from.scryfall_id:find("^%x%x%x%x%x%x%x%x%-") then return nil end
  local copy = {}
  for k, v in pairs(from) do copy[k] = v end
  copy.id, copy.card_faces = from.scryfall_id, list(from.card_faces)
  local card = Tokens.card(copy)
  for _, facts in pairs({card.facts, card.backFacts}) do facts.parts = nil end -- Moxfield doesn't say
  card.background = (from.type_line or ""):find("Background", 1, true) ~= nil
  return card
end

-- A board's cards come under keys, in no order: by name here, so that a deck always reads the same.
local function readBoard(board, into, skipped)
  local entries = {}
  for _, entry in pairs(list(list(board).cards)) do
    if type(entry) == "table" and type(entry.card) == "table" then entries[#entries + 1] = entry end
  end
  table.sort(entries, function(a, b)
    local x, y = a.card, b.card
    if x.name ~= y.name then return tostring(x.name) < tostring(y.name) end
    return tostring(x.scryfall_id) < tostring(y.scryfall_id)
  end)
  for _, entry in ipairs(entries) do
    local card = readCard(entry.card)
    if not card then skipped[#skipped + 1] = entry.card.name or "a custom card" end
    for _ = 1, card and entry.quantity or 0 do into[#into + 1] = card end
  end
end

-- Nil if this isn't a deck. Sideboard, maybeboard and companion stay out.
function Moxfield.read(data)
  if type(data) ~= "table" or type(data.boards) ~= "table" then return nil end
  local deck = {name = data.name or "Deck", commanders = {}, cards = {}, skipped = {}}
  readBoard(data.boards.commanders, deck.commanders, deck.skipped)
  readBoard(data.boards.mainboard, deck.cards, deck.skipped)
  return Archidekt.settle(deck)
end

return Moxfield
