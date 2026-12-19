local Kit = require("mtg.panels.kit")
local Scores = require("mtg.panels.scores")
local Seats = require("mtg.panels.seats")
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
  s.seats[s.order[1]].life = 10
  n = Scores.document(s, ctx or {names = {}, collapsed = {}}).nodes
  eq({n["life.1"].style.color, n["life.2"].style.color}, {require("mtg.panels.seat").HEALTH[2].text, "#ffffff"})
  s.seats[s.order[1]].life = 0
  n = Scores.document(s, {names = {}, collapsed = {}}).nodes
  eq({n["life.1"].props.visible, n["skull.1"].props.visible, n["life.2"].props.visible, n["skull.2"].props.visible}, {false, true, true, false})
end)

test("collapsing hides the rows for that colour only", function()
  local n = Scores.document(game(2), {names = {}, collapsed = {Red = true}}).nodes
  eq(n.rows.props.visibleTo:find("Red"), nil); eq(n.rows.props.visibleTo:find("Blue") ~= nil, true)
  eq(n["scores.show"].props.visibleTo, "Red"); eq(n["scores.hide"].props.visibleTo:find("Red"), nil)
  n = Scores.document(game(2), {names = {}, collapsed = {}}).nodes
  eq(n["scores.show"].props.visible, false); eq(n.rows.props.visible, true)
end)

local function seats(n, ctx)
  local all = {names = {}, hasCards = {}, promised = {}, choosingSeat = {}, host = "Red"}
  for k, v in pairs(ctx) do all[k] = v end
  local d = Seats.document(game(n), all)
  return d and d.nodes
end

test("nothing is drawn when nobody needs the seat window", function()
  eq(seats(4, {}), nil)
end)

test("a spectator without a window has the strip, and the Game Master their own", function()
  local n = Seats.strip({watchers = true, choosingSeat = {}}).nodes
  eq(n.watching.props.visibleTo, "Grey"); eq(n.mastering.props.visible, false); eq(n.status.props.text, "You're watching")
  eq(Seats.strip({watchers = true, choosingSeat = {Grey = "welcome"}}), nil); eq(Seats.strip({choosingSeat = {}}), nil)
  n = Seats.strip({watchers = true, choosingSeat = {}, gm = "Sam", making = "Ana"}).nodes
  eq(n.mastering.props.visibleTo, "Black"); eq(n.status.props.text, "Making a seat for Ana...")
end)

test("the welcome window has three choices and says who is Game Master", function()
  local n = seats(4, {choosingSeat = {Grey = "welcome"}})
  eq(n.play ~= nil and n.watch ~= nil and n.gm ~= nil and n.chooseseat ~= nil, true); eq(n.window, nil)
  eq(n.welcome.props.visibleTo, "Grey")
  eq(seats(4, {choosingSeat = {Grey = "welcome"}, gm = "Sam"})["gm.2"].props.text, "Sam")
end)

test("a newcomer can sit at empty seats, a player can swap or move", function()
  local all = {names = {Red = "Sam", Orange = "Ana"}, hasCards = {Blue = true}, promised = {White = true}, choosingSeat = {Red = "list", Grey = "list"}}
  local n = seats(5, all)
  eq(n["sit.Red"], nil); eq(n["sit.White"], nil); eq(n["move.White"], nil)
  eq(n["sit.Blue"].props.visibleTo, "Grey"); eq(n["move.Blue"].props.visibleTo, "Red")
  eq(n["swap.Orange"].props.visibleTo, "Red"); eq(n["taken.Orange"].props.visibleTo, "Grey")
  eq(n["swap.Red"].props.visible, false); eq(n["you.Red"].props.visibleTo, "Red")
  eq(n["who.Red"].props.text, "Sam"); eq(n["who.Blue"].props.text, "empty, has cards"); eq(n["who.Green"].props.text, "empty")
  eq(n.window.props.visibleTo, "Red, Grey"); eq(n.locked.props.visible, false)
  eq(n.stay.props.visibleTo, "Red"); eq(n.back.props.visibleTo, "Grey")
end)

test("during a game nobody is offered a swap or a move, but newcomers can still sit", function()
  local n = seats(4, {names = {Red = "Sam", Blue = "Ana"}, choosingSeat = {Red = "list", Grey = "list"}, locked = true})
  eq({n["swap.Blue"], n["move.White"]}, {}); eq(n["sit.White"].props.visibleTo, "Grey"); eq(n.locked.props.visibleTo, "Red")
end)

test("each person asked to swap sees only their own question", function()
  local n = seats(4, {swaps = {Blue = "Ana", White = "Bo"}})
  eq(n["swapask.Blue"].props.visibleTo, "Blue"); eq(n["swapask.White"].props.visibleTo, "White")
  eq(n["swapwho.Blue"].props.text, "Ana wants to swap places with you.")
end)

test("a full table has no New seat button", function()
  eq(seats(7, {choosingSeat = {Grey = "list"}}).newseat ~= nil, true)
  local n = seats(8, {choosingSeat = {Grey = "list"}})
  eq(n.newseat, nil); eq(n.full ~= nil, true)
end)

test("the host is asked about one joiner at a time", function()
  local n = seats(4, {asking = "Sam"})
  eq(n.ask.props.visibleTo, "Red"); eq(n.question.props.text, "Sam wants to join.")
  eq(seats(4, {asking = "Sam", askingFor = "sit", askingSeat = "Blue"}).question.props.text, "Sam wants to sit at Blue.")
  eq(seats(4, {asking = "Sam", askingFor = "gm"}).question.props.text, "Sam wants to be Game Master.")
end)

test("the seat window's control names are ones TTS accepts", function()
  for id in pairs(seats(8, {choosingSeat = {Grey = "welcome", Red = "list"}, asking = "x", swaps = {Blue = "y"}})) do
    if not id:match("^[%w%._%-]+$") then error("bad name " .. id) end
  end
end)

test("the playmat picker is seen only by those choosing", function()
  local d = Picker.document({Red = {seat = "Red"}, Blue = {seat = "Blue", link = "http://a/b.png"}})
  eq(d.nodes.root.props.visibleTo, "Red, Blue")
  eq(d.nodes.preview.props.visibleTo, "Blue"); eq(d.nodes.use.props.visibleTo, "Blue")
  eq(d.nodes["mat.szarekh"] ~= nil, true)
end)

test("the gallery shows each player the page they are on, and marks the mat their seat uses", function()
  local d = Picker.document({Red = {seat = "Red"}, Blue = {seat = "Blue", page = 3}, Green = {seat = "Green", page = 99}}, 0,
    function(seat) return ({Red = "", Blue = "kozilek", Green = "http://a/b.png"})[seat] end)
  eq(Picker.pageCount(), 3)
  eq(d.nodes["gallery.1"].props.visibleTo, "Red"); eq(d.nodes["gallery.2"].props.visible, false)
  eq(d.nodes["gallery.3"].props.visibleTo, "Blue, Green")
  eq(d.nodes["picked.demonic-ruckus"].props.visibleTo, "Red"); eq(d.nodes["picked.kozilek"].props.visibleTo, "Blue")
  eq(d.nodes["picked.szarekh"].props.visible, false)
  eq(d.nodes["mat.szarekh"].props.help, "Szarekh, the Silent King, art by Anton Solovianchyk")
  eq(Picker.pageOf("kozilek", "Red"), 2); eq(Picker.pageOf("", "Pink"), 1); eq(Picker.pageOf("http://a/b.png", "Red"), 1)
end)

test("each player sees only the page of the tab they are on", function()
  local d = Picker.document({Red = {seat = "Red"}, Blue = {seat = "Blue", tab = "ring"}, Green = {seat = "Green", tab = "nonsense"}})
  eq(d.nodes["page.mat"].props.visibleTo, "Red, Green")
  eq(d.nodes["page.ring"].props.visibleTo, "Blue"); eq(d.nodes["page.seat"].props.visible, false)
  eq(d.nodes["tab.ring.on"].props.visibleTo, "Blue"); eq(d.nodes["tab.ring"].props.visibleTo, "Red, Green")
  eq(d.nodes["page.ring"].children[1] ~= nil and d.nodes.changeseat ~= nil and d.nodes["mat.szarekh"] ~= nil, true)
end)

test("the window is only as tall as the tallest tab in use", function()
  local mat = Picker.document({Red = {seat = "Red"}}).nodes.root.style.height
  local ring = Picker.document({Red = {seat = "Red", tab = "ring"}}).nodes.root.style.height
  local both = Picker.document({Red = {seat = "Red", tab = "ring"}, Blue = {seat = "Blue"}}).nodes.root.style.height
  eq(ring < mat / 2, true); eq(both, mat); eq(mat < 884, true)
end)

test("opening the picker for one more player only edits it", function()
  local edits = Kit.diff(Picker.document({Red = {seat = "Red"}}), Picker.document({Red = {seat = "Red"}, Blue = {seat = "Blue"}}))
  eq(edits ~= nil, true)
end)

test("each link tried gets a fresh empty box", function()
  local before, after = Picker.document({Red = {seat = "Red"}}, 0), Picker.document({Red = {seat = "Red"}}, 1)
  eq(before.nodes["link.0"].props.value, ""); eq(after.nodes["link.0"], nil); eq(after.nodes["link.1"].props.value, "")
end)

-- Positions count from inside the border, so the border must not eat into the far margins.
test("every window leaves as much room on the right as on the left, and some below", function()
  local s = game(3)
  local all = {names = {}, choosingSeat = {Red = "list", Grey = "welcome"}, hasCards = {}, promised = {}, asking = "Sam", swaps = {Blue = "Ana"}, host = "Red"}
  local seats = Seats.document(s, all)
  local settings = require("mtg.panels.settings")
  for name, c in pairs({
    board = {Picker.document({Red = {seat = "Red"}}), "root"}, window = {seats, "window"}, ask = {seats, "ask"}, welcome = {seats, "welcome"}, swap = {seats, "swapask.Blue"},
    settings = {settings.document(s, {names = {}, host = "Red"}), "root"},
    import = {require("mtg.panels.import").document({Red = {}}), "root"},
    find = {require("mtg.panels.import").document({Red = {tab = "card"}}), "root"},
    prebuilt = {require("mtg.panels.import").document({Red = {tab = "prebuilt"}}), "root"},
    removing = {settings.document(s, {names = {}, host = "Red", removing = true}), "root"},
  }) do
    local nodes, box = c[1].nodes, c[1].nodes[c[2]]
    local left, right, bottom = 1e9, 0, 0
    for _, id in ipairs(box.children) do
      local st = nodes[id].style
      left, right = math.min(left, st.left), math.max(right, st.left + st.width)
      bottom = math.max(bottom, st.top + st.height)
    end
    local border = 2 * box.style.borderWidth
    eq(name .. " right " .. (box.style.width - border - right), name .. " right " .. left)
    eq(name .. " bottom " .. tostring(box.style.height - border - bottom >= 12), name .. " bottom true")
  end
end)
