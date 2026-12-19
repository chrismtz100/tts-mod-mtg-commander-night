-- The Commander decks Wizards of the Coast has sold, as Moxfield lists them. Pure data, no TTS calls.
local Prebuilts = {MOST = 8, PAGES = 20} -- decks shown at once; pages asked for at most

function Prebuilts.url(page)
  return "https://api2.moxfield.com/v2/decks/search?pageNumber=" .. page
    .. "&pageSize=100&sortType=created&sortDirection=Descending&authorUserNames=WizardsOfTheCoast&fmt=commanderPrecons"
end

function Prebuilts.link(deck) return "https://moxfield.com/decks/" .. deck.id end

-- "Temur Roar (Tarkir Dragonstorm Commander Precon Decklist)" is Temur Roar, of Tarkir Dragonstorm.
local function split(title)
  title = title:gsub("%s+", " ")
  local name, set = title:match("^(.-) ?%(([^()]*)%) ?$")
  if not name or name == "" then return title, "" end
  set = set:gsub(" ?Decklist$", ""):gsub(" ?Precon$", "")
  return name, (set:gsub(" Commander$", ""))
end

-- Small letters and numbers only, so that "collectors" finds Collector's.
local function plain(text) return (text:lower():gsub("[^%w%s\128-\255]", "")) end

-- One answer: its decks {id, name, set, words}, and how many pages there are. Nil if it isn't a list of decks.
function Prebuilts.read(data)
  if type(data) ~= "table" or type(data.data) ~= "table" then return nil end
  local decks = {}
  for _, d in ipairs(data.data) do
    if type(d) == "table" and type(d.publicId) == "string" and type(d.name) == "string" then
      local name, set = split(d.name)
      decks[#decks + 1] = {id = d.publicId, name = name, set = set, words = plain(d.name)}
    end
  end
  return decks, math.min(tonumber(data.totalPages) or 1, Prebuilts.PAGES)
end

-- The decks that have every word of the text in their name or set, in the order of the list.
function Prebuilts.search(decks, text)
  local out = {}
  for _, deck in ipairs(decks) do
    local fits = true
    for word in plain(text):gmatch("%S+") do fits = fits and deck.words:find(word, 1, true) ~= nil end
    if fits then out[#out + 1] = deck end
  end
  return out
end

return Prebuilts
