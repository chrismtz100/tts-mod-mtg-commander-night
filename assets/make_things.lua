-- Makes the models that aren't tabletops. Run from the project folder: lua assets/make_things.lua
-- bed3..8  the tabletop shapes again, a little higher: what cards rest on, above the drawn felt
-- slab     a flat square, 1 x 1, for board backs and highlights; its top is at y = 0
-- mat      the same for playmats, with a picture on top
-- marker   a small counter to put on a card
-- cannon   points at +z, standing on y = 0
-- tray     where the cannon's dice land: 5.6 wide, 6.6 deep, standing on y = 0
-- traybed  what the dice bump into: the same with high walls, so that none jump out
-- The rest are what the cannon shoots for fun, and its effects. They face +z. Only the spinning fireball is centred on the origin.
-- slime, paper, fireball, arrow (its point at 0, 0, 0), rock, sheep, cat, dog
-- splat, scorch, hole    flat, about 1 in radius: slime and a fireball that have landed, and the dark hole
-- orb, blast             balls of 1 in radius
-- nuke, cloud            the missile and what it leaves
local Meshes = dofile("assets/make_meshes.lua")
local Things = {}

Things.BED_RISE = 0.05 -- how far the cards' surface is above the drawn felt
Things.COLOURS = 8 -- original tray and marker UVs
Things.ENAMEL = 16 -- swatches in arcane/enamel.png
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
      if colours and not f.uv then
        -- Bake a soft sky light into each swatch. Gold gets a narrow reflection.
        local n = f.normal
        local light = 0.72 * n[2] + 0.32 * n[1] + 0.16 * n[3]
        uv[2] = 0.49 + 0.37 * light
        if f.colour == BRASS then uv[2] = uv[2] + 0.29 * math.exp(-45 * (light - 0.3)^2) end
      end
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

local JADE, CYAN, VIOLET, RED, FIRE, SUN, TAN, PINK = 9, 10, 11, 12, 13, 14, 15, 16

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

local X, Y, Z = {1,0,0}, {0,1,0}, {0,0,1}
local tau = math.pi * 2
local function polar(i, n, r)
  return r * math.cos(tau*i/n), r * math.sin(tau*i/n)
end

-- Open hoops, with a bevel on each edge. The inside wall faces the axle.
function Model:hoop(c, axis, r, w, colour, sides)
  local rings, spine = {}, circle(c, axis, r, sides)
  for k = 1, 6 do
    local dr, h = polar(k, 6, w)
    rings[k] = circle({c[1]+axis[1]*h, c[2]+axis[2]*h, c[3]+axis[3]*h}, axis, r+dr, sides)
  end
  for k, a in ipairs(rings) do
    local b = rings[k%6+1]
    for i = 1, sides do
      local j = i%sides+1
      self:face({a[i],a[j],b[j],b[i]}, colour, spine[i])
    end
  end
end

function Model:gem(c, r, colour)
  self:ball(c, r,r,r, 4,6, colour)
end

function Things.cannon()
  local m, t = Things.new(), math.rad(Things.TILT)
  local axis = {0, math.sin(t), math.cos(t)}
  local function at(d, x, h)
    return {x or 0, Things.PIVOT[2]+d*axis[2]+(h or 0)*axis[3], Things.PIVOT[3]+d*axis[3]-(h or 0)*axis[2]}
  end
  -- Lathe the stepped barrel, turning back into the recessed bore at the lip.
  local profile = {
    {-1.16,.08}, {-1,.23,CYAN}, {-.91,.23,BRASS}, {-.78,.49,IRON}, {-.63,.58,BRASS},
    {-.55,.59,BRASS}, {-.48,.55,IRON}, {.32,.51,IRON}, {.39,.56,BRASS}, {.48,.56,BRASS},
    {.52,.49,IRON}, {.60,.49,CYAN}, {.66,.53,BRASS}, {.73,.52,BRASS}, {.78,.46,IRON},
    {1.66,.39,IRON}, {1.73,.45,BRASS}, {1.79,.45,BRASS}, {1.82,.43,CYAN},
    {1.92,.43,CYAN}, {2.06,.52,IRON}, {2.17,.55,BRASS}, {2.26,.55,BRASS},
    {Things.MOUTH,.50,BRASS}, {Things.MOUTH,.38,BRASS}, {2.25,.34,STEEL},
    {2.11,.34,BLACK}, {2.07,.34,CYAN}, {1.84,.32,BLACK},
  }
  local old
  for _, p in ipairs(profile) do
    local ring = circle(at(p[1]), axis, p[2], 20)
    if old then
      for k = 1, 20 do
        local j = k%20+1
        -- Following this profile around the rim also reverses the normals inside the bore.
        local inside = minus(old[k], cross(minus(old[j],old[k]), minus(ring[j],old[k])))
        m:face({old[k],old[j],ring[j],ring[k]},p[3],inside)
      end
    else m:face(ring,BRASS,at(0)) end
    old = ring
  end
  m:face(old,BLACK,at(1))
  -- Gold lancets framing turquoise inlays along the barrel.
  for i = 1, 8 do
    local x,h = polar(i,8,1)
    local function point(d,r,s) return at(d,x*r-h*s,h*r+x*s) end
    for k, colour in ipairs({BRASS,CYAN}) do
      local w, length = .13/k, .45/k
      local function plate(r)
        return {point(1.2-length,r+.077*length,0),point(1.2,r,w),point(1.2+length,r-.077*length,0),point(1.2,r,-w)}
      end
      m:between(plate(.40),plate(.43+k*.018),colour)
    end
    m:bar(point(-.51,.56,0),point(.38,.52,0),.034,.034,5,BRASS)
    m:gem(point(-.08,.55,0),.085,CYAN)
  end
  for _, s in ipairs({-1,1}) do
    local function hub(x) return {s*x,.95,0} end
    m:hoop(hub(.94),X,.82,.13,IRON,20)
    m:hoop(hub(.96),X,.73,.11,WOOD,20)
    m:hoop(hub(1.055),X,.82,.035,BRASS,20)
    m:hoop(hub(1.035),X,.65,.028,BRASS,20)
    for i = 1, 8 do
      local y,z = polar(i,8,1)
      m:bar(hub(.94),{s*.94,.95+.73*y,.73*z},.105,.065,6,WOOD)
      m:gem({s*1.07,.95+.82*y,.82*z},.051,BRASS)
    end
    m:bar(hub(.78),hub(1.09),.29,.25,12,IRON)
    m:hoop(hub(1.09),X,.192,.052,BRASS,12)
    m:ball(hub(1.09),.11,.16,.16,5,8,CYAN)
    local a,b = {},{}
    for i,p in ipairs({{1.35,.25},{1.35,-.6},{.45,-2.1},{0,-2.1},{0,-1.75},{.7,.45}}) do
      a[i],b[i] = {s*.56,p[1],p[2]},{s*.76,p[1],p[2]}
    end
    m:between(a,b,WOOD)
    m:bar({s*.68,1.32,-.58},{s*.68,.42,-2.05},.056,.056,6,BRASS)
    m:gem({s*.77,.3,-1.88},.103,BRASS)
  end
  m:box(-.81,.83,-.12,.81,1.07,.12,IRON)
  m:box(-.6,.05,-2.05,.6,.35,-1.75,DARK)
  return m
end
local function eyes(m,x,y,z,r)
  for _,s in ipairs({-1,1}) do
    m:ball({s*x,y,z},r,r*1.2,r*.62,6,9,BLACK)
    m:gem({s*x-.024,y+.035,z+r*.56},r*.32,WHITE)
  end
end

function Things.slime()
  local m = Things.new()
  m:ball({0,.46,0},.68,.61,.66,10,16,JADE,.04)
  for i = 1,7 do
    local x,z = polar(i,7,.54)
    m:ball({x,.19,z},.3,.19,.28,5,9,JADE)
  end
  eyes(m,.229,.58,.61,.095)
  m:ball({0,.47,.66},.074,.048,.026,5,8,BLACK)
  m:ball({-.29,.89,.31},.13,.056,.09,5,8,WHITE)
  m:gem({-.1,.965,.32},.048,WHITE)
  -- A little floating crown.
  m:hoop({0,1.12,0},Y,.19,.042,BRASS,12)
  for i=1,5 do
    local x,z = polar(i,5,.18)
    m:bar({x,1.12,z},{x*1.25,1.32,z*1.25},.092,.014,4,BRASS)
  end
  return m:stand()
end

function Things.splat()
  local m = Things.new()
  m:splash(32,.06,function(i) return i%4==0 and .96 or .52+.19*speckle(i,4) end,JADE)
  for i=1,8 do
    local x,z = polar(i,8,.83)
    m:ball({x,.048,z},.145,.048,.148,4,8,JADE)
    m:gem({x*1.23,.054,z*1.23},.054,JADE)
  end
  m:ball({0,.05,0},.52,.083,.53,6,12,JADE)
  eyes(m,.16,.115,.24,.063)
  return m:stand()
end

function Things.paper()
  local m = Things.new()
  m:ball({0,.6,0},.72,.71,.71,10,15,CREAM,.36)
  for i,f in ipairs(m.faces) do
    if speckle(i,2)>.61 then f.colour = WHITE end
  end
  -- Broken lines of ink follow individual creases of the parchment.
  for i=18,220,13 do
    local p = m.faces[i].points
    local function ink(t,u)
      local q = {}
      for k=1,3 do q[k]=p[1][k]*(1-t-u)+p[2][k]*t+p[3][k]*u end
      return q
    end
    for _,t in ipairs({.18,.42}) do m:bar(ink(t,.1),ink(t,.49),.012,.012,4,DARK) end
  end
  m:ball({0,.64,.56},.18,.18,.077,6,10,RED)
  m:gem({0,.64,.63},.075,BRASS)
  return m:stand()
end

-- The fireball rolls about its flight axis, so its hot centre is the origin.
-- Vertical UVs select temperatures along the flame gradient.
function Things.fireball()
  local m = Things.new()
  m:ball({0,0,0},.596,.596,.596,16,26,SUN,.028)
  for _, f in ipairs(m.faces) do
    f.uv = {}
    for k,p in ipairs(f.points) do
      local x,y,z = p[1],p[2],p[3]
      local swirl = math.sin(11*x+5*z) * math.cos(10*y-6*z)
      f.uv[k] = {.5, .71+.31*z+.092*swirl}
    end
  end

  -- Sweep a tapering oval along a curling path. Each tongue wraps the ball
  -- before streaming back, with a hotter inner face and a cooler outer edge.
  local function flame(angle, length, width, bend, phase, base)
    local prev, prevHeat, prevCentre
    for j=0,12 do
      local t = j/12
      local a = angle + bend*t + .23*math.sin(7*t+phase)
      local c,s = math.cos(a),math.sin(a)
      local r = base*(.32+.26*math.sin(math.min(1,t*3)*math.pi/2)
        + .12*math.sin(9*t+phase)*t + .10*t*t)
      local z = .39-(length+.39)*t
      local centre = {r*c,r*s,z}
      local w = width*(.56+.53*math.sin(math.pi*math.min(1,t*1.8)))*(1-t^3)+.005
      local ring,heat = {},{}
      for k=1,8 do
        local u,v = polar(k,8,1)
        ring[k] = {c*(r+u*w*.72)-s*v*w, s*(r+u*w*.72)+c*v*w, z}
        heat[k] = {.5,math.max(.025, .77-.58*t-.195*u+.05*math.sin(phase+8*t))}
      end
      if prev then
        for k=1,8 do
          local n = k%8+1
          m:face({prev[k],prev[n],ring[n]},FIRE,prevCentre,{prevHeat[k],prevHeat[n],heat[n]})
          m:face({ring[n],ring[k],prev[k]},FIRE,centre,{heat[n],heat[k],prevHeat[k]})
        end
      end
      prev,prevHeat,prevCentre = ring,heat,centre
    end
  end
  for i=1,9 do
    flame(tau*i/9,.54+.85*speckle(i,4),.18+.085*speckle(i,8),.53+.48*speckle(i,6),i*2.4,1)
  end
  for i=1,4 do flame(tau*i/4,1.12+.56*speckle(i,12),.33,.97,i,.47) end
  for i=1,15 do
    local x,y = polar(i,15,.73+.19*speckle(i,3))
    local r = .015+.031*speckle(i,1)
    local first = #m.faces+1
    m:ball({x,y,-.3-1.23*speckle(i,7)},r,r,r*1.85,4,5,SUN)
    for j=first,#m.faces do
      local uv = {.5,.42+.46*speckle(i,9)}
      m.faces[j].uv = {uv,uv,uv}
    end
  end
  return m
end

function Things.scorch()
  local m = Things.new()
  for k,colour in ipairs({BLACK,RED,FIRE,SUN}) do
    m:splash(34,.018*k,function(i)
      return (1.245-.255*k)*(i%2==0 and .77+.26*speckle(i,7) or .69-.105*k)
    end,colour)
  end
  m:hoop({0,.019,0},Y,.627,.018,DARK,28)
  for i=1,12 do
    local x,z = polar(i,12,.78+.19*speckle(i,3))
    m:gem({x,.04,z},.04,i%2==0 and FIRE or BLACK)
  end
  return m:stand()
end

-- A fin in a radial plane around the flight axis.
function Model:fin(angle,outline,w,colour)
  local a,b = {},{}
  local c,s = math.cos(angle),math.sin(angle)
  for i,p in ipairs(outline) do
    a[i],b[i] = {c*p[1]-s*w,s*p[1]+c*w,p[2]}, {c*p[1]+s*w,s*p[1]-c*w,p[2]}
  end
  self:between(a,b,colour)
end

function Things.arrow()
  local m = Things.new()
  m:bar({0,0,-2},{0,0,-.35},.05,.05,9,DARK)
  m:bar({0,0,-.46},{0,0,0},.11,.004,6,CYAN)
  for _,z in ipairs({-1.95,-1.4,-.58,-.46}) do
    m:bar({0,0,z},{0,0,z+.07},.07,.07,9,BRASS)
  end
  for i=1,4 do
    local a = tau*i/4
    m:fin(a,{{0,0},{.22,-.51},{.045,-.4}},.018,STEEL)
    for k=1,4 do
      local z = -1.3-.13*k
      m:fin(a,{{.04,z},{.19,z-.12},{.2,z-.23},{.04,z-.115}},.019,k==2 and BRASS or CYAN)
    end
  end
  return m:stand()
end

function Things.rock()
  local m = Things.new()
  -- Chip a single solid along several fracture planes. The uneven, flatter
  -- underside seats the boulder on the mat when it finishes rolling.
  m:ball({0,0,0},.84,.65,.73,10,15,IRON,.105)
  local function chip(p)
    local x,y,z = p[1],p[2],p[3]
    local cut = math.max(1, (y+.32*x-.14*z)/.49, (-x+.28*z)/.69,
      (x-.5*z)/.74, (z-.19*x+.26*y)/.64, (-z-.41*y)/.64, -y/.47)
    return {x/cut+.14*y, y/cut, z/cut+.06*x}
  end
  for _, f in ipairs(m.faces) do
    local a,b,c = chip(f.points[1]),chip(f.points[2]),chip(f.points[3])
    local n = cross(minus(b,a),minus(c,a))
    local l = math.sqrt(dot(n,n))
    f.normal, f.points, f.uv = {n[1]/l,n[2]/l,n[3]/l},{a,b,c},{}
    -- Project the stone grain onto the least foreshortened plane.
    local axis = 1
    for i=2,3 do if math.abs(n[i])>math.abs(n[axis]) then axis=i end end
    for i,p in ipairs(f.points) do
      f.uv[i] = {.5+.52*p[axis%3+1], .5+.52*p[(axis+1)%3+1]}
    end
  end
  return m:stand()
end

-- Three familiars with matching gold tags and different coats, ears and tails.
local function familiar(kind)
  local sheep,cat = kind=="sheep",kind=="cat"
  local coat = sheep and CREAM or cat and TAN or WOOD
  local m = Things.new()
  m:ball({0,.7,-.19},.46,.47,.67,8,12,coat)
  for _,s in ipairs({-1,1}) do
    for _,z in ipairs({.23,-.53}) do
      m:bar({s*.25,.12,z},{s*.25,.62,z},.113,.145,7,sheep and IRON or coat)
      m:ball({s*.25,.108,z+.04},.15,.108,.168,5,8,sheep and BLACK or CREAM)
    end
  end
  m:bar({0,.86,.36},{0,.99,.46},.345,.34,12,cat and CYAN or RED)
  m:gem({0,.745,.698},.112,BRASS)
  m:ball({0,1.22,.58},.536,.477,.456,9,14,sheep and IRON or coat)
  eyes(m,.219,1.298,.99,.082)
  if sheep then
    for i=1,10 do
      local x,z = polar(i,10,.40)
      m:ball({x,.84,z*1.42-.19},.228,.272,.245,5,8,WHITE)
    end
    m:ball({0,1.08,-.26},.43,.245,.56,6,9,WHITE,.08)
    for i=-2,2 do m:ball({i*.162,1.66-.036*i*i,.62},.188,.165,.25,5,8,WHITE) end
    for _,s in ipairs({-1,1}) do
      m:ball({s*.54,1.29,.52},.236,.108,.123,5,8,IRON)
      m:ball({s*.57,1.31,.572},.148,.067,.088,5,8,PINK)
    end
    m:ball({0,1.113,1},.185,.124,.11,6,9,BLACK)
    for _,s in ipairs({-1,1}) do m:gem({s*.065,1.134,1.104},.024,PINK) end
  else
    for _,s in ipairs({-1,1}) do
      m:ball({s*.102,1.116,1},.151,.132,cat and .106 or .21,6,9,CREAM)
      if cat then
        m:bar({s*.317,1.47,.54},{s*.434,1.94,.49},.235,.012,4,TAN)
        m:bar({s*.32,1.516,.648},{s*.426,1.836,.534},.125,.01,4,PINK)
        for k=-1,1 do
          m:bar({s*.18,1.12+.026*k,1.076},{s*.595,1.12+.103*k,1},.013,.007,4,CREAM)
        end
      else
        m:ball({s*.505,1.24,.507},.161,.388,.246,7,10,DARK)
      end
    end
    m:ball({0,1.183,cat and 1.097 or 1.207},.09,.064,.06,5,8,cat and PINK or BLACK)
    if cat then
      for i=-1,1 do
        m:ball({i*.14,1.58,.823},.042,.122,.052,5,7,WOOD)
        m:ball({0,1.134-.046*math.abs(i),i*.23-.18},.196,.055,.045,5,7,WOOD)
      end
    else
      m:ball({0,.999,1.13},.083,.136,.058,6,8,PINK)
      m:ball({0,1.029,-.362},.386,.194,.465,6,10,DARK)
    end
    local tail = {{0,.72,-.72},{.11,.915,-.97},{.23,1.22,-1.06},{.21,1.48,-.98},{.072,1.59,-.91}}
    for i=1,(cat and 4 or 2) do
      m:bar(tail[i],tail[i+1],.111,.098,8,i%2==0 and (cat and WOOD or CREAM) or coat)
    end
  end
  return m:stand()
end

function Things.sheep() return familiar("sheep") end
function Things.cat() return familiar("cat") end
function Things.dog() return familiar("dog") end

function Things.orb()
  local m = Things.new()
  m:ball({0,1,0},.746,.746,.746,10,16,BLACK)
  for i=1,3 do
    local x,z = polar(i,3,.85)
    local axis = {x,math.sqrt(1-.85^2),z}
    m:hoop({0,1,0},axis,.795+i*.058,.039,i==2 and BRASS or VIOLET,28)
    for _,s in ipairs({-1,1}) do
      m:gem({s*z*(.795+i*.058)/.85,1,-s*x*(.795+i*.058)/.85},.095,CYAN)
    end
  end
  m:hoop({0,1,0},Y,.747,.037,VIOLET,24)
  return m:stand()
end

function Things.hole()
  local m = Things.new()
  m:bar({0,0,0},{0,.03,0},.79,.84,48,BLACK)
  m:hoop({0,.036,0},Y,.814,.028,VIOLET,48)
  -- Curved, tapered ribbons leave a black centre as they spiral in.
  for arm=1,6 do
    local function at(k,edge)
      local r = .986-.036*k-edge*.115*math.sin(math.pi*k/20)
      local x,z = polar(arm+k*.124,6,r)
      return {x,.069,z}
    end
    for k=0,19 do
      local a,b,c,d = at(k,0),at(k,1),at(k+1,1),at(k+1,0)
      local colour = k<4 and CYAN or k<14 and VIOLET or IRON
      m:face({a,b,c},colour,{0,0,0})
      m:face({a,c,d},colour,{0,0,0})
    end
    local x,z = polar(arm+.33,6,.935)
    m:gem({x,.052,z},.052,BRASS)
  end
  return m:stand()
end

function Things.nuke()
  local m = Things.new()
  local function band(z,r,to,w,colour)
    m:bar({0,0,z},{0,0,to},r,w,14,colour)
  end
  band(-1.27,.236,-.89,.407,BRASS)
  band(-.89,.407,.62,.441,IRON)
  band(.62,.441,.79,.462,BRASS)
  band(.79,.462,1.26,.283,RED)
  band(1.26,.283,1.57,.014,SUN)
  band(-1.96,.01,-1.27,.214,FIRE)
  for _,z in ipairs({-.88,-.49,.33,.52}) do band(z,.451,z+.07,.451,BRASS) end
  for i=1,4 do
    local a = tau*i/4
    m:fin(a,{{.34,-.47},{.809,-1.26},{.82,-1.431},{.28,-1.081}},.046,RED)
    m:fin(a,{{.35,-.62},{.77,-1.277},{.74,-1.324},{.34,-1.01}},.052,BRASS)
    local x,y = polar(i,4,.426)
    m:ball({x,y,-.039},.124,.124,.331,6,9,FIRE)
    m:gem({1.2*x,1.2*y,-.039},.097,SUN)
  end
  return m:stand()
end

function Things.blast()
  local m = Things.new()
  -- Keep the flash white so Chaos can tint it orange as it expands.
  m:ball({0,1,0},.89,1,.89,10,18,WHITE,.035)
  m:hoop({0,.75,0},Y,1.112,.044,CREAM,40)
  for i=1,18 do
    local x,z = polar(i,18,1)
    local r = .91+.285*speckle(i,3)
    m:bar({.56*x,1,.56*z},{r*x,1.15+.604*speckle(i,5),r*z},.23,.012,5,i%2==0 and WHITE or CREAM)
  end
  return m:stand()
end

function Things.cloud()
  local m = Things.new()
  m:bar({0,0,0},{0,.58,0},.625,.28,14,RED)
  m:bar({0,.58,0},{0,1.79,0},.28,.524,14,FIRE)
  m:hoop({0,.61,0},Y,.65,.083,SUN,24)
  m:hoop({0,1.42,0},Y,1.299,.042,FIRE,32)
  m:ball({0,2.106,0},.947,.69,.947,9,14,IRON,.137)
  for i=1,10 do
    local x,z = polar(i,10,.805)
    m:ball({x,1.79,z},.386,.317,.387,6,9,i%2==0 and FIRE or RED,.124)
    m:ball({x,2.076,z},.439,.39,.441,6,9,i%3==0 and STEEL or IRON,.143)
    m:gem({1.479*x,2.56*speckle(i,3)+.33,1.479*z},.072,SUN)
  end
  m:ball({0,2.531,0},.631,.32,.63,7,10,FIRE,.123)
  return m:stand()
end
Things.FUN = {"slime", "splat", "paper", "fireball", "scorch", "arrow", "rock", "sheep", "cat", "dog", "orb", "hole", "nuke", "blast", "cloud"}

function Things.files()
  local out = {}
  for n = 3, 8 do out["bed" .. n] = Things.bed(n) end
  for _, name in ipairs({"slab", "mat", "marker", "tray", "traybed"}) do out[name] = Things[name]():obj(name) end
  out["arcane/cannon"] = Things.cannon():obj("cannon", Things.ENAMEL)
  for _, name in ipairs(Things.FUN) do
    local file = (name == "fireball" or name == "rock") and name .. "-v2" or name
    out["arcane/" .. file] = Things[name]():obj(name, Things.ENAMEL)
  end
  return out
end

if arg and arg[0] and arg[0]:match("make_things%.lua$") then
  for name, text in pairs(Things.files()) do
    local f = assert(io.open("assets/mesh/" .. name .. ".obj", "wb"))
    f:write(text); f:close()
  end
end

return Things
