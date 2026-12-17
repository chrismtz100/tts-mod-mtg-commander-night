local Kit = require("mtg.panels.kit")
local Scores = require("mtg.panels.scores")
local Join = require("mtg.panels.join")
local Picker = require("mtg.panels.picker")
local State = require("mtg.state")

local function game(n)
  local s = State.new()
  for i = 1, n do State.addSeat(s) end
  return s
end
local function none() return false end

test("an empty seat nobody has used can be given away", function()
  local s = game(3)
  eq(State.unusedSeat(s, {[s.order[1]] = true}, none), s.order[2])
end)

test("a seat with cards, turns or the current turn is never given away", function()
  local s = game(4)
  s.turn = s.order[2]; s.seats[s.order[3]].turns = 1
  eq(State.unusedSeat(s, {[s.order[1]] = true}, function(c) return c == s.order[4] end), nil)
end)

test("a taken or promised seat is never given away", function()
  local s = game(2)
  eq(State.unusedSeat(s, {Red = true, Blue = true}, none), nil)
end)

test("the scoreboard lists seats in turn order with life and names", function()
  local s = game(4); State.setLife(s, "Blue", 17); s.turn = "Blue"
  local n = Scores.document(s, {names = {Blue = "Sam"}, collapsed = {}}).nodes
  for i, c in ipairs(s.order) do
    eq(n["life." .. i].props.text, tostring(s.seats[c].life)); eq(n["name." .. i].props.text, c == "Blue" and "Sam" or c)
    eq(n["turn." .. i].props.visible, c == "Blue")
  end
  eq(n["life.5"], nil)
end)

test("collapsing hides the rows for that colour only", function()
  local n = Scores.document(game(2), {names = {}, collapsed = {Red = true}}).nodes
  eq(n.rows.props.visibleTo:find("Red"), nil); eq(n.rows.props.visibleTo:find("Blue") ~= nil, true)
  eq(n["scores.show"].props.visibleTo, "Red"); eq(n["scores.hide"].props.visibleTo:find("Red"), nil)
  n = Scores.document(game(2), {names = {}, collapsed = {}}).nodes
  eq(n["scores.show"].props.visible, false); eq(n.rows.props.visible, true)
end)

test("the join button knows when the table is full", function()
  local n = Join.document(game(7), {host = "Red"}).nodes
  eq(n.join.props.visible, true); eq(n.full.props.visible, false); eq(n.join.props.visibleTo, "Grey")
  n = Join.document(game(8), {host = "Red"}).nodes
  eq(n.join.props.visible, false); eq(n.full.props.visible, true)
end)

test("at eight seats an unused one can still be joined", function()
  eq(Join.document(game(8), {host = "Red", seatFree = true}).nodes.join.props.visible, true)
end)

test("the host is asked about one joiner at a time", function()
  local n = Join.document(game(4), {host = "Red", asking = "Sam"}).nodes
  eq(n.ask.props.visible, true); eq(n.ask.props.visibleTo, "Red"); eq(n.question.props.text:find("Sam") ~= nil, true)
  eq(Join.document(game(4), {host = "Red"}).nodes.ask.props.visible, false)
end)

test("the playmat picker is seen only by those choosing", function()
  local d = Picker.document({Red = {seat = "Red"}, Blue = {seat = "Blue", link = "http://a/b.png"}})
  eq(d.nodes.root.props.visibleTo, "Red, Blue")
  eq(d.nodes.preview.props.visibleTo, "Blue"); eq(d.nodes.use.props.visibleTo, "Blue")
  eq(d.nodes["mat.Frost"] ~= nil, true)
end)

test("opening the picker for one more player only edits it", function()
  local edits = Kit.diff(Picker.document({Red = {seat = "Red"}}), Picker.document({Red = {seat = "Red"}, Blue = {seat = "Blue"}}))
  eq(edits ~= nil, true)
end)

test("each link tried gets a fresh empty box", function()
  local before, after = Picker.document({Red = {seat = "Red"}}, 0), Picker.document({Red = {seat = "Red"}}, 1)
  eq(before.nodes["link.0"].props.value, ""); eq(after.nodes["link.0"], nil); eq(after.nodes["link.1"].props.value, "")
end)
