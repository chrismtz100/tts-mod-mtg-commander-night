-- Turns cards into the data TTS spawns objects from. Pure data; of TTS it uses only JSON.
local Cards = {}

Cards.SCALE = 1.4 -- TTS's own size is 1; next to the 32 inch mat, a card looks as it does on a real 24 inch one
Cards.OLD_SCALE = 1.05 -- what cards were before the boards became 32 wide; loading a save makes them SCALE
Cards.W, Cards.D = 2.2 * Cards.SCALE, 3.06 * Cards.SCALE -- a card's width and length on the table

-- The official Magic card back (from Scryfall), kept here because Scryfall refuses TTS's picture requests
Cards.BACK = "https://raw.githubusercontent.com/chrismtz100/tts-mod-mtg-commander-night/main/assets/mtg-cardback.jpg"

-- On every card: it keeps the card's facts and what players added (see cardplay.lua), and passes presses on.
-- Other scripts read `saved` with getVar: call gives nothing back.
Cards.SCRIPT = [[
saved = ""
function onLoad(state)
  saved = state or ""
  Wait.frames(function() Global.call("onCardReady", {card = self}) end, 1)
end
function onSave() return saved end
function keep(t) saved = t.saved; self.script_state = saved end
function act(player, event)
  Global.call("onCardAction", {object = self, actor = player.color, steam = player.steam_id, host = player.host,
    id = event.id, event = event.event, value = event.value})
end]]

function Cards.shuffle(list)
  for i = #list, 2, -1 do
    local j = math.random(i)
    list[i], list[j] = list[j], list[i]
  end
  return list
end

-- at = {x, y, z, yaw, down}; down means face down.
local function transform(at, size)
  size = size or Cards.SCALE
  return {posX = at.x, posY = at.y, posZ = at.z, rotX = 0, rotY = at.yaw, rotZ = at.down and 180 or 0, scaleX = size, scaleY = 1, scaleZ = size}
end

-- Every picture needs a number of its own within the pile.
local function single(n, name, kind, face, back, at, facts)
  return {LuaScript = facts and Cards.SCRIPT, LuaScriptState = facts and JSON.encode({facts = facts}), Name = "Card", Nickname = name .. (kind ~= "" and "\n" .. kind or ""), Transform = transform(at), CardID = n * 100,
    Hands = true, SidewaysCard = false, CustomDeck = {[tostring(n)] = {FaceURL = face, BackURL = back, NumWidth = 1, NumHeight = 1,
      BackIsHidden = true, UniqueBack = false, Type = 0}}}
end

-- One object for these cards: a card, or a deck if there are more. A two-sided card's other face is
-- its second state, so its back stays an ordinary card back.
function Cards.pile(cards, back, at)
  back = back ~= "" and back or Cards.BACK
  local contents, ids, pictures, n = {}, {}, {}, 0
  for i, card in ipairs(cards) do
    n = n + 1
    local o = single(n, card.name, card.type or "", card.front, back, at, card.facts)
    ids[i], pictures[tostring(n)] = o.CardID, o.CustomDeck[tostring(n)]
    if card.back then
      n = n + 1
      o.States = {["2"] = single(n, card.backName, card.backType or "", card.back, back, at, card.backFacts)}
    end
    contents[i] = o
  end
  if #contents == 1 then return contents[1] end
  return {Name = "Deck", Transform = transform(at), Hands = false, SidewaysCard = false, DeckIDs = ids,
    CustomDeck = pictures, ContainedObjects = contents}
end

-- From TTS's data of a card, another one like it without what was added.
function Cards.copy(data, at)
  local size = data.Transform.scaleX
  data.GUID, data.Locked, data.Transform = nil, false, transform(at, size)
  local function fresh(side)
    local saved = side.LuaScriptState
    if saved and saved ~= "" then side.LuaScriptState = JSON.encode({facts = JSON.decode(saved).facts}) end
  end
  fresh(data)
  for _, side in pairs(data.States or {}) do fresh(side) end
  return data
end

-- A face-up pile of these tokens that never runs out: see refill.lua. A deck that is down to one card is
-- no longer a deck, so a few tokens are repeated until the pile is tall enough to take several at once.
local TALL = 10
function Cards.tokens(cards, back, at, name)
  local copies, list = math.ceil(TALL / #cards), {}
  for i = copies * #cards, 1, -1 do list[#list + 1] = cards[(i - 1) % #cards + 1] end -- the last one is on top
  local pile = Cards.pile(list, back, at)
  for i, card in ipairs(list) do pile.ContainedObjects[i].Memo = card.id end
  pile.Nickname, pile.Memo = name, "tokens:" .. copies
  pile.Description = "Drag a token off the top, or right-click and Search to pick one. It never runs out."
  return pile
end

return Cards
