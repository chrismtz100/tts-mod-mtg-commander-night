-- What is printed on a card, from Archidekt's data, or Scryfall's and Moxfield's, which look alike. Pure data, no TTS calls.
-- Facts are {id, oracle, side ("back" for the other side of a two-sided card), name, kind, power, toughness, loyalty, defense, text, parts}. Numbers are texts, since a
-- power can be "*". What a card doesn't have is nil. parts, what it can bring out, is nil until it is known.
local Facts = {}

local TWO_SIDED = {transform = true, modal_dfc = true, double_faced_token = true, reversible_card = true}
function Facts.twoSided(layout) return TWO_SIDED[layout] == true end

local function list(v) return type(v) == "table" and v or {} end
local function value(v)
  if type(v) == "number" then return string.format("%g", v) end
  if type(v) == "string" and v ~= "" then return v end
end

-- from: the card or one of its sides. types: its type line.
local function facts(id, oracle, name, types, from, text, side)
  local kind = types:find("Creature") and "creature" or types:find("Planeswalker") and "walker" or types:find("Battle") and "battle" or "other"
  return {id = id, oracle = oracle, side = side == 2 and "back" or nil, name = name, kind = kind, power = value(from.power), toughness = value(from.toughness),
    loyalty = value(from.loyalty), defense = value(from.defense), text = value(text)}
end

-- The text of a card with two parts on one side, such as an adventure, is only on the parts.
local function joined(card, faces, field)
  if value(card[field]) then return card[field] end
  local out = {}
  for _, face in ipairs(faces) do if value(face[field]) then out[#out + 1] = face[field] end end
  return table.concat(out, "\n//\n")
end

function Facts.archidekt(card, side)
  local o = list(card.oracleCard)
  local faces = list(o.faces)
  local from = TWO_SIDED[o.layout] and faces[side] or o
  return facts(card.uid, value(o.uid), from.name or o.name or "", table.concat(list(from.types), " "), from,
    from == o and joined(o, faces, "text") or from.text, from ~= o and side)
end

function Facts.scryfall(card, side)
  local faces = list(card.card_faces)
  local from = TWO_SIDED[card.layout] and faces[side] or card
  local out = facts(card.id, card.oracle_id or from.oracle_id, from.name or card.name or "", from.type_line or "", from,
    from == card and joined(card, faces, "oracle_text") or from.oracle_text, from ~= card and side)
  out.parts = Facts.parts(card)
  return out
end

-- There is only one of these on the table.
local ONE = {["The Monarch"] = true, ["Undercity // The Initiative"] = true, ["Day // Night"] = true}

-- The tokens, emblems, dungeons and status cards among what Scryfall says belongs to a card.
function Facts.parts(card)
  local out, seen = {}, {}
  for _, part in ipairs(list(card.all_parts)) do
    local types = part.type_line or ""
    if part.id ~= card.id and not seen[part.id]
      and (part.component == "token" or types:find("^Emblem") or types:find("^Dungeon") or types:find("^Card")) then
      seen[part.id] = true
      out[#out + 1] = {id = part.id, name = part.name, one = ONE[part.name]}
    end
  end
  return out
end

-- The costs of a planeswalker's abilities, in order: "+1", "−3", "0" or "−X".
function Facts.costs(text)
  local out = {}
  for line in (text or ""):gmatch("[^\n]+") do -- "(.-)\n" is "too complex" for TTS on a long text
    local sign, n = line:gsub("−", "-"):match("^%[?([%+%-]?)([%dX]+)%]?:")
    if n then out[#out + 1] = (sign == "-" and "−" or sign) .. n end
  end
  return out
end

return Facts
