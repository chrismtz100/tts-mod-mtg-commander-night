-- On-screen scoreboard. Display only; each colour can collapse it for themselves.
local Kit = require("mtg.panels.kit")
local Board = require("mtg.board")
local SeatPanel = require("mtg.panels.seat")
local HEX = SeatPanel.HEX
local State = require("mtg.state")
local Scores = {}

local WIDTH, HEADER, ROW = 236, 34, 32

-- ctx.collapsed = {[colour] = true}
function Scores.document(s, ctx)
  local open, shut = {}, {}
  for _, c in ipairs(Kit.VIEWERS) do
    local list = ctx.collapsed[c] and shut or open
    list[#list + 1] = c
  end
  local d = Kit.new("scores", WIDTH, HEADER + ROW * #s.order + 6)
  Kit.box(d, "header", 0, 0, WIDTH, HEADER, "#1a1512e6", {radius = 8})
  Kit.text(d, "title", 12, 0, 100, HEADER, "Life", 18, {color = "#b9ab98"})
  Kit.only(Kit.button(d, "scores.hide", WIDTH - 64, 4, 58, 26, "Hide", 15), open)
  Kit.only(Kit.button(d, "scores.show", WIDTH - 64, 4, 58, 26, "Show", 15), shut)
  Kit.only(Kit.box(d, "rows", 0, HEADER, WIDTH, ROW * #s.order + 6, "#1a1512cc", {radius = 8}), open)
  d.parent = "rows"
  for i, c in ipairs(s.order) do
    local y, mine = 3 + (i - 1) * ROW, s.turn == c
    Kit.box(d, "turn." .. i, 3, y, WIDTH - 6, ROW, "#ffffff24", {radius = 6, borderWidth = 2, borderColor = HEX[c]}).props.visible = mine
    Kit.box(d, "dot." .. i, 12, y + 9, 14, 14, HEX[c], {radius = 7})
    local poison = State.poison(s.seats[c])
    Kit.text(d, "poison." .. i, 124, y, 50, ROW, poison > 0 and "P " .. poison or "", 16, {textAlign = "right", color = "#a5d16a"})
    Kit.text(d, "name." .. i, 34, y, poison > 0 and 92 or 130, ROW, ctx.names[c] or c, 17, {overflow = "hidden", textOverflow = "ellipsis"})
    local low = SeatPanel.HEALTH[State.danger(s, c)]
    local number = Kit.text(d, "life." .. i, 160, y, 64, ROW, tostring(s.seats[c].life), 20,
      {textAlign = "right", fontStyle = "bold", color = low and low.text or SeatPanel.PLAIN})
    SeatPanel.skull(d, "skull." .. i, 200, y, 26, ROW, 24, number, State.isDead(s, c), ctx.blink)
  end
  d.parent = nil
  return d
end

function Scores.update(s, ctx)
  local o = Board.panelObject("scores")
  if not o then return end
  -- TTS lists the connected players in the same corner, one line each; stay below them.
  local below = 46 + 37 * math.max(1, ctx.people)
  Kit.show(o.VisualUI, o.guid, Scores.document(s, ctx), {space = "screen", anchor = "top-right",
    width = WIDTH, height = HEADER + ROW * #s.order + 6, x = 10, y = below})
end

return Scores
