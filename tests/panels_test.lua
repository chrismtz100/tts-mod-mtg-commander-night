local Kit = require("mtg.panels.kit")
local SeatPanel = require("mtg.panels.seat")
local Mats = require("mtg.mats")
local State = require("mtg.state")
local Clocks = require("mtg.clocks")
local Layout = require("mtg.layout")

local function game(n)
  local s = State.new()
  for i = 1, n do State.addSeat(s) end
  return s
end
local function panel(s, colour, ctx)
  ctx = ctx or {}; ctx.names = ctx.names or {}
  return SeatPanel.document(s, colour, ctx)
end

test("no change means no edits", function()
  local s = game(4)
  eq(Kit.diff(panel(s, "Red"), panel(s, "Red")), {})
end)

test("a life change edits only the life number", function()
  local s = game(4)
  local before = panel(s, "Red")
  State.setLife(s, "Red", 33)
  eq(Kit.diff(before, panel(s, "Red")), {{op = "property", id = "life", name = "label", value = "33"}})
end)

test("a control put in another container is moved there, and the others of that container after it, in order", function()
  local function doc(inA, inB)
    local d = Kit.new("t", 100, 100)
    for _, parent in ipairs({"a", "b"}) do Kit.box(d, parent, 0, 0, 10, 10, "#000000") end
    for _, list in ipairs({{"a", inA}, {"b", inB}}) do
      d.parent = list[1]
      for _, id in ipairs(list[2]) do Kit.box(d, id, 0, 0, 1, 1, "#ffffff") end
    end
    return d
  end
  eq(Kit.diff(doc({"x", "y"}, {"z"}), doc({"y"}, {"z", "x"})),
    {{op = "move", id = "y", parent = "a"}, {op = "move", id = "z", parent = "b"}, {op = "move", id = "x", parent = "b"}})
  eq(Kit.diff(doc({"x", "y"}, {}), doc({"y", "x"}, {})), {{op = "move", id = "y", parent = "a"}, {op = "move", id = "x", parent = "a"}})
end)

test("a different set of controls needs a whole new document", function()
  local s = game(2)
  local before = panel(s, "Red")
  State.addSeat(s)
  eq(Kit.diff(before, panel(s, "Red")), nil)
end)

test("one damage chip per other seat, in turn order", function()
  for n = 2, 8 do
    local s = game(n)
    local nodes = panel(s, "Red").nodes
    local count = 0
    for c in pairs(s.seats) do if nodes["dmg." .. c .. ".1"] then count = count + 1 end end
    eq(count, n - 1); eq(nodes["dmg.Red.1"], nil)
  end
end)

test("a second damage number only when that player has a partner", function()
  local s = game(3)
  eq(panel(s, "Red").nodes["dmg.Blue.2"], nil)
  State.setPartner(s, "Blue", true)
  eq(panel(s, "Red").nodes["dmg.Blue.2"].props.label, "0")
end)

test("damage is red at 21 from one commander only", function()
  local s = game(2)
  State.setPartner(s, "Blue", true)
  State.addDamage(s, "Red", "Blue", 1, 14); State.addDamage(s, "Red", "Blue", 2, 14)
  local n = panel(s, "Red").nodes
  eq(n["dmg.Blue.1"].style.color, SeatPanel.PLAIN); eq(n["dmg.Blue.2"].style.color, SeatPanel.PLAIN)
  State.addDamage(s, "Red", "Blue", 1, 7)
  n = panel(s, "Red").nodes
  eq(n["dmg.Blue.1"].style.color, SeatPanel.LETHAL); eq(n["dmg.Blue.2"].style.color, SeatPanel.PLAIN)
end)

test("the second command spot needs a partner", function()
  local s = game(2)
  eq(panel(s, "Red").nodes["spot.cmdr2"], nil)
  State.setPartner(s, "Red", true)
  if not panel(s, "Red").nodes["spot.cmdr2"] then error("no second spot") end
end)

test("everything on a board fits, off the mat, and no control overlaps another", function()
  for _, at in ipairs({{true, "dmg"}, {false, "dmg"}, {false, "count"}}) do
    local s, partner = game(8), at[1]
    s.seats.Red.low = at[2]
    for _, c in ipairs(s.order) do State.setPartner(s, c, partner) end
    for k = 1, State.MOST_COUNTERS do
      local nodes, controls = panel(s, "Red", {rolled = {Red = "6 + 6 + 6 + 6 + 6 + 6 = 36"}}).nodes, {}
      for id, node in pairs(nodes) do
        local b = node.style
        if id ~= "root" then
          if b.left < 0 or b.top < 0 or b.left + b.width > 50 * Layout.W or b.top + b.height > 50 * Layout.D + 0.01 then error(id .. " is outside the board") end
          if b.left + b.width > 50 * Layout.SIDE and b.left < 50 * (Layout.SIDE + Layout.MAT_W) and b.top < 50 * Layout.MAT_D then error(id .. " is on the mat") end
          if (node.component == "tts.button" or node.component == "tts.input" or id == "tokenspot" or id:find("^spot%.") and id ~= "spot.cmdr2"
            or id == "rolled" or id == "rolleddice") and node.props.visible ~= false then controls[#controls + 1] = {id = id, b = b} end
        end
      end
      for i, p in ipairs(controls) do for j, q in ipairs(controls) do
        if i < j and p.b.left < q.b.left + q.b.width and q.b.left < p.b.left + p.b.width and p.b.top < q.b.top + q.b.height and q.b.top < p.b.top + p.b.height then
          error(p.id .. " overlaps " .. q.id)
        end
      end end
      State.addCounter(s, "Red", "A long counter name " .. k)
    end
  end
end)

test("a board's panel has nothing behind its controls, so the measuring line stays visible", function()
  local n = panel(game(2), "Red").nodes
  eq({n.root.style.background, n.mat, n.strip}, {})
  for id, node in pairs(n) do
    if node.style.width > 700 and id ~= "root" then error(id .. " covers a lot of the board") end
  end
end)

test("timer shows this turn, then the last one", function()
  local s = game(2)
  Clocks.startTurn(s, "Red", false); Clocks.setRunning(s, true); Clocks.advance(s, 65)
  eq(panel(s, "Red").nodes.timer.props.text, "1:05")
  Clocks.startTurn(s, "Blue", true)
  eq(panel(s, "Red").nodes.timer.props.text, "1:05"); eq(panel(s, "Blue").nodes.timer.props.text, "0:00")
  eq(panel(s, "Red").nodes.average.props.text, "Turn 1 · avg 1:05"); eq(panel(s, "Blue").nodes.average.props.text, "Turn 1 · avg –")
end)

test("hurry up shows on the late seat with its time still there", function()
  local s = game(2)
  Clocks.setAlarm(s, true, 1); Clocks.startTurn(s, "Red", false); Clocks.setRunning(s, true); Clocks.advance(s, 61)
  local red, blue = panel(s, "Red").nodes, panel(s, "Blue").nodes
  eq(red.hurry.props.visible, true); eq(red.average.props.visible, false); eq(red.timer.props.text, "1:01")
  eq(blue.hurry.props.visible, false); eq(blue.average.props.visible, true)
end)

test("names come from the people sitting there", function()
  local s = game(2)
  eq(panel(s, "Red", {names = {Red = "Sam"}}).nodes.name.props.text, "Sam"); eq(panel(s, "Blue").nodes.name.props.text, "Blue")
end)

test("spots match the drawn boxes", function()
  for name, spot in pairs(SeatPanel.SPOTS) do
    eq(SeatPanel.spotAt(spot.lx, spot.lz, true), name)
  end
  eq(SeatPanel.spotAt(0, 4), nil)
end)

test("mats resolve names, links and defaults", function()
  eq(#Mats.GALLERY, 25)
  eq(Mats.url("kozilek", "Red"), Mats.GALLERY[12].url); eq(Mats.url("http://x/a.png", "Red"), "http://x/a.png")
  eq(Mats.url("", "Red"), Mats.GALLERY[1].url); eq(Mats.url("", "Pink"), Mats.GALLERY[8].url)
  eq(Mats.entry("http://x/a.png", "Red"), nil); eq(Mats.entry("kozilek", "Blue").name, "Kozilek, Butcher of Truth")
end)

test("a plain mat from an older save becomes its seat's default", function()
  eq(Mats.url("Tide", "Blue"), Mats.GALLERY[2].url); eq(Mats.url("Ember", "Pink"), Mats.GALLERY[8].url)
end)

test("every gallery mat has its picture and thumbnail in the repository", function()
  local keys = {}
  for _, m in ipairs(Mats.GALLERY) do
    eq(keys[m.key], nil); keys[m.key] = true
    eq(m.key:find("^[a-z%-]+$") ~= nil, true) -- a button id: no dots
    for _, path in ipairs({"assets/playmats/art/" .. m.key .. ".jpg", "assets/playmats/art/thumbs/" .. m.key .. ".jpg"}) do
      local f = io.open(path, "rb"); eq(f ~= nil, true); if f then f:close() end
    end
  end
end)

test("only web links are accepted", function()
  eq(Mats.isLink("https://a.com/b.png"), true); eq(Mats.isLink("http://a.com/b.png"), true)
  for _, bad in ipairs({"hello", "", "file:///a.png", "ftp://a/b", "https://", "https://a b"}) do eq(Mats.isLink(bad), false) end
  eq(Mats.isLink(nil), false)
end)

test("control names use only characters TTS accepts", function()
  local s = game(8)
  for _, c in ipairs(s.order) do State.setPartner(s, c, true) end
  for id in pairs(panel(s, "Red").nodes) do
    if not id:match("^[%w%._%-]+$") then error("bad name " .. id) end
  end
end)

test("a pasted link loses the spaces around it", function()
  eq(Mats.trim("  https://a.com/b.png \n"), "https://a.com/b.png"); eq(Mats.trim(nil), ""); eq(Mats.trim("   "), "")
end)

test("the partner's card lies 0.9 inch behind the commander's", function()
  local front, back = SeatPanel.SPOTS.cmdr1, SeatPanel.SPOTS.cmdr2
  eq(front.lx, back.lx); near(back.lz - front.lz, 0.9)
  eq(SeatPanel.spotAt(front.lx, front.lz + 0.5, true), "cmdr2"); eq(SeatPanel.spotAt(front.lx, front.lz + 0.4, true), "cmdr1")
end)

test("without a partner there is no partner spot, snap point or tax", function()
  local back = SeatPanel.SPOTS.cmdr2
  eq(SeatPanel.spotAt(back.lx, back.lz), "cmdr1"); eq(SeatPanel.spotAt(back.lx, back.lz + 2), nil)
  eq(#SeatPanel.snapPoints(false), 5); eq(#SeatPanel.snapPoints(true), 6)
  eq(panel(game(2), "Red").nodes["tax.2"], nil)
end)

test("each commander's tax is on the left of its own place, and the places are in the middle of the column", function()
  local s = game(2)
  s.seats.Red.tax = {4, 2}
  for _, partner in ipairs({false, true}) do
    State.setPartner(s, "Red", partner)
    local n = panel(s, "Red").nodes
    local front, deck = n["spot.cmdr1"].style, n["spot.deck"].style
    eq({front.left, front.top}, {53, 105}); eq({front.width, front.height}, {deck.width, deck.height})
    local label, foot = n["label.cmdr1"].style, front.top + front.height -- the name is at the foot of the place, inside it
    eq(label.top + label.height < foot and label.top > foot - 50, true)
    eq(2 * front.left + front.width, 50 * Layout.SIDE); near(SeatPanel.SPOTS.cmdr1.lx, Layout.TOKENS.x)
    for i = 1, partner and 2 or 1 do
      local zone, spot = n["zone.cmdr" .. i].style, n["spot.cmdr" .. i].style
      for _, id in ipairs({"tax." .. i, "tax." .. i .. ".word"}) do
        local b = n[id].style
        eq(b.left >= zone.left and b.left + b.width <= spot.left and b.top >= zone.top and b.top + b.height <= zone.top + zone.height, true)
      end
      eq(n["tax." .. i].props.label, tostring(s.seats.Red.tax[i]))
    end
  end
end)

test("+ Partner is the dashed outline of the partner's spot, and pressing it makes the spot real", function()
  local s = game(2)
  local n = panel(s, "Red").nodes
  local add, front = n.partner.style, n["spot.cmdr1"].style
  eq(n.partner.props.label, "+ Partner")
  local dashes = 0
  for id, node in pairs(n) do
    if id:find("^dash%.") then
      local b = node.style
      dashes = dashes + 1
      eq(b.left >= add.left and b.left + b.width <= add.left + add.width and b.top >= add.top and b.top + b.height <= add.top + add.height, true)
    end
  end
  eq(dashes > 0, true)
  State.setPartner(s, "Red", true)
  n = panel(s, "Red").nodes
  local back = n["spot.cmdr2"].style
  eq({add.left, add.top, add.width, add.top + add.height}, {back.left, back.top, back.width, front.top}) -- all that shows above the commander
  for id in pairs(n) do eq(id:find("^dash%."), nil) end
  local remove, zone = n.partner.style, n["zone.cmdr2"].style
  eq(n.partner.props.label, "×"); eq(remove.left >= back.left + back.width, true) -- a card in the spot can't cover it
  eq({remove.left + remove.width + 3, remove.top + remove.height <= front.top}, {zone.left + zone.width, true}) -- 3: the border
end)

test("the bottom row has a gear", function()
  local n = panel(game(2), "Red").nodes
  eq(n.playmat, nil)
  eq(n.board.props.icon, "cog"); eq(n.board.props.iconOnly, true)
  eq(n.endturn.style.left + n.endturn.style.width <= 50 * (Layout.SIDE + Layout.MAT_W), true)
end)

test("a chosen highlight doesn't change the seat's own colour", function()
  local s = game(2)
  State.setRing(s, "Red", "#12ab34")
  eq(SeatPanel.ringColour(s, "Red"), "#12ab34"); eq(panel(s, "Red").nodes.dot.style.background, SeatPanel.HEX.Red)
end)

test("the commander's name isn't on the board", function()
  local s = game(2)
  s.seats.Red.cmdr[1] = "Krenko, Mob Boss"
  for _, node in pairs(panel(s, "Red").nodes) do eq(tostring(node.props.text):find("Krenko"), nil) end
end)

test("commander damage has the player's name, or the seat's colour", function()
  local s = game(3)
  local n = panel(s, "Red", {names = {Blue = "Sam"}}).nodes
  eq({n["dmgname.Blue"].props.text, n["dmgname.White"].props.text}, {"Sam", "White"})
  eq(n["dmgname.Blue"].style.top + n["dmgname.Blue"].style.height <= n["dmg.Blue.1"].style.top + 10, true)
end)

test("a recent change in commander damage shows beside the number, and takes clicks too", function()
  local s = game(8)
  State.setPartner(s, "Blue", true)
  local before = panel(s, "Red")
  eq({before.nodes["dmg.Blue.1.recent"].props.label, before.nodes["dmg.Blue.2.recent"].props.label}, {"", ""})
  local after = panel(s, "Red", {recent = {Red = {["Blue.1"] = 12, ["Blue.2"] = -3, ["White.1"] = 0}}})
  local n = after.nodes
  eq({n["dmg.Blue.1.recent"].props.label, n["dmg.Blue.2.recent"].props.label, n["dmg.White.1.recent"].props.label}, {"+12", "−3", ""})
  eq(Kit.diff(before, after) ~= nil, true) -- edits, not a whole new document
  for _, id in ipairs({"dmg.Blue.1", "dmg.Blue.1.recent"}) do eq(n[id].events, {["pointer-down"] = {callback = "act"}}) end
  local number, recent = n["dmg.Blue.1"].style, n["dmg.Blue.1.recent"].style
  eq(number.left + number.width, recent.left)
  eq(panel(s, "Red").nodes["dmg.Pink.1"].style.fontSize >= 40, true)
  eq(number.width - number.paddingLeft >= 1.2 * n["dmg.White.1"].style.fontSize - 1, true) -- room for two digits, even with seven opponents
  eq(panel(s, "White", {recent = {Red = {["Blue.1"] = 12}}}).nodes["dmg.Blue.1.recent"].props.label, "") -- on that board only
end)

test("life is in the middle of the board, with what was lost on its left and what was gained on its right", function()
  local s = game(2)
  local function sums(by)
    local n = panel(s, "Red", {recent = {Red = {life = by}}}).nodes
    return {n["life.lost"].props.label, n["life.gained"].props.label}
  end
  eq({sums(-15), sums(15), sums(0), sums(nil)}, {{"−15", ""}, {"", "+15"}, {"", ""}, {"", ""}})
  local n = panel(s, "Red").nodes
  for _, id in ipairs({"life", "life.lost", "life.gained", "life.skull"}) do -- can be held
    for _, event in ipairs({"pointer-down", "pointer-up", "pointer-exit"}) do eq(n[id].events[event], {callback = "act"}) end
  end
  for _, id in ipairs({"life", "lifebox", "life.skull"}) do near(n[id].style.left + n[id].style.width / 2, 25 * Layout.W) end
  eq(n["life.lost"].style.left + n["life.lost"].style.width, n.life.style.left)
  eq(n.life.style.left + n.life.style.width, n["life.gained"].style.left)
  for id in pairs(n) do eq(id:find("^setlife"), nil) end
  State.setLife(s, "Red", -99999)
  eq(panel(s, "Red").nodes.life.style.fontSize < n.life.style.fontSize, true) -- long numbers are smaller
end)

test("life changes colour at a half, a quarter and an eighth of where it started", function()
  local s = game(2)
  for start, levels in pairs({[40] = {[41] = 0, [21] = 0, [20] = 1, [11] = 1, [10] = 2, [6] = 2, [5] = 3, [0] = 3, [-4] = 3},
    [20] = {[20] = 0, [11] = 0, [10] = 1, [6] = 1, [5] = 2, [3] = 2, [2] = 3}}) do
    s.startLife = start
    for life, level in pairs(levels) do
      State.setLife(s, "Red", life)
      local want = SeatPanel.HEALTH[level] or {text = SeatPanel.PLAIN, back = "#2f2620"}
      local n = panel(s, "Red").nodes
      eq({life, n.life.style.color, n.lifebox.style.background}, {life, want.text, want.back})
    end
  end
end)

test("a skull takes the place of life at 0 or less, and a blink changes only how clear it is", function()
  local s = game(2)
  local function shown(life) -- number, skull
    State.setLife(s, "Red", life)
    local n = panel(s, "Red").nodes
    return {n.life.props.visible, n["life.skull"].props.visible}
  end
  eq({shown(1), shown(0), shown(-3)}, {{true, false}, {false, true}, {false, true}})
  local n = panel(s, "Red").nodes
  eq(n["life.skull"].props.icon, "skull")
  eq({n["life.skull"].style.left, n["life.skull"].style.width}, {n.life.style.left, n.life.style.width})
  local edits = Kit.diff(panel(s, "Red"), panel(s, "Red", {blink = true}))
  eq({#edits, edits[1].id, edits[1].name}, {1, "life.skull", "opacity"})
  eq(shown(5), {true, false}) -- healed
end)

test("the last button ends your turn, or says your place in line", function()
  local s = game(2)
  eq(panel(s, "Red").nodes.endturn.props, {label = "Not started", enabled = false, help = ""})
  local said = {}
  for place = 0, 7 do said[place + 1] = SeatPanel.turnLabel(place) end
  eq(said, {"End turn", "You're next", "2nd in line", "3rd in line", "4th in line", "5th in line", "6th in line", "7th in line"})
  s.turn = "Red"
  eq(panel(s, "Red", {names = {}, places = {Red = 0}}).nodes.endturn.props.enabled, true)
end)

test("a picture replaces the first letter of the name", function()
  local s, at = game(2), {names = {Red = "Élan"}}
  local n = panel(s, "Red", at).nodes
  eq({n.letter.props.text, n.letter.props.visible, n.dot.props.visible}, {"É", true, true})
  at.pictures = {Red = "https://a/b.jpg"}
  n = panel(s, "Red", at).nodes
  eq({n.letter.props.visible, n.dot.props.visible}, {false, false})
  eq(SeatPanel.face("Red", "https://a/b.jpg").nodes.picture.props.image, "https://a/b.jpg")
end)

test("panels fit, with names TTS accepts", function()
  local s = game(2)
  for i = 1, 9 do State.addCounter(s, "Red", "Counter " .. i) end
  s.seats.Red.low = "count"
  for _, d in ipairs({panel(s, "Red", {rolled = {Red = "6 + 6 + 6 + 6 + 6 + 6 = 36"}}),
    require("mtg.panels.counters").document({Red = {}}), require("mtg.panels.counters").document({Red = {card = true}}), require("mtg.panels.chest").document(),
    require("mtg.panels.cannon").document({Red = {seat = "Red"}, Blue = {seat = "Red"}}, game(8), {}), require("mtg/panels/alarm").layerDocument({"Red"}), require("mtg/panels/alarm").countDocument(5, "Bo", true)}) do
    local root = d.nodes.root.style
    for id, node in pairs(d.nodes) do
      if not id:match("^[%w%._%-]+$") then error("bad name " .. id) end
      if id ~= "root" and (node.style.left < 0 or node.style.left + node.style.width > root.width or node.style.top + node.style.height > root.height) then
        error(id .. " is outside its panel")
      end
    end
  end
end)

test("poison is red from ten", function()
  local s = game(2)
  eq({panel(s, "Red").nodes["count.1"], panel(s, "Red").nodes["lownote.count"].props.text}, {nil, "Poison: 0"})
  s.seats.Red.low = "count"
  State.count(s, "Red", 1, 9); eq(panel(s, "Red").nodes["count.1"].style.color, SeatPanel.PLAIN)
  State.count(s, "Red", 1, 1); eq(panel(s, "Red").nodes["count.1"].style.color, SeatPanel.LETHAL)
end)

test("the row below life switches between commander damage and counters, and tells the danger in the hidden one", function()
  local s = game(3)
  State.addDamage(s, "Red", "Blue", 1, 5); State.addDamage(s, "Red", "White", 2, 19); State.count(s, "Red", 1, 8)
  local n = panel(s, "Red").nodes
  eq({n["dmg.Blue.1"] ~= nil, n.counters}, {true, nil})
  eq({n["lownote.dmg"].props.visible, n["lownote.count"].props.visible, n["lownote.count"].props.text}, {false, true, "Poison: 8"})
  eq(n["lowbox.count"].style.background, "#8c1f17")
  s.seats.Red.low = "count"
  n = panel(s, "Red").nodes
  eq({n["dmg.Blue.1"], n.counters.props.label, n["lownote.dmg"].props.text}, {nil, "+ Add", "Most: 19"})
  eq(n["lowbox.dmg"].style.background, "#8c1f17")
  State.addCounter(s, "Red", "City's Blessing")
  eq(panel(s, "Red").nodes["count.2"].props.label, "Yes")
end)

test("the cannon opens its window, what it rolled is just below it, and Add hides when the counters are full", function()
  local s = game(2)
  local n = panel(s, "Red", {rolled = {Red = "3 + 4 = 7"}}).nodes
  eq({n.cannon.component, n.die, n.fire, n.rolled.props.text}, {"tts.button", nil, nil, "7"})
  eq({n.rolledbox, n.rolledlabel}, {}) -- only the result: no box or heading
  eq(panel(s, "Red").nodes.rolled.props.text, "")
  eq(n.rolleddice.props.text, "3 + 4")
  for text, want in pairs({["14"] = {"14", ""}, ["2 heads, 1 tails"] = {"2 heads, 1 tails", ""}, ["..."] = {"...", ""}}) do
    local one = panel(s, "Red", {rolled = {Red = text}}).nodes
    eq({one.rolled.props.text, one.rolleddice.props.text}, want)
  end
  for _, id in ipairs({"rolled", "rolleddice"}) do -- below the cannon, in the right column and in line with it
    local b, gap = n[id].style, n[id].style.top - n.cannon.style.top - n.cannon.style.height
    eq(gap >= 0 and gap < 100 and b.left >= 50 * (Layout.SIDE + Layout.MAT_W) and b.left + b.width <= 50 * Layout.W, true)
    near(b.left + b.width / 2, n.cannon.style.left + n.cannon.style.width / 2)
  end
  near((n.cannon.style.left + n.cannon.style.width / 2 - 50 * Layout.HALF) / 50, Layout.CANNON.x)
  near((n.tokenspot.style.left + n.tokenspot.style.width / 2 - 50 * Layout.HALF) / 50, Layout.TOKENS.x)
  for _, at in ipairs({{"spot.deck", "label.deck"}, {"spot.grave", "label.grave"}, {"spot.exile", "label.exile"}, {"tokenspot", "tokenlabel"}}) do
    local frame, label = n[at[1]].style, n[at[2]].style -- the name is in the middle of its place
    near(label.left + label.width / 2, frame.left + frame.width / 2); near(label.top + label.height / 2, frame.top + frame.height / 2)
  end
  near((25 * Layout.D - n.tokenspot.style.top - n.tokenspot.style.height / 2) / 50, Layout.TOKENS.z)
  local w = require("mtg.panels.cannon").document({Red = {seat = "Red"}}).nodes
  eq({w.root.props.visibleTo, w["aimdie.d20"].component, w.aimfire.component, w.aimclear.component}, {"Red", "tts.button", "tts.button", "tts.button"})
  s.seats.Red.low = "count"
  eq(panel(s, "Red").nodes.counters ~= nil, true)
  for i = 1, 9 do State.addCounter(s, "Red", "Counter " .. i) end
  eq(panel(s, "Red").nodes.counters, nil)
end)

test("each seat without a mat is dealt a random one that no other seat has", function()
  local s = {order = {"Red", "Blue", "White", "Green"}, seats = {Red = {mat = "kozilek"}, Blue = {mat = ""},
    White = {mat = "Tide"}, Green = {mat = "https://a.com/b.png"}}}
  local asked = {}
  Mats.deal(s, function(n) asked[#asked + 1] = n; return 1 end)
  eq(asked, {24, 23}) -- Kozilek is taken, then Blue's pick; a link takes nothing from the gallery
  eq(s.seats.Red.mat, "kozilek"); eq(s.seats.Green.mat, "https://a.com/b.png")
  eq(s.seats.Blue.mat, "demonic-ruckus"); eq(s.seats.White.mat, "grand-arbiter")
  Mats.deal(s, function() error("nothing left to deal") end) -- dealt mats stay
end)

test("eight seats dealt at random never share a mat", function()
  for _ = 1, 50 do
    local s = {order = {}, seats = {}}
    for _, c in ipairs({"Red", "Blue", "White", "Green", "Orange", "Purple", "Yellow", "Pink"}) do
      s.order[#s.order + 1] = c; s.seats[c] = {mat = ""}
    end
    Mats.deal(s)
    local seen = {}
    for _, c in ipairs(s.order) do eq(seen[s.seats[c].mat], nil); eq(Mats.isChosen(s.seats[c].mat), true); seen[s.seats[c].mat] = true end
  end
end)

test("down the left column: time, commander, tokens, then mana", function()
  local s = game(2)
  local n, bottom = panel(s, "Red").nodes, 0
  for _, ids in ipairs({{"timer", "timer"}, {"partner", "partner"}, {"spot.cmdr1", "spot.cmdr1"}, {"tokenspot", "tokenspot"}}) do
    local first, last = n[ids[1]].style, n[ids[2]].style
    if first.top < bottom then error(ids[1] .. " is too high") end
    bottom = last.top + last.height
    eq(first.left + first.width <= 50 * Layout.SIDE and last.left + last.width <= 50 * Layout.SIDE, true)
  end
  local m = Layout.MANA
  local top, middle = 50 * (Layout.D / 2 - m.z) - m.h / 2, 50 * (m.x + Layout.HALF)
  near(top - bottom, Layout.PILE.step - Layout.PILE.h) -- as far below the tokens as the zones are apart
  eq({top >= bottom, top + m.h <= 50 * Layout.D, middle - m.w / 2 >= 0, middle + m.w / 2 <= 50 * Layout.SIDE}, {true, true, true, true})
end)

test("Import is a square with a picture that fills it, and the button on top", function()
  local d, size = SeatPanel.importer(), Layout.IMPORT.size
  for _, id in ipairs({"root", "picture"}) do eq({d.nodes[id].style.width, d.nodes[id].style.height}, {size, size}) end
  eq(d.nodes.root.children, {"import.plain", "picture", "import"})
  eq(panel(game(2), "Red").nodes.import, nil)
  local f = io.open("assets/card-importer.png", "rb"); eq(f ~= nil, true); if f then f:close() end
end)

local function right(node) return node.style.left + node.style.width end

test("the top row: gear, picture and name on the left, life in the middle, buttons on the right", function()
  local n = panel(game(2), "Red").nodes
  eq(n.average.props.text, "Turn – · avg –")
  eq(n.board.style.left > 50 * Layout.SIDE and right(n.board) < n.dot.style.left, true)
  eq(right(n.dot) < n.name.style.left and right(n.name) < n.lifebox.style.left, true)
  eq(right(n.lifebox) < n.draw.style.left, true)
  eq(right(n.draw) < n.untap.style.left, true); eq(right(n.untap) < n.endturn.style.left, true)
  eq(right(n.endturn), 1858)
  eq({n.dmglabel, n.countlabel}, {})
end)

test("six kinds of mana, each with its number above it, none on top of another", function()
  local s = game(8)
  State.addMana(s, "Red", "G", 12)
  local n, list = SeatPanel.mana(s.seats.Red).nodes, {}
  eq(n["mana.G.n"].props.label, "12"); eq(n["mana.W.n"].props.label, "0");
  for _, kind in ipairs(State.MANA) do
    local symbol, number = n["mana." .. kind], n["mana." .. kind .. ".n"]
    near(number.style.top + number.style.height, symbol.style.top); near(number.style.left + number.style.width / 2, symbol.style.left + symbol.style.width / 2)
    list[#list + 1] = symbol.style; list[#list + 1] = number.style
  end
  for i, p in ipairs(list) do
    eq(p.left >= 0 and p.top >= 0 and p.left + p.width <= Layout.MANA.w and p.top + p.height <= Layout.MANA.h, true)
    for j, q in ipairs(list) do
      if i < j and p.left < q.left + q.width and q.left < p.left + p.width and p.top < q.top + q.height - 0.01 and q.top < p.top + p.height - 0.01 then error(i .. " overlaps " .. j) end
    end
  end
  eq(right(panel(s, "Red").nodes["dmgname.Pink"]) <= 1858, true)
end)

test("mana is the pentagon on a card's back: white at the top, then clockwise, with colorless in the middle", function()
  local n = SeatPanel.mana(game(2).seats.Red).nodes
  local function middle(kind) local b = n["mana." .. kind].style; return b.left + b.width / 2, b.top + b.height / 2 end
  local cx, cy = middle("C")
  for i, kind in ipairs({"W", "U", "B", "R", "G"}) do
    local x, y = middle(kind)
    near(math.deg(math.atan(x - cx, cy - y)) % 360, 72 * (i - 1)); near(math.sqrt((x - cx) ^ 2 + (y - cy) ^ 2), Layout.MANA.radius)
  end
end)

test("one picture of all the symbols fills the mana panel, with the buttons on top, and its script has the same numbers", function()
  local d, m = SeatPanel.mana(game(2).seats.Red), Layout.MANA
  local b, order = d.nodes.picture.style, {}
  eq({b.left, b.top, b.width, b.height}, {0, 0, m.w, m.h})
  for i, id in ipairs(d.nodes.root.children) do order[id] = i end
  eq(order["plain.W"] < order.picture and order.picture < order["mana.W"], true)
  local f = io.open("assets/mana.png", "rb"); eq(f ~= nil, true); if f then f:close() end
  f = assert(io.open("assets/make_mana.py")); local script = f:read("*a"); f:close()
  eq(script:find(("W, H, PIP, RADIUS, MIDDLE = %d, %d, %d, %d, %d\n"):format(m.w, m.h, m.pip, m.radius, m.middle), 1, true) ~= nil, true)
end)

test("a mana click edits only its number", function()
  local s = game(2)
  State.addMana(s, "Red", "U", 1)
  local before = SeatPanel.mana(s.seats.Red)
  State.addMana(s, "Red", "U", 1)
  eq(Kit.diff(before, SeatPanel.mana(s.seats.Red)), {{op = "property", id = "mana.U.n", name = "label", value = "2"}})
end)

test("the cannon window's tabs show each person their own part", function()
  local s = game(3)
  local n = require("mtg.panels.cannon").document({Red = {seat = "Red"}, Blue = {seat = "Blue", tab = "free"}, White = {seat = "White", tab = "chaos"}}, s, {Blue = "Bo"}).nodes
  eq({n.aimfire.props.visibleTo, n["aimdie.d6"].props.visibleTo}, {"Red", "Red"})
  eq({n["aimshot.sheep"].props.visibleTo, n.aimlive.props.visibleTo, n.aimclearmine.props.visibleTo}, {"Blue", "Blue", "Blue"})
  eq({n["aimchaos.orb"].props.visibleTo, n["aimchaos.nuke"].props.visibleTo}, {"White", "White"})
  eq({n["aimtarget.Blue.White"].props.visibleTo, n["aimtarget.Blue.White"].props.label}, {"White", "Bo"})
  eq(n["aimtarget.White.White"], nil) -- not at themselves
  for _, tab in ipairs({"dice", "free", "chaos"}) do eq(n["aimtab." .. tab].props.visibleTo, nil) end -- the tabs are for all
end)

test("deck, grave and exile each share one frame with a cell on their right that says how many cards lie there", function()
  local s = game(2)
  local nodes = panel(s, "Red", {piles = {Red = {deck = 92, grave = 3, exile = 0}}}).nodes
  for name, n in pairs({deck = "92", grave = "3", exile = "0"}) do
    local spot, zone, count = nodes["spot." .. name].style, nodes["zone." .. name].style, nodes["count." .. name].style
    eq(nodes["count." .. name].props.text, n)
    eq(zone.left, spot.left); eq(zone.top, spot.top); eq(zone.height, spot.height)
    eq(count.left, spot.left + spot.width) -- right of the spot, inside the frame
    eq(zone.left + zone.width, 50 * Layout.W - 8) -- clear of the board's edge
  end
  eq(panel(s, "Red").nodes["count.deck"].props.text, "0")
end)

test("a new count edits only that number", function()
  local s = game(2)
  local before = panel(s, "Red", {piles = {Red = {deck = 92, grave = 3, exile = 0}}})
  local after = panel(s, "Red", {piles = {Red = {deck = 91, grave = 3, exile = 0}}})
  eq(Kit.diff(before, after), {{op = "property", id = "count.deck", name = "text", value = "91"}})
end)

test("pile counts add up the cards and decks on each spot, but not what is held over one", function()
  local Tools = require("mtg.tools")
  local s = game(2)
  local pose = Layout.compute(s).seats.Red
  local function at(spot, kind, n, held)
    local x, z = Layout.toWorld(pose, SeatPanel.SPOTS[spot].lx, SeatPanel.SPOTS[spot].lz)
    local inside = {}
    for i = 1, n or 1 do inside[i] = {} end
    return {type = kind, held_by_color = held, getPosition = function() return {x = x, y = 1, z = z} end,
      getObjects = function() return inside end}
  end
  local counts = Tools.pileCounts(s, {at("deck", "Deck", 60), at("grave", "Card"), at("grave", "Deck", 4),
    at("exile", "Card", 1, "Red"), at("cmdr1", "Card")})
  eq(counts.Red, {deck = 60, grave = 5, exile = 0})
  eq(counts.Blue, {deck = 0, grave = 0, exile = 0})
end)
