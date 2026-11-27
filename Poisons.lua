-- The poison button of a rogue: one button for both weapons, with a cell of its own on the bar, right after the icon
-- for weapon oils and stones. (In Forever a weapon can hold a poison and an oil or stone at the same time, so the two
-- are separate.)
-- A left-click puts the poison picked for the main hand on the main hand, a right-click the one picked for the off
-- hand on the off hand. The button shows how long the poison on each weapon lasts. Holding the mouse over it opens a
-- list of the poisons: a left-click in the list puts that one on the main hand and makes it the main hand's from then
-- on, a right-click does the same for the off hand.
--
-- The button and the list entries are secure buttons, like the icons of the bar: in combat a click still works, but the
-- game does not let the list be opened or closed, nor the button be given another poison. A poison picked in combat
-- reaches the button when combat ends.
local ADDON, RC = ...

local SIZE, ROW, LIST_WIDTH = 36, 24, 230
local HANDS = {
  { key = 'mh', slot = 16, short = 'MH', name = 'Main hand', click = 'Left-click' },
  { key = 'oh', slot = 17, short = 'OH', name = 'Off hand', click = 'Right-click' },
}
local DEFAULTS = { on = true, warn = 5, mh = 'instantPoison', oh = 'deadlyPoison' }
local frame, button, list
local kinds, entries = {}, {}
local pending = false

RC.POISON_HANDS = HANDS

local function isSecret(v) return issecretvalue ~= nil and issecretvalue(v) or false end
local function inCombat() return InCombatLockdown ~= nil and InCombatLockdown() or false end

-- the saved choices of this character, filled in where something is missing
function RC.poisonSettings()
  if type(RC.char.poisons) ~= 'table' then RC.char.poisons = {} end
  local s = RC.char.poisons
  for k, v in pairs(DEFAULTS) do if s[k] == nil then s[k] = v end end
  return s
end

-- Does this character have the poison button? Then the bar leaves the poisons to it.
function RC.poisonButtonsOn()
  return RC.class == 'ROGUE' and RC.char ~= nil and RC.poisonSettings().on == true
end
-- Is this kind one of those on the poison button?
function RC.isPoison(key)
  for i = 1, #RC.POISON_KINDS do if RC.POISON_KINDS[i] == key then return true end end
  return false
end

local function kindOf(key)
  for i = 1, #kinds do if kinds[i].key == key then return kinds[i] end end
  return kinds[1]
end

-- the item of a kind that a click uses (the first one you carry, or else the first), and how many you carry of the kind;
-- the number is nil when the game does not say
local function carried(item)
  local total, first = 0, nil
  for j = 1, #item.ids do
    local n = RC.itemCount(item.ids[j])
    if n == nil then return first or item.ids[1], nil end
    total = total + n
    if n > 0 and not first then first = item.ids[j] end
  end
  return first or item.ids[1], total
end

-- Is there a poison (or anything else that wears off) on the weapon in this slot, and for how many more seconds?
-- nil when the game does not say.
local function onWeapon(slot)
  if type(GetWeaponEnchantInfo) ~= 'function' then return nil end
  local ok, hasMain, mainLeft, _, _, hasOff, offLeft = pcall(GetWeaponEnchantInfo)
  if not ok then return nil end
  local has, left = hasMain, mainLeft
  if slot == 17 then has, left = hasOff, offLeft end
  if isSecret(has) or isSecret(left) then return nil end
  if not has then return false, 0 end
  return true, type(left) == 'number' and left / 1000 or 0
end

local function hasWeapon(slot)
  if type(GetInventoryItemID) ~= 'function' then return true end
  local ok, id = pcall(GetInventoryItemID, 'player', slot)
  return not ok or id ~= nil
end

local function timeText(seconds)
  if seconds >= 60 then return math.ceil(seconds / 60) .. 'm' end
  return math.max(0, math.floor(seconds)) .. 's'
end

-- Is the mouse over this frame? The frame's own way of telling first, then the game's older function. When neither
-- answers, the mouse counts as away: a list that cannot be closed is worse than one that closes too soon.
local function mouseOver(f)
  if f.IsMouseOver then
    local ok, yes = pcall(f.IsMouseOver, f)
    if ok and type(yes) == 'boolean' then return yes end
  end
  if type(MouseIsOver) == 'function' then
    local ok, yes = pcall(MouseIsOver, f)
    if ok and yes ~= nil then return yes and true or false end
  end
  return false
end

-- Does the button take its place on the bar now? Where the whole bar is shown: yes. Anywhere else only as a reminder,
-- like the icons: when the reminder of the group "Other" is on and one hand's pick is down to its number or fewer.
-- The frame, or nil.
function RC.poisonSlot(here)
  if not frame or not RC.poisonButtonsOn() then return nil end
  if here then return frame end
  local low = RC.db.low.other
  if low and low.on and math.min(button.have.mh, button.have.oh) <= (tonumber(low.at) or 0) then return frame end
  return nil
end

-- how long the poison on each weapon lasts: allowed in combat, and redone every second
local function refreshTimers()
  local b = button
  local warn = (tonumber(RC.poisonSettings().warn) or 0) * 60
  local worst = 0                                                    -- 0 fine, 1 running out, 2 no poison
  for i = 1, #HANDS do
    local hand = HANDS[i]
    local text = b.times[hand.key]
    local weapon = hasWeapon(hand.slot)
    local has, left = onWeapon(hand.slot)
    if not weapon then
      b.state[hand.key] = 'empty'
      text:SetText('')
    elseif has == false then
      b.state[hand.key] = 'missing'
      text:SetText(hand.short .. ' !')
      text:SetTextColor(1, 0.3, 0.3)
      worst = 2
    elseif has then
      local low = left <= warn
      b.state[hand.key] = low and 'low' or 'ok'
      text:SetText(hand.short .. ' ' .. timeText(left))
      if low then text:SetTextColor(1, 0.6, 0.1); worst = math.max(worst, 1) else text:SetTextColor(1, 1, 1) end
    end
  end
  if worst == 2 then b.edge:SetColorTexture(1, 0.15, 0.15, 1)
  elseif worst == 1 then b.edge:SetColorTexture(1, 0.6, 0.1, 1)
  else b.edge:SetColorTexture(0, 0, 0, 0.85) end
end

-- numbers and icons: allowed in combat
local function refresh()
  if not frame then return end
  local s = RC.poisonSettings()
  local b = button
  local none = true
  for i = 1, #HANDS do
    local hand = HANDS[i]
    b.kind[hand.key] = kindOf(s[hand.key])
    local id, total = carried(b.kind[hand.key])
    b.want[hand.key] = id
    if total ~= nil then b.have[hand.key] = total end
    if b.have[hand.key] > 0 then none = false end
  end
  b.icon:SetTexture(RC.itemIcon(b.want.mh))
  b.icon:SetDesaturated(none)
  b.icon:SetAlpha(none and 0.45 or 1)
  for j = 1, #entries do
    local e = entries[j]
    local id, total = carried(e.kind)
    e.want = id
    e.icon:SetTexture(RC.itemIcon(id))
    if total ~= nil then
      e.have = total
      e.count:SetText(tostring(total))
      if total == 0 then e.count:SetTextColor(1, 0.3, 0.3) else e.count:SetTextColor(1, 1, 1) end
      e.icon:SetDesaturated(total == 0)
    end
    -- which hands this one is picked for
    local mark = ''
    for i = 1, #HANDS do if b.kind[HANDS[i].key] == e.kind then mark = mark .. (mark == '' and '' or ' ') .. HANDS[i].short end end
    e.mark:SetText(mark)
    e.name:SetTextColor(mark ~= '' and 1 or 0.9, mark ~= '' and 0.82 or 0.9, mark ~= '' and 0 or 0.9)
  end
  refreshTimers()
end
RC.poisonRefresh = refresh

-- which item each click uses, whether the button is shown and how big it is: only out of combat.
-- Where on the bar it sits is the bar's business (Core.lua), which asks RC.poisonSlot.
local function layout()
  if not frame then return end
  refresh()
  if inCombat() then pending = true; return end
  pending = false
  local b = button
  for i = 1, #HANDS do
    local hand = HANDS[i]
    if b.id[hand.key] ~= b.want[hand.key] then
      b.id[hand.key] = b.want[hand.key]
      b:SetAttribute('item' .. i, 'item:' .. b.id[hand.key])
    end
  end
  for j = 1, #entries do
    local e = entries[j]
    if e.id ~= e.want then e.id = e.want; e:SetAttribute('item', 'item:' .. e.id) end
  end
  frame:SetScale(tonumber(RC.db.scale) or 1)                         -- the size of the bar it sits on
  local show = RC.poisonSlot(RC.wantShown()) ~= nil
  if not show then list:Hide() end
  frame:SetShown(show)
end
RC.poisonLayout = layout
function RC.poisonPending() return pending end

-- Pick what a hand ('mh' or 'oh') gets. In combat the button follows when combat ends.
function RC.setPoison(hand, key)
  RC.poisonSettings()[hand] = kindOf(key).key
  RC.layout()
  if RC.syncSettings then RC.syncSettings() end
end

-- Change one of the settings of the poison button.
function RC.setPoisonOption(name, value)
  RC.poisonSettings()[name] = value
  RC.layout()                                                        -- the bar gives up or takes back the poison icons
  if RC.syncSettings then RC.syncSettings() end
end

-- one line of the list: left-click for the main hand, right-click for the off hand
local function makeEntry(j, kind)
  local e = CreateFrame('Button', 'RaidConsumesPoisonEntry' .. j, list, 'SecureActionButtonTemplate')
  e.kind, e.id, e.want, e.have = kind, kind.ids[1], kind.ids[1], 0
  e:SetSize(LIST_WIDTH - 8, ROW)
  e:SetPoint('TOPLEFT', list, 'TOPLEFT', 4, -4 - (j - 1) * ROW)
  e:RegisterForClicks('AnyUp', 'AnyDown')
  e:SetAttribute('type1', 'item')
  e:SetAttribute('type2', 'item')
  e:SetAttribute('item', 'item:' .. e.id)
  e:SetAttribute('target-slot1', 16)
  e:SetAttribute('target-slot2', 17)
  e.icon = e:CreateTexture(nil, 'ARTWORK')
  e.icon:SetSize(ROW - 4, ROW - 4); e.icon:SetPoint('LEFT', e, 'LEFT', 2, 0); e.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  e.name = e:CreateFontString(nil, 'OVERLAY', 'GameFontHighlightSmall')
  e.name:SetPoint('LEFT', e.icon, 'RIGHT', 6, 0)
  e.name:SetText(kind.label)
  e.count = e:CreateFontString(nil, 'OVERLAY', 'NumberFontNormal')
  e.count:SetPoint('RIGHT', e, 'RIGHT', -4, 0)
  e.mark = e:CreateFontString(nil, 'OVERLAY', 'GameFontNormalSmall')
  e.mark:SetPoint('RIGHT', e, 'RIGHT', -30, 0)
  e:SetHighlightTexture('Interface\\QuestFrame\\UI-QuestTitleHighlight', 'ADD')
  -- the click itself is the game's: it puts the poison on the weapon. Afterwards the button remembers it for that hand.
  e:SetScript('PostClick', function(self, mouse)
    RC.setPoison(mouse == 'RightButton' and 'oh' or 'mh', self.kind.key)
  end)
  return e
end

local function makeButton()
  local b = CreateFrame('Button', 'RaidConsumesPoisonButton', frame, 'SecureActionButtonTemplate')
  b.kind, b.have, b.want, b.id, b.state, b.times = {}, { mh = 0, oh = 0 }, {}, {}, {}, {}
  b:SetAllPoints(frame)
  b:RegisterForClicks('AnyUp', 'AnyDown')
  for i = 1, #HANDS do
    local hand = HANDS[i]
    b.kind[hand.key], b.want[hand.key], b.id[hand.key] = kinds[1], kinds[1].ids[1], kinds[1].ids[1]
    b:SetAttribute('type' .. i, 'item')                              -- 1 is the left button, 2 the right
    b:SetAttribute('item' .. i, 'item:' .. b.id[hand.key])
    b:SetAttribute('target-slot' .. i, hand.slot)
  end

  b.edge = b:CreateTexture(nil, 'BACKGROUND')
  b.edge:SetColorTexture(0, 0, 0, 0.85); b.edge:SetPoint('TOPLEFT', b, 'TOPLEFT', -1, 1); b.edge:SetPoint('BOTTOMRIGHT', b, 'BOTTOMRIGHT', 1, -1)
  b.icon = b:CreateTexture(nil, 'ARTWORK')
  b.icon:SetAllPoints(b); b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  -- the time left on each weapon: the main hand at the top, the off hand at the bottom
  b.times.mh = b:CreateFontString(nil, 'OVERLAY', 'GameFontNormalSmall')
  b.times.mh:SetPoint('TOP', b, 'TOP', 0, -3)
  b.times.oh = b:CreateFontString(nil, 'OVERLAY', 'GameFontNormalSmall')
  b.times.oh:SetPoint('BOTTOM', b, 'BOTTOM', 0, 3)
  b:SetHighlightTexture('Interface\\Buttons\\ButtonHilight-Square', 'ADD')

  b:SetScript('OnEnter', function(self)
    if not inCombat() then list.away = 0; list:Show() end
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, 'ANCHOR_BOTTOM')
    GameTooltip:SetText('Poisons', 1, 0.82, 0)
    for i = 1, #HANDS do
      local hand = HANDS[i]
      GameTooltip:AddLine(hand.click .. ': ' .. hand.name:lower() .. ', ' .. self.kind[hand.key].label .. ' (' .. self.have[hand.key] .. ' in your bags)', 1, 1, 1)
      if self.state[hand.key] == 'missing' then GameTooltip:AddLine('No poison on your ' .. hand.name:lower() .. ' weapon', 1, 0.3, 0.3) end
    end
    GameTooltip:AddLine('The list above: pick another poison.', 0.6, 0.6, 0.6)
    GameTooltip:AddLine('Shift-drag: move the bar', 0.6, 0.6, 0.6)
    GameTooltip:Show()
  end)
  b:SetScript('OnLeave', function() if GameTooltip then GameTooltip:Hide() end end)
  -- it is part of the bar: dragging it moves the bar
  b:RegisterForDrag('LeftButton')
  b:SetScript('OnDragStart', function() RC.dragStart() end)
  b:SetScript('OnDragStop', function() RC.dragStop() end)
  return b
end

-- the list, above the button
local function makeList()
  list = CreateFrame('Frame', 'RaidConsumesPoisonList', frame, BackdropTemplateMixin and 'BackdropTemplate' or nil)
  list:SetSize(LIST_WIDTH, #kinds * ROW + 8 + 30)
  list:SetPoint('BOTTOMLEFT', frame, 'TOPLEFT', -2, 2)
  list:SetFrameStrata('DIALOG')
  if list.SetBackdrop then
    list:SetBackdrop({ bgFile = 'Interface\\Tooltips\\UI-Tooltip-Background', edgeFile = 'Interface\\Tooltips\\UI-Tooltip-Border',
      tile = true, tileSize = 16, edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    list:SetBackdropColor(0, 0, 0, 0.9)
  end
  list.title = list:CreateFontString(nil, 'OVERLAY', 'GameFontDisableSmall')
  list.title:SetPoint('BOTTOMLEFT', list, 'BOTTOMLEFT', 8, 6)
  list.title:SetText('Left-click: main hand\nRight-click: off hand')
  list.title:SetJustifyH('LEFT')
  list:Hide()
  for j = 1, #kinds do entries[j] = makeEntry(j, kinds[j]) end
  -- the list closes a moment after the mouse has left both it and the button
  list.away = 0
  list:SetScript('OnUpdate', function(self, elapsed)
    if mouseOver(self) or mouseOver(button) then self.away = 0; return end
    self.away = self.away + (elapsed or 0)
    if self.away > 0.3 and not inCombat() then self:Hide() end
  end)
end

-- called by the bar when it is made, at login
function RC.createPoisons()
  if frame then return end
  for i = 1, #RC.POISON_KINDS do
    for j = 1, #RC.ITEMS do if RC.ITEMS[j].key == RC.POISON_KINDS[i] then kinds[#kinds + 1] = RC.ITEMS[j] end end
  end
  RC.poisonKinds = kinds
  frame = CreateFrame('Frame', 'RaidConsumesPoisons', RC.shell or UIParent)
  frame:SetFrameStrata('MEDIUM')
  frame:SetSize(SIZE, SIZE)
  frame:SetPoint('CENTER', UIParent, 'CENTER', 0, -180)              -- until the bar gives it its place
  frame:Hide()
  button = makeButton()
  makeList()
  RC.poisonButton, RC.poisonEntries = button, entries

  -- the time left counts down by itself
  frame.since = 0
  frame:SetScript('OnUpdate', function(self, elapsed)
    self.since = self.since + (elapsed or 0)
    if self.since >= 1 then self.since = 0; refreshTimers() end
  end)
  local events = CreateFrame('Frame')
  for _, e in ipairs({ 'UNIT_INVENTORY_CHANGED', 'PLAYER_EQUIPMENT_CHANGED', 'PLAYER_REGEN_DISABLED' }) do pcall(events.RegisterEvent, events, e) end
  events:SetScript('OnEvent', function(_, event)
    -- the last moment at which the list can still be closed: in combat it would stay open
    if event == 'PLAYER_REGEN_DISABLED' then list:Hide() else refresh() end
  end)
end
