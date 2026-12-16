-- The settings window, in three tabs.
-- Settings: the size of the bar, how many icons go on a row, and a reminder for each group of consumables (outside
-- raids, show the icons of that group that are down to the given number or fewer).
-- Consumables: every kind of consumable the addon knows, with the items of each kind and how many you carry, and a
-- tick box that puts the kind on the bar for this character.
-- Poisons: the rogue's poison button (see Poisons.lua): whether and where it is shown, and the poison of each weapon.
-- Imbue: the shaman's imbue button (see Imbue.lua): whether and where it is shown, and the imbue it casts.
--        Also the tick box for the shaman's Water Shield button (see Shield.lua).
-- While the window is open the bar is shown wherever you are, so that a change can be seen. The window is the addon's
-- own frame and is not a secure one, but the bar is: a change made in combat reaches the bar when combat ends.
local ADDON, RC = ...

local win
RC.ui = { rows = {}, kinds = {}, items = {}, tabs = {}, pages = {}, tab = 'settings' }

local WIDTH, HEIGHT, ROW, SUB = 400, 480, 22, 16
local function percent(v) return math.floor(v * 100 + 0.5) end

-- A slider with its label on the left. text(v) is the label; set(v) is called with a new value.
local function makeSlider(page, name, y, min, max, step, text, set)
  local label = page:CreateFontString(nil, 'OVERLAY', 'GameFontHighlight')
  label:SetPoint('TOPLEFT', page, 'TOPLEFT', 18, y - 2)
  local slider = CreateFrame('Slider', name, page)
  slider:SetOrientation('HORIZONTAL')
  slider:SetSize(200, 18)
  slider:SetPoint('TOPLEFT', page, 'TOPLEFT', 176, y)
  slider:SetMinMaxValues(min, max)
  slider:SetValueStep(step)
  if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
  local track = slider:CreateTexture(nil, 'BACKGROUND')
  track:SetColorTexture(0, 0, 0, 0.7); track:SetHeight(6)
  track:SetPoint('LEFT', slider, 'LEFT', 0, 0); track:SetPoint('RIGHT', slider, 'RIGHT', 0, 0)
  local thumb = slider:CreateTexture(nil, 'OVERLAY')
  thumb:SetTexture('Interface\\Buttons\\UI-SliderBar-Button-Horizontal'); thumb:SetSize(28, 28)
  slider:SetThumbTexture(thumb)
  slider:SetScript('OnValueChanged', function(_, v)
    if type(v) ~= 'number' then return end
    v = math.floor(v / step + 0.5) * step
    label:SetText(text(v))
    set(v)
  end)
  return slider, label
end

local function countText(n) return n == nil and '?' or tostring(n) end
local function countColor(text, n) if n == 0 then text:SetTextColor(1, 0.3, 0.3) else text:SetTextColor(1, 1, 1) end end

-- the numbers in the list of consumables: allowed in combat, and redone whenever the bar's own numbers are
local function syncCounts()
  for i = 1, #RC.ITEMS do
    local item, total = RC.ITEMS[i], 0
    for j = 1, #item.ids do
      local n = RC.itemCount(item.ids[j])
      local line = RC.ui.items[item.ids[j]]
      if line then line.count:SetText(countText(n)); countColor(line.count, n) end
      total = n and total and total + n or nil
    end
    local row = RC.ui.kinds[item.key]
    row.count:SetText(countText(total)); countColor(row.count, total)
  end
end

local function sync()
  local scale, perRow = tonumber(RC.db.scale) or 1, tonumber(RC.db.perRow) or 12
  RC.ui.slider:SetValue(scale)
  RC.ui.sliderLabel:SetText('Bar size: ' .. percent(scale) .. '%')
  RC.ui.rowSlider:SetValue(perRow)
  RC.ui.rowLabel:SetText('Icons per row: ' .. perRow)
  RC.ui.timerWarn:SetText(tostring(RC.db.timerWarn))
  RC.ui.hideBuffed:SetChecked(RC.db.hideBuffed == true)
  RC.ui.showAt:SetText(tostring(RC.db.showAt))
  RC.ui.hideCombat:SetChecked(RC.db.hideInCombat == true)
  RC.ui.lock:SetChecked(RC.db.locked ~= false)
  RC.ui.weaponAlways:SetChecked(RC.db.weaponAlways ~= false)
  local remind = RC.db.remind ~= false
  RC.ui.remind:SetChecked(remind)
  for i = 1, #RC.CATS do
    local cat, row = RC.CATS[i], RC.ui.rows[RC.CATS[i].key]
    row.check:SetChecked(RC.db.low[cat.key].on)
    row.edit:SetText(tostring(RC.db.low[cat.key].at))
    -- with the tick box for all reminders off, the groups keep their own settings but are greyed out
    row.check:SetEnabled(remind)
    row.edit:SetEnabled(remind)
    row.name:SetTextColor(remind and 1 or 0.5, remind and 1 or 0.5, remind and 1 or 0.5)
    row.tail:SetTextColor(remind and 1 or 0.5, remind and 1 or 0.5, remind and 1 or 0.5)
  end
  for i = 1, #RC.ITEMS do
    local item, row = RC.ITEMS[i], RC.ui.kinds[RC.ITEMS[i].key]
    -- a kind your professions do not allow: unticked and greyed out
    -- and a poison that the rogue's poison buttons show: the same
    local allowed = RC.allowed(item) and not RC.onPoisonButtons(item)
    row.check:SetChecked(allowed and RC.kindOn(item.key))
    row.check:SetEnabled(allowed)
    row.name:SetTextColor(allowed and 1 or 0.5, allowed and 1 or 0.5, allowed and 1 or 0.5)
    local pref = RC.preferred(item)
    row.icon:SetTexture(RC.itemIcon(pref or item.ids[1]))
    for j = 1, #item.ids do
      local line = RC.ui.items[item.ids[j]]
      if line then
        line.icon:SetTexture(RC.itemIcon(item.ids[j]))
        -- the one picked to come first: in gold, with a mark
        local picked = pref == item.ids[j]
        line.name:SetText(item.names[j] .. (picked and '  (first)' or ''))
        if picked then line.name:SetTextColor(1, 0.82, 0) else line.name:SetTextColor(0.5, 0.5, 0.5) end
      end
    end
  end
  RC.ui.spec:SetText(RC.specLabel())
  -- the Poisons tab
  local p, ps = RC.ui.poison, RC.poisonSettings()
  p.on:SetChecked(ps.on)
  p.warn:SetText(tostring(ps.warn))
  for h = 1, #RC.POISON_HANDS do
    local hand = RC.POISON_HANDS[h]
    for k = 1, #RC.poisonKinds do
      local kind, pick = RC.poisonKinds[k], p.picks[hand.key][k]
      local picked = ps[hand.key] == kind.key
      pick.icon:SetTexture(RC.itemIcon(kind.ids[1]))
      pick.icon:SetAlpha(picked and 1 or 0.35)
      pick.ring:SetShown(picked)
      if picked then p.heads[hand.key]:SetText(hand.name .. ': ' .. kind.label) end
    end
  end
  p.note:SetText(RC.class == 'ROGUE' and 'On the bar: hold the mouse over the button for the list.' or 'The poison button is for rogues. This character does not get it.')
  -- the Imbue tab
  local m, ms = RC.ui.imbue, RC.imbueSettings()
  m.on:SetChecked(ms.on)
  m.warn:SetText(tostring(ms.warn))
  m.shield:SetChecked(RC.shieldSettings().on)
  m.shield:SetShown(RC.class == 'SHAMAN'); m.shield.label:SetShown(RC.class == 'SHAMAN')   -- an option for shamans only
  for k = 1, #RC.IMBUES do
    local picked = ms.spell == RC.IMBUES[k].key
    m.picks[k].icon:SetAlpha(picked and 1 or 0.35)
    m.picks[k].ring:SetShown(picked)
    if picked then m.head:SetText('Main hand: ' .. RC.IMBUES[k].label) end
  end
  m.note:SetText(RC.class == 'SHAMAN' and 'On the bar: a click casts the imbue on your main hand.' or 'The imbue button is for shamans. This character does not get it.')
  syncCounts()
end
RC.syncSettings = function() if win and win:IsShown() then sync() end end

local function showTab(key)
  RC.ui.tab = key
  for name, page in pairs(RC.ui.pages) do
    page:SetShown(name == key)
    RC.ui.tabs[name]:SetEnabled(name ~= key)                         -- the tab you are on is the pressed-in one
  end
end

-- the Settings tab
local function buildSettings(page)
  RC.ui.slider, RC.ui.sliderLabel = makeSlider(page, 'RaidConsumesScaleSlider', -78, 0.5, 2, 0.05,
    function(v) return 'Bar size: ' .. percent(v) .. '%' end,
    function(v) if v ~= RC.db.scale then RC.db.scale = v; RC.layout() end end)
  RC.ui.rowSlider, RC.ui.rowLabel = makeSlider(page, 'RaidConsumesRowSlider', -106, 1, 30, 1,
    function(v) return 'Icons per row: ' .. math.floor(v + 0.5) end,
    function(v) v = math.floor(v + 0.5); if v ~= RC.db.perRow then RC.db.perRow = v; RC.layout() end end)

  -- one tick box over the reminders of all groups: off, nothing reminds, and the bar is seen in raids only
  local all = CreateFrame('CheckButton', nil, page, 'UICheckButtonTemplate')
  all:SetSize(24, 24)
  all:SetPoint('TOPLEFT', page, 'TOPLEFT', 16, -140)
  all:SetScript('OnClick', function(self)
    RC.db.remind = self:GetChecked() and true or false
    sync()
    RC.layout()
  end)
  RC.ui.remind = all
  local head = page:CreateFontString(nil, 'OVERLAY', 'GameFontNormal')
  head:SetPoint('LEFT', all, 'RIGHT', 4, 0)
  head:SetText('Remind me outside raids when I am running low')
  for i = 1, #RC.CATS do
    local cat, y = RC.CATS[i], -140 - i * 26
    local check = CreateFrame('CheckButton', nil, page, 'UICheckButtonTemplate')
    check:SetSize(24, 24)
    check:SetPoint('TOPLEFT', page, 'TOPLEFT', 32, y)
    check:SetScript('OnClick', function(self)
      RC.db.low[cat.key].on = self:GetChecked() and true or false
      RC.layout()
    end)
    local name = page:CreateFontString(nil, 'OVERLAY', 'GameFontHighlight')
    name:SetPoint('LEFT', check, 'RIGHT', 4, 0)
    name:SetText(cat.label .. ': when I have')
    local edit = CreateFrame('EditBox', nil, page, 'InputBoxTemplate')
    edit:SetSize(36, 20)
    edit:SetPoint('TOPLEFT', page, 'TOPLEFT', 212, y - 2)
    edit:SetAutoFocus(false)
    edit:SetNumeric(true)
    edit:SetMaxLetters(3)
    edit:SetScript('OnTextChanged', function(self, byUser)
      local n = tonumber(self:GetText())
      if not byUser or not n or n == RC.db.low[cat.key].at then return end
      RC.db.low[cat.key].at = n
      RC.layout()
    end)
    edit:SetScript('OnEnterPressed', function(self) self:ClearFocus() end)
    edit:SetScript('OnEscapePressed', function(self) self:SetText(tostring(RC.db.low[cat.key].at)); self:ClearFocus() end)
    local tail = page:CreateFontString(nil, 'OVERLAY', 'GameFontHighlight')
    tail:SetPoint('LEFT', edit, 'RIGHT', 8, 0)
    tail:SetText('or fewer left')
    RC.ui.rows[cat.key] = { check = check, edit = edit, name = name, tail = tail }
  end
  -- when the timers on the icons change colour
  local lead = page:CreateFontString(nil, 'OVERLAY', 'GameFontHighlight')
  lead:SetPoint('TOPLEFT', page, 'TOPLEFT', 18, -306)
  lead:SetText('Buff timers turn orange under')
  local warn = CreateFrame('EditBox', nil, page, 'InputBoxTemplate')
  warn:SetSize(36, 20)
  warn:SetPoint('LEFT', lead, 'RIGHT', 10, 0)
  warn:SetAutoFocus(false)
  warn:SetNumeric(true)
  warn:SetMaxLetters(3)
  warn:SetScript('OnTextChanged', function(self, byUser)
    local n = tonumber(self:GetText())
    if not byUser or not n or n == RC.db.timerWarn then return end
    RC.db.timerWarn = n
    RC.layout()
  end)
  warn:SetScript('OnEnterPressed', function(self) self:ClearFocus() end)
  warn:SetScript('OnEscapePressed', function(self) self:SetText(tostring(RC.db.timerWarn)); self:ClearFocus() end)
  local after = page:CreateFontString(nil, 'OVERLAY', 'GameFontHighlight')
  after:SetPoint('LEFT', warn, 'RIGHT', 8, 0)
  after:SetText('minutes, red in the last one')
  RC.ui.timerWarn = warn

  -- an icon whose buff is on you is off the bar, and back when the buff has this many minutes left
  local buffed = CreateFrame('CheckButton', nil, page, 'UICheckButtonTemplate')
  buffed:SetSize(24, 24)
  buffed:SetPoint('TOPLEFT', page, 'TOPLEFT', 16, -332)
  buffed:SetScript('OnClick', function(self)
    RC.db.hideBuffed = self:GetChecked() and true or false
    RC.layout()
  end)
  local buffedText = page:CreateFontString(nil, 'OVERLAY', 'GameFontHighlight')
  buffedText:SetPoint('LEFT', buffed, 'RIGHT', 4, 0)
  buffedText:SetText('Hide a buffed icon until')
  local showAt = CreateFrame('EditBox', nil, page, 'InputBoxTemplate')
  showAt:SetSize(36, 20)
  showAt:SetPoint('LEFT', buffedText, 'RIGHT', 10, 0)
  showAt:SetAutoFocus(false)
  showAt:SetNumeric(true)
  showAt:SetMaxLetters(3)
  showAt:SetScript('OnTextChanged', function(self, byUser)
    local n = tonumber(self:GetText())
    if not byUser or not n or n == RC.db.showAt then return end
    RC.db.showAt = n
    RC.layout()
  end)
  showAt:SetScript('OnEnterPressed', function(self) self:ClearFocus() end)
  showAt:SetScript('OnEscapePressed', function(self) self:SetText(tostring(RC.db.showAt)); self:ClearFocus() end)
  local showAtTail = page:CreateFontString(nil, 'OVERLAY', 'GameFontHighlight')
  showAtTail:SetPoint('LEFT', showAt, 'RIGHT', 8, 0)
  showAtTail:SetText('minutes are left')
  RC.ui.hideBuffed, RC.ui.showAt = buffed, showAt

  -- out of the way in a fight, for those who do not click consumables then
  local hide = CreateFrame('CheckButton', nil, page, 'UICheckButtonTemplate')
  hide:SetSize(24, 24)
  hide:SetPoint('TOPLEFT', page, 'TOPLEFT', 16, -358)
  hide:SetScript('OnClick', function(self)
    RC.db.hideInCombat = self:GetChecked() and true or false
    RC.layout()
  end)
  local hideText = page:CreateFontString(nil, 'OVERLAY', 'GameFontHighlight')
  hideText:SetPoint('LEFT', hide, 'RIGHT', 4, 0)
  hideText:SetText('Hide the bar in combat')
  RC.ui.hideCombat = hide

  -- locked: the bar stays put. Unticked: a green cover lies over the bar, to drag it by
  local lock = CreateFrame('CheckButton', nil, page, 'UICheckButtonTemplate')
  lock:SetSize(24, 24)
  lock:SetPoint('TOPLEFT', page, 'TOPLEFT', 16, -384)
  lock:SetScript('OnClick', function(self) RC.setLocked(self:GetChecked() and true or false) end)
  local lockText = page:CreateFontString(nil, 'OVERLAY', 'GameFontHighlight')
  lockText:SetPoint('LEFT', lock, 'RIGHT', 4, 0)
  lockText:SetText('Lock the bar (untick to drag it)')
  RC.ui.lock = lock

  -- a rogue's poison button and a shaman's imbue button: there all the time, or with the rest of the bar in raids
  local weapon = CreateFrame('CheckButton', nil, page, 'UICheckButtonTemplate')
  weapon:SetSize(24, 24)
  weapon:SetPoint('TOPLEFT', page, 'TOPLEFT', 16, -410)
  weapon:SetScript('OnClick', function(self)
    RC.db.weaponAlways = self:GetChecked() and true or false
    RC.layout()
  end)
  local weaponText = page:CreateFontString(nil, 'OVERLAY', 'GameFontHighlight')
  weaponText:SetPoint('LEFT', weapon, 'RIGHT', 4, 0)
  weaponText:SetText('Always show the poison or imbue button')
  RC.ui.weaponAlways = weapon

  local note = page:CreateFontString(nil, 'OVERLAY', 'GameFontDisableSmall')
  note:SetPoint('BOTTOMLEFT', page, 'BOTTOMLEFT', 18, 18)
end

-- the Consumables tab: every kind by group, each with a tick box and its number, and under it the items of that kind
local function buildConsumables(page)
  local head = page:CreateFontString(nil, 'OVERLAY', 'GameFontNormal')
  head:SetPoint('TOPLEFT', page, 'TOPLEFT', 18, -76)
  head:SetText('Tick what goes on the bar. Click an item to put it first.')
  local inBags = page:CreateFontString(nil, 'OVERLAY', 'GameFontNormalSmall')
  inBags:SetPoint('TOPRIGHT', page, 'TOPRIGHT', -44, -78)
  inBags:SetText('In bags')
  local scroll = CreateFrame('ScrollFrame', 'RaidConsumesKindScroll', page, 'UIPanelScrollFrameTemplate')
  scroll:SetPoint('TOPLEFT', page, 'TOPLEFT', 16, -96)
  scroll:SetSize(WIDTH - 58, HEIGHT - 96 - 48)
  local list = CreateFrame('Frame', nil, scroll)
  local width, at = WIDTH - 70, 0
  for c = 1, #RC.CATS do
    local cat = RC.CATS[c]
    local title = list:CreateFontString(nil, 'OVERLAY', 'GameFontNormal')
    title:SetPoint('TOPLEFT', list, 'TOPLEFT', 2, -at - 6)
    title:SetText(cat.label)
    at = at + 24
    for i = 1, #RC.ITEMS do
      local item = RC.ITEMS[i]
      if item.cat == cat.key then
        local check = CreateFrame('CheckButton', nil, list, 'UICheckButtonTemplate')
        check:SetSize(ROW, ROW)
        check:SetPoint('TOPLEFT', list, 'TOPLEFT', 0, -at)
        check:SetScript('OnClick', function(self) RC.setKind(item.key, self:GetChecked()) end)
        check:SetScript('OnEnter', function(self)
          if not GameTooltip then return end
          GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
          GameTooltip:SetText(item.label, 1, 0.82, 0)
          GameTooltip:AddLine(#item.ids > 1 and 'One icon on the bar. A right-click uses the first of these that you carry.' or 'One icon on the bar.', 1, 1, 1, true)
          if RC.onPoisonButtons(item) then GameTooltip:AddLine('On the poison button of the bar, not an icon of its own. See the Poisons tab.', 1, 0.6, 0.1, true)
          elseif item.hand then GameTooltip:AddLine('Left-click: main hand. Right-click: off hand.', 1, 1, 1) end
          if item.prof then
            local ok = RC.allowed(item)
            GameTooltip:AddLine('Requires ' .. item.prof.name .. ' (' .. item.prof.rank .. ')', ok and 0.6 or 1, ok and 0.6 or 0.3, ok and 0.6 or 0.3)
          end
          GameTooltip:Show()
        end)
        check:SetScript('OnLeave', function() if GameTooltip then GameTooltip:Hide() end end)
        local icon = list:CreateTexture(nil, 'ARTWORK')
        icon:SetSize(ROW - 4, ROW - 4); icon:SetPoint('LEFT', check, 'RIGHT', 2, 0); icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        local name = list:CreateFontString(nil, 'OVERLAY', 'GameFontHighlight')
        name:SetPoint('LEFT', icon, 'RIGHT', 6, 0)
        name:SetText(item.label)
        local count = list:CreateFontString(nil, 'OVERLAY', 'GameFontHighlight')
        count:SetPoint('TOPRIGHT', list, 'TOPLEFT', width, -at - 4)
        RC.ui.kinds[item.key] = { check = check, icon = icon, name = name, count = count }
        at = at + ROW
        -- the items of the kind, when there is more than one or its name says more than the kind's
        if #item.ids > 1 or item.names[1] ~= item.label then
          for j = 1, #item.ids do
            local small = list:CreateTexture(nil, 'ARTWORK')
            small:SetSize(SUB - 2, SUB - 2); small:SetPoint('TOPLEFT', list, 'TOPLEFT', ROW + 22, -at - 1); small:SetTexCoord(0.07, 0.93, 0.07, 0.93)
            local text = list:CreateFontString(nil, 'OVERLAY', 'GameFontDisableSmall')
            text:SetPoint('LEFT', small, 'RIGHT', 5, 0)
            text:SetText(item.names[j])
            local number = list:CreateFontString(nil, 'OVERLAY', 'GameFontHighlightSmall')
            number:SetPoint('TOPRIGHT', list, 'TOPLEFT', width, -at - 2)
            RC.ui.items[item.ids[j]] = { icon = small, name = text, count = number }
            -- with more than one item: a click on a line picks the one the icon shows and uses first
            if #item.ids > 1 then
              local id = item.ids[j]
              local pick = CreateFrame('Button', nil, list)
              pick:SetPoint('TOPLEFT', list, 'TOPLEFT', ROW + 20, -at)
              pick:SetSize(width - ROW - 60, SUB)
              pick:SetScript('OnClick', function() RC.setPreferred(item.key, id); sync() end)
              pick:SetScript('OnEnter', function(self)
                if not GameTooltip then return end
                GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
                GameTooltip:SetText(item.names[j], 1, 0.82, 0)
                GameTooltip:AddLine('Click: the icon shows this one when you carry none, and uses it first when you carry it. Click again to undo.', 1, 1, 1, true)
                GameTooltip:Show()
              end)
              pick:SetScript('OnLeave', function() if GameTooltip then GameTooltip:Hide() end end)
              RC.ui.items[id].pick = pick
            end
            at = at + SUB
          end
          at = at + 4
        end
      end
    end
  end
  list:SetSize(width, at + 6)
  scroll:SetScrollChild(list)

  local reset = CreateFrame('Button', nil, page, 'UIPanelButtonTemplate')
  reset:SetSize(120, 22)
  reset:SetPoint('BOTTOMLEFT', page, 'BOTTOMLEFT', 16, 14)
  reset:SetText('Class defaults')
  reset:SetScript('OnClick', function() RC.resetKinds(); sync() end)

  -- which talent tree the starting list is taken from: found by the addon, or picked by hand
  local spec = CreateFrame('Button', nil, page, 'UIPanelButtonTemplate')
  spec:SetSize(230, 22)
  spec:SetPoint('BOTTOMLEFT', page, 'BOTTOMLEFT', 142, 14)
  spec:SetScript('OnClick', function()
    local menu = RC.ui.specMenu
    if menu:IsShown() then return menu:Hide() end
    -- the choices as they are now: the automatic one names the tree the addon found
    local choices = RC.specChoices()
    for i = 1, #menu.rows do
      local row, choice = menu.rows[i], choices[i]
      row:SetShown(choice ~= nil)
      if choice then
        row.value = choice.value
        row.text:SetText(choice.text)
        if choice.picked then row.text:SetTextColor(1, 0.82, 0) else row.text:SetTextColor(1, 1, 1) end
      end
    end
    if #choices == 0 then return end
    menu:SetSize(230, #choices * 20 + 8)
    if GameTooltip then GameTooltip:Hide() end                       -- the tooltip would lie over the list
    menu:Show()
  end)
  spec:SetScript('OnEnter', function(self)
    -- not while the list is open, and to the side of the button: the list opens above it
    if not GameTooltip or RC.ui.specMenu:IsShown() then return end
    GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
    GameTooltip:SetText('Talent tree', 1, 0.82, 0)
    GameTooltip:AddLine('The kinds that are ticked to begin with follow your talent tree. Click for the list: automatic, one of the trees, or the whole class.', 1, 1, 1, true)
    GameTooltip:AddLine('What you tick or untick yourself always stays.', 0.6, 0.6, 0.6, true)
    GameTooltip:Show()
  end)
  spec:SetScript('OnLeave', function() if GameTooltip then GameTooltip:Hide() end end)
  RC.ui.spec = spec

  -- the drop-down: opens above the button, one line per choice
  local menu = CreateFrame('Frame', 'RaidConsumesSpecMenu', page, BackdropTemplateMixin and 'BackdropTemplate' or nil)
  menu:SetFrameStrata('FULLSCREEN_DIALOG')
  menu:SetPoint('BOTTOMLEFT', spec, 'TOPLEFT', 0, 2)
  if menu.SetBackdrop then
    menu:SetBackdrop({ bgFile = 'Interface\\Tooltips\\UI-Tooltip-Background', edgeFile = 'Interface\\Tooltips\\UI-Tooltip-Border',
      tile = true, tileSize = 16, edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    menu:SetBackdropColor(0, 0, 0, 0.95)
  end
  menu:EnableMouse(true)
  menu:Hide()
  menu.rows = {}
  for i = 1, 5 do
    local row = CreateFrame('Button', nil, menu)
    row:SetSize(222, 20)
    row:SetPoint('TOPLEFT', menu, 'TOPLEFT', 4, -4 - (i - 1) * 20)
    row.text = row:CreateFontString(nil, 'OVERLAY', 'GameFontHighlightSmall')
    row.text:SetPoint('LEFT', row, 'LEFT', 8, 0)
    row:SetHighlightTexture('Interface\\QuestFrame\\UI-QuestTitleHighlight', 'ADD')
    row:SetScript('OnClick', function(self)
      menu:Hide()
      if self.value ~= nil then RC.setSpec(self.value); sync() end
    end)
    menu.rows[i] = row
  end
  RC.ui.specMenu = menu
end

-- the Poisons tab: the rogue's poison button, where it is shown, and the poison of each weapon
local function buildPoisons(page)
  local p = { picks = {}, heads = {} }
  RC.ui.poison = p
  local function tick(y, text, set)
    local check = CreateFrame('CheckButton', nil, page, 'UICheckButtonTemplate')
    check:SetSize(24, 24)
    check:SetPoint('TOPLEFT', page, 'TOPLEFT', 16, y)
    check:SetScript('OnClick', function(self) set(self:GetChecked() and true or false) end)
    local label = page:CreateFontString(nil, 'OVERLAY', 'GameFontHighlight')
    label:SetPoint('LEFT', check, 'RIGHT', 4, 0)
    label:SetText(text)
    return check
  end
  p.on = tick(-74, 'One poison button on the bar, with a list to pick from', function(on) RC.setPoisonOption('on', on) end)
  local how = page:CreateFontString(nil, 'OVERLAY', 'GameFontDisableSmall')
  how:SetPoint('TOPLEFT', page, 'TOPLEFT', 46, -100)
  how:SetWidth(WIDTH - 70); how:SetJustifyH('LEFT')
  how:SetText('Left-click the main hand, right-click the off hand. It sits right after the icon for oils and stones. Unticked: each poison is an icon of its own.')

  local lead = page:CreateFontString(nil, 'OVERLAY', 'GameFontHighlight')
  lead:SetPoint('TOPLEFT', page, 'TOPLEFT', 18, -170)
  lead:SetText('Turn orange when fewer than')
  p.warn = CreateFrame('EditBox', nil, page, 'InputBoxTemplate')
  p.warn:SetSize(36, 20)
  p.warn:SetPoint('LEFT', lead, 'RIGHT', 10, 0)
  p.warn:SetAutoFocus(false)
  p.warn:SetNumeric(true)
  p.warn:SetMaxLetters(2)
  p.warn:SetScript('OnTextChanged', function(self, byUser)
    local n = tonumber(self:GetText())
    if not byUser or not n or n == RC.poisonSettings().warn then return end
    RC.setPoisonOption('warn', n)
  end)
  p.warn:SetScript('OnEnterPressed', function(self) self:ClearFocus() end)
  p.warn:SetScript('OnEscapePressed', function(self) self:SetText(tostring(RC.poisonSettings().warn)); self:ClearFocus() end)
  local tail = page:CreateFontString(nil, 'OVERLAY', 'GameFontHighlight')
  tail:SetPoint('LEFT', p.warn, 'RIGHT', 8, 0)
  tail:SetText('minutes are left')

  -- the poison of each weapon: a row of icons, the picked one lit
  for h = 1, #RC.POISON_HANDS do
    local hand, y = RC.POISON_HANDS[h], -212 - (h - 1) * 72
    local head = page:CreateFontString(nil, 'OVERLAY', 'GameFontNormal')
    head:SetPoint('TOPLEFT', page, 'TOPLEFT', 18, y)
    head:SetText(hand.name)
    p.heads[hand.key], p.picks[hand.key] = head, {}
    for k = 1, #RC.poisonKinds do
      local kind = RC.poisonKinds[k]
      local pick = CreateFrame('Button', nil, page)
      pick:SetSize(32, 32)
      pick:SetPoint('TOPLEFT', page, 'TOPLEFT', 20 + (k - 1) * 40, y - 20)
      pick.ring = pick:CreateTexture(nil, 'BACKGROUND')
      pick.ring:SetColorTexture(1, 0.82, 0, 1); pick.ring:SetPoint('TOPLEFT', pick, 'TOPLEFT', -2, 2); pick.ring:SetPoint('BOTTOMRIGHT', pick, 'BOTTOMRIGHT', 2, -2)
      pick.icon = pick:CreateTexture(nil, 'ARTWORK')
      pick.icon:SetAllPoints(pick); pick.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
      pick:SetHighlightTexture('Interface\\Buttons\\ButtonHilight-Square', 'ADD')
      pick:SetScript('OnClick', function() RC.setPoison(hand.key, kind.key); sync() end)
      pick:SetScript('OnEnter', function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, 'ANCHOR_TOP')
        GameTooltip:SetText(kind.label, 1, 0.82, 0)
        for j = 1, #kind.ids do GameTooltip:AddLine(countText(RC.itemCount(kind.ids[j])) .. ' x ' .. kind.names[j], 1, 1, 1) end
        GameTooltip:Show()
      end)
      pick:SetScript('OnLeave', function() if GameTooltip then GameTooltip:Hide() end end)
      p.picks[hand.key][k] = pick
    end
  end

  p.note = page:CreateFontString(nil, 'OVERLAY', 'GameFontDisableSmall')
  p.note:SetPoint('BOTTOMLEFT', page, 'BOTTOMLEFT', 18, 18)
  p.note:SetText('')
end

-- the Imbue tab: the shaman's imbue button, where it is shown, and the imbue it casts
local function buildImbue(page)
  local p = { picks = {} }
  RC.ui.imbue = p
  local function tick(y, text, set)
    local check = CreateFrame('CheckButton', nil, page, 'UICheckButtonTemplate')
    check:SetSize(24, 24)
    check:SetPoint('TOPLEFT', page, 'TOPLEFT', 16, y)
    check:SetScript('OnClick', function(self) set(self:GetChecked() and true or false) end)
    local label = page:CreateFontString(nil, 'OVERLAY', 'GameFontHighlight')
    label:SetPoint('LEFT', check, 'RIGHT', 4, 0)
    label:SetText(text)
    check.label = label
    return check
  end
  p.on = tick(-74, 'An imbue button on the bar, for my main hand', function(on) RC.setImbueOption('on', on) end)
  local how = page:CreateFontString(nil, 'OVERLAY', 'GameFontDisableSmall')
  how:SetPoint('TOPLEFT', page, 'TOPLEFT', 46, -100)
  how:SetWidth(WIDTH - 70); how:SetJustifyH('LEFT')
  how:SetText('It sits right after the icon for oils and stones, which can be on the weapon at the same time.')
  p.shield = tick(-128, 'A Water Shield button on the bar', function(on) RC.setShieldOption('on', on) end)

  local lead = page:CreateFontString(nil, 'OVERLAY', 'GameFontHighlight')
  lead:SetPoint('TOPLEFT', page, 'TOPLEFT', 18, -170)
  lead:SetText('Turn orange when fewer than')
  p.warn = CreateFrame('EditBox', nil, page, 'InputBoxTemplate')
  p.warn:SetSize(36, 20)
  p.warn:SetPoint('LEFT', lead, 'RIGHT', 10, 0)
  p.warn:SetAutoFocus(false)
  p.warn:SetNumeric(true)
  p.warn:SetMaxLetters(2)
  p.warn:SetScript('OnTextChanged', function(self, byUser)
    local n = tonumber(self:GetText())
    if not byUser or not n or n == RC.imbueSettings().warn then return end
    RC.setImbueOption('warn', n)
  end)
  p.warn:SetScript('OnEnterPressed', function(self) self:ClearFocus() end)
  p.warn:SetScript('OnEscapePressed', function(self) self:SetText(tostring(RC.imbueSettings().warn)); self:ClearFocus() end)
  local tail = page:CreateFontString(nil, 'OVERLAY', 'GameFontHighlight')
  tail:SetPoint('LEFT', p.warn, 'RIGHT', 8, 0)
  tail:SetText('minutes are left')

  -- the imbue: a row of icons, the picked one lit
  p.head = page:CreateFontString(nil, 'OVERLAY', 'GameFontNormal')
  p.head:SetPoint('TOPLEFT', page, 'TOPLEFT', 18, -212)
  for k = 1, #RC.IMBUES do
    local imbue = RC.IMBUES[k]
    local pick = CreateFrame('Button', nil, page)
    pick:SetSize(32, 32)
    pick:SetPoint('TOPLEFT', page, 'TOPLEFT', 20 + (k - 1) * 40, -232)
    pick.ring = pick:CreateTexture(nil, 'BACKGROUND')
    pick.ring:SetColorTexture(1, 0.82, 0, 1); pick.ring:SetPoint('TOPLEFT', pick, 'TOPLEFT', -2, 2); pick.ring:SetPoint('BOTTOMRIGHT', pick, 'BOTTOMRIGHT', 2, -2)
    pick.icon = pick:CreateTexture(nil, 'ARTWORK')
    pick.icon:SetAllPoints(pick); pick.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    pick.icon:SetTexture(imbue.icon)
    pick:SetHighlightTexture('Interface\\Buttons\\ButtonHilight-Square', 'ADD')
    pick:SetScript('OnClick', function() RC.setImbue(imbue.key); sync() end)
    pick:SetScript('OnEnter', function(self)
      if not GameTooltip then return end
      GameTooltip:SetOwner(self, 'ANCHOR_TOP')
      GameTooltip:SetText(imbue.label, 1, 0.82, 0)
      GameTooltip:Show()
    end)
    pick:SetScript('OnLeave', function() if GameTooltip then GameTooltip:Hide() end end)
    p.picks[k] = pick
  end

  p.note = page:CreateFontString(nil, 'OVERLAY', 'GameFontDisableSmall')
  p.note:SetPoint('BOTTOMLEFT', page, 'BOTTOMLEFT', 18, 18)
  p.note:SetText('')
end

local function build()  win = CreateFrame('Frame', 'RaidConsumesSettings', UIParent, BackdropTemplateMixin and 'BackdropTemplate' or nil)
  win:SetSize(WIDTH, HEIGHT)
  win:SetPoint('CENTER', UIParent, 'CENTER', 0, 40)
  win:SetFrameStrata('DIALOG')
  if win.SetBackdrop then
    win:SetBackdrop({ bgFile = 'Interface\\DialogFrame\\UI-DialogBox-Background', edgeFile = 'Interface\\DialogFrame\\UI-DialogBox-Border',
      tile = true, tileSize = 32, edgeSize = 24, insets = { left = 6, right = 6, top = 6, bottom = 6 } })
  end
  -- the game's dialog background lets the world shine through; a nearly solid plate under it keeps the text readable
  win.plate = win:CreateTexture(nil, 'BACKGROUND', nil, -8)
  win.plate:SetColorTexture(0.04, 0.04, 0.05, 0.94)
  win.plate:SetPoint('TOPLEFT', win, 'TOPLEFT', 8, -8)
  win.plate:SetPoint('BOTTOMRIGHT', win, 'BOTTOMRIGHT', -8, 8)
  win:EnableMouse(true)
  win:SetMovable(true)
  win:SetClampedToScreen(true)
  win:RegisterForDrag('LeftButton')
  win:SetScript('OnDragStart', function(self) self:StartMoving() end)
  win:SetScript('OnDragStop', function(self) self:StopMovingOrSizing() end)
  win:Hide()

  local title = win:CreateFontString(nil, 'OVERLAY', 'GameFontNormalLarge')
  title:SetPoint('TOPLEFT', win, 'TOPLEFT', 18, -16)
  title:SetText('Raid Consumes')
  local close = CreateFrame('Button', nil, win, 'UIPanelCloseButton')
  close:SetPoint('TOPRIGHT', win, 'TOPRIGHT', -4, -4)
  close:SetScript('OnClick', function() win:Hide() end)

  local TABS = { { 'settings', 'Settings', buildSettings }, { 'consumables', 'Consumables', buildConsumables }, { 'poisons', 'Poisons', buildPoisons }, { 'imbue', 'Imbue', buildImbue } }
  for i = 1, #TABS do
    local key, text, fill = TABS[i][1], TABS[i][2], TABS[i][3]
    local tab = CreateFrame('Button', nil, win, 'UIPanelButtonTemplate')
    tab:SetSize(90, 22)
    tab:SetPoint('TOPLEFT', win, 'TOPLEFT', 14 + (i - 1) * 93, -42)
    tab:SetText(text)
    tab:SetScript('OnClick', function() showTab(key) end)
    local page = CreateFrame('Frame', nil, win)
    page:SetAllPoints(win)
    RC.ui.tabs[key], RC.ui.pages[key] = tab, page
    fill(page)
  end
  showTab(RC.ui.tab)

  win:SetScript('OnShow', function() sync(); RC.preview = true; RC.layout() end)
  win:SetScript('OnHide', function() RC.preview = false; RC.layout() end)
  if UISpecialFrames then table.insert(UISpecialFrames, 'RaidConsumesSettings') end   -- Escape closes it
end

-- called by the bar whenever it has read the bags again
function RC.afterRefresh()
  if win and win:IsShown() then syncCounts() end
end

function RC.toggleSettings()
  if not RC.db then return end
  if not win then build() end
  if win:IsShown() then win:Hide() else win:Show() end
end
