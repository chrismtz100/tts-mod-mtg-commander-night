-- A picture frame for a playmat from the player's own computer. A script can't open files there,
-- but TTS's Custom window can: drop a file on Image or pick one with its folder, then Apply. TTS puts
-- it in the player's Steam Cloud and spawns the frame again with the new link, and Global hands that
-- link to the seat's playmat.
-- A frame with no picture opens that window by itself, but on the screen of whoever spawned it: the
-- host, since scripts run there. Closing it unapplied deletes the frame. So only the host's own frame
-- starts blank; anyone else's shows their playmat as it is, and they open Custom themselves.
local Board = require("mtg.board")
local Layout = require("mtg.layout")
local Frame = {}

Frame.TAG = "mtg-frame"
Frame.HOW = "Right-click this frame, then More Actions > Edit Custom. Drop your picture on Image, or pick it " ..
  "with the folder beside it, and press Apply. It goes on your playmat."
Frame.HOW_OPEN = "In the Custom Tile window, drop your picture on Image, or pick it with the folder beside it, " ..
  "and press Apply. It goes on your playmat."

local SIZE = Layout.MAT_W / 8 -- half its width, in inches: about a quarter of the mat

-- Where a seat's frame goes: the middle of its mat, a little above it.
function Frame.place(state, colour)
  local pose = Layout.compute(state).seats[colour]
  local x, z = Layout.toWorld(pose, Layout.MAT_X, Layout.MAT_BOTTOM + Layout.MAT_D / 2)
  return {x = x, y = Board.SURFACE_Y + 0.5, z = z, yaw = pose.yaw}
end

-- What TTS spawns one from. picture: what it shows first, "" for none.
function Frame.data(colour, at, picture)
  return {Name = "Custom_Tile", Nickname = "Your playmat picture", Description = Frame.HOW, Memo = colour,
    Tags = {Frame.TAG}, Grid = false, Snap = false, ColorDiffuse = {r = 1, g = 1, b = 1},
    Transform = {posX = at.x, posY = at.y, posZ = at.z, rotX = 0, rotY = at.yaw, rotZ = 0,
      scaleX = SIZE, scaleY = 1, scaleZ = SIZE * 7 / 12},
    CustomImage = {ImageURL = picture or "", ImageSecondaryURL = "", ImageScalar = 1, WidthScale = 0,
      CustomTile = {Type = 0, Thickness = 0.1, Stackable = false, Stretch = true}}}
end

-- The seat's frame, if there is one.
function Frame.of(colour)
  for _, o in ipairs(getObjectsWithTag(Frame.TAG)) do
    if o.memo == colour and not o.isDestroyed() then return o end
  end
end

-- The picture a frame shows now, or "" if none.
function Frame.picture(o)
  local custom = o.getCustomObject() or {}
  return tostring(custom.image or "")
end

return Frame
