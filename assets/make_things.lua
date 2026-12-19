-- Makes the models that aren't tabletops. Run from the project folder: lua assets/make_things.lua
-- bed3..8  the tabletop shapes again, a little higher: what cards rest on, above the drawn felt
-- slab     a flat square, 1 x 1, for board backs and highlights; its top is at y = 0
-- mat      the same for playmats, with a picture on top
-- marker   a small counter to put on a card
-- cannon   points at +z, standing on y = 0
-- tray     where the cannon's dice land: 5.6 wide, 6.6 deep, standing on y = 0
-- traybed  what the dice bump into: the same with high walls, so that none jump out
-- chest    3 wide, 2 deep, its front facing -z, standing on y = 0
-- The rest are what the cannon shoots for fun, and its effects. They face +z, stand on y = 0 and are painted from fun.png.
-- slime, paper, fireball, arrow (its point at 0, 0, 0), rock, sheep, cat, dog
-- splat, scorch, hole    flat, about 1 in radius: slime and a fireball that have landed, and the dark hole
-- orb, blast             balls of 1 in radius
-- nuke, cloud            the missile and what it leaves
local Meshes = dofile("assets/make_meshes.lua")
local Things = {}

Things.BED_RISE = 0.05 -- how far the cards' surface is above the drawn felt
Things.COLOURS = 8     -- squares in palette.png, left to right:
local WOOD, DARK, IRON, BRASS, BLACK, STEEL, CREAM, WHITE = 1, 2, 3, 4, 5, 6, 7, 8

local function minus(a, b) return {a[1] - b[1], a[2] - b[2], a[3] - b[3]} end
local function dot(a, b) return a[1] * b[1] + a[2] * b[2] + a[3] * b[3] end
local function cross(a, b)
  return {a[2] * b[3] - a[3] * b[2], a[3] * b[1] - a[1] * b[3], a[1] * b[2] - a[2] * b[1]}
end

local Model = {}
Model.__index = Model
function Things.new() return setmetatable({faces = {}}, Model) end

-- One flat face, given by its corners in order. It is turned so that it looks away from `inside`.
function Model:face(points, colour, inside, uv)
  local normal = cross(minus(points[2], points[1]), minus(points[3], points[1]))
  local length = math.sqrt(dot(normal, normal))
  if length < 1e-9 then return end
  normal = {normal[1] / length, normal[2] / length, normal[3] / length}
  if dot(normal, minus(points[1], inside)) < 0 then
    local back, backUv = {}, uv and {}
    for i = #points, 1, -1 do
      back[#back + 1] = points[i]
      if uv then backUv[#backUv + 1] = uv[i] end
    end
    points, uv, normal = back, backUv, {-normal[1], -normal[2], -normal[3]}
  end
  self.faces[#self.faces + 1] = {points = points, normal = normal, colour = colour, uv = uv}
end

-- A solid between two outlines with the same number of corners, such as a box or a wheel.
function Model:between(a, b, colour, caps)
  local middle, n = {0, 0, 0}, #a
  for _, ring in ipairs({a, b}) do
    for _, p in ipairs(ring) do for k = 1, 3 do middle[k] = middle[k] + p[k] / (2 * n) end end
  end
  for i = 1, n do
    local j = i % n + 1
    self:face({a[i], a[j], b[j], b[i]}, colour, middle)
  end
  if caps ~= false then
    self:face(a, caps or colour, middle); self:face(b, caps or colour, middle)
  end
end

function Model:box(x1, y1, z1, x2, y2, z2, colour)
  self:between({{x1, y1, z1}, {x2, y1, z1}, {x2, y1, z2}, {x1, y1, z2}},
    {{x1, y2, z1}, {x2, y2, z1}, {x2, y2, z2}, {x1, y2, z2}}, colour)
end

-- colours: how many squares its picture has.
function Model:obj(name, colours)
  local out, count = {"o " .. name}, 0
  for _, f in ipairs(self.faces) do
    local line = {"f"}
    for i, p in ipairs(f.points) do
      local uv = f.uv and f.uv[i] or {((f.colour or WHITE) - 0.5) / (colours or Things.COLOURS), 0.5}
      out[#out + 1] = string.format("v %.5f %.5f %.5f", p[1], p[2], p[3])
      out[#out + 1] = string.format("vt %.5f %.5f", uv[1], uv[2])
      out[#out + 1] = string.format("vn %.5f %.5f %.5f", f.normal[1], f.normal[2], f.normal[3])
      count = count + 1
      line[#line + 1] = count .. "/" .. count .. "/" .. count
    end
    for i = 3, #f.points do out[#out + 1] = table.concat({line[1], line[2], line[i], line[i + 1]}, " ") end
  end
  return table.concat(out, "\n") .. "\n"
end

-- A round outline of `sides` corners, in the plane across `axis`, which must be 1 long.
local function circle(centre, axis, radius, sides)
  local across = math.abs(axis[1]) > 0.9 and {0, 1, 0} or {1, 0, 0}
  local u = cross(axis, across)
  local l = math.sqrt(dot(u, u))
  u = {u[1] / l, u[2] / l, u[3] / l}
  local v, out = cross(axis, u), {}
  for i = 1, sides do
    local a = 2 * math.pi * i / sides
    local c, s = radius * math.cos(a), radius * math.sin(a)
    out[i] = {centre[1] + u[1] * c + v[1] * s, centre[2] + u[2] * c + v[2] * s, centre[3] + u[3] * c + v[3] * s}
  end
  return out
end

-- TTS turns x around when it loads a model, so a picture's left edge (u = 0) goes at +x. slab has it the
-- other way, which mirrors pictures; it is kept as it was because TTS remembers files by address.
local function flat(left, right)
  local m = Things.new()
  local a, b = {}, {}
  for i, p in ipairs({{-0.5, -0.5}, {0.5, -0.5}, {0.5, 0.5}, {-0.5, 0.5}}) do
    a[i], b[i] = {p[1], 0, p[2]}, {p[1], -0.04, p[2]}
  end
  m:face(a, nil, {0, -1, 0}, {{left, 0}, {right, 0}, {right, 1}, {left, 1}})
  for i = 1, 4 do
    local j = i % 4 + 1
    m:face({a[i], a[j], b[j], b[i]}, nil, {0, -0.02, 0}, {{0, 0}, {0, 0}, {0, 0}, {0, 0}})
  end
  return m
end
function Things.slab() return flat(0, 1) end
function Things.mat() return flat(1, 0) end

function Things.marker()
  local m, low, high = Things.new(), {}, {}
  local HX, HZ, R = 0.8, 0.55, 0.22
  for corner, c in ipairs({{1, 1}, {-1, 1}, {-1, -1}, {1, -1}}) do
    for i = 0, 4 do
      local a = math.pi / 2 * (corner - 1 + i / 4)
      local x, z = c[1] * (HX - R) + R * math.cos(a), c[2] * (HZ - R) + R * math.sin(a)
      low[#low + 1], high[#high + 1] = {x, 0, z}, {x, 0.12, z}
    end
  end
  m:between(low, high, WHITE)
  return m
end

-- The barrel points up by this much, and a shot leaves from its mouth.
Things.TILT, Things.PIVOT, Things.MOUTH = 45, {0, 1.1, -0.3}, 2.3

function Things.cannon()
  local m, tilt = Things.new(), math.rad(Things.TILT)
  local axis = {0, math.sin(tilt), math.cos(tilt)}
  local function on(d) return {Things.PIVOT[1], Things.PIVOT[2] + axis[2] * d, Things.PIVOT[3] + axis[3] * d} end
  local function barrel(d1, r1, d2, r2, colour, caps)
    m:between(circle(on(d1), axis, r1, 16), circle(on(d2), axis, r2, 16), colour, caps)
  end
  barrel(-1.25, 0.12, -1.05, 0.2, BRASS); barrel(-1.05, 0.14, -0.9, 0.14, IRON)
  barrel(-0.9, 0.34, -0.75, 0.56, IRON); barrel(-0.75, 0.6, -0.55, 0.6, BRASS)
  barrel(-0.55, 0.56, 0.5, 0.5, IRON); barrel(0.5, 0.54, 0.65, 0.54, BRASS)
  barrel(0.65, 0.48, 1.9, 0.4, IRON); barrel(1.9, 0.44, 2.05, 0.5, BRASS); barrel(2.05, 0.5, 2.3, 0.5, BRASS)
  barrel(2.3, 0.34, 2.305, 0.34, BLACK)
  for _, side in ipairs({-1, 1}) do
    local function wheel(x1, x2, r, colour, sides)
      m:between(circle({side * x1, 0.95, 0}, {1, 0, 0}, r, sides), circle({side * x2, 0.95, 0}, {1, 0, 0}, r, sides), colour)
    end
    wheel(0.82, 1.06, 0.95, IRON, 20); wheel(0.8, 1.09, 0.84, WOOD, 20)
    wheel(0.79, 1.11, 0.62, DARK, 20); wheel(0.78, 1.2, 0.2, BRASS, 10)
    for i = 0, 3 do -- spokes, drawn over the dark middle
      local a = math.pi / 4 * i
      local dy, dz, w = math.cos(a), math.sin(a), 0.07
      local ring = {}
      for k, q in ipairs({{-0.7, -w}, {0.7, -w}, {0.7, w}, {-0.7, w}}) do
        ring[k] = {side * 0.8, 0.95 + dy * q[1] - dz * q[2], dz * q[1] + dy * q[2]}
      end
      local far = {}
      for k, p in ipairs(ring) do far[k] = {side * 1.14, p[2], p[3]} end
      m:between(ring, far, WOOD)
    end
    -- The wooden cheek that holds the barrel, down to the ground at the back.
    local near, outer = {}, {}
    for k, p in ipairs({{1.35, 0.25}, {1.35, -0.6}, {0.45, -2.1}, {0, -2.1}, {0, -1.75}, {0.7, 0.45}}) do
      near[k], outer[k] = {side * 0.56, p[1], p[2]}, {side * 0.76, p[1], p[2]}
    end
    m:between(near, outer, WOOD)
  end
  m:box(-0.8, 0.83, -0.12, 0.8, 1.07, 0.12, IRON)
  m:box(-0.6, 0.05, -2.05, 0.6, 0.35, -1.75, DARK)
  return m
end

function Things.chest()
  local m = Things.new()
  m:box(-1.4, 0, -0.9, 1.4, 1.05, 0.9, WOOD)
  local function lid(x1, x2, r, colour)
    local a, b = {}, {}
    for i = 0, 8 do
      local t = math.pi * i / 8
      local y, z = 1.08 + 0.75 * r / 0.95 * math.sin(t), r * math.cos(t)
      a[i + 1], b[i + 1] = {x1, y, z}, {x2, y, z}
    end
    m:between(a, b, colour)
  end
  lid(-1.45, 1.45, 0.95, WOOD)
  m:box(-1.46, 0.98, -0.96, 1.46, 1.12, 0.96, BRASS)
  for _, x in ipairs({-1.1, 1.1}) do
    m:box(x - 0.12, -0.0, -0.95, x + 0.12, 1.05, 0.95, BRASS)
    lid(x - 0.12, x + 0.12, 0.995, BRASS)
  end
  for _, x in ipairs({-1.4, 1.4}) do m:box(x - 0.05, 0, -0.95, x + 0.05, 0.12, 0.95, BRASS) end
  m:box(-1.44, 0, -0.94, 1.44, 0.13, 0.94, BRASS)
  m:box(-0.24, 0.75, -1.06, 0.24, 1.3, -0.9, BRASS)
  m:box(-0.06, 0.88, -1.08, 0.06, 1.08, -0.95, BLACK)
  return m
end

-- high: how high the walls are, and the one the cannon fires over.
local function tray(side, near, out)
  local m, X, Z, T = Things.new(), 2.8, 3.3, 0.22
  m:box(-X, 0, -Z, X, 0.06, Z, DARK)
  m:box(-X - out, 0, -Z, -X + T, side, Z, WOOD); m:box(X - T, 0, -Z, X + out, side, Z, WOOD)
  m:box(-X, 0, Z - T, X, side, Z + out, WOOD); m:box(-X, 0, -Z, X, near, -Z + T, WOOD)
  return m
end
function Things.tray() return tray(0.9, 0.9, 0) end
function Things.traybed() return tray(6, 1.6, 0.15) end

-- A tabletop shape whose top is above the drawn one.
function Things.bed(n)
  return (Meshes.obj(n):gsub("o top", "o bed"):gsub("(v %S+) 0%.000000 ", "%1 " .. string.format("%.6f ", Things.BED_RISE)))
end

-- What the cannon shoots for fun. The squares of fun.png, left to right:
Things.FUN_COLOURS = 9
local SLIME, FLAME, YELLOW, PURPLE, STONE, TAN, RED, NIGHT, SNOW = 1, 2, 3, 4, 5, 6, 7, 8, 9

-- Always the same number between 0 and 1 for the same i and j, so that the files never change by themselves.
local function speckle(i, j)
  local v = math.sin(i * 12.9898 + j * 78.233) * 437.585
  return v - math.floor(v)
end

-- A ball of rx, ry, rz. bumps, 0 to 1: how far its corners may lie further in.
function Model:ball(c, rx, ry, rz, rings, sides, colour, bumps)
  local function at(i, j)
    local a, b = math.pi * i / rings, 2 * math.pi * (j % sides) / sides
    local f = 1 - (bumps or 0) * speckle(i, (i == 0 or i == rings) and 0 or j % sides)
    return {c[1] + rx * f * math.sin(a) * math.cos(b), c[2] + ry * f * math.cos(a), c[3] + rz * f * math.sin(a) * math.sin(b)}
  end
  for i = 0, rings - 1 do
    for j = 0, sides - 1 do
      local p, q, u, v = at(i, j), at(i, j + 1), at(i + 1, j + 1), at(i + 1, j)
      if i > 0 then self:face({p, q, u}, colour, c) end
      if i < rings - 1 then self:face({p, u, v}, colour, c) end
    end
  end
end

-- A round bar from a to b, r1 thick at a and r2 at b.
function Model:bar(a, b, r1, r2, sides, colour)
  local d = minus(b, a)
  local l = math.sqrt(dot(d, d))
  d = {d[1] / l, d[2] / l, d[3] / l}
  self:between(circle(a, d, r1, sides), circle(b, d, r2, sides), colour)
end

-- A flat star or splash: radius(i) is how far its corner i reaches.
function Model:splash(sides, high, radius, colour)
  local function at(i)
    local a, r = 2 * math.pi * i / sides, radius(i % sides)
    return {r * math.cos(a), 0, r * math.sin(a)}
  end
  for i = 0, sides - 1 do
    local p, q = at(i), at(i + 1)
    self:face({{0, high, 0}, {p[1], high * 0.8, p[3]}, {q[1], high * 0.8, q[3]}}, colour, {0, -1, 0})
    self:face({p, q, {q[1], high * 0.8, q[3]}, {p[1], high * 0.8, p[3]}}, colour, {0, 0, 0})
  end
end

-- Moves it up or down until it stands on y = 0.
function Model:stand()
  local low = math.huge
  for _, f in ipairs(self.faces) do for _, p in ipairs(f.points) do low = math.min(low, p[2]) end end
  for _, f in ipairs(self.faces) do
    for i, p in ipairs(f.points) do f.points[i] = {p[1], p[2] - low, p[3]} end
  end
  return self
end

function Model:eyes(x, y, z, r, white)
  for _, side in ipairs({-1, 1}) do
    if white then self:ball({side * x, y, z}, r, r, r, 5, 8, white) end
    self:ball({side * x, y, z + (white and r * 0.6 or 0)}, r * 0.6, r * 0.6, r * 0.6, 5, 8, NIGHT)
  end
end

function Things.slime()
  local m = Things.new()
  m:ball({0, 0.4, 0}, 0.75, 0.6, 0.75, 8, 14, SLIME, 0.08)
  m:ball({0.5, 0.2, 0.45}, 0.3, 0.22, 0.3, 5, 9, SLIME); m:ball({-0.55, 0.2, -0.35}, 0.35, 0.22, 0.3, 5, 9, SLIME)
  m:eyes(0.25, 0.65, 0.55, 0.15, SNOW)
  return m:stand()
end

function Things.splat()
  local m = Things.new()
  m:splash(22, 0.08, function(i) return i % 2 == 0 and 0.75 + 0.25 * speckle(i, 3) or 0.5 + 0.1 * speckle(i, 5) end, SLIME)
  for i = 1, 5 do
    local a = 2 * math.pi * speckle(i, 7)
    m:ball({0.95 * math.cos(a), 0.03, 0.95 * math.sin(a)}, 0.1, 0.03, 0.08, 4, 7, SLIME)
  end
  return m:stand()
end

function Things.paper()
  local m = Things.new()
  m:ball({0, 0.6, 0}, 0.68, 0.64, 0.66, 8, 11, SNOW, 0.3)
  return m:stand()
end

function Things.fireball()
  local m = Things.new()
  m:ball({0, 0.6, 0.1}, 0.6, 0.6, 0.6, 7, 11, FLAME, 0.15)
  m:ball({0, 0.65, 0.3}, 0.45, 0.45, 0.46, 6, 10, YELLOW, 0.1)
  for i, f in ipairs({{0, 0.6, 0.32, 1.5}, {0.3, 0.75, 0.2, 1.1}, {-0.3, 0.7, 0.2, 1.2}, {0.1, 0.95, 0.18, 1}, {-0.1, 0.3, 0.18, 1}}) do
    m:bar({f[1], f[2], -0.2}, {f[1] * 1.3, f[2] + 0.1, -f[4]}, f[3], 0.01, 7, i % 2 == 0 and RED or FLAME)
  end
  return m:stand()
end

function Things.scorch()
  local m = Things.new()
  m:splash(26, 0.04, function(i) return i % 2 == 0 and 0.8 + 0.2 * speckle(i, 2) or 0.55 end, NIGHT)
  m:splash(14, 0.06, function(i) return i % 2 == 0 and 0.4 + 0.1 * speckle(i, 9) or 0.22 end, STONE)
  m:splash(10, 0.08, function(i) return i % 2 == 0 and 0.22 or 0.1 end, FLAME)
  return m:stand()
end

function Things.arrow()
  local m = Things.new()
  m:bar({0, 0, -0.35}, {0, 0, 0}, 0.13, 0.005, 6, STONE)
  m:bar({0, 0, -1.9}, {0, 0, -0.34}, 0.045, 0.045, 7, TAN)
  for i = 0, 2 do
    local a = math.pi / 2 + 2 * math.pi * i / 3
    local c, s = math.cos(a), math.sin(a)
    local near, far = {}, {}
    for k, p in ipairs({{0.03, -1.35}, {0.2, -1.55}, {0.2, -1.95}, {0.03, -1.8}}) do
      near[k] = {p[1] * c - 0.015 * s, p[1] * s + 0.015 * c, p[2]}
      far[k] = {p[1] * c + 0.015 * s, p[1] * s - 0.015 * c, p[2]}
    end
    m:between(near, far, i == 0 and SNOW or RED)
  end
  return m:stand()
end

function Things.rock()
  local m = Things.new()
  m:ball({0, 0.5, 0}, 0.8, 0.6, 0.68, 6, 8, STONE, 0.28)
  return m:stand()
end

local function legs(m, x, front, back, high, r, colour)
  for _, side in ipairs({-1, 1}) do
    for _, z in ipairs({front, back}) do m:bar({side * x, 0, z}, {side * x, high, z}, r, r, 7, colour) end
  end
end

function Things.sheep()
  local m = Things.new()
  m:ball({0, 0.85, -0.1}, 0.6, 0.52, 0.8, 8, 13, SNOW, 0.2)
  m:ball({0, 1.2, 0.8}, 0.27, 0.32, 0.36, 7, 10, NIGHT)
  m:ball({0, 1.5, 0.68}, 0.28, 0.2, 0.26, 6, 9, SNOW, 0.2)
  m:ball({0, 1, -0.9}, 0.17, 0.17, 0.17, 5, 8, SNOW, 0.2)
  for _, side in ipairs({-1, 1}) do m:ball({side * 0.36, 1.27, 0.72}, 0.2, 0.07, 0.1, 5, 8, NIGHT) end
  m:eyes(0.13, 1.28, 1.05, 0.09, SNOW)
  legs(m, 0.3, 0.35, -0.5, 0.5, 0.09, NIGHT)
  return m:stand()
end

function Things.cat()
  local m = Things.new()
  m:ball({0, 0.62, -0.2}, 0.36, 0.36, 0.62, 7, 11, FLAME)
  for _, z in ipairs({-0.5, -0.2, 0.1}) do m:box(-0.2, 0.9, z - 0.05, 0.2, 0.985, z + 0.05, NIGHT) end
  m:ball({0, 1.12, 0.5}, 0.46, 0.4, 0.4, 8, 12, FLAME)
  m:ball({0, 1, 0.84}, 0.2, 0.13, 0.1, 5, 9, SNOW)
  m:ball({0, 1.07, 0.94}, 0.05, 0.04, 0.04, 4, 6, RED)
  for _, side in ipairs({-1, 1}) do
    m:bar({side * 0.27, 1.38, 0.48}, {side * 0.36, 1.78, 0.46}, 0.17, 0.01, 4, FLAME)
    for k = -1, 1 do m:bar({side * 0.14, 1 + 0.02 * k, 0.9}, {side * 0.58, 1 + 0.1 * k, 0.85}, 0.012, 0.008, 4, SNOW) end
  end
  m:eyes(0.19, 1.2, 0.82, 0.1, YELLOW)
  local tail = {{0, 0.75, -0.75}, {0, 1, -1.02}, {0, 1.35, -1.05}, {0, 1.65, -0.9}}
  for i = 1, 3 do m:bar(tail[i], tail[i + 1], 0.09, 0.08, 7, i == 3 and NIGHT or FLAME) end
  legs(m, 0.2, 0.2, -0.55, 0.45, 0.1, SNOW)
  return m:stand()
end

function Things.dog()
  local m = Things.new()
  m:ball({0, 0.75, -0.2}, 0.4, 0.4, 0.75, 7, 11, TAN)
  m:ball({0, 0.95, -0.3}, 0.34, 0.24, 0.45, 6, 10, NIGHT)
  m:bar({0, 0.95, 0.35}, {0, 1.1, 0.5}, 0.31, 0.3, 11, RED)
  m:ball({0, 1.35, 0.6}, 0.4, 0.38, 0.4, 8, 12, TAN)
  m:ball({0, 1.2, 0.98}, 0.2, 0.17, 0.26, 6, 10, SNOW)
  m:ball({0, 1.3, 1.22}, 0.08, 0.07, 0.06, 5, 8, NIGHT)
  m:box(-0.06, 0.98, 1, 0.06, 1.08, 1.22, RED)
  for _, side in ipairs({-1, 1}) do m:ball({side * 0.42, 1.28, 0.55}, 0.09, 0.34, 0.17, 6, 9, NIGHT) end
  m:eyes(0.16, 1.46, 0.95, 0.09, SNOW)
  m:bar({0, 0.95, -0.85}, {0, 1.45, -1.15}, 0.09, 0.04, 7, TAN)
  legs(m, 0.23, 0.25, -0.65, 0.5, 0.11, SNOW)
  return m:stand()
end

function Things.orb()
  local m = Things.new()
  m:ball({0, 1, 0}, 0.9, 0.9, 0.9, 10, 16, NIGHT)
  for i = 0, 2 do -- rings around it
    local a = math.pi * i / 3
    local axis = {math.cos(a) * 0.8, 0.6, math.sin(a) * 0.8}
    local function ring(r, d) return circle({axis[1] * d, 1 + axis[2] * d, axis[3] * d}, axis, r, 20) end
    m:between(ring(0.97, -0.05), ring(0.97, 0.05), PURPLE)
  end
  return m:stand()
end

function Things.hole()
  local m = Things.new()
  m:splash(36, 0.04, function(i) return i % 2 == 0 and 1 or 0.86 end, PURPLE)
  m:splash(28, 0.07, function() return 0.82 end, NIGHT)
  for arm = 0, 4 do -- they show that it turns
    for k = 0, 8 do
      local function at(n, r)
        local a = 2 * math.pi * arm / 5 + n * 0.22
        return {r * math.cos(a), 0.075, r * math.sin(a)}
      end
      local r1, r2 = 0.8 - k * 0.08, 0.72 - k * 0.08
      m:face({at(k, r1), at(k, r1 - 0.07 * (1 - k / 9)), at(k + 1, r2 - 0.06 * (1 - k / 9)), at(k + 1, r2)}, PURPLE, {0, -1, 0})
    end
  end
  return m:stand()
end

function Things.nuke()
  local m = Things.new()
  m:bar({0, 0, -1}, {0, 0, 0.8}, 0.42, 0.42, 14, SNOW)
  m:bar({0, 0, 0.8}, {0, 0, 1.2}, 0.42, 0.3, 14, RED); m:bar({0, 0, 1.2}, {0, 0, 1.55}, 0.3, 0.02, 14, RED)
  m:bar({0, 0, 0.25}, {0, 0, 0.5}, 0.435, 0.435, 14, YELLOW); m:bar({0, 0, -0.5}, {0, 0, -0.35}, 0.435, 0.435, 14, NIGHT)
  m:bar({0, 0, -1.3}, {0, 0, -1}, 0.22, 0.4, 14, STONE)
  m:bar({0, 0, -2}, {0, 0, -1.3}, 0.02, 0.2, 9, FLAME)
  for i = 0, 3 do
    local a = math.pi / 4 + math.pi / 2 * i
    local c, s = math.cos(a), math.sin(a)
    local near, far = {}, {}
    for k, p in ipairs({{0.38, -0.5}, {0.85, -1.1}, {0.85, -1.4}, {0.3, -1.15}}) do
      near[k] = {p[1] * c - 0.03 * s, p[1] * s + 0.03 * c, p[2]}
      far[k] = {p[1] * c + 0.03 * s, p[1] * s - 0.03 * c, p[2]}
    end
    m:between(near, far, RED)
  end
  return m:stand()
end

function Things.blast()
  local m = Things.new()
  m:ball({0, 1, 0}, 1, 1, 1, 10, 16, SNOW, 0.06)
  return m:stand()
end

function Things.cloud()
  local m = Things.new()
  m:bar({0, 0, 0}, {0, 0.5, 0}, 0.75, 0.35, 12, STONE); m:bar({0, 0.5, 0}, {0, 1.7, 0}, 0.35, 0.42, 12, FLAME)
  m:ball({0, 2, 0}, 1.05, 0.6, 1.05, 8, 13, STONE, 0.12)
  for i = 0, 6 do
    local a = 2 * math.pi * i / 7
    m:ball({0.8 * math.cos(a), 1.85, 0.8 * math.sin(a)}, 0.45, 0.36, 0.45, 6, 9, i % 2 == 0 and STONE or FLAME, 0.15)
  end
  m:ball({0, 2.45, 0}, 0.6, 0.4, 0.6, 6, 10, YELLOW, 0.15)
  return m:stand()
end

Things.FUN = {"slime", "splat", "paper", "fireball", "scorch", "arrow", "rock", "sheep", "cat", "dog", "orb", "hole", "nuke", "blast", "cloud"}

function Things.files()
  local out = {}
  for n = 3, 8 do out["bed" .. n] = Things.bed(n) end
  for _, name in ipairs({"slab", "mat", "marker", "cannon", "chest", "tray", "traybed"}) do out[name] = Things[name]():obj(name) end
  for _, name in ipairs(Things.FUN) do out[name] = Things[name]():obj(name, Things.FUN_COLOURS) end
  return out
end

if arg and arg[0] and arg[0]:match("make_things%.lua$") then
  for name, text in pairs(Things.files()) do
    local f = assert(io.open("assets/mesh/" .. name .. ".obj", "wb"))
    f:write(text); f:close()
  end
end

return Things
