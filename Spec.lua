-- Which talent tree you are in, so that the bar can start out with what that tree brings to a raid.
-- Two ways of finding out, tried in turn: the points spent in each of the three trees, and, when the game does not give
-- those out, abilities that only one tree has. When neither says anything clear (or two trees tie) no tree is picked
-- and the bar starts out with the list of the whole class. A tree can also be picked by hand in the settings window.
-- Nothing here is read in a way that can fail the addon: a missing function or a hidden value just means "not known".
local ADDON, RC = ...

local function isSecret(v) return issecretvalue ~= nil and issecretvalue(v) or false end
local function number(v) return type(v) == 'number' and not isSecret(v) and v or nil end

-- the points spent in talent tree i, or nil
local function tabPoints(i)
  if type(GetTalentTabInfo) ~= 'function' then return nil end
  local r = { pcall(GetTalentTabInfo, i) }
  if not r[1] then return nil end
  -- Classic Era answers name, texture, points; later clients id, name, description, icon, points
  if type(r[2]) == 'string' and number(r[4]) then return r[4] end
  if type(r[2]) == 'number' and number(r[6]) then return r[6] end
  return nil
end

local function knows(id)
  local asks = { IsPlayerSpell, IsSpellKnown, C_SpellBook and C_SpellBook.IsSpellKnown }
  for i = 1, 3 do
    if type(asks[i]) == 'function' then
      local ok, yes = pcall(asks[i], id)
      if ok and yes == true then return true end
    end
  end
  return false
end

-- the one index with the highest score, or nil when the best is 0 or shared
local function best(scores)
  local top, at, shared = 0, nil, false
  for i = 1, #scores do
    if scores[i] > top then top, at, shared = scores[i], i, false
    elseif scores[i] == top then shared = true end
  end
  if top > 0 and not shared then return at end
  return nil
end

-- The tree you are in: its index among the class's three, and in words how that was found (or why not).
function RC.detectSpec()
  local specs = RC.SPECS[RC.class or '']
  if not specs then return nil, 'no talent trees are known for this class' end
  local points, read = {}, true
  for i = 1, #specs do
    points[i] = tabPoints(i)
    if not points[i] then read = false; break end
  end
  if read then
    local text = table.concat(points, '/')
    local at = best(points)
    if at then return at, 'talent points ' .. text end
    return nil, 'talent points ' .. text .. ' name no single tree'
  end
  local scores, found = {}, {}
  for i = 1, #specs do
    scores[i] = 0
    for _, spell in ipairs(specs[i].spells) do
      if knows(spell[1]) then scores[i] = scores[i] + spell[2]; found[#found + 1] = spell[1] end
    end
  end
  local at = best(scores)
  if at then return at, 'you know spell ' .. table.concat(found, ', ') end
  if #found > 0 then return nil, 'the spells you know (' .. table.concat(found, ', ') .. ') name no single tree' end
  return nil, 'the game gave out no talent points, and you know none of the spells that mark a tree'
end

-- Look again; true when the tree found is another than before.
function RC.updateSpec()
  local at, how = RC.detectSpec()
  local changed = at ~= RC.spec
  RC.spec, RC.specHow = at, how
  return changed
end

-- The tree the bar starts out from: the one picked by hand, or the one found; nil for the whole class.
function RC.activeSpec()
  local specs = RC.SPECS[RC.class or '']
  if not specs or not RC.char then return nil end
  local pick = RC.char.spec
  if pick == 'class' then return nil end
  if type(pick) == 'number' and specs[pick] then return specs[pick] end
  return RC.spec and specs[RC.spec] or nil
end

function RC.specLabel()
  local specs = RC.SPECS[RC.class or '']
  if not specs then return 'Talent tree: not known for this class' end
  local pick = RC.char.spec
  if pick == 'class' then return 'Talent tree: whole class' end
  if type(pick) == 'number' and specs[pick] then return 'Talent tree: ' .. specs[pick].label end
  if RC.spec and specs[RC.spec] then return 'Talent tree: auto (' .. specs[RC.spec].label .. ')' end
  return 'Talent tree: auto (not found)'
end

-- The button in the settings window: automatic, then each tree, then the whole class, and round again.
function RC.nextSpec()
  local specs = RC.SPECS[RC.class or '']
  if not specs then return end
  local pick = RC.char.spec
  if pick == nil then pick = 1
  elseif pick == 'class' then pick = nil
  elseif type(pick) == 'number' and pick < #specs then pick = pick + 1
  else pick = 'class' end
  RC.char.spec = pick
  RC.layout()
end

-- The choices of the drop-down in the settings window: automatic, each tree, the whole class.
-- value: what is saved ('auto' for nothing saved). picked: the one in use now.
function RC.specChoices()
  local specs = RC.SPECS[RC.class or '']
  if not specs then return {} end
  local found = RC.spec and specs[RC.spec]
  local pick = RC.char.spec
  local list = { { value = 'auto', text = 'Auto (' .. (found and found.label or 'not found') .. ')', picked = pick == nil } }
  for i = 1, #specs do list[#list + 1] = { value = i, text = specs[i].label, picked = pick == i } end
  list[#list + 1] = { value = 'class', text = 'Whole class', picked = pick == 'class' }
  return list
end

-- Pick a tree by hand: 'auto', the number of a tree, or 'class'.
function RC.setSpec(value)
  local specs = RC.SPECS[RC.class or '']
  if not specs then return end
  if value == 'class' or (type(value) == 'number' and specs[value]) then RC.char.spec = value else RC.char.spec = nil end
  RC.layout()
end

-- /rcons spec: what was found and how, for when the bar starts out with the wrong things
function RC.specReport()
  local lines = { 'Class: ' .. tostring(RC.class or 'not known') .. '. ' .. RC.specLabel() .. '.' }
  lines[#lines + 1] = 'Found by the addon: ' .. tostring(RC.specHow or 'not looked yet') .. '.'
  lines[#lines + 1] = 'The game has: GetTalentTabInfo ' .. (type(GetTalentTabInfo) == 'function' and 'yes' or 'no')
    .. ', IsPlayerSpell ' .. (type(IsPlayerSpell) == 'function' and 'yes' or 'no')
    .. ', IsSpellKnown ' .. (type(IsSpellKnown) == 'function' and 'yes' or 'no')
    .. ', C_SpellBook.IsSpellKnown ' .. ((C_SpellBook and type(C_SpellBook.IsSpellKnown) == 'function') and 'yes' or 'no') .. '.'
  return lines
end
