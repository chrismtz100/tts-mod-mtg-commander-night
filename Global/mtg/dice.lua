-- The kinds of dice on the table. No TTS calls, except reading a die that has landed.
local Dice = {}

Dice.KINDS = {"d2", "d4", "d6", "d8", "d10", "d12", "d20"}
Dice.MOST = 6 -- in one shot
local OBJECTS = {d2 = "Quarter", d4 = "Die_4", d6 = "Die_6", d8 = "Die_8", d10 = "Die_10", d12 = "Die_12", d20 = "Die_20"}

function Dice.isKind(kind) return OBJECTS[kind] ~= nil end

-- What TTS spawns one from. at = {x, y, z}; tags, memo and colour {r, g, b} are optional.
function Dice.data(kind, at, tags, memo, colour)
  return {Name = OBJECTS[kind], Nickname = kind == "d2" and "Coin (d2)" or kind, Memo = memo or kind, Tags = tags,
    ColorDiffuse = colour and {r = colour[1], g = colour[2], b = colour[3]},
    Transform = {posX = at[1], posY = at[2], posZ = at[3], rotX = math.random(0, 359), rotY = math.random(0, 359),
      rotZ = math.random(0, 359), scaleX = 1, scaleY = 1, scaleZ = 1}}
end

function Dice.isDie(object) return object.type == "Dice" or object.type == "Coin" end

-- What it shows: a number, or "heads" or "tails". Nil if TTS can't say.
function Dice.read(object)
  local n = object.getValue()
  if object.type ~= "Coin" then return n end
  return n == 1 and "heads" or n == 2 and "tails" or nil
end

-- {3, 5} -> "3 + 5 = 8"; {"heads", "tails", "heads"} -> "2 heads, 1 tails"; {14} -> "14"
function Dice.sum(values)
  if #values < 2 then return values[1] and tostring(values[1]) or "" end
  local total, coins, out = 0, {heads = 0, tails = 0}, {}
  for i, v in ipairs(values) do
    if coins[v] then coins[v] = coins[v] + 1 else total = total + (tonumber(v) or 0) end
    out[i] = tostring(v)
  end
  if coins.heads + coins.tails == #values then return coins.heads .. " heads, " .. coins.tails .. " tails" end
  return table.concat(out, " + ") .. " = " .. total
end

-- Who rolled the highest, in this order, and what it was. rolls: colour -> number.
function Dice.highest(order, rolls)
  local best, who = nil, {}
  for _, colour in ipairs(order) do
    local n = rolls[colour]
    if n and (not best or n > best) then best, who = n, {} end
    if n and n == best then who[#who + 1] = colour end
  end
  return who, best
end

return Dice
