-- Playmats. A seat stores a gallery name, a link, or "" for its colour's default.
local State = require("mtg.state")
local Mats = {}

local BASE = "https://raw.githubusercontent.com/chrismtz100/tts-mod/main/assets/mats/"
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
  return type(text) == "string" and text:match("^https?://[^%s/]+[^%s]*$") ~= nil
end

return Mats
