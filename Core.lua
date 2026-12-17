-- Raid Consumes: a bar of the consumables your class brings to a raid, with how many you carry and how long the buff
-- of each still lasts. In a raid it shows all
-- of them; anywhere else only the ones you asked to be reminded of when they run low. Right-click an icon to use the item
-- (what goes on a weapon: left-click the main hand, right-click the off hand). Shift-left-click an icon while the auction
-- house is open to search it for that item.
-- Which kinds of consumables are on the bar is chosen per character in the settings window.
--
-- The icons are the game's secure buttons, which is what lets a click use an item in combat. The price is that the game
-- does not let an addon show, hide, move or re-aim such buttons in combat. So: counts, colours and cooldowns follow in
-- combat, but which icons there are, where they sit and which item a click uses is only changed out of combat (and
-- caught up when combat ends).
-- The Forever client hides some values from addons in combat ("secret values"): a hidden count leaves the last one shown.
local ADDON, RC = ...

local SIZE, GAP = 36, 4
local DEFAULTS = { when = 'instance', carriedOnly = false, perRow = 12, scale = 1, timerWarn = 5, hideBuffed = false, showAt = 5, hideInCombat = false, locked = true, remind = true, weaponAlways = true }
local bar, shell
local buttons = {}
local pending = false      -- the layout has to be redone when combat ends
local forced = false       -- shown by hand with /rcons, wherever you are

local function say(msg) if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage('|cffffd100Raid Consumes|r: ' .. msg) end end
local function isSecret(v) return issecretvalue ~= nil and issecretvalue(v) or false end
local function inCombat() return InCombatLockdown ~= nil and InCombatLockdown() or false end

-- how many of the item are in your bags; nil when the game does not say. The game is asked once for each item and
-- the answer is kept until the game says that the bags changed (RC.bagsChanged): the icons are redrawn for many
-- reasons, a buff, a cooldown, a change of gear, and none of those changes what you carry.
local counted = {}
local function itemCount(id)
  local have = counted[id]
  if have ~= nil then return have end
  local f = (C_Item and C_Item.GetItemCount) or GetItemCount
  if type(f) ~= 'function' then return nil end
  local ok, n = pcall(f, id)
  if ok and type(n) == 'number' and not isSecret(n) then counted[id] = n; return n end
  return nil
end
function RC.bagsChanged() counted = {} end

RC.itemCount = itemCount

function RC.itemIcon(id)
  local f = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
  if type(f) == 'function' then
    local ok, t = pcall(f, id)
    if ok and t and not isSecret(t) then return t end
  end
  return 'Interface\\Icons\\INV_Misc_QuestionMark'
end

-- Is this kind of consumable on the bar? Your own choice for this character, or else what your talent tree starts out
-- with, or, when no tree is known, what your class does.
function RC.kindOn(key)
  local own = RC.char.kinds[key]
  if own ~= nil then return own end
  local spec = RC.activeSpec()
  if spec then return spec.kinds[key] == true end
  local class = RC.CLASS_KINDS[RC.class or '']
  return class ~= nil and class[key] == true
end

-- The item of a kind that you picked to come first (on the Consumables tab): the icon shows it when you carry none of
-- the kind, and a click uses it before the others when you carry it. nil without a pick.
function RC.preferred(item)
  local id = RC.char and RC.char.prefer and RC.char.prefer[item.key]
  if id then for j = 1, #item.ids do if item.ids[j] == id then return id end end end
  return nil
end
-- pick it, or take the pick away again with the same item
function RC.setPreferred(key, id)
  if RC.char.prefer[key] == id then RC.char.prefer[key] = nil else RC.char.prefer[key] = id end
  RC.layout()
end

-- Your skill in a profession: a number, 0 when you do not have it, nil when the game gives no way to ask.
function RC.profRank(line, name)
  local function number(v) return type(v) == 'number' and not isSecret(v) and v or nil end
  if GetProfessions and GetProfessionInfo then                       -- the client of today: your two professions
    local ok, first, second = pcall(GetProfessions)
    if ok then
      for i = 1, 2 do
        local index = i == 1 and first or second
        if index then
          local got, pname, _, rank, _, _, _, pline = pcall(GetProfessionInfo, index)
          if got and (pline == line or pname == name) then return number(rank) end
        end
      end
      return 0
    end
  end
  if GetNumSkillLines and GetSkillLineInfo then                      -- the Classic way: the lines of the skill window
    local ok, count = pcall(GetNumSkillLines)
    if ok and type(count) == 'number' then
      for i = 1, count do
        local got, sname, header, _, rank = pcall(GetSkillLineInfo, i)
        if got and not header and sname == name then return number(rank) end
      end
      return 0
    end
  end
  return nil
end

-- Can this character use this kind at all? A kind that takes a profession needs it, at the skill it asks for.
-- When the game does not say what your professions are, nothing is held back.
function RC.allowed(item)
  if not item.prof then return true end
  local rank = RC.profRank(item.prof.line, item.prof.name)
  return rank == nil or rank >= item.prof.rank
end
-- Is this kind on the rogue's poison button instead? Then it has no icon of its own on the bar: one place for each poison.
function RC.onPoisonButtons(item)
  return RC.poisonButtonsOn ~= nil and RC.poisonButtonsOn() and RC.isPoison(item.key)
end
-- The rogue's poison button or the shaman's imbue button, when it has a cell on the bar now; or nil.
local function weaponSlot(here)
  return (RC.poisonSlot and RC.poisonSlot(here)) or (RC.imbueSlot and RC.imbueSlot(here)) or nil
end
local function onBar(item) return RC.kindOn(item.key) and RC.allowed(item) and not RC.onPoisonButtons(item) end

-- Is this a place where the whole bar belongs?
local function wantShown()
  if forced or RC.preview or RC.db.locked == false or RC.db.when == 'always' then return true end   -- unlocked: there to be moved
  if RC.db.when == 'group' then return IsInRaid ~= nil and IsInRaid() and true or false end
  if not IsInInstance then return false end
  local ok, inside, kind = pcall(IsInInstance)
  return ok and inside and kind == 'raid' or false
end
RC.wantShown = wantShown
-- Is this a place for the rogue's poison button or the shaman's imbue button? Everywhere, unless that is turned off:
-- then only where the whole bar belongs.
function RC.weaponHere() return RC.db.weaponAlways ~= false or wantShown() end

-- Does this icon need restocking, by the reminder of its group?
-- The reminder of a group, when it is on: the group's own tick box, under the one tick box for all reminders.
function RC.reminder(cat)
  local low = RC.db.remind ~= false and RC.db.low[cat]
  return low and low.on and low or nil
end
function RC.isLow(b)
  local low = RC.reminder(b.item.cat)
  return low ~= nil and b.have <= (tonumber(low.at) or 0)
end

-- Timers: how long the buff of each consumable still lasts on you.
-- auraEnds: for each buff on you, by spell id, the moment it runs out (on the game's clock, GetTime). It is read when
-- your buffs change; between readings the timers count down by themselves, also in combat. If the game hides the
-- buffs (as the Forever client may in combat) the last reading is kept.
-- wellFed: the moment the buff named "Well Fed" runs out, whatever food gave it: the food icon follows that buff by
-- its name, since every food has a spell of its own and the list of them is never whole.
local auraEnds, wellFed = {}, nil
local function readAuras()
  local seen, hidden, fed = {}, false, nil
  local function note(id, ends, name)
    if isSecret(id) or isSecret(ends) then hidden = true
    elseif type(id) == 'number' and type(ends) == 'number' then seen[id] = ends end
    if type(name) == 'string' and not isSecret(name) and name == 'Well Fed' and type(ends) == 'number' and not isSecret(ends) then fed = ends end
  end
  if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
    for i = 1, 80 do
      local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, 'player', i, 'HELPFUL')
      if not ok or type(aura) ~= 'table' then break end
      note(aura.spellId, aura.expirationTime, aura.name)
    end
  elseif UnitBuff then                                               -- the older way: name, icon, count, type, duration, end, ..., spell id
    for i = 1, 80 do
      local r = { pcall(UnitBuff, 'player', i) }
      if not r[1] or r[2] == nil then break end
      note(r[11], r[7], r[2])
    end
  else
    return
  end
  if not hidden then auraEnds, wellFed = seen, fed end
end
function RC.wellFed() return wellFed end
-- the moment a buff on you runs out, by spell id, as last read; nil without it
function RC.auraEnd(id) return auraEnds[id] end

local function timeText(seconds)
  if seconds >= 6000 then return math.floor(seconds / 3600 + 0.5) .. 'h' end
  if seconds >= 60 then return math.ceil(seconds / 60) .. 'm' end
  return math.max(0, math.floor(seconds)) .. 's'
end

-- the timer of one icon: white, orange when it is running out, red in its last minute, nothing without the buff
local function drawTimer(b)
  local left = b.ends and b.ends - GetTime()
  if not left or left <= 0 then b.ends = nil; return b.timer:SetText('') end
  b.timer:SetText(timeText(left))
  if left <= 60 then b.timer:SetTextColor(1, 0.3, 0.3)
  elseif left <= (tonumber(RC.db.timerWarn) or 0) * 60 then b.timer:SetTextColor(1, 0.6, 0.1)
  else b.timer:SetTextColor(1, 1, 1) end
end

-- The setting "hide an icon while its buff is on you": is the buff of this icon on you with more than the chosen
-- number of minutes left? Then the icon is off the bar until the buff is down to that.
-- The food icon is off the bar while you are Well Fed, with or without that setting: without it, until the buff is gone.
local function buffed(b)
  if not b.ends then return false end
  if RC.db.hideBuffed ~= true then return b.item.key == 'food' and wellFed ~= nil and b.ends > GetTime() end
  return b.ends - GetTime() > (tonumber(RC.db.showAt) or 0) * 60
end
-- has that changed for any icon since the bar was last laid out?
local function buffedChanged()
  for i = 1, #buttons do if buffed(buttons[i]) ~= (buttons[i].hid == true) then return true end end
  return false
end

-- read your buffs again and give every icon the end of its buff: allowed in combat
local function timers()
  readAuras()
  for i = 1, #buttons do
    local b = buttons[i]
    local ends = nil
    if onBar(b.item) then
      for _, id in ipairs(b.item.buffs or {}) do
        local e = auraEnds[id]
        if e and e > 0 and (not ends or e > ends) then ends = e end
      end
      if b.item.key == 'food' and wellFed and wellFed > 0 and (not ends or wellFed > ends) then ends = wellFed end
      -- oils and stones are not a buff on you but on your weapon. Not for rogues and shamans: there the weapon also
      -- holds a poison or an imbue, and the game does not say which of the two a time belongs to.
      if b.item.key == 'oil' and RC.class ~= 'ROGUE' and RC.class ~= 'SHAMAN' and type(GetWeaponEnchantInfo) == 'function' then
        local ok, has, left = pcall(GetWeaponEnchantInfo)
        if ok and has and not isSecret(has) and type(left) == 'number' and not isSecret(left) then ends = GetTime() + left / 1000 end
      end
    end
    b.ends = ends
    drawTimer(b)
  end
end

-- The game can tell of the same thing many times a second: your buffs change with every proc, in a raid somebody's
-- gear changes all the time, and any addon that asks for an item makes the game answer to all of them. Each kind of
-- work is therefore done at most once in RC.throttle seconds: at once when it was not done lately, or else a moment
-- later, once, however often it was asked for in between.
RC.throttle = 0.2
local lastRun, due = {}, {}
function RC.soon(kind, fn)
  local now, gap = GetTime(), tonumber(RC.throttle) or 0
  if gap <= 0 or not lastRun[kind] or now - lastRun[kind] >= gap or now < lastRun[kind] then lastRun[kind] = now; due[kind] = nil; fn()
  else due[kind] = fn end
end
local function flush()
  local now, gap = GetTime(), tonumber(RC.throttle) or 0
  for kind, fn in pairs(due) do
    if now - (lastRun[kind] or 0) >= gap or now < (lastRun[kind] or 0) then due[kind] = nil; lastRun[kind] = now; fn() end
  end
end
-- is this item one of the addon's? The game tells every addon when it has read up on any item at all.
local ours
local function isOurs(id)
  if type(id) ~= 'number' then return true end                       -- the game did not say which: take it
  if not ours then
    ours = {}
    for i = 1, #RC.ITEMS do for _, v in ipairs(RC.ITEMS[i].ids) do ours[v] = true end end
  end
  return ours[id] == true
end

-- once a second: the timers count down
local sinceTick = 0
function RC.tick(elapsed)
  if next(due) then flush() end
  sinceTick = sinceTick + (elapsed or 0)
  if sinceTick < 1 then return end
  sinceTick = 0
  for i = 1, #buttons do if buttons[i].ends then drawTimer(buttons[i]) end end
  if not pending and buffedChanged() then RC.layout() end            -- a buff is down to the minutes at which its icon returns
end

-- counts, colours and cooldowns: allowed in combat
local function refresh()  local cdOf = (C_Container and C_Container.GetItemCooldown) or GetItemCooldown
  for i = 1, #buttons do
    local b = buttons[i]
    if onBar(b.item) then
      local total, known, first, pref = 0, true, nil, RC.preferred(b.item)
      for j = 1, #b.item.ids do
        local n = itemCount(b.item.ids[j])
        if n == nil then known = false; break end
        b.each[j] = n
        total = total + n
        if n > 0 and (not first or b.item.ids[j] == pref) then first = b.item.ids[j] end
      end
      if known then
        b.have = total
        -- the one a click should use: the one you picked when you carry it, else the first of them that you carry;
        -- with none of them: the one you picked, else the first of the list
        b.want = first or pref or b.item.ids[1]
        b.count:SetText(tostring(total))
        if total == 0 then b.count:SetTextColor(1, 0.3, 0.3) elseif RC.isLow(b) then b.count:SetTextColor(1, 0.6, 0.1) else b.count:SetTextColor(1, 1, 1) end
        b.icon:SetDesaturated(total == 0)
        b.icon:SetAlpha(total == 0 and 0.45 or 1)
      end
      b.icon:SetTexture(RC.itemIcon(b.want))
      if type(cdOf) == 'function' then
        local ok, start, duration = pcall(cdOf, b.id)
        if ok and start ~= nil and duration ~= nil then pcall(b.cd.SetCooldown, b.cd, start, duration) end
      end
    end
  end
  timers()
  if RC.afterRefresh then RC.afterRefresh() end                      -- the settings window shows numbers too
end

-- The setting "hide the bar in combat": the game is told to hide the shell while you are in combat and show it again
-- afterwards. That is the one way a bar of clickable buttons can disappear in combat. Set up out of combat only.
local function combatHide()
  local want = RC.db.hideInCombat == true
  if not shell or shell.driven == want then return end
  shell.driven = want
  if want then
    if RegisterStateDriver then RegisterStateDriver(shell, 'visibility', '[combat] hide; show') end
  else
    if UnregisterStateDriver then UnregisterStateDriver(shell, 'visibility') end
    shell:Show()
  end
end

-- which icons there are, where they sit, which item a click uses and whether the bar is shown: only out of combat
local function layout()
  if not bar then return end
  refresh()
  if RC.poisonLayout then RC.poisonLayout() end                      -- the rogue's poison button follows the same events
  if RC.imbueLayout then RC.imbueLayout() end                        -- and so does the shaman's imbue button
  if RC.shieldLayout then RC.shieldLayout() end                      -- and the shaman's Water Shield button
  if inCombat() then pending = true; return end
  pending = false
  combatHide()
  local perRow = math.max(1, math.floor(tonumber(RC.db.perRow) or DEFAULTS.perRow))
  local shown, here = 0, wantShown()
  local weaponHere, reminders = RC.weaponHere(), 0
  for i = 1, #buttons do
    local b = buttons[i]
    local on = onBar(b.item)
    if on and b.id ~= b.want then b.id = b.want; b:SetAttribute('item', 'item:' .. b.id) end
    -- In a raid: every icon (or only what you carry). Anywhere else: only the reminders, the icons of a group with
    -- its reminder on that are down to the given number or fewer.
    local visible
    if here then visible = not RC.db.carriedOnly or b.have > 0 else visible = RC.isLow(b) end
    b.hid = buffed(b)
    if here and b.hid then visible = false end                       -- its buff is on you: back when it runs low
    if on and visible then
      b:ClearAllPoints()
      b:SetPoint('TOPLEFT', bar, 'TOPLEFT', (shown % perRow) * (SIZE + GAP), -math.floor(shown / perRow) * (SIZE + GAP))
      b:Show()
      shown = shown + 1
      reminders = reminders + 1
    else
      b:Hide()
    end
    -- a rogue's poison button or a shaman's imbue button has the cell right after the icon for oils and stones
    local slot = b.item.key == 'oil' and weaponSlot(weaponHere)
    if slot then
      if weaponSlot(false) then reminders = reminders + 1 end        -- it would be here as a reminder too
      slot:ClearAllPoints()
      slot:SetPoint('TOPLEFT', bar, 'TOPLEFT', (shown % perRow) * (SIZE + GAP), -math.floor(shown / perRow) * (SIZE + GAP))
      shown = shown + 1
    end
    -- a shaman's Water Shield button has the cell after that
    local shield = b.item.key == 'oil' and RC.shieldSlot and RC.shieldSlot(weaponHere)
    if shield then
      shield:ClearAllPoints()
      shield:SetPoint('TOPLEFT', bar, 'TOPLEFT', (shown % perRow) * (SIZE + GAP), -math.floor(shown / perRow) * (SIZE + GAP))
      shown = shown + 1
    end
  end
  local cols, rows = math.min(math.max(shown, 1), perRow), math.max(1, math.ceil(shown / perRow))
  bar:SetSize(cols * (SIZE + GAP) - GAP, rows * (SIZE + GAP) - GAP)
  bar:SetScale(tonumber(RC.db.scale) or 1)
  bar.note:SetShown(not here and reminders > 0)                     -- the line above the icons: these are reminders
  bar:SetShown(shown > 0)
  bar.mover:SetShown(RC.db.locked == false)
end

RC.layout = function() RC.bagsChanged(); layout() end

-- Put a kind of consumable on the bar or take it off, for this character.
function RC.setKind(key, on)
  RC.char.kinds[key] = on and true or false
  layout()
end
-- Back to what your class starts out with.
function RC.resetKinds()
  RC.char.kinds = {}
  layout()
end

local function place()
  local p = RC.db.pos
  bar:ClearAllPoints()
  if type(p) == 'table' and p[1] then bar:SetPoint(p[1], UIParent, p[2] or p[1], p[3] or 0, p[4] or 0)
  else bar:SetPoint('CENTER', UIParent, 'CENTER', 0, -180) end
end

-- Moving the bar. Hold Shift and drag an icon with the left button (a shift-left-click uses nothing). Or unlock the bar: While the bar is unlocked a frame lies over it (the mover) that takes the mouse: dragging it moves
-- the bar, and no click gets through to the icons. Locked, the mover is gone and the bar stays where it is.
function RC.dragStart(shift)                                       -- shift: a shift-drag on an icon, which also moves a locked bar
  if bar and (shift or RC.db.locked == false) and not inCombat() then bar.moving = true; bar:StartMoving() end
end
function RC.dragStop()
  if not (bar and bar.moving) then return end
  bar.moving = false
  RC.lastDrag = GetTime and GetTime() or 0
  bar:StopMovingOrSizing()
  local p, _, rp, x, y = bar:GetPoint(1)
  RC.db.pos = { p, rp, x, y }
  layout()                                                           -- the weapon button follows the bar
end
-- Lock the bar or unlock it. Locking works in combat too: the mover is no clickable button.
function RC.setLocked(locked)
  RC.db.locked = locked and true or false
  if bar and RC.db.locked then RC.dragStop(); bar.mover:Hide() end
  layout()
  if RC.syncSettings then RC.syncSettings() end
end

local function makeMover()
  local m = CreateFrame('Frame', 'RaidConsumesMover', bar)
  m:SetPoint('TOPLEFT', bar, 'TOPLEFT', -4, 4)
  m:SetPoint('BOTTOMRIGHT', bar, 'BOTTOMRIGHT', 4, -4)
  m:SetFrameStrata('HIGH')                                           -- over the icons, which are MEDIUM
  m:EnableMouse(true)
  m:RegisterForDrag('LeftButton')
  m.fill = m:CreateTexture(nil, 'BACKGROUND')
  m.fill:SetAllPoints(m)
  m.fill:SetColorTexture(0.1, 0.8, 0.3, 0.35)
  m.text = m:CreateFontString(nil, 'OVERLAY', 'GameFontNormal')
  m.text:SetPoint('BOTTOM', m, 'TOP', 0, 4)
  m.text:SetText('Unlocked - drag to move, right-click to lock')
  m.text:SetTextColor(0.4, 1, 0.5)
  local font = m.text.GetFont and m.text:GetFont()
  m.text:SetFont(type(font) == 'string' and font or STANDARD_TEXT_FONT or 'Fonts\\FRIZQT__.TTF', 13, 'OUTLINE')
  m:SetScript('OnDragStart', function() RC.dragStart() end)
  m:SetScript('OnDragStop', function() RC.dragStop() end)
  m:SetScript('OnMouseUp', function(_, mouse) if mouse == 'RightButton' then RC.setLocked(true) end end)
  m:Hide()
  return m
end

-- Search the auction house for the item of an icon: the one a click would use, so the sort you carry, or else the first
-- of its kind. Both auction windows are tried: the one of the client of today and the Classic one. The search itself is
-- no protected action, so it also works in combat. Returns true when a search was started.
local lastSearch = 0
function RC.searchAuction(b)
  local now = GetTime and GetTime() or 0
  if now - lastSearch < 0.3 then return false end                    -- one click can arrive twice: going down and coming up
  lastSearch = now
  local id, name = b.want or b.id, nil
  for j = 1, #b.item.ids do if b.item.ids[j] == id then name = b.item.names[j] end end
  local info = (C_Item and C_Item.GetItemInfo) or GetItemInfo         -- the name in the language of the game
  if type(info) == 'function' then
    local ok, n = pcall(info, id)
    if ok and type(n) == 'string' and n ~= '' and not isSecret(n) then name = n end
  end
  if not name then return false end
  local new = AuctionHouseFrame
  if new and new.IsShown and new:IsShown() and new.SearchBar then
    local ok = pcall(function()
      new.SearchBar.SearchBox:SetText(name)
      new.SearchBar:StartSearch()
    end)
    if ok then return true end
  end
  local old = AuctionFrame
  if old and old.IsShown and old:IsShown() and BrowseName then
    local ok = pcall(function()
      if AuctionFrameTab1 and AuctionFrameTab1.Click and AuctionFrameBrowse and not AuctionFrameBrowse:IsShown() then AuctionFrameTab1:Click() end
      BrowseName:SetText(name)
      if AuctionFrameBrowse_Search then AuctionFrameBrowse_Search() elseif BrowseSearchButton then BrowseSearchButton:Click() end
    end)
    if ok then return true end
  end
  say('Open the auction house first. A shift-left-click on an icon then searches it for ' .. name .. '.')
  return false
end

local function makeButton(i, item)
  local b = CreateFrame('Button', 'RaidConsumesButton' .. i, bar, 'SecureActionButtonTemplate')
  b.item, b.id, b.want, b.have, b.each = item, item.ids[1], item.ids[1], 0, {}
  b:SetSize(SIZE, SIZE)
  -- up and down both: the client picks the one its "cast on key down" setting asks for
  b:RegisterForClicks('AnyUp', 'AnyDown')
  b:SetAttribute('type2', 'item')                                    -- the right button uses the item; a left-click uses nothing...
  b:SetAttribute('item', 'item:' .. b.id)
  if item.hand then                                                  -- ...except on what goes on a weapon:
    b:SetAttribute('type1', 'item')
    b:SetAttribute('target-slot', 16)                                -- left-click the main hand,
    b:SetAttribute('target-slot2', 17)                               -- right-click the off hand
  end
  -- a shift-left-click uses nothing on any icon (a kind of click the game does not know): it searches the auction house
  b:SetAttribute('shift-type1', 'rcsearch')
  b:SetScript('PostClick', function(self, mouse, down)
    if mouse ~= 'LeftButton' or down or not (IsShiftKeyDown and IsShiftKeyDown()) then return end
    if bar.moving or (GetTime and GetTime() or 0) - (RC.lastDrag or -1) < 0.3 then return end   -- that was a drag, not a click
    RC.searchAuction(self)
  end)
  -- hold Shift and drag an icon with the left button: the bar moves, locked or not (not in combat)
  b:RegisterForDrag('LeftButton')
  b:SetScript('OnDragStart', function() if IsShiftKeyDown and IsShiftKeyDown() then RC.dragStart(true) end end)
  b:SetScript('OnDragStop', function() RC.dragStop() end)

  local edge = b:CreateTexture(nil, 'BACKGROUND')
  edge:SetColorTexture(0, 0, 0, 0.85); edge:SetPoint('TOPLEFT', b, 'TOPLEFT', -1, 1); edge:SetPoint('BOTTOMRIGHT', b, 'BOTTOMRIGHT', 1, -1)
  b.icon = b:CreateTexture(nil, 'ARTWORK')
  b.icon:SetAllPoints(b); b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  b.cd = CreateFrame('Cooldown', nil, b, 'CooldownFrameTemplate')
  b.cd:SetAllPoints(b)
  b.count = b:CreateFontString(nil, 'OVERLAY', 'NumberFontNormal')
  b.count:SetPoint('BOTTOMRIGHT', b, 'BOTTOMRIGHT', -2, 2)
  -- how long its buff still lasts: at the top of the icon, outlined so that it reads over any icon
  b.timer = b:CreateFontString(nil, 'OVERLAY', 'GameFontNormalSmall')
  b.timer:SetPoint('TOP', b, 'TOP', 0, -2)
  local font = b.timer.GetFont and b.timer:GetFont()
  b.timer:SetFont(type(font) == 'string' and font or STANDARD_TEXT_FONT or 'Fonts\\FRIZQT__.TTF', 11, 'OUTLINE')
  b:SetHighlightTexture('Interface\\Buttons\\ButtonHilight-Square', 'ADD')

  b:SetScript('OnEnter', function(self)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, 'ANCHOR_TOP')
    if not (GameTooltip.SetItemByID and pcall(GameTooltip.SetItemByID, GameTooltip, self.id)) then GameTooltip:SetText(self.item.names[1], 1, 1, 1) end
    if #self.item.ids > 1 then
      GameTooltip:AddLine(' ')
      GameTooltip:AddLine(self.item.label .. ', in your bags:', 1, 0.82, 0)
      -- what you carry of this kind; all of them, at 0, when you carry none
      for j = 1, #self.item.ids do
        if (self.each[j] or 0) > 0 or self.have == 0 then GameTooltip:AddLine((self.each[j] or 0) .. ' x ' .. self.item.names[j], 1, 1, 1) end
      end
    end
    GameTooltip:AddLine(self.item.hand and 'Left-click: main hand. Right-click: off hand.' or 'Right-click: use it.', 0.6, 0.6, 0.6)
    GameTooltip:AddLine('Shift-left-click: search the auction house for it.', 0.6, 0.6, 0.6)
    GameTooltip:AddLine('Shift-left-drag: move the bar.', 0.6, 0.6, 0.6)
    GameTooltip:Show()
  end)
  b:SetScript('OnLeave', function() if GameTooltip then GameTooltip:Hide() end end)
  return b
end

local function create()
  if bar then return end
  -- Everything the addon shows sits in one invisible frame the size of the screen. The game can hide that frame by
  -- itself when combat starts (see combatHide), which an addon may not do to clickable buttons.
  shell = CreateFrame('Frame', 'RaidConsumesShell', UIParent, 'SecureHandlerStateTemplate')
  shell:SetAllPoints(UIParent)
  RC.shell = shell
  bar = CreateFrame('Frame', 'RaidConsumesBar', shell)
  bar:SetFrameStrata('MEDIUM')
  bar:SetMovable(true)
  bar:SetClampedToScreen(true)
  bar.note = bar:CreateFontString(nil, 'OVERLAY', 'GameFontNormal')
  bar.note:SetPoint('BOTTOM', bar, 'TOP', 0, 6)
  bar.note:SetText('Running low - time to restock')
  bar.note:SetTextColor(1, 0.6, 0.1)
  -- a black outline and a shadow, as on the game's own floating text: readable over any background without a box
  local font = bar.note.GetFont and bar.note:GetFont()
  bar.note:SetFont(type(font) == 'string' and font or STANDARD_TEXT_FONT or 'Fonts\\FRIZQT__.TTF', 16, 'OUTLINE')
  bar.note:SetShadowColor(0, 0, 0, 1)
  bar.note:SetShadowOffset(1, -1)
  bar.note:Hide()
  bar.mover = makeMover()
  bar:Hide()
  place()
  -- one button for every kind there is, also those that are off: buttons cannot be made in combat
  for i = 1, #RC.ITEMS do buttons[i] = makeButton(i, RC.ITEMS[i]) end
  if RC.createPoisons then RC.createPoisons() end
  if RC.createImbue then RC.createImbue() end
  if RC.createShield then RC.createShield() end
end

local function help()
  say('/rcons settings - the settings window (also: click the minimap button)')
  say('/rcons minimap - show or hide the minimap button')
  say('/rcons spec - which talent tree the addon found for you, and how')
  say('/rcons - show or hide the bar by hand, wherever you are')
  say('/rcons all - every consumable, or only what you carry (now: ' .. (RC.db.carriedOnly and 'only what you carry' or 'every consumable') .. ')')
  say('/rcons when instance | group | always - inside a raid instance, in a raid group, or always (now: ' .. RC.db.when .. ')')
  say('/rcons row <number> - icons per row (now: ' .. RC.db.perRow .. ')')
  say('/rcons scale <number> - size of the bar, 1 is normal (now: ' .. RC.db.scale .. ')')
  say('/rcons weapon - the poison or imbue button everywhere, or in raids only (now: ' .. (RC.db.weaponAlways ~= false and 'everywhere' or 'raids only') .. ')')
  say('/rcons buffed [minutes] - hide an icon while its buff is on you, until that many minutes are left (now: ' .. (RC.db.hideBuffed and RC.db.showAt .. ' minutes' or 'off') .. ')')
  say('/rcons combat - hide the bar while you are in combat, or keep it (now: ' .. (RC.db.hideInCombat and 'hidden' or 'kept') .. ')')
  say('/rcons lock - lock the bar where it is, or unlock it to drag it (now: ' .. (RC.db.locked and 'locked' or 'unlocked') .. ')')
  say('/rcons reset - back to the middle of the screen')
  say('/rcons news - what is new in this version')
  say('Rogues: the weapon button on the bar has the Poisons tab in the settings window. Shamans: the Imbue tab.')
end

local function command(msg)
  local cmd, arg = (msg or ''):lower():match('^%s*(%S*)%s*(.-)%s*$')
  if cmd == 'help' or cmd == '?' then return help() end
  if cmd == 'settings' or cmd == 'config' or cmd == 'options' then return RC.toggleSettings() end
  if cmd == 'spec' or cmd == 'talents' then
    RC.updateSpec()
    for _, line in ipairs(RC.specReport()) do say(line) end
    return layout()
  end
  if cmd == 'news' then return RC.showNews() end
  if cmd == 'minimap' then RC.db.minimap = RC.db.minimap == false; return RC.updateMinimapButton() end
  if cmd == 'lock' or cmd == 'unlock' then
    local lock = cmd == 'lock' and not RC.db.locked                  -- /rcons lock goes back and forth, /rcons unlock unlocks
    if inCombat() and not lock then return say('Not in combat: the bar cannot be moved then.') end
    RC.setLocked(lock)
    return say(RC.db.locked and 'The bar is locked.' or 'The bar is unlocked: drag it where you want it, then right-click it or type /rcons lock.')
  end
  if inCombat() then return say('Not in combat: the game does not let the bar be changed then.') end
  if cmd == '' or cmd == 'show' or cmd == 'hide' then
    forced = not forced
    say(forced and 'Shown. Type /rcons again to go back to raids only.' or 'Back to showing ' .. (RC.db.when == 'always' and 'always' or 'in raids only') .. '.')
  elseif cmd == 'all' then
    RC.db.carriedOnly = not RC.db.carriedOnly
    say(RC.db.carriedOnly and 'Showing only what you carry.' or 'Showing every consumable, also those you do not carry.')
  elseif cmd == 'when' and (arg == 'instance' or arg == 'group' or arg == 'always') then
    RC.db.when = arg
    say('Shown ' .. (arg == 'instance' and 'inside raid instances' or arg == 'group' and 'while you are in a raid group' or 'always') .. '.')
  elseif cmd == 'row' and tonumber(arg) and tonumber(arg) >= 1 then
    RC.db.perRow = math.floor(tonumber(arg))
  elseif cmd == 'scale' and tonumber(arg) and tonumber(arg) >= 0.5 and tonumber(arg) <= 3 then
    RC.db.scale = tonumber(arg)
  elseif cmd == 'weapon' then
    RC.db.weaponAlways = RC.db.weaponAlways == false
    say(RC.db.weaponAlways and 'The poison or imbue button is shown everywhere.' or 'The poison or imbue button is shown in raids only.')
  elseif cmd == 'buffed' then
    if tonumber(arg) and tonumber(arg) >= 0 then RC.db.showAt = tonumber(arg); RC.db.hideBuffed = true
    else RC.db.hideBuffed = not RC.db.hideBuffed end
    say(RC.db.hideBuffed and 'An icon is hidden while its buff is on you, and is back when ' .. RC.db.showAt .. ' minutes are left.' or 'Icons stay on the bar while their buff is on you.')
    if RC.syncSettings then RC.syncSettings() end
  elseif cmd == 'combat' then
    RC.db.hideInCombat = not RC.db.hideInCombat
    say(RC.db.hideInCombat and 'The bar is hidden while you are in combat.' or 'The bar stays in combat.')
  elseif cmd == 'reset' then
    RC.db.pos = nil
    place()
  else
    return help()
  end
  layout()
end
RC.command = command

local TALENT_EVENTS = { CHARACTER_POINTS_CHANGED = true, PLAYER_TALENT_UPDATE = true, ACTIVE_TALENT_GROUP_CHANGED = true, TRAIT_CONFIG_UPDATED = true, SPELLS_CHANGED = true }
local events = CreateFrame('Frame')
events:SetScript('OnUpdate', function(_, elapsed) RC.tick(elapsed) end)
events:RegisterEvent('ADDON_LOADED')
events:RegisterEvent('PLAYER_LOGIN')
events:SetScript('OnEvent', function(self, event, name)
  if event == 'ADDON_LOADED' then
    if name ~= ADDON then return end
    RaidConsumesDB = type(RaidConsumesDB) == 'table' and RaidConsumesDB or {}
    RC.wasInstalled = next(RaidConsumesDB) ~= nil                    -- saved settings: not a first install
    RaidConsumesCharDB = type(RaidConsumesCharDB) == 'table' and RaidConsumesCharDB or {}
    RC.db, RC.char = RaidConsumesDB, RaidConsumesCharDB
    RC.db.all = nil                                                  -- the setting of version 0.1
    for k, v in pairs(DEFAULTS) do if RC.db[k] == nil then RC.db[k] = v end end
    if type(RC.db.low) ~= 'table' then RC.db.low = {} end
    for i = 1, #RC.CATS do
      local cat = RC.CATS[i]
      local low = type(RC.db.low[cat.key]) == 'table' and RC.db.low[cat.key] or {}
      low.on, low.at = low.on == true, tonumber(low.at) or cat.at
      RC.db.low[cat.key] = low
    end
    if type(RC.char.kinds) ~= 'table' then RC.char.kinds = {} end
    if type(RC.char.prefer) ~= 'table' then RC.char.prefer = {} end
    -- icons hidden with Ctrl-right-click in versions before 0.7 are kinds that are off now
    if type(RC.db.hidden) == 'table' then
      for key, off in pairs(RC.db.hidden) do if off and RC.char.kinds[key] == nil then RC.char.kinds[key] = false end end
      RC.db.hidden = nil
    end
  elseif event == 'PLAYER_LOGIN' then
    if not RC.db then return end
    if UnitClass then
      local ok, _, token = pcall(UnitClass, 'player')
      if ok and type(token) == 'string' then RC.class = token end
    end
    RC.updateSpec()
    create()
    for _, e in ipairs({ 'PLAYER_ENTERING_WORLD', 'ZONE_CHANGED_NEW_AREA', 'GROUP_ROSTER_UPDATE', 'BAG_UPDATE', 'BAG_UPDATE_DELAYED',
      'BAG_UPDATE_COOLDOWN', 'GET_ITEM_INFO_RECEIVED', 'PLAYER_REGEN_ENABLED', 'PLAYER_REGEN_DISABLED', 'SKILL_LINES_CHANGED', 'UNIT_AURA',
      'CHARACTER_POINTS_CHANGED', 'PLAYER_TALENT_UPDATE', 'ACTIVE_TALENT_GROUP_CHANGED', 'TRAIT_CONFIG_UPDATED', 'SPELLS_CHANGED' }) do pcall(self.RegisterEvent, self, e) end
    SLASH_RAIDCONSUMES1, SLASH_RAIDCONSUMES2 = '/rcons', '/raidconsumes'
    SlashCmdList.RAIDCONSUMES = command
    layout()
    if RC.newsCheck then RC.newsCheck() end
  elseif event == 'UNIT_AURA' then
    if name == 'player' and bar then                                 -- your buffs changed
      RC.soon('aura', function()
        timers()
        if RC.shieldRefresh then RC.shieldRefresh() end
        if buffedChanged() then layout() end
      end)
    end
  elseif event == 'BAG_UPDATE_COOLDOWN' or event == 'GET_ITEM_INFO_RECEIVED' then
    if bar and (event ~= 'GET_ITEM_INFO_RECEIVED' or isOurs(name)) then
      RC.soon('refresh', function() refresh(); if RC.poisonRefresh then RC.poisonRefresh() end; if RC.imbueRefresh then RC.imbueRefresh() end end)
    end
  elseif event == 'PLAYER_REGEN_DISABLED' then
    -- combat begins with the bar unlocked: the mover steps aside so that the icons can be clicked, and comes back after
    if bar and RC.db.locked == false then RC.dragStop(); bar.mover:Hide(); pending = true end
  elseif event == 'PLAYER_REGEN_ENABLED' then
    RC.bagsChanged()
    if pending or (RC.poisonPending and RC.poisonPending()) or (RC.imbuePending and RC.imbuePending()) or (RC.shieldPending and RC.shieldPending()) then layout() end
  elseif TALENT_EVENTS[event] then
    -- talents or spells changed: look again which tree you are in
    if RC.updateSpec() then
      layout()
      if RC.syncSettings then RC.syncSettings() end
    end
  elseif event == 'BAG_UPDATE' then
    RC.bagsChanged()                                                 -- the redraw follows with BAG_UPDATE_DELAYED
  else
    RC.bagsChanged()
    RC.soon('layout', layout)
  end
end)
