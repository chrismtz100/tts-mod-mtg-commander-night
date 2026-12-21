local Meshes = dofile("assets/make_meshes.lua")
local Things = dofile("assets/make_things.lua")

local function sub(a, b) return {a[1] - b[1], a[2] - b[2], a[3] - b[3]} end
local function cross(a, b)
  return {a[2] * b[3] - a[3] * b[2], a[3] * b[1] - a[1] * b[3], a[1] * b[2] - a[2] * b[1]}
end

-- Whether a zero is written 0.00000 or -0.00000 depends on the computer's maths library, and means nothing.
local function unsigned(text) return (text:gsub("%-(0%.0+)%f[%D]", "%1")) end

test("the sign of a zero is ignored, and nothing else", function()
  eq(unsigned("vn -0.00000 -0.70711 -0.00001\nv -0.00000"), "vn 0.00000 -0.70711 -0.00001\nv 0.00000")
end)

test("tabletop meshes", function()
  for n = 3, 8 do
    local m = Meshes.prism(n)
    local top, low = {}, 0
    for _, v in ipairs(m.vertices) do
      if v[2] == 0 then top[#top + 1] = v end
      low = math.min(low, v[2])
      if v[2] > 0 then error("a point is above the surface") end
    end
    eq(#top, n); near(low, -1)
    for i = 1, n do
      local a, b = top[i], top[i % n + 1]
      local dx, dz = b[1] - a[1], b[3] - a[3]
      near(math.abs(a[1] * dz - a[3] * dx) / math.sqrt(dx * dx + dz * dz), 1, 1e-6) -- side to centre
    end
    local front = 0
    for _, v in ipairs(top) do if math.abs(v[3] + 1) < 1e-6 then front = front + 1 end end
    eq(front, 2) -- a flat side faces -z
    for _, f in ipairs(m.faces) do
      local a, b, c = m.vertices[f[1]], m.vertices[f[2]], m.vertices[f[3]]
      local normal = cross(sub(b, a), sub(c, a))
      local mid = {(a[1] + b[1] + c[1]) / 3, (a[2] + b[2] + c[2]) / 3 + 0.5, (a[3] + b[3] + c[3]) / 3}
      if normal[1] * mid[1] + normal[2] * mid[2] + normal[3] * mid[3] <= 0 then error("a face points inwards") end
    end
    eq(#m.faces, 2 * (n - 2) + 2 * n)
  end
end)

test("mesh files match the generator", function()
  for n = 3, 8 do
    local f = assert(io.open("assets/mesh/top" .. n .. ".obj"))
    eq(unsigned(f:read("a")), unsigned(Meshes.obj(n))); f:close()
  end
end)

test("the other models match their generator", function()
  for name, text in pairs(Things.files()) do
    local f = assert(io.open("assets/mesh/" .. name .. ".obj"))
    eq(unsigned(f:read("a")), unsigned(text)); f:close()
  end
end)

test("a playmat's picture isn't mirrored", function()
  -- TTS turns x around when it loads a model, so the picture's left edge (u = 0) must be at +x in the file.
  for _, f in ipairs(Things.mat().faces) do
    if f.normal[2] > 0.5 then
      for i, p in ipairs(f.points) do near(f.uv[i][1], 0.5 - p[1]); near(f.uv[i][2], p[3] + 0.5) end
      return
    end
  end
  error("the mat has no top")
end)

test("the cannon's silly things stand on the table and are small enough for TTS", function()
  local files = Things.files()
  for _, name in ipairs({"cannon", "slime", "splat", "paper", "fireball-v2", "scorch", "arrow", "rock-v2", "sheep", "cat", "dog", "orb", "hole", "nuke", "blast", "cloud"}) do
    local low, count = math.huge, 0
    for y in files["arcane/" .. name]:gmatch("\nv %S+ (%S+)") do low, count = math.min(low, tonumber(y)), count + 1 end
    if name == "fireball-v2" then eq(low < -.5, true) else near(low, 0, 0.001) end
    eq(count > 0 and count < 12000, true)
  end
end)
