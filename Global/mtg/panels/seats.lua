-- Choosing what to be and where to sit: the welcome window, the list of seats, the questions to the host and to
-- someone who is asked to swap, and the strip for those without a seat. Only the parts somebody needs are in the document.
local Kit = require("mtg.panels.kit")
local Board = require("mtg.board")
local State = require("mtg.state")
local HEX = require("mtg.panels.seat").HEX
local Seats = {}

local BORDER, ROW, GAP = 4, 46, 12
local WIDTH, ASK, WELCOME = 560 + 2 * BORDER, 160 + 2 * BORDER, 284 + 2 * BORDER -- positions count from inside the border
local GREEN, PLAIN, DIM, SOFT = "#4f6f3a", "#4a3d33", "#b9ab98", "#d3c7b5"
local STRIP_W, STRIP_H, STRIP_Y = 716, 60, 400 -- below the middle: TTS has no anchor at the bottom

local function frame(d, id, y, height, viewers)
  Kit.only(Kit.box(d, id, 0, y, WIDTH, height, "#241d18f5", {radius = 12, borderWidth = BORDER, borderColor = "#6a4a34"}), viewers)
  d.parent = id
end

local WANTS = {
  seat = {" wants to join.", "Every board will move to make room, cards included.", "Let them in"},
  sit = {" wants to sit at ", "It holds someone else's cards. They will see that hand.", "Let them sit"},
  gm = {" wants to be Game Master.", "They will see every hand, and can touch everything but the cannons.", "Allow"},
}
local function askHost(d, y, ctx)
  local wants = WANTS[ctx.askingFor or "seat"]
  frame(d, "ask", y, ASK, {ctx.host})
  Kit.text(d, "question", 20, 14, 520, 36, ctx.asking .. wants[1] .. (ctx.askingFor == "sit" and ctx.askingSeat .. "." or ""), 24,
    {fontStyle = "bold", overflow = "hidden", textOverflow = "ellipsis"})
  Kit.text(d, "detail", 20, 50, 520, 30, wants[2], 17, {color = SOFT})
  Kit.button(d, "letin", 20, 96, 250, 48, wants[3], 22, {background = GREEN})
  Kit.button(d, "notnow", 290, 96, 250, 48, "Not now", 22)
  d.parent = nil
end

-- One for each person asked, all in the same place: each sees only their own.
local function askSwap(d, y, colour, name)
  local id = "swapask." .. colour
  frame(d, id, y, ASK, {colour})
  Kit.text(d, "swapwho." .. colour, 20, 14, 520, 36, name .. " wants to swap places with you.", 22,
    {fontStyle = "bold", overflow = "hidden", textOverflow = "ellipsis"})
  Kit.text(d, "swaphow." .. colour, 20, 50, 520, 30, "Your boards trade places. You keep your cards and color.", 17, {color = SOFT})
  Kit.button(d, "swapyes." .. colour, 20, 96, 250, 48, "Swap", 22, {background = GREEN})
  Kit.button(d, "swapno." .. colour, 290, 96, 250, 48, "No thanks", 22)
  d.parent = nil
end

local function welcome(d, y, ctx, viewers)
  frame(d, "welcome", y, WELCOME, viewers)
  Kit.text(d, "hello", 24, 16, 512, 44, "Welcome to Commander Night", 28, {fontStyle = "bold", textAlign = "center"})
  for i, b in ipairs({
    {"play", "Play", "Sit down", "right away", GREEN},
    {"watch", "Watch", "No hands shown,", "hands off", PLAIN},
    {"gm", "Game Master", ctx.gm and "Taken by" or "Sees every hand,", ctx.gm or "no cannons", PLAIN},
  }) do
    local x = 24 + (i - 1) * 175
    Kit.button(d, b[1], x, 76, 162, 64, b[2], i == 3 and 21 or 26, {background = b[5], fontStyle = "bold"})
    Kit.text(d, b[1] .. ".1", x, 146, 162, 24, b[3], 16, {textAlign = "center", color = SOFT})
    Kit.text(d, b[1] .. ".2", x, 168, 162, 24, b[4], 16, {textAlign = "center", color = SOFT, overflow = "hidden", textOverflow = "ellipsis"})
  end
  Kit.button(d, "chooseseat", 24, 216, 512, 44, "Choose a color instead", 20)
  d.parent = nil
end

local function list(d, y, height, s, ctx, viewers)
  local sitting, watching = {}, {}
  for _, c in ipairs(viewers) do
    local group = s.seats[c] and sitting or watching
    group[#group + 1] = c
  end
  frame(d, "window", y, height, viewers)
  Kit.text(d, "title", 24, 12, 250, 44, "Choose your seat", 28, {fontStyle = "bold"})
  Kit.only(Kit.text(d, "locked", 280, 12, 256, 44, "Locked until the next game", 17, {textAlign = "right", color = DIM}), ctx.locked and sitting or {})
  for i, c in ipairs(s.order) do
    local top, name = 62 + (i - 1) * ROW, ctx.names[c]
    local free = not name and not ctx.promised[c]
    Kit.box(d, "dot." .. c, 26, top + 13, 20, 20, HEX[c], {radius = 10})
    Kit.text(d, "colour." .. c, 58, top, 90, ROW, c, 20)
    Kit.text(d, "who." .. c, 154, top, 250, ROW, name or ctx.hasCards[c] and "empty, has cards" or "empty", 20,
      {color = name and "#ffffff" or DIM, overflow = "hidden", textOverflow = "ellipsis"})
    local others, taken = {}, {}
    for _, v in ipairs(sitting) do if v ~= c then others[#others + 1] = v end end
    if free then Kit.only(Kit.button(d, "sit." .. c, 410, top + 4, 126, 38, "Sit", 20, {background = GREEN}), watching)
    else for _, v in ipairs(watching) do taken[#taken + 1] = v end end
    if not ctx.locked and (free or name) then
      Kit.only(Kit.button(d, (free and "move." or "swap.") .. c, 410, top + 4, 126, 38, free and "Move here" or "Ask to swap", 18, {background = free and GREEN or "#365a79"}, "Keep your cards and color when you move"), others)
    else
      for _, v in ipairs(others) do taken[#taken + 1] = v end
    end
    Kit.only(Kit.text(d, "taken." .. c, 410, top, 126, ROW, free and "" or "taken", 18, {textAlign = "center", color = DIM}), taken)
    Kit.only(Kit.text(d, "you." .. c, 410, top, 126, ROW, "Your seat", 18, {textAlign = "center", color = "#8fd0b8"}),
      ctx.choosingSeat[c] and {c} or {})
  end
  local foot = height - 2 * BORDER - 66
  if #s.order < #State.COLORS then Kit.only(Kit.button(d, "newseat", 24, foot, 250, 48, "New seat", 22), watching)
  else Kit.only(Kit.text(d, "full", 24, foot, 250, 48, "Table is full", 20, {textAlign = "center", color = DIM}), watching) end
  Kit.only(Kit.button(d, "back", 286, foot, 250, 48, "Back", 22), watching)
  Kit.only(Kit.button(d, "watch.seat", 24, foot, 120, 48, "Watch", 20), sitting)
  Kit.only(Kit.button(d, "gm.seat", 156, foot, 190, 48, "Be Game Master", 20), sitting)
  Kit.only(Kit.button(d, "stay", 358, foot, 178, 48, "Stay here", 20), sitting)
  d.parent = nil
end

-- ctx.choosingSeat = {[colour] = "welcome" or "list"}; ctx.hasCards, ctx.promised = {[colour] = true};
-- ctx.asking: who waits for the host, askingFor: "seat", "sit" or "gm", askingSeat: the colour for "sit";
-- ctx.swaps = {[colour asked] = who asks}; ctx.locked; ctx.gm: the Game Master's name. Returns nil when there is nothing to show.
function Seats.document(s, ctx)
  local views, asked = {welcome = {}, list = {}}, {}
  for _, c in ipairs(Kit.VIEWERS) do
    local view = views[ctx.choosingSeat[c] or ""]
    if view then view[#view + 1] = c end
    if ctx.swaps and ctx.swaps[c] then asked[#asked + 1] = c end
  end
  local listHeight = 62 + #s.order * ROW + 78 + 2 * BORDER
  -- The welcome window and the list are never seen by the same person, so they share a place.
  local tall = math.max(#views.welcome > 0 and WELCOME or 0, #views.list > 0 and listHeight or 0)
  local height = (ctx.asking and ASK + GAP or 0) + (#asked > 0 and ASK + GAP or 0) + (tall > 0 and tall + GAP or 0) - GAP
  if height <= 0 then return nil end

  local d, y = Kit.new("seats", WIDTH, height), 0
  if ctx.asking then askHost(d, y, ctx); y = y + ASK + GAP end
  if #asked > 0 then
    for _, c in ipairs(asked) do askSwap(d, y, c, ctx.swaps[c]) end
    y = y + ASK + GAP
  end
  if #views.welcome > 0 then welcome(d, y, ctx, views.welcome) end
  if #views.list > 0 then list(d, y, listHeight, s, ctx, views.list) end
  return d
end

-- At the bottom of the screen for spectators and the Game Master. ctx.making: who a seat is being made for.
function Seats.strip(ctx)
  local watching = ctx.watchers and not ctx.choosingSeat.Grey
  if not watching and not ctx.gm then return nil end
  local d = Kit.new("strip", STRIP_W, STRIP_H)
  local look = {radius = 12}
  Kit.only(Kit.box(d, "watching", 0, 0, STRIP_W, STRIP_H, "#241d18f5", look), watching and {"Grey"} or {})
  d.parent = "watching"
  Kit.text(d, "status", 18, 0, 270, STRIP_H, ctx.making and "Making a seat for " .. ctx.making .. "..." or "You're watching", 19,
    {overflow = "hidden", textOverflow = "ellipsis"})
  Kit.button(d, "play", 296, 8, 100, 44, "Play", 21, {background = GREEN, fontStyle = "bold"})
  Kit.button(d, "chooseseat", 404, 8, 150, 44, "Choose a color", 18)
  Kit.button(d, "gm", 562, 8, 142, 44, "Game Master", 18)
  d.parent = nil
  Kit.only(Kit.box(d, "mastering", 98, 0, 520, STRIP_H, "#241d18f5", look), ctx.gm and {"Black"} or {})
  d.parent = "mastering"
  Kit.text(d, "master", 18, 0, 340, STRIP_H, "You're Game Master: all hands, no cannons", 17)
  Kit.button(d, "watch", 380, 8, 128, 44, "Stop", 19)
  d.parent = nil
  return d
end

function Seats.update(s, ctx)
  local o, strip = Board.panelObject("join"), Board.panelObject("strip")
  local d = Seats.document(s, ctx)
  if o and d then
    Kit.show(o.VisualUI, o.guid, d, {space = "screen-fit", anchor = "center", width = WIDTH, height = d.nodes.root.style.height})
  elseif o then Kit.hide(o.VisualUI, o.guid) end
  d = Seats.strip(ctx)
  if strip and d then
    Kit.show(strip.VisualUI, strip.guid, d, {space = "screen-fit", anchor = "center", width = STRIP_W, height = STRIP_H, y = STRIP_Y})
  elseif strip then Kit.hide(strip.VisualUI, strip.guid) end
end

return Seats
