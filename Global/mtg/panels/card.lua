-- What shows on a card: its numbers and what was added to it, for everyone; and beside it, for who points at it,
-- the buttons used most. 100 pixels are one of the card's own units: the card is 220 by 306.
local Extras = require("mtg/extras") -- new files need slashes in this save: see findings
local Facts = require("mtg/facts")
local Kit = require("mtg.panels.kit")
local Layout = require("mtg.layout")
local CardPanel = {}

-- The card is in the middle, so that the panel turns with it. The buttons are right of it.
local CARD_W, CARD_H = 220, 306
local SIDE, GAP, TALL, NEXT = 170, 6, 54, 59
local WIDTH, HEIGHT = CARD_W + 2 * (GAP + SIDE), CARD_H + 2 * 60
local LEFT, TOP = GAP + SIDE, 60 -- of the card
local RIGHT, BOTTOM = LEFT + CARD_W, TOP + CARD_H
local EYE = 34 -- the button left of the card
-- Higher while the buttons are there: they must be above the cards beside this one.
local function place(high)
  return {space = "object", width = WIDTH, height = HEIGHT, position = {0, high and 1.2 or 0.3, 0}, rotation = {90, 180, 0}, units_per_pixel = 0.01}
end

local DARK, GOLD, INK = "#2b211b", "#e0b252", "#1c1613"
local TONES = {plain = "#1c1613", up = "#2f6b2c", down = "#8a2a25"}
local DEAD, DAMAGE, WORD, COUNTER = "#d02a1e", "#8a2a25", "#2d5360", "#5a4a3c"

-- The width letters take, roughly: half their height.
local function wide(text, size) return math.ceil(#text:gsub("[\128-\191]", "") * size * 0.52) end

local function plate(d, id, x, y, w, h, text, size, background, style)
  Kit.box(d, id, x, y, w, h, background, style or {radius = 7})
  Kit.text(d, id .. ".t", x, y, w, h, text, size, {textAlign = "center", fontStyle = "bold"})
end

local function button(d, id, x, y, w, label, background, colour, enabled)
  local node = Kit.button(d, id, x, y, w, TALL, label, math.min(30, math.floor((w - 8) / (0.5 * math.max(2, #label:gsub("[\128-\191]", ""))))),
    {background = background or DARK, color = colour, opacity = enabled == false and 0.45 or 1, fontStyle = "bold"})
  node.props.enabled = enabled ~= false
  return node
end

-- "Undercity // The Initiative" is known by its other side.
function CardPanel.partName(part)
  if part.name:find("The Initiative", 1, true) then return "The Initiative" end
  if part.name:find("^The Ring //") then return "The Ring" end
  return part.name
end

local function tokensLabel(parts) return #parts == 1 and parts[1].one and CardPanel.partName(parts[1]) or "Tokens" end

-- viewers: the colours who see the buttons. listing: those of them who see the list of tokens in their place.
function CardPanel.document(facts, x, viewers, listing)
  local d, view = Kit.new("card", WIDTH, HEIGHT), Extras.view(facts, x)
  -- Faint, as it is seldom needed. On a card whose overlay is hidden it is all there is.
  local eye = Kit.button(d, "overlay", LEFT - GAP - EYE, TOP, EYE, EYE, x.hidden and "Show" or "Hide", 20, {background = DARK, opacity = 0.35},
    (x.hidden and "Show" or "Hide") .. " the overlay of this card")
  eye.props.icon, eye.props.iconOnly = x.hidden and "eye" or "eye-off", true
  eye.parts = {icon = {style = {width = 24, height = 24, fontSize = 24, color = "#ffffff"}}}
  Kit.only(eye, viewers)
  if x.hidden then return d, place(#viewers > 0) end
  if view.corner then
    local right, y = RIGHT - 9, BOTTOM - 37
    -- What takes the clicks is see-through, and a little larger than what it lies on
    local function stat(id, x, top, across, name)
      local node = Kit.button(d, "stat." .. id, x, top, across, 34, " ", 14, {background = "#00000000", borderWidth = 0},
        name .. ": left-click adds 1, right-click takes 1 away")
      node.events = {["pointer-down"] = {callback = "act"}}
    end
    -- Over the printed numbers and hardly larger: those are 41 by 22 pixels, 12 from the right and 13 from the bottom
    local function number(id, text, background)
      local size = math.min(17, math.floor(110 / (0.52 * #text:gsub("[\128-\191]", ""))))
      local w = math.max(46, wide(text, size) + 10)
      plate(d, id, right - w, y, w, 26, text, size, background, {radius = 6, borderWidth = 1, borderColor = "#d8cdbd"})
      return right - w - 4, w + 8
    end
    if view.count then
      local x, w = number("corner", view.count, TONES.plain)
      stat("l", x, y - 4, w, (facts.kind == "battle" or facts.defense) and "Defense" or "Loyalty")
      if view.second then y = y - 36 end
    end
    if view.power then
      local x, w = number(view.second and "second" or "corner", view.power .. "/" .. view.toughness, view.dead and DEAD or TONES[view.tone])
      local function long(text) return #text:gsub("[\128-\191]", "") + 0.5 end -- each has half of the slash
      local p = math.floor(w * long(view.power) / (long(view.power) + long(view.toughness)))
      stat("p", x, y - 4, p, "Power"); stat("t", x + p, y - 4, w - p, "Toughness")
    end
    if view.pill then
      local h, across = view.turn and 34 or 20, math.max(58, wide(view.pill, 14) + 10)
      local x, y = right - across, y - 6 - h
      Kit.box(d, "pill", x, y, across, h, GOLD, {radius = 6})
      Kit.text(d, "pill.t", x, y, across, 20, view.pill, 14, {color = INK, textAlign = "center", fontStyle = "bold"})
      if view.turn then Kit.text(d, "pill.turn", x, y + 18, across, 14, "this turn", 11, {color = INK, textAlign = "center"}) end
    end
  end
  if view.damage then plate(d, "damage", LEFT + 8, BOTTOM - 42, 108, 34, "Damage " .. view.damage, 20, DAMAGE) end
  if x.note then
    local node = Kit.box(d, "note", LEFT, BOTTOM + 6, CARD_W, 48, "#f2e6c9", {radius = 6})
    d.parent = "note"
    local text = Kit.text(d, "note.t", 6, 2, CARD_W - 12, 44, x.note, 16, {color = INK, textAlign = "center", overflow = "hidden"})
    text.style.top, text.style.height, text.style.whiteSpace = 3, 42, "wrap"
    d.parent = nil
    node.props.gap = 0
  end
  -- Down the left edge, in a second column if there are many
  local row = 0
  local function label(id, text, background, event, help)
    local w = wide(text, 19) + 18
    local node = Kit.button(d, id, LEFT - 10 + math.floor(row / 7) * 100, TOP + 34 + row % 7 * 31, w, 28, text, 19, {background = background, radius = 6, fontStyle = "bold"}, help)
    if event then node.events = {[event] = {callback = "act"}} end
    row = row + 1
  end
  for i, word in ipairs(x.words) do label("word." .. i, word, WORD, nil, "Click to take it away") end
  for i, c in ipairs(x.counters) do label("counter." .. i, c.name .. " " .. c.n, COUNTER, "pointer-down", "Left-click adds 1, right-click takes 1 away") end

  local parts, see, lists = facts.parts or {}, {}, {}
  for _, colour in ipairs(viewers) do
    local list = false
    for _, c in ipairs(listing) do list = list or c == colour end
    if list then lists[#lists + 1] = colour else see[#see + 1] = colour end
  end
  local y = 0
  Kit.only(Kit.box(d, "side", RIGHT + GAP, TOP, SIDE, CARD_H, "#00000000"), see)
  d.parent = "side"
  -- Any card can have counters, and become a creature
  button(d, "boost.down", 0, y, 48, "−"); button(d, "boost.up", SIDE - 48, y, 48, "+")
  plate(d, "boost", 51, y, SIDE - 102, TALL, "+1/+1", 23, DARK)
  y = y + NEXT
  if facts.kind == "walker" then
    local costs = Facts.costs(facts.text)
    for i, cost in ipairs(costs) do
      local across = #costs == 4 and 2 or 3
      local w = math.floor((SIDE - (across - 1) * 4) / across)
      button(d, "cost." .. i, (i - 1) % across * (w + 4), y + math.floor((i - 1) / across) * NEXT, w, cost, nil, nil, Extras.amount(cost) == nil or Extras.can(x, cost))
      if i == #costs then y = y + math.floor((i - 1) / across) * NEXT + NEXT end
    end
  end
  if #parts > 0 then button(d, "tokens", 0, y, SIDE, tokensLabel(parts), GOLD, INK); y = y + NEXT end
  button(d, "more", 0, y, SIDE, "More")
  -- TTS draws a picture on the table only in the middle of a panel, so this list has names; the window has pictures.
  d.parent = nil
  if #parts > 1 then
    Kit.only(Kit.box(d, "list", RIGHT + GAP, TOP, SIDE, 6 * NEXT, "#00000000"), lists)
    d.parent = "list"
    button(d, "back", 0, 0, SIDE, "Back")
    local many = #parts > 5
    for i = 1, many and 4 or #parts do button(d, "part." .. i, 0, i * NEXT, SIDE, CardPanel.partName(parts[i]), GOLD, INK) end
    if many then button(d, "more.list", 0, 5 * NEXT, SIDE, "All " .. #parts) end -- in the window
    d.parent = nil
  end
  return d, place(#viewers > 0)
end

-- Is this place on the table on the card or its buttons? card = {x, z, yaw, size}
local EDGE = 0.2
function CardPanel.covers(card, x, z)
  local lx, lz = Layout.toLocal({x = card.x, z = card.z, yaw = (card.yaw + 180) % 360}, x, z)
  local half = CARD_W / 200 * card.size
  return lx > -half - (GAP + EYE) / 100 * card.size - EDGE and lx < half + (GAP + SIDE) / 100 * card.size + EDGE and math.abs(lz) < CARD_H / 200 * card.size + EDGE
end

return CardPanel
