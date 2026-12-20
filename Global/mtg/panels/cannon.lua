-- The cannon's window, opened by clicking a cannon. Only the people who opened it see it, each with
-- the die and the number of dice of the seat whose cannon they clicked. It sits in the bottom right
-- corner of the screen, so the mat stays in view while the dice land. Each of them chooses a tab: dice,
-- Free Aim (see freeaim.lua) or Chaos Aim (see chaos.lua).
local Kit = require("mtg.panels.kit")
local Board = require("mtg.board")
local Dice = require("mtg.dice")
local FreeAim = require("mtg/freeaim")
local SeatPanel = require("mtg.panels.seat")
local CannonPanel = {}

local BORDER = 5
local WIDTH, HEIGHT = 520 + 2 * BORDER, 348 + 2 * BORDER -- positions count from inside the border
local ON, OFF, RED, DIM = "#4f6f3a", "#4a3d33", "#8c1f17", "#d3c7b5"
local SIZE = 0.75 -- drawn smaller than designed, so it leaves more of the table in view
local TABS = {{"dice", "Dice"}, {"free", "Free Aim"}, {"chaos", "Chaos Aim"}}

function CannonPanel.isTab(tab) return tab == "dice" or tab == "free" or tab == "chaos" end

-- aiming = {[colour of the person aiming] = {seat = colour, tab, shot, live, target}}. s and names: for whom they can aim at.
function CannonPanel.document(aiming, s, names)
  local open, on = {}, {dice = {}, free = {}, chaos = {}}
  for _, c in ipairs(Kit.VIEWERS) do
    if aiming[c] then
      open[#open + 1] = c
      local list = on[aiming[c].tab or "dice"]
      list[#list + 1] = c
    end
  end
  local d = Kit.new("cannonwin", WIDTH, HEIGHT, {background = "#241d18", radius = 16, borderWidth = BORDER, borderColor = "#6a4a34"})
  Kit.only(d.nodes.root, open)
  Kit.text(d, "aimtitle", 24, 14, 370, 44, "Dice cannon", 28, {fontStyle = "bold", overflow = "hidden", textOverflow = "ellipsis"})
  Kit.button(d, "aimclose", 406, 16, 90, 40, "Close", 20)
  for i, tab in ipairs(TABS) do Kit.button(d, "aimtab." .. tab[1], 24 + (i - 1) * 160, 66, 152, 40, tab[2], 20, {background = OFF}) end

  for i, kind in ipairs(Dice.KINDS) do
    Kit.only(Kit.button(d, "aimdie." .. kind, 24 + (i - 1) * 68, 118, 62, 54, kind, 22, {background = OFF},
      kind == "d2" and "A coin" or kind == "d10" and "Load the cannon with a d10. Its 0 counts as 10" or "Load the cannon with a " .. kind), on.dice)
  end
  Kit.only(Kit.text(d, "aimhow", 24, 184, 140, 54, "How many", 22, {color = DIM}), on.dice)
  Kit.only(Kit.button(d, "aimdice.-1", 164, 184, 54, 54, "−", 32, nil, "Fewer dice"), on.dice)
  Kit.only(Kit.text(d, "aimn", 218, 184, 72, 54, "× 1", 28, {textAlign = "center", fontStyle = "bold"}), on.dice)
  Kit.only(Kit.button(d, "aimdice.1", 290, 184, 54, 54, "+", 32, nil, "More dice"), on.dice)
  Kit.only(Kit.button(d, "aimfire", 24, 252, 300, 76, "Fire!", 42, {background = RED, fontStyle = "bold"},
    "Shoot onto the middle of the mat. You can also drop a die of your own on the cannon."), on.dice)
  Kit.only(Kit.button(d, "aimclear", 336, 252, 160, 76, "Clear dice", 22, nil, "Take away the dice on this board that came out of a cannon"), on.dice)

  local function place(i) return 24 + (i - 1) % 4 * 119, 118 + math.floor((i - 1) / 4) * 48, 115, 42 end -- four in a row
  for i, kind in ipairs(FreeAim.KINDS) do
    local x, y, w, h = place(i)
    Kit.only(Kit.button(d, "aimshot." .. kind, x, y, w, h, FreeAim.NAMES[kind], 19, {background = OFF}), on.free)
  end
  Kit.only(Kit.text(d, "aimfree", 24, 214, 472, 30, "They bump into nothing, and fade 3 seconds after landing.", 17, {color = DIM}), on.free)
  Kit.only(Kit.button(d, "aimlive", 24, 252, 300, 76, "Start aiming", 32, {background = RED, fontStyle = "bold"}, "Then click anywhere on the table"), on.free)
  Kit.only(Kit.button(d, "aimclearmine", 336, 252, 160, 76, "Clear mine", 22, nil, "Take away what you shot with Free Aim"), on.free)

  -- The others at the table, for each cannon that someone has open here.
  local from = {}
  for _, c in ipairs(on.chaos) do
    local seat = aiming[c].seat
    from[seat] = from[seat] or {}
    from[seat][#from[seat] + 1] = c
  end
  for seat, viewers in pairs(from) do
    local i = 0
    for _, target in ipairs(s and s.order or {}) do
      if target ~= seat then
        i = i + 1
        local x, y, w, h = place(i)
        local name = names[target] or target
        Kit.only(Kit.button(d, "aimtarget." .. target .. "." .. seat, x, y, w, h, name, #name > 16 and 11 or #name > 9 and 14 or 19,
          {background = OFF}, "Aim at " .. name), viewers)
        Kit.only(Kit.box(d, "aimmark." .. target .. "." .. seat, x + 5, y + h - 8, w - 10, 4, SeatPanel.HEX[target], {radius = 2}), viewers)
      end
    end
  end
  Kit.only(Kit.text(d, "aimchaosnote", 24, 214, 472, 30, "Destroys everything on their board. Rewind brings it back.", 17, {color = DIM}), on.chaos)
  Kit.only(Kit.button(d, "aimchaos.orb", 24, 252, 230, 76, "Dark orb", 32, {background = "#4a1f80", fontStyle = "bold"}, "A dark hole swallows their board"), on.chaos)
  Kit.only(Kit.button(d, "aimchaos.nuke", 266, 252, 230, 76, "Nuke", 32, {background = RED, fontStyle = "bold"}, "A countdown for everyone, and then..."), on.chaos)
  return Kit.scale(d, SIZE)
end

-- over: draw it anew, over what has been shown since.
function CannonPanel.update(aiming, s, names, over)
  local o = Board.panelObject("cannonwin")
  if not o then return end
  if not next(aiming) or over then Kit.hide(o.VisualUI, o.guid) end
  if not next(aiming) then return end
  Kit.show(o.VisualUI, o.guid, CannonPanel.document(aiming, s, names),
    {space = "screen-fit", anchor = "bottom-right", width = WIDTH * SIZE, height = HEIGHT * SIZE})
  for colour, window in pairs(aiming) do
    local seat = s.seats[window.seat]
    if seat then
      local mine = Kit.personal(o.VisualUI, o.guid, colour) -- only what changed, in one edit
      local function light(id, on) mine.style(id, "background", on and ON or OFF) end
      mine.set("aimtitle", "text", "Dice cannon · " .. window.seat)
      mine.set("aimn", "text", "× " .. seat.dice)
      mine.set("aimlive", "label", window.live and "Stop aiming" or "Start aiming")
      for _, tab in ipairs(TABS) do light("aimtab." .. tab[1], window.tab == tab[1]) end
      for _, kind in ipairs(Dice.KINDS) do light("aimdie." .. kind, seat.die == kind) end
      for _, kind in ipairs(FreeAim.KINDS) do light("aimshot." .. kind, window.shot == kind) end
      if window.tab == "chaos" then
        for _, target in ipairs(s.order) do
          if target ~= window.seat then light("aimtarget." .. target .. "." .. window.seat, window.target == target) end
        end
      end
      mine.send()
    end
  end
end

return CannonPanel
