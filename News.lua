-- What is new: a small window, shown after the addon was updated to a version with something to tell, at every login
-- until you press OK. Someone who installs the addon for the first time does not get it. /rcons news shows it again.
-- It comes a few seconds after login, when the loading screen is gone, and nothing but its OK button closes it.
local ADDON, RC = ...

RC.NEWS = {
  version = '0.26.0',
  lines = {
    'The food icon follows Well Fed, whatever food gave it, and is off the bar while you are Well Fed.',
    'Right-click an icon to use it. A left-click no longer does. Weapon oils, poisons and imbues work as before.',
    'Shift-left-click an icon while the auction house is open to search for that item.',
    'Hold Shift and drag an icon with the left button to move the bar.',
    'Pick the item an icon shows and uses first: click it in the list on the Consumables tab.',
    'New on the Consumables tab: the slaying potions, Oil of Immolation, Elixir of Minor Force, Bogling Root and Major Discolored Healing Potion.',
  },
}

local WIDTH = 380
local win

local function build()
  win = CreateFrame('Frame', 'RaidConsumesNews', UIParent, BackdropTemplateMixin and 'BackdropTemplate' or nil)
  win:SetPoint('CENTER', UIParent, 'CENTER', 0, 120)
  win:SetFrameStrata('DIALOG')
  if win.SetBackdrop then
    win:SetBackdrop({ bgFile = 'Interface\\DialogFrame\\UI-DialogBox-Background', edgeFile = 'Interface\\DialogFrame\\UI-DialogBox-Border',
      tile = true, tileSize = 32, edgeSize = 24, insets = { left = 6, right = 6, top = 6, bottom = 6 } })
  end
  win.plate = win:CreateTexture(nil, 'BACKGROUND', nil, -8)
  win.plate:SetColorTexture(0.04, 0.04, 0.05, 0.94)
  win.plate:SetPoint('TOPLEFT', win, 'TOPLEFT', 8, -8)
  win.plate:SetPoint('BOTTOMRIGHT', win, 'BOTTOMRIGHT', -8, 8)
  win:EnableMouse(true)
  win.title = win:CreateFontString(nil, 'OVERLAY', 'GameFontNormalLarge')
  win.title:SetPoint('TOPLEFT', win, 'TOPLEFT', 18, -16)
  win.title:SetText('Raid Consumes ' .. RC.NEWS.version .. ': what is new')
  win.lines = {}
  local at = 46
  for i = 1, #RC.NEWS.lines do
    local dot = win:CreateFontString(nil, 'OVERLAY', 'GameFontHighlight')
    dot:SetPoint('TOPLEFT', win, 'TOPLEFT', 18, -at)
    dot:SetText('-')
    local line = win:CreateFontString(nil, 'OVERLAY', 'GameFontHighlight')
    line:SetPoint('TOPLEFT', win, 'TOPLEFT', 30, -at)
    line:SetWidth(WIDTH - 48)
    line:SetJustifyH('LEFT')
    line:SetText(RC.NEWS.lines[i])
    win.lines[i] = line
    -- the height of the wrapped text, when the game gives it; else a guess from its length
    local h = line.GetStringHeight and line:GetStringHeight()
    if type(h) ~= 'number' or h <= 0 then h = math.ceil(#RC.NEWS.lines[i] / 52) * 14 end
    at = at + h + 8
  end
  local ok = CreateFrame('Button', nil, win, 'UIPanelButtonTemplate')
  ok:SetSize(90, 22)
  ok:SetPoint('BOTTOM', win, 'BOTTOM', 0, 14)
  ok:SetText('OK')
  ok:SetScript('OnClick', function() if RC.db then RC.db.newsSeen = RC.NEWS.version end; win:Hide() end)
  win.ok = ok
  win:SetSize(WIDTH, at + 44)
  win:Hide()
end

function RC.showNews()
  if not win then
    local ok, err = pcall(build)
    if not ok then
      win = nil
      if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage('|cffffd100Raid Consumes|r: the news window could not be made: ' .. tostring(err)) end
      return
    end
  end
  win:Show()
  if win.Raise then win:Raise() end
end

-- at login: shown when the addon was here before and this version's news has not been shown yet
function RC.newsCheck()
  if not RC.db or RC.db.newsSeen == RC.NEWS.version then return end
  RC.db.news = nil                                                   -- the mark of the first build of this window
  if not RC.wasInstalled then RC.db.newsSeen = RC.NEWS.version; return end
  if C_Timer and C_Timer.After then C_Timer.After(4, RC.showNews) else RC.showNews() end
end
