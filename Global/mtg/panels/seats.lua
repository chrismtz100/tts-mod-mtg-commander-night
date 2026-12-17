-- The seat window, the spectators' button that opens it, and the question to the host when someone
-- wants a new seat in a Round game under way. Only the parts somebody needs are in the document.
local Kit = require("mtg.panels.kit")
local Board = require("mtg.board")
local State = require("mtg.state")
local HEX = require("mtg.panels.seat").HEX
local Seats = {}

local BORDER, ROW, GAP = 4, 46, 12
local WIDTH, ASK = 560 + 2 * BORDER, 160 + 2 * BORDER -- positions count from inside the border

local function ask(d, y, ctx)
  Kit.only(Kit.box(d, "ask", 0, y, WIDTH, ASK, "#241d18f5", {radius = 12, borderWidth = BORDER, borderColor = "#6a4a34"}), {ctx.host})
  d.parent = "ask"
  Kit.text(d, "question", 20, 14, 520, 36, ctx.asking .. " wants to join.", 24, {fontStyle = "bold"})
  Kit.text(d, "detail", 20, 50, 520, 30, "Every board will move to make room, cards included.", 18, {color = "#d3c7b5"})
  Kit.button(d, "letin", 20, 96, 250, 48, "Let them in", 22, {background = "#4f6f3a"})
  Kit.button(d, "notnow", 290, 96, 250, 48, "Not now", 22)
  d.parent = nil
end

local function window(d, y, height, s, ctx, open)
  Kit.only(Kit.box(d, "window", 0, y, WIDTH, height, "#241d18f5", {radius = 12, borderWidth = BORDER, borderColor = "#6a4a34"}), open)
  d.parent = "window"
  Kit.text(d, "title", 24, 12, 400, 44, "Choose your seat", 28, {fontStyle = "bold"})
  for i, c in ipairs(s.order) do
    local top, name = 62 + (i - 1) * ROW, ctx.names[c]
    Kit.box(d, "dot." .. c, 26, top + 13, 20, 20, HEX[c], {radius = 10})
    Kit.text(d, "colour." .. c, 58, top, 90, ROW, c, 20)
    local status = name or ctx.hasCards[c] and "empty, has cards" or "empty"
    Kit.text(d, "who." .. c, 154, top, 250, ROW, status, 20,
      {color = name and "#ffffff" or "#b9ab98", overflow = "hidden", textOverflow = "ellipsis"})
    if not name and not ctx.promised[c] then
      Kit.button(d, "sit." .. c, 430, top + 4, 106, 38, "Sit", 20, {background = "#4f6f3a"})
    else
      local others = {}
      for _, v in ipairs(open) do if v ~= c then others[#others + 1] = v end end
      Kit.only(Kit.text(d, "taken." .. c, 430, top, 106, ROW, "taken", 18, {textAlign = "center", color = "#b9ab98"}), others)
      Kit.only(Kit.text(d, "you." .. c, 430, top, 106, ROW, "you", 18, {textAlign = "center", color = "#8fd0b8"}),
        ctx.choosingSeat[c] and {c} or {})
    end
  end
  local foot, sitting, watching = height - 2 * BORDER - 66, {}, {}
  if #s.order < #State.COLORS then
    Kit.button(d, "newseat", 24, foot, 250, 48, "New seat", 22)
  else
    Kit.text(d, "full", 24, foot, 250, 48, "Table is full", 20, {textAlign = "center", color = "#b9ab98"})
  end
  for _, c in ipairs(open) do
    local list = s.seats[c] and sitting or watching
    list[#list + 1] = c
  end
  Kit.only(Kit.button(d, "stay", 286, foot, 250, 48, "Stay here", 22), sitting)
  Kit.only(Kit.button(d, "stay.watch", 286, foot, 250, 48, "Just watch", 22), watching)
  d.parent = nil
end

-- ctx.choosingSeat, ctx.hasCards, ctx.promised = {[colour] = true}; ctx.asking: who waits for the host.
-- Returns nil when there is nothing to show.
function Seats.document(s, ctx)
  local open = {}
  for _, c in ipairs(Kit.VIEWERS) do if ctx.choosingSeat[c] then open[#open + 1] = c end end
  local windowHeight = 62 + #s.order * ROW + 78 + 2 * BORDER
  local button = ctx.watchers and not ctx.choosingSeat.Grey
  local height = (ctx.asking and ASK + GAP or 0) + (#open > 0 and windowHeight + GAP or 0) + (button and 56 + GAP or 0) - GAP
  if height <= 0 then return nil end

  local d, y = Kit.new("seats", WIDTH, height), 0
  if ctx.asking then ask(d, y, ctx); y = y + ASK + GAP end
  if #open > 0 then window(d, y, windowHeight, s, ctx, open); y = y + windowHeight + GAP end
  if button then
    Kit.only(Kit.button(d, "chooseseat", 154, y, 260, 56, "Choose a seat", 26, {background = "#4f6f3a", fontStyle = "bold"}), {"Grey"})
  end
  return d
end

function Seats.update(s, ctx)
  local o = Board.panelObject("join")
  if not o then return end
  local d = Seats.document(s, ctx)
  if not d then return Kit.hide(o.VisualUI, o.guid) end
  local low = not d.nodes.window and not d.nodes.ask -- a lone button keeps out of the way
  Kit.show(o.VisualUI, o.guid, d, {space = "screen-fit", anchor = "center", width = WIDTH, height = d.nodes.root.style.height,
    y = low and 300 or 0})
end

return Seats
