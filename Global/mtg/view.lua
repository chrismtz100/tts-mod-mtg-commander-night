-- What people see around the table: each player's camera, the light, and the room in the background.
local Layout = require("mtg.layout")
local Board = require("mtg.board")
local View = {}

-- What the host can choose from in the settings. The first is what a new table has.
View.BACKGROUNDS = {
  {key = "tavern", name = "Tavern"},
  {key = "library", name = "Library"},
  {key = "forest", name = "Forest"},
  {key = "castle", name = "Castle"},
  {key = "hoard", name = "Dragon"},
}
local FORMER = {} -- pictures this table came with before, still in older saves -> the one to show instead
for _, b in ipairs(View.BACKGROUNDS) do
  local path = Board.BASE .. "backgrounds/"
  b.url, b.thumb = path .. b.key .. "-8k.jpg", path .. "thumbs/" .. b.key .. ".jpg"
  FORMER[path .. b.key .. ".jpg"] = b.url
end
FORMER[Board.BASE .. "fireplace.jpg"], FORMER[Board.BASE .. "tavern.jpg"] = View.BACKGROUNDS[1].url, View.BACKGROUNDS[1].url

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

-- Only replaces the backgrounds this table used to come with, never one the host has picked.
function View.background()
  local custom = Backgrounds.getCustomURL()
  if custom == nil or custom == "" then
    if Backgrounds.getBackground() == "Sky_Sunset" then Backgrounds.setCustomURL(View.BACKGROUNDS[1].url) end
  elseif FORMER[custom] then
    Backgrounds.setCustomURL(FORMER[custom])
  end
end

-- TTS saves the background with the table, so it isn't kept in the state.
function View.setBackground(key)
  for _, b in ipairs(View.BACKGROUNDS) do
    if b.key == key then Backgrounds.setCustomURL(b.url) end
  end
end

-- The key of the background that shows now, or nil if it is one of the host's own.
function View.shown()
  local custom = Backgrounds.getCustomURL()
  for _, b in ipairs(View.BACKGROUNDS) do if b.url == custom then return b.key end end
end

-- The light this table used to come with took its colour from the background picture, which made
-- white things look lavender. This is warm and nearly neutral. A light the host has set up is kept.
function View.light()
  if Lighting.ambient_type ~= 1 then return end
  Lighting.ambient_type = 2
  Lighting.setAmbientSkyColor({r = 0.56, g = 0.53, b = 0.49})
  Lighting.setAmbientEquatorColor({r = 0.46, g = 0.43, b = 0.39})
  Lighting.setAmbientGroundColor({r = 0.32, g = 0.29, b = 0.26})
  Lighting.setLightColor({r = 1, g = 0.96, b = 0.89})
  Lighting.apply()
end

return View
