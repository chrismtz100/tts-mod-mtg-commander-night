-- Playmats. A seat stores a gallery name, a link, or "" for its colour's default.
local State = require("mtg.state")
local Mats = {}

local BASE = "https://raw.githubusercontent.com/chrismtz100/tts-mod/main/assets/playmats/"
Mats.GALLERY = {}
for i, name in ipairs({"Ember", "Tide", "Dune", "Grove", "Dusk", "Slate", "Moss", "Frost"}) do
  Mats.GALLERY[i] = {name = name, url = BASE .. name:lower() .. ".png"}
end

function Mats.url(mat, colour)
  for i, m in ipairs(Mats.GALLERY) do
    if mat == m.name or (mat == "" and State.COLORS[i] == colour) then return m.url end
  end
  return mat
end

function Mats.isLink(text)
  return type(text) == "string" and text:find("^https?://%w") ~= nil and not text:find("%s")
end

-- Two small patterns: TTS's Lua gives up on one that does both ends of a long link.
function Mats.trim(text)
  return (tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

return Mats
