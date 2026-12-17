-- Everyday card tools: draw, untap and reading commander names.
local Layout = require("mtg.layout")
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

return Tools
