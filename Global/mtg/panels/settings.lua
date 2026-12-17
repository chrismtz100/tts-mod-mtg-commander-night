-- Table settings. The panel lies over the middle of the table and only the host sees it.
local Kit = require("mtg.panels.kit")
local Board = require("mtg.board")
local Layout = require("mtg.layout")
local Settings = {}

Settings.ON, Settings.OFF = "#2f6f5b", "#394244"
local WIDTH, HEIGHT, ROW = 900, 800, 96

local function choice(d, id, x, y, w, label, on)
  Kit.button(d, id, x, y + 12, w, 72, label, 38, {background = on and Settings.ON or Settings.OFF})
end

local function stepper(d, id, value, y, text)
  Kit.button(d, id .. ".-1", 450, y + 12, 90, 72, "−", 48)
  Kit.text(d, value, 545, y + 12, 230, 72, text, 42, {textAlign = "center", fontStyle = "bold"})
  Kit.button(d, id .. ".1", 780, y + 12, 90, 72, "+", 48)
end

-- Which seat should go? Empty ones first.
local function chooseSeat(d, s, ctx)
  local empty, taken = {}, {}
  for _, c in ipairs(s.order) do
    local list = ctx.names[c] and taken or empty
    list[#list + 1] = c
  end
  for _, c in ipairs(taken) do empty[#empty + 1] = c end
  Kit.text(d, "which", 30, 112, 840, 60, "Remove which seat? Its cards go into a bag on the table.", 34, {color = "#c9c7bb"})
  for i, c in ipairs(empty) do
    local x, y = 30 + ((i - 1) % 2) * 425, 190 + math.floor((i - 1) / 2) * 120
    Kit.button(d, "remove." .. c, x, y, 415, 100, c .. (ctx.names[c] and " – " .. ctx.names[c] or " – empty"), 34)
  end
  Kit.button(d, "back", 30, 690, 415, 80, "Back", 38)
  return d
end

-- ctx.host is the host's colour
function Settings.document(s, ctx)
  local d = Kit.new("settings", WIDTH, HEIGHT, {background = "#1b2322", radius = 26, borderWidth = 12, borderColor = "#6a4a34"})
  d.nodes.root.props.visibleTo = ctx.host
  Kit.text(d, "title", 30, 24, 500, 76, "Table settings", 52, {fontStyle = "bold"})
  Kit.button(d, "close", 690, 26, 180, 72, "Close", 38)

  if ctx.removing then return chooseSeat(d, s, ctx) end

  local y = 112
  local function row(id, label)
    Kit.box(d, "line." .. id, 30, y, WIDTH - 60, 2, "#394244")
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
  choice(d, "clocks", 450, at, 420, s.clocks.running and "Pause" or s.turn and "Resume" or "Start", false)
  at = row("newgame", "New game")
  Kit.button(d, "newgame", 450, at + 12, 420, 72, "Reset for a new game", 38, {background = "#8c1f17"})
  return d
end

function Settings.update(s, ctx)
  local o = Board.panelObject("settings")
  if not o then return end
  if not ctx.settingsOpen then return Kit.hide(o.VisualUI, o.guid) end
  local pose = Layout.compute(s).seats[ctx.host]
  o.setRotation({0, pose and pose.yaw or 0, 0}) -- faces the host, wherever they sit
  local placement = Kit.flat(WIDTH, HEIGHT)
  placement.position = {0, 1.4, 0} -- clear of cards lying in the middle
  Kit.show(o.VisualUI, o.guid, Settings.document(s, ctx), placement)
end

return Settings
