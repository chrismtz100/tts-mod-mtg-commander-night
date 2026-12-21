-- Everyday card tools: draw, untap and reading commander names.
local Layout = require("mtg.layout")
local State = require("mtg.state")
local Mover = require("mtg.mover")
local Board = require("mtg.board")
local Cards = require("mtg.cards")
local SeatPanel = require("mtg.panels.seat")
local Tools = {}

local function cards(s, colour, visit)
  local pose = Layout.compute(s).seats[colour]
  for _, o in ipairs(Mover.looseObjects()) do
    if o.type == "Card" or o.type == "Deck" then
      local p = o.getPosition()
      local lx, lz = Layout.toLocal(pose, p.x, p.z)
      if math.abs(lx) <= Layout.W / 2 and math.abs(lz) <= Layout.D / 2 then visit(o, lx, lz, pose) end -- not the side boards
    end
  end
end

-- Deals the top card of the pile on the deck spot. Returns false if nothing is there.
function Tools.draw(s, colour)
  local pile = nil
  cards(s, colour, function(o, lx, lz)
    if SeatPanel.spotAt(lx, lz) == "deck" and (not pile or o.getPosition().y > pile.getPosition().y) then pile = o end
  end)
  if pile then pile.deal(1, colour) end
  return pile ~= nil
end

-- How many cards lie on each seat's deck, grave and exile: {[colour] = {deck = n, grave = n, exile = n}}.
-- What someone is holding over a spot is not on it. things: what is on the table, if that is known.
function Tools.pileCounts(s, things)
  local out, seats = {}, Layout.compute(s).seats
  for colour in pairs(s.seats) do out[colour] = {deck = 0, grave = 0, exile = 0} end
  for _, o in ipairs(things or Mover.looseObjects()) do
    if (o.type == "Card" or o.type == "Deck") and not o.held_by_color then
      local p = o.getPosition()
      local colour = Layout.seatAt(seats, p.x, p.z)
      local counts = colour and out[colour]
      if counts then
        local spot = SeatPanel.spotAt(Layout.toLocal(seats[colour], p.x, p.z))
        if counts[spot] then counts[spot] = counts[spot] + (o.type == "Deck" and #o.getObjects() or 1) end
      end
    end
  end
  return out
end

-- Straightens the cards on the mat without flipping them. Cards on the marked spots are left alone.
function Tools.untap(s, colour)
  cards(s, colour, function(o, lx, lz, pose)
    if o.type == "Card" and not o.locked and not o.held_by_color and lz >= SeatPanel.MAT_BOTTOM
      and not SeatPanel.spotAt(lx, lz, s.seats[colour].partner) then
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
  local lx, lz = Layout.toLocal(seats[colour], p.x, p.z)
  local spot = SeatPanel.spotAt(lx, lz, s.seats[colour].partner)
  local i = spot == "cmdr1" and 1 or spot == "cmdr2" and 2
  local name = o.getName():match("^[^\n]+")
  if i and name then return colour, i, name end
end

-- The seat and the spot something lies on, if any.
local function whereIs(s, o)
  local p, seats = o.getPosition(), Layout.compute(s).seats
  local colour = Layout.seatAt(seats, p.x, p.z)
  if not colour then return end
  local lx, lz = Layout.toLocal(seats[colour], p.x, p.z)
  return colour, SeatPanel.spotAt(lx, lz, s.seats[colour].partner)
end

-- With a partner, two single cards that overlap on the command spots must stay two cards.
function Tools.mayMerge(s, under, card)
  if under.type ~= "Card" or card.type ~= "Card" then return true end
  for _, o in ipairs({under, card}) do
    local colour, spot = whereIs(s, o)
    if colour and s.seats[colour].partner and (spot == "cmdr1" or spot == "cmdr2") then return false end
  end
  return true
end

-- Puts the commander on top of the partner, whichever was placed first.
function Tools.stackCommanders(s, colour)
  if not s.seats[colour].partner then return end
  local on = {cmdr1 = {}, cmdr2 = {}}
  cards(s, colour, function(o, lx, lz)
    local list = on[SeatPanel.spotAt(lx, lz, true)]
    if list then list[#list + 1] = o end
  end)
  local front, back = on.cmdr1[1], on.cmdr2[1]
  if #on.cmdr1 ~= 1 or #on.cmdr2 ~= 1 or front.held_by_color or back.held_by_color then return end
  local f, b = front.getPosition(), back.getPosition()
  if f.y > b.y then return end
  back.setPosition({b.x, Board.SURFACE_Y + 0.014, b.z})
  front.setPosition({f.x, Board.SURFACE_Y + 0.08, f.z})
end

-- Cards are 5% larger than TTS makes them. One that someone gave another size is left alone.
function Tools.fitCard(o)
  if o.type ~= "Card" and o.type ~= "Deck" then return end
  local size = o.getScale()
  for _, old in ipairs({1, Cards.OLD_SCALE}) do -- TTS's own size, or from before the boards became 32 wide
    if math.abs(size.x - old) < 0.001 and math.abs(size.z - old) < 0.001 then return o.setScale({Cards.SCALE, size.y, Cards.SCALE}) end
  end
end

-- Puts everything on a seat and in its hand into one bag among the extra pieces, in one frame,
-- so nothing is seen on the way. Returns the number of things bagged.
function Tools.bagSeat(s, colour, name)
  local pose, things = Layout.compute(s).seats[colour], {}
  for _, o in ipairs(Mover.looseObjects()) do
    local p = o.getPosition()
    local lx, lz = Layout.toLocal(pose, p.x, p.z)
    if math.abs(lx) <= Layout.HALF and math.abs(lz) <= Layout.D / 2 then things[#things + 1] = o end
  end
  for _, o in ipairs(Player[colour].getHandObjects(1)) do things[#things + 1] = o end
  if #things == 0 then return 0 end

  local contents = {}
  for i, o in ipairs(things) do contents[i] = o.getData() end
  local after = State.load(State.save(s)) -- the bag must be clear of the table as it will be without this seat
  State.removeSeat(after, colour)
  local bags, layout, now = {}, Layout.compute(after), Layout.compute(s)
  for i, o in ipairs(getObjectsWithTag("removed-seat")) do -- a bag put on a bag would go inside it
    local p = o.getPosition()
    local bx, bz = Layout.loose(now, layout, p.x, p.z, bags)
    bags[i] = {x = bx, z = bz}
  end
  local x, z = Layout.spare(layout, bags)
  spawnObjectData({data = {Name = "Bag", Nickname = name .. "'s cards", Locked = true,
    Tags = {"removed-seat", Mover.MOVING}, -- waits above the table; the move sets it down at the end
    Transform = {posX = x, posY = 6, posZ = z, rotX = 0, rotY = 0, rotZ = 0, scaleX = 1, scaleY = 1, scaleZ = 1},
    ColorDiffuse = {r = 0.42, g = 0.29, b = 0.2}, ContainedObjects = contents}})
  for _, o in ipairs(things) do o.destruct() end
  return #things
end

-- Older saves may have a deck importer that drops decks on the rows of buttons below the mat. Lift anything that appears there
-- by itself onto the mat. The side columns are left alone.
function Tools.liftImported(s, o)
  if o.type ~= "Card" and o.type ~= "Deck" then return end
  local p, seats = o.getPosition(), Layout.compute(s).seats
  local colour = Layout.seatAt(seats, p.x, p.z)
  if not colour or o.held_by_color then return end
  local lx, lz = Layout.toLocal(seats[colour], p.x, p.z)
  if lz >= SeatPanel.MAT_BOTTOM or lx < Layout.MAT_LEFT or lx > Layout.MAT_RIGHT or p.y < 0 then return end
  local x, z = Layout.toWorld(seats[colour], lx, lz + 10)
  o.setPosition({x, math.max(p.y, 1.5), z})
end

return Tools
