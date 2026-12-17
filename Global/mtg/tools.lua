-- Everyday card tools: draw, untap and reading commander names.
local Layout = require("mtg.layout")
local State = require("mtg.state")
local Mover = require("mtg.mover")
local SeatPanel = require("mtg.panels.seat")
local Tools = {}

local function cards(s, colour, visit)
  local pose = Layout.compute(s).seats[colour]
  for _, o in ipairs(Mover.looseObjects()) do
    if o.type == "Card" or o.type == "Deck" then
      local p = o.getPosition()
      local lx, lz = Layout.toLocal(pose, p.x, p.z)
      if math.abs(lx) <= Layout.W / 2 and math.abs(lz) <= Layout.D / 2 then visit(o, lx, lz, pose) end
    end
  end
end

-- Deals the top card of the pile on the deck spot. Returns false if nothing is there.
function Tools.draw(s, colour)
  local pile
  cards(s, colour, function(o, lx, lz)
    if SeatPanel.spotAt(lx, lz) == "deck" and (not pile or o.getPosition().y > pile.getPosition().y) then pile = o end
  end)
  if pile then pile.deal(1, colour) end
  return pile ~= nil
end

-- Straightens the cards on the mat without flipping them. Cards on the marked spots are left alone.
function Tools.untap(s, colour)
  cards(s, colour, function(o, lx, lz, pose)
    if o.type == "Card" and not o.locked and not o.held_by_color and lz >= SeatPanel.MAT_BOTTOM
      and not SeatPanel.spotAt(lx, lz) then
      local r, yaw = o.getRotation(), (pose.yaw + 180) % 360
      if math.abs((r.y - yaw + 180) % 360 - 180) > 1 then o.setRotationSmooth({r.x, yaw, r.z}) end
    end
  end)
end

-- If this card lies on a command spot, returns the seat's colour, which spot (1 or 2) and the name.
function Tools.commanderAt(s, o)
  local p = o.getPosition()
  local seats = Layout.compute(s).seats
  local colour = Layout.seatAt(seats, p.x, p.z)
  if not colour or o.type ~= "Card" or o.is_face_down then return end
  local spot = SeatPanel.spotAt(Layout.toLocal(seats[colour], p.x, p.z))
  local i = spot == "cmdr1" and 1 or spot == "cmdr2" and s.seats[colour].partner and 2
  local name = o.getName():match("^[^\n]+")
  if i and name then return colour, i, name end
end

-- Puts everything on a seat and in its hand into one bag in the middle of the table, in one frame,
-- so nothing is seen on the way. Returns the number of things bagged.
function Tools.bagSeat(s, colour, name)
  local pose, things = Layout.compute(s).seats[colour], {}
  for _, o in ipairs(Mover.looseObjects()) do
    local p = o.getPosition()
    local lx, lz = Layout.toLocal(pose, p.x, p.z)
    if math.abs(lx) <= Layout.W / 2 and math.abs(lz) <= Layout.D / 2 then things[#things + 1] = o end
  end
  for _, o in ipairs(Player[colour].getHandObjects(1)) do things[#things + 1] = o end
  if #things == 0 then return 0 end

  local contents = {}
  for i, o in ipairs(things) do contents[i] = o.getData() end
  local after = State.load(State.save(s)) -- the bag must be clear of the table as it will be without this seat
  State.removeSeat(after, colour)
  local bags, layout = {}, Layout.compute(after)
  for i, o in ipairs(getObjectsWithTag("removed-seat")) do -- a bag put on a bag would go inside it
    local p = o.getPosition()
    local bx, bz = Layout.keepOn(layout, p.x, p.z)
    bags[i] = {x = bx, z = bz}
  end
  local x, z = Layout.clearSpare(after, bags)
  spawnObjectData({data = {Name = "Bag", Nickname = name .. "'s cards", Locked = true,
    Tags = {"removed-seat", Mover.MOVING}, -- waits above the table; the move sets it down at the end
    Transform = {posX = x, posY = 6, posZ = z, rotX = 0, rotY = 0, rotZ = 0, scaleX = 1, scaleY = 1, scaleZ = 1},
    ColorDiffuse = {r = 0.42, g = 0.29, b = 0.2}, ContainedObjects = contents}})
  for _, o in ipairs(things) do o.destruct() end
  return #things
end

-- The importer drops decks on the rows of buttons below the mat. Lift anything that appears there
-- by itself onto the mat.
function Tools.liftImported(s, o)
  if o.type ~= "Card" and o.type ~= "Deck" then return end
  local p, seats = o.getPosition(), Layout.compute(s).seats
  local colour = Layout.seatAt(seats, p.x, p.z)
  if not colour or o.held_by_color then return end
  local lx, lz = Layout.toLocal(seats[colour], p.x, p.z)
  if lz >= SeatPanel.MAT_BOTTOM then return end
  local x, z = Layout.toWorld(seats[colour], lx, lz + 10)
  o.setPosition({x, math.max(p.y, 1.5), z})
end

return Tools
