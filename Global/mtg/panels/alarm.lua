-- What covers the whole screen: the layer that catches clicks while someone aims, and the nuke's countdown.
local Kit = require("mtg.panels.kit")
local Board = require("mtg.board")
local Alarm = {}

-- Larger than any screen, with its middle in the middle. A screen is 800 high, and 1200 or more wide.
local WIDTH, HEIGHT = 4000, 2400
local PLACE = {space = "screen", anchor = "center", width = WIDTH, height = HEIGHT}
local MX, MY = WIDTH / 2, HEIGHT / 2
local CLEAR = "#00000001" -- can't be seen, but still catches clicks

function Alarm.layerDocument(viewers)
  local d = Kit.new("aimlayer", WIDTH, HEIGHT, {background = "#00000000"})
  Kit.only(d.nodes.root, viewers)
  local all = Kit.button(d, "aimat", 0, 0, WIDTH, HEIGHT, "", 10, {background = CLEAR, borderWidth = 0, radius = 0})
  all.events = {["pointer-down"] = {callback = "act"}}
  Kit.box(d, "aimbar", MX - 380, MY - 322, 760, 52, "#241d18f2", {radius = 12})
  Kit.text(d, "aimnote", MX - 364, MY - 322, 590, 52, "Click anywhere to shoot. You can't pick things up while aiming.", 20)
  Kit.button(d, "aimstop", MX + 226, MY - 316, 148, 40, "Stop aiming", 20, {background = "#8c1f17"})
  return d
end

-- Puts the layer over the screens of those who are aiming. Returns true if it has just appeared: TTS draws what
-- was shown last on top, so the cannon's window must then be shown again.
local layered = false
function Alarm.layer(aiming)
  local o = Board.panelObject("aimlayer")
  if not o then return false end
  local viewers = {}
  for _, c in ipairs(Kit.VIEWERS) do if aiming[c] and aiming[c].live then viewers[#viewers + 1] = c end end
  local before = layered
  layered = #viewers > 0
  if not layered then Kit.hide(o.VisualUI, o.guid) return false end
  Kit.show(o.VisualUI, o.guid, Alarm.layerDocument(viewers), PLACE)
  return not before
end

-- Everyone sees the countdown. Only what is painted stops clicks, so that is little.
function Alarm.countDocument(n, name, lit)
  local d = Kit.new("alarm", WIDTH, HEIGHT, {background = "#00000000"})
  local red = lit and "#e0201acc" or "#5a0d0acc"
  Kit.box(d, "top", 0, MY - 400, WIDTH, 26, red)
  Kit.box(d, "bottom", 0, MY + 374, WIDTH, 26, red)
  Kit.box(d, "band", 0, MY - 290, WIDTH, 84, red)
  Kit.text(d, "warning", MX - 500, MY - 288, 1000, 52, "WARNING", 44, {textAlign = "center", fontStyle = "bold"})
  Kit.text(d, "whom", MX - 500, MY - 244, 1000, 34, "Nuke incoming: " .. name, 24, {textAlign = "center"})
  Kit.text(d, "count", MX - 300, MY - 190, 600, 380, tostring(n), 290, {textAlign = "center", fontStyle = "bold", color = lit and "#ff4030" or "#ffffff"})
  return d
end

-- n: the number, or nil to take it away. lit: it flashes.
function Alarm.countdown(n, name, lit)
  local o = Board.panelObject("alarm")
  if not o then return end
  if not n then return Kit.hide(o.VisualUI, o.guid) end
  Kit.show(o.VisualUI, o.guid, Alarm.countDocument(n, name, lit), PLACE)
end

return Alarm
