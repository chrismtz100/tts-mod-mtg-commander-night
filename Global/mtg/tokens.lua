-- Finds the tokens and emblems a deck makes, from Scryfall's card data. Pure data, no TTS calls.
local Archidekt = require("mtg.archidekt")
local Facts = require("mtg/facts") -- new files need slashes in this save: see findings
local Tokens = {}

Tokens.URL = "https://api.scryfall.com/cards/collection"
local MOST = 75 -- that Scryfall answers about at once

local function inBatches(ids)
  local out = {}
  for i, id in ipairs(ids) do
    if (i - 1) % MOST == 0 then out[#out + 1] = {} end
    out[#out][#out[#out] + 1] = id
  end
  return out
end

-- Lists of ids to ask about, from cards that have an id.
function Tokens.batches(cards)
  local ids, seen = {}, {}
  for _, card in ipairs(cards) do
    if not seen[card.id] then seen[card.id] = true; ids[#ids + 1] = card.id end
  end
  return inBatches(ids)
end

function Tokens.body(ids)
  local out = {}
  for i, id in ipairs(ids) do out[i] = {id = id} end
  return {identifiers = out}
end

local function each(replies, visit)
  for _, reply in ipairs(replies) do
    for _, card in ipairs(type(reply) == "table" and reply.data or {}) do visit(card) end
  end
end

-- The ids of everything these cards make.
function Tokens.made(replies)
  local ids, seen = {}, {}
  each(replies, function(card)
    for _, part in ipairs(card.all_parts or {}) do
      if (part.component == "token" or (part.type_line or ""):find("^Emblem")) and not seen[part.id] then
        seen[part.id] = true
        ids[#ids + 1] = part.id
      end
    end
  end)
  return ids
end

-- A card as Archidekt.read gives them, from Scryfall's data about it.
function Tokens.card(t)
  local card = {id = t.id, name = t.name, type = t.type_line or "", front = Archidekt.picture(t.id, "front"), facts = Facts.scryfall(t, 1)}
  local faces = t.card_faces or {}
  if Facts.twoSided(t.layout) and faces[1] and faces[2] then
    card.name, card.type = faces[1].name, faces[1].type_line or ""
    card.back, card.backName, card.backType = Archidekt.picture(t.id, "back"), faces[2].name, faces[2].type_line or ""
    card.backFacts = Facts.scryfall(t, 2)
  end
  return card
end

-- One card for each different token. Each printing of a token has its own id; oracle_id is shared.
function Tokens.unique(replies)
  local out, seen = {}, {}
  each(replies, function(t)
    local key = t.oracle_id or t.name
    if seen[key] then return end
    seen[key] = true
    out[#out + 1] = Tokens.card(t)
  end)
  return out
end

return Tokens
