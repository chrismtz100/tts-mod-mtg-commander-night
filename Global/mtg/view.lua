-- What people see around the table: each player's camera, and the room in the background.
local Layout = require("mtg.layout")
local Board = require("mtg.board")
local View = {}

View.FIREPLACE = Board.BASE .. "fireplace.jpg"

-- Points a player's camera at their own seat. Spectators are left where they are.
function View.center(s, player)
  local view = Layout.view(s, player.color)
  if view then player.lookAt(view) end
end

-- TTS's Space key always goes to the middle of the world, and scripts can't change that. So each
-- player binds this to Space too. Aiming must come a few frames later, or TTS's own reset wins.
function View.addHotkey(getState)
  addHotkey("Center on my seat", function(colour)
    Wait.frames(function()
      if Player[colour].seated then View.center(getState(), Player[colour]) end
    end, 3)
  end)
end

-- Only replaces the background this table used to come with, never one the host has picked.
function View.background()
  local custom = Backgrounds.getCustomURL()
  if (custom == nil or custom == "") and Backgrounds.getBackground() == "Sky_Sunset" then
    Backgrounds.setCustomURL(View.FIREPLACE)
  end
end

return View
