-- Runs the whole Global script against a small stand-in for TTS: people, time and tagged objects.
-- It shows the order things happen in. It can't show how TTS itself behaves.
local FAKED = {"Player", "Wait", "Time", "Turns", "Tables", "Hands", "JSON", "Global", "MTG", "getSeatedPlayers", "getObjects",
  "getObjectsWithTag", "spawnObject", "spawnObjectData", "storeRewindState", "allowRewindStore", "setTurn", "onPlayerTurn",
  "onPanelAction", "onObjectDrop", "onPlayerChangeColor", "onPlayerConnect", "onPlayerDisconnect", "onObjectSpawn",
  "onObjectSearchStart", "onObjectSearchEnd", "onSave", "onLoad", "addHotkey", "Backgrounds", "Color", "tryObjectEnterContainer"}

local function world()
  local w = {now = 0, people = {}, objects = {}, jobs = {}, storeDelay = 0, hotkeys = {}, sky = "Sky_Sunset"}

  function w.object(data)
    local o = {tags = data.Tags or {}, memo = data.Memo, guid = tostring(#w.objects + 1), type = data.type or "Block", resting = true, name = data.name,
      script = data.LuaScript or "", doc = data.doc, at = {x = data.x or 0, y = 1, z = data.z or 0}, turned = {x = 0, y = 0, z = 0}}
    o.VisualUI = {setDocument = function(d) o.doc = d ~= "" and d or nil end, edit = function() end,
      setProperty = function() end,  setStyle = function() end}
    function o.hasTag(t) for _, x in ipairs(o.tags) do if x == t then return true end end return false end
    function o.getTags() return o.tags end
    function o.setTags(t) o.tags = t end
    function o.addTag(t) if not o.hasTag(t) then o.tags[#o.tags + 1] = t end end
    function o.removeTag(t) for i, x in ipairs(o.tags) do if x == t then table.remove(o.tags, i) return end end end
    function o.isDestroyed() return o.gone == true end
    function o.destruct() o.gone = true end
    function o.getLuaScript() return o.script end
    function o.getPosition() return o.at end
    function o.setPosition(p) o.at = {x = p[1], y = p[2], z = p[3]} end
    function o.getRotation() return o.turned end
    function o.setRotation(r) o.turned = {x = r[1], y = r[2], z = r[3]} end
    function o.setScale() end
    function o.setSnapPoints(p) o.snaps = p end
    function o.getName() return o.name or "" end
    function o.setValue(v) o.value = v end
    function o.getValue() return o.value end
    function o.setHiddenFrom() end
    function o.isSmoothMoving() return false end
    function o.getData() if o.broken then error("no data") end return {} end
    w.objects[#w.objects + 1] = o
    return o
  end

  local function having(check)
    local out = {}
    for _, o in ipairs(w.objects) do if not o.gone and check(o) then out[#out + 1] = o end end
    return out
  end

  function w.person(name, colour, isHost)
    local p = {steam_name = name, steam_id = name, color = colour, host = isHost or false, held = {}, heard = {}}
    function p.changeColor(c) p.color = c; onPlayerChangeColor(c) end
    function p.print(m) p.heard[#p.heard + 1] = m end
    p.broadcast = p.print
    function p.getHoldingObjects() return p.held end
    function p.showConfirmDialog(_, action) w.confirm = action end
    function p.showColorDialog(_, action) w.pickColour = action end
    function p.lookAt(v) p.view = v end
    w.people[#w.people + 1] = p
    return p
  end

  local function at(delay, fn) w.jobs[#w.jobs + 1] = {due = w.now + delay, fn = fn} end

  -- Lets time pass in frames of a twentieth of a second.
  function w.pass(seconds)
    for _ = 1, math.floor(seconds * 20 + 0.5) do
      w.now = w.now + 0.05
      Time.time = w.now
      local jobs = w.jobs
      w.jobs = {}
      for _, j in ipairs(jobs) do
        if w.now + 1e-9 >= j.due then j.fn() else w.jobs[#w.jobs + 1] = j end
      end
    end
  end

  -- On a seat, people press their own buttons.
  function w.click(p, tag, id, value)
    local found = having(function(o) return o.hasTag(tag) and (tag ~= "mtg-seat" or o.memo == p.color) end)[1]
    onPanelAction({object = found, actor = p.color, steam = p.steam_id, host = p.host, id = id, value = value})
  end
  function w.panel(tag) return having(function(o) return o.hasTag(tag) end)[1] end

  Player = setmetatable({getPlayers = function() return w.people end}, {__index = function(_, colour)
    for _, p in ipairs(w.people) do
      if p.color == colour then return setmetatable({seated = true, getHandObjects = function() return {} end}, {__index = p}) end
    end
    return {seated = false, getHandObjects = function() return {} end}
  end})
  Time = {time = 0}
  Wait = {
    frames = function(fn, n) at((n or 1) * 0.05, fn) end,
    time = function(fn, seconds, count)
      local function run() fn(); if count == -1 then at(seconds, run) end end
      at(seconds, run)
    end,
    condition = function(fn, check, timeout, late)
      local began = w.now
      local function look()
        if check() then return fn() end
        if timeout and w.now - began >= timeout then if late then late() end return end
        at(0.05, look)
      end
      at(0.05, look)
    end,
  }
  Turns = {enable = false}
  Tables = {getTable = function() return "Table_None" end}
  Hands = {getHands = function() return having(function(o) return o.type == "Hand" end) end}
  JSON = {encode = function(v) return v end, decode = function(v) return v end}
  Global = {}
  Color = {fromHex = function(h) return h end}
  Backgrounds = {getBackground = function() return w.sky end, getCustomURL = function() return w.room end,
    setCustomURL = function(u) w.room = u end}
  function addHotkey(label, fn) w.hotkeys[label] = fn end
  function getSeatedPlayers()
    local out = {}
    for _, p in ipairs(w.people) do if p.color ~= "Grey" and p.color ~= "Black" then out[#out + 1] = p.color end end
    return out
  end
  function getObjects() return having(function() return true end) end
  function getObjectsWithTag(t) return having(function(o) return o.hasTag(t) end) end
  function spawnObject() return w.object({type = "Hand"}) end
  function spawnObjectData(a) return w.object(a.data) end
  function storeRewindState(done) at(w.storeDelay, done) end
  function allowRewindStore() end
  return w
end

local function unloadModules()
  for m in pairs(package.loaded) do if m:find("^mtg%.") then package.loaded[m] = nil end end
end
local function loadGlobal()
  unloadModules()
  dofile("Global/global.lua")
end

-- A fresh Global script for each test; everything is put back afterwards.
local function play(name, fn)
  test(name, function()
    local globals, modules = {}, {}
    for _, g in ipairs(FAKED) do globals[g] = _G[g] end
    for m, v in pairs(package.loaded) do if m:find("^mtg%.") then modules[m] = v end end
    local ok, err = pcall(function()
      local w = world()
      loadGlobal()
      fn(w)
    end)
    unloadModules()
    for m, v in pairs(modules) do package.loaded[m] = v end
    for _, g in ipairs(FAKED) do _G[g] = globals[g] end
    if not ok then error(err, 0) end
  end)
end

local function start(w, saved)
  onLoad(saved or "")
  w.pass(0.5)
end
local function seats() return #MTG.state().order end

play("someone who joins gets a seat", function(w)
  w.person("Host", "Red", true); w.person("Bo", "Blue")
  start(w)
  local cy = w.person("Cy", "Grey")
  w.click(cy, "mtg-join", "newseat"); w.pass(5)
  eq(cy.color, "White"); eq(seats(), 3)
end)

play("a second joiner can't take the seat being made for the first", function(w)
  w.person("Host", "Red", true); w.person("Bo", "Blue")
  start(w)
  local cy, di = w.person("Cy", "Grey"), w.person("Di", "Grey")
  w.click(cy, "mtg-join", "newseat")
  for _ = 1, 100 do -- until the new seat exists but the move hasn't ended
    if seats() == 3 then break end
    w.pass(0.05)
  end
  eq(cy.color, "Grey")
  w.click(di, "mtg-join", "newseat"); w.pass(8)
  eq({cy.color, di.color}, {"White", "Green"})
end)

play("two joiners in one moment get different seats even if TTS seats them a little later", function(w)
  w.person("Host", "Red", true)
  start(w)
  local cy, di = w.person("Cy", "Grey"), w.person("Di", "Grey")
  for _, p in ipairs({cy, di}) do
    local now = p.changeColor
    p.changeColor = function(c) Wait.time(function() now(c) end, 0.3) end
  end
  w.click(cy, "mtg-join", "newseat"); w.click(di, "mtg-join", "newseat"); w.pass(8)
  eq({cy.color, di.color}, {"White", "Green"})
end)

play("a joiner who found a seat meanwhile is no longer asked about", function(w)
  w.person("Host", "Red", true); w.person("Bo", "Blue")
  start(w)
  MTG.state().shape = "round"
  for _ = 1, 2 do MTG.State.addSeat(MTG.state()) end
  MTG.set(MTG.state())
  w.person("Ed", "White")
  MTG.state().seats.Green.turns = 1 -- someone's old seat, so Join doesn't hand it out
  local pose = MTG.Layout.compute(MTG.state()).seats.Green
  w.object({type = "Card", x = pose.x, z = pose.z})
  local cy = w.person("Cy", "Grey")
  w.click(cy, "mtg-join", "newseat"); w.pass(0.5)
  eq(MTG.context().asking, "Cy")
  cy.changeColor("Green"); w.pass(0.5)
  eq(MTG.context().asking, nil)
end)

play("no seat is added for someone who has left", function(w)
  w.person("Host", "Red", true); w.person("Bo", "Blue")
  start(w)
  local cy = w.person("Cy", "Grey")
  w.click(cy, "mtg-join", "newseat")
  table.remove(w.people); onPlayerDisconnect(cy)
  w.pass(5)
  eq(seats(), 2)
end)

play("settings and the picker never come back open from a save", function(w)
  w.person("Host", "Red", true)
  start(w)
  w.click(w.people[1], "mtg-console", "settings"); w.click(w.people[1], "mtg-seat", "board")
  eq(w.panel("mtg-settings").doc ~= nil and w.panel("mtg-picker").doc ~= nil, true)
  local saved = onSave()
  w.jobs = {}
  loadGlobal()
  start(w, saved)
  eq(w.panel("mtg-settings").doc == nil and w.panel("mtg-picker").doc == nil, true)
  w.click(w.people[1], "mtg-console", "settings")
  eq(w.panel("mtg-settings").doc ~= nil, true)
end)

play("a picker closes when its player leaves the seat", function(w)
  local host = w.person("Host", "Red", true)
  start(w)
  w.click(host, "mtg-seat", "board")
  eq(w.panel("mtg-picker").doc ~= nil, true)
  host.changeColor("Blue"); w.pass(0.5)
  eq(w.panel("mtg-picker").doc == nil, true)
end)

play("a card picked up while the rewind point is saved still holds up the move", function(w)
  local host = w.person("Host", "Red", true)
  start(w)
  w.storeDelay = 1
  w.click(host, "mtg-settings", "players.1"); w.pass(0.5)
  host.held = {"card"}; w.pass(3)
  eq(seats(), 2)
  host.held = {}; w.pass(3)
  eq(seats(), 3)
end)

play("a seat that can't be packed away doesn't block later changes", function(w)
  local host = w.person("Host", "Red", true)
  start(w)
  local pose = MTG.Layout.compute(MTG.state()).seats.Blue
  w.object({type = "Card", x = pose.x, z = pose.z}).broken = true
  w.click(host, "mtg-settings", "remove.Blue"); w.confirm(); w.pass(5)
  eq(seats(), 2)
  w.click(host, "mtg-settings", "players.1"); w.pass(5)
  eq(seats(), 3)
end)

play("two removals in a row never leave an empty table", function(w)
  local host = w.person("Host", "Red", true)
  start(w)
  w.click(host, "mtg-settings", "remove.Blue"); w.confirm()
  w.click(host, "mtg-settings", "remove.Red"); w.confirm()
  w.pass(8)
  eq(seats(), 1); eq(host.color, "Red")
end)

local function shown(w, id)
  local doc = w.panel("mtg-join").doc
  return doc ~= nil and doc.nodes[id] ~= nil
end

play("loading asks everyone for a seat and unseats nobody", function(w)
  local host, bo = w.person("Host", "Red", true), w.person("Bo", "Blue")
  start(w)
  eq({host.color, bo.color}, {"Red", "Blue"}); eq(shown(w, "window"), true)
  w.click(host, "mtg-join", "stay"); w.pass(0.2)
  eq(MTG.context().choosingSeat, {Blue = true})
  w.click(bo, "mtg-join", "stay"); w.pass(0.2)
  eq(shown(w, "window"), false)
end)

play("rewinding doesn't ask again, loading another day does", function(w)
  local host = w.person("Host", "Red", true)
  start(w)
  local saved = onSave()
  w.jobs = {}; loadGlobal(); start(w, saved)
  eq(shown(w, "window"), false); eq(host.color, "Red")
  saved.stamp.clock = saved.stamp.clock - 90000
  w.jobs = {}; loadGlobal(); start(w, saved)
  eq(shown(w, "window"), true)
end)

play("someone who connects later is asked, even if TTS has already seated them", function(w)
  local host = w.person("Host", "Red", true)
  start(w)
  w.click(host, "mtg-join", "stay")
  local bo = w.person("Bo", "Grey")
  onPlayerConnect(bo); w.pass(0.2)
  eq(MTG.context().choosingSeat, {Grey = true})
  bo.changeColor("Blue"); w.pass(0.3)
  eq(MTG.context().choosingSeat, {Blue = true})
end)

play("a seated player can move to an empty seat that has cards", function(w)
  local host = w.person("Host", "Red", true)
  start(w)
  local pose = MTG.Layout.compute(MTG.state()).seats.Blue
  w.object({type = "Card", x = pose.x, z = pose.z})
  eq(MTG.context().hasCards.Blue, true)
  w.click(host, "mtg-join", "sit.Blue"); w.pass(1)
  eq(host.color, "Blue"); eq(seats(), 2); eq(shown(w, "window"), false)
  eq(host.view.yaw, 180) -- and the camera goes there
end)

play("two people pressing Sit on one seat: the second is told", function(w)
  w.person("Host", "Red", true)
  start(w)
  local cy, di = w.person("Cy", "Grey"), w.person("Di", "Grey")
  for _, p in ipairs({cy, di}) do
    local now = p.changeColor
    p.changeColor = function(c) Wait.time(function() now(c) end, 0.3) end
  end
  w.click(cy, "mtg-join", "sit.Blue"); w.click(di, "mtg-join", "sit.Blue"); w.pass(2)
  eq({cy.color, di.color}, {"Blue", "Grey"}); eq(di.heard[1], "Someone just took that seat.")
end)

play("sitting at a seat that has just been removed only gives a message", function(w)
  w.person("Host", "Red", true)
  start(w)
  local cy = w.person("Cy", "Grey")
  w.click(cy, "mtg-join", "sit.Green"); w.pass(1)
  eq(cy.color, "Grey"); eq(#cy.heard, 1)
end)

play("the hotkey shows the presser their own seat, after TTS's own reset", function(w)
  local host, cy = w.person("Host", "Red", true), w.person("Cy", "Grey")
  start(w); w.pass(2)
  host.view = nil
  w.hotkeys["Center on my seat"]("Red"); w.hotkeys["Center on my seat"]("Grey")
  eq(host.view, nil)
  w.pass(0.3)
  eq(host.view, MTG.Layout.view(MTG.state(), "Red")); eq(cy.view, nil)
end)

play("the camera follows a seat that moves, and leaves the others alone", function(w)
  local host = w.person("Host", "Red", true)
  start(w); w.pass(2)
  host.view = nil
  w.click(host, "mtg-settings", "players.1"); w.pass(5)
  eq(seats(), 3); eq(host.view, nil)
  w.click(host, "mtg-settings", "shape.round"); w.pass(5)
  eq(host.view, MTG.Layout.view(MTG.state(), "Red"))
end)

play("the fireplace replaces the old background but not one the host picked", function(w)
  w.person("Host", "Red", true)
  start(w)
  eq(w.room:find("fireplace.jpg") ~= nil, true)
  w.room = "http://my/room.png"; w.jobs = {}; loadGlobal(); start(w); eq(w.room, "http://my/room.png")
  w.room, w.sky = nil, "Sky_Forest"; w.jobs = {}; loadGlobal(); start(w); eq(w.room, nil)
end)

local function onSpot(w, name, y)
  local pose, spot = MTG.Layout.compute(MTG.state()).seats.Red, MTG.SeatPanel.SPOTS[name]
  local x, z = MTG.Layout.toWorld(pose, spot.lx, spot.lz)
  local card = w.object({type = "Card", x = x, z = z, name = name})
  card.at.y = y
  return card
end

play("the commander ends up on the partner in either order, and they never merge", function(w)
  for _, last in ipairs({"cmdr1", "cmdr2"}) do
    w.people = {}; w.objects = {}; w.jobs = {}; loadGlobal()
    w.person("Host", "Red", true)
    start(w)
    w.click(w.people[1], "mtg-seat", "partner"); w.pass(0.1)
    local front, back = onSpot(w, "cmdr1", last == "cmdr1" and 1.06 or 1.01), onSpot(w, "cmdr2", last == "cmdr2" and 1.06 or 1.01)
    eq(tryObjectEnterContainer(front, back), false)
    onObjectDrop("Red", last == "cmdr1" and front or back); w.pass(0.5)
    eq(front.at.y > back.at.y, true)
    eq(MTG.state().seats.Red.cmdr[last == "cmdr1" and 1 or 2], last)
    w.click(w.people[1], "mtg-seat", "partner")
    eq(tryObjectEnterContainer(front, back), true)
  end
end)

play("commanders in an older save move to the new command spot", function(w)
  w.person("Host", "Red", true)
  start(w)
  local saved = onSave()
  saved.stamp = nil
  local pose = MTG.Layout.compute(MTG.state()).seats.Red
  local x, z = MTG.Layout.toWorld(pose, -12.65, 9.6)
  local card = w.object({type = "Card", x = x, z = z})
  w.jobs = {}; loadGlobal(); start(w, saved)
  local lx, lz = MTG.Layout.toLocal(pose, card.at.x, card.at.z)
  eq(MTG.SeatPanel.spotAt(lx, lz), "cmdr1"); near(lz, MTG.SeatPanel.SPOTS.cmdr1.lz)
end)

play("snap points follow the partner button", function(w)
  local host = w.person("Host", "Red", true)
  start(w)
  eq(#MTG.Board.seatObject("Red").snaps, 4)
  w.click(host, "mtg-seat", "partner")
  eq(#MTG.Board.seatObject("Red").snaps, 5)
end)

play("Board Settings stays open after a choice, and a late colour answer is harmless", function(w)
  local host = w.person("Host", "Red", true)
  start(w)
  w.click(host, "mtg-seat", "board"); w.click(host, "mtg-picker", "mat.Tide"); w.click(host, "mtg-picker", "ring.2")
  eq(MTG.state().seats.Red.mat, "Tide"); eq(MTG.state().seats.Red.ring, "#ff8a3d"); eq(w.panel("mtg-picker").doc ~= nil, true)
  w.click(host, "mtg-picker", "ringcustom"); w.pickColour({r = 0, g = 1, b = 0})
  eq(MTG.state().seats.Red.ring, "#00ff00")
  w.click(host, "mtg-picker", "ringreset"); eq(MTG.state().seats.Red.ring, "")
  w.click(host, "mtg-picker", "close")
  w.object({memo = "Blue"})
  host.color = "Red"
  onPanelAction({object = MTG.Board.seatObject("Blue"), actor = "Red", steam = "Host", host = true, id = "board"})
  w.click(host, "mtg-picker", "ringcustom")
  w.click(host, "mtg-settings", "remove.Blue"); w.confirm(); w.pass(5)
  eq(seats(), 1)
  w.pickColour({r = 1, g = 1, b = 1}); w.click(host, "mtg-picker", "ring.1")
  eq(MTG.state().seats.Blue, nil)
end)
