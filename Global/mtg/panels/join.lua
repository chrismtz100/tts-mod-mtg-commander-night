-- The spectators' Join button, and the question to the host when a Round game is under way.
local Kit = require("mtg.panels.kit")
local Board = require("mtg.board")
local State = require("mtg.state")
local Join = {}

local WIDTH, HEIGHT = 560, 260

-- ctx.seatFree: an unused seat exists. ctx.asking: the name of the person waiting for the host.
function Join.document(s, ctx)
  local full = #s.order >= #State.COLORS and not ctx.seatFree
  local d = Kit.new("join", WIDTH, HEIGHT)
  local join = Kit.button(d, "join", 150, 180, 260, 64, "Join table", 30, {background = "#2f6f5b", fontStyle = "bold"})
  Kit.only(join, {"Grey"}); join.props.visible = not full
  local note = Kit.box(d, "full", 150, 180, 260, 64, "#111617e6", {radius = 8})
  Kit.only(note, {"Grey"}); note.props.visible = full
  d.parent = "full"
  Kit.text(d, "fulltext", 0, 0, 260, 64, "Table is full", 26, {textAlign = "center"})
  d.parent = nil

  local ask = Kit.box(d, "ask", 0, 0, WIDTH, 160, "#1b2322f5", {radius = 12, borderWidth = 4, borderColor = "#6a4a34"})
  Kit.only(ask, {ctx.host}); ask.props.visible = ctx.asking ~= nil
  d.parent = "ask"
  Kit.text(d, "question", 20, 14, WIDTH - 40, 36, (ctx.asking or "Someone") .. " wants to join.", 24, {fontStyle = "bold"})
  Kit.text(d, "detail", 20, 50, WIDTH - 40, 30, "Every board will move to make room, cards included.", 18, {color = "#c9c7bb"})
  Kit.button(d, "letin", 20, 96, 250, 48, "Let them in", 22, {background = "#2f6f5b"})
  Kit.button(d, "notnow", 290, 96, 250, 48, "Not now", 22)
  d.parent = nil
  return d
end

function Join.update(s, ctx)
  local o = Board.panelObject("join")
  if o then
    Kit.show(o.VisualUI, o.guid, Join.document(s, ctx), {space = "screen", anchor = "center",
      width = WIDTH, height = HEIGHT, x = 0, y = 120})
  end
end

return Join
