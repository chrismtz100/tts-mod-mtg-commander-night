-- Guesses which cards someone means from part of a name, with Scryfall's card search. Pure data, no TTS calls.
local Tokens = require("mtg.tokens")
local Finder = {}

Finder.MOST = 8 -- suggestions shown at once
local SEARCH = "https://api.scryfall.com/cards/search?unique=cards&order=edhrec&q=" -- most used in Commander first

function Finder.encode(text)
  return (text:gsub("[^%w%-%._~]", function(c) return string.format("%%%02X", c:byte()) end))
end

-- The words of a name in small letters, without punctuation: "Urza's Saga" is urzas, saga.
local function words(text)
  local out = {}
  for word in text:lower():gsub("[^%w%s\128-\255/%-]", ""):gmatch("[^%s/%-]+") do out[#out + 1] = word end
  return out
end

-- The addresses to try, one after the other, until one has cards: first the words as typed, then only
-- how they start, in case of a typing mistake. Empty if there is too little to go on.
function Finder.urls(text)
  local typed, starts, first = {}, {}, nil
  for word in text:gsub('["\\]', " "):gmatch("%S+") do typed[#typed + 1] = 'name:"' .. word .. '"' end
  for _, word in ipairs(words(text)) do
    local plain = word:match("^%w+")
    if plain then
      starts[#starts + 1] = "name:/\\b" .. plain:sub(1, 3) .. "/"
      first = first or #plain > 1 and "name:/\\b" .. plain:sub(1, 2) .. "/"
    end
  end
  if #table.concat(words(text)) < 2 then return {} end
  local out = {}
  for _, query in ipairs({table.concat(typed, " "), table.concat(starts, " "), first or ""}) do
    if query ~= "" then out[#out + 1] = SEARCH .. Finder.encode(query .. " game:paper") end
  end
  return out
end

-- How many letters must change to turn a into b, or into the start of b if that is fewer.
local function distance(a, b)
  local row = {}
  for j = 0, #b do row[j] = j end
  for i = 1, #a do
    local corner = row[0]
    row[0] = i
    for j = 1, #b do
      local change = corner + (a:byte(i) == b:byte(j) and 0 or 1)
      corner = row[j]
      row[j] = math.min(change, row[j] + 1, row[j - 1] + 1)
    end
  end
  local least = row[#b]
  for j = 0, #b do least = math.min(least, row[j] + 0.5) end -- a whole word is a little better than a start
  return least
end

-- How well a name fits what was typed; smaller is better. nil if it is too far off.
local function misfit(typed, name, guessing)
  local theirs, sum, letters = words(name), 0, 0
  if not guessing then
    for face in (name .. " // "):gmatch("(.-) // ") do
      if table.concat(words(face), " ") == table.concat(typed, " ") then return 0 end
    end
    for _, word in ipairs(typed) do
      local starts = false
      for _, w in ipairs(theirs) do starts = starts or w:sub(1, #word) == word end
      if not starts then return 2 end
    end
    return 1
  end
  for _, word in ipairs(typed) do
    local least = #word
    for _, w in ipairs(theirs) do least = math.min(least, distance(word, w)) end
    sum, letters = sum + least, letters + #word
  end
  if sum <= math.max(2, letters / 3) then return sum end
end

-- The best suggestions in Scryfall's answer, as cards. guessing: the words as typed had no cards.
function Finder.best(text, reply, guessing)
  local typed, fits = words(text), {}
  for i, card in ipairs(type(reply.data) == "table" and reply.data or {}) do
    local fit = card.layout ~= "art_series" and misfit(typed, card.name or "", guessing)
    if fit then fits[#fits + 1] = {card = card, fit = fit, i = i} end
  end
  table.sort(fits, function(a, b) if a.fit ~= b.fit then return a.fit < b.fit end return a.i < b.i end)
  local found = {}
  for i = 1, math.min(Finder.MOST, #fits) do found[i] = fits[i].card end
  return Tokens.unique({{data = found}})
end

return Finder
