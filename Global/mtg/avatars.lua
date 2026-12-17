-- Steam profile pictures. TTS gives scripts a Steam ID but no picture, so this reads the address
-- from Steam's own public page for that ID. Nothing else is sent, and nothing is saved.
local Avatars = {}

local known = {} -- steam id -> address, or false while asking and when there is none

function Avatars.page(steam) return "https://steamcommunity.com/profiles/" .. steam .. "/?xml=1" end

-- The picture's address in Steam's answer. Only Steam's own picture servers are accepted.
function Avatars.read(xml)
  if type(xml) ~= "string" then return nil end
  local url = xml:match("<avatarFull>%s*<!%[CDATA%[(.-)%]%]>") or xml:match("<avatarFull>%s*(https://[^<%s]+)")
  if url and url:find("^https://[%w%.%-]+%.steamstatic%.com/[%w%._/%-]+%.jpg$") then return url end
end

function Avatars.url(steam) return known[steam] or nil end

-- Looks a player up, once. `ready` is called if there is a picture.
function Avatars.want(steam, ready)
  if known[steam] ~= nil or not tostring(steam):find("^%d+$") then return end
  known[steam] = false
  WebRequest.get(Avatars.page(steam), function(response)
    if not response or response.is_error then return end
    local url = Avatars.read(response.text)
    if url then known[steam] = url; ready() end
  end)
end

return Avatars
