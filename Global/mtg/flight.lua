-- The paths of things the script moves by itself. Points are {x, y, z}, and t goes from 0 to 1. No TTS calls.
local Flight = {}

local function mix(a, b, t) return a + (b - a) * t end

-- Through the air, `height` above the higher end at its top.
function Flight.arc(from, to, t, height)
  if t <= 0 then return {from[1], from[2], from[3]} end
  if t >= 1 then return {to[1], to[2], to[3]} end
  local top = math.max(from[2], to[2]) + height
  local up, down = math.sqrt(top - from[2]), math.sqrt(top - to[2])
  local d = (up + down) * t - up
  return {mix(from[1], to[1], t), top - d * d, mix(from[3], to[3], t)}
end

-- One and a half turns into the centre, faster and faster. Also returns the size: 1 at first, 0.05 at the end.
function Flight.spiral(from, centre, t)
  local pull = t * t
  local a, left = 3 * math.pi * pull, 1 - pull
  local dx, dz = from[1] - centre[1], from[3] - centre[3]
  return {centre[1] + left * (dx * math.cos(a) - dz * math.sin(a)), mix(from[2], centre[2], pull) + 1.2 * math.sin(math.pi * t),
    centre[3] + left * (dx * math.sin(a) + dz * math.cos(a))}, mix(1, 0.05, pull)
end

-- Outwards from the centre and up, slower and slower. inside(x, z): whether it may be there. It stops at the last such place.
function Flight.blast(from, centre, t, inside)
  local dx, dz = from[1] - centre[1], from[3] - centre[3]
  local far = math.sqrt(dx * dx + dz * dz)
  if far < 0.01 then dx, dz, far = 1, 0, 1 end
  local push = 14 * (1 - (1 - t) * (1 - t))
  local function at(d) return from[1] + dx / far * d, from[3] + dz / far * d end
  local x, z = at(push)
  if not inside(x, z) then
    local good, bad = 0, push
    for _ = 1, 12 do
      local d = (good + bad) / 2
      local px, pz = at(d)
      if inside(px, pz) then good = d else bad = d end
    end
    x, z = at(good)
  end
  return {x, from[2] + 7 * (1 - (1 - t) * (1 - t)), z}
end

-- Which way to face to look along dx, dz: degrees clockwise from +z.
function Flight.heading(dx, dz)
  if dz == 0 then return dx < 0 and 270 or dx > 0 and 90 or 0 end
  return (math.deg(math.atan(dx / dz)) + (dz < 0 and 180 or 0)) % 360
end

return Flight
