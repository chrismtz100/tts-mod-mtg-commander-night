-- Makes the tabletop shapes. Run from the project folder: lua assets/make_meshes.lua
-- Each is a flat prism with n sides: sides 1 unit from the centre, one facing -z, top at y = 0.
local Meshes = {}

function Meshes.prism(n)
  local vertices, faces = {}, {}
  local r = 1 / math.cos(math.pi / n)
  for _, y in ipairs({0, -1}) do
    for i = 0, n - 1 do
      local a = -math.pi / 2 - math.pi / n + 2 * math.pi * i / n
      vertices[#vertices + 1] = {r * math.cos(a), y, r * math.sin(a)}
    end
  end
  for i = 2, n - 1 do
    faces[#faces + 1] = {1, i + 1, i}
    faces[#faces + 1] = {n + 1, n + i, n + i + 1}
  end
  for i = 1, n do
    local j = i % n + 1
    faces[#faces + 1] = {i, j, n + j}
    faces[#faces + 1] = {i, n + j, n + i}
  end
  return {vertices = vertices, faces = faces}
end

-- Every face gets its own corners. TTS blends the shading of corners that faces share.
function Meshes.obj(n)
  local m = Meshes.prism(n)
  local out = {"o top" .. n}
  for k, f in ipairs(m.faces) do
    local a, b, c = m.vertices[f[1]], m.vertices[f[2]], m.vertices[f[3]]
    local u, w = {b[1] - a[1], b[2] - a[2], b[3] - a[3]}, {c[1] - a[1], c[2] - a[2], c[3] - a[3]}
    local x, y, z = u[2] * w[3] - u[3] * w[2], u[3] * w[1] - u[1] * w[3], u[1] * w[2] - u[2] * w[1]
    local l = math.sqrt(x * x + y * y + z * z)
    for _, v in ipairs({a, b, c}) do
      out[#out + 1] = string.format("v %.6f %.6f %.6f", v[1], v[2], v[3])
      out[#out + 1] = string.format("vt %.6f %.6f", v[1] / 4 + 0.5, v[3] / 4 + 0.5)
      out[#out + 1] = string.format("vn %.6f %.6f %.6f", x / l, y / l, z / l)
    end
    local i = 3 * k
    out[#out + 1] = string.format("f %d/%d/%d %d/%d/%d %d/%d/%d", i - 2, i - 2, i - 2, i - 1, i - 1, i - 1, i, i, i)
  end
  return table.concat(out, "\n") .. "\n"
end

if arg and arg[0] and arg[0]:match("make_meshes%.lua$") then
  for n = 3, 8 do
    local f = assert(io.open("assets/mesh/top" .. n .. ".obj", "w"))
    f:write(Meshes.obj(n)); f:close()
  end
end

return Meshes
