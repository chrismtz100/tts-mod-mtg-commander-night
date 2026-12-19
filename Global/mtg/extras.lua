-- What players add to a card, and the numbers that gives. Pure data, no TTS calls.
-- Extras are {p, t, tp, tt, loyalty, damage, words, counters = {{name, n}}, note, setP, setT, hidden}: tp, tt and damage end
-- with the turn; setP and setT stand in for a printed "*". hidden: none of it shows on the card.
local State = require("mtg.state")
local Extras = {}

Extras.MOST_COUNTERS, Extras.MOST_NOTE = 8, 60
local MOST = 9999
local function limit(n, least) return math.max(least or -MOST, math.min(MOST, n)) end

function Extras.new(facts)
  local counts = facts.kind == "walker" or facts.kind == "battle" or facts.loyalty or facts.defense -- the printed number may be "X"
  return {p = 0, t = 0, tp = 0, tt = 0, damage = 0, words = {}, counters = {}, loyalty = tonumber(facts.loyalty or facts.defense) or counts and 0 or nil}
end

function Extras.boost(x, dp, dt, turnOnly)
  if turnOnly then x.tp, x.tt = limit(x.tp + dp), limit(x.tt + dt) else x.p, x.t = limit(x.p + dp), limit(x.t + dt) end
end

function Extras.loyalty(x, by) x.loyalty = limit((x.loyalty or 0) + by, 0) end
function Extras.damage(x, by) x.damage = limit(x.damage + by, 0) end
function Extras.set(x, which, n) x[which == "p" and "setP" or "setT"] = n and limit(math.floor(n)) or nil end

-- Makes the number on the corner n, with what was added. Nil for the printed one again.
function Extras.make(x, which, n)
  Extras.set(x, which, n and n - (which == "p" and x.p + x.tp or x.t + x.tt))
end

function Extras.word(x, name)
  for i, word in ipairs(x.words) do if word == name then table.remove(x.words, i) return end end
  x.words[#x.words + 1] = name
end

function Extras.counter(x, name, by)
  name = State.cut(name, 24)
  for i, c in ipairs(x.counters) do
    if c.name == name then
      c.n = limit(c.n + by)
      if c.n <= 0 then table.remove(x.counters, i) end
      return
    end
  end
  if by > 0 and name ~= "" and #x.counters < Extras.MOST_COUNTERS then x.counters[#x.counters + 1] = {name = name, n = by} end
end

function Extras.note(x, text)
  text = State.cut(text, Extras.MOST_NOTE)
  x.note = text ~= "" and text or nil
end

-- For the other side of a two-sided card: what was added stays, what stood in for that side's own numbers doesn't.
-- was: the kind of the side it had. A battle's defense isn't the loyalty of what it turns into.
function Extras.carry(x, facts, was)
  local new = Extras.new(facts)
  for _, name in ipairs({"p", "t", "tp", "tt", "damage", "words", "counters", "note", "hidden"}) do new[name] = x[name] end
  if new.loyalty and x.loyalty and facts.kind == was then new.loyalty = x.loyalty end
  return new
end

-- Returns whether anything ended.
function Extras.endTurn(x)
  local some = x.tp ~= 0 or x.tt ~= 0 or x.damage ~= 0
  x.tp, x.tt, x.damage = 0, 0, 0
  return some
end

-- What paying a cost such as "−3" does to the loyalty. Nil for "−X".
function Extras.amount(cost) return tonumber((cost:gsub("−", "-"):gsub("^%+", ""))) end
function Extras.can(x, cost)
  local by = Extras.amount(cost)
  return by ~= nil and (x.loyalty or 0) + by >= 0
end

local function number(n) return n < 0 and "−" .. -n or tostring(n) end
local function signed(n) return n < 0 and number(n) or "+" .. n end

-- A number on the corner: the printed one, or the one that stands in for it, with what was added.
local function total(printed, instead, added)
  local base = instead or tonumber(printed)
  if base then return number(base + added), base + added end
  return printed .. (added ~= 0 and signed(added) or "")
end

-- How far a typed number is from the printed one. Nothing can be said of a printed "*".
local function apart(printed, instead) return instead and tonumber(printed) and instead - tonumber(printed) or 0 end

-- Does it count as a creature for "Boost all"? Also a land or such that someone typed a power or toughness for.
function Extras.creature(facts, x) return facts.kind == "creature" or x ~= nil and (x.setP or x.setT) ~= nil end

-- What the card shows, whatever its type: power and toughness if they are printed or someone gave it some, and the
-- count (loyalty or defense) if it has one. corner is what goes over the printed number; second goes above that, on a
-- card with both. tone and dead are about power and toughness. tone: "up", "down" or "plain". turn: part of it ends with the turn. dead: damaged as much as it can take.
function Extras.view(facts, x)
  local out = {tone = "plain", turn = x.tp ~= 0 or x.tt ~= 0, dead = false, damage = x.damage > 0 and x.damage or nil}
  local p, t = x.p + x.tp, x.t + x.tt
  local count = x.loyalty and number(x.loyalty)
  if facts.kind == "creature" or facts.power or facts.toughness or x.setP or x.setT or p ~= 0 or t ~= 0 then
    local power = total(facts.power or "0", x.setP, p)
    local toughness, n = total(facts.toughness or "0", x.setT, t)
    out.power, out.toughness, out.corner = power, toughness, power .. "/" .. toughness
    if p ~= 0 or t ~= 0 then out.pill = signed(p) .. " / " .. signed(t) end
    local change = p + t + apart(facts.power, x.setP) + apart(facts.toughness, x.setT)
    out.tone = change > 0 and "up" or change < 0 and "down" or "plain"
    out.dead = x.damage > 0 and n ~= nil and x.damage >= n
  end
  if count then out.count, out.second, out.corner = count, out.corner, count end
  return out
end

return Extras
