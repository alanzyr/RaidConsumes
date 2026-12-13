-- The Water Shield button of a shaman: a cell of its own on the bar, right after the imbue button.
-- A click casts Water Shield, and the button shows how long the shield on you lasts. A red edge and a mark when you
-- have none, orange in its last minute.
--
-- The button is a secure button, like the icons of the bar: in combat a click still casts, but the game does not let
-- the button be shown or hidden. A change made in combat follows when combat ends.
local ADDON, RC = ...

local SIZE = 36
-- id: the spell and the buff it leaves on you, also used to ask the game for the spell's name in a client that is
-- not in English. The spell is cast by name.
local SHIELD = { label = 'Water Shield', id = 408510, icon = 'Interface\\Icons\\Ability_Shaman_WaterShield' }
local DEFAULTS = { on = true }
local frame, button
local pending = false

local function isSecret(v) return issecretvalue ~= nil and issecretvalue(v) or false end
local function inCombat() return InCombatLockdown ~= nil and InCombatLockdown() or false end

-- the saved choices of this character, filled in where something is missing
function RC.shieldSettings()
  if type(RC.char.shield) ~= 'table' then RC.char.shield = {} end
  local s = RC.char.shield
  for k, v in pairs(DEFAULTS) do if s[k] == nil then s[k] = v end end
  return s
end

-- Does this character have the Water Shield button?
function RC.shieldOn()
  return RC.class == 'SHAMAN' and RC.char ~= nil and RC.shieldSettings().on == true
end

-- Does the button take its place on the bar now? Where the imbue button does. The frame, or nil.
function RC.shieldSlot(here)
  if frame and here and RC.shieldOn() then return frame end
  return nil
end

-- The name to cast the spell by: the English one in an English client, the game's own name for it anywhere else.
local function spellName()
  local locale = type(GetLocale) == 'function' and GetLocale() or 'enUS'
  if locale == 'enUS' or locale == 'enGB' then return SHIELD.label end
  local ask = (C_Spell and C_Spell.GetSpellName) or GetSpellInfo
  if type(ask) == 'function' then
    local ok, name = pcall(ask, SHIELD.id)
    if ok and type(name) == 'string' and not isSecret(name) and name ~= '' then return name end
  end
  return SHIELD.label
end

local function timeText(seconds)
  if seconds >= 60 then return math.ceil(seconds / 60) .. 'm' end
  return math.max(0, math.floor(seconds)) .. 's'
end

-- how long the shield lasts: allowed in combat, and redone every second
local function refresh()
  if not frame then return end
  local b = button
  local ends = RC.auraEnd and RC.auraEnd(SHIELD.id)
  local left = ends and ends - GetTime()
  if left and left > 0 then
    local low = left <= 60
    b.state = low and 'low' or 'ok'
    b.time:SetText(timeText(left))
    if low then b.time:SetTextColor(1, 0.6, 0.1); b.edge:SetColorTexture(1, 0.6, 0.1, 1)
    else b.time:SetTextColor(1, 1, 1); b.edge:SetColorTexture(0, 0, 0, 0.85) end
  else
    b.state = 'missing'
    b.time:SetText('!')
    b.time:SetTextColor(1, 0.3, 0.3)
    b.edge:SetColorTexture(1, 0.15, 0.15, 1)
  end
end
RC.shieldRefresh = refresh

-- whether the button is shown and how big it is: only out of combat.
-- Where on the bar it sits is the bar's business (Core.lua), which asks RC.shieldSlot.
local function layout()
  if not frame then return end
  refresh()
  if inCombat() then pending = true; return end
  pending = false
  local name = spellName()
  if button.spell ~= name then button.spell = name; button:SetAttribute('spell', name) end
  frame:SetScale(tonumber(RC.db.scale) or 1)                         -- the size of the bar it sits on
  frame:SetShown(RC.shieldSlot(RC.weaponHere()) ~= nil)
end
RC.shieldLayout = layout
function RC.shieldPending() return pending end

-- Change one of the settings of the Water Shield button.
function RC.setShieldOption(name, value)
  RC.shieldSettings()[name] = value
  RC.layout()                                                        -- the bar makes or takes away its cell
  if RC.syncSettings then RC.syncSettings() end
end

-- called by the bar when it is made, at login
function RC.createShield()
  if frame then return end
  frame = CreateFrame('Frame', 'RaidConsumesShield', RC.shell or UIParent)
  frame:SetFrameStrata('MEDIUM')
  frame:SetSize(SIZE, SIZE)
  frame:SetPoint('CENTER', UIParent, 'CENTER', 0, -180)              -- until the bar gives it its place
  frame:Hide()

  local b = CreateFrame('Button', 'RaidConsumesShieldButton', frame, 'SecureActionButtonTemplate')
  button = b
  b:SetAllPoints(frame)
  b:RegisterForClicks('AnyUp', 'AnyDown')
  b:SetAttribute('type1', 'spell')                                   -- the left button only
  b.edge = b:CreateTexture(nil, 'BACKGROUND')
  b.edge:SetColorTexture(0, 0, 0, 0.85); b.edge:SetPoint('TOPLEFT', b, 'TOPLEFT', -1, 1); b.edge:SetPoint('BOTTOMRIGHT', b, 'BOTTOMRIGHT', 1, -1)
  b.icon = b:CreateTexture(nil, 'ARTWORK')
  b.icon:SetAllPoints(b); b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  b.icon:SetTexture(SHIELD.icon)
  b.time = b:CreateFontString(nil, 'OVERLAY', 'GameFontNormal')
  b.time:SetPoint('CENTER', b, 'CENTER', 0, -2)
  b:SetHighlightTexture('Interface\\Buttons\\ButtonHilight-Square', 'ADD')
  b:SetScript('OnEnter', function(self)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, 'ANCHOR_BOTTOM')
    GameTooltip:SetText(SHIELD.label, 1, 0.82, 0)
    if self.state == 'missing' then GameTooltip:AddLine('No Water Shield on you', 1, 0.3, 0.3) end
    GameTooltip:AddLine('Click: cast it.', 0.6, 0.6, 0.6)
    GameTooltip:AddLine('Turn it off: the Imbue tab of the settings.', 0.6, 0.6, 0.6)
    GameTooltip:Show()
  end)
  b:SetScript('OnLeave', function() if GameTooltip then GameTooltip:Hide() end end)

  -- the time left counts down by itself
  frame.since = 0
  frame:SetScript('OnUpdate', function(self, elapsed)
    self.since = self.since + (elapsed or 0)
    if self.since >= 1 then self.since = 0; refresh() end
  end)
end
