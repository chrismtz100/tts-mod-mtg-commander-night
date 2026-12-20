-- The window of one card, at the right of the screen of whoever pressed More. Everyone has a panel of their own for it,
-- so that nothing one person does disturbs what another is typing.
local Archidekt = require("mtg.archidekt")
local Board = require("mtg.board")
local Cards = require("mtg.cards")
local CardPanel = require("mtg/panels/card") -- new files need slashes in this save: see findings
local Extras = require("mtg/extras")
local Facts = require("mtg/facts")
local Kit = require("mtg.panels.kit")
local Marker = require("mtg.marker")
local State = require("mtg.state")
local CardWindow = {}

local BORDER, MARGIN, W = 4, 20, 420
local WIDTH = W + 2 * MARGIN + 2 * BORDER -- positions count from inside the border
local TOP = 66 -- of the page
local DIM, ON, GOLD, INK = "#d3c7b5", "#4f6f3a", "#e0b252", "#1c1613"
CardWindow.W, CardWindow.DIM, CardWindow.ON, CardWindow.GOLD = W, DIM, ON, GOLD

-- A box to type in. id ends with the colour, so that it can be put in anew: see CardWindow.renew.
function CardWindow.field(d, view, id, x, y, w, value, placeholder, size)
  local input = Kit.add(d, id .. "." .. view.colour, "tts.input", x, y, w, 42, {value = value, placeholder = placeholder or "", keepValue = false},
    {fontSize = size or 18, background = "#1a1512", color = "#ffffff", radius = 8}, "change")
  input.parts = {input = {style = {fontSize = size or 18, padding = 8, background = "#1a1512", color = "#ffffff"}}}
  return input
end

-- Buttons of the same width beside each other: {{id, label, background, enabled}}.
function CardWindow.row(d, y, h, list, size)
  local gap = 8
  local w = (W - gap * (#list - 1)) / #list
  for i, b in ipairs(list) do
    local node = Kit.button(d, b[1], (i - 1) * (w + gap), y, w, h, b[2], size or 18, {background = b[3]})
    node.props.enabled, node.style.opacity = b[4] ~= false, b[4] == false and 0.45 or 1 -- always both: Kit.diff doesn't see what is left out
  end
end

-- "This turn only" or not, for what is added next.
function CardWindow.switch(d, view, y)
  CardWindow.row(d, y, 36, {{"win.turn.off", "Until removed", not view.turnOnly and ON or nil}, {"win.turn.on", "This turn only", view.turnOnly and ON or nil}}, 16)
end

local function stepper(d, view, key, box, label, value, x, y, w)
  Kit.text(d, "label." .. key, x, y, w, 24, label, 16, {color = DIM})
  Kit.button(d, "win." .. key .. ".down", x, y + 26, 44, 42, "−", 24)
  CardWindow.field(d, view, box, x + 50, y + 26, w - 100, value, "", 20)
  Kit.button(d, "win." .. key .. ".up", x + w - 44, y + 26, 44, 42, "+", 24)
end

-- Loyalty or defense if it has that, then power and toughness: any card can be given some.
local function numbers(d, view, y)
  local facts, x, shown = view.facts, view.x, Extras.view(view.facts, view.x)
  local box = Kit.box(d, "numbers", 0, y, W, 0, "#00000000")
  d.parent = "numbers"
  local h = 0
  if x.loyalty then
    stepper(d, view, "loyal", "win.setl", (facts.kind == "battle" or facts.defense) and "Defense" or "Loyalty", tostring(x.loyalty), 0, 0, 204)
    h = 76
    local list = {}
    for i, cost in ipairs(Facts.costs(facts.text)) do
      if Extras.amount(cost) then list[#list + 1] = {"win.cost." .. i, cost, nil, Extras.can(x, cost)} end
    end
    if #list > 0 then CardWindow.row(d, h, 42, list, 20); h = h + 50 end
  end
  stepper(d, view, "p", "win.setp", "Power", shown.power or "", 0, h, 204)
  stepper(d, view, "t", "win.sett", "Toughness", shown.toughness or "", 216, h, 204)
  h = h + 76
  if not x.loyalty then -- those have no room for it; it is beside the card too
    CardWindow.row(d, h, 42, {{"win.both.down", "−1/−1"}, {"win.both.up", "+1/+1"}}, 20)
    h = h + 50
  end
  CardWindow.switch(d, view, h)
  h = h + 36
  d.parent = "page"
  box.style.height = h
  return y + h + 16
end

local ROW = 48
local function partRow(d, part, i, y)
  Kit.add(d, "pic." .. i, "tts.image", 0, y, 32, ROW - 4, {image = Archidekt.picture(part.id, "front"), scale = "crop"}, {background = "#1a1512", radius = 4})
  Kit.text(d, "part." .. i, 42, y, 230, ROW - 4, CardPanel.partName(part), 18, {overflow = "hidden", textOverflow = "ellipsis"})
  for n = 1, part.one and 1 or 3 do
    Kit.button(d, "win.part." .. i .. "." .. n, W - 48 * (4 - n) + 4, y + 2, 44, 40, "×" .. n, 18, {background = GOLD, color = INK, fontStyle = "bold"})
  end
end

local WORDS = 8 -- keywords, until someone asks for the rest
local MOST, FEW = 3, 1 -- things a card makes, on the first page; fewer under a loyalty, none beside all keywords: it would be too tall
CardWindow.PAGES = {} -- name -> function(doc, view) that draws the page and gives its height
CardWindow.TITLES = {parts = "Tokens and markers", prints = "Printings", counter = "Other counter", damage = "Damage this turn",
  boost = "Boost all my creatures", oracle = "Oracle text", rulings = "Rulings", note = "Note"}

local MORE = {{"win.page.counter", "Other counter"}, {"win.page.damage", "Damage this turn"}, {"win.page.boost", "Boost all my creatures"},
  {"win.page.oracle", "Oracle text"}, {"win.page.rulings", "Rulings"}, {"win.flip", "Flip"}, {"win.copy", "Copy"}, {"win.page.note", "Note"}}

local function first(d, view)
  local facts, x = view.facts, view.x
  local y = numbers(d, view, 0)
  local parts, most = facts.parts or {}, view.words and 0 or x.loyalty and FEW or MOST
  if #parts > 0 then
    Kit.text(d, "partslabel", 0, y, 300, 24, "Tokens and markers", 16, {color = DIM})
    if #parts > most then Kit.button(d, "win.page.parts", W - 80, y - 2, 80, 28, "All " .. #parts, 15) end
    for i = 1, math.min(most, #parts) do partRow(d, parts[i], i, y + 30 + (i - 1) * ROW) end
    y = y + 30 + math.min(most, #parts) * ROW + 10
  end
  Kit.text(d, "wordslabel", 0, y, W, 24, "Keywords", 16, {color = DIM})
  local has = {}
  for _, word in ipairs(x.words) do has[word] = true end
  local w = (W - 2 * 6) / 3
  local function word(i, id, label, background)
    Kit.button(d, id, (i - 1) % 3 * (w + 6), y + 28 + math.floor((i - 1) / 3) * 36, w, 31, label, 16, {background = background})
  end
  local count = view.words and #Marker.KEYWORDS or WORDS
  for i = 1, count do word(i, "win.word." .. i, Marker.KEYWORDS[i], has[Marker.KEYWORDS[i]] and ON or nil) end
  if view.words then Kit.button(d, "win.words.few", W - 90, y - 2, 90, 28, "View less", 15)
  else count = count + 1; word(count, "win.words.all", "View More") end
  y = y + 28 + math.ceil(count / 3) * 36 + 10
  Kit.button(d, "win.page.prints", 0, y, W, 44, "View Printings", 19, {background = "#3a5d8f"})
  y = y + 54
  local n = 0
  for _, b in ipairs(MORE) do
    if b[1] ~= "win.flip" or view.flips then
      Kit.button(d, b[1], n % 2 * (W / 2 + 4), y + math.floor(n / 2) * 42, W / 2 - 4, 36, b[2], 16)
      n = n + 1
    end
  end
  return y + math.ceil(n / 2) * 42 - 6
end

function CardWindow.PAGES.parts(d, view)
  for i, part in ipairs(view.facts.parts or {}) do partRow(d, part, i, (i - 1) * ROW) end
  return #(view.facts.parts or {}) * ROW
end

-- Printings: nine at a time, out of lists of 175 from Scryfall
local ACROSS, NINE, BATCH, SPACE = 3, 9, 175, 10
function CardWindow.pageOf(total) return math.max(1, math.ceil(total / NINE)) end

-- The batches that page needs. total: how many printings there are, if that is known.
function CardWindow.batchOf(page, total)
  local from, to = (page - 1) * NINE + 1, math.min(page * NINE, total or page * NINE)
  local a, b = math.ceil(from / BATCH), math.ceil(to / BATCH)
  return a == b and {a} or {a, b}
end
CardWindow.NINE, CardWindow.BATCH = NINE, BATCH

-- A long set name is cut, not its year.
local LONGEST = 20
local function short(label)
  if State.cut(label, LONGEST) == label then return label end
  return State.cut(label, LONGEST - 7):gsub("%s+$", "") .. "… " .. label:sub(-4)
end

-- view: at (which page), total, found (the printings on it: {id, label}), or note (why there are none) and failed.
function CardWindow.PAGES.prints(d, view)
  if not view.found then
    local note = Kit.text(d, "printsnote", 0, 0, W, 60, view.note or "", 18, {color = DIM})
    note.style.top, note.style.height, note.style.whiteSpace = 0, 60, "wrap"
    if view.failed then Kit.button(d, "win.prints.again", 0, 66, 140, 42, "Try again", 18) end
    return view.failed and 108 or 60
  end
  local w = (W - (ACROSS - 1) * SPACE) / ACROSS
  local h = math.floor(w * Cards.D / Cards.W)
  for i, card in ipairs(view.found) do
    local x, y = (i - 1) % ACROSS * (w + SPACE), math.floor((i - 1) / ACROSS) * (h + 38)
    local used = card.id == view.facts.id
    Kit.add(d, "print." .. i, "tts.image", x, y, w, h, {image = Archidekt.picture(card.id, view.facts.side or "front"), scale = "crop"},
      {background = "#1a1512", radius = 8, borderWidth = 4, borderColor = used and GOLD or "#241d18"})
    Kit.button(d, "win.print." .. i .. ".pic", x, y, w, h, " ", 14, {background = "#00000000", borderWidth = 0}, card.label)
    local label = Kit.button(d, "win.print." .. i, x, y + h + 3, w, 26, short(card.label), 13, {background = "#00000000", color = used and GOLD or DIM}, card.label)
    label.style.textOverflow, label.style.overflow = "ellipsis", "hidden"
  end
  local y = NINE / ACROSS * (h + 38) + 4 -- the same on every page, so that the buttons stay under the pointer
  local pages = CardWindow.pageOf(view.total)
  CardWindow.row(d, y, 42, {{"win.prints.newer", "Newer", nil, view.at > 1}, {"printsgap", ""}, {"win.prints.older", "Older", nil, view.at < pages}})
  local gap = d.nodes["printsgap"]
  gap.props.enabled, gap.events, gap.style.background, gap.style.borderWidth = false, nil, "#00000000", 0
  Kit.text(d, "printspage", W / 3, y, W / 3, 42, "Page " .. view.at .. " of " .. pages, 17, {textAlign = "center", color = DIM})
  return y + 42
end

-- Burden, and the counters of the community board that the rest of the window doesn't already have
CardWindow.KINDS = {"Burden"}
local ELSEWHERE = {["+1/+1"] = true, ["−1/−1"] = true, ["X/X"] = true, Loyalty = true} -- Loyalty comes last
for _, kind in ipairs(Marker.KINDS) do if not ELSEWHERE[kind[1]] then CardWindow.KINDS[#CardWindow.KINDS + 1] = kind[1] end end
CardWindow.KINDS[#CardWindow.KINDS + 1] = "Loyalty"

-- A name, − and +, and the number between them.
local function line(d, id, control, label, n, y)
  Kit.text(d, id, 0, y, W - 170, 42, label, 19, {overflow = "hidden", textOverflow = "ellipsis"})
  Kit.button(d, control .. ".down", W - 158, y, 46, 42, "−", 24)
  Kit.text(d, id .. ".n", W - 112, y, 66, 42, n, 22, {textAlign = "center", fontStyle = "bold"})
  Kit.button(d, control .. ".up", W - 46, y, 46, 42, "+", 24)
end

function CardWindow.PAGES.counter(d, view)
  local y = 0
  for i, c in ipairs(view.x.counters) do line(d, "count." .. i, "win.count." .. i, c.name, tostring(c.n), y); y = y + 48 end
  if y > 0 then y = y + 8 end
  local w = (W - 2 * 6) / 3
  local own = view.x.loyalty and ((view.facts.kind == "battle" or view.facts.defense) and "Defense" or "Loyalty") -- on the first page
  local n = 0
  for i, name in ipairs(CardWindow.KINDS) do
    if name ~= own then
      Kit.button(d, "win.kind." .. i, n % 3 * (w + 6), y + math.floor(n / 3) * 40, w, 34, name, 16)
      n = n + 1
    end
  end
  y = y + math.ceil(n / 3) * 40 + 8
  Kit.text(d, "ownlabel", 0, y, W, 24, "Or one of your own: type its name and press Enter", 16, {color = DIM})
  CardWindow.field(d, view, "win.own", 0, y + 28, W, "", "For example: Ingenuity")
  return y + 70
end

function CardWindow.PAGES.damage(d, view)
  line(d, "hurt", "win.hurt", "Damage", tostring(view.x.damage), 0)
  Kit.text(d, "hurtnote", 0, 50, W, 26, "It goes away when the turn passes.", 16, {color = DIM})
  return 76
end

function CardWindow.signed(n) return (n < 0 and "−" or "+") .. math.abs(n) end
function CardWindow.PAGES.boost(d, view)
  line(d, "ap", "win.ap", "Power", CardWindow.signed(view.ap or 1), 0)
  line(d, "at", "win.at", "Toughness", CardWindow.signed(view.atAll or 1), 48)
  CardWindow.switch(d, view, 104)
  Kit.button(d, "win.all", 0, 152, W, 44, "Boost all creatures on this board", 18, {background = ON})
  Kit.text(d, "allnote", 0, 202, W, 26, view.said or "Face-down cards and commander places are left out.", 16, {color = DIM})
  return 228
end

-- Texts below each other, of any length: {{id, text}}.
local LONG = 520
local function reading(d, list)
  Kit.add(d, "scroll", "tts.scroll", 0, 0, W, LONG, {gap = 14}, {background = "#1a1512", radius = 8, padding = 12})
  d.parent = "scroll"
  for _, t in ipairs(list) do
    local node = Kit.text(d, t[1], 0, 0, W - 44, 0, t[2], 18)
    node.style.position, node.style.left, node.style.top, node.style.height, node.style.whiteSpace = nil, nil, nil, nil, "wrap"
  end
  d.parent = "page"
  return LONG
end

function CardWindow.PAGES.oracle(d, view) return reading(d, {{"oracle", view.facts.text or "This card has no text."}}) end

-- view.rulings: {{date, text}}, or nil with a note
function CardWindow.PAGES.rulings(d, view)
  local list = {}
  for i, ruling in ipairs(view.rulings or {}) do list[i] = {"ruling." .. i, ruling.date .. "\n" .. ruling.text} end
  if #list > 0 then return reading(d, list) end
  Kit.text(d, "rulingsnote", 0, 0, W, 40, view.rulings and "There are no rulings for this card." or view.note or "", 17, {color = DIM})
  return 40
end

function CardWindow.PAGES.note(d, view)
  Kit.text(d, "saylabel", 0, 0, W, 24, "Up to " .. Extras.MOST_NOTE .. " letters, for everyone to see. Press Enter.", 16, {color = DIM})
  CardWindow.field(d, view, "win.say", 0, 30, W, view.x.note or "", "")
  return 72
end

-- view: colour (whose window it is), facts, x, flips (has it another side?), page (nil for the first), turnOnly, and what
-- the pages need.
function CardWindow.document(view)
  local d = Kit.new("cardwindow", WIDTH, 0, {background = "#241d18", radius = 14, borderWidth = BORDER, borderColor = "#6a4a34"})
  Kit.only(d.nodes.root, {view.colour})
  local page = CardWindow.PAGES[view.page or ""]
  Kit.button(d, "win.close", MARGIN + W - 84, 14, 84, 38, "Close", 18)
  if page then Kit.button(d, "win.back", MARGIN, 14, 76, 38, "Back", 18) end
  local x = page and MARGIN + 88 or MARGIN
  Kit.text(d, "win.name", x, 14, MARGIN + W - 96 - x, 38, page and CardWindow.TITLES[view.page] or view.facts.name, 21,
    {fontStyle = "bold", overflow = "hidden", textOverflow = "ellipsis"})
  local box = Kit.box(d, "page", MARGIN, TOP, W, 0, "#00000000")
  d.parent = "page"
  box.style.height = (page or first)(d, view)
  d.parent = nil
  d.nodes.root.style.height = TOP + box.style.height + 18 + 2 * BORDER
  return d
end

-- Left of TTS's list of players, and below its menu.
function CardWindow.update(view)
  local o = Board.cardWindow(view.colour)
  if not o then return end
  local d = CardWindow.document(view)
  Kit.show(o.VisualUI, o.guid, d, {space = "screen-fit", anchor = "top-right", width = WIDTH, height = d.nodes.root.style.height, x = 256, y = 84})
end

function CardWindow.hide(colour)
  local o = Board.cardWindow(colour)
  if o then Kit.hide(o.VisualUI, o.guid) end
end

-- After Enter, TTS never lets the same text box be typed in again: see ImportPanel.renew.
function CardWindow.renew(view, id)
  local o, nodes = Board.cardWindow(view.colour), CardWindow.document(view).nodes
  for parent, node in pairs(nodes) do
    for _, child in ipairs(node.children or {}) do
      if o and child == id then o.VisualUI.edit({{op = "remove", id = id}, {op = "add", id = id, parent = parent, value = nodes[id]}}) end
    end
  end
end

return CardWindow
