-- The imbue button of a shaman: a cell of its own on the bar, right after the icon for weapon oils and stones.
-- (In Forever an imbue lasts 60 minutes and can be on a weapon together with an oil or a stone, so the two are separate.)
-- A click casts the weapon imbue picked in the settings window on the main hand, and the button shows how long the
-- imbue on the weapon lasts. A red edge and a mark when the weapon has none, orange when it is about to run out.
--
-- The button is a secure button, like the icons of the bar: in combat a click still casts, but the game does not let
-- the button be given another spell, nor be shown or hidden. A change made in combat follows when combat ends.
local ADDON, RC = ...

local SIZE = 36
-- id: the first rank of the spell, used to ask the game for the spell's name in a client that is not in English.
-- The spell is cast by name, which gives the highest rank you know.
local IMBUES = {
  { key = 'windfury', label = 'Windfury Weapon', id = 8232, icon = 'Interface\\Icons\\Spell_Nature_Cyclone' },
  { key = 'flametongue', label = 'Flametongue Weapon', id = 8024, icon = 'Interface\\Icons\\Spell_Fire_FlameTounge' },
  { key = 'rockbiter', label = 'Rockbiter Weapon', id = 8017, icon = 'Interface\\Icons\\Spell_Nature_RockBiter' },
  { key = 'frostbrand', label = 'Frostbrand Weapon', id = 8033, icon = 'Interface\\Icons\\Spell_Frost_FrostBrand' },
}
local DEFAULTS = { on = true, warn = 5, spell = 'windfury' }
local frame, button
local pending = false

RC.IMBUES = IMBUES

local function isSecret(v) return issecretvalue ~= nil and issecretvalue(v) or false end
local function inCombat() return InCombatLockdown ~= nil and InCombatLockdown() or false end

-- the saved choices of this character, filled in where something is missing
function RC.imbueSettings()
  if type(RC.char.imbue) ~= 'table' then RC.char.imbue = {} end
  local s = RC.char.imbue
  for k, v in pairs(DEFAULTS) do if s[k] == nil then s[k] = v end end
  return s
end

-- Does this character have the imbue button?
function RC.imbueOn()
  return RC.class == 'SHAMAN' and RC.char ~= nil and RC.imbueSettings().on == true
end

-- Does the button take its place on the bar now? Only where the whole bar is shown: an imbue is a spell, so there
-- is nothing to run low on and nothing to remind of outside raids. The frame, or nil.
function RC.imbueSlot(here)
  if frame and here and RC.imbueOn() then return frame end
  return nil
end

local function imbueOf(key)
  for i = 1, #IMBUES do if IMBUES[i].key == key then return IMBUES[i] end end
  return IMBUES[1]
end

-- The name to cast the spell by: the English one in an English client, the game's own name for it anywhere else.
local function spellName(imbue)
  local locale = type(GetLocale) == 'function' and GetLocale() or 'enUS'
  if locale == 'enUS' or locale == 'enGB' then return imbue.label end
  local ask = (C_Spell and C_Spell.GetSpellName) or GetSpellInfo
  if type(ask) == 'function' then
    local ok, name = pcall(ask, imbue.id)
    if ok and type(name) == 'string' and not isSecret(name) and name ~= '' then return name end
  end
  return imbue.label
end

-- Is there an imbue (or anything else that wears off) on the main hand, and for how many more seconds?
-- nil when the game does not say.
local function onWeapon()
  if type(GetWeaponEnchantInfo) ~= 'function' then return nil end
  local ok, has, left = pcall(GetWeaponEnchantInfo)
  if not ok or isSecret(has) or isSecret(left) then return nil end
  if not has then return false, 0 end
  return true, type(left) == 'number' and left / 1000 or 0
end

local function hasWeapon()
  if type(GetInventoryItemID) ~= 'function' then return true end
  local ok, id = pcall(GetInventoryItemID, 'player', 16)
  return not ok or id ~= nil
end

local function timeText(seconds)
  if seconds >= 60 then return math.ceil(seconds / 60) .. 'm' end
  return math.max(0, math.floor(seconds)) .. 's'
end

-- the icon and how long the imbue lasts: allowed in combat, and redone every second
local function refresh()
  if not frame then return end
  local s = RC.imbueSettings()
  local b = button
  b.imbue = imbueOf(s.spell)
  b.icon:SetTexture(b.imbue.icon)
  local weapon = hasWeapon()
  local has, left = onWeapon()
  if not weapon then
    b.state = 'empty'
    b.time:SetText('')
    b.edge:SetColorTexture(0, 0, 0, 0.85)
  elseif has == false then
    b.state = 'missing'
    b.time:SetText('!')
    b.time:SetTextColor(1, 0.3, 0.3)
    b.edge:SetColorTexture(1, 0.15, 0.15, 1)
  elseif has then
    local low = left <= (tonumber(s.warn) or 0) * 60
    b.state = low and 'low' or 'ok'
    b.time:SetText(timeText(left))
    if low then b.time:SetTextColor(1, 0.6, 0.1); b.edge:SetColorTexture(1, 0.6, 0.1, 1)
    else b.time:SetTextColor(1, 1, 1); b.edge:SetColorTexture(0, 0, 0, 0.85) end
  end
  b.icon:SetDesaturated(not weapon)
  b.icon:SetAlpha(weapon and 1 or 0.45)
end
RC.imbueRefresh = refresh

-- which spell a click casts, whether the button is shown and how big it is: only out of combat.
-- Where on the bar it sits is the bar's business (Core.lua), which asks RC.imbueSlot.
local function layout()
  if not frame then return end
  refresh()
  if inCombat() then pending = true; return end
  pending = false
  local name = spellName(button.imbue)
  if button.spell ~= name then button.spell = name; button:SetAttribute('spell', name) end
  frame:SetScale(tonumber(RC.db.scale) or 1)                         -- the size of the bar it sits on
  frame:SetShown(RC.imbueSlot(RC.wantShown()) ~= nil)
end
RC.imbueLayout = layout
function RC.imbuePending() return pending end

-- Pick the imbue the button casts. In combat the button follows when combat ends.
function RC.setImbue(key)
  RC.imbueSettings().spell = imbueOf(key).key
  RC.layout()
  if RC.syncSettings then RC.syncSettings() end
end

-- Change one of the settings of the imbue button.
function RC.setImbueOption(name, value)
  RC.imbueSettings()[name] = value
  RC.layout()                                                        -- the bar makes or takes away its cell
  if RC.syncSettings then RC.syncSettings() end
end

-- called by the bar when it is made, at login
function RC.createImbue()
  if frame then return end
  frame = CreateFrame('Frame', 'RaidConsumesImbue', RC.shell or UIParent)
  frame:SetFrameStrata('MEDIUM')
  frame:SetSize(SIZE, SIZE)
  frame:SetPoint('CENTER', UIParent, 'CENTER', 0, -180)              -- until the bar gives it its place
  frame:Hide()

  local b = CreateFrame('Button', 'RaidConsumesImbueButton', frame, 'SecureActionButtonTemplate')
  button = b
  b.imbue = IMBUES[1]
  b:SetAllPoints(frame)
  b:RegisterForClicks('AnyUp', 'AnyDown')
  b:SetAttribute('type1', 'spell')                                   -- the left button only
  b.edge = b:CreateTexture(nil, 'BACKGROUND')
  b.edge:SetColorTexture(0, 0, 0, 0.85); b.edge:SetPoint('TOPLEFT', b, 'TOPLEFT', -1, 1); b.edge:SetPoint('BOTTOMRIGHT', b, 'BOTTOMRIGHT', 1, -1)
  b.icon = b:CreateTexture(nil, 'ARTWORK')
  b.icon:SetAllPoints(b); b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  b.time = b:CreateFontString(nil, 'OVERLAY', 'GameFontNormal')
  b.time:SetPoint('CENTER', b, 'CENTER', 0, -2)
  b:SetHighlightTexture('Interface\\Buttons\\ButtonHilight-Square', 'ADD')
  b:SetScript('OnEnter', function(self)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, 'ANCHOR_BOTTOM')
    GameTooltip:SetText(self.imbue.label, 1, 0.82, 0)
    if self.state == 'missing' then GameTooltip:AddLine('No imbue on your weapon', 1, 0.3, 0.3)
    elseif self.state == 'empty' then GameTooltip:AddLine('No weapon in your main hand', 0.6, 0.6, 0.6) end
    GameTooltip:AddLine('Click: cast it on your main hand.', 0.6, 0.6, 0.6)
    GameTooltip:AddLine('Another imbue: the Imbue tab of the settings.', 0.6, 0.6, 0.6)
    GameTooltip:AddLine('Shift-drag: move the bar', 0.6, 0.6, 0.6)
    GameTooltip:Show()
  end)
  b:SetScript('OnLeave', function() if GameTooltip then GameTooltip:Hide() end end)
  -- it is part of the bar: dragging it moves the bar
  b:RegisterForDrag('LeftButton')
  b:SetScript('OnDragStart', function() RC.dragStart() end)
  b:SetScript('OnDragStop', function() RC.dragStop() end)

  -- the time left counts down by itself
  frame.since = 0
  frame:SetScript('OnUpdate', function(self, elapsed)
    self.since = self.since + (elapsed or 0)
    if self.since >= 1 then self.since = 0; refresh() end
  end)
  local events = CreateFrame('Frame')
  for _, e in ipairs({ 'UNIT_INVENTORY_CHANGED', 'PLAYER_EQUIPMENT_CHANGED' }) do pcall(events.RegisterEvent, events, e) end
  events:SetScript('OnEvent', refresh)
end
