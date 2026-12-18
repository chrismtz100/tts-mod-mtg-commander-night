-- Playmats. A seat stores a gallery key or a link. A new seat starts with "" and is dealt a random mat that no
-- other seat has (Mats.deal).
-- The gallery is official Magic: The Gathering art from Wizards of the Coast's wallpapers (see
-- assets/make_art_mats.py, which has the same keys). The first eight are the seats' defaults, in State.COLORS order.
local State = require("mtg.state")
local Mats = {}

local BASE = "https://raw.githubusercontent.com/chrismtz100/tts-mod-mtg-commander-night/main/assets/playmats/art/"
Mats.GALLERY = {}
for i, m in ipairs({
  {"demonic-ruckus", "Demonic Ruckus", "Andrew Mar"},                    -- Red
  {"grand-arbiter", "Grand Arbiter Augustin IV", "Zoltan Boros & Gabor Szikszai"}, -- Blue
  {"baldurs-gate", "Baldur's Gate", "Titus Lunter"},                     -- White
  {"beanstalk-wurm", "Beanstalk Wurm", "Aldo Dominguez"},                -- Green
  {"gishath", "Gishath, Sun's Avatar", "Zack Stella"},                   -- Orange
  {"ashiok", "Ashiok, Wicked Manipulator", "Raymond Swanland"},          -- Purple
  {"zacama", "Zacama, Primal Calamity", "Bastien Grivet"},               -- Yellow
  {"calamity-of-the-titans", "Calamity of the Titans", "Svetlin Velinov"}, -- Pink
  {"wrenn-and-six", "Wrenn and Six", "Chase Stone"},
  {"senseis-top", "Sensei's Divining Top", "Michael Sutfin"},
  {"mana-vault", "Mana Vault", "Christine Choi"},
  {"kozilek", "Kozilek, Butcher of Truth", "Michael Komarck"},
  {"emrakul", "Emrakul, the Exigent Doom", "Princess Hidir"},
  {"lightning-helix", "Lightning Helix", "Eli Minaya"},
  {"vraska", "Vraska, the Silencer", "Kieran Yanner"},
  {"rakdos", "Rakdos, Patron of Chaos", "Joshua Raphael"},
  {"edgewall-inn", "Edgewall Inn", "Alayna Danner"},
  {"talion", "Talion, the Kindly Lord", "Justyna Dura"},
  {"tasha", "Tasha, the Witch Queen", "Martina Fáčová"},
  {"huatli", "Huatli, Poet of Unity", "Tyler Jacobson"},
  {"narci", "Narci, Fable Singer", "Miranda Meeks"},
  {"nissa", "Nissa, Leyline Tamer", "Justyna Dura"},
  {"step-between-worlds", "Step Between Worlds", "Chris Ostrowski"},
  {"hulking-raptor", "Hulking Raptor", "Néstor Ossandón Leal"},
  {"szarekh", "Szarekh, the Silent King", "Anton Solovianchyk"},
}) do
  Mats.GALLERY[i] = {key = m[1], name = m[2], artist = m[3], url = BASE .. m[1] .. ".jpg", thumb = BASE .. "thumbs/" .. m[1] .. ".jpg"}
end

-- The gallery entry a seat's mat setting stands for, or nil for a link. Anything else, such as the name of
-- a plain mat from before the art gallery, is the colour's default.
function Mats.entry(mat, colour)
  if Mats.isLink(mat) then return nil end
  for _, m in ipairs(Mats.GALLERY) do if m.key == mat then return m end end
  for i, c in ipairs(State.COLORS) do if c == colour then return Mats.GALLERY[i] end end
  return Mats.GALLERY[1]
end

-- Whether a seat's mat setting is a real choice: a link or a gallery key.
function Mats.isChosen(mat)
  if Mats.isLink(mat) then return true end
  for _, m in ipairs(Mats.GALLERY) do if m.key == mat then return true end end
  return false
end

-- Gives each seat without a mat (new, or from an older save) a random one that no other seat has.
-- random(n) gives a whole number from 1 to n; it is math.random unless a test gives another.
function Mats.deal(s, random)
  random = random or math.random
  local taken = {}
  for _, colour in ipairs(s.order) do
    local seat = s.seats[colour]
    if seat and Mats.isChosen(seat.mat) then taken[seat.mat] = true end
  end
  for _, colour in ipairs(s.order) do
    local seat = s.seats[colour]
    if seat and not Mats.isChosen(seat.mat) then
      local free = {}
      for _, m in ipairs(Mats.GALLERY) do if not taken[m.key] then free[#free + 1] = m.key end end
      if #free == 0 then for _, m in ipairs(Mats.GALLERY) do free[#free + 1] = m.key end end
      seat.mat = free[random(#free)]
      taken[seat.mat] = true
    end
  end
end

function Mats.url(mat, colour)
  local m = Mats.entry(mat, colour)
  return m and m.url or mat
end

function Mats.isLink(text)
  return type(text) == "string" and text:find("^https?://%w") ~= nil and not text:find("%s")
end

-- Two small patterns: TTS's Lua gives up on one that does both ends of a long link.
function Mats.trim(text)
  return (tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

return Mats
