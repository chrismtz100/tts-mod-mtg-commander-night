-- Table settings: a window on the host's screen. Nobody else sees it.
local Kit = require("mtg.panels.kit")
local Board = require("mtg.board")
local View = require("mtg.view")
local HEX = require("mtg.panels.seat").HEX
local Settings = {}

Settings.ON, Settings.OFF = "#4f6f3a", "#4a3d33"
local BORDER, ROW = 12, 96
local WIDTH, HEIGHT = 900 + 2 * BORDER, 1012 + 2 * BORDER -- positions count from inside the border
local SCALE = 0.7 -- drawn large, shown at this size on screen

local function choice(d, id, x, y, w, label, on)
  Kit.button(d, id, x, y + 12, w, 72, label, 38, {background = on and Settings.ON or Settings.OFF})
end

local function stepper(d, id, value, y, text)
  Kit.button(d, id .. ".-1", 450, y + 12, 90, 72, "−", 48)
  Kit.text(d, value, 545, y + 12, 230, 72, text, 42, {textAlign = "center", fontStyle = "bold"})
  Kit.button(d, id .. ".1", 780, y + 12, 90, 72, "+", 48)
end

-- A picture of each background with its name below. Both can be pressed.
local function backgrounds(d, y, shown)
  local w, gap = 160, 10
  for i, b in ipairs(View.BACKGROUNDS) do
    local x = 30 + (i - 1) * (w + gap)
    Kit.add(d, "backgroundthumb." .. b.key, "tts.image", x, y, w, 90, {image = b.thumb, scale = "crop"}, {radius = 8})
    Kit.button(d, "background." .. b.key .. ".picture", x, y, w, 90, "", 20, {background = "#00000000", borderWidth = 0})
    Kit.button(d, "background." .. b.key, x, y + 94, w, 46, b.name, 28, {background = shown == b.key and Settings.ON or Settings.OFF})
  end
end

-- Whose turn should it be? In turn order.
local function chooseTurn(d, s, ctx)
  Kit.text(d, "which", 30, 112, 840, 60, "Whose turn is it? Their turn clock starts from zero.", 34, {color = "#d3c7b5"})
  for i, c in ipairs(s.order) do
    local x, y = 30 + ((i - 1) % 2) * 425, 190 + math.floor((i - 1) / 2) * 120
    Kit.button(d, "turn." .. c, x, y, 415, 100, (ctx.names[c] or c .. " (empty)") .. (s.turn == c and " – now" or ""), 34,
      {background = s.turn == c and Settings.ON or Settings.OFF})
    Kit.box(d, "turnc." .. c, x, y, 14, 100, HEX[c])
  end
  return d
end

-- Which seat should go? Empty ones first.
local function chooseSeat(d, s, ctx)
  local empty, taken = {}, {}
  for _, c in ipairs(s.order) do
    local list = ctx.names[c] and taken or empty
    list[#list + 1] = c
  end
  for _, c in ipairs(taken) do empty[#empty + 1] = c end
  Kit.text(d, "which", 30, 112, 840, 60, "Remove which seat? Its cards go into a bag on the table.", 34, {color = "#d3c7b5"})
  for i, c in ipairs(empty) do
    local x, y = 30 + ((i - 1) % 2) * 425, 190 + math.floor((i - 1) / 2) * 120
    Kit.button(d, "remove." .. c, x, y, 415, 100, c .. (ctx.names[c] and " – " .. ctx.names[c] or " – empty"), 34)
  end
  Kit.button(d, "back", 30, 690, 415, 80, "Back", 38)
  return d
end

-- ctx.hosts: the colours of the host and the Game Master. ctx.background: the key of the one that shows
function Settings.document(s, ctx)
  local d = Kit.new("settings", WIDTH, HEIGHT, {background = "#241d18", radius = 26, borderWidth = BORDER, borderColor = "#6a4a34"})
  d.nodes.root.props.visibleTo = ctx.hosts or ctx.host
  Kit.text(d, "title", 30, 24, 500, 76, "Table settings", 52, {fontStyle = "bold"})
  Kit.button(d, "close", 690, 26, 180, 72, "Close", 38)

  if ctx.turning then d.nodes.title.props.text = "Set turn"; return chooseTurn(d, s, ctx) end
  if ctx.removing then return chooseSeat(d, s, ctx) end

  local y = 112
  local function row(id, label)
    Kit.box(d, "line." .. id, 30, y, 840, 2, "#4a3d33")
    Kit.text(d, "label." .. id, 30, y, 400, ROW, label, 40)
    y = y + ROW
    return y - ROW
  end

  local at = row("shape", "Shape")
  choice(d, "shape.rect", 450, at, 225, "Rectangle", s.shape == "rect")
  choice(d, "shape.round", 685, at, 185, "Round", s.shape == "round")
  stepper(d, "players", "players", row("players", "Players"), tostring(#s.order))
  at = row("startlife", "Starting life")
  choice(d, "startlife.40", 450, at, 205, "40", s.startLife == 40)
  choice(d, "startlife.20", 665, at, 205, "20", s.startLife == 20)
  at = row("alarm", "Turn reminder")
  choice(d, "alarm.on", 450, at, 205, "On", s.alarm.on)
  choice(d, "alarm.off", 665, at, 205, "Off", not s.alarm.on)
  stepper(d, "minutes", "minutes", row("minutes", "Remind after"), s.alarm.min .. " min")
  at = row("clocks", "Clocks")
  choice(d, "clocks", 450, at, 420, s.clocks.running and "Pause" or s.turn and "Resume" or ctx.rolling and "Rolling" or "Start", false)
  Kit.box(d, "line.background", 30, y, 840, 2, "#4a3d33")
  Kit.text(d, "label.background", 30, y + 4, 400, 48, "Background", 40)
  backgrounds(d, y + 54, ctx.background)
  y = y + 204
  at = row("newgame", "New game")
  Kit.button(d, "newgame", 450, at + 12, 420, 72, "Reset for a new game", 38, {background = "#8c1f17"})
  return d
end

function Settings.update(s, ctx)
  local o = Board.panelObject("settings")
  if not o then return end
  if not ctx.settingsOpen then return Kit.hide(o.VisualUI, o.guid) end
  Kit.show(o.VisualUI, o.guid, Kit.scale(Settings.document(s, ctx), SCALE),
    {space = "screen-fit", anchor = "center", width = WIDTH * SCALE, height = HEIGHT * SCALE})
end

return Settings
