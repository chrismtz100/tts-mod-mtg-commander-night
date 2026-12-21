-- The window to choose where the cards of a pile go, and in what order: see library.lua. No TTS calls.
-- Each place the cards can go is a zone: its cards in order, in rows, that scroll up and down when there are many. Each
-- card shows its place in the zone. A card is dragged onto another to go before it, or onto a zone to go last in it.
-- Held at a zone's top or bottom edge, it scrolls the zone. A click selects cards, to move many at once. A right click
-- shows one larger.
-- Every control is there from the start and only moves, between zones too, so that a change never draws the window
-- anew, which would scroll every zone back to its start.
local Cards = require("mtg.cards")
local Kit = require("mtg.panels.kit")
local LibraryPanel = {}

local DIM, ON, GOLD = "#d3c7b5", "#4f6f3a", "#e0b252"
LibraryPanel.MOST_SEEN = 60 -- cards to look at at once

local LAST = {top = "1 is the top card", bottom = "the last is the very bottom", grave = "the last ends on top"}
LibraryPanel.ZONES = {top = "Top", bottom = "Bottom", grave = "Graveyard", hand = "Hand"}
LibraryPanel.MODES = {
  scry = {title = "Scry ", zones = {"top", "bottom"}, randomize = true}, -- its zones have a button to put their cards in random order
  surveil = {title = "Surveil ", zones = {"top", "grave"}},
  look = {title = "Look at the top ", zones = {"top", "bottom", "grave", "hand"}},
  keep = {title = "Choose for the bottom: ", zones = {"hand", "bottom"}},
}

-- The zones of a window, in order.
function LibraryPanel.zones(view)
  if view.mode == "look" and view.homeless then return {"top", "bottom"} end -- no graveyard or hand to send them to
  return (LibraryPanel.MODES[view.mode] or {zones = {}}).zones
end

local BORDER, MARGIN = 4, 20
local HEAD = 92 -- where the zones start
local SPACE, ZONE_HEAD, ZONE_PAD, GAP = 12, 58, 10, 10
local INSET = 10 -- left of the first card, for the bar that shows where a card would go
local BAR = 30 -- right of the cards, for the scroll bar
local ABOVE = 12 -- over the first row, for the half of each card's place that is above it
local ACROSS = 3 -- cards in a row of a zone
local WIDE = 186 -- how wide a card is
local ZONES_WIDTH = 2 * (2 * ZONE_PAD + INSET + BAR + ACROSS * (WIDE + SPACE) - SPACE) + GAP -- how wide the zones are, together: two side by side
local TALL = math.floor(WIDE * Cards.D / Cards.W)
local PITCH = TALL + 16 -- from one row of cards to the next, with room between for each card's place
local SEEN = ABOVE + PITCH + 40 -- how tall the part of a zone is that shows cards: a row and the top of the next, so that it is clear there are more
local EDGE = 22 -- below it, where a held card scrolls the zone down
local ZONE_TALL = ZONE_HEAD + SEEN + EDGE
local RANDOM = 190 -- the Randomize button, with the space before it
local BUTTON_Y, BUTTON_H = 6, 46 -- a zone's buttons: TTS draws a button no shorter than this, shown at the window's size
local LARGEST = 0.8 -- shown at most this size, and at most this tall on TTS's 800-tall screen, so that its menu at the top doesn't cover it
LibraryPanel.PITCH, LibraryPanel.SEEN, LibraryPanel.TALL = PITCH, SEEN, TALL

-- Where card number n of a zone this many across goes: x and y in its zone's rows.
local function spot(n, across)
  return INSET + (n - 1) % across * (WIDE + SPACE), ABOVE + math.floor((n - 1) / across) * PITCH
end

-- Where each zone is, and each card in its zone's rows: {zones = zone -> {x, y, w, count, across, tall},
-- cards = key -> {x, y, n}, rows}. tall: how tall its rows are together, at least what shows.
local function arrange(view)
  local zones = LibraryPanel.zones(view)
  local across = math.min(2, #zones) -- side by side; four go two by two
  local gap = view.mode == "scry" and 86 or GAP
  local w = (ZONES_WIDTH - (across - 1) * GAP) / across
  local out = {width = ZONES_WIDTH + gap - GAP, zones = {}, cards = {}, rows = math.ceil(#zones / across)}
  for i, zone in ipairs(zones) do
    local fit = math.max(1, math.floor((w - 2 * ZONE_PAD - INSET - BAR + SPACE) / (WIDE + SPACE)))
    local k = 0
    for _, card in ipairs(view.cards) do
      if card.to == zone then
        k = k + 1
        local x, y = spot(k, fit)
        out.cards[card.key] = {x = x, y = y, n = k}
      end
    end
    out.zones[zone] = {x = (i - 1) % across * (w + gap), y = math.floor((i - 1) / across) * (ZONE_TALL + GAP), w = w, count = k,
      across = fit, tall = math.max(SEEN, ABOVE + math.ceil(k / fit) * PITCH)}
  end
  return out
end

-- How far a zone's rows can scroll down.
function LibraryPanel.room(view, zone)
  local z = arrange(view).zones[zone]
  return z and z.tall - SEEN or 0
end

-- How far down its zone's rows a card is.
function LibraryPanel.depth(view, key)
  local card = arrange(view).cards[key]
  return card and card.y or 0
end

local function picked(view)
  local n = 0
  for _, card in ipairs(view.cards) do if card.picked then n = n + 1 end end
  return n
end

local function count(view, zone)
  local n = 0
  for _, card in ipairs(view.cards) do if card.to == zone then n = n + 1 end end
  return n
end

-- One card, large, over the window, or nothing.
local function zoom(d, view)
  local card = nil
  for _, c in ipairs(view.cards) do if c.key == view.zoom then card = c end end
  local root = d.nodes.root.style
  local ZOOM_TALL = root.height - 60
  local wide = math.floor(ZOOM_TALL * Cards.W / Cards.D)
  local shade = Kit.button(d, "lib.zoom.off", 0, 0, root.width, root.height, " ", 14, {background = "#000000b0", borderWidth = 0, radius = 14})
  local image = Kit.add(d, "lib.zoom.picture", "tts.image", (root.width - wide) / 2, (root.height - ZOOM_TALL) / 2, wide, ZOOM_TALL,
    {image = (card or view.cards[1] or {}).picture or "", scale = "fit"}, {radius = 14}, "pointer-down")
  shade.props.visible, image.props.visible = card ~= nil, card ~= nil and card.picture ~= nil
end

local function on(names)
  local events = {}
  for _, name in ipairs(names) do events[name] = {callback = "act"} end
  return events
end
local DRAG = on({"pointer-down", "pointer-up", "pointer-enter", "pointer-exit"})
local DROP = on({"pointer-up", "pointer-enter", "pointer-exit"})

-- Over a zone's top or bottom edge, while a card is held and the zone has more than shows: hold it there to scroll.
local function edge(d, view, zone, z, way, y, h, label)
  local strip = Kit.button(d, "lib.edge." .. zone .. "." .. way, 0, y, z.w, h, label, 14,
    {background = "#3a2e26e8", color = GOLD, borderWidth = 0, radius = 10})
  strip.events = DROP
  strip.props.visible = view.held ~= nil and z.tall > SEEN
end

local function title(view)
  local mode = LibraryPanel.MODES[view.mode]
  if view.mode == "keep" then return mode.title .. count(view, "bottom") .. " of " .. view.bottom end
  return mode.title .. #view.cards
end

-- A zone: its name, its button, and the rows of its cards that scroll. The cards go in "row.<zone>".
local function zoneBox(d, view, at, zone, chosen)
  local z, keep = at.zones[zone], view.mode == "keep"
  local over = view.held and view.over and view.over.zone == zone
  local box = Kit.box(d, "lib.zone." .. zone, z.x, z.y, z.w, ZONE_TALL, "#1a1512", {radius = 10, borderWidth = 2, borderColor = over and GOLD or "#3a2e26"})
  box.events = DROP
  d.parent = "lib.zone." .. zone -- inside the zone, so that the mouse going onto a card is still in the zone
  local name = (keep and zone == "hand" and "Keep" or LibraryPanel.ZONES[zone]) .. " · " .. z.count
    .. (z.count == 0 and " · drag cards here" or LAST[zone] and z.count > 1 and " · " .. LAST[zone] or "")
  local mix = LibraryPanel.MODES[view.mode].randomize and RANDOM or 0
  local room = z.w - 2 * ZONE_PAD - 4 - mix - (view.mode ~= "scry" and chosen > 0 and 244 or 0) -- the name has the room the buttons leave
  Kit.text(d, "zonename." .. zone, ZONE_PAD + 4, BUTTON_Y, room, BUTTON_H, name, 21, {fontStyle = "bold", color = DIM, overflow = "hidden", textOverflow = "ellipsis"})
  if mix > 0 then
    local random = Kit.button(d, "lib.random." .. zone, z.w - ZONE_PAD - mix + 8, BUTTON_Y, mix - 8, BUTTON_H, "Randomize", 20, nil, "Put these cards in a random order")
    random.props.icon = "shuffle-variant"
    random.style.direction, random.style.align, random.style.justify = "row-reverse", "center", "center" -- the icon on the right of the word
    random.parts = {icon = {style = {width = 26, height = 26, fontSize = 26, color = "#ffffff", marginLeft = 8}}}
    random.props.enabled, random.style.opacity = z.count > 1, z.count > 1 and 1 or 0.45
  end
  if view.mode ~= "scry" then
    local bring = Kit.button(d, "lib.bring." .. zone, z.w - ZONE_PAD - mix - 236, BUTTON_Y, 236, BUTTON_H, "Move selected here", 20)
    bring.props.visible = chosen > 0
  end
  local inside = z.w - 2 * ZONE_PAD
  Kit.box(d, "holder." .. zone, ZONE_PAD, ZONE_HEAD, inside, SEEN, "#00000000") -- a scroll goes where its parent is
  d.parent = "holder." .. zone
  Kit.add(d, "scroll." .. zone, "tts.scroll", 0, 0, inside, SEEN, {gap = 0, direction = "column"}, {padding = 0})
  d.parent = "scroll." .. zone
  local row = Kit.box(d, "row." .. zone, 0, 0, inside - BAR, z.tall, "#00000000") -- never wider than the scroll: it only goes down
  row.style.position, row.style.left, row.style.top = nil, nil, nil
  d.parent = "row." .. zone
  -- Where a dragged card would go: a bar before the card it is over, or after the last.
  local x, y = nil, 0
  if view.held and view.over and z.count > 0 then
    local target = nil
    for _, card in ipairs(view.cards) do if card.key == view.over.card and card.to == zone then target = card end end
    if target then x, y = at.cards[target.key].x, at.cards[target.key].y
    elseif view.over.zone == zone then x, y = spot(z.count + 1, z.across) end
    if x then x = x - SPACE / 2 - 3 end
  end
  local bar = Kit.box(d, "marker." .. zone, x or 0, y, 5, TALL, GOLD, {radius = 2})
  bar.props.visible = x ~= nil
  d.parent = "lib.zone." .. zone
  local called = keep and zone == "hand" and "Keep" or LibraryPanel.ZONES[zone]
  edge(d, view, zone, z, "up", 0, ZONE_HEAD, called .. " · ▲ hold the card here to scroll up")
  edge(d, view, zone, z, "down", ZONE_HEAD + SEEN, EDGE, "▼ hold the card here to scroll down")
  d.parent = nil
end

-- A card, in its zone's rows, with its place in the zone on top. Its parts are in "slot.<key>", which moves.
local function cardBox(d, view, at, card, group)
  local key = card.key
  local held = view.held ~= nil and (key == view.held or group and card.picked)
  local fade = held and 0.35 or 1
  local edge = card.picked and GOLD or "#241d18"
  d.parent = "row." .. card.to
  Kit.box(d, "slot." .. key, at.cards[key].x, at.cards[key].y, WIDE, TALL, "#00000000")
  d.parent = "slot." .. key
  Kit.box(d, "back." .. key, 0, 0, WIDE, TALL, "#2e2520", {radius = 8, borderWidth = 3, borderColor = edge, opacity = fade})
  local name = Kit.text(d, "name." .. key, 6, 0, WIDE - 12, TALL, card.name, 13, {textAlign = "center", overflow = "hidden"})
  name.style.top, name.style.height, name.style.whiteSpace = 34, TALL - 40, "wrap" -- until the picture is there
  name.style.opacity = held and card.picture and 0 or fade
  if card.picture then
    Kit.add(d, "pic." .. key, "tts.image", 0, 0, WIDE, TALL, {image = card.picture, scale = "crop"},
      {radius = 8, borderWidth = 3, borderColor = edge, opacity = fade})
  end
  local place = Kit.text(d, "place." .. key, (WIDE - 36) / 2, -11, 36, 22, tostring(at.cards[key].n), 15,
    {textAlign = "center", fontStyle = "bold", background = "#000000cc", radius = 11, color = card.picked and GOLD or "#ffffff", opacity = fade})
  place.props.visible = card.to ~= "hand" -- the order of a hand means nothing
  local hit = Kit.button(d, "lib.card." .. key, 0, 0, WIDE, TALL, " ", 14, {background = "#00000000", borderWidth = 0}, card.name)
  hit.events = DRAG
  d.parent = nil
end

-- view: colour (whose window it is), mode, cards ({key, name, picture, to, picked}, in order), bottom (how many of a
-- hand have to go), homeless (there is no graveyard or hand to send them to), and while someone uses it: zoom (the key
-- of the card shown larger), held (the key of the card being dragged) and over ({card = key} or {zone = zone}: where it
-- would go).
function LibraryPanel.window(view)
  local keep, n = view.mode == "keep", #view.cards
  local at = arrange(view)
  local W = at.width
  local d = Kit.new("library", W + 2 * MARGIN + 2 * BORDER, 0, {background = "#241d18", radius = 14, borderWidth = BORDER, borderColor = "#6a4a34"})
  Kit.only(d.nodes.root, {view.colour})
  Kit.text(d, "title", MARGIN, 14, 300, 38, title(view), 24, {fontStyle = "bold", overflow = "hidden", textOverflow = "ellipsis"})
  Kit.button(d, "lib.close", MARGIN + W - 84, 14, 84, 38, "Close", 18)
  Kit.text(d, "under", MARGIN, 54, W, 28, (keep and "Drag the cards you don't keep to the bottom." or n > 1
    and "Drag a card onto another to put it before it, or onto a zone." or "Drag the card to where it goes.")
    .. " Click to select, right-click to see one larger. Scroll a zone to see more.", 16, {color = DIM, overflow = "hidden", textOverflow = "ellipsis"})
  local x = MARGIN + 320
  for _, t in ipairs({{"all", "Select all", 120}, {"none", "Select none", 130}, {"invert", "Invert", 90}}) do
    Kit.button(d, "lib." .. t[1], x, 16, t[3], 34, t[2], 16)
    x = x + t[3] + 8
  end
  local chosen = picked(view)
  Kit.text(d, "picked", x + 6, 16, 150, 34, chosen > 0 and chosen .. " selected" or "", 16, {color = GOLD})

  local zonesTall = at.rows * (ZONE_TALL + GAP) - GAP
  Kit.box(d, "zones", MARGIN, HEAD, W, zonesTall, "#00000000")
  for _, zone in ipairs(LibraryPanel.zones(view)) do
    d.parent = "zones"
    zoneBox(d, view, at, zone, chosen)
  end
  if view.mode == "scry" then
    d.parent = "zones"
    for i, zone in ipairs({"bottom", "top"}) do
      local enabled = false
      for _, card in ipairs(view.cards) do
        if card.picked and card.to ~= zone then enabled = true end
      end
      local arrow = Kit.button(d, "lib.bring." .. zone, at.zones.top.w + 8, ZONE_TALL / 2 - 78 + (i - 1) * 86,
        70, 70, "", 32, nil, "Move selected cards to " .. LibraryPanel.ZONES[zone])
      arrow.props.icon, arrow.props.iconOnly = i == 1 and "arrow-right" or "arrow-left", true
      arrow.props.enabled, arrow.style.opacity = enabled, enabled and 1 or 0.35
    end
    d.parent = nil
  end
  local group = false -- a selected card that is dragged takes the others along
  for _, card in ipairs(view.cards) do if card.key == view.held then group = card.picked == true end end
  for _, card in ipairs(view.cards) do cardBox(d, view, at, card, group) end

  local y = HEAD + zonesTall + 12
  local ready = not keep or count(view, "bottom") == view.bottom
  local done = Kit.button(d, "lib.done", MARGIN + W - 170, y, 170, 46, keep and "Keep " .. n - view.bottom or "Done", 21, {background = ON, fontStyle = "bold"})
  done.props.enabled, done.style.opacity = ready, ready and 1 or 0.45
  d.nodes.root.style.height = y + 46 + 18 + 2 * BORDER
  zoom(d, view)
  d.scale = math.min(LARGEST, Kit.fit(d.nodes.root.style.width, d.nodes.root.style.height)) -- how much smaller it is shown: see library.lua
  return d
end

return LibraryPanel
