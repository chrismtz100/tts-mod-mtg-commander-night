-- Runs the whole Global script against a small stand-in for TTS: people, time and tagged objects.
-- It shows the order things happen in. It can't show how TTS itself behaves.
local FAKED = {"Player", "Wait", "Time", "Turns", "Tables", "Hands", "JSON", "Global", "MTG", "getSeatedPlayers", "getObjects",
  "getObjectsWithTag", "spawnObject", "spawnObjectData", "storeRewindState", "allowRewindStore", "setTurn", "onPlayerTurn",
  "onPanelAction", "onObjectDrop", "onPlayerChangeColor", "onPlayerConnect", "onPlayerDisconnect", "onObjectSpawn",
  "onObjectSearchStart", "onObjectSearchEnd", "onSave", "onLoad", "addHotkey", "Backgrounds", "Color", "tryObjectEnterContainer", "WebRequest", "Lighting",
  "onObjectPickUp", "onObjectLeaveContainer", "onCardReady", "onCardAction", "onObjectHover", "onObjectEnterZone", "onObjectRotate", "onObjectStateChange"}

local function copy(v)
  if type(v) ~= "table" then return v end
  local out = {}
  for k, x in pairs(v) do out[k] = copy(x) end
  return out
end

local ANCHORS = {center = true, ["top-left"] = true, ["top-right"] = true, ["bottom-left"] = true, ["bottom-right"] = true}

local function world()
  local w = {now = 0, people = {}, objects = {}, jobs = {}, storeDelay = 0, hotkeys = {}, sky = "Sky_Sunset", asked = {}, seen = {}, looked = {}, renewed = {}}

  function w.object(data)
    local o = {tags = data.Tags or {}, memo = data.Memo, guid = tostring(#w.objects + 1), type = data.type or (data.Name == "Card" or data.Name == "Deck") and data.Name or "Block", resting = true,
      name = data.name or data.Nickname, data = data,
      script = data.LuaScript or "", doc = data.doc, at = {x = data.x or 0, y = 1, z = data.z or 0}, turned = {x = 0, y = 0, z = 0}}
    if o.type ~= "Block" and data.Transform then
      local t = data.Transform
      o.at, o.turned = {x = t.posX, y = t.posY, z = t.posZ}, {x = t.rotX, y = t.rotY, z = t.rotZ}
    end
    o.VisualUI = {setDocument = function(d, place)
        if place and place.anchor and not ANCHORS[place.anchor] then error("TTS has no anchor " .. place.anchor) end
        o.doc = d ~= "" and d or nil end,
      edit = function(edits, options) -- as TTS does: change the document on screen in place, or for one colour
        if options and options.player_color then
          w.edits = (w.edits or 0) + 1
          for _, e in ipairs(edits) do if e.value == "https://refused/x.png" and e.name == "image" then error("Expected a valid image source") end end
          for _, e in ipairs(edits) do w.seen[options.player_color .. "." .. e.id .. "." .. e.name] = e.value end
          return
        end
        for _, e in ipairs(edits) do
          local node = o.doc and o.doc.nodes[e.id]
          if e.op == "remove" then w.renewed[#w.renewed + 1] = e.id end
          if e.op == "remove" or e.op == "add" then o.doc.nodes[e.id], node = e.value, nil end
          if e.op == "move" and node then -- out of its container, and last into the one named
            for _, other in pairs(o.doc.nodes) do
              for i, child in ipairs(other.children or {}) do if child == e.id then table.remove(other.children, i); break end end
            end
            local into = o.doc.nodes[e.parent]
            into.children = into.children or {}
            into.children[#into.children + 1], node = e.id, nil
          end
          if node then (e.op == "property" and node.props or node.style)[e.name] = e.value end
        end
      end,
      setProperty = function(id, name, value, options)
        w.sets = (w.sets or 0) + 1
        if value == "https://refused/x.png" and name == "image" then error("Expected a valid image source") end
        w.seen[options.player_color .. "." .. id .. "." .. name] = value
      end,
      setStyle = function() end,
      scrollTo = function(id, x, y, options) o.scrolls = o.scrolls or {}; o.scrolls[#o.scrolls + 1] = {id, y, options.player_color} end}
    function o.getBoundsNormalized() return {size = o.size or {x = 2.2, y = 0.1, z = 3.1}} end
    function o.getQuantity() return #(data.ContainedObjects or {}) end
    function o.getObjects()
      local out = {}
      for i, c in ipairs(data.ContainedObjects or {}) do out[i] = {nickname = c.Nickname, memo = c.Memo} end
      return out
    end
    function o.hasTag(t) for _, x in ipairs(o.tags) do if x == t then return true end end return false end
    function o.getTags() return o.tags end
    function o.setTags(t) o.tags = t end
    function o.addTag(t) if not o.hasTag(t) then o.tags[#o.tags + 1] = t end end
    function o.removeTag(t) for i, x in ipairs(o.tags) do if x == t then table.remove(o.tags, i) return end end end
    function o.isDestroyed() return o.gone == true end
    function o.destruct() o.gone = true end
    o.saved, o.is_face_down, o.zones = data.LuaScriptState, data.Transform ~= nil and data.Transform.rotZ == 180, {}
    function o.call(name, t)
      o.called = name
      if name == "keep" then o.saved = t.saved end
    end
    function o.getVar(name) return o[name] end
    function o.getZones() return o.zones end
    function o.getStateId() return data.States and 1 or -1 end
    function o.setState(n) -- as TTS does: the other side is a new object
      local d = data.States[tostring(n)]
      d.Transform = {posX = o.at.x, posY = o.at.y, posZ = o.at.z, rotX = 0, rotY = o.turned.y, rotZ = 0, scaleX = 1.4, scaleZ = 1.4}
      local side = w.object(d)
      side.getStateId = function() return n end
      o.gone = true
      w.jobs[#w.jobs + 1] = {due = w.now + 0.05, fn = function() onObjectStateChange(side, o.guid); onCardReady({card = side}) end}
      return side
    end
    function o.setCustomObject(c) o.face, o.back = c.face, c.back end
    function o.reload() w.jobs[#w.jobs + 1] = {due = w.now + 0.05, fn = function() onCardReady({card = o}) end}; return o end
    function o.getLuaScript() return o.script end
    function o.getPosition() return o.at end
    function o.setPosition(p) o.at = {x = p[1], y = p[2], z = p[3]} end
    function o.getRotation() return o.turned end
    function o.setRotation(r) o.turned = {x = r[1], y = r[2], z = r[3]} end
    o.scale = {x = data.Transform and data.Transform.scaleX or 1, y = 1, z = data.Transform and data.Transform.scaleZ or 1}
    function o.getScale() return o.scale end
    function o.setScale(v) o.scale = {x = v[1], y = v[2], z = v[3]} end
    function o.setColorTint(c) o.tint = c end
    function o.setName(n) o.name = n end
    function o.setDescription() end
    function o.getCustomObject()
      if o.type == "Card" then return {face = o.face, back = "a back"} end
      if data.CustomImage then return {image = data.CustomImage.ImageURL} end
      return data.CustomMesh and {diffuse = data.CustomMesh.DiffuseURL, collider = data.CustomMesh.ColliderURL} or {}
    end
    function o.setVelocity(v) o.speed = v end
    function o.setAngularVelocity() end
    o.drift, o.spin = {x = 0, y = 0, z = 0}, {x = 0, y = 0, z = 0}
    function o.getVelocity() return o.drift end
    function o.getAngularVelocity() return o.spin end
    function o.putObject(other)
      other.gone = true
      data.ContainedObjects[#data.ContainedObjects + 1] = {Nickname = other.name, Memo = other.memo}
    end
    function o.takeObject(want)
      local d = table.remove(data.ContainedObjects, want.index + 1)
      local out = w.object({type = "Card", name = d.Nickname, Memo = d.Memo, LuaScriptState = d.LuaScriptState, Transform = {posX = want.position[1], posY = want.position[2], posZ = want.position[3],
        rotX = 0, rotY = want.rotation[2], rotZ = 0, scaleX = 1, scaleZ = 1}})
      onObjectLeaveContainer(o, out)
      return out
    end
    function o.setSnapPoints(p) o.snaps = p end
    function o.getComponentsInChildren() return {} end
    function o.getName() return o.name or "" end
    function o.setValue(v) o.value = v end
    function o.getValue() return o.value end
    function o.setHiddenFrom() end
    o.menu = {}
    function o.addContextMenuItem(entry) o.menu[entry.label], o.entries = entry, (o.entries or 0) + 1 end
    function o.isSmoothMoving() return w.now < (o.landing or 0) end
    function o.setPositionSmooth(p) o.setPosition(p); o.landing = w.now + 0.5 end
    function o.setRotationSmooth(r) o.setRotation(r) end
    function o.getData() if o.broken then error("no data") end
      return {GUID = o.guid, Name = data.Name, Nickname = o.name, Memo = o.memo, LuaScriptState = copy(o.saved), States = copy(data.States), Transform = {}} end
    for _, name in ipairs({"getStateId", "getPosition", "getRotation", "getZones", "getScale"}) do -- as TTS does
      local real = o[name]
      o[name] = function() if o.gone then error(name .. " of a destroyed object") end return real() end
    end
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
    function p.showInputDialog(_, _, action) w.typed = action end
    function p.showColorDialog(_, action) w.pickColour = action end
    function p.lookAt(v) p.view = v end
    function p.getPointerPosition() return p.pointer end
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
  -- event: for buttons that can be held, "pointer-down", "pointer-up" or "pointer-exit". Without one it is a quick click.
  function w.click(p, tag, id, value, event)
    local found = having(function(o) return o.hasTag(tag) and (tag ~= "mtg-seat" and tag ~= "mtg-importer" and tag ~= "mtg-mana" or o.memo == p.color) end)[1]
    onPanelAction({object = found, actor = p.color, steam = p.steam_id, host = p.host, id = id, value = value, event = event})
  end
  function w.panel(tag) return having(function(o) return o.hasTag(tag) end)[1] end

  Player = setmetatable({getPlayers = function() return w.people end}, {__index = function(_, colour)
    for _, p in ipairs(w.people) do
      if p.color == colour then return setmetatable({seated = true, getHandObjects = function()
        local out = {}
        for _, o in ipairs(p.hand or {}) do if not o.gone then out[#out + 1] = o end end
        return out
      end}, {__index = p}) end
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
  JSON = {encode = copy, decode = copy}
  Global = {}
  w.forPiles = {} -- what the community board's piles ask: apart, so that tests see their own questions
  WebRequest = {custom = function(url, method, _, body, headers, reply)
    if url:find("include%3Aextras", 1, true) then w.forPiles[#w.forPiles + 1] = {url = url, reply = reply} return end
    w.asked[#w.asked + 1] = {url = url, method = method, body = body, headers = headers, reply = reply}
  end, get = function(url, reply) w.looked[#w.looked + 1] = {url = url, reply = reply} end}
  Lighting = {ambient_type = 1, setAmbientSkyColor = function() end, setAmbientEquatorColor = function() end,
    setAmbientGroundColor = function() end, setLightColor = function() end, apply = function() w.lit = true end}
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
  function spawnObjectData(a)
    local o = w.object(a.data)
    if a.data.LuaScriptState then at(0.05, function() if not o.gone then onCardReady({card = o}) end end) end -- as its own script does
    if a.callback_function then at(0.05, function() a.callback_function(o) end) end
    return o
  end
  function storeRewindState(done) at(w.storeDelay, done) end
  function allowRewindStore() end
  return w
end

local function unloadModules()
  for m in pairs(package.loaded) do if m:find("^mtg[%./]") then package.loaded[m] = nil end end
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
    for m, v in pairs(package.loaded) do if m:find("^mtg[%./]") then modules[m] = v end end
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
  local pose = MTG.Layout.compute(MTG.state()).seats.Blue
  w.object({type = "Card", x = pose.x, z = pose.z})
  local cy = w.person("Cy", "Grey")
  w.click(cy, "mtg-join", "newseat"); w.pass(0.5)
  eq(MTG.context().asking, "Cy")
  cy.changeColor("Green"); w.pass(0.5)
  eq(MTG.context().asking, nil); eq(cy.color, "Green")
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

play("loading asks everyone what they want to be and unseats nobody", function(w)
  local host, bo = w.person("Host", "Red", true), w.person("Bo", "Blue")
  start(w)
  eq({host.color, bo.color}, {"Red", "Blue"}); eq(shown(w, "welcome"), true)
  w.click(host, "mtg-join", "chooseseat"); w.pass(0.2)
  eq(MTG.context().choosingSeat, {Red = "list", Blue = "welcome"})
  w.click(host, "mtg-join", "stay"); w.pass(0.2)
  eq(MTG.context().choosingSeat, {Blue = "welcome"})
  w.click(bo, "mtg-join", "play"); w.pass(0.2)
  eq(shown(w, "welcome"), false); eq({host.color, bo.color}, {"Red", "Blue"})
end)

play("a table nobody has played on asks, even when it was saved minutes ago, as after a Workshop update", function(w)
  local host = w.person("Host", "Red", true)
  start(w)
  w.click(host, "mtg-join", "play"); w.pass(1)
  local saved = onSave()
  w.jobs = {}; loadGlobal(); start(w, saved)
  eq(shown(w, "welcome"), true); eq(host.color, "Red")
end)

play("a rewind in a game under way doesn't ask, even with no cards out", function(w)
  w.person("Host", "Red", true)
  start(w)
  MTG.state().turn = "Red"
  local saved = onSave()
  w.jobs = {}; loadGlobal(); start(w, saved)
  eq(shown(w, "welcome"), false)
end)

play("rewinding doesn't ask again, loading another day does", function(w)
  local host = w.person("Host", "Red", true)
  start(w)
  w.object({type = "Card", x = MTG.Layout.compute(MTG.state()).seats.Red.x, z = MTG.Layout.compute(MTG.state()).seats.Red.z})
  local saved = onSave()
  w.jobs = {}; loadGlobal(); start(w, saved)
  eq(shown(w, "welcome"), false); eq(host.color, "Red")
  saved.stamp.clock = saved.stamp.clock - 90000
  w.jobs = {}; loadGlobal(); start(w, saved)
  eq(shown(w, "welcome"), true)
end)

play("someone who connects later is asked, even if TTS has already seated them", function(w)
  local host = w.person("Host", "Red", true)
  start(w)
  w.click(host, "mtg-join", "play")
  local bo = w.person("Bo", "Grey")
  onPlayerConnect(bo); w.pass(0.2)
  eq(MTG.context().choosingSeat, {Grey = "welcome"})
  bo.changeColor("Blue"); w.pass(0.3)
  eq(MTG.context().choosingSeat, {Blue = "welcome"})
end)

local function cardAt(w, colour)
  local pose = MTG.Layout.compute(MTG.state()).seats[colour]
  return w.object({type = "Card", x = pose.x, z = pose.z})
end
local function on(colour, o)
  local p = o.getPosition()
  return MTG.Layout.seatAt(MTG.Layout.compute(MTG.state()).seats, p.x, p.z) == colour
end

play("Play seats a newcomer in one click, and the camera goes there", function(w)
  w.person("Host", "Red", true)
  start(w)
  local cy = w.person("Cy", "Grey")
  onPlayerConnect(cy); w.pass(0.2)
  w.click(cy, "mtg-join", "play"); w.pass(0.2)
  eq(cy.color, "Blue"); eq(cy.view.yaw, 180); eq(MTG.state().who.Blue, "Cy")
  local di = w.person("Di", "Grey")
  w.click(di, "mtg-strip", "play"); w.pass(0.2)
  eq(MTG.context().making, "Di"); w.pass(5)
  eq(di.color, "White"); eq(MTG.context().making, nil)
end)

play("Watch leaves the strip, which has the same choices", function(w)
  w.person("Host", "Red", true)
  start(w)
  local cy, di = w.person("Cy", "Grey"), w.person("Di", "Grey")
  onPlayerConnect(cy); onPlayerConnect(di); w.pass(0.2)
  w.click(cy, "mtg-join", "watch"); w.pass(0.1)
  eq(MTG.context().choosingSeat.Grey, nil); eq(w.panel("mtg-strip").doc.nodes.watching.props.visibleTo, "Grey")
  w.click(di, "mtg-strip", "play"); w.pass(0.5); eq(di.color, "Blue")
end)

play("a swap needs a yes, and each board goes along with its player", function(w)
  local host, bo = w.person("Host", "Red", true), w.person("Bo", "Blue")
  start(w); w.pass(1)
  local mine, theirs = cardAt(w, "Red"), cardAt(w, "Blue")
  local before = MTG.Layout.compute(MTG.state()).seats
  w.click(bo, "mtg-join", "swap.Red"); w.pass(0.2)
  eq(MTG.context().swaps, {Red = "Bo"})
  w.click(host, "mtg-join", "swapno.Red"); w.pass(3)
  eq(MTG.Layout.compute(MTG.state()).seats, before); eq(MTG.context().swaps, {})
  w.click(bo, "mtg-join", "swap.Red"); w.click(host, "mtg-join", "swapyes.Red"); w.pass(5)
  local after = MTG.Layout.compute(MTG.state()).seats
  eq({after.Red.x, after.Red.z, after.Blue.x, after.Blue.z}, {before.Blue.x, before.Blue.z, before.Red.x, before.Red.z})
  eq({host.color, bo.color, on("Red", mine), on("Blue", theirs)}, {"Red", "Blue", true, true})
  eq(host.view, MTG.Layout.view(MTG.state(), "Red"))
end)

play("two who ask each other have both said yes", function(w)
  local host, bo = w.person("Host", "Red", true), w.person("Bo", "Blue")
  start(w); w.pass(1)
  local x = MTG.Layout.compute(MTG.state()).seats.Red.z
  w.click(bo, "mtg-join", "swap.Red"); w.click(host, "mtg-join", "swap.Blue"); w.pass(5)
  eq(MTG.Layout.compute(MTG.state()).seats.Blue.z, x); eq(MTG.context().swaps, {})
end)

play("a question about swapping goes away after 30 seconds, or when someone leaves or the game starts", function(w)
  local host, bo = w.person("Host", "Red", true), w.person("Bo", "Blue")
  start(w); w.pass(1)
  w.click(bo, "mtg-join", "swap.Red"); w.pass(29); eq(MTG.context().swaps, {Red = "Bo"})
  w.pass(2); eq(MTG.context().swaps, {})
  w.click(bo, "mtg-join", "swap.Red"); host.changeColor("Grey"); w.pass(0.3); eq(MTG.context().swaps, {})
  host.changeColor("Red"); w.pass(0.3)
  w.click(bo, "mtg-join", "swap.Red"); setTurn("Red"); eq(MTG.context().swaps, {})
  local order = MTG.state().order[1]
  w.click(host, "mtg-join", "swapyes.Red"); w.pass(5); eq(MTG.state().order[1], order)
end)

play("moving to an empty place needs nobody's yes, but not during a game", function(w)
  local host = w.person("Host", "Red", true)
  start(w); w.pass(1)
  local z = MTG.Layout.compute(MTG.state()).seats.Blue.z
  w.click(host, "mtg-join", "move.Blue"); w.pass(5)
  eq({host.color, MTG.Layout.compute(MTG.state()).seats.Red.z}, {"Red", z})
  setTurn("Red")
  w.click(host, "mtg-join", "move.Blue"); w.pass(5)
  eq(MTG.Layout.compute(MTG.state()).seats.Red.z, z); eq(host.heard[#host.heard], "Seats are locked until the next game.")
end)

play("a swap that is still waiting when the game starts doesn't happen", function(w)
  local host, bo = w.person("Host", "Red", true), w.person("Bo", "Blue")
  start(w); w.pass(1)
  local before = MTG.Layout.compute(MTG.state()).seats
  bo.held = {"card"}
  w.click(bo, "mtg-join", "swap.Red"); w.click(host, "mtg-join", "swapyes.Red"); w.pass(1)
  w.click(host, "mtg-console", "start"); eq(MTG.state().turn, nil) -- Start waits for the boards
  eq(host.heard[#host.heard]:find("stopped moving") ~= nil, true)
  setTurn("Red"); bo.held = {}; w.pass(5)
  eq(MTG.Layout.compute(MTG.state()).seats, before)
end)

play("during a game TTS's own colour menu puts players back, and New game unlocks it", function(w)
  local host, bo = w.person("Host", "Red", true), w.person("Bo", "Blue")
  start(w); w.pass(1)
  w.click(host, "mtg-settings", "players.1"); w.pass(5)
  setTurn("Red")
  bo.changeColor("White"); w.pass(0.5); eq(bo.color, "Blue")
  host.changeColor("White"); w.pass(0.5); eq(host.color, "Red")
  bo.changeColor("Grey"); w.pass(0.5); eq(bo.color, "Grey")
  bo.changeColor("White"); w.pass(0.5); eq(bo.color, "Blue") -- their own is still free
  w.click(host, "mtg-settings", "newgame"); w.confirm(); w.pass(5)
  bo.changeColor("White"); w.pass(0.5); eq(bo.color, "White")
end)

play("someone who dropped out gets their own seat back, and a latecomer doesn't get it", function(w)
  w.person("Host", "Red", true)
  local bo = w.person("Bo", "Blue")
  start(w); w.pass(1); setTurn("Red")
  table.remove(w.people); onPlayerDisconnect(bo); w.pass(0.5)
  local cy = w.person("Cy", "Grey")
  w.click(cy, "mtg-strip", "play"); w.pass(5); eq(cy.color, "White")
  bo = w.person("Bo", "Grey")
  w.click(bo, "mtg-strip", "play"); w.pass(0.5); eq(bo.color, "Blue")
end)

play("a seat with someone else's cards needs the host's yes, also through TTS's menu", function(w)
  local host = w.person("Host", "Red", true)
  start(w); w.pass(1)
  cardAt(w, "Blue")
  local cy = w.person("Cy", "Grey")
  cy.changeColor("Blue"); w.pass(0.5); eq(cy.color, "Grey")
  w.click(cy, "mtg-join", "sit.Blue"); w.pass(0.5)
  eq({cy.color, MTG.context().askingFor, MTG.context().askingSeat}, {"Grey", "sit", "Blue"})
  w.click(host, "mtg-join", "letin"); w.pass(0.5); eq(cy.color, "Blue")
end)

play("the host approves a Game Master, who can't play until the next game", function(w)
  local host, bo = w.person("Host", "Red", true), w.person("Bo", "Blue")
  start(w); w.pass(1); setTurn("Red")
  w.click(bo, "mtg-join", "gm.seat"); eq(bo.color, "Blue"); w.confirm(); w.pass(0.2)
  eq({bo.color, MTG.context().askingFor}, {"Blue", "gm"})
  w.click(host, "mtg-join", "letin"); w.pass(0.3); eq(bo.color, "Black")
  w.click(bo, "mtg-strip", "watch"); w.pass(0.3); eq(bo.color, "Grey")
  w.click(bo, "mtg-strip", "play"); w.pass(5); eq(bo.color, "Grey")
  bo.changeColor("Blue"); w.pass(0.5); eq(bo.color, "Grey")
  w.click(host, "mtg-settings", "newgame"); w.confirm(); w.pass(5)
  w.click(bo, "mtg-strip", "play"); w.pass(0.5); eq(bo.color, "Blue")
end)

play("only one Game Master, and someone who was one before the game started counts too", function(w)
  local host, bo = w.person("Host", "Red", true), w.person("Bo", "Black")
  start(w); w.pass(1)
  w.click(host, "mtg-join", "gm"); w.pass(0.3); eq(host.color, "Red")
  setTurn("Red"); onSave()
  table.remove(w.people); onPlayerDisconnect(bo)
  bo = w.person("Bo", "Grey"); w.click(bo, "mtg-strip", "play"); w.pass(5); eq(bo.color, "Grey")
end)

-- Presses a button on a given board, as anyone.
local function pressOn(w, p, colour, id, value)
  for _, o in ipairs(w.objects) do
    if not o.gone and o.hasTag("mtg-seat") and o.memo == colour then
      return onPanelAction({object = o, actor = p.color, steam = p.steam_id, host = p.host, id = id, value = value})
    end
  end
end

play("the Game Master can change every board and the settings but use no cannon, a spectator nothing", function(w)
  local host, gm, cy = w.person("Host", "Red", true), w.person("Gm", "Black"), w.person("Cy", "Grey")
  start(w); w.pass(1)
  pressOn(w, gm, "Red", "life", "0"); eq(MTG.state().seats.Red.life, 41)
  pressOn(w, cy, "Red", "life", "0"); eq(MTG.state().seats.Red.life, 41)
  pressOn(w, gm, "Red", "fire"); pressOn(w, gm, "Red", "cannon"); eq(#getObjectsWithTag(MTG.Cannon.FIRED), 0)
  eq(gm.heard[#gm.heard], "The Game Master can't use the cannons."); eq(w.panel("mtg-cannonwin").doc, nil)
  w.click(gm, "mtg-console", "settings"); eq(MTG.context().settingsOpen, true)
  eq(w.panel("mtg-settings").doc.nodes.root.props.visibleTo, "Red, Black")
  w.click(cy, "mtg-console", "settings"); eq(MTG.context().settingsOpen, true)
  w.click(gm, "mtg-window", "othercounter"); eq(w.panel("mtg-counters").doc ~= nil, true)
end)

play("a host who watches can't touch boards, but keeps the console", function(w)
  local host = w.person("Host", "Grey", true); w.person("Bo", "Blue")
  start(w); w.pass(1)
  pressOn(w, host, "Blue", "life", "0"); eq(MTG.state().seats.Blue.life, 40)
  pressOn(w, host, "Blue", "fire"); eq(#getObjectsWithTag(MTG.Cannon.FIRED), 0)
  w.click(host, "mtg-console", "settings"); eq(MTG.context().settingsOpen, true)
end)

play("a game saved before seats had owners keeps everyone where they sit", function(w)
  local host, bo = w.person("Host", "Red", true), w.person("Bo", "Blue")
  start(w); w.pass(1); cardAt(w, "Blue"); setTurn("Red")
  local saved = onSave()
  saved.who, saved.saw = nil, nil; saved.stamp.clock = saved.stamp.clock - 90000
  w.jobs = {}; loadGlobal(); start(w, saved); w.pass(1)
  eq({host.color, bo.color}, {"Red", "Blue"}); eq(MTG.state().who, {Red = "Host", Blue = "Bo"})
end)

play("loading a game where TTS puts the host at someone else's seat moves them to their own", function(w)
  local host = w.person("Host", "Red", true)
  start(w); w.pass(1); setTurn("Red")
  local saved = onSave()
  saved.who = {Red = "Bo", Blue = "Host"}; saved.stamp.clock = saved.stamp.clock - 90000
  w.jobs = {}; loadGlobal(); start(w, saved); w.pass(1)
  eq(host.color, "Blue"); eq(MTG.state().who, {Red = "Bo", Blue = "Host"})
end)

play("in hotseat, where everyone has one Steam ID, nobody is put back", function(w)
  local a, b = w.person("Host", "Red", true), w.person("Host", "Blue")
  start(w); w.pass(1)
  w.click(a, "mtg-settings", "players.1"); w.pass(5); setTurn("Red")
  b.changeColor("White"); w.pass(0.5); eq({a.color, b.color}, {"Red", "White"})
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

play("the tavern replaces the backgrounds this table came with but not one the host picked", function(w)
  w.person("Host", "Red", true)
  start(w)
  local tavern = MTG.Board.BASE .. "backgrounds/tavern-8k.jpg"
  eq(w.room, tavern)
  for _, old in ipairs({"fireplace.jpg", "tavern.jpg"}) do
    w.room = MTG.Board.BASE .. old; w.jobs = {}; loadGlobal(); start(w); eq(w.room, tavern)
  end
  for _, key in ipairs({"tavern", "library", "forest", "castle", "hoard"}) do -- the smaller pictures they had at first
    w.room = MTG.Board.BASE .. "backgrounds/" .. key .. ".jpg"; w.jobs = {}; loadGlobal(); start(w)
    eq(w.room, MTG.Board.BASE .. "backgrounds/" .. key .. "-8k.jpg")
  end
  w.room = "http://my/room.png"; w.jobs = {}; loadGlobal(); start(w); eq(w.room, "http://my/room.png")
  w.room, w.sky = nil, "Sky_Forest"; w.jobs = {}; loadGlobal(); start(w); eq(w.room, nil)
end)

play("the host changes the background in the settings, and it stays after loading", function(w)
  local host, bo = w.person("Host", "Red", true), w.person("Bo", "Blue")
  start(w); w.pass(2)
  w.click(host, "mtg-console", "settings")
  local function on(key) return w.panel("mtg-settings").doc.nodes["background." .. key].style.background == "#4f6f3a" end
  eq({on("tavern"), on("library")}, {true, false})
  w.click(host, "mtg-settings", "background.library")
  eq(w.room, MTG.Board.BASE .. "backgrounds/library-8k.jpg"); eq({on("tavern"), on("library")}, {false, true})
  w.click(host, "mtg-settings", "background.castle.picture") -- the picture does the same as its name
  eq(w.room, MTG.Board.BASE .. "backgrounds/castle-8k.jpg"); eq(on("castle"), true)
  w.click(bo, "mtg-settings", "background.forest"); eq(w.room, MTG.Board.BASE .. "backgrounds/castle-8k.jpg")
  w.click(host, "mtg-settings", "background.nowhere"); eq(w.room, MTG.Board.BASE .. "backgrounds/castle-8k.jpg")
  w.jobs = {}; loadGlobal(); start(w); eq(w.room, MTG.Board.BASE .. "backgrounds/castle-8k.jpg")
end)

local function onSpot(w, name, y)
  local pose, spot = MTG.Layout.compute(MTG.state()).seats.Red, MTG.SeatPanel.SPOTS[name]
  local x, z = MTG.Layout.toWorld(pose, spot.lx, spot.lz)
  local card = w.object({type = "Card", x = x, z = z, name = name})
  card.at.y = y
  return card
end

play("the Tokens count refreshes on its own before turns start", function(w)
  w.person("Host", "Red", true)
  start(w)
  local function count() return MTG.Board.seatObject("Red").doc.nodes["count.tokens"].props.text end
  w.pass(1.1); eq(count(), "0")
  local card = onSpot(w, "tokens", 1)
  w.pass(1.1); eq(count(), "1")
  card.held_by_color = "Red"
  w.pass(1.1); eq(count(), "0")
end)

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
  saved.stamp, saved.board = nil, nil
  local pose = MTG.Layout.before(MTG.state(), 1).seats.Red
  local x, z = MTG.Layout.toWorld(pose, -12.65, 9.6)
  local card = w.object({type = "Card", x = x, z = z})
  w.jobs = {}; loadGlobal(); start(w, saved)
  pose = MTG.Layout.compute(MTG.state()).seats.Red
  local lx, lz = MTG.Layout.toLocal(pose, card.at.x, card.at.z)
  eq(MTG.SeatPanel.spotAt(lx, lz), "cmdr1"); near(lz, MTG.SeatPanel.SPOTS.cmdr1.lz)
end)

play("a click on a commander's tax adds 2, a right click takes 2 away", function(w)
  local host = w.person("Host", "Red", true)
  start(w)
  local tax = MTG.state().seats.Red.tax
  w.click(host, "mtg-seat", "partner")
  w.click(host, "mtg-seat", "tax.1", 0); w.click(host, "mtg-seat", "tax.1.word", 0); w.click(host, "mtg-seat", "tax.2", 0); eq(tax, {4, 2})
  w.click(host, "mtg-seat", "tax.1", 1); w.click(host, "mtg-seat", "tax.2", 2); eq(tax, {2, 2}) -- 2: the middle button
end)

play("a click on commander damage adds 1, a right click takes 1 away, and the sum shows for two seconds", function(w)
  local host = w.person("Host", "Red", true)
  start(w)
  local red = MTG.state().seats.Red
  local function recent() return MTG.Board.seatObject("Red").doc.nodes["dmg.Blue.1.recent"].props.label end
  local function click(button, id) w.click(host, "mtg-seat", id or "dmg.Blue.1", button) end
  click(1); eq({red.life, recent()}, {40, ""}) -- nothing to take away
  click(0); click(0); click(0, "dmg.Blue.1.recent"); eq({red.dmg.Blue[1], red.life, recent()}, {3, 37, "+3"})
  click(2); eq({red.dmg.Blue[1], recent()}, {3, "+3"}) -- the middle button
  w.pass(1.5); click(1); eq({red.dmg.Blue[1], red.life, recent()}, {2, 38, "+2"})
  w.pass(1.5); eq(recent(), "+2") -- each click starts the two seconds again
  w.pass(0.7); eq(recent(), "")
  click(1); eq({red.dmg.Blue[1], recent()}, {1, "−1"}) -- a new sum
end)

play("life is clicked up and down, and the sum shows for two seconds: losses on its left, gains on its right", function(w)
  local host = w.person("Host", "Red", true)
  start(w)
  local red = MTG.state().seats.Red
  local function recent() -- lost, gained
    local n = MTG.Board.seatObject("Red").doc.nodes
    return {n["life.lost"].props.label, n["life.gained"].props.label}
  end
  w.click(host, "mtg-seat", "life", 0); w.click(host, "mtg-seat", "life.gained", 0); eq({red.life, recent()}, {42, {"", "+2"}})
  w.click(host, "mtg-seat", "life", 2); eq({red.life, recent()}, {42, {"", "+2"}}) -- the middle button
  w.click(host, "mtg-seat", "life", 1); eq({red.life, recent()}, {41, {"", "+1"}})
  w.pass(2.2); eq(recent(), {"", ""})
  w.click(host, "mtg-seat", "life", 1); w.click(host, "mtg-seat", "life.lost", 1); eq({red.life, recent()}, {39, {"−2", ""}})
  w.pass(2.2)
  w.click(host, "mtg-seat", "dmg.Blue.1", 0); eq({red.life, recent()}, {38, {"", ""}}) -- that sum is beside the damage
end)

play("holding a button on life goes on changing it until it is let go", function(w)
  local host, guest = w.person("Host", "Red", true), w.person("Guest", "Blue")
  start(w)
  local red = MTG.state().seats.Red
  local function press(id, button) w.click(host, "mtg-seat", id, button, "pointer-down") end
  local function release(id, button) w.click(host, "mtg-seat", id, button, "pointer-up") end
  press("life", 0); eq(red.life, 41); w.pass(0.3); eq(red.life, 41) -- a click is still one
  release("life", 0); w.pass(1); eq(red.life, 41)
  press("life", 0); w.pass(2); local up = red.life; eq(up > 50 and up < 60, true)
  release("life", 0); w.pass(1); eq(red.life, up)
  press("life", 1); w.pass(1); local down = red.life; eq(down < up - 2, true) -- the right button
  w.click(host, "mtg-seat", "life", nil, "pointer-exit"); w.pass(1); eq(red.life, down) -- the pointer left the number
  press("life", 2); w.pass(1); eq(red.life, down) -- the middle button
  w.click(host, "mtg-seat", "life", nil, "pointer-exit")
  red.life = 3; press("life", 1); w.pass(3); eq(red.life, 0) -- the skull takes the number's place: TTS won't say it was let go
  press("life.skull", 0); w.pass(3); eq(red.life, 1)
  red.life = 40; press("life", 0); w.pass(0.6); MTG.State.setPartner(MTG.state(), "Red", true); MTG.refresh() -- the board is drawn anew
  local drawn = red.life; w.pass(2); eq(red.life, drawn)
  press("life", 0); w.pass(60); eq(red.life < drawn + 200, true) -- never let go
  local heard, blue = #guest.heard, MTG.state().seats.Blue.life
  onPanelAction({object = MTG.Board.seatObject("Red"), actor = "Blue", steam = "Guest", host = false, id = "life", event = "pointer-exit"})
  eq(#guest.heard, heard) -- passing over someone else's life says nothing
end)

play("the skull blinks until the player is healed, before the first turn", function(w)
  local host = w.person("Host", "Red", true)
  start(w)
  local function skull() return MTG.Board.seatObject("Red").doc.nodes["life.skull"] end
  local function changes() -- in three seconds
    local n, last = 0, skull().style.opacity
    for _ = 1, 60 do w.pass(0.05); if skull().style.opacity ~= last then n, last = n + 1, skull().style.opacity end end
    return n
  end
  MTG.state().seats.Red.life = 1
  w.click(host, "mtg-seat", "life", 1); eq({skull().props.visible, skull().style.opacity}, {true, 1})
  eq(changes() >= 4, true)
  w.click(host, "mtg-seat", "life.skull", 0); eq({MTG.state().seats.Red.life, skull().props.visible}, {1, false})
  eq(changes() <= 1, true)
end)

play("snap points follow the partner button", function(w)
  local host = w.person("Host", "Red", true)
  start(w)
  eq(#MTG.Board.seatObject("Red").snaps, 5)
  w.click(host, "mtg-seat", "partner")
  eq(#MTG.Board.seatObject("Red").snaps, 6)
end)

play("a picture frame puts a picture from the cloud on the playmat, and turns down one only on this computer", function(w)
  local host, bo = w.person("Host", "Red", true), w.person("Bo", "Blue")
  start(w)
  w.click(host, "mtg-seat", "board"); w.click(host, "mtg-picker", "upload")
  local frames = getObjectsWithTag("mtg-frame")
  eq(#frames, 1); eq(frames[1].memo, "Red"); eq(w.panel("mtg-picker").doc, nil)
  eq(frames[1].data.CustomImage.ImageURL, "") -- blank, so its Custom window opens for the host
  w.click(host, "mtg-seat", "board"); w.click(host, "mtg-picker", "upload")
  eq(#getObjectsWithTag("mtg-frame"), 1) -- the same frame, brought back
  local dealt = MTG.state().seats.Red.mat
  eq(MTG.Mats.isChosen(dealt) and not MTG.Mats.isLink(dealt), true) -- a gallery mat, dealt at random
  frames[1].data.CustomImage.ImageURL = "file:///Users/me/mat.png"
  onObjectSpawn(frames[1]); w.pass(0.1)
  eq(frames[1].gone, nil); eq(MTG.state().seats.Red.mat, dealt)
  frames[1].data.CustomImage.ImageURL = "https://steamusercontent-a.akamaihd.net/ugc/1/ABC/"
  onObjectSpawn(frames[1]); w.pass(0.1)
  eq(frames[1].gone, true); eq(MTG.state().seats.Red.mat, "https://steamusercontent-a.akamaihd.net/ugc/1/ABC/")

  -- Anyone else's frame starts with their playmat, which isn't taken as a new one.
  w.click(bo, "mtg-seat", "board"); w.click(bo, "mtg-picker", "upload")
  local theirs = MTG.Frame.of("Blue")
  local blue = MTG.state().seats.Blue.mat
  eq(theirs.data.CustomImage.ImageURL, MTG.Mats.url(blue, "Blue"))
  onObjectSpawn(theirs); w.pass(0.1)
  eq(theirs.gone, nil); eq(MTG.state().seats.Blue.mat, blue)
end)

play("a new table deals each seat a different gallery mat", function(w)
  w.person("Host", "Red", true)
  start(w)
  local red, blue = MTG.state().seats.Red.mat, MTG.state().seats.Blue.mat
  eq(MTG.Mats.isChosen(red) and MTG.Mats.isChosen(blue) and red ~= blue, true)
end)

play("the playmat gallery turns its pages and opens on the seat's mat", function(w)
  local host = w.person("Host", "Red", true)
  start(w)
  local function page(n) return w.panel("mtg-picker").doc.nodes["gallery." .. n].props.visibleTo end
  MTG.state().seats.Red.mat = "baldurs-gate" -- on the first page
  w.click(host, "mtg-seat", "board"); eq(page(1), "Red")
  w.click(host, "mtg-picker", "matpage.next.1"); eq(page(2), "Red")
  w.click(host, "mtg-picker", "matpage.prev.2"); w.click(host, "mtg-picker", "matpage.prev.1"); eq(page(3), "Red")
  w.click(host, "mtg-picker", "matpage.next.3"); eq(page(1), "Red")
  w.click(host, "mtg-picker", "matpage.next.1"); w.click(host, "mtg-picker", "mat.kozilek")
  eq(w.panel("mtg-picker").doc.nodes["picked.kozilek"].props.visibleTo, "Red")
  w.click(host, "mtg-picker", "close"); w.click(host, "mtg-seat", "board"); eq(page(2), "Red")
end)

play("an older cannon is replaced once and keeps the same seat", function(w)
  w.person("Host", "Red", true)
  start(w)
  local old = MTG.Board.sideObject("cannon", "Red")
  old.data.CustomMesh.DiffuseURL = MTG.Board.BASE .. "mesh/palette.png"
  MTG.Board.sync(MTG.state(), true)
  eq(old.gone, true)
  local new = MTG.Board.sideObject("cannon", "Red")
  eq(new.data.CustomMesh.MeshURL, MTG.Board.BASE .. "mesh/arcane/cannon.obj")
  eq(new.data.CustomMesh.DiffuseURL, MTG.Board.BASE .. "mesh/arcane/enamel.png")
  MTG.Board.sync(MTG.state(), true)
  eq(new.gone, nil)
end)

play("a mat from an older save, whose model mirrored its picture, is made again", function(w)
  w.person("Host", "Red", true)
  start(w)
  local mesh = w.panel("mtg-mat").data.CustomMesh
  local good = mesh.ColliderURL
  eq(good, MTG.Board.BASE .. "mesh/mat.obj")
  local old = w.panel("mtg-mat")
  MTG.Board.syncMat(old.memo, mesh.DiffuseURL); eq(old.gone, nil) -- a good one is kept
  mesh.ColliderURL = MTG.Board.BASE .. "mesh/slab.obj"
  MTG.Board.syncMat(old.memo, mesh.DiffuseURL)
  eq(old.gone, true); eq(w.panel("mtg-mat").data.CustomMesh.ColliderURL, good)
end)

play("Board Settings stays open after choosing a mat and closes on removal", function(w)
  local host = w.person("Host", "Red", true)
  start(w)
  w.click(host, "mtg-seat", "board"); w.click(host, "mtg-picker", "mat.kozilek")
  eq(MTG.state().seats.Red.mat, "kozilek")
  w.click(host, "mtg-picker", "tab.mat.on"); eq(w.panel("mtg-picker").doc.nodes["page.mat"].props.visibleTo, "Red")
  w.click(host, "mtg-picker", "close")
  w.object({memo = "Blue"})
  host.color = "Red"
  onPanelAction({object = MTG.Board.seatObject("Blue"), actor = "Red", steam = "Host", host = true, id = "board"})
  w.click(host, "mtg-settings", "remove.Blue"); w.confirm(); w.pass(5)
  eq(seats(), 1)
  eq(MTG.state().seats.Blue, nil)
end)

-- Importing. Each test has the host at Red and Bo at Blue.

local function uid(n) return string.format("ab%06d-1111-2222-3333-444444444444", n) end
local function deckOf(commanders, others)
  local cards = {}
  local function add(name, category)
    cards[#cards + 1] = {quantity = 1, categories = {category},
      card = {uid = uid(#cards + 1), oracleCard = {name = name, layout = "normal"}}}
  end
  for i = 1, commanders do add("Boss " .. i, "Commander") end
  for i = 1, others do add("Card " .. i, "Ramp") end
  return {response_code = 200, text = {name = "My deck", cards = cards,
    categories = {{name = "Commander", isPremier = true, includedInDeck = true}}}}
end
local MADE = {response_code = 200, text = {data = {{all_parts = {{id = uid(900), component = "token"}}}}}}
local TOKENS = {response_code = 200, text = {data = {{id = uid(900), oracle_id = "t", name = "Treasure", type_line = "Token Artifact"}}}}
local SILENT = {is_error = true}

local function answer(w, response)
  local asked = table.remove(w.asked, 1)
  asked.reply(response); w.pass(0.3)
  return asked
end
local function press(w, p, link)
  w.click(p, "mtg-importer", "import")
  w.click(p, "mtg-import", "importlink", link or "https://archidekt.com/decks/5/x")
  w.click(p, "mtg-import", "importgo"); w.pass(0.1)
end
-- What lies on the table, in the order it got there, seen from one seat.
local function piles(colour)
  local out, pose = {}, MTG.Layout.compute(MTG.state()).seats[colour or "Red"]
  for _, o in ipairs(getObjects()) do
    if o.type == "Card" or o.type == "Deck" then
      local lx, lz = MTG.Layout.toLocal(pose, o.at.x, o.at.z)
      out[#out + 1] = {o = o, n = math.max(1, #o.getObjects()), spot = MTG.SeatPanel.spotAt(lx, lz, true),
        down = o.turned.z == 180, lx = lx, lz = lz, facing = (o.turned.y - pose.yaw) % 360}
    end
  end
  return out
end
local function table2(w)
  local host, bo = w.person("Host", "Red", true), w.person("Bo", "Blue")
  start(w); w.pass(1.5)
  w.click(host, "mtg-join", "stay"); w.click(bo, "mtg-join", "stay")
  host.heard, bo.heard = {}, {}
  return host, bo
end
play("the center can be hidden and restored from either board", function(w)
  local red, blue = table2(w)
  w.click(red, "mtg-seat", "board")
  eq(w.panel("mtg-picker").doc.nodes.hub.props.label, "Hide center")
  w.click(red, "mtg-picker", "hub")
  for _, tag in ipairs({"mtg-hub", "mtg-hubrim", "mtg-stock", "mtg-dice", "mtg-console", "mtg-shelf", "mtg-piles"}) do
    eq(#getObjectsWithTag(tag), 0)
  end
  w.click(blue, "mtg-seat", "board")
  eq(w.panel("mtg-picker").doc.nodes.hub.props.label, "Show center")
  w.click(blue, "mtg-picker", "hub")
  eq(#getObjectsWithTag("mtg-hub"), 1)
  eq(#getObjectsWithTag("mtg-stock"), 30)
end)

play("three to two keeps both players and removes the empty board", function(w)
  local red, blue = table2(w)
  w.click(red, "mtg-settings", "players.1"); w.pass(5)
  eq(seats(), 3)
  MTG.state().seats.Blue.life = 19
  w.click(red, "mtg-settings", "players.-1"); w.pass(5)
  eq(seats(), 2)
  eq(MTG.state().seats.Blue.life, 19)
  eq({red.color, blue.color}, {"Red", "Blue"})
end)

play("only the host can evict a player, even from a pending removal", function(w)
  local red, blue = table2(w)
  local gm = w.person("GM", "Black")
  w.confirm = nil
  w.click(gm, "mtg-settings", "remove.Blue")
  eq(w.confirm, nil)
  w.click(red, "mtg-settings", "remove.Blue")
  red.host, gm.host = false, true
  w.confirm(); w.pass(5)
  eq(blue.color, "Blue"); eq(seats(), 2)
end)

play("nudges are private and rate limited", function(w)
  local red, blue = table2(w)
  w.click(red, "mtg-settings", "turn.Blue")
  blue.heard = {}
  w.click(red, "mtg-console", "nudge"); w.click(red, "mtg-console", "nudge")
  eq(#blue.heard, 1)
  w.pass(61); w.click(red, "mtg-console", "nudge")
  eq(#blue.heard, 2)
end)

local function note(w, colour) return w.seen[(colour or "Red") .. ".importstatus.text"] end

play("a deck lands on the presser's board with its commander and tokens", function(w)
  local _, bo = table2(w)
  press(w, bo)
  eq(w.seen["Blue.importgo.enabled"], false)
  local asked = answer(w, deckOf(1, 99))
  eq({asked.url, asked.method, asked.headers["User-Agent"]}, {"https://archidekt.com/api/decks/5/", "GET", "MTG-commander-night/1.0"})
  eq(#w.asked[1].body.identifiers, 75); answer(w, MADE)
  eq(#w.asked[1].body.identifiers, 25); answer(w, MADE)
  eq(w.asked[1].body, {identifiers = {{id = uid(900)}}}); answer(w, TOKENS)
  local boss, deck, tokens = (table.unpack or unpack)(piles("Blue"))
  eq({boss.n, boss.spot, boss.down, boss.facing}, {1, "cmdr1", false, 180}); eq(MTG.state().seats.Blue.cmdr[1], "Boss 1")
  eq({deck.n, deck.spot, deck.down, deck.facing}, {99, "deck", true, 180})
  eq({tokens.o.name, tokens.down, tokens.facing, tokens.o.getObjects()[1].nickname}, {"Tokens: My deck", false, 180, "Treasure\nToken Artifact"})
  near(tokens.lx, MTG.Layout.TOKENS.x); near(tokens.lz, MTG.Layout.TOKENS.z)
  eq(bo.heard, {"Imported 100 cards and a pile with 1 token from \"My deck\"."}); eq(w.panel("mtg-import").doc, nil)
end)

play("two commanders switch the partner spot on, and a second press does nothing", function(w)
  local host = table2(w)
  press(w, host); w.click(host, "mtg-import", "importgo")
  eq(#w.asked, 1)
  answer(w, deckOf(2, 98)); answer(w, SILENT)
  local seat, p = MTG.state().seats.Red, piles()
  eq({seat.partner, seat.cmdr[1], seat.cmdr[2]}, {true, "Boss 1", "Boss 2"})
  eq({p[1].o.name, p[1].spot, p[2].o.name, p[2].spot, #p}, {"Boss 2", "cmdr2", "Boss 1", "cmdr1", 3})
  eq(p[2].o.at.y > p[1].o.at.y, true)
  eq(host.heard[1], "Imported 100 cards from \"My deck\". No tokens: Scryfall couldn't be reached. The host may need to allow it.")
end)

play("without tokens, only Archidekt is asked", function(w)
  local host = table2(w)
  w.click(host, "mtg-importer", "import"); w.click(host, "mtg-import", "importtokens", false)
  press(w, host); answer(w, deckOf(1, 3))
  eq({#w.asked, #piles()}, {0, 2})
end)

play("each problem has its own message, and the button comes back on", function(w)
  local host = table2(w)
  press(w, host, "https://example.com/decks/5")
  eq({#w.asked, note(w):find("^That isn't an Archidekt or Moxfield deck link%.") ~= nil}, {0, true})
  for _, case in ipairs({{{response_code = 404, text = "x"}, "Archidekt can't open that deck. Check that it isn't private."},
    {SILENT, "Couldn't reach Archidekt. The host may need to allow it."},
    {{response_code = 429}, "Archidekt is busy. Try again in a minute."},
    {{response_code = 503}, "Archidekt isn't working right now. Try again later."},
    {{response_code = 200, text = "<html>"}, "Archidekt isn't working right now. Try again later."},
    {deckOf(0, 0), "That deck has no cards this table can bring in."}}) do
    press(w, host); answer(w, case[1])
    eq(note(w), case[2]); eq(w.seen["Red.importgo.enabled"], true)
  end
  eq({#piles(), #host.heard}, {0, 0})
end)

play("a Moxfield link brings in its deck, and its problems name Moxfield", function(w)
  local host = table2(w)
  local link = "https://moxfield.com/decks/RT6Ka"
  for _, case in ipairs({{{response_code = 404, text = "x"}, "Moxfield can't open that deck. Check that it isn't private."},
    {{response_code = 403, text = "x"}, "Moxfield wouldn't send that deck. Check that it isn't private, or try again later."},
    {SILENT, "Couldn't reach Moxfield. The host may need to allow it."}}) do
    press(w, host, link); answer(w, case[1]); eq(note(w), case[2])
  end
  local function card(n, name) return {quantity = 1, card = {scryfall_id = uid(n), name = name, layout = "normal", type_line = "Creature"}} end
  press(w, host, link)
  local asked = answer(w, {response_code = 200, text = {name = "Fleet", boards = {commanders = {cards = {a = card(1, "Picard")}},
    mainboard = {cards = {b = card(2, "Riker"), c = card(3, "Troi")}}}}})
  eq({asked.url, asked.method, asked.headers["User-Agent"]}, {"https://api2.moxfield.com/v3/decks/all/RT6Ka", "GET", "MTG-commander-night/1.0"})
  answer(w, MADE); answer(w, TOKENS)
  local p = piles()
  eq({p[1].spot, p[2].spot, p[2].n, #p}, {"cmdr1", "deck", 2, 3}); eq(MTG.state().seats.Red.cmdr[1], "Picard")
  eq(host.heard, {"Imported 3 cards and a pile with 1 token from \"Fleet\"."})
end)

play("no answer for a minute ends the import, and a late answer does nothing", function(w)
  local host = table2(w)
  press(w, host)
  local late = w.asked[1]
  w.pass(61)
  eq(note(w), "Couldn't reach Archidekt. The host may need to allow it."); eq(w.seen["Red.importgo.enabled"], true)
  late.reply(deckOf(1, 5)); w.pass(1)
  eq(#piles(), 0)
end)

play("an import beside an old deck leaves the old cards and the commander alone", function(w)
  local host = table2(w)
  press(w, host); answer(w, deckOf(1, 60)); answer(w, SILENT)
  local old, seat = piles(), MTG.state().seats.Red
  seat.tax[1] = 4
  old[1].o.at = {x = old[1].o.at.x + 8, y = 1, z = old[1].o.at.z} -- the commander has been cast
  local was = {old[1].o.at.x, old[2].o.at.x, old[2].o.at.z}
  press(w, host)
  local second = deckOf(1, 60)
  second.text.cards[1].card.oracleCard.name = "Other"
  answer(w, second); answer(w, SILENT)
  local now = piles()
  eq(#now, 4); eq({now[1].o.at.x, now[2].o.at.x, now[2].o.at.z}, was); eq(now[2].n, 60)
  eq({seat.cmdr[1], seat.tax[1]}, {"Boss 1", 4}); eq(now[3].spot or now[4].spot, nil); eq(now[4].n, 60)
  eq(host.heard[2]:find("Your command zone is in use", 1, true) ~= nil, true)
end)

play("a commander name left over from a deck that is gone doesn't hold its spot", function(w)
  local host = table2(w)
  MTG.state().seats.Red.cmdr[1] = "Gone"
  press(w, host); answer(w, deckOf(1, 5)); answer(w, SILENT)
  eq({MTG.state().seats.Red.cmdr[1], piles()[1].spot}, {"Boss 1", "cmdr1"})
end)

play("a full board takes nothing and says so", function(w)
  local host = table2(w)
  local pose = MTG.Layout.compute(MTG.state()).seats.Red
  for lx = -23, 23, 2 do
    for lz = -10, 16, 2 do
      local x, z = MTG.Layout.toWorld(pose, lx, lz)
      w.object({type = "Card", x = x, z = z})
    end
  end
  local before = #piles()
  press(w, host); answer(w, deckOf(1, 5)); answer(w, SILENT)
  eq(#piles(), before); eq(note(w), "There's no room on your mat. Clear some space, then try again.")
  eq(MTG.state().seats.Red.cmdr[1], "")
end)

play("a deck that arrives while the table changes waits, then lands at the seat's new place", function(w)
  local host, bo = table2(w)
  w.click(host, "mtg-settings", "players.1"); w.pass(5)
  press(w, bo); w.storeDelay = 1
  w.click(host, "mtg-settings", "shape.round"); w.pass(0.3)
  answer(w, deckOf(1, 5)); answer(w, SILENT)
  eq(#piles("Blue"), 0)
  w.pass(5)
  eq(MTG.state().shape, "round"); eq({piles("Blue")[1].spot, piles("Blue")[2].spot}, {"cmdr1", "deck"})
end)

play("nothing lands for someone who left their seat or lost it", function(w)
  local host, bo = table2(w)
  press(w, bo); bo.changeColor("Grey"); w.pass(0.3)
  answer(w, deckOf(1, 5)); answer(w, SILENT)
  eq(#piles(), 0); eq(MTG.Importer.status("Blue"), nil)
  bo.changeColor("Blue"); w.pass(0.3); press(w, bo)
  local late = w.asked[1]
  w.click(host, "mtg-settings", "remove.Blue"); w.confirm(); w.pass(5)
  w.click(host, "mtg-settings", "players.1"); w.pass(5)
  eq(MTG.state().seats.Blue ~= nil, true)
  late.reply(deckOf(1, 5)); w.pass(1)
  eq({#piles(), #w.asked}, {0, 1})
end)

play("the host can import for someone else, a guest can't", function(w)
  local host, bo = table2(w)
  local function open(p, seat)
    onPanelAction({object = MTG.Board.sideObject("importer", seat), actor = p.color, steam = p.steam_id, host = p.host, id = "import"})
  end
  open(bo, "Red"); eq(w.panel("mtg-import").doc, nil); eq(#bo.heard, 1)
  open(host, "Blue")
  w.click(host, "mtg-import", "importlink", "archidekt.com/decks/5"); w.click(host, "mtg-import", "importgo")
  eq(w.panel("mtg-import").doc.nodes.root.props.visibleTo, "Red")
  answer(w, deckOf(1, 5)); answer(w, SILENT)
  eq(piles("Blue")[1].spot, "cmdr1"); eq(#host.heard, 1)
end)

play("a card back is kept with the seat and used, and a bad link changes nothing", function(w)
  local host = table2(w)
  w.click(host, "mtg-importer", "import")
  eq(w.seen["Red.backpreview.image"], MTG.Cards.BACK)
  w.click(host, "mtg-import", "importback", " https://my/back.png "); w.click(host, "mtg-import", "importback", "nonsense")
  eq(MTG.state().seats.Red.back, "https://my/back.png"); eq(note(w):find("wasn't changed") ~= nil, true)
  press(w, host); answer(w, deckOf(1, 5)); answer(w, SILENT)
  eq(piles()[1].o.data.CustomDeck["1"].BackURL, "https://my/back.png")
  MTG.State.newGame(MTG.state()); eq(MTG.state().seats.Red.back, "https://my/back.png")
  w.click(host, "mtg-importer", "import")
  local saved = onSave()
  w.jobs = {}; loadGlobal(); start(w, saved)
  eq(w.panel("mtg-import").doc, nil); eq(MTG.state().seats.Red.back, "https://my/back.png")
  w.click(host, "mtg-importer", "import"); w.click(host, "mtg-import", "importback", "")
  eq(MTG.state().seats.Red.back, "")
end)

play("a card back link that TTS refuses to show doesn't break the window", function(w)
  local host = table2(w)
  w.click(host, "mtg-importer", "import"); w.click(host, "mtg-import", "importback", "https://refused/x.png")
  eq(w.seen["Red.backpreview.image"], ""); eq(w.seen["Red.importgo.enabled"], true)
end)

-- Finding a card

local function cards(...)
  local data = {}
  for i, name in ipairs({...}) do data[i] = {id = uid(i), oracle_id = "o" .. i, name = name, layout = "normal", type_line = "Creature"} end
  return {response_code = 200, text = {object = "list", data = data}}
end
local NOTHING = {response_code = 404, text = {object = "error"}}
local function search(w, p, text)
  w.click(p, "mtg-importer", "import"); w.click(p, "mtg-import", "importtab.card")
  w.click(p, "mtg-import", "findname", text); w.click(p, "mtg-import", "findgo"); w.pass(0.1)
end

play("a card is found by part of its name and put on the mat, twice if clicked twice", function(w)
  local _, bo = table2(w)
  search(w, bo, " omnath ")
  eq(#w.asked, 1) -- leaving the box and pressing Search is one search
  eq(w.panel("mtg-import").doc.nodes["page.card"].props.visibleTo, "Blue")
  answer(w, cards("Omnath, Locus of Rage", "Omnath, Locus of Mana"))
  eq({w.seen["Blue.findpick.1.label"], w.seen["Blue.found.2.visible"], w.seen["Blue.found.3.visible"]}, {"Omnath, Locus of Rage", true, false})
  MTG.state().seats.Blue.back = "https://my/back.png"
  w.click(bo, "mtg-import", "findpick.2"); w.click(bo, "mtg-import", "findpick.2.pic"); w.click(bo, "mtg-import", "findpick.3")
  local p = piles("Blue")
  eq({#p, p[1].o.name, p[1].down, p[1].facing, p[1].spot}, {2, "Omnath, Locus of Mana\nCreature", false, 180, nil})
  eq(p[1].o.data.CustomDeck["1"].BackURL, "https://my/back.png")
  eq(math.abs(p[1].lx - p[2].lx) > MTG.Cards.W or math.abs(p[1].lz - p[2].lz) > MTG.Cards.D, true)
  eq(w.seen["Blue.findstatus.text"], "Omnath, Locus of Mana is on your mat."); eq(w.panel("mtg-import").doc ~= nil, true)
end)

play("a typing mistake is guessed at, and a search with no cards says so", function(w)
  local host = table2(w)
  search(w, host, "omnth"); answer(w, NOTHING); answer(w, cards("Omniscience", "Omnath, Locus of Rage"))
  eq(w.seen["Red.findpick.1.label"], "Omnath, Locus of Rage"); eq(note(w), "")
  eq(w.seen["Red.findstatus.text"]:find("Did you mean") ~= nil, true)
  w.click(host, "mtg-import", "findname", "zzzzz"); for _ = 1, 3 do answer(w, NOTHING) end
  eq(#w.asked, 0); eq(w.seen["Red.found.1.visible"], false); eq(w.seen["Red.findstatus.text"]:find("No card looks like that") ~= nil, true)
end)

play("a late answer to an older search is ignored, and Search tries again after a failure", function(w)
  local host = table2(w)
  search(w, host, "bolt"); local late = table.remove(w.asked, 1)
  w.click(host, "mtg-import", "findname", "sol ring")
  late.reply(cards("Lightning Bolt")); w.pass(0.3); eq(w.seen["Red.found.1.visible"], false)
  answer(w, SILENT); eq(w.seen["Red.findstatus.text"]:find("couldn't be reached") ~= nil, true)
  w.click(host, "mtg-import", "findgo"); answer(w, cards("Sol Ring")); eq(w.seen["Red.findpick.1.label"], "Sol Ring")
  w.click(host, "mtg-import", "findname", "x"); w.click(host, "mtg-import", "findname", "bolt")
  w.click(host, "mtg-import", "importclose"); answer(w, cards("Lightning Bolt")); eq(w.panel("mtg-import").doc, nil)
end)

play("a text box is put in anew after each entry, if the window is still open", function(w)
  local host = table2(w)
  search(w, host, "bolt"); eq(w.renewed, {}); w.pass(0.3)
  eq(w.renewed, {"findname.Red"}); eq(w.panel("mtg-import").doc.nodes["findname.Red"].props.visibleTo, "Red")
  eq(w.seen["Red.findname.Red.value"], "bolt")
  w.click(host, "mtg-import", "importlink", "x"); w.click(host, "mtg-import", "importclose"); w.pass(1)
  eq(#w.renewed, 1); eq(w.panel("mtg-import").doc, nil)
end)

play("a full mat takes no found card and says so", function(w)
  local host = table2(w)
  local pose = MTG.Layout.compute(MTG.state()).seats.Red
  for lx = -23, 23, 2 do
    for lz = -10, 16, 2 do
      local x, z = MTG.Layout.toWorld(pose, lx, lz)
      w.object({type = "Card", x = x, z = z})
    end
  end
  local before = #piles()
  search(w, host, "bolt"); answer(w, cards("Lightning Bolt")); w.click(host, "mtg-import", "findpick.1")
  eq(#piles(), before); eq(w.seen["Red.findstatus.text"]:find("no room") ~= nil, true)
end)

play("a deck that lands while its player looks for a card leaves the window open", function(w)
  local host = table2(w)
  press(w, host); w.click(host, "mtg-import", "importtab.card")
  answer(w, deckOf(1, 5)); answer(w, SILENT)
  eq(w.panel("mtg-import").doc ~= nil, true); eq(#host.heard, 1)
  w.click(host, "mtg-import", "importtab.deck"); eq(w.seen["Red.importlink.Red.value"], "") -- emptied once its tab is back
end)

-- Prebuilt decks

-- Decks from..to of a list with this many pages, as Moxfield sends them.
local function shelfOf(from, to, pages)
  local data = {}
  for i = from, to do
    data[#data + 1] = {publicId = "id" .. i, mainCardId = i ~= 2 and "art" .. i or nil,
      name = "Deck " .. i .. (i > 9 and " (Late" or " (Early") .. " Commander Precon Decklist)"}
  end
  return {response_code = 200, text = {totalPages = pages, data = data}}
end
local function prebuilts(w, p)
  w.click(p, "mtg-importer", "import"); w.click(p, "mtg-import", "importtab.prebuilt"); w.pass(0.1)
end
local FLEET = {response_code = 200, text = {name = "Fleet", boards = {commanders = {cards = {a = {quantity = 1, card = {scryfall_id = uid(1),
  name = "Picard", layout = "normal", type_line = "Creature"}}}}, mainboard = {cards = {b = {quantity = 2, card = {scryfall_id = uid(2),
  name = "Riker", layout = "normal", type_line = "Creature"}}}}}}}

play("prebuilt decks are asked for once, then searched, paged through and imported", function(w)
  local host, bo = table2(w)
  prebuilts(w, host); prebuilts(w, bo)
  eq(#w.asked, 1); eq(w.seen["Red.prestatus.text"]:find("Getting the list") ~= nil, true)
  eq(answer(w, shelfOf(1, 10, 2)).url, MTG.Prebuilts.url(1)); eq(w.seen["Red.prerow.1.visible"], false)
  eq(answer(w, shelfOf(10, 20, 2)).url, MTG.Prebuilts.url(2)); eq(#w.asked, 0) -- deck 10 came twice
  eq({w.seen["Blue.prename.1.text"], w.seen["Blue.preset.1.text"], w.seen["Blue.prestatus.text"], w.seen["Blue.prepages.text"]},
    {"Deck 1", "Early", "20 decks, newest first.", "Page 1 of 3"})
  eq({w.seen["Blue.prepic.1.image"], w.seen["Blue.prepic.2.image"]}, {"https://assets.moxfield.net/cards/card-art1-art_crop.jpg", ""})
  for _ = 1, 4 do w.click(host, "mtg-import", "prepage.next") end
  eq({w.seen["Red.prename.1.text"], w.seen["Red.prerow.5.visible"], w.seen["Red.prepages.text"], w.seen["Red.prepage.next.enabled"]},
    {"Deck 17", false, "Page 3 of 3", false})
  eq({w.seen["Red.prepic.1.image"], w.seen["Red.prepic.5.image"]}, {"https://assets.moxfield.net/cards/card-art17-art_crop.jpg", ""})
  eq(w.seen["Blue.prename.1.text"], "Deck 1")
  w.click(host, "mtg-import", "prefind", " late "); w.click(host, "mtg-import", "preimport.1") -- the click that left the box
  eq(#w.asked, 0); w.pass(0.4)
  eq({w.seen["Red.prename.1.text"], w.seen["Red.prepages.text"]}, {"Deck 10", "Page 1 of 2"})
  w.click(host, "mtg-import", "prepage.next"); w.click(host, "mtg-import", "preimport.2"); w.pass(0.1)
  eq(w.seen["Red.preimport.1.enabled"], false)
  eq(answer(w, FLEET).url, "https://api2.moxfield.com/v3/decks/all/id19"); answer(w, SILENT)
  eq({piles()[1].spot, piles()[2].spot, piles()[2].n}, {"cmdr1", "deck", 2})
  eq(w.panel("mtg-import").doc.nodes.root.props.visibleTo, "Blue") -- the host's is closed
end)

play("a prebuilt list that fails can be asked for again, and no match says so", function(w)
  local host = table2(w)
  prebuilts(w, host); answer(w, shelfOf(1, 10, 2)); answer(w, SILENT)
  eq({w.seen["Red.prestatus.text"], w.seen["Red.prerow.1.visible"]}, {"Couldn't reach Moxfield. The host may need to allow it.", false})
  w.click(host, "mtg-import", "prepage.next"); w.click(host, "mtg-import", "preimport.1"); eq(#w.asked, 0)
  w.click(host, "mtg-import", "prego"); answer(w, shelfOf(1, 3, 1)); eq(w.seen["Red.prename.3.text"], "Deck 3")
  w.click(host, "mtg-import", "prefind", "zzz"); w.pass(0.4)
  eq({w.seen["Red.prestatus.text"], w.seen["Red.prepages.text"]}, {"No prebuilt deck has that in its name or set.", ""})
  w.click(host, "mtg-import", "prepage.next"); w.click(host, "mtg-import", "prefind", ""); w.pass(0.4)
  eq(w.seen["Red.prename.1.text"], "Deck 1")
end)

play("a prebuilt deck that can't be opened says so in its tab, and browsing goes on while a link's deck lands", function(w)
  local host = table2(w)
  prebuilts(w, host); answer(w, shelfOf(1, 3, 1))
  w.click(host, "mtg-import", "preimport.1"); answer(w, {response_code = 404, text = "x"})
  eq(w.seen["Red.prestatus.text"], "Moxfield can't open that deck. Check that it isn't private."); eq(#host.heard, 0)
  w.click(host, "mtg-import", "importtab.deck"); press(w, host); w.click(host, "mtg-import", "importtab.prebuilt")
  answer(w, deckOf(1, 5)); answer(w, SILENT)
  eq(w.panel("mtg-import").doc ~= nil, true); eq({#host.heard, w.seen["Red.prename.1.text"]}, {1, "Deck 1"})
end)

play("the Import window sends each person only what changed, in one edit", function(w)
  local host, bo = table2(w)
  prebuilts(w, host); prebuilts(w, bo); answer(w, shelfOf(1, 20, 1))
  w.edits, w.sets = 0, 0
  w.click(host, "mtg-import", "prepage.next")
  eq({w.edits, w.sets, w.seen["Red.prename.1.text"], w.seen["Blue.prename.1.text"]}, {1, 0, "Deck 9", "Deck 1"}) -- Blue had nothing new
  w.edits = 0; MTG.refresh(); eq(w.edits, 0)
  w.click(host, "mtg-import", "importtab.card"); w.click(host, "mtg-import", "importtab.prebuilt")
  eq({w.seen["Red.prename.1.text"], w.seen["Red.prefind.Red.value"]}, {"Deck 9", ""})
  w.click(host, "mtg-import", "prefind", "late"); w.pass(0.4); w.seen["Red.prefind.Red.value"] = nil
  w.click(host, "mtg-import", "prefind", "late"); w.pass(0.4)
  eq(w.seen["Red.prefind.Red.value"], "late") -- the box put in anew gets its text back
  w.click(host, "mtg-import", "importtab.deck"); w.click(host, "mtg-import", "importback", "https://refused/x.png"); w.pass(0.4)
  eq(w.seen["Red.backpreview.image"], "") -- TTS refused it
end)

play("saves with smaller boards are carried over once, with nothing on another board", function(w)
  for board = 1, 16 do
    w.people, w.objects, w.jobs = {}, {}, {}
    loadGlobal()
    local host = w.person("Host", "Red", true)
    start(w)
    for _ = 1, 2 do MTG.State.addSeat(MTG.state()) end
    local saved = onSave()
    saved.slots, saved.order = {Red = 0, Blue = 1, White = 2, Green = 3}, {"White", "Red", "Blue", "Green"} -- as it was then
    if board >= 3 then saved.slots = MTG.Layout.rectSlots(saved.order) end
    saved.seats.Green.partner, saved.turn = true, "Red"
    saved.board = board > 1 and board or nil
    local old, cards = MTG.Layout.before(saved, board), {}
    local places = board >= 14 and {{18.7, 4.02}, {-18.7, 7.7}, {3, 2}}
      or board == 12 and {{18.7, 3.8}, {-18.7, 7.7}, {3, 2}}
      or (board == 11 or board == 13) and {{18.7, 4.88}, {-18.7, 7.7}, {3, 2}}
      or board == 10 and {{18.7, 4.88}, {-18.7, 8.7}, {3, 2}}
      or board == 9 and {{18.7, 4.88}, {-19.6, 8.7}, {3, 2}}
      or board == 8 and {{18.7, 5.18}, {-13.96, 8.76}, {3, 2}}
      or board == 7 and {{16, 5.18}, {-16.66, 8.76}, {3, 2}}
      or board == 6 and {{16, 4.02}, {-16.66, 8.76}, {3, 2}}
      or board == 5 and {{-12, -1}, {13.5, 3.78}, {-13.96, 8.76}, {3, 2}}
      or board == 4 and {{-14.5, -1}, {21.88, 9.26}, {-22.34, 13.96}, {3, 2}}
      or board == 3 and {{-14.5, -1}, {15.88, 6.26}, {-16.3, 10.96}, {3, 2}} or {{-14.5, -1}, {12.95, 4.65}, {-13, 7.6}, {3, 2}}
    for c, pose in pairs(old.seats) do
      for _, at in ipairs(places) do
        local x, z = MTG.Layout.toWorld(pose, at[1], at[2])
        local o = w.object({type = "Card", x = x, z = z})
        if board >= 4 then o.scale = {x = 1.05, y = 1, z = 1.05} end -- cards were that size then
        cards[#cards + 1] = {seat = c, lx = at[1], lz = at[2], o = o}
      end
    end
    w.jobs = {}; loadGlobal(); start(w, saved); w.pass(3)
    local function check()
      eq(MTG.state().order, {"White", "Red", "Blue", "Green"}); eq(MTG.state().turn, "Red")
      local seats = MTG.Layout.compute(MTG.state()).seats
      for _, card in ipairs(cards) do
        local lx, lz = MTG.Layout.toLocal(seats[card.seat], card.o.at.x, card.o.at.z)
        local mat = ({[3] = {x = 18, low = -10, high = 14}, [4] = {x = 24, low = -11, high = 17}, [5] = {x = 16, low = -6.34, high = 12.34}})[board]
        local bottom = MTG.SeatPanel.MAT_BOTTOM
        if board >= 6 and card.lx == 3 then near(lx, board >= 8 and 3 or 5.7); near(lz, board >= 9 and 2.56 or 2.26)
        elseif mat and (card.lx == 3 or card.lx == -14.5 or card.lx == -12) then
          near(lx, MTG.Layout.MAT_X + card.lx * MTG.Layout.MAT_W / 2 / mat.x)
          near(lz, bottom + (card.lz - mat.low) * (MTG.Layout.D / 2 - bottom) / (mat.high - mat.low))
        elseif card.lx == 3 or card.lx == -14.5 then near(lx, MTG.Layout.MAT_X + card.lx); near(lz, card.lz + 2)
        else eq(MTG.SeatPanel.spotAt(lx, lz, true), card.lx < 0 and "cmdr1" or "grave") end
        eq(card.o.locked, false); near(card.o.scale.x, MTG.Cards.SCALE)
      end
    end
    check()
    saved = onSave(); eq(saved.board, 18)
    w.jobs = {}; loadGlobal(); start(w, saved); w.pass(3)
    check(); eq(host.color, "Red")
  end
end)

play("cards are 40% larger, unless someone chose another size", function(w)
  local host = table2(w)
  press(w, host); answer(w, deckOf(1, 3)); answer(w, SILENT)
  for _, p in ipairs(piles()) do near(p.o.scale.x, 1.4) end
  local plain, old, big = w.object({type = "Card"}), w.object({type = "Card"}), w.object({type = "Card"})
  old.scale, big.scale = {x = 1.05, y = 1, z = 1.05}, {x = 2, y = 1, z = 2} -- old: from before the boards were 32 wide
  onObjectSpawn(plain); onObjectSpawn(old); onObjectSpawn(big); w.pass(0.5)
  eq({plain.scale.x, old.scale.x, big.scale.x}, {1.4, 1.4, 2})
end)

play("a token taken from the pile is replaced, also when several go at once", function(w)
  local host = table2(w)
  press(w, host); answer(w, deckOf(1, 3)); answer(w, MADE); answer(w, TOKENS)
  local pile = piles()[3].o
  local inside, kind = pile.data.ContainedObjects, pile.getObjects()[1].memo
  eq({pile.memo, #inside, #getObjectsWithTag("refill")}, {"tokens:10", 10, 0})
  local out = w.object({type = "Card", Memo = kind, name = "Treasure"})
  local function take(n) for _ = 1, n do table.remove(inside); onObjectLeaveContainer(pile, out) end end
  take(1); w.pass(0.5); eq({#inside, inside[10].Memo}, {10, kind})
  take(3); w.pass(0.5); eq(#inside, 10)
  inside[11] = {Memo = kind}; take(1); w.pass(0.5); eq(#inside, 10) -- one was put back first
  pile.destruct(); onObjectLeaveContainer(pile, out); w.pass(0.5)
  eq(#inside, 10)
end)

play("a pile is refilled only once nobody looks through it or holds it, or TTS would throw the card out", function(w)
  local host = table2(w)
  press(w, host); answer(w, deckOf(1, 3)); answer(w, MADE); answer(w, TOKENS)
  local pile = piles()[3].o
  local inside, kind = pile.data.ContainedObjects, pile.getObjects()[1].memo
  local out = w.object({type = "Card", Memo = kind, name = "Treasure"})
  local function take() table.remove(inside); onObjectLeaveContainer(pile, out) end
  onObjectSearchStart(pile, "Red"); onObjectSearchStart(pile, "Blue"); take(); take(); w.pass(1); eq(#inside, 8)
  onObjectSearchEnd(pile, "Red"); w.pass(1); eq(#inside, 8)
  onObjectSearchEnd(pile, "Blue"); w.pass(1); eq(#inside, 10)
  pile.held_by_color = "Red"; take(); w.pass(1); eq(#inside, 9)
  pile.held_by_color = nil; w.pass(0.05); onObjectSearchStart(pile, "Red"); w.pass(1); eq(#inside, 9) -- opened while the copy was being made
  onObjectSearchEnd(pile, "Red"); w.pass(1); eq(#inside, 10)
end)

play("the dice chest is gone and ordinary containers are left alone", function(w)
  table2(w)
  eq(#getObjectsWithTag("mtg-chest"), 0)
  local die = w.object({type = "Dice", Memo = "d6"})
  local other = w.object({type = "Deck", Memo = "x", ContainedObjects = {}})
  onObjectLeaveContainer(other, die); w.pass(0.5); eq(#other.getObjects(), 0)
end)

play("the cannon fires the chosen dice and says what they show", function(w)
  local host, bo = table2(w)
  w.click(bo, "mtg-seat", "cannon"); w.click(bo, "mtg-cannonwin", "aimdie.d6"); eq(MTG.state().seats.Blue.die, "d6")
  w.click(host, "mtg-seat", "cannon")
  w.click(host, "mtg-cannonwin", "aimdie.d6"); w.click(host, "mtg-cannonwin", "aimdice.1")
  w.click(host, "mtg-cannonwin", "aimdie.d7"); eq(MTG.state().seats.Red.die, "d6")
  eq({MTG.state().seats.Red.die, MTG.state().seats.Red.dice}, {"d6", 2})
  w.click(host, "mtg-cannonwin", "aimfire"); w.click(host, "mtg-cannonwin", "aimfire"); w.pass(1.2)
  local dice = getObjectsWithTag("cannon-shot")
  eq({#dice, dice[1].data.Name, dice[1].speed ~= nil}, {2, "Die_6", true})
  for i, d in ipairs(dice) do d.getValue = function() return i + 2 end end
  w.pass(3)
  eq({host.heard[1], bo.heard[1], #host.heard}, {"Host rolled 3 + 4 = 7 (2 d6).", "Host rolled 3 + 4 = 7 (2 d6).", 1})
  local ctx = MTG.context()
  eq(ctx.rolled.Red, "3 + 4 = 7"); eq(MTG.SeatPanel.document(MTG.state(), "Red", ctx).nodes.rolled.props.text, "7")
  onObjectPickUp("Blue", dice[1]) -- someone takes one: it is no longer cleared
  w.click(host, "mtg-cannonwin", "aimfire"); w.pass(0.02)
  eq({dice[1].gone, dice[2].gone}, {nil, true})
  w.click(host, "mtg-cannonwin", "aimclose"); w.click(host, "mtg-cannonwin", "aimdie.d4")
  eq(MTG.state().seats.Red.die, "d6") -- closed: the window's buttons do nothing for Red now
end)

play("every shot has the seat colour, the same on all its dice, and so does a die of your own", function(w)
  local _, bo = table2(w)
  for _ = 1, 10 do
    w.click(bo, "mtg-seat", "fire"); w.pass(5)
    local dice = getObjectsWithTag("cannon-shot")
    local c = dice[1].data.ColorDiffuse
    for _, d in ipairs(dice) do eq(d.data.ColorDiffuse, c) end
    eq(c, {r = 31/255, g = 135/255, b = 1})
  end
  local cannon = MTG.Layout.cannon(MTG.state(), "Blue")
  local die = w.object({type = "Dice", x = cannon.x, z = cannon.z})
  for _ = 1, 10 do
    die.setPosition({cannon.x, 1, cannon.z}); onObjectDrop("Blue", die); w.pass(8)
    eq(die.tint, {31/255, 135/255, 1})
  end
end)

play("Clear dice takes the dice on that board that came out of a cannon, and no others", function(w)
  local host, bo = table2(w)
  local seats = MTG.Layout.compute(MTG.state()).seats
  local function put(o, colour, lx, lz)
    local x, z = MTG.Layout.toWorld(seats[colour], lx, lz)
    o.setPosition({x, 1, z})
    return o
  end
  w.click(host, "mtg-seat", "dice.1"); w.click(host, "mtg-seat", "dice.1"); w.click(host, "mtg-seat", "fire")
  w.click(bo, "mtg-seat", "fire"); w.pass(5)
  local red, blue = {}, nil
  for _, o in ipairs(getObjectsWithTag("cannon-shot")) do if o.memo == "Red" then red[#red + 1] = o else blue = o end end
  local lying, moved, held = put(red[1], "Red", 0, 3), put(red[2], "Red", -10, 8), put(red[3], "Red", 5, 5)
  put(blue, "Blue", 0, 3)
  onObjectPickUp("Red", moved) -- picked up and put down again: it still came out of the cannon
  held.held_by_color = "Red"
  local added, coin = put(w.object({type = "Dice"}), "Red", 2, 3), put(w.object({type = "Coin"}), "Red", -5, 8)
  w.click(bo, "mtg-seat", "cannon"); w.click(bo, "mtg-cannonwin", "aimclear") -- Blue's window is for Blue's board
  eq({lying.gone, blue.gone}, {nil, true})
  w.click(host, "mtg-seat", "cleardice")
  eq({lying.gone, moved.gone, held.gone, added.gone, coin.gone}, {true, true, nil, nil, nil})
end)

play("Clear dice takes a die of your own once the cannon has fired it", function(w)
  local _, bo = table2(w)
  local cannon = MTG.Layout.cannon(MTG.state(), "Blue")
  local die = w.object({type = "Dice", x = cannon.x, z = cannon.z})
  w.click(bo, "mtg-seat", "cleardice"); eq(die.gone, nil)
  onObjectDrop("Blue", die); w.pass(3)
  local x, z = MTG.Layout.target(MTG.state(), "Blue")
  die.setPosition({x, 1, z})
  w.click(bo, "mtg-seat", "cleardice"); eq(die.gone, true)
end)

play("a shot whose seat goes away, or whose dice are taken, says nothing", function(w)
  local host, bo = table2(w)
  w.click(host, "mtg-seat", "fire"); w.pass(1)
  for _, d in ipairs(getObjectsWithTag("cannon-shot")) do d.destruct() end
  w.pass(3); eq(#host.heard, 0)
  w.click(bo, "mtg-seat", "fire")
  w.click(host, "mtg-settings", "remove.Blue"); w.confirm(); w.pass(15)
  eq(MTG.state().seats.Blue, nil); eq(#host.heard, 0)
end)

play("fired dice go when the table changes, because the middle moves", function(w)
  local host = table2(w)
  w.click(host, "mtg-seat", "fire"); w.pass(1.2)
  eq(#getObjectsWithTag("cannon-shot") > 0, true)
  w.click(host, "mtg-console", "settings"); w.click(host, "mtg-settings", "players.1"); w.pass(10)
  eq(#MTG.state().order, 3)
  eq(#getObjectsWithTag("cannon-shot"), 0)
end)

play("dice are read once they are nearly still and their numbers hold, before TTS calls them resting", function(w)
  local host = table2(w)
  w.click(host, "mtg-seat", "fire"); w.pass(0.6)
  local dice = getObjectsWithTag("cannon-shot")
  for _, d in ipairs(dice) do d.resting, d.value, d.drift = false, 2, {x = 9, y = 0, z = 0} end
  w.pass(1.5); eq(#host.heard, 0) -- rolling
  for _, d in ipairs(dice) do d.drift, d.spin = {x = 0.3, y = 0, z = 0}, {x = 0, y = 5, z = 0} end
  w.pass(0.5); eq(#host.heard, 0) -- spinning on the spot
  for _, d in ipairs(dice) do d.spin = {x = 0, y = 0.4, z = 0} end
  w.pass(0.15); dice[1].value = 6 -- tips over at the last moment
  w.pass(0.2); eq(#host.heard, 0)
  w.pass(0.2); eq(#host.heard, 1)
  eq(host.heard[1]:find("6", 1, true) ~= nil, true)
end)

play("dice that never lie still are read anyway after a while", function(w)
  local host = table2(w)
  w.click(host, "mtg-seat", "fire"); w.pass(0.6)
  for _, d in ipairs(getObjectsWithTag("cannon-shot")) do d.value, d.drift = 4, {x = 9, y = 0, z = 0} end
  w.pass(5); eq(#host.heard, 0)
  w.pass(2.5); eq(#host.heard, 1)
end)

play("a die dropped on your own cannon is fired, on someone else's it isn't", function(w)
  local _, bo = table2(w)
  local mine, theirs = MTG.Layout.cannon(MTG.state(), "Blue"), MTG.Layout.cannon(MTG.state(), "Red")
  local a, b = w.object({type = "Dice", x = mine.x, z = mine.z + 1}), w.object({type = "Dice", x = theirs.x, z = theirs.z})
  a.getValue = function() return 5 end
  onObjectDrop("Blue", a); onObjectDrop("Blue", b); w.pass(3)
  eq({a.speed ~= nil, b.speed}, {true, nil}); eq(bo.heard, {"Bo rolled 5 (their own die)."})
end)

play("counters: from the window to your board or a card, and your own names", function(w)
  local host = table2(w)
  local seat = MTG.state().seats.Red
  w.click(host, "mtg-seat", "low.count"); w.click(host, "mtg-seat", "low.nonsense"); eq(seat.low, "count")
  w.click(host, "mtg-seat", "count.1", "0", "pointer-down"); w.click(host, "mtg-seat", "counters")
  local doc = w.panel("mtg-counters").doc
  eq({doc.nodes.root.props.visibleTo, doc.nodes["forplayer.1"].props.visibleTo, doc.nodes["forcard.1"].props.visible}, {"Red", "Red", false})
  w.click(host, "mtg-counters", "forplayer.1")
  eq(w.panel("mtg-counters").doc, nil)
  for _, button in ipairs({"0", "0", "0", "1", "2"}) do w.click(host, "mtg-seat", "count.2", button, "pointer-down") end
  eq(seat.counters, {{name = "Poison", n = 1}, {name = "Energy", n = 2}})
  for _, o in ipairs(getObjectsWithTag("mtg-seat")) do if o.memo == "Red" then eq(o.doc.nodes["count.2.recent"].props.label, "+2") end end
  w.click(host, "mtg-seat", "counters"); w.click(host, "mtg-counters", "ownplayer")
  eq(host.heard, {"Type a name for your counter first."})
  w.click(host, "mtg-counters", "ownname.0", " Squirrels fed "); w.click(host, "mtg-counters", "ownplayer")
  eq(seat.counters[3].name, "Squirrels fed")
  for k = 1, 2 do
    w.click(host, "mtg-shelf", "othercounter.1"); w.click(host, "mtg-counters", "forcard.1")
    local made = getObjectsWithTag("counter-marker")
    eq({#made, made[k].name}, {k, MTG.Marker.MORE[1]})
    made[k].at = {x = made[k].data.Transform.posX, y = 1, z = made[k].data.Transform.posZ}
  end
  local made = getObjectsWithTag("counter-marker")
  eq(made[1].at.z ~= made[2].at.z, true)
  w.click(host, "mtg-shelf", "othercounter.2"); w.click(host, "mtg-counters", "ownname.1", "Hexproof from black"); w.click(host, "mtg-counters", "ownword")
  made = getObjectsWithTag("counter-marker")
  eq({made[3].name, made[3].script:match('KIND = "(%a+)"')}, {"Hexproof from black", "word"})
  w.click(host, "mtg-seat", "uncount.2"); eq(#seat.counters, 2)
end)

local function stock(name) for _, o in ipairs(getObjectsWithTag("mtg-stock")) do if o.name == name then return o end end end

play("a counter on the community board: clicked it goes to your mat, dragged it stays where you drop it, and another takes its place", function(w)
  local _, bo = table2(w)
  eq(#getObjectsWithTag("mtg-stock"), 30)
  local hub = MTG.Layout.compute(MTG.state()).hub
  for _, o in ipairs(getObjectsWithTag("mtg-stock")) do
    local lx, lz = MTG.Layout.toLocal(hub, o.data.Transform.posX, o.data.Transform.posZ)
    eq(math.abs(lx) < MTG.Layout.HUB.hw and math.abs(lz) < MTG.Layout.HUB.hd, true)
    o.at = {x = o.data.Transform.posX, y = 1, z = o.data.Transform.posZ}
  end
  local flying = stock("Flying")
  onObjectPickUp("Blue", flying)
  eq({flying.hasTag("mtg-stock"), flying.hasTag("counter-marker"), flying.called}, {false, true, "taken"})
  onObjectDrop("Blue", flying)
  eq(MTG.Layout.seatAt(MTG.Layout.compute(MTG.state()).seats, flying.at.x, flying.at.z), "Blue")
  w.pass(1); eq({#getObjectsWithTag("mtg-stock"), stock("Flying") ~= flying}, {30, true})
  local plus = stock("+1/+1")
  onObjectPickUp("Blue", plus); plus.at = {x = 30, y = 1, z = 12}; onObjectDrop("Blue", plus)
  eq(plus.at.x, 30)
  onObjectPickUp("Blue", plus); onObjectDrop("Blue", plus); eq(plus.at.x, 30) -- an ordinary marker by now
  w.pass(1); eq(#getObjectsWithTag("mtg-stock"), 30)
end)

play("the counters stay on the community board when it turns, and there is still one of each after loading", function(w)
  local host = table2(w)
  w.click(host, "mtg-settings", "players.1"); w.pass(8)
  local hub = MTG.Layout.compute(MTG.state()).hub
  eq(hub.yaw, 0)
  for _, o in ipairs(getObjectsWithTag("mtg-stock")) do
    local x, z = MTG.Stock.place(hub, MTG.Stock.ITEMS[o.memo])
    near(o.at.x, x); near(o.at.z, z); eq(o.turned.y, 0)
  end
  local saved = onSave()
  w.jobs = {}; loadGlobal(); start(w, saved)
  eq(#getObjectsWithTag("mtg-stock"), 30)
end)

play("the window is for everyone with a seat", function(w)
  local host, bo = table2(w)
  local s, guest = MTG.state(), w.person("Gus", "Grey")
  w.click(guest, "mtg-window", "window.count"); eq({s.window.show, guest.heard[#guest.heard]}, {"life", "Take a seat first."})
  w.click(bo, "mtg-console", "graphs")
  w.click(bo, "mtg-window", "window.count"); eq(w.panel("mtg-window").doc.nodes["kind.1"].props.text, "Poison")
  w.click(bo, "mtg-window", "window.life"); w.click(bo, "mtg-window", "step.round"); eq(s.window, {show = "life", step = "round"})
  w.click(bo, "mtg-window", "step.nonsense"); eq(s.window.step, "round")
  w.click(bo, "mtg-console", "start"); eq(s.turn, nil) -- still only the host's
  local before = #getObjects()
  w.click(bo, "mtg-dice", "take.d6"); w.click(guest, "mtg-dice", "take.d6"); eq(#getObjects(), before + 1)
end)

-- The piles of shared cards

local function printed(name, layout, uses, kind)
  local card = {id = name:gsub("%W", ""), oracle_id = "o-" .. name, name = name, layout = layout or "token", type_line = kind or "Card", all_parts = {}}
  local front, back = name:match("^(.-) // (.+)$")
  if front then card.layout, card.card_faces = "double_faced_token", {{name = front, type_line = "Card"}, {name = back, type_line = "Card"}} end
  for i = 1, uses or 0 do card.all_parts[i] = {} end
  return card
end
local function named()
  local out = {printed("City's Blessing // Elemental")} -- Scryfall sends this along
  for _, name in ipairs({"City's Blessing", "Day // Night", "Dungeon of the Mad Mage", "Lost Mine of Phandelver", "Start Your Engines! // Max Speed",
    "The Monarch", "The Ring // The Ring Tempts You", "Tomb of Annihilation", "Undercity // The Initiative"}) do out[#out + 1] = printed(name) end
  return out
end
local function reply(w, cards, more)
  local question = table.remove(w.forPiles, 1)
  question.reply(cards and {response_code = 200, text = {data = cards, has_more = more ~= nil, next_page = more}} or {is_error = true})
  w.pass(0.5)
  return question.url
end
local function pileOf(key)
  local found = nil
  for _, o in ipairs(getObjects()) do if (o.memo or ""):match("^mtg%-pile:(%a+)") == key then eq(found, nil); found = o end end
  return found
end
local function loadPile(w, key, p) w.click(p or w.people[1], "mtg-piles", "load." .. key) end
local function fillPiles(w)
  for _, key in ipairs({"status", "dungeons", "emblems", "tokens"}) do loadPile(w, key) end
  reply(w, named()); reply(w, named())
  reply(w, {printed("Ajani Emblem"), printed("The Ring // The Ring Tempts You"), printed("Vraska Emblem")})
  reply(w, {printed("Axe", nil, 1), printed("Clue", nil, 5), printed("Treasure", nil, 9)})
end
local function inside(pile) -- nicknames from the top
  local out = {}
  for i, card in ipairs(pile.data.ContainedObjects) do out[#pile.data.ContainedObjects + 1 - i] = card.Nickname:match("^[^\n]+") end
  return out
end
local function count(pile, memo)
  local n = 0
  for _, card in ipairs(pile.data.ContainedObjects) do if card.Memo == memo then n = n + 1 end end
  return n
end

play("a pile loads only when someone clicks its place, and the others stay away", function(w)
  local _, bo = table2(w)
  local function nodes() return w.panel("mtg-piles").doc.nodes end
  w.pass(5); eq({#w.forPiles, nodes()["load.status"].props.label, nodes()["load.tokens"].props.label}, {0, "Click to load", "Click to load"})
  loadPile(w, "emblems", bo); loadPile(w, "emblems", bo)
  eq({#w.forPiles, nodes()["load.emblems"], nodes()["loading.emblems"].props.text}, {1, nil, "Loading…"})
  reply(w, {printed("Ajani Emblem")})
  eq({pileOf("emblems") ~= nil, pileOf("status"), pileOf("dungeons"), pileOf("tokens"), #w.forPiles}, {true, nil, nil, nil, 0})
  eq({nodes()["load.emblems"], nodes()["loading.emblems"], nodes()["load.status"] ~= nil}, {nil, nil, true})
  loadPile(w, "emblems"); loadPile(w, "nonsense"); eq(#w.forPiles, 0)
  loadPile(w, "status", w.person("Cy", "Grey")); eq(#w.forPiles, 0) -- only for those with a seat
  loadPile(w, "status"); loadPile(w, "tokens"); eq(#w.forPiles, 1) -- one question at a time
  reply(w, named()); eq({pileOf("status") ~= nil, pileOf("dungeons"), #w.forPiles}, {true, nil, 1})
end)

play("loaded piles come back from a save without asking Scryfall", function(w)
  table2(w)
  eq(#w.forPiles, 0); fillPiles(w); eq(#w.forPiles, 0)
  local status, dungeons = pileOf("status"), pileOf("dungeons")
  local top = inside(status)
  eq({#top, top[1], top[2], top[3], top[4], top[5], top[6], top[7]},
    {15, "The Monarch", "The Initiative", "Day", "City's Blessing", "Start Your Engines!", "The Ring", "City's Blessing"})
  eq({count(status, "status:one:TheMonarch"), count(status, "status:many:CitysBlessing")}, {1, 4})
  eq({#inside(dungeons), inside(dungeons)[1], dungeons.data.ContainedObjects[12].States}, {12, "Undercity"}) -- no second Initiative behind it
  eq({inside(pileOf("emblems"))[1], inside(pileOf("emblems"))[2], inside(pileOf("emblems"))[3]}, {"Vraska Emblem", "Ajani Emblem", "Vraska Emblem"})
  eq({inside(pileOf("tokens"))[1], inside(pileOf("tokens"))[2], inside(pileOf("tokens"))[3]}, {"Treasure", "Axe", "Clue"})
  local initiative = status.data.ContainedObjects[14]
  eq({initiative.Memo, initiative.States["2"].Nickname, initiative.States["2"].Memo}, {"status:one:UndercityTheInitiative", "Undercity\nCard", "status:one:UndercityTheInitiative"})
  eq({status.locked, MTG.Mover.looseObjects()[1]}, {false})
  local hub = MTG.Layout.compute(MTG.state()).hub
  local lx, lz = MTG.Layout.toLocal(hub, status.at.x, status.at.z)
  eq({lx > 6, lz > 0, lx < MTG.Layout.HUB.hw}, {true, true, true})
  local saved = onSave()
  w.jobs = {}; loadGlobal(); start(w, saved); w.pass(3)
  eq(#w.forPiles, 0); eq(pileOf("status") == status, true)
end)

play("a long answer comes in pages, and a pile that can't be had can be clicked again", function(w)
  local host, bo = table2(w)
  loadPile(w, "status", bo); reply(w, nil)
  eq({bo.heard[#bo.heard]:find("Game status", 1, true) ~= nil, #host.heard, pileOf("status")}, {true, 0})
  eq(w.panel("mtg-piles").doc.nodes["load.status"].props.label, "Click to load")
  loadPile(w, "emblems")
  reply(w, {printed("Ajani Emblem")}, "https://next.page/?include%3Aextras"); eq(#w.forPiles, 1)
  eq(reply(w, {printed("Vraska Emblem")}), "https://next.page/?include%3Aextras")
  eq(#MTG.state().piles.emblems, 2)
  loadPile(w, "status", bo); reply(w, named()); eq(pileOf("status") ~= nil, true)
end)

play("cards taken from a pile are refilled, but there is only one Monarch, and it can be put back", function(w)
  table2(w); fillPiles(w)
  local status = pileOf("status")
  local cards = status.data.ContainedObjects
  local function take(memo)
    for i = #cards, 1, -1 do if cards[i].Memo == memo then
      table.remove(cards, i)
      local card = w.object({type = "Card", Memo = memo, Transform = {posX = 0, posY = 1, posZ = 0, rotX = 0, rotY = 0, rotZ = 0, scaleX = 1.1, scaleZ = 1.1}})
      onObjectLeaveContainer(status, card); w.pass(0.5)
      return card
    end end
  end
  local monarch, blessing = take("status:one:TheMonarch"), take("status:many:CitysBlessing")
  eq({count(status, "status:one:TheMonarch"), count(status, "status:many:CitysBlessing")}, {0, 4})
  eq(monarch.scale.x, 1.4)
  eq(tryObjectEnterContainer(status, monarch), true)
  eq(tryObjectEnterContainer(status, blessing), false); w.pass(0.2); eq(blessing.gone, true) -- it has enough of them
  eq(monarch.gone, nil)
  local other, treasure = w.object({type = "Card", Memo = "x"}), w.object({type = "Card", Memo = "tokens:many:Treasure"})
  eq({tryObjectEnterContainer(status, other), tryObjectEnterContainer(status, treasure), tryObjectEnterContainer(status, pileOf("tokens"))}, {false, false, false})
  eq(tryObjectEnterContainer(w.object({type = "Deck"}), pileOf("tokens")), false)
  w.pass(0.2); eq({other.gone, treasure.gone}, {})
  -- someone deletes the whole pile while the Monarch is out: the next one has no Monarch
  status.destruct(); MTG.Board.sync(MTG.state())
  eq({count(pileOf("status"), "status:one:TheMonarch"), count(pileOf("status"), "status:one:DayNight")}, {0, 1})
end)

play("a pile that is moved goes back, a split one stays one, and a new game makes full ones", function(w)
  local host = table2(w); fillPiles(w)
  local status = pileOf("status")
  local x = status.at.x
  status.at = {x = 0, y = 1, z = 0}; onObjectDrop("Red", status); eq(status.at.x, x)
  local part = w.object({type = "Deck", Memo = status.memo, ContainedObjects = {}})
  MTG.Board.sync(MTG.state()); eq({part.memo, pileOf("status") == status}, {"", true})
  table.remove(status.data.ContainedObjects) -- the Monarch
  local monarch = w.object({type = "Card", Memo = "status:one:TheMonarch"})
  w.click(host, "mtg-settings", "newgame"); w.confirm(); w.pass(3)
  eq({monarch.gone, part.gone, status.gone}, {true, true, true})
  eq({inside(pileOf("status"))[1], #inside(pileOf("status")), #w.forPiles}, {"The Monarch", 15, 0})
end)

play("the piles follow the community board when a seat is added", function(w)
  local host = table2(w); fillPiles(w)
  w.click(host, "mtg-settings", "players.1"); w.pass(8)
  local hub = MTG.Layout.compute(MTG.state()).hub
  for key, side in pairs({status = -1, dungeons = 1}) do
    local lx = MTG.Layout.toLocal(hub, pileOf(key).at.x, pileOf(key).at.z)
    near(lx, (1152 + 200 + side * 100 - 789) / 50); eq({pileOf(key).turned.y, pileOf(key).locked}, {180, false})
  end
end)

play("the highlight pulses, settles on the seat color and follows the turn", function(w)
  local red = table2(w)
  local rings = {}
  for _, o in ipairs(getObjectsWithTag("mtg-ring")) do rings[o.memo] = o end
  w.click(red, "mtg-seat", "board")
  local nodes = w.panel("mtg-picker").doc.nodes
  eq(nodes["tab.ring"], nil)
  eq(nodes.ringcustom, nil)
  w.click(red, "mtg-picker", "ring.2")
  eq(MTG.state().seats.Red.ring, nil)
  w.click(red, "mtg-settings", "turn.Red")
  w.pass(0.1)
  eq(rings.Red.tint, "#ffe9a8")
  w.pass(2)
  eq(rings.Red.tint, MTG.SeatPanel.HEX.Red)
  eq(rings.Red.at.y > rings.Blue.at.y, true)
  w.click(red, "mtg-seat", "endturn")
  w.pass(1)
  eq(rings.Blue.at.y > rings.Red.at.y, true)
  eq(rings.Blue.tint, MTG.SeatPanel.HEX.Blue)
  eq(MTG.Board.seatObject("Red").doc.nodes.timer.props.text, "0:02")
end)

play("the graph gets a point each time a turn is passed", function(w)
  local host, bo = table2(w)
  w.click(host, "mtg-settings", "turn.Red")
  w.click(bo, "mtg-seat", "life", "1")
  w.click(host, "mtg-seat", "endturn"); w.click(bo, "mtg-seat", "endturn")
  local h = MTG.state().history
  eq({#h, h[1].life.Blue, h[2].life.Blue, h[2].by, h[3].last}, {3, 40, 39, "Red", true})
  w.click(host, "mtg-console", "graphs")
  eq(w.panel("mtg-window").doc.nodes["life.2"].props.text, "39")
  w.click(host, "mtg-settings", "newgame"); w.confirm(); w.pass(3); eq(#MTG.state().history, 0)
end)

play("the host sets whose turn it is", function(w)
  local host, bo = table2(w)
  w.click(bo, "mtg-console", "setturn"); eq(w.panel("mtg-settings").doc, nil)
  w.click(host, "mtg-console", "setturn")
  eq(w.panel("mtg-settings").doc.nodes["turn.Blue"].props.label, "Bo")
  w.click(host, "mtg-settings", "turn.Blue")
  eq({MTG.state().turn, w.panel("mtg-settings").doc}, {"Blue"})
  eq(MTG.context().places, {Red = 1, Blue = 0})
end)

play("left click adds mana, right click takes it away, on your own board only", function(w)
  local host, bo = table2(w)
  local mana = MTG.state().seats.Red.mana
  w.click(host, "mtg-mana", "mana.G", 0); w.click(host, "mtg-mana", "mana.G.n", 0); eq(mana.G, 2)
  w.click(host, "mtg-mana", "mana.G", 1); eq(mana.G, 1)
  w.click(host, "mtg-mana", "mana.G", 2); eq(mana.G, 1) -- the middle button
  onPanelAction({object = MTG.Board.sideObject("mana", "Red"), actor = "Blue", steam = bo.steam_id, host = false, id = "mana.G", value = 0})
  eq(mana.G, 1); eq(#bo.heard, 1)
end)

-- What each seat's next dice from a cannon show, in turn. Returns how many each has fired, and the last die of each.
local function rollsOf(values)
  local spawn, fired, last = spawnObjectData, {}, {}
  function spawnObjectData(a)
    local o = spawn(a)
    if o.hasTag("cannon-shot") then
      fired[o.memo] = (fired[o.memo] or 0) + 1
      last[o.memo] = o
      o.value = (values[o.memo] or {})[fired[o.memo]]
    end
    return o
  end
  return fired, last
end
local function startLabel(w) return w.panel("mtg-console").doc.nodes.start.props.label end

play("Start fires a d20 from every seated player's cannon, and the highest goes first", function(w)
  local host, bo = table2(w)
  MTG.State.addSeat(MTG.state()) -- an empty seat doesn't roll
  MTG.state().seats.Blue.die, MTG.state().seats.Blue.dice = "d6", 3 -- their own choice of dice stays out of it
  local fired, last = rollsOf({Red = {7}, Blue = {12}})
  w.click(host, "mtg-console", "start"); w.pass(0.3)
  eq({MTG.state().turn, startLabel(w)}, {nil, "Rolling"})
  w.click(host, "mtg-console", "start") -- pressing again changes nothing
  w.pass(3)
  eq(fired, {Red = 1, Blue = 1}); eq(last.Blue.data.Name, "Die_20")
  eq({MTG.state().turn, MTG.state().starter}, {"Blue", "Blue"})
  eq({MTG.state().seats.Blue.die, MTG.state().seats.Blue.dice}, {"d6", 3})
  eq(bo.heard[#bo.heard], "Bo goes first with 12.")
  w.click(host, "mtg-console", "start"); w.click(host, "mtg-console", "start"); w.pass(3) -- Start cannot run again during a game
  eq(fired, {Red = 1, Blue = 1}); eq(MTG.state().turn, "Blue")
end)

play("the dice go by themselves once someone has won the roll, except those taken or not from a cannon", function(w)
  local host = table2(w)
  local x, z = MTG.Layout.target(MTG.state(), "Red")
  local added = w.object({type = "Dice", x = x, z = z})
  local _, last = rollsOf({Red = {7, 3}, Blue = {7, 12}})
  w.click(host, "mtg-console", "start")
  for _ = 1, 200 do if MTG.state().turn then break end w.pass(0.1) end
  eq({MTG.state().turn, last.Red.gone, last.Blue.gone}, {"Blue", nil, nil}) -- time to see them
  w.pass(2)
  eq({last.Red.gone, last.Blue.gone, added.gone}, {true, true, nil})
end)

play("a die picked up, or fired, just after the roll is won stays", function(w)
  local host, bo = table2(w)
  local _, last = rollsOf({Red = {7}, Blue = {12}})
  w.click(host, "mtg-console", "start")
  for _ = 1, 200 do if MTG.state().turn then break end w.pass(0.1) end
  local rolled = last.Red
  onObjectPickUp("Red", rolled)
  w.click(bo, "mtg-seat", "fire"); w.pass(4)
  eq({rolled.gone, last.Blue.gone}, {nil, nil})
end)

play("the winner keeps the turn when someone else is first in turn order", function(w)
  local host = table2(w)
  -- As TTS does: switched on without a colour, it gives the first in order the turn, and it reports every change.
  local real = {enable = false, turn_color = ""}
  local function report(colour)
    real.turn_color = colour
    Wait.frames(function() onPlayerTurn(Player[colour]) end, 1)
  end
  Turns = setmetatable({}, {__index = real, __newindex = function(_, k, v)
    local was = real[k]
    if k == "turn_color" and real.enable and v ~= was then return report(v) end
    real[k] = v
    if k == "enable" and v and not was then report(real.turn_color ~= "" and real.turn_color or real.order[1]) end
    if k == "enable" and not v then real.turn_color = "" end
  end})
  rollsOf({Red = {2}, Blue = {19}})
  w.click(host, "mtg-console", "start"); w.pass(5)
  local s = MTG.state()
  eq({s.order[1], s.turn, real.turn_color, s.round}, {"Red", "Blue", "Blue", 1})
  eq({s.seats.Red.turns, s.seats.Blue.turns}, {0, 0})
end)

play("only those tied for the highest roll again, until one is ahead", function(w)
  local host = w.person("Host", "Red", true); w.person("Bo", "Blue")
  start(w); w.pass(1); MTG.State.addSeat(MTG.state()); w.person("Cy", "White"); w.pass(1)
  local fired = rollsOf({Red = {18, 4, 9}, Blue = {5}, White = {18, 4, 11}})
  w.click(host, "mtg-console", "start"); w.pass(20)
  eq(fired, {Red = 3, Blue = 1, White = 3}); eq(MTG.state().turn, "White")
  local ties = 0
  for _, m in ipairs(host.heard) do if m:find("tied", 1, true) then ties = ties + 1 end end
  eq(ties, 2)
end)

play("a die taken before it is read is rolled again", function(w)
  local host = table2(w)
  local fired, last = rollsOf({Red = {20, 2}, Blue = {10}})
  w.click(host, "mtg-console", "start"); w.pass(0.3); last.Red.destruct(); w.pass(6)
  eq(fired, {Red = 2, Blue = 1}); eq(MTG.state().turn, "Blue")
end)

play("someone who leaves during the roll can't win it, and it stops when nobody is left", function(w)
  local host, bo = table2(w)
  rollsOf({Red = {3, 3}, Blue = {19, 19}})
  w.click(host, "mtg-console", "start"); w.pass(0.3); bo.changeColor("Grey"); w.pass(5)
  eq(MTG.state().turn, "Red")
  MTG.State.newGame(MTG.state())
  w.click(host, "mtg-console", "start"); w.pass(0.3); host.changeColor("Grey"); w.pass(5)
  eq({MTG.state().turn, startLabel(w)}, {nil, "Start"})
end)

play("Set turn and New game call the roll off, and cannons can't be fired during it", function(w)
  local host, bo = table2(w)
  local fired = rollsOf({Red = {20, 20, 20}, Blue = {1, 1, 1}})
  w.click(host, "mtg-console", "start"); w.pass(0.3)
  w.click(bo, "mtg-seat", "fire"); w.pass(0.1); eq(fired, {Red = 1, Blue = 1})
  w.click(host, "mtg-console", "setturn"); w.click(host, "mtg-settings", "turn.Blue"); w.pass(5)
  eq(MTG.state().turn, "Blue")
  w.click(host, "mtg-settings", "newgame"); w.confirm(); w.pass(3)
  w.click(host, "mtg-console", "start"); w.pass(0.3)
  w.click(host, "mtg-settings", "newgame"); w.confirm(); w.pass(5)
  eq({MTG.state().turn, startLabel(w)}, {nil, "Start"})
end)

play("New game takes away everything that wasn't on the table at first, and nothing else", function(w)
  local host = table2(w)
  local function ours() local n = 0; for _, o in ipairs(getObjects()) do if o.type == "Hand" or o.getTags()[1] and o.getTags()[1]:sub(1, 4) == "mtg-" then n = n + 1 end end return n end
  local before = ours()
  eq(#getObjects(), before)
  local pose = MTG.Layout.compute(MTG.state()).seats.Red
  local marker = w.object({Tags = {MTG.Marker.TAG}, x = pose.x, z = pose.z})
  local taken = getObjectsWithTag("mtg-stock")[1]
  onObjectPickUp("Red", taken); w.pass(1) -- another takes its place
  local things = {marker, taken, w.object({type = "Card", x = pose.x, z = pose.z}), w.object({type = "Deck", x = pose.x, z = pose.z}),
    w.object({type = "Dice", x = 0, z = 0}), w.object({type = "Bag", Tags = {"removed-seat"}, x = 70, z = 0})}
  local inHand = w.object({type = "Card"})
  local players = Player
  Player = setmetatable({getPlayers = players.getPlayers}, {__index = function(_, colour)
    local p = players[colour]
    return setmetatable({getHandObjects = function() return colour == "Red" and not inHand.gone and {inHand} or {} end}, {__index = p})
  end})
  MTG.state().seats.Red.life = 12
  local stored, store = nil, storeRewindState -- the rewind point must come before anything is gone
  function storeRewindState(done, ...) stored = not marker.gone and MTG.state().seats.Red.life; return store(done, ...) end
  w.click(host, "mtg-settings", "newgame")
  w.pass(1); eq(marker.gone, nil) -- not before the host says yes
  w.confirm(); w.pass(3)
  for _, o in ipairs(things) do eq(o.gone, true) end
  eq({inHand.gone, stored, MTG.state().seats.Red.life}, {true, 12, 40})
  eq({#getObjects(), #getObjectsWithTag("mtg-stock")}, {before, 30})
end)

play("New game stops an import that is under way", function(w)
  local host = table2(w)
  local stopped, cancel = {}, MTG.Importer.cancel
  MTG.Importer.cancel = function(colour) stopped[colour] = true; cancel(colour) end
  w.click(host, "mtg-settings", "newgame"); w.confirm(); w.pass(3)
  eq(stopped, {Red = true, Blue = true})
end)

play("End turn counts turns and rounds, and Set turn doesn't", function(w)
  local host, bo = table2(w)
  rollsOf({Red = {15}, Blue = {3}})
  w.click(host, "mtg-console", "start"); w.pass(3); eq(MTG.state().turn, "Red")
  w.click(host, "mtg-seat", "endturn"); eq(MTG.state().round, 1)
  w.click(bo, "mtg-seat", "endturn"); eq(MTG.state().round, 2)
  eq(w.panel("mtg-console").doc.nodes.round.props.text, "Board turn 2")
  w.click(host, "mtg-console", "setturn"); w.click(host, "mtg-settings", "turn.Blue")
  eq({MTG.state().round, MTG.state().seats.Blue.turns, MTG.state().seats.Red.turns}, {1, 0, 1})
end)

play("players are looked up on Steam once, and a refusal changes nothing", function(w)
  local host = w.person("Host", "Red", true)
  host.steam_id = "123"
  start(w); w.pass(2)
  eq({#w.looked, w.looked[1].url}, {1, "https://steamcommunity.com/profiles/123/?xml=1"})
  w.looked[1].reply({is_error = true}); w.pass(1)
  eq(MTG.context().pictures, {})
  host.changeColor("Blue"); w.pass(1); eq(#w.looked, 1)
  local bo = w.person("Bo", "Red"); bo.steam_id = "456"
  onPlayerConnect(bo); w.pass(1)
  w.looked[2].reply({text = "<avatarFull><![CDATA[https://avatars.akamai.steamstatic.com/ab12_full.jpg]]></avatarFull>"})
  eq(MTG.context().pictures.Red, "https://avatars.akamai.steamstatic.com/ab12_full.jpg")
end)

play("the old light is replaced, the host's own is kept", function(w)
  start(w); eq({w.lit, Lighting.ambient_type}, {true, 2})
  w.lit = nil; w.jobs = {}; loadGlobal(); start(w, ""); eq(w.lit, nil)
end)

-- Free Aim and Chaos Aim

local function ghosts() return #getObjectsWithTag("mtg-ghost") end
local function cannonTab(w, p, tab) w.click(p, "mtg-seat", "cannon"); w.click(p, "mtg-cannonwin", "aimtab." .. tab) end

play("the cannon sends each person only what changed, in one edit", function(w)
  local host = table2(w)
  w.click(host, "mtg-seat", "cannon")
  eq({w.seen["Red.aimtitle.text"], w.seen["Red.aimn.text"], w.seen["Red.aimlive.label"]}, {"Dice cannon · Red", "× 1", "Start aiming"})
  local lit = w.seen["Red.aimtab.dice.background"]
  eq(lit ~= nil and lit ~= w.seen["Red.aimtab.free.background"], true)
  w.edits, w.sets = 0, 0
  w.click(host, "mtg-cannonwin", "aimdie.d6"); w.click(host, "mtg-cannonwin", "aimdice.1")
  eq({w.edits, w.sets, w.seen["Red.aimn.text"], w.seen["Red.aimdie.d6.background"]}, {2, 0, "× 2", lit})
  w.edits = 0; MTG.refresh(); eq(w.edits, 0)
end)
local function takeAim(w, p, kind)
  cannonTab(w, p, "free"); w.click(p, "mtg-cannonwin", "aimshot." .. kind); w.click(p, "mtg-cannonwin", "aimlive")
end
local function aimAt(w, p, x, z, button)
  p.pointer = {x = x, y = 1, z = z}
  w.click(p, "mtg-aimlayer", "aimat", button or 0, "pointer-down")
end

play("Free Aim shoots where the pointer is, and it is gone 4 seconds after landing", function(w)
  local host = table2(w)
  local x, z = MTG.Layout.target(MTG.state(), "Blue")
  takeAim(w, host, "sheep"); aimAt(w, host, x, z); w.pass(1.5)
  local o = getObjectsWithTag("mtg-ghost")[1]
  near(o.at.x, x, 0.5); near(o.at.z, z, 0.5); eq({o.locked, o.interactable}, {true, false})
  w.pass(2); eq(ghosts(), 1)
  w.pass(2); eq(ghosts(), 0)
end)

play("every kind of shot lands on the spot, lies there for 3 seconds and goes", function(w)
  local host = table2(w)
  local x, z = MTG.Layout.target(MTG.state(), "Red")
  takeAim(w, host, "slime")
  for _, kind in ipairs(MTG.FreeAim.KINDS) do
    w.click(host, "mtg-cannonwin", "aimshot." .. kind)
    aimAt(w, host, x, z); w.pass(3.8)
    eq(ghosts(), 1)
    local o = getObjectsWithTag("mtg-ghost")[1]
    near(o.at.x, x, 1.5); near(o.at.z, z, 1.5); near(o.at.y, 1, 1.2) -- one that rolled stands on its head: its foot is in the air
    w.pass(2); eq(ghosts(), 0)
  end
end)

play("at most twelve of a player's shots lie there, and four a second", function(w)
  local host = table2(w)
  takeAim(w, host, "rock")
  for _ = 1, 5 do aimAt(w, host, 20, -10) end
  w.pass(0.25); eq(ghosts(), 1)
  local most = 0
  for _ = 1, 24 do aimAt(w, host, 20, -10); w.pass(0.25); most = math.max(most, ghosts()) end
  eq(most, 12)
end)

play("a pointer off the table or nowhere does no harm", function(w)
  local host = table2(w)
  takeAim(w, host, "cat")
  w.click(host, "mtg-aimlayer", "aimat", 0, "pointer-down"); w.pass(0.5); eq(ghosts(), 0)
  aimAt(w, host, 1000, 0); w.pass(2)
  local x, z = MTG.Layout.onto(MTG.Layout.compute(MTG.state()), 1000, 0)
  local o = getObjectsWithTag("mtg-ghost")[1]
  near(o.at.x, x, 0.5); near(o.at.z, z, 0.5)
end)

play("aiming ends with Stop, another tab, Close and leaving the seat, and a right click doesn't shoot", function(w)
  local host = table2(w)
  local ends = {
    function() w.click(host, "mtg-aimlayer", "aimstop") end,
    function() w.click(host, "mtg-cannonwin", "aimlive") end,
    function() w.click(host, "mtg-cannonwin", "aimtab.dice") end,
    function() w.click(host, "mtg-cannonwin", "aimclose") end,
    function() host.changeColor("Grey"); w.pass(0.5) end,
  }
  for _, stop in ipairs(ends) do
    takeAim(w, host, "dog"); eq(w.panel("mtg-aimlayer").doc ~= nil, true)
    aimAt(w, host, 20, -10, 1); w.pass(0.5); eq(ghosts(), 0)
    stop(); eq(w.panel("mtg-aimlayer").doc, nil)
    aimAt(w, host, 20, -10); w.pass(0.5); eq(ghosts(), 0)
  end
end)

play("only those who are aiming have the layer, and the window is drawn over it", function(w)
  local host, bo = table2(w)
  cannonTab(w, bo, "free")
  local order, window, layer = {}, w.panel("mtg-cannonwin"), w.panel("mtg-aimlayer")
  for name, o in pairs({window = window, layer = layer}) do
    local set = o.VisualUI.setDocument
    o.VisualUI.setDocument = function(d, ...) if d ~= "" then order[#order + 1] = name end return set(d, ...) end
  end
  takeAim(w, host, "arrow")
  eq(layer.doc.nodes.root.props.visibleTo, "Red")
  eq({order[#order - 1], order[#order]}, {"layer", "window"})
end)

play("Clear mine, New game and loading take shots away, and Clear dice leaves them", function(w)
  local host, bo = table2(w)
  takeAim(w, host, "paper"); takeAim(w, bo, "paper")
  local function both() w.pass(0.3); aimAt(w, host, 20, -10); aimAt(w, bo, 20, -10); w.pass(1.2); eq(ghosts(), 2) end
  both(); w.click(host, "mtg-cannonwin", "aimclearmine"); eq(ghosts(), 1)
  w.click(host, "mtg-cannonwin", "aimfire"); w.pass(1.2)
  eq(#getObjectsWithTag("cannon-shot"), 1)
  for _, d in ipairs(getObjectsWithTag("cannon-shot")) do local x, z = MTG.Layout.target(MTG.state(), "Red"); d.setPosition({x, 1, z}) end
  w.click(host, "mtg-cannonwin", "aimclear")
  eq({#getObjectsWithTag("cannon-shot"), ghosts()}, {0, 1})
  w.pass(5); both()
  w.click(host, "mtg-settings", "newgame"); w.confirm(); w.pass(1); eq(ghosts(), 0)
  w.pass(5); both()
  local saved = onSave()
  w.jobs = {}; loadGlobal(); start(w, saved); eq(ghosts(), 0)
end)

play("the cannon turns to where it shoots, and back", function(w)
  local host = table2(w)
  local model, cannon = MTG.Board.sideObject("cannon", "Red"), MTG.Layout.cannon(MTG.state(), "Red")
  takeAim(w, host, "rock"); aimAt(w, host, cannon.x - 5, cannon.z); w.pass(0.4)
  near(model.turned.y, 270)
  w.pass(2.5); near(model.turned.y, cannon.yaw)
end)

local function doom(w, p, target, kind)
  cannonTab(w, p, "chaos")
  if target then w.click(p, "mtg-cannonwin", "aimtarget." .. target .. "." .. p.color) end
  w.click(p, "mtg-cannonwin", "aimchaos." .. kind)
end
local function cardOn(w, colour, lx, lz)
  local x, z = MTG.Layout.toWorld(MTG.Layout.compute(MTG.state()).seats[colour], lx, lz)
  return w.object({type = "Card", x = x, z = z})
end
local function doomed() return #getObjectsWithTag("mtg-doomed") end

for kind, seconds in pairs({orb = 8, nuke = 14}) do
  play("the " .. kind .. " empties the target's board and nothing else", function(w)
    local host, bo = table2(w)
    local side = MTG.Layout.SIDE_X
    local gone = {cardOn(w, "Blue", 0, 0), cardOn(w, "Blue", side, 0), cardOn(w, "Blue", -side, 0), cardOn(w, "Blue", 2, -5)}
    gone[4].type = "Dice"
    local x, z = MTG.Layout.target(MTG.state(), "Blue")
    gone[5] = w.object({type = "Deck", x = x, z = z}) -- exactly where it lands
    local mine, edge, held = cardOn(w, "Red", 0, 0), cardOn(w, "Blue", MTG.Layout.HALF + 0.1, 0), cardOn(w, "Blue", 2, 2)
    held.held_by_color = "Blue"; bo.held = {held} -- holding a card doesn't hold up the shot
    MTG.state().seats.Blue.life = 7
    doom(w, host, "Blue", kind); w.pass(seconds)
    for _, o in ipairs(gone) do eq(o.gone, true) end
    for _, o in ipairs({mine, edge, held}) do eq({o.gone, o.locked}, {}) end
    eq({MTG.state().seats.Blue.life, MTG.Board.seatObject("Blue") ~= nil, MTG.Board.sideObject("cannon", "Blue") ~= nil}, {7, true, true})
    eq({ghosts(), doomed(), w.panel("mtg-alarm").doc}, {0, 0, nil})
    eq(bo.heard[1]:find(kind == "orb" and "Host fires a dark orb at Bo!" or "Host launches a nuke at Bo!", 1, true) ~= nil, true)
  end)
end

play("a rewind point is saved before a Chaos shot does anything", function(w)
  local host = table2(w)
  local card, stored, store = cardOn(w, "Blue", 0, 0), 0, storeRewindState
  storeRewindState = function(...) stored = stored + 1; return store(...) end
  w.storeDelay = 1
  doom(w, host, "Blue", "orb"); w.pass(0.5)
  eq({stored, ghosts(), card.gone}, {1, 0, nil})
  w.pass(8); eq({stored, card.gone}, {1, true})
end)

play("the nuke counts down from 5 to 1 on everyone's screen, the orb doesn't", function(w)
  local host = table2(w)
  local seen, alarm = {}, w.panel("mtg-alarm")
  local function watch()
    for _ = 1, 280 do
      w.pass(0.05)
      local n = alarm.doc and alarm.doc.nodes.count.props.text
      if n then
        eq(alarm.doc.nodes.root.props.visibleTo, nil)
        if seen[#seen] ~= n then seen[#seen + 1] = n end
      end
    end
  end
  doom(w, host, "Blue", "nuke"); watch()
  eq(seen, {"5", "4", "3", "2", "1"}); eq(alarm.doc, nil)
  seen = {}
  doom(w, host, "Blue", "orb"); watch(); eq(seen, {})
end)

play("one Chaos shot at a time, and none without a target or at your own seat", function(w)
  local host, bo = table2(w)
  doom(w, host, nil, "orb"); w.pass(1); eq({ghosts(), host.heard[1]}, {0, "Choose a target first."})
  w.click(host, "mtg-cannonwin", "aimtarget.Red.Red"); w.click(host, "mtg-cannonwin", "aimchaos.orb"); w.pass(1); eq(ghosts(), 0)
  local mine = cardOn(w, "Red", 0, 0)
  doom(w, host, "Blue", "orb"); w.pass(1)
  bo.heard = {}
  doom(w, bo, "Red", "nuke"); w.pass(12)
  eq({bo.heard[1], mine.gone}, {"Wait until the last shot is over.", nil})
end)

play("no Chaos shot during the roll for who goes first or while the table changes", function(w)
  local host = table2(w)
  local theirs = cardOn(w, "Blue", 0, 0)
  w.storeDelay = 1
  w.click(host, "mtg-settings", "players.1"); w.pass(0.3)
  host.heard = {}
  doom(w, host, "Blue", "orb"); w.pass(10)
  eq({host.heard[1], theirs.gone}, {"Wait a moment, then try again.", nil})
  w.storeDelay = 0
  w.click(host, "mtg-console", "start"); host.heard = {}
  doom(w, host, "Blue", "orb"); w.pass(1)
  eq({host.heard[1], theirs.gone}, {"Wait until the cannons have rolled for who goes first.", nil})
end)

play("a change of seats, or New game, waits until the Chaos shot is over", function(w)
  local host = table2(w)
  local theirs, mine = cardOn(w, "Blue", 0, 0), cardOn(w, "Red", 0, 0)
  doom(w, host, "Blue", "orb"); w.pass(1)
  w.click(host, "mtg-settings", "players.1"); w.pass(1); eq(seats(), 2)
  w.click(host, "mtg-settings", "newgame"); w.confirm(); w.pass(0.5); eq(mine.gone, nil)
  w.pass(20); eq({seats(), theirs.gone, mine.gone, ghosts()}, {3, true, true, 0})
end)

play("the target may leave during a Chaos shot", function(w)
  local host, bo = table2(w)
  local theirs = cardOn(w, "Blue", 0, 0)
  doom(w, host, "Blue", "nuke"); w.pass(2)
  table.remove(w.people); bo.color = "Grey"; onPlayerDisconnect(bo)
  w.pass(14); eq({theirs.gone, ghosts(), doomed()}, {true, 0, 0})
end)

play("a save in the middle of a Chaos shot loads clean", function(w)
  local host = table2(w)
  for i = 1, 6 do cardOn(w, "Blue", i, 0) end
  local mine = cardOn(w, "Red", 0, 0)
  doom(w, host, "Blue", "orb")
  for _ = 1, 100 do w.pass(0.05); if doomed() > 0 then break end end
  w.pass(0.3); eq(doomed() > 0 and ghosts() > 0, true)
  local saved = onSave()
  w.jobs = {}; loadGlobal(); start(w, saved)
  eq({doomed(), ghosts(), mine.gone}, {0, 0, nil})
end)

play("a Chaos shot that goes wrong lets go of the table", function(w)
  local host = table2(w)
  local card = cardOn(w, "Blue", 5, 0)
  card.setPosition = function() error("no") end
  doom(w, host, "Blue", "orb"); w.pass(8)
  eq({card.gone, ghosts(), doomed()}, {true, 0, 0})
  w.click(host, "mtg-settings", "players.1"); w.pass(5); eq(seats(), 3)
end)

play("the table is free again after 30 seconds, whatever happens", function(w)
  table2(w)
  local ends = 0
  eq(MTG.Mover.alone(function() end, function() ends = ends + 1 end), true)
  w.pass(1); eq(MTG.Mover.alone(function() end), false)
  w.pass(31); eq(ends, 1)
  eq(MTG.Mover.alone(function(release) release(); release() end, function() ends = ends + 1 end), true)
  w.pass(32); eq(ends, 2)
end)

play("a ghost stays under the floor until its model has loaded, which brings a new collider", function(w)
  local host = table2(w)
  local spawn = spawnObjectData
  spawnObjectData = function(a)
    local o = spawn(a)
    local function collider(name)
      local c = {name = name, on = true}
      function c.set(_, on) c.on = on end
      return c
    end
    local now = collider("BoxCollider")
    o.loading_custom, o.at.y = true, a.data.Transform.posY
    o.getComponentsInChildren = function() return {now} end
    o.solid = function() return now.on end
    Wait.time(function() o.loading_custom, now = false, collider("MeshCollider") end, 0.4)
    return o
  end
  takeAim(w, host, "sheep"); aimAt(w, host, 20, -10)
  local seen = false
  for _ = 1, 60 do
    w.pass(0.05)
    for _, o in ipairs(getObjectsWithTag("mtg-ghost")) do
      if o.at.y > 0 then seen = true; eq(o.solid(), false) end
    end
  end
  eq(seen, true)
end)

play("without a rewind point no Chaos shot is fired, and the table is free again", function(w)
  local host = table2(w)
  local card, store, late = cardOn(w, "Blue", 0, 0), storeRewindState, nil
  storeRewindState = function(done) late = done end
  doom(w, host, "Blue", "orb"); host.heard = {}; w.pass(20)
  eq({card.gone, ghosts(), host.heard[1]}, {nil, 0, "TTS didn't save a rewind point, so nothing was fired. Try again."})
  late(); w.pass(10); eq(card.gone, nil) -- an answer after that is too late
  storeRewindState = store
  doom(w, host, "Blue", "orb"); w.pass(10); eq(card.gone, true)
end)

play("the fireball twists and flickers in flight before leaving a scorch mark", function(w)
  local host = table2(w)
  takeAim(w, host, "fireball"); aimAt(w, host, 20, -10); w.pass(0.3)
  local ball = getObjectsWithTag("mtg-ghost")[1]
  local url = MTG.Board.BASE .. "mesh/arcane/"
  eq(ball.data.CustomMesh.MeshURL, url .. "fireball-v2.obj")
  eq(ball.data.CustomMesh.DiffuseURL, url .. "fireball-v2.png")
  local roll, length = ball.turned.z, ball.scale.z
  w.pass(0.2)
  eq(ball.turned.z ~= roll and ball.scale.z ~= length, true)
  w.pass(1)
  eq(getObjectsWithTag("mtg-ghost")[1].data.CustomMesh.MeshURL, url .. "scorch.obj")
  w.pass(5); eq(ghosts(), 0)
end)

play("a mark that loads while its shot is fading doesn't stay", function(w)
  local host = table2(w)
  local spawn = spawnObjectData
  spawnObjectData = function(a)
    local o = spawn(a)
    if a.data.CustomMesh.MeshURL:find("splat", 1, true) then
      o.loading_custom = true
      Wait.time(function() o.loading_custom = false end, 3.2)
    end
    return o
  end
  takeAim(w, host, "slime"); aimAt(w, host, 20, -10); w.pass(3.5); eq(ghosts(), 2)
  w.pass(10); eq(ghosts(), 0)
end)

play("loading lets TTS save rewind points again, in case Rewind was used during a shot", function(w)
  local host = table2(w)
  local allowed = 0
  doom(w, host, "Blue", "nuke"); w.pass(3)
  local saved = onSave()
  w.jobs = {}; loadGlobal()
  allowRewindStore = function() allowed = allowed + 1 end
  start(w, saved); eq(allowed, 1)
end)

-- Cards with controls

local HERO = {id = "hero", oracle = "o-hero", name = "Hero", kind = "creature", power = "3", toughness = "4", parts = {}}
-- Puts a card on this seat's mat, as an import does.
local function lay(w, seat, facts, dx, down)
  local pose = MTG.Layout.compute(MTG.state()).seats[seat]
  local o = spawnObjectData({data = MTG.Cards.pile({{name = facts.name, front = "f", facts = facts}}, "",
    {x = pose.x + (dx or 0), y = 1.3, z = pose.z + 5, yaw = (pose.yaw + 180) % 360, down = down})})
  w.pass(0.6)
  return o
end
local function shows(o, id) local n = o.doc and (o.doc.nodes[id .. ".t"] or o.doc.nodes[id]); return n and (n.props.text or n.props.label) end
local function press(p, o, id, button)
  onCardAction({object = o, actor = p.color, steam = p.steam_id, host = p.host, id = id, event = button and "pointer-down" or "activate", value = button})
end
local function side(o) local n = o.doc.nodes.side; return n.props.visible and n.props.visibleTo or "" end
local function two(w)
  local red, blue = w.person("Host", "Red", true), w.person("Bo", "Blue")
  start(w)
  return red, blue
end

play("plus one on your own card changes its number, and is kept in the card", function(w)
  local red = two(w)
  local o = lay(w, "Red", HERO)
  eq(shows(o, "corner"), "3/4")
  press(red, o, "boost.up")
  eq({shows(o, "corner"), shows(o, "pill"), o.saved.x.p, o.saved.facts.name}, {"4/5", "+1 / +1", 1, "Hero"})
  press(red, o, "boost.down"); eq({shows(o, "corner"), shows(o, "pill")}, {"3/4"})
end)

play("nobody else can press a card's buttons, but the host can", function(w)
  local red, blue = two(w)
  local hers, his = lay(w, "Red", HERO), lay(w, "Blue", HERO)
  press(blue, hers, "boost.up"); eq(shows(hers, "corner"), "3/4"); eq(blue.heard[#blue.heard], "Only Red or the host can change that.")
  press(red, his, "boost.up"); eq(shows(his, "corner"), "4/5")
  onObjectHover("Blue", hers); eq(side(hers), ""); onObjectHover("Red", hers); eq(side(hers), "Red")
end)

play("a face-down card and a card in a hand show nothing, and one turned up does", function(w)
  local red = two(w)
  local o = lay(w, "Red", HERO, 0, true)
  eq(o.doc, nil)
  o.is_face_down = false; onObjectRotate(o, 180, 0, "Red"); w.pass(0.6)
  eq(shows(o, "corner"), "3/4")
  press(red, o, "boost.up")
  o.zones = {{type = "Hand"}}; onObjectEnterZone(o.zones[1], o)
  eq({o.doc, o.saved.x}, {}) -- hidden at once, and what was added is gone
  o.zones = {}; o.held_by_color = "Red"; w.pass(2); eq(o.doc, nil) -- not while it is being carried out of the hand
  o.held_by_color = nil; onObjectDrop("Red", o); w.pass(0.6); eq(shows(o, "corner"), "3/4")
end)

play("a card on its way to a hand shows nothing", function(w)
  two(w)
  local o = spawnObjectData({data = MTG.Cards.pile({{name = "Hero", front = "f", facts = HERO}}, "", {x = 0, y = 3, z = 0, yaw = 180})})
  o.resting = false; w.pass(2); eq(o.doc, nil)
  o.resting = true; w.pass(1); eq(shows(o, "corner"), "3/4")
end)

play("the buttons stay while the pointer goes from the card to a button, and close after it leaves", function(w)
  local red = two(w)
  local o = lay(w, "Red", HERO)
  local p = o.getPosition()
  red.pointer = p; onObjectHover("Red", o); eq(side(o), "Red")
  onObjectHover("Red", nil); red.pointer = {x = p.x + 3, y = 1, z = p.z + 1}; w.pass(2); eq(side(o), "Red")
  red.pointer = {x = p.x + 9, y = 1, z = p.z}; w.pass(0.2); eq(side(o), "Red")
  w.pass(0.6); eq(side(o), "")
end)

play("a card beside it doesn't take over while the pointer crosses it on the way to a button", function(w)
  local red = two(w)
  local o, beside = lay(w, "Red", HERO), lay(w, "Red", HERO, 3)
  local p = o.getPosition()
  red.pointer = p; onObjectHover("Red", o)
  red.pointer = {x = p.x + 1.8, y = 1, z = p.z}; onObjectHover("Red", beside); w.pass(0.1); eq({side(o), side(beside)}, {"Red", ""})
  onObjectHover("Red", nil); w.pass(1); eq({side(o), side(beside)}, {"Red", ""}) -- on the button by now
  red.pointer = beside.getPosition(); onObjectHover("Red", beside); w.pass(0.5); eq({side(o), side(beside)}, {"", "Red"})
end)

play("what was added goes when the card goes to a deck or the graveyard", function(w)
  local red = two(w)
  local o, under = lay(w, "Red", HERO), lay(w, "Red", HERO, 6)
  press(red, o, "boost.up"); tryObjectEnterContainer(under, o); eq({o.saved.x, o.doc}, {})
  local other = lay(w, "Red", HERO, -6)
  press(red, other, "boost.up")
  onObjectLeaveContainer({getObjects = function() return {} end, memo = "", hasTag = function() return false end}, other); eq(other.saved.x, nil)
  press(red, under, "boost.up")
  local pose, spot = MTG.Layout.compute(MTG.state()).seats.Red, MTG.SeatPanel.SPOTS.grave
  local x, z = MTG.Layout.toWorld(pose, spot.lx, spot.lz)
  under.setPosition({x, 1, z}); onObjectDrop("Red", under); w.pass(0.6)
  eq({under.saved.x, shows(under, "corner")}, {nil, "3/4"})
end)

play("a card that isn't let into a deck keeps what was added", function(w)
  local red = two(w)
  local o = lay(w, "Red", HERO)
  press(red, o, "boost.up")
  eq(tryObjectEnterContainer({type = "Deck", memo = "mtg-pile:tokens:1", getObjects = function() return {} end, guid = "x"}, o), false)
  eq(shows(o, "corner"), "4/5")
end)

play("a card without data is left alone", function(w)
  local red = two(w)
  local o = w.object({type = "Card", x = 0, z = 0})
  onObjectSpawn(o); onObjectHover("Red", o); onObjectRotate(o, 180, 0, "Red"); onObjectDrop("Red", o); w.pass(1)
  eq(o.doc, nil)
  onCardReady({card = w.object({Name = "Card", LuaScriptState = ""})}); press(red, o, "boost.up"); w.pass(1)
end)

play("flipping a two-sided card keeps its counters and shows the other side's numbers", function(w)
  local red = two(w)
  local front = lay(w, "Red", HERO)
  press(red, front, "boost.up")
  local back = w.object(MTG.Cards.pile({{name = "Back", front = "b", facts = {name = "Back", kind = "creature", power = "6", toughness = "6"}}}, "", {x = front.at.x, y = 1, z = front.at.z, yaw = 180}))
  front.gone = true
  onObjectStateChange(back, front.guid); w.pass(0.05); onCardReady({card = back}); w.pass(0.6)
  eq({shows(back, "corner"), back.saved.x.p}, {"7/7", 1})
end)

play("a planeswalker's buttons change its loyalty, and only if it has enough", function(w)
  local red = two(w)
  local o = lay(w, "Red", {name = "Elspeth", kind = "walker", loyalty = "4", text = "+1: A.\n−3: B.\n−7: C.", parts = {}})
  press(red, o, "cost.1"); eq(shows(o, "corner"), "5"); press(red, o, "cost.3"); eq(shows(o, "corner"), "5")
  press(red, o, "cost.2"); eq(shows(o, "corner"), "2")
end)

play("an added keyword goes with a click; a counter goes up and down", function(w)
  local red = two(w)
  local o = lay(w, "Red", HERO)
  o.saved.x = {p = 0, t = 0, tp = 0, tt = 0, damage = 0, words = {"Flying"}, counters = {{name = "Burden", n = 1}}}
  onCardReady({card = o}); w.pass(0.6)
  press(red, o, "counter.1", "0"); eq(shows(o, "counter.1"), "Burden 2")
  press(red, o, "counter.1", "1"); press(red, o, "counter.1", "1"); eq(shows(o, "counter.1"), nil)
  press(red, o, "word.1"); eq(shows(o, "word.1"), nil)
end)

-- What cards bring out

local function soldier(id, name)
  return {id = id, oracle_id = "o-" .. id, name = name, layout = "token", type_line = "Token Creature — Soldier", power = "1", toughness = "1",
    all_parts = {{id = id, component = "token", name = name, type_line = "Token Creature"}, {id = "hero", component = "combo_piece", name = "Hero", type_line = "Creature"}}}
end
local function data(...) return {response_code = 200, text = {data = {...}}} end
local function named2(name) -- the cards with this name, in the open
  local out = {}
  for _, o in ipairs(getObjects()) do if o.type == "Card" and (o.name or ""):match("^[^\n]+") == name then out[#out + 1] = o end end
  return out
end
local function making(...) local f = copy(HERO); f.parts = {...}; return f end
local SOLDIER, ANGEL = {id = "s", name = "Soldier"}, {id = "a", name = "Angel"}
local MONARCH = {id = "another printing", name = "The Monarch", one = true}
local function seatWith(o) return MTG.Cardplay.seatOf(o) end

play("one kind of token: a click puts it on your mat, with its own numbers", function(w)
  local red = two(w)
  local o = lay(w, "Red", making(SOLDIER))
  press(red, o, "tokens")
  eq(w.asked[1].body, {identifiers = {{id = "s"}}}); answer(w, data(soldier("s", "Soldier"))); w.pass(1)
  local made = named2("Soldier")
  eq({#made, seatWith(made[1]), shows(made[1], "corner")}, {1, "Red", "1/1"})
  local p, q = o.getPosition(), made[1].getPosition()
  eq(math.abs(p.x - q.x) + math.abs(p.z - q.z) < 6.5, true) -- beside the card that made it
  press(red, o, "tokens"); w.pass(1) -- known by now: nothing is asked
  eq({#w.asked, #named2("Soldier")}, {0, 2})
end)

play("several kinds: a click lists them, and clicking one puts it down", function(w)
  local red = two(w)
  local o = lay(w, "Red", making(SOLDIER, ANGEL))
  onObjectHover("Red", o); press(red, o, "tokens")
  eq({o.doc.nodes.list.props.visibleTo, side(o), #w.asked}, {"Red", "", 0})
  press(red, o, "part.2"); eq(w.asked[1].body.identifiers[1].id, "a"); answer(w, data(soldier("a", "Angel"))); w.pass(1)
  eq(#named2("Angel"), 1)
  press(red, o, "back"); eq(side(o), "Red")
end)

play("a token from a card on Blue's board lands on Blue's mat, also when the host presses", function(w)
  local red = two(w)
  local o = lay(w, "Blue", making(SOLDIER))
  press(red, o, "tokens"); answer(w, data(soldier("s", "Soldier"))); w.pass(1)
  eq(seatWith(named2("Soldier")[1]), "Blue")
end)

play("the Monarch comes from its pile, and from another mat, and there is never a second", function(w)
  local red, blue = two(w); fillPiles(w)
  local hers, his = lay(w, "Red", making(MONARCH)), lay(w, "Blue", making(MONARCH))
  eq(shows(hers, "tokens"), "The Monarch")
  press(red, hers, "tokens"); w.pass(1)
  eq({#named2("The Monarch"), seatWith(named2("The Monarch")[1]), count(pileOf("status"), "status:one:TheMonarch")}, {1, "Red", 0})
  press(blue, his, "tokens"); w.pass(1)
  eq({#named2("The Monarch"), seatWith(named2("The Monarch")[1]), #w.asked}, {1, "Blue", 0})
  named2("The Monarch")[1].destruct() -- someone deleted it
  press(red, hers, "tokens"); w.pass(1)
  eq({#named2("The Monarch"), named2("The Monarch")[1].memo}, {1, "status:one:TheMonarch"})
end)

play("the Monarch in a hand stays there, and the player is told", function(w)
  local red = two(w); fillPiles(w)
  local o = lay(w, "Red", making(MONARCH))
  press(red, o, "tokens"); w.pass(1)
  local monarch = named2("The Monarch")[1]
  monarch.zones = {{type = "Hand"}}; monarch.setPosition({0, 5, -60})
  press(red, o, "tokens"); w.pass(1)
  eq({monarch.at.z, red.heard[#red.heard]}, {-60, "Someone has The Monarch in their hand."})
end)

play("without the pile the player is told, and nothing is made", function(w)
  local red = two(w)
  local o = lay(w, "Red", making(MONARCH))
  press(red, o, "tokens"); w.pass(1)
  eq({#named2("The Monarch"), #w.asked, red.heard[#red.heard]}, {0, 0, "Load Game status on the community board first: click its place there."})
end)

play("a deck imported without tokens looks up a card's parts once, when it is first pointed at", function(w)
  local red = two(w)
  local facts = copy(HERO); facts.parts = nil
  local o, same = lay(w, "Red", facts), lay(w, "Red", facts, 8)
  eq({#w.asked, shows(o, "tokens")}, {0})
  onObjectHover("Red", o); eq(#w.asked, 1)
  onObjectHover("Red", same); eq(#w.asked, 1)
  answer(w, data({id = "hero", name = "Hero", all_parts = {{id = "s", component = "token", name = "Soldier", type_line = "Token"}}}))
  eq({shows(o, "tokens"), shows(same, "tokens"), o.saved.facts.parts[1].name}, {"Tokens", "Tokens", "Soldier"})
  eq(shows(lay(w, "Red", facts, -8), "tokens"), nil)
  onObjectHover("Red", nil); w.pass(1); onObjectHover("Red", o); eq(#w.asked, 0)
end)

play("tokens that can't be had say why, and a full mat says so", function(w)
  local red = two(w)
  local o = lay(w, "Red", making(SOLDIER))
  press(red, o, "tokens"); answer(w, SILENT); w.pass(1)
  eq(red.heard[#red.heard], "Scryfall couldn't be reached. The host may need to allow it.")
  local pose = MTG.Layout.compute(MTG.state()).seats.Red
  w.object({type = "Deck", x = pose.x, z = pose.z, ContainedObjects = {}}).size = {x = 40, y = 1, z = 40}
  press(red, o, "tokens"); answer(w, data(soldier("s", "Soldier"))); w.pass(1)
  eq({#named2("Soldier"), red.heard[#red.heard]}, {0, "There's no room on your mat. Clear some space, then try again."})
end)

play("an import with tokens tells each card what it brings out", function(w)
  local red = two(w)
  w.click(red, "mtg-importer", "open")
  local job = {seat = "Red", link = "https://archidekt.com/decks/1/x", tokens = true, allowed = function() return true end, say = function() end, done = function() end}
  MTG.Importer.run(job)
  local deck = deckOf(1, 1); answer(w, deck)
  local ids = w.asked[1].body.identifiers
  local found = {}
  for i, one in ipairs(ids) do found[i] = {id = one.id, name = "x", all_parts = {{id = "t", component = "token", name = "Clue", type_line = "Token"}}} end
  answer(w, data((table.unpack or unpack)(found))); answer(w, SILENT); w.pass(2)
  local some = 0
  for _, o in ipairs(getObjects()) do if o.saved and o.saved.facts and o.saved.facts.parts and o.saved.facts.parts[1].name == "Clue" then some = some + 1 end end
  eq(some, 2)
end)

-- The window of a card

local function win(w, colour)
  for _, o in ipairs(getObjectsWithTag("mtg-cardwindow")) do if o.memo == colour then return o end end
end
local function tap(w, p, id, value, whose) -- presses something in a card's window
  onPanelAction({object = win(w, whose or p.color), actor = p.color, steam = p.steam_id, host = p.host, id = id, value = value, event = value and "change" or "activate"})
end

play("More opens the window for who pressed it only, and on another card moves it there", function(w)
  local red = two(w)
  local his = copy(HERO); his.name = "Other"
  local o, other = lay(w, "Red", HERO), lay(w, "Blue", his)
  press(red, o, "more"); eq({win(w, "Red").doc.nodes["win.name"].props.text, win(w, "Blue").doc}, {"Hero"})
  press(red, other, "more"); eq(win(w, "Red").doc.nodes["win.name"].props.text, "Other")
  tap(w, red, "win.close"); eq(win(w, "Red").doc, nil)
end)

play("the window changes the card, and the switch makes the next boosts end with the turn", function(w)
  local red = two(w)
  local o = lay(w, "Red", HERO)
  press(red, o, "more")
  tap(w, red, "win.both.up"); tap(w, red, "win.p.up"); tap(w, red, "win.t.down"); eq(shows(o, "corner"), "5/4")
  tap(w, red, "win.turn.on"); tap(w, red, "win.both.up")
  eq({shows(o, "corner"), shows(o, "pill.turn"), o.saved.x.tp, o.saved.x.p}, {"6/5", "this turn", 1, 2})
  tap(w, red, "win.word.1"); eq(shows(o, "word.1"), "Flying"); tap(w, red, "win.word.1"); eq(shows(o, "word.1"), nil)
  eq(win(w, "Red").doc.nodes["win.setp.Red"].props.value, "6")
end)

play("typing a number gives a * creature its power, and nothing typed gives back the printed one", function(w)
  local red = two(w)
  local goyf = copy(HERO); goyf.power, goyf.toughness = "*", "1+*"
  local o = lay(w, "Red", goyf)
  press(red, o, "more"); tap(w, red, "win.both.up")
  tap(w, red, "win.setp.Red", " 4 "); eq(shows(o, "corner"), "4/1+*+1")
  w.pass(0.5); eq(w.renewed[#w.renewed], "win.setp.Red")
  tap(w, red, "win.setp.Red", "cat"); eq(shows(o, "corner"), "4/1+*+1")
  tap(w, red, "win.setp.Red", ""); eq(shows(o, "corner"), "*+1/1+*+1")
end)

play("tokens come from the window too, several at once", function(w)
  local red = two(w)
  local o = lay(w, "Red", making(SOLDIER, MONARCH))
  press(red, o, "more"); tap(w, red, "win.part.1.3"); answer(w, data(soldier("s", "Soldier"))); w.pass(1)
  eq(#named2("Soldier"), 3)
end)

play("a planeswalker's −X opens the window, where its loyalty can be typed", function(w)
  local red = two(w)
  local o = lay(w, "Red", {name = "Ugin", kind = "walker", loyalty = "7", text = "+2: a\n−X: b", parts = {}})
  press(red, o, "cost.1"); eq({shows(o, "corner"), win(w, "Red").doc}, {"9"})
  press(red, o, "cost.2"); eq(win(w, "Red").doc.nodes["win.name"].props.text, "Ugin")
  tap(w, red, "win.setl.Red", "3"); eq(shows(o, "corner"), "3")
  tap(w, red, "win.loyal.up"); tap(w, red, "win.cost.1"); eq(shows(o, "corner"), "6")
end)

play("the window closes when its card goes into a deck or a hand, or is removed", function(w)
  local red = two(w)
  local a, b, c = lay(w, "Red", HERO), lay(w, "Red", HERO, 6), lay(w, "Red", HERO, -6)
  press(red, a, "more"); onObjectEnterZone({type = "Hand"}, a); eq(win(w, "Red").doc, nil)
  press(red, b, "more"); tryObjectEnterContainer(c, b); eq(win(w, "Red").doc, nil)
  press(red, c, "more"); c.destruct(); w.pass(0.6); eq(win(w, "Red").doc, nil)
  tap(w, red, "win.p.up") -- pressed just before it closed: nothing happens
end)

play("someone who may no longer press the card can't change it from an open window", function(w)
  local _, blue = two(w)
  local o = lay(w, "Blue", HERO)
  press(blue, o, "more")
  local pose = MTG.Layout.compute(MTG.state()).seats.Red
  o.setPosition({pose.x, 1, pose.z})
  tap(w, blue, "win.p.up"); eq({shows(o, "corner"), blue.heard[#blue.heard]}, {"3/4", "Only Red or the host can change that."})
  o.setPosition({0, 1, 0}); tap(w, blue, "win.p.up"); eq(shows(o, "corner"), "4/4")
end)

play("a window closes with its player, and is closed after loading", function(w)
  local red, blue = two(w)
  local o = lay(w, "Blue", HERO)
  press(blue, o, "more"); table.remove(w.people); onPlayerDisconnect(blue); w.pass(0.5); eq(win(w, "Blue").doc, nil)
  press(red, o, "more")
  local saved = onSave()
  w.jobs = {}; loadGlobal(); start(w, saved); eq(win(w, "Red").doc, nil)
end)

-- Printings

local function prints(total, from, to)
  local out = {}
  for i = from, to do out[#out + 1] = {id = "p" .. i, name = "Hero", set_name = "Set " .. i, released_at = "2018-04-27", layout = "normal"} end
  return {response_code = 200, text = {total_cards = total, has_more = to < total, data = out}}
end
local function page(w, colour) return win(w, colour).doc.nodes end

play("opening the window asks Scryfall for nothing; View Printings asks once, newest first", function(w)
  local red = two(w)
  local o = lay(w, "Red", HERO)
  press(red, o, "more"); w.pass(1); eq(#w.asked, 0)
  tap(w, red, "win.page.prints"); eq(page(w, "Red")["printsnote"].props.text, "Looking up the printings...")
  local url = w.asked[1].url
  eq({url:find("order=released&dir=desc&page=1&q=oracleid%3Ao-hero%20game%3Apaper", 1, true) ~= nil or url, #w.asked}, {true, 1})
  answer(w, prints(12, 1, 12))
  eq({page(w, "Red")["win.print.1"].props.label, page(w, "Red")["printspage"].props.text}, {"Set 1 2018", "Page 1 of 2"})
  tap(w, red, "win.back"); tap(w, red, "win.page.prints"); eq({#w.asked, page(w, "Red")["win.print.1"] ~= nil}, {0, true})
end)

play("Older and Newer turn pages, and the next batch is asked for only when a page needs it", function(w)
  local red = two(w)
  press(red, lay(w, "Red", HERO), "more"); tap(w, red, "win.page.prints"); answer(w, prints(300, 1, 175))
  for _ = 2, 19 do tap(w, red, "win.prints.older") end
  eq({page(w, "Red")["win.print.9"].props.label, #w.asked}, {"Set 171 2018", 0})
  tap(w, red, "win.prints.older"); eq(w.asked[1].url:find("page=2", 1, true) ~= nil, true)
  answer(w, prints(300, 176, 300))
  eq({page(w, "Red")["win.print.1"].props.label, page(w, "Red")["win.print.9"].props.label}, {"Set 172 2018", "Set 180 2018"})
  tap(w, red, "win.prints.newer"); eq(page(w, "Red")["win.print.9"].props.label, "Set 171 2018")
end)

play("an answer for a window that was closed or shows another card is dropped", function(w)
  local red = two(w)
  local his = copy(HERO); his.name, his.oracle = "Other", "o-other"
  local o, other = lay(w, "Red", HERO), lay(w, "Red", his, 8)
  press(red, o, "more"); tap(w, red, "win.page.prints"); press(red, other, "more")
  answer(w, prints(3, 1, 3)); eq({page(w, "Red")["win.name"].props.text, page(w, "Red")["win.print.1"]}, {"Other"})
  tap(w, red, "win.page.prints"); tap(w, red, "win.close"); answer(w, prints(3, 1, 3)); eq(win(w, "Red").doc, nil)
end)

play("picking a printing keeps the counters, and the gold border moves", function(w)
  local red = two(w)
  local o = lay(w, "Red", HERO)
  press(red, o, "boost.up"); press(red, o, "more"); tap(w, red, "win.page.prints"); answer(w, prints(3, 1, 3))
  tap(w, red, "win.print.2"); w.pass(1)
  eq(o.back, "a back") -- TTS forgets it otherwise
  eq({o.face, o.saved.facts.id, o.saved.x.p, shows(o, "corner")}, {MTG.Archidekt.picture("p2", "front"), "p2", 1, "4/5"})
  eq(page(w, "Red")["print.2"].style.borderColor ~= page(w, "Red")["print.1"].style.borderColor, true)
end)

play("the other side of a card gets the new printing when it is turned to", function(w)
  local red = two(w)
  local o = lay(w, "Red", HERO)
  press(red, o, "more"); tap(w, red, "win.page.prints"); answer(w, prints(3, 1, 3)); tap(w, red, "win.print.2"); w.pass(1)
  local back = w.object({type = "Card", LuaScriptState = {facts = {id = "hero", oracle = "o-hero", side = "back", name = "Back", kind = "creature", power = "1", toughness = "1", parts = {}}}})
  onObjectStateChange(back, o.guid); o.gone = true; onCardReady({card = back}); w.pass(1)
  eq({back.face, back.saved.facts.id, page(w, "Red")["win.name"] ~= nil}, {MTG.Archidekt.picture("p2", "back"), "p2", true})
end)

play("Scryfall refused: the importer's message, and pressing again retries", function(w)
  local red = two(w)
  press(red, lay(w, "Red", HERO), "more"); tap(w, red, "win.page.prints"); answer(w, SILENT)
  eq(page(w, "Red")["printsnote"].props.text, "Scryfall couldn't be reached. The host may need to allow it.")
  tap(w, red, "win.prints.again"); answer(w, prints(3, 1, 3)); eq(page(w, "Red")["win.print.3"] ~= nil, true)
end)

play("a card that doesn't know its oracle id looks it up first", function(w)
  local red = two(w)
  local facts = copy(HERO); facts.oracle = nil
  press(red, lay(w, "Red", facts), "more"); tap(w, red, "win.page.prints")
  eq(w.asked[1].body, {identifiers = {{id = "hero"}}})
  local card = soldier("hero", "Hero"); card.oracle_id = "o-found"
  answer(w, data(card)); eq(w.asked[1].url:find("o-found", 1, true) ~= nil, true)
end)

-- The other pages of the window

local function open_(w, p, o, name) press(p, o, "more"); tap(w, p, "win.page." .. name) end

play("a boost and damage for the turn end when the turn passes, on every board, also on a card being carried", function(w)
  local red = two(w)
  setTurn("Red")
  local hers, his = lay(w, "Red", HERO), lay(w, "Blue", HERO)
  for _, o in ipairs({hers, his}) do
    press(red, o, "more"); tap(w, red, "win.turn.on"); tap(w, red, "win.both.up"); tap(w, red, "win.turn.off"); tap(w, red, "win.p.up")
    tap(w, red, "win.page.damage"); tap(w, red, "win.hurt.up"); tap(w, red, "win.hurt.up")
    eq({shows(o, "corner"), shows(o, "damage")}, {"5/5", "Damage 2"})
  end
  his.held_by_color, his.resting = "Blue", false
  setTurn("Red"); eq(shows(hers, "corner"), "5/5") -- still the same turn
  setTurn("Blue", true)
  eq({shows(hers, "corner"), shows(his, "corner"), shows(hers, "damage"), his.saved.x.tp, his.saved.x.damage}, {"4/4", "4/4", nil, 0, 0})
end)

play("boost all reaches every face-up creature on that board, and nothing else", function(w)
  local red = two(w)
  local land = copy(HERO); land.kind = "other"
  local a, b, down = lay(w, "Red", HERO), lay(w, "Red", HERO, 4), lay(w, "Red", HERO, -4, true)
  local l, his, cmdr = lay(w, "Red", land, 8), lay(w, "Blue", HERO), lay(w, "Red", HERO, -8)
  local pose, spot = MTG.Layout.compute(MTG.state()).seats.Red, MTG.SeatPanel.SPOTS.cmdr1
  local x, z = MTG.Layout.toWorld(pose, spot.lx, spot.lz); cmdr.setPosition({x, 1, z})
  open_(w, red, a, "boost"); tap(w, red, "win.turn.on"); tap(w, red, "win.ap.up"); tap(w, red, "win.all")
  eq({shows(a, "corner"), shows(b, "corner"), shows(his, "corner"), shows(cmdr, "corner"), down.saved.x, l.saved.x}, {"5/5", "5/5", "3/4", "3/4"})
  eq({a.saved.x.tp, a.saved.x.tt, page(w, "Red")["allnote"].props.text}, {2, 1, "2 creatures got +2/+1."})
end)

play("other counters: a kind, one of your own, and at most eight; clicks on the card change them", function(w)
  local red = two(w)
  local o = lay(w, "Red", HERO)
  open_(w, red, o, "counter"); eq(page(w, "Red")["win.kind.1"].props.label, "Burden")
  for _, node in pairs(page(w, "Red")) do eq(node.props.label == "+1/+1", false) end
  tap(w, red, "win.kind.1"); tap(w, red, "win.kind.1"); eq(shows(o, "counter.1"), "Burden 2")
  press(red, o, "counter.1", "0"); eq(shows(o, "counter.1"), "Burden 3")
  press(red, o, "counter.1", "1"); tap(w, red, "win.count.1.down"); eq(shows(o, "counter.1"), "Burden 1")
  tap(w, red, "win.own.Red", " My thing "); eq(shows(o, "counter.2"), "My thing 1")
  for i = 2, 7 do tap(w, red, "win.kind." .. i) end
  tap(w, red, "win.kind.8"); eq({#o.saved.x.counters, red.heard[#red.heard]}, {8, "A card can have eight kinds of counters."})
  tap(w, red, "win.count.1.down"); eq(shows(o, "counter.1"), "My thing 1")
end)

play("a copy has the same printing and side, and no counters", function(w)
  local red = two(w)
  local o = lay(w, "Red", HERO)
  press(red, o, "boost.up"); press(red, o, "more"); tap(w, red, "win.copy"); w.pass(1)
  local all = named2("Hero")
  eq({#all, all[2].saved.facts.id, all[2].saved.x, shows(all[2], "corner"), all[2].data.GUID, seatWith(all[2])}, {2, "hero", nil, "3/4", nil, "Red"})
  eq(o.saved.x.p, 1)
end)

play("there is no copy of the Monarch", function(w)
  local red = two(w); fillPiles(w)
  press(red, lay(w, "Red", making(MONARCH)), "tokens"); w.pass(1)
  local monarch = named2("The Monarch")[1]
  monarch.saved = {facts = {id = "m", name = "The Monarch", kind = "other", parts = {}}}; onCardReady({card = monarch})
  press(red, monarch, "more"); tap(w, red, "win.copy"); w.pass(1)
  eq({#named2("The Monarch"), red.heard[#red.heard]}, {1, "There is only one of this card on the table."})
end)

play("Flip shows the other side and keeps the window open on it, with the counters", function(w)
  local red = two(w)
  local pose = MTG.Layout.compute(MTG.state()).seats.Red
  local o = spawnObjectData({data = MTG.Cards.pile({{name = "Kuja", front = "f", facts = {id = "k", name = "Kuja", kind = "creature", power = "3", toughness = "4", parts = {}},
    back = "b", backName = "Trance Kuja", backFacts = {id = "k", side = "back", name = "Trance Kuja", kind = "creature", power = "4", toughness = "6", parts = {}}}}, "",
    {x = pose.x, y = 1.3, z = pose.z + 5, yaw = 180})})
  w.pass(0.6)
  press(red, o, "boost.up"); press(red, o, "more"); tap(w, red, "win.flip"); w.pass(1)
  local back = named2("Trance Kuja")[1]
  eq({shows(back, "corner"), page(w, "Red")["win.name"].props.text}, {"5/7", "Trance Kuja"})
end)

play("a note shows on the card, cut at 60 letters, and nothing typed takes it away", function(w)
  local red = two(w)
  local o = lay(w, "Red", HERO)
  open_(w, red, o, "note"); tap(w, red, "win.say.Red", ("x"):rep(70)); eq(#shows(o, "note"), 60)
  w.pass(0.5); eq(w.renewed[#w.renewed], "win.say.Red")
  tap(w, red, "win.say.Red", "  "); eq(shows(o, "note"), nil)
end)

play("oracle text is read from the card, and rulings from Scryfall", function(w)
  local red = two(w)
  local said = copy(HERO); said.text = "Battle cry"
  local o = lay(w, "Red", said)
  open_(w, red, o, "oracle"); eq({page(w, "Red")["oracle"].props.text, #w.asked}, {"Battle cry", 0})
  tap(w, red, "win.back"); tap(w, red, "win.page.rulings")
  eq(w.asked[1].url, "https://api.scryfall.com/cards/hero/rulings")
  answer(w, data({published_at = "2025-06-06", comment = "First."}, {published_at = "2025-07-01", comment = "Second."}))
  eq({page(w, "Red")["ruling.1"].props.text, page(w, "Red")["ruling.2"].props.text}, {"2025-06-06\nFirst.", "2025-07-01\nSecond."})
  local other = copy(HERO); other.id = "plain"
  open_(w, red, lay(w, "Red", other, 6), "rulings"); answer(w, data()); eq(page(w, "Red")["rulingsnote"].props.text, "There are no rulings for this card.")
end)

-- What the review found

play("a cost in the window can be pressed again once there is enough loyalty", function(w)
  local red = two(w)
  local o = lay(w, "Red", {name = "Elspeth", kind = "walker", loyalty = "3", text = "+1: A.\n−3: B.", parts = {}})
  press(red, o, "more"); tap(w, red, "win.cost.2")
  local function button() local n = page(w, "Red")["win.cost.2"]; return {n.props.enabled, n.style.opacity} end
  eq(button(), {false, 0.45})
  for _ = 1, 3 do tap(w, red, "win.loyal.up") end
  eq(button(), {true, 1})
end)

play("a card carried across a hand keeps what was added, and loses it only if it is left there", function(w)
  local red = two(w)
  local o = lay(w, "Red", HERO)
  local hand = {type = "Hand"}
  press(red, o, "boost.up"); press(red, o, "more")
  o.held_by_color, o.resting, o.zones = "Red", false, {hand}; onObjectEnterZone(hand, o)
  eq({o.doc, win(w, "Red").doc}, {}) -- hidden at once all the same
  w.pass(1); o.zones = {}; w.pass(7)
  o.held_by_color, o.resting = nil, true; onObjectDrop("Red", o); w.pass(0.6)
  eq({shows(o, "corner"), o.saved.x.p}, {"4/5", 1})
  o.held_by_color, o.zones = "Red", {hand}; onObjectEnterZone(hand, o); w.pass(1); eq(o.saved.x.p, 1)
  o.held_by_color = nil; w.pass(0.6); eq({o.saved.x, o.doc}, {})
end)

play("a late answer about a card's tokens keeps what was added since", function(w)
  local red = two(w)
  local facts = copy(HERO); facts.parts = nil
  local o = lay(w, "Red", facts)
  onObjectHover("Red", o)
  local late = table.remove(w.asked, 1)
  MTG.Cardplay.reprint(o, {id = "p2"}); w.pass(1)
  press(red, o, "boost.up")
  late.reply(data({id = "hero", name = "Hero", all_parts = {{id = "s", component = "token", name = "Soldier", type_line = "Token"}}}))
  eq({shows(o, "corner"), o.saved.x.p, o.saved.facts.id, shows(o, "tokens")}, {"4/5", 1, "p2", "Tokens"})
end)

local function kuja(w)
  local pose = MTG.Layout.compute(MTG.state()).seats.Red
  local o = spawnObjectData({data = MTG.Cards.pile({{name = "Kuja", front = "f", facts = {id = "k", oracle = "o-k", name = "Kuja", kind = "creature", power = "3", toughness = "4", parts = {}},
    back = "b", backName = "Trance Kuja", backFacts = {id = "k", oracle = "o-k", side = "back", name = "Trance Kuja", kind = "creature", power = "4", toughness = "6", parts = {}}}}, "",
    {x = pose.x, y = 1.3, z = pose.z + 5, yaw = 180})})
  w.pass(0.6)
  return o
end

play("printings that arrive after the card was flipped are shown", function(w)
  local red = two(w)
  local o = kuja(w)
  press(red, o, "more"); tap(w, red, "win.page.prints"); o.setState(2); w.pass(1)
  answer(w, prints(3, 1, 3))
  eq(page(w, "Red")["win.print.3"] ~= nil, true)
end)

play("an answer just after its card was deleted does no harm", function(w)
  local red = two(w)
  for _, name in ipairs({"prints", "rulings"}) do
    local o = lay(w, "Red", HERO)
    open_(w, red, o, name); o.destruct()
    answer(w, name == "prints" and prints(3, 1, 3) or data()); w.pass(1)
    eq(win(w, "Red").doc, nil)
  end
  local o = lay(w, "Red", HERO)
  open_(w, red, o, "note"); tap(w, red, "win.say.Red", "x"); o.destruct(); w.pass(0.35)
  local under = lay(w, "Red", HERO)
  onObjectHover("Red", under); under.destruct(); onObjectHover("Red", lay(w, "Red", HERO, 8)); w.pass(1)
end)

play("buttons come up on a card that comes to rest under the pointer", function(w)
  local red = two(w)
  local o = lay(w, "Red", HERO)
  o.zones = {{type = "Hand"}}; onObjectEnterZone(o.zones[1], o); o.zones, o.resting = {}, false
  red.pointer = o.getPosition(); onObjectHover("Red", o); w.pass(0.5); eq(o.doc, nil)
  o.resting = true; w.pass(0.8); eq(side(o), "Red")
end)

play("a face-down card isn't copied", function(w)
  local red = two(w)
  local o = lay(w, "Red", HERO)
  press(red, o, "more"); o.is_face_down = true; onObjectRotate(o, 180, 0, "Red"); tap(w, red, "win.copy"); w.pass(1)
  eq({#named2("Hero"), red.heard[#red.heard]}, {1, "Turn the card face up first."})
end)

play("a printing or a flip waits while boards are moving", function(w)
  local red = two(w)
  local o = kuja(w)
  press(red, o, "more"); tap(w, red, "win.page.prints"); answer(w, prints(3, 1, 3))
  local real, waiting = MTG.Mover.whenIdle, {}
  MTG.Mover.whenIdle = function(fn) waiting[#waiting + 1] = fn end
  tap(w, red, "win.print.2"); eq({o.saved.facts.id, #waiting}, {"k", 1}); waiting[1](); w.pass(1); eq(o.saved.facts.id, "p2")
  tap(w, red, "win.back"); tap(w, red, "win.flip"); eq({o.gone, #waiting}, {nil, 2})
  MTG.Mover.whenIdle = real
  waiting[2](); w.pass(1); eq({o.gone, page(w, "Red")["win.name"].props.text}, {true, "Trance Kuja"})
end)

-- Clicking the numbers on the card

play("a click on power, toughness or loyalty adds 1, and a right-click takes 1 away", function(w)
  local red, blue = two(w)
  local o = lay(w, "Red", HERO)
  press(red, o, "stat.p", "0"); eq(shows(o, "corner"), "4/4")
  press(red, o, "stat.t", "1"); press(red, o, "stat.t", "1"); eq({shows(o, "corner"), shows(o, "pill")}, {"4/2", "+1 / −2"})
  press(red, o, "stat.p", "2"); press(blue, o, "stat.p", "0"); eq(shows(o, "corner"), "4/2") -- the middle button, and someone else
  local elspeth = lay(w, "Red", {name = "Elspeth", kind = "walker", loyalty = "1", parts = {}}, 6)
  press(red, elspeth, "stat.l", "0"); eq(shows(elspeth, "corner"), "2")
  for _ = 1, 3 do press(red, elspeth, "stat.l", "1") end
  eq(shows(elspeth, "corner"), "0")
end)

play("View More shows the rest of the keywords, and View less hides them", function(w)
  local red = two(w)
  local o = lay(w, "Red", HERO)
  press(red, o, "more"); eq(page(w, "Red")["win.word.9"], nil)
  tap(w, red, "win.words.all"); tap(w, red, "win.word.15"); eq(shows(o, "word.1"), "Decayed")
  eq(page(w, "Red")["win.word.15"] ~= nil, true)
  tap(w, red, "win.words.few"); eq({page(w, "Red")["win.word.15"], page(w, "Red")["win.words.all"] ~= nil}, {nil, true})
end)

play("a land takes +1/+1 counters, and boost all reaches it once it was given a power", function(w)
  local red = two(w)
  local land = lay(w, "Red", {id = "l", name = "Forest", kind = "other", parts = {}})
  eq(shows(land, "corner"), nil)
  onObjectHover("Red", land); press(red, land, "boost.up"); eq(shows(land, "corner"), "1/1")
  open_(w, red, land, "boost"); tap(w, red, "win.all"); eq(shows(land, "corner"), "1/1")
  tap(w, red, "win.back"); tap(w, red, "win.setp.Red", "4"); eq(shows(land, "corner"), "4/1")
  tap(w, red, "win.page.boost"); tap(w, red, "win.all"); eq(shows(land, "corner"), "5/2")
end)

play("Board Settings can turn the overlay off for one board, and nothing is lost", function(w)
  local red, blue = two(w)
  local hers, his = lay(w, "Red", HERO), lay(w, "Blue", HERO)
  press(red, hers, "boost.up")
  local function button(id) return w.panel("mtg-picker").doc.nodes[id].props.visible end
  w.click(red, "mtg-seat", "board"); w.click(red, "mtg-picker", "tab.cards"); eq({button("overlay.off"), button("overlay.on")}, {true, false})
  w.click(red, "mtg-picker", "overlay.off")
  eq({hers.doc, shows(his, "corner"), button("overlay.off"), button("overlay.on")}, {nil, "3/4", false, true})
  onObjectHover("Red", hers); onObjectDrop("Red", hers); w.pass(1); eq(hers.doc, nil)
  MTG.State.newGame(MTG.state()); eq(MTG.state().seats.Red.overlay, false) -- like the playmat
  local home = hers.getPosition()
  hers.setPosition({0, 1, 0}); w.pass(1); eq(shows(hers, "corner"), "4/5") -- off her board
  hers.setPosition({home.x, 1, home.z}); w.pass(1); eq(hers.doc, nil)
  w.click(red, "mtg-picker", "overlay.on"); eq({shows(hers, "corner"), hers.saved.x.p}, {"4/5", 1})
end)

play("one card's overlay can be turned off on the card, and nothing is lost", function(w)
  local red, blue = two(w)
  local o, other = lay(w, "Red", HERO), lay(w, "Red", HERO, 8)
  press(red, o, "boost.up")
  press(blue, o, "overlay"); eq(shows(o, "corner"), "4/5") -- not his
  onObjectHover("Red", o); press(red, o, "overlay")
  eq({shows(o, "corner"), o.doc.nodes.side, o.doc.nodes.overlay.props.visibleTo, shows(other, "corner")}, {nil, nil, "Red", "3/4"})
  onObjectHover("Red", nil); red.pointer = {x = 90, y = 1, z = 90}; w.pass(1); eq(o.doc.nodes.overlay.props.visible, false)
  onObjectHover("Red", o); eq(o.doc.nodes.overlay.props.visibleTo, "Red")
  eq({o.saved.x.hidden, o.saved.x.p}, {true, 1}) -- saved with the card
  press(red, o, "overlay"); eq({shows(o, "corner"), side(o), o.saved.x.hidden}, {"4/5", "Red"})
end)

play("a hidden overlay stays hidden when the card is flipped, and is back after a hand", function(w)
  local x = require("mtg/extras").new(HERO); x.hidden = true
  eq(require("mtg/extras").carry(x, HERO, "creature").hidden, true)
  local red = two(w)
  local o = lay(w, "Red", HERO)
  press(red, o, "overlay"); eq(shows(o, "corner"), nil)
  o.zones = {{type = "Hand"}}; onObjectEnterZone(o.zones[1], o); eq({o.doc, o.saved.x}, {})
  o.zones = {}; onObjectDrop("Red", o); w.pass(1); eq(shows(o, "corner"), "3/4")
end)

-- The library. Decks as TTS has them: a face-down one lists its cards from the top, and one card left is a loose card.
local function library(w, seat, list, spot)
  local pose, at = MTG.Layout.compute(MTG.state()).seats[seat], MTG.SeatPanel.SPOTS[spot or "deck"]
  local x, z = MTG.Layout.toWorld(pose, at.lx, at.lz)
  local function place(o, p) o.at = {x = p[1], y = p[2], z = p[3]} end
  local card, deck = nil, nil
  function card(name, down)
    local o = w.object({type = "Card", Nickname = name, LuaScriptState = {facts = {id = "ab-" .. name, name = name, kind = "other", parts = {}}}})
    o.is_face_down = down
    function o.deal(_, colour) for _, p in ipairs(w.people) do if p.color == colour then p.hand = p.hand or {}; table.insert(p.hand, o) end end end
    function o.putObject(other) -- what is put on a card goes on top
      o.gone, other.gone = true, true
      local new = deck(down and {other.name, o.name} or {o.name, other.name}, down)
      place(new, {o.at.x, o.at.y, o.at.z})
      return new
    end
    return o
  end
  function deck(names, down)
    local o = w.object({type = "Deck"})
    o.names, o.is_face_down = names, down
    local function shrink()
      if #names == 1 then o.gone = true; o.remainder = card(names[1], down); place(o.remainder, {o.at.x, o.at.y, o.at.z}) end
      if #names == 0 then o.gone = true end
    end
    function o.getQuantity() return #names end
    function o.getObjects()
      local out = {}
      for i, n in ipairs(names) do out[i] = {nickname = n, guid = "", lua_script_state = {facts = {id = "ab-" .. n}}} end
      return out
    end
    function o.takeObject(want)
      local c = card(table.remove(names, want.index + 1), down and want.rotation == nil)
      place(c, want.position)
      if want.smooth then c.landing = w.now + 0.5 end
      shrink()
      return c
    end
    function o.putObject(c, index) c.gone = true; table.insert(names, index + 1, c.name) return o end
    function o.deal(n, colour)
      for _, p in ipairs(w.people) do if p.color == colour then
        p.hand = p.hand or {}
        for _ = 1, n do p.hand[#p.hand + 1] = card(table.remove(names, 1), false) end
      end end
      shrink()
    end
    function o.shuffle() o.shuffled = true; for i = 1, math.floor(#names / 2) do names[i], names[#names + 1 - i] = names[#names + 1 - i], names[i] end end
    return o
  end
  local o = #list == 1 and card(list[1], true) or deck(list, not spot)
  place(o, {x, 1, z})
  MTG.Library.offer(o)
  return o
end
-- Someone chooses this from a deck's right-click menu: use(w, red, deck, "Scry", 3), or "X".
local function use(w, p, deck, tool, n)
  for _, entry in ipairs(deck.menu[tool].children) do if entry.label == tostring(n) then entry.callback(p.color, deck.getPosition(), deck) end end
  w.pass(tool == "Mill" and 3 or 0.3) -- the cards fly
end
local function inPile(seat, spot)
  local o = MTG.Library.pile(seat, spot)
  return o and (o.names or {o.name}) or {}
end
local function inHand(p) local out = {}; for _, o in ipairs(p.hand or {}) do if not o.gone then out[#out + 1] = o.name end end return out end
local function letters(n) local out = {}; for i = 1, n do out[i] = string.char(64 + i) end return out end
local function lib(w, p, id)
  onPanelAction({object = MTG.Board.libraryWindow(p.color), actor = p.color, steam = p.steam_id, host = p.host, id = "lib." .. id})
  w.pass(id == "done" and 4 or 0.3) -- the cards fly
end
local function libDoc(p) return MTG.Board.libraryWindow(p.color).doc end
-- What the mouse does on the window: a press, a release, or going over a control. button: 0 left, 1 right.
local function pointer(w, p, id, what, button)
  onPanelAction({object = MTG.Board.libraryWindow(p.color), actor = p.color, steam = p.steam_id, host = p.host, id = "lib." .. id,
    event = what, value = button})
  w.pass(0.3)
end
-- Drags the card that was the key-th from the top onto "card.<key>" or "zone.<zone>". As in TTS, the release is told
-- to the card that was pressed, not to what is under the mouse.
local function drag(w, p, key, onto)
  pointer(w, p, "card." .. key, "pointer-down", 0); pointer(w, p, "card." .. key, "pointer-exit")
  pointer(w, p, onto, "pointer-enter"); pointer(w, p, "card." .. key, "pointer-up", 0)
end
local function click(w, p, key) pointer(w, p, "card." .. key, "pointer-down", 0); pointer(w, p, "card." .. key, "pointer-up", 0) end
local function duel(w)
  local red, blue = w.person("Host", "Red", true), w.person("Bo", "Blue")
  start(w)
  return red, blue
end

play("scry arrows transfer selected cards both ways in order", function(w)
  local red = duel(w)
  use(w, red, library(w, "Red", letters(6)), "Scry", 4)
  click(w, red, 3); click(w, red, 1)
  local n = libDoc(red).nodes
  eq(n["lib.bring.bottom"].props.enabled, true)
  eq(n["lib.bring.top"].props.enabled, false)
  lib(w, red, "bring.bottom")
  click(w, red, 1); lib(w, red, "bring.top"); lib(w, red, "done")
  eq(inPile("Red", "deck"), {"B", "D", "A", "E", "F", "C"})
end)

play("scry: kept cards in the order chosen, the others on the bottom, and everyone is told how many", function(w)
  local red, blue = duel(w)
  local deck = library(w, "Red", letters(6))
  use(w, red, deck, "Scry", 3)
  eq({libDoc(red).nodes["name.1"].props.text, libDoc(red).nodes["name.3"].props.text, libDoc(red).nodes["name.4"]}, {"A", "C"})
  eq({libDoc(red).nodes.root.props.visibleTo, blue.heard[#blue.heard]}, {"Red", "Host scries 3."})
  drag(w, red, 2, "card.1"); drag(w, red, 1, "zone.bottom"); lib(w, red, "done") -- B A C, A goes down
  eq(inPile("Red", "deck"), {"B", "C", "D", "E", "F", "A"}); eq(libDoc(red), nil)
  eq(blue.heard[#blue.heard], "Host put 2 on top, 1 on the bottom.")
end)

play("surveil and look send cards to the graveyard and the hand", function(w)
  local red = duel(w)
  local deck = library(w, "Red", letters(6)); library(w, "Red", {"X", "Y"}, "grave")
  use(w, red, deck, "Surveil", 1); drag(w, red, 1, "zone.grave"); lib(w, red, "done")
  eq({inPile("Red", "deck"), inPile("Red", "grave")}, {{"B", "C", "D", "E", "F"}, {"X", "Y", "A"}})
  use(w, red, deck, "Look", 5)
  drag(w, red, 2, "zone.hand"); drag(w, red, 4, "zone.grave"); drag(w, red, 1, "zone.bottom"); lib(w, red, "done")
  eq({inPile("Red", "deck"), inPile("Red", "grave"), inHand(red)}, {{"D", "F", "B"}, {"X", "Y", "A", "E"}, {"C"}})
end)

play("a pile of two can be put in another order, and used up", function(w)
  local red = duel(w)
  use(w, red, library(w, "Red", {"A", "B"}), "Scry", 1); drag(w, red, 1, "zone.bottom"); lib(w, red, "done")
  eq(inPile("Red", "deck"), {"B", "A"})
  local deck = MTG.Library.pile("Red", "deck"); MTG.Library.offer(deck)
  use(w, red, deck, "Look", 2); drag(w, red, 2, "zone.hand"); drag(w, red, 1, "zone.grave"); lib(w, red, "done")
  eq({inPile("Red", "deck"), inPile("Red", "grave"), inHand(red)}, {{}, {"B"}, {"A"}})
end)

play("mill more than there is takes the whole pile", function(w)
  local red = duel(w)
  use(w, red, library(w, "Red", letters(3)), "Mill", 5)
  eq({inPile("Red", "deck"), inPile("Red", "grave")}, {{}, {"A", "B", "C"}})
end)

play("a face-up pile is used from its top, which TTS lists last", function(w)
  local red = duel(w)
  local grave = library(w, "Red", letters(5), "grave") -- E on top
  use(w, red, grave, "Scry", 2); eq(libDoc(red).nodes["name.1"].props.text, "E")
  drag(w, red, 1, "zone.bottom"); lib(w, red, "done"); eq(inPile("Red", "grave"), {"E", "A", "B", "C", "D"})
  use(w, red, grave, "Mill", 1); eq({#inPile("Red", "grave"), red.heard[#red.heard]}, {5, "That pile is the graveyard already."})
  use(w, red, library(w, "Red", letters(3), "exile"), "Mill", 1)
  eq(inPile("Red", "grave"), {"E", "A", "B", "C", "D", "C"})
end)

play("a pile off the boards is everyone's who plays, and its cards go to whoever asks", function(w)
  local _, blue = duel(w)
  local master, watcher = w.person("Gm", "Black"), w.person("Eve", "Grey")
  local pile = library(w, "Red", letters(6))
  pile.at = {x = 500, y = 1, z = 500}
  use(w, blue, pile, "Mill", 2); eq({inPile("Blue", "grave"), pile.names}, {{"A", "B"}, {"C", "D", "E", "F"}})
  use(w, blue, pile, "Look", 1); drag(w, blue, 1, "zone.hand"); lib(w, blue, "done"); eq({inHand(blue), pile.names}, {{"C"}, {"D", "E", "F"}})
  use(w, watcher, pile, "Mill", 1); eq({#pile.names, watcher.heard[#watcher.heard]}, {3, "You're watching, so you can't change anything."})
  use(w, master, pile, "Mill", 1); eq(#pile.names, 3) -- the Game Master has no graveyard, and no hand either
  use(w, master, pile, "Look", 1); eq({libDoc(master).nodes["lib.zone.bottom"] ~= nil, libDoc(master).nodes["lib.zone.hand"], libDoc(master).nodes["lib.zone.grave"]}, {true})
end)

play("every deck gets the tools once, when it is made or when the table is loaded, and single cards don't", function(w)
  local old = w.object({type = "Deck"})
  duel(w)
  local deck, card = w.object({type = "Deck"}), w.object({type = "Card"})
  onObjectSpawn(deck); onObjectSpawn(card); w.pass(0.3)
  eq({old.entries, deck.entries, card.entries}, {4, 4})
end)

play("tokens and the shared piles, which refill themselves, have no tools", function(w)
  duel(w)
  local function offered(memo) local o = library(w, "Red", letters(3)); o.menu, o.memo = {}, memo; MTG.Library.offer(o); return o.menu.Scry ~= nil end
  eq({offered(""), offered("tokens:4"), offered("mtg-pile:status:1")}, {true, false, false})
end)

play("nothing moves if the pile changed while someone looked at it", function(w)
  local red = duel(w)
  local deck = library(w, "Red", letters(5))
  use(w, red, deck, "Scry", 1); drag(w, red, 1, "zone.bottom")
  deck.deal(1, "Red"); lib(w, red, "done")
  eq(inPile("Red", "deck"), {"B", "C", "D", "E"}); eq(red.heard[#red.heard]:find("has changed") ~= nil, true)
  use(w, red, deck, "Scry", 1); deck.gone = true; lib(w, red, "done")
  eq(red.heard[#red.heard], "That pile is gone."); eq(libDoc(red), nil)
end)

play("the host can't look at a pile on someone else's board, but can mill it; another player can do neither", function(w)
  local red, blue = duel(w)
  local deck = library(w, "Blue", letters(5))
  use(w, red, deck, "Scry", 1); eq(libDoc(red), nil); eq(red.heard[#red.heard], "Only Blue can look at those cards.")
  use(w, red, deck, "Mill", 1); eq({#deck.names, #inPile("Blue", "grave")}, {4, 1})
  red.host = false
  use(w, red, deck, "Mill", 1); eq(#deck.names, 4)
end)

play("cards are seen to fly, locked so nobody takes them, and the tools wait until they have landed", function(w)
  local red = duel(w)
  local deck = library(w, "Red", letters(6))
  use(w, red, deck, "Scry", 2); drag(w, red, 1, "zone.bottom")
  onPanelAction({object = MTG.Board.libraryWindow("Red"), actor = "Red", steam = red.steam_id, host = true, id = "lib.done"}); w.pass(0.3)
  local up = {}
  for _, o in ipairs(w.objects) do if o.type == "Card" and not o.gone then up[#up + 1] = o end end
  eq({#up, up[1].locked, up[1].isSmoothMoving(), #deck.names}, {2, true, true, 4})
  use(w, red, deck, "Mill", 1); eq({red.heard[#red.heard], #inPile("Red", "grave")}, {"Wait a moment: cards are still moving.", 0})
  w.pass(2)
  eq({deck.names, up[1].locked, up[2].locked}, {{"B", "C", "D", "E", "F", "A"}, false, false})
  use(w, red, deck, "Mill", 1); eq(#deck.names, 5)
end)

play("a held or searched pile is left alone", function(w)
  local red = duel(w)
  local deck = library(w, "Red", letters(5))
  local function try() use(w, red, deck, "Mill", 1); return #deck.names end
  deck.held_by_color = "Red"; eq(try(), 5); deck.held_by_color = nil
  onObjectSearchStart(deck, "Blue"); eq(try(), 5); onObjectSearchEnd(deck, "Blue")
  eq(try(), 4)
end)

play("opening hand: the first mulligan is free, the second costs a card, and New game starts over", function(w)
  local red = duel(w)
  library(w, "Red", letters(20))
  local function seat() return MTG.Board.seatObject("Red").doc.nodes end
  local function opening(what) w.click(red, "mtg-seat", "opening." .. what); w.pass(3) end
  eq({seat()["opening.draw"] ~= nil, seat()["opening.keep"]}, {true})
  opening("draw"); eq({#inHand(red), #inPile("Red", "deck")}, {7, 13})
  opening("draw"); eq(#inHand(red), 7)
  opening("mulligan"); eq({#inHand(red), #inPile("Red", "deck"), seat()["opening.keep"].props.label}, {7, 13, "Keep"})
  opening("mulligan"); eq({#inHand(red), seat()["opening.keep"].props.label}, {7, "Keep 6"})
  opening("keep")
  eq(libDoc(red).nodes["lib.done"].props.enabled, false); lib(w, red, "done"); eq(#inHand(red), 7)
  local third = inHand(red)[3]
  drag(w, red, 3, "zone.bottom"); drag(w, red, 4, "zone.bottom") -- only one has to go
  eq(libDoc(red).nodes["lib.done"].props.enabled, false); drag(w, red, 4, "zone.hand")
  eq(libDoc(red).nodes["lib.done"].props.enabled, true); lib(w, red, "done")
  local pile = inPile("Red", "deck")
  eq({#inHand(red), #pile, pile[#pile]}, {6, 14, third})
  eq({seat()["opening.draw"], seat()["opening.keep"]}, {}); eq(red.heard[#red.heard], "Host keeps 6 cards after 2 mulligans.")
  MTG.State.newGame(MTG.state()); MTG.refresh(); eq(seat()["opening.draw"] ~= nil, true)
end)

play("the opening hand's buttons go away after the first turn", function(w)
  duel(w)
  MTG.state().seats.Red.turns = 1; MTG.refresh()
  eq(MTG.Board.seatObject("Red").doc.nodes["opening.draw"], nil)
end)

play("X takes a typed number, and nothing that isn't one", function(w)
  local red = duel(w)
  local deck = library(w, "Red", letters(20))
  use(w, red, deck, "Mill", "X"); eq(#deck.names, 20)
  w.typed("seven"); w.typed("0"); w.typed(""); w.pass(0.3); eq(#deck.names, 20)
  w.typed(" 7 "); w.pass(3); eq({#deck.names, #inPile("Red", "grave")}, {13, 7})
end)

play("a right click shows a card larger, and the window isn't drawn anew for it, nor for a drag", function(w)
  local red = duel(w)
  local function zoomed() return libDoc(red).nodes["lib.zoom.off"].props.visible end
  use(w, red, library(w, "Red", letters(20)), "Scry", "X"); w.typed("15"); w.pass(0.3)
  local drawn = MTG.Kit.timesDrawn(MTG.Board.libraryWindow("Red").guid)
  eq(zoomed(), false)
  pointer(w, red, "card.12", "pointer-down", 1); eq(zoomed(), true)
  lib(w, red, "zoom.off"); eq(zoomed(), false)
  pointer(w, red, "card.3", "pointer-down", 1); pointer(w, red, "zoom.picture", "pointer-down", 0); eq(zoomed(), false)
  pointer(w, red, "card.3", "pointer-up", 1); eq(libDoc(red).nodes["back.3"].style.borderColor ~= "#e0b252", true) -- not selected
  drag(w, red, 15, "zone.bottom"); click(w, red, 2)
  eq(MTG.Kit.timesDrawn(MTG.Board.libraryWindow("Red").guid), drawn)
end)

play("a drag shows where the card would go, and a card dropped on another goes before it", function(w)
  local red = duel(w)
  local deck = library(w, "Red", letters(6))
  use(w, red, deck, "Scry", 4)
  local nodes = function() return libDoc(red).nodes end
  local function inRow(zone) return nodes()["row." .. zone].children end
  pointer(w, red, "card.4", "pointer-enter"); eq(nodes()["marker.top"].props.visible, false) -- nothing held
  pointer(w, red, "card.4", "pointer-down", 0); pointer(w, red, "card.4", "pointer-exit"); pointer(w, red, "card.2", "pointer-enter")
  pointer(w, red, "zone.top", "pointer-enter") -- the zone too, as the card is in it
  eq({nodes()["marker.top"].props.visible, nodes()["marker.top"].style.left < nodes()["slot.2"].style.left}, {true, true})
  pointer(w, red, "card.2", "pointer-exit"); eq(nodes()["marker.top"].props.visible, true) -- after the last now
  pointer(w, red, "card.2", "pointer-enter")
  pointer(w, red, "zone.top", "pointer-up", 0); pointer(w, red, "card.4", "pointer-up", 0) -- A D B C
  eq({nodes()["marker.top"].props.visible, nodes()["slot.4"].style.left < nodes()["slot.2"].style.left}, {false, true})
  drag(w, red, 1, "zone.bottom"); drag(w, red, 3, "zone.bottom") -- D B on top; A then C on the bottom
  eq({inRow("top"), inRow("bottom")}, {{"marker.top", "slot.4", "slot.2"}, {"marker.bottom", "slot.1", "slot.3"}})
  lib(w, red, "done")
  eq(inPile("Red", "deck"), {"D", "B", "E", "F", "A", "C"})
end)

play("selected cards move together, by drag or by the zone's button, and keep their order", function(w)
  local red = duel(w)
  local deck = library(w, "Red", letters(8))
  use(w, red, deck, "Look", "X"); w.typed("6"); w.pass(0.3)
  local nodes = function() return libDoc(red).nodes end
  eq(nodes()["lib.bring.bottom"].props.visible, false)
  click(w, red, 5); click(w, red, 2); eq({nodes().picked.props.text, nodes()["lib.bring.bottom"].props.visible}, {"2 selected", true})
  drag(w, red, 5, "zone.bottom"); eq(nodes().picked.props.text, "") -- B and E go, in their order
  lib(w, red, "all"); lib(w, red, "invert"); eq(nodes().picked.props.text, "")
  click(w, red, 1); click(w, red, 6); click(w, red, 1); lib(w, red, "bring.grave") -- F
  lib(w, red, "invert"); lib(w, red, "none"); eq(nodes().picked.props.text, "")
  lib(w, red, "done")
  eq({inPile("Red", "deck"), inPile("Red", "grave")}, {{"A", "C", "D", "G", "H", "B", "E"}, {"F"}})
end)

play("in the window to choose for the bottom, a right click shows a card larger and doesn't choose it", function(w)
  local red = duel(w)
  library(w, "Red", letters(20))
  w.click(red, "mtg-seat", "opening.draw"); w.pass(3)
  w.click(red, "mtg-seat", "opening.mulligan"); w.pass(3); w.click(red, "mtg-seat", "opening.mulligan"); w.pass(3)
  w.click(red, "mtg-seat", "opening.keep"); w.pass(0.3)
  pointer(w, red, "card.2", "pointer-down", 1); pointer(w, red, "card.2", "pointer-up", 1)
  eq({libDoc(red).nodes["lib.zoom.off"].props.visible, libDoc(red).nodes["lib.done"].props.enabled}, {true, false})
end)

play("each card shows its place in its zone, and the zones scroll down, not sideways", function(w)
  local red = duel(w)
  use(w, red, library(w, "Red", letters(20)), "Scry", "X"); w.typed("20"); w.pass(0.3)
  local nodes = function() return libDoc(red).nodes end
  eq({nodes()["place.1"].props.text, nodes()["place.20"].props.text}, {"1", "20"})
  eq(nodes()["row.top"].style.width < nodes()["scroll.top"].style.width, true) -- nothing to scroll sideways to
  eq({nodes()["slot.2"].style.top, nodes()["slot.20"].style.top > nodes()["slot.1"].style.top}, {nodes()["slot.1"].style.top, true})
  drag(w, red, 20, "card.1"); drag(w, red, 3, "zone.bottom")
  eq({nodes()["place.20"].props.text, nodes()["place.1"].props.text, nodes()["place.3"].props.text}, {"1", "2", "1"})
end)

play("a card held at a zone's edge scrolls it, and stops when let go", function(w)
  local red = duel(w)
  use(w, red, library(w, "Red", letters(30)), "Look", "X"); w.typed("30"); w.pass(0.3)
  local o = MTG.Board.libraryWindow("Red")
  local nodes = function() return libDoc(red).nodes end
  eq(nodes()["lib.edge.top.down"].props.visible, false) -- nothing held
  pointer(w, red, "card.30", "pointer-down", 0); eq(nodes()["lib.edge.top.down"].props.visible, true)
  eq(nodes()["lib.edge.bottom.down"].props.visible, false) -- nothing to scroll there
  pointer(w, red, "card.30", "pointer-exit"); pointer(w, red, "edge.top.down", "pointer-enter"); w.pass(10)
  local last = o.scrolls[#o.scrolls]
  eq({last[1], last[2] > 0, last[3]}, {"scroll.top", true, "Red"})
  local far = #o.scrolls
  w.pass(2); eq(#o.scrolls, far) -- at the end it stops
  pointer(w, red, "edge.top.down", "pointer-exit"); pointer(w, red, "edge.top.up", "pointer-enter"); w.pass(12)
  eq(o.scrolls[#o.scrolls][2], 0)
  pointer(w, red, "card.1", "pointer-enter"); pointer(w, red, "card.30", "pointer-up", 0)
  eq(nodes()["place.30"].props.text, "1") -- dropped before the first
  local count = #o.scrolls; w.pass(2); eq(#o.scrolls, count)
end)

play("scry: Randomize puts one zone's cards in a random order and leaves the other alone", function(w)
  local red = duel(w)
  local deck = library(w, "Red", letters(12))
  use(w, red, deck, "Scry", "X"); w.typed("10"); w.pass(0.3)
  local nodes = function() return libDoc(red).nodes end
  eq({nodes()["lib.random.top"].props.icon, nodes()["lib.random.top"].props.label, nodes()["lib.random.bottom"].props.enabled}, {"shuffle-variant", "Randomize", false})
  for n = 7, 10 do drag(w, red, n, "zone.bottom") end
  local function order(zone) local out = {} for _, id in ipairs(nodes()["row." .. zone].children) do out[#out + 1] = id end return out end
  local bottom, moved = order("bottom"), false
  for _ = 1, 10 do lib(w, red, "random.top"); if table.concat(order("top")) ~= "marker.topslot.1slot.2slot.3slot.4slot.5slot.6" then moved = true end end
  eq({moved, order("bottom")}, {true, bottom})
  local top = {}
  for _, id in ipairs(order("top")) do top[#top + 1] = id end
  table.sort(top); eq(top, {"marker.top", "slot.1", "slot.2", "slot.3", "slot.4", "slot.5", "slot.6"})
  lib(w, red, "done")
  eq(#inPile("Red", "deck"), 12)
end)

play("only scry windows have Randomize, and the window is drawn smaller than it is made", function(w)
  local red = duel(w)
  use(w, red, library(w, "Red", letters(6)), "Look", 3)
  eq(libDoc(red).nodes["lib.random.top"], nil)
  lib(w, red, "close")
  use(w, red, library(w, "Red", letters(8)), "Scry", "X"); w.typed("6"); w.pass(0.3)
  local nodes = libDoc(red).nodes
  eq({nodes.root.style.height <= 630, nodes["slot.1"].style.top, nodes["slot.4"].style.top > nodes["slot.3"].style.top}, {true, nodes["slot.3"].style.top, true}) -- room above it for TTS's menu, and three cards in a row
  local top, bottom = nodes["lib.zone.top"].style, nodes["lib.zone.bottom"].style
  eq({bottom.top, bottom.left >= top.left + top.width}, {top.top, true}) -- Top on the left, Bottom on the right
end)

play("the library window fits the screen with the most cards, which scroll", function(w)
  local red = duel(w)
  use(w, red, library(w, "Red", letters(62)), "Look", "X"); w.typed("70"); w.pass(0.3)
  local nodes = libDoc(red).nodes
  eq({nodes["name.60"] ~= nil, nodes["name.61"], nodes["scroll.top"].component, nodes.root.style.height < 790}, {true, nil, "tts.scroll", true})
  eq(red.heard[#red.heard - 1], "You can look at 60 cards at once.")
end)
