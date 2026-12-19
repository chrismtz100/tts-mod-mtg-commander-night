-- Run with: lua tests/run.lua
package.path = "Global/?.lua;tests/?.lua;" .. package.path
local passed, failed = 0, 0

function test(name, fn)
  local ok, err = pcall(fn)
  if ok then passed = passed + 1 else failed = failed + 1; print("FAIL  " .. name .. "\n      " .. tostring(err)) end
end

local function show(v)
  if type(v) ~= "table" then return tostring(v) end
  local keys, out = {}, {}
  for k in pairs(v) do keys[#keys + 1] = k end
  table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
  for _, k in ipairs(keys) do out[#out + 1] = tostring(k) .. "=" .. show(v[k]) end
  return "{" .. table.concat(out, ", ") .. "}"
end

local function same(a, b)
  if type(a) ~= "table" or type(b) ~= "table" then return a == b end
  for k, v in pairs(a) do if not same(v, b[k]) then return false end end
  for k in pairs(b) do if a[k] == nil then return false end end
  return true
end

function eq(actual, expected)
  if not same(actual, expected) then error("got " .. show(actual) .. "\n      expected " .. show(expected), 2) end
end

function near(a, b, tolerance)
  if type(a) ~= "number" or math.abs(a - b) > (tolerance or 0.01) then
    error("got " .. tostring(a) .. ", expected about " .. tostring(b), 2)
  end
end

for _, name in ipairs({"layout_test", "state_test", "roles_test", "clocks_test", "history_test", "mesh_test", "mover_test", "import_test", "dice_test", "fun_test", "card_test", "panels_test", "console_test", "window_test", "screen_test", "global_test"}) do
  local f = io.open("tests/" .. name .. ".lua")
  if f then
    f:close()
    local ok, err = pcall(require, name)
    if not ok then failed = failed + 1; print("FAIL  loading " .. name .. "\n      " .. tostring(err)) end
  end
end
print(passed .. " passed, " .. failed .. " failed")
os.exit(failed == 0 and 0 or 1)
