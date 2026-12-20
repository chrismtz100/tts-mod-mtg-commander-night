-- Small helpers for VisualUI panels. Documents are plain tables; Kit.show sends only what changed.
local Kit = {}

Kit.VIEWERS = {"Red", "Blue", "White", "Green", "Orange", "Purple", "Yellow", "Pink", "Grey", "Black"}

function Kit.new(id, width, height, style)
  local root = {component = "tts.stack", props = {gap = 0}, children = {}, style = {width = width, height = height, padding = 0}}
  for k, v in pairs(style or {}) do root.style[k] = v end
  return {format = "tts-ui", version = 1, id = id, root = "root", nodes = {root = root}}
end

function Kit.add(doc, id, component, x, y, w, h, props, style, event)
  local node = {component = component, props = props, style = {position = "absolute", left = x, top = y,
    width = w, height = h, padding = 0, radius = 0}}
  for k, v in pairs(style or {}) do node.style[k] = v end
  if event then node.events = {[event] = {callback = "act"}} end
  doc.nodes[id] = node
  local parent = doc.nodes[doc.parent or "root"] -- set doc.parent to draw inside another control
  parent.children = parent.children or {}
  parent.children[#parent.children + 1] = id
  return node
end

function Kit.box(doc, id, x, y, w, h, background, style)
  local node = Kit.add(doc, id, "tts.stack", x, y, w, h, {gap = 0}, style)
  node.style.background = background
  return node
end

-- One line of text, centred vertically in its box.
function Kit.text(doc, id, x, y, w, h, text, size, style)
  local tall = size * 1.3
  local node = Kit.add(doc, id, "tts.text", x, y + (h - tall) / 2, w, tall, {text = text}, style)
  node.style.fontSize, node.style.whiteSpace = size, "nowrap"
  node.style.color = node.style.color or "#ffffff"
  return node
end

function Kit.button(doc, id, x, y, w, h, label, size, style, help)
  local node = Kit.add(doc, id, "tts.button", x, y, w, h, {label = label, help = help or ""}, style, "activate")
  node.style.fontSize = size
  node.style.radius = style and style.radius or 8
  node.style.background = node.style.background or "#4a3d33"
  node.style.color = node.style.color or "#ffffff"
  return node
end

-- A built-in icon. TTS has no control for one alone, so it is a button that does nothing.
function Kit.icon(doc, id, x, y, w, h, name, size, colour, label, help)
  local node = Kit.button(doc, id, x, y, w, h, label, size, {background = "#00000000", borderWidth = 0}, help)
  node.props.icon, node.props.iconOnly, node.events = name, true, nil
  node.parts = {icon = {style = {width = size, height = size, fontSize = size, color = colour}}}
  return node
end

-- A straight line between two points, drawn as a thin box turned about its middle. x1 is not right of x2.
function Kit.line(doc, id, x1, y1, x2, y2, thick, colour)
  local dx, dy = x2 - x1, y2 - y1
  local long = math.sqrt(dx * dx + dy * dy)
  local node = Kit.box(doc, id, (x1 + x2 - long) / 2, (y1 + y2 - thick) / 2, long, thick, colour)
  node.style.rotateZ = dx > 0 and math.deg(math.atan(dy / dx)) or dy > 0 and 90 or -90
  return node
end

-- Shows a control to these colours only. An empty list hides it from everyone.
function Kit.only(node, colours)
  node.props.visible = #colours > 0
  node.props.visibleTo = #colours > 0 and table.concat(colours, ", ") or "Black"
  return node
end

-- Makes a whole document larger or smaller.
local SIZES = {"left", "top", "width", "height", "fontSize", "radius", "borderWidth", "marginLeft", "marginRight"}
local function scaleStyle(style, by)
  for _, name in ipairs(SIZES) do
    if style[name] then style[name] = style[name] * by end
  end
end
function Kit.scale(doc, by)
  for _, node in pairs(doc.nodes) do
    scaleStyle(node.style, by)
    for _, part in pairs(node.parts or {}) do scaleStyle(part.style or {}, by) end -- an icon, say
  end
  return doc
end

local function editsFor(op, id, old, new, edits)
  for name, value in pairs(new) do
    if old[name] ~= value then edits[#edits + 1] = {op = op, id = id, name = name, value = value} end
  end
end

local function same(a, b)
  if #a ~= #b then return false end
  for i = 1, #a do if a[i] ~= b[i] then return false end end
  return true
end

-- The edits that turn one document into another, or nil when the controls themselves differ. A container whose
-- controls changed gets them all moved into it again, in their order, which puts each where it belongs.
function Kit.diff(old, new)
  for id in pairs(old.nodes) do if not new.nodes[id] then return nil end end
  local edits, changed = {}, {}
  for id, node in pairs(new.nodes) do
    if old.nodes[id] and not same(old.nodes[id].children or {}, node.children or {}) then changed[#changed + 1] = id end
  end
  table.sort(changed)
  for _, id in ipairs(changed) do
    for _, child in ipairs(new.nodes[id].children or {}) do edits[#edits + 1] = {op = "move", id = child, parent = id} end
  end
  for id, node in pairs(new.nodes) do
    local before = old.nodes[id]
    if not before then return nil end
    editsFor("property", id, before.props, node.props, edits)
    editsFor("style", id, before.style, node.style, edits)
  end
  return edits
end

local shown, scales = {}, {} -- owner key -> the document last sent, and at what size
local times = {} -- owner key -> how often a whole document was sent
function Kit.timesDrawn(key) return times[key] or 0 end

function Kit.show(ui, key, doc, placement)
  local size = table.concat({placement.units_per_pixel or 0, placement.y or 0, placement.height or 0, placement.position and placement.position[2] or 0}, ",") -- what can change without a new layout
  local same = shown[key] and scales[key] == size
  local edits = same and Kit.diff(shown[key], doc)
  if not edits then
    ui.setDocument(doc, placement)
    times[key] = Kit.timesDrawn(key) + 1
  else
    for first = 1, #edits, 100 do
      local batch = {}
      for i = first, math.min(first + 99, #edits) do batch[#batch + 1] = edits[i] end
      ui.edit(batch)
    end
  end
  shown[key], scales[key] = doc, size
end

function Kit.hide(ui, key)
  if shown[key] then ui.setDocument(""); shown[key] = nil end
end

-- What was shown for this key is gone, or may be.
function Kit.forget(key) shown[key] = nil end

function Kit.flat(width, height, scale)
  return {space = "object", width = width, height = height, position = {0, 0.61, 0}, rotation = {90, 0, 0},
    units_per_pixel = 0.02 * (scale or 1)}
end

return Kit
