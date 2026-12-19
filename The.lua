local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CoreGui = game:GetService("CoreGui")
local UserInputService = game:GetService("UserInputService")
local VirtualUser = game:GetService("VirtualUser")
local Workspace = game:GetService("Workspace")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
if not player then return end
local playerGui = player:WaitForChild("PlayerGui")

-- [0] 20분 튕김 방지 기본 탑재
pcall(function()
	player.Idled:Connect(function()
		pcall(function()
			VirtualUser:CaptureController()
			VirtualUser:ClickButton2(Vector2.new())
		end)
	end)
end)

for _, name in ipairs({ "ValentineBlackOutTestToggle", "ValentineBlackOutGui", "ValentineIntroGui" }) do
	for _, root in ipairs({ playerGui, CoreGui }) do
		pcall(function()
			local old = root:FindFirstChild(name)
			if old then old:Destroy() end
		end)
	end
end

local C_BLACK = Color3.fromRGB(0, 0, 0)
local C_PANEL = Color3.fromRGB(28, 28, 30)
local C_BORDER = Color3.fromRGB(95, 95, 105)
local C_WHITE = Color3.fromRGB(255, 255, 255)
local C_LIGHT_GRAY = Color3.fromRGB(209, 209, 214)
local C_GRY_KNOB = Color3.fromRGB(105, 105, 107)
local C_GRAY = Color3.fromRGB(142, 142, 148)
local C_DARK_TEXT = Color3.fromRGB(115, 115, 122)
local C_ORANGE = Color3.fromRGB(255, 159, 10)
local C_RED = Color3.fromRGB(255, 69, 58)
local C_SWITCH_OFF = Color3.fromRGB(58, 58, 62)

local CHOSEN_FONT = Enum.Font.GothamBold
local INTRO_FONT = (pcall(function() return Enum.Font.GothamRounded end) and Enum.Font.GothamRounded) or Enum.Font.GothamMedium

local TITLE_SIZE = math.round(22 * 1.3 * 1.15)
local CLOCK_SIZE = math.max(10, math.round(math.round(22 * 1.3 * 0.5) * 1.15))
local CLOCK_BIG_SIZE = math.round(math.round(math.round(22 * 1.3 * 0.5) * 4 * 1.2) * 1.2)
local CLOCK_FIRST_TAB_SIZE = math.round(CLOCK_BIG_SIZE * 1.1)
local CLOCK_SUB_SIZE = math.round(math.max(8, math.round((math.round(22 * 1.3 * 0.5) * 2) * 0.3)) * 2 * 1.1)

local BLACKOUT_FADE_IN_DURATION = 0.50
local BLACKOUT_FADE_OUT_DURATION = 0.50
local FADE_OUT_DURATION = 0.50
local FADE_IN_DURATION = 0.50
local FADE_STYLE = Enum.EasingStyle.Sine

local INTRO_FADE_IN = 0.45
local INTRO_HOLD = 0.90
local INTRO_FADE_OUT = 0.55

local SEC_DROP_IN_TIME = 0.28
local SEC_DROP_OUT_TIME = 0.20
local SEC_DROP_OFFSET = 14
local HM_DROP_IN_TIME = 0.52
local HM_DROP_OUT_TIME = 0.38
local HM_DROP_OFFSET = 12

local SINGLE_DOUBLE_TAP_WINDOW = 0.30
local TWO_FINGER_EXIT_HOLD_DURATION = 4.0
local LONG_PRESS_DURATION = 2.0
local OPEN_INPUT_GUARD = 0.35

local PAGE_SEQUENCE = { "CLOCK", "INFO" }

local COLOR_OPTIONS = {
	{ key = "ORG", color = C_ORANGE },
	{ key = "WHT", color = C_WHITE },
	{ key = "GRY", color = C_GRAY },
}

local ROTATION_OPTIONS = {
	{ key = "LAND", orientation = Enum.ScreenOrientation.LandscapeSensor },
	{ key = "PORT", orientation = Enum.ScreenOrientation.Portrait },
}

local activeTouches = {}
local twoFingerExitToken = 0
local twoFingerExitActive = false
local lastSingleTapAt = 0
local lastToggleAt = 0
local openedAt = 0
local blackoutStartedClock = 0
local blackoutEnteredClockText = "N/A"
local savedOrientation = nil
local lockedOrientation = nil
local isDestroyed = false

local pageActive = false
local pageIndex = 0
local nightModeEnabled = false
local lockModeEnabled = false
local colorIdx = 1
local rotationIdx = 1

local holdActive = false
local holdTriggered = false
local holdToken = 0
local holdStartPos = Vector2.zero
local sceneToken = 0
local standbyAnimToken = 0
local blackoutToken = 0
local isSceneTransitioning = false
local isBlackoutAnimating = false
local activeTweens = {}

local audioMuted = false
local savedSoundVolumes = {}
local audioRoots = { SoundService, Workspace, playerGui }
local audioAddedConns = {}

local function trackTween(tw)
	table.insert(activeTweens, tw)
	tw:Play()
	return tw
end

local function cancelAllTrackedTweens()
	for i = #activeTweens, 1, -1 do
		local tw = activeTweens[i]
		pcall(function() tw:Cancel() end)
		activeTweens[i] = nil
	end
end

local function formatDateTimeNow()
	local ok, dt = pcall(function() return os.date("%Y-%m-%d  %H:%M:%S") end)
	return (ok and dt) or "N/A"
end

local function formatClockOnly()
	local ok, clk = pcall(function() return os.date("%H:%M:%S") end)
	return (ok and clk) or "N/A"
end

local function formatElapsed(sec)
	local s = math.max(0, math.floor(sec or 0))
	return string.format("%02d:%02d:%02d", math.floor(s / 3600), math.floor((s % 3600) / 60), s % 60)
end

local function buildProfileLines()
	local lines = {}
	table.insert(lines, "이름 : " .. tostring(player.DisplayName or player.Name or "N/A"))
	table.insert(lines, "Username : " .. tostring(player.Name or "N/A"))
	table.insert(lines, "UserId : " .. tostring(player.UserId or 0))
	table.insert(lines, "AccountAge : " .. tostring(player.AccountAge or 0) .. "d")
	table.insert(lines, "Locale : " .. tostring(player.LocaleId or "N/A"))
	local membership = "N/A"
	pcall(function() membership = tostring(player.MembershipType.Name) end)
	table.insert(lines, "Membership : " .. membership)
	local teamName = "None"
	pcall(function() if player.Team then teamName = tostring(player.Team.Name) end end)
	table.insert(lines, "Team : " .. teamName)
	local leaderstats = player:FindFirstChild("leaderstats")
	if leaderstats then
		local statsList = {}
		for _, child in ipairs(leaderstats:GetChildren()) do
			if child:IsA("ValueBase") then
				table.insert(statsList, child.Name .. "=" .. tostring(child.Value))
			end
		end
		table.insert(lines, "Leaderboard : " .. (#statsList > 0 and table.concat(statsList, ", ") or "Empty"))
	else
		table.insert(lines, "Leaderboard : N/A")
	end
	return table.concat(lines, "\n")
end

local function muteSoundInstance(snd)
	if not snd or not (snd:IsA("Sound") or snd:IsA("SoundGroup")) then return end
	if savedSoundVolumes[snd] == nil then
		local ok, vol = pcall(function() return snd.Volume end)
		savedSoundVolumes[snd] = ok and vol or 0.5
	end
	pcall(function() snd.Volume = 0 end)
end

local function muteAllAudio()
	if audioMuted then return end
	audioMuted = true
	table.clear(savedSoundVolumes)
	for _, root in ipairs(audioRoots) do
		pcall(function()
			for _, desc in ipairs(root:GetDescendants()) do
				if desc:IsA("Sound") or desc:IsA("SoundGroup") then muteSoundInstance(desc) end
			end
		end)
		pcall(function()
			audioAddedConns[root] = root.DescendantAdded:Connect(function(desc)
				if audioMuted and (desc:IsA("Sound") or desc:IsA("SoundGroup")) then muteSoundInstance(desc) end
			end)
		end)
	end
end

local function restoreAllAudio()
	if not audioMuted then return end
	audioMuted = false
	for root, conn in pairs(audioAddedConns) do
		if conn then pcall(function() conn:Disconnect() end) end
		audioAddedConns[root] = nil
	end
	for inst, prevVol in pairs(savedSoundVolumes) do
		if inst and inst.Parent then
			pcall(function()
				if inst:IsA("Sound") or inst:IsA("SoundGroup") then inst.Volume = prevVol end
			end)
		end
	end
	table.clear(savedSoundVolumes)
end

local function setDeviceOrientation(orientation)
	if not orientation then return end
	pcall(function() playerGui.ScreenOrientation = orientation end)
	pcall(function() UserInputService.ScreenOrientation = orientation end)
end

local function lockOrientationOnEnter()
	savedOrientation = nil
	pcall(function() savedOrientation = playerGui.ScreenOrientation end)
	local opt = ROTATION_OPTIONS[rotationIdx] or ROTATION_OPTIONS[1]
	lockedOrientation = opt.orientation
	setDeviceOrientation(lockedOrientation)
end

local function restoreOrientationOnExit()
	if savedOrientation ~= nil then
		setDeviceOrientation(savedOrientation)
		savedOrientation = nil
	end
	lockedOrientation = nil
end

local function configureGui(gui, displayOrder, zBehavior, useGlobalInsets, preferCoreGui)
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = displayOrder
	gui.ZIndexBehavior = zBehavior
	if useGlobalInsets then pcall(function() gui.ScreenInsets = Enum.ScreenInsets.None end) end
	pcall(function() gui.AutoLocalize = false end)
	if preferCoreGui then
		local ok = pcall(function() gui.Parent = CoreGui end)
		if ok and gui.Parent == CoreGui then return end
	end
	gui.Parent = playerGui
end

local function makeSwitchRow(parent, yOffset, titleText)
	local row = Instance.new("Frame")
	row.AnchorPoint = Vector2.new(0.5, 0)
	row.Position = UDim2.new(0.5, 0, 0, yOffset)
	row.Size = UDim2.fromOffset(230, 36)
	row.BackgroundTransparency = 1
	row.ZIndex = 200
	row.Parent = parent

	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0, 0.5)
	label.Position = UDim2.new(0, 0, 0.5, 0)
	label.Size = UDim2.new(1, -72, 1, 0)
	label.BackgroundTransparency = 1
	label.Text = titleText
	label.TextColor3 = C_WHITE
	label.Font = CHOSEN_FONT
	label.TextSize = 15
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.ZIndex = 201
	label.Parent = row

	local track = Instance.new("TextButton")
	track.AnchorPoint = Vector2.new(1, 0.5)
	track.Position = UDim2.new(1, 0, 0.5, 0)
	track.Size = UDim2.fromOffset(54, 30)
	track.BackgroundColor3 = C_SWITCH_OFF
	track.BorderSizePixel = 0
	track.Text = ""
	track.AutoButtonColor = false
	track.ZIndex = 202
	track.Parent = row
	Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)

	local knob = Instance.new("Frame")
	knob.AnchorPoint = Vector2.new(0, 0.5)
	knob.Position = UDim2.new(0, 3, 0.5, 0)
	knob.Size = UDim2.fromOffset(24, 24)
	knob.BackgroundColor3 = C_WHITE
	knob.BorderSizePixel = 0
	knob.ZIndex = 203
	knob.Parent = track
	Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

	return row, label, track, knob
end

local function makeChipRow(parent, yOffset, prefixText, items, onSelect)
	local row = Instance.new("Frame")
	row.AnchorPoint = Vector2.new(0.5, 0)
	row.Position = UDim2.new(0.5, 0, 0, yOffset)
	row.Size = UDim2.fromOffset(230, 30)
	row.BackgroundTransparency = 1
	row.ZIndex = 200
	row.Parent = parent

	local tag = Instance.new("TextLabel")
	tag.AnchorPoint = Vector2.new(0, 0.5)
	tag.Position = UDim2.new(0, 0, 0.5, 0)
	tag.Size = UDim2.fromOffset(56, 28)
	tag.BackgroundTransparency = 1
	tag.Text = prefixText
	tag.TextColor3 = C_GRAY
	tag.Font = CHOSEN_FONT
	tag.TextSize = 12
	tag.TextXAlignment = Enum.TextXAlignment.Left
	tag.ZIndex = 201
	tag.Parent = row

	local buttons = {}
	local count = #items
	local gap = 6
	local avail = 230 - 62 - gap * (count - 1)
	local btnW = math.floor(avail / count)

	for i, item in ipairs(items) do
		local btn = Instance.new("TextButton")
		btn.AnchorPoint = Vector2.new(0, 0.5)
		btn.Position = UDim2.fromOffset(62 + (i - 1) * (btnW + gap), 15)
		btn.Size = UDim2.fromOffset(btnW, 26)
		btn.BackgroundColor3 = C_SWITCH_OFF
		btn.BorderSizePixel = 0
		btn.Text = item.key
		btn.TextColor3 = C_WHITE
		btn.Font = CHOSEN_FONT
		btn.TextSize = 12
		btn.AutoButtonColor = false
		btn.ZIndex = 202
		btn.Parent = row
		Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 8)
		btn.Activated:Connect(function() onSelect(i) end)
		buttons[i] = btn
	end
	return row, tag, buttons
end

local function setSwitchVisual(track, knob, active, activeColor, knobColor)
	local info = TweenInfo.new(0.25, FADE_STYLE, Enum.EasingDirection.Out)
	trackTween(TweenService:Create(track, info, { BackgroundColor3 = active and activeColor or C_SWITCH_OFF }))
	trackTween(TweenService:Create(knob, info, {
		Position = active and UDim2.new(1, -27, 0.5, 0) or UDim2.new(0, 3, 0.5, 0),
		BackgroundColor3 = knobColor,
	}))
end

local toggleGui = Instance.new("ScreenGui")
toggleGui.Name = "ValentineBlackOutTestToggle"
configureGui(toggleGui, 2147483646, Enum.ZIndexBehavior.Sibling, false, false)

local toggleBtn = Instance.new("TextButton")
toggleBtn.Name = "BlackOutToggle"
toggleBtn.Position = UDim2.fromOffset(16, 72)
toggleBtn.Size = UDim2.fromOffset(68, 34)
toggleBtn.BackgroundColor3 = C_PANEL
toggleBtn.TextColor3 = C_ORANGE
toggleBtn.Text = "ON"
toggleBtn.Font = CHOSEN_FONT
toggleBtn.TextSize = 12
toggleBtn.BorderSizePixel = 0
toggleBtn.Active = true
toggleBtn.ZIndex = 50
toggleBtn.Parent = toggleGui
Instance.new("UICorner", toggleBtn).CornerRadius = UDim.new(0, 10)

local toggleStroke = Instance.new("UIStroke")
toggleStroke.Color = C_BORDER
toggleStroke.Thickness = 1
toggleStroke.Transparency = 0.25
toggleStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
toggleStroke.Parent = toggleBtn

local blackOutGui = Instance.new("ScreenGui")
blackOutGui.Name = "ValentineBlackOutGui"
blackOutGui.Enabled = true
configureGui(blackOutGui, 2147483647, Enum.ZIndexBehavior.Global, true, true)

local blackOutBg = Instance.new("Frame")
blackOutBg.Name = "BlackOutCover"
blackOutBg.AnchorPoint = Vector2.new(0.5, 0.5)
blackOutBg.Position = UDim2.fromScale(0.5, 0.5)
blackOutBg.Size = UDim2.new(1.3, 0, 1.3, 180)
blackOutBg.BackgroundColor3 = C_BLACK
blackOutBg.BackgroundTransparency = 0
blackOutBg.BorderSizePixel = 0
blackOutBg.Active = true
blackOutBg.ZIndex = 100
blackOutBg.Parent = blackOutGui

local centerStack = Instance.new("Frame")
centerStack.Name = "CenterStack"
centerStack.AnchorPoint = Vector2.new(0.5, 0.5)
centerStack.Position = UDim2.fromScale(0.5, 0.5)
centerStack.Size = UDim2.new(0.95, 0, 0, 176)
centerStack.BackgroundTransparency = 1
centerStack.ZIndex = 102
centerStack.Parent = blackOutBg

local wordmarkLbl = Instance.new("TextLabel")
wordmarkLbl.AnchorPoint = Vector2.new(0.5, 0.5)
wordmarkLbl.Position = UDim2.new(0.5, 0, 0.5, -20)
wordmarkLbl.Size = UDim2.new(1, 0, 0, 42)
wordmarkLbl.BackgroundTransparency = 1
wordmarkLbl.Text = "V a l e n t i n e"
wordmarkLbl.TextColor3 = C_DARK_TEXT
wordmarkLbl.Font = CHOSEN_FONT
wordmarkLbl.TextSize = TITLE_SIZE
wordmarkLbl.ZIndex = 103
wordmarkLbl.Parent = centerStack

local statusLbl = Instance.new("TextLabel")
statusLbl.AnchorPoint = Vector2.new(0.5, 0.5)
statusLbl.Position = UDim2.new(0.5, 0, 0.5, 16)
statusLbl.Size = UDim2.new(1, 0, 0, 112)
statusLbl.BackgroundTransparency = 1
statusLbl.Text = formatDateTimeNow()
statusLbl.TextColor3 = C_GRAY
statusLbl.Font = CHOSEN_FONT
statusLbl.TextSize = CLOCK_SIZE
statusLbl.ZIndex = 103
statusLbl.Parent = centerStack

local standbyClockHolder = Instance.new("Frame")
standbyClockHolder.AnchorPoint = Vector2.new(0.5, 0.5)
standbyClockHolder.Position = UDim2.new(0.5, 0, 0.5, -18)
standbyClockHolder.Size = UDim2.fromOffset(420, 120)
standbyClockHolder.BackgroundTransparency = 1
standbyClockHolder.BorderSizePixel = 0
standbyClockHolder.Visible = false
standbyClockHolder.ZIndex = 103
standbyClockHolder.Parent = centerStack

local standbySlots = {}
local lastStandbyText = ""
local slotWidths = { 46, 46, 19, 46, 46, 19, 46, 46 }
local totalSlotWidth = 0
for _, w in ipairs(slotWidths) do totalSlotWidth += w end

do
	local curX = 0
	for i, w in ipairs(slotWidths) do
		local slot = Instance.new("Frame")
		slot.Position = UDim2.fromOffset(curX, 0)
		slot.Size = UDim2.fromOffset(w, 120)
		slot.BackgroundTransparency = 1
		slot.BorderSizePixel = 0
		slot.ClipsDescendants = false
		slot.ZIndex = 104
		slot.Parent = standbyClockHolder

		local lbl = Instance.new("TextLabel")
		lbl.AnchorPoint = Vector2.new(0.5, 0.5)
		lbl.Position = UDim2.fromScale(0.5, 0.5)
		lbl.Size = UDim2.fromOffset(w + 24, 120)
		lbl.BackgroundTransparency = 1
		lbl.Text = ""
		lbl.Font = CHOSEN_FONT
		lbl.TextSize = CLOCK_FIRST_TAB_SIZE
		lbl.ZIndex = 105
		lbl.Parent = slot

		standbySlots[i] = { slot = slot, label = lbl, char = "" }
		curX += w
	end
	standbyClockHolder.Size = UDim2.fromOffset(totalSlotWidth, 120)
end

local subRow = Instance.new("Frame")
subRow.AnchorPoint = Vector2.new(0.5, 0.5)
subRow.Position = UDim2.new(0.5, 0, 0.5, 48)
subRow.Size = UDim2.fromOffset(240, 30)
subRow.BackgroundTransparency = 1
subRow.Visible = false
subRow.ZIndex = 103
subRow.Parent = centerStack

local elapsedSubLbl = Instance.new("TextLabel")
elapsedSubLbl.AnchorPoint = Vector2.new(1, 0.5)
elapsedSubLbl.Position = UDim2.new(0.5, -8, 0.5, 0)
elapsedSubLbl.Size = UDim2.new(0.48, 0, 1, 0)
elapsedSubLbl.BackgroundTransparency = 1
elapsedSubLbl.Text = "00:00:00"
elapsedSubLbl.TextColor3 = C_GRAY
elapsedSubLbl.Font = CHOSEN_FONT
elapsedSubLbl.TextSize = CLOCK_SUB_SIZE
elapsedSubLbl.TextXAlignment = Enum.TextXAlignment.Right
elapsedSubLbl.ZIndex = 104
elapsedSubLbl.Parent = subRow

local inTimeSubLbl = Instance.new("TextLabel")
inTimeSubLbl.AnchorPoint = Vector2.new(0, 0.5)
inTimeSubLbl.Position = UDim2.new(0.5, 8, 0.5, 0)
inTimeSubLbl.Size = UDim2.new(0.48, 0, 1, 0)
inTimeSubLbl.BackgroundTransparency = 1
inTimeSubLbl.Text = "IN N/A"
inTimeSubLbl.TextColor3 = C_GRAY
inTimeSubLbl.Font = CHOSEN_FONT
inTimeSubLbl.TextSize = CLOCK_SUB_SIZE
inTimeSubLbl.TextXAlignment = Enum.TextXAlignment.Left
inTimeSubLbl.ZIndex = 104
inTimeSubLbl.Parent = subRow

local infoLbl = Instance.new("TextLabel")
infoLbl.AnchorPoint = Vector2.new(0.5, 0.5)
infoLbl.Position = UDim2.fromScale(0.5, 0.5)
infoLbl.Size = UDim2.new(0.88, 0, 0.72, 0)
infoLbl.BackgroundTransparency = 1
infoLbl.Text = ""
infoLbl.TextColor3 = C_WHITE
infoLbl.Font = Enum.Font.GothamMedium
infoLbl.TextSize = 18
infoLbl.TextWrapped = true
infoLbl.TextYAlignment = Enum.TextYAlignment.Center
infoLbl.Visible = false
infoLbl.ZIndex = 103
infoLbl.Parent = centerStack

local modeStack = Instance.new("Frame")
modeStack.AnchorPoint = Vector2.new(0.5, 0.5)
modeStack.Position = UDim2.fromScale(0.5, 0.5)
modeStack.Size = UDim2.fromOffset(230, 174)
modeStack.BackgroundTransparency = 1
modeStack.Visible = false
modeStack.ZIndex = 200
modeStack.Parent = blackOutBg

local _, nightLabel, nightTrack, nightKnob = makeSwitchRow(modeStack, 0, "Light Mode")
local _, lockLabel, lockTrack, lockKnob = makeSwitchRow(modeStack, 44, "Lock Mode")

local colorTag, colorButtons
local rotTag, rotButtons

local function getChosenClockColor()
	if nightModeEnabled then return C_RED end
	local opt = COLOR_OPTIONS[colorIdx] or COLOR_OPTIONS[1]
	return opt.color
end

local function getActiveAccentColor()
	if nightModeEnabled then return C_RED end
	local chosen = getChosenClockColor()
	return (chosen == C_GRAY) and C_LIGHT_GRAY or chosen
end

local function getUnifiedKnobColor()
	if nightModeEnabled then return C_WHITE end
	local chosen = getChosenClockColor()
	if chosen == C_WHITE then return C_PANEL end
	if chosen == C_GRAY then return C_GRY_KNOB end
	return C_WHITE
end

local function tweenChipColor(btn, targetBg, targetText)
	local info = TweenInfo.new(0.25, FADE_STYLE, Enum.EasingDirection.Out)
	trackTween(TweenService:Create(btn, info, { BackgroundColor3 = targetBg, TextColor3 = targetText }))
end

local function applyStandbyColor(clockColor)
	for _, s in ipairs(standbySlots) do
		s.slot.BackgroundTransparency = 1
		for _, desc in ipairs(s.slot:GetDescendants()) do
			if desc:IsA("TextLabel") then desc.TextColor3 = clockColor end
		end
	end
end

local function resetStandbySlotsInstant()
	for _, s in ipairs(standbySlots) do
		for _, desc in ipairs(s.slot:GetDescendants()) do
			if desc ~= s.label then desc:Destroy() end
		end
		s.label.Position = UDim2.fromScale(0.5, 0.5)
	end
end

local function updateStandbyClock(clockText, animate)
	local clockColor = getChosenClockColor()
	applyStandbyColor(clockColor)
	if isSceneTransitioning or clockText == lastStandbyText then return end
	lastStandbyText = clockText
	local myAnimToken = standbyAnimToken

	for i = 1, #standbySlots do
		local ch = string.sub(clockText, i, i)
		local slotObj = standbySlots[i]
		if not animate or slotObj.char == "" or slotObj.char == ch then
			slotObj.char = ch
			slotObj.label.Text = ch
			slotObj.label.Position = UDim2.fromScale(0.5, 0.5)
			slotObj.label.TextTransparency = 0
		else
			slotObj.char = ch
			local isSecondSlot = (i == 7 or i == 8)
			local dropOutTime = isSecondSlot and SEC_DROP_OUT_TIME or HM_DROP_OUT_TIME
			local dropInTime = isSecondSlot and SEC_DROP_IN_TIME or HM_DROP_IN_TIME
			local dropOffset = isSecondSlot and SEC_DROP_OFFSET or HM_DROP_OFFSET
			local oldLbl = slotObj.label
			trackTween(TweenService:Create(oldLbl, TweenInfo.new(dropOutTime, Enum.EasingStyle.Sine, Enum.EasingDirection.In), {
				Position = UDim2.new(0.5, 0, 0.5, dropOffset),
				TextTransparency = 1,
			}))
			task.delay(dropOutTime + 0.01, function()
				if standbyAnimToken == myAnimToken and oldLbl and oldLbl.Parent then oldLbl:Destroy() end
			end)
			local newLbl = Instance.new("TextLabel")
			newLbl.AnchorPoint = Vector2.new(0.5, 0.5)
			newLbl.Position = UDim2.new(0.5, 0, 0.5, -dropOffset)
			newLbl.Size = oldLbl.Size
			newLbl.BackgroundTransparency = 1
			newLbl.Text = ch
			newLbl.TextColor3 = clockColor
			newLbl.TextTransparency = 1
			newLbl.Font = CHOSEN_FONT
			newLbl.TextSize = CLOCK_FIRST_TAB_SIZE
			newLbl.ZIndex = 105
			newLbl.Parent = slotObj.slot
			slotObj.label = newLbl
			trackTween(TweenService:Create(newLbl, TweenInfo.new(dropInTime, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
				Position = UDim2.fromScale(0.5, 0.5),
				TextTransparency = 0,
			}))
		end
	end
end

local function syncModeVisuals()
	local activeAccent = getActiveAccentColor()
	local unifiedKnob = getUnifiedKnobColor()
	local clockColor = getChosenClockColor()
	setSwitchVisual(nightTrack, nightKnob, nightModeEnabled, C_RED, unifiedKnob)
	setSwitchVisual(lockTrack, lockKnob, lockModeEnabled, activeAccent, unifiedKnob)
	nightLabel.Text = nightModeEnabled and "Night Mode" or "Light Mode"
	nightLabel.TextColor3 = nightModeEnabled and C_RED or C_WHITE
	lockLabel.TextColor3 = nightModeEnabled and C_RED or (lockModeEnabled and activeAccent or C_WHITE)
	local subColor = nightModeEnabled and C_RED or C_GRAY
	wordmarkLbl.TextColor3 = nightModeEnabled and C_RED or C_DARK_TEXT
	elapsedSubLbl.TextColor3 = subColor
	inTimeSubLbl.TextColor3 = subColor
	infoLbl.TextColor3 = nightModeEnabled and C_RED or clockColor
	applyStandbyColor(clockColor)

	if colorTag then
		colorTag.TextColor3 = nightModeEnabled and C_RED or C_GRAY
		for i, btn in ipairs(colorButtons) do
			local selected = (i == colorIdx)
			local optColor = COLOR_OPTIONS[i] and COLOR_OPTIONS[i].color or activeAccent
			tweenChipColor(btn, selected and activeAccent or C_SWITCH_OFF, selected and (optColor == C_GRAY and C_WHITE or C_BLACK) or C_WHITE)
		end
	end
	if rotTag then
		rotTag.TextColor3 = nightModeEnabled and C_RED or C_GRAY
		for i, btn in ipairs(rotButtons) do
			local selected = (i == rotationIdx)
			tweenChipColor(btn, selected and activeAccent or C_SWITCH_OFF, selected and (activeAccent == C_GRAY and C_WHITE or C_BLACK) or C_WHITE)
		end
	end
	if not pageActive then statusLbl.TextColor3 = nightModeEnabled and C_RED or C_GRAY end
end

_, colorTag, colorButtons = makeChipRow(modeStack, 92, "COLOR", COLOR_OPTIONS, function(idx) colorIdx = idx; syncModeVisuals() end)
_, rotTag, rotButtons = makeChipRow(modeStack, 130, "ROT", ROTATION_OPTIONS, function(idx)
	rotationIdx = idx
	lockedOrientation = (ROTATION_OPTIONS[rotationIdx] or ROTATION_OPTIONS[1]).orientation
	setDeviceOrientation(lockedOrientation)
	syncModeVisuals()
end)

local function getModeFadeTargets()
	local list = { nightLabel, lockLabel, colorTag, rotTag, nightTrack, lockTrack, nightKnob, lockKnob }
	for _, b in ipairs(colorButtons) do table.insert(list, b) end
	for _, b in ipairs(rotButtons) do table.insert(list, b) end
	return list
end

local function forEachStandbyLabel(fn)
	for _, s in ipairs(standbySlots) do
		for _, desc in ipairs(s.slot:GetDescendants()) do
			if desc:IsA("TextLabel") then fn(desc) end
		end
	end
end

local function setCenterTransparency(alpha)
	wordmarkLbl.TextTransparency = alpha
	statusLbl.TextTransparency = alpha
	elapsedSubLbl.TextTransparency = alpha
	inTimeSubLbl.TextTransparency = alpha
	infoLbl.TextTransparency = alpha
	forEachStandbyLabel(function(lbl) lbl.TextTransparency = alpha end)
end

local function setModeTransparency(alpha)
	for _, obj in ipairs(getModeFadeTargets()) do
		if obj:IsA("TextLabel") then obj.TextTransparency = alpha
		elseif obj:IsA("TextButton") then obj.TextTransparency = alpha; obj.BackgroundTransparency = alpha
		elseif obj:IsA("Frame") then obj.BackgroundTransparency = alpha end
	end
end

local function tweenCenterTransparency(targetAlpha, duration, dir)
	local info = TweenInfo.new(duration, FADE_STYLE, dir)
	trackTween(TweenService:Create(wordmarkLbl, info, { TextTransparency = targetAlpha }))
	trackTween(TweenService:Create(statusLbl, info, { TextTransparency = targetAlpha }))
	trackTween(TweenService:Create(elapsedSubLbl, info, { TextTransparency = targetAlpha }))
	trackTween(TweenService:Create(inTimeSubLbl, info, { TextTransparency = targetAlpha }))
	trackTween(TweenService:Create(infoLbl, info, { TextTransparency = targetAlpha }))
	forEachStandbyLabel(function(lbl) trackTween(TweenService:Create(lbl, info, { TextTransparency = targetAlpha })) end)
end

local function tweenModeTransparency(targetAlpha, duration, dir)
	local info = TweenInfo.new(duration, FADE_STYLE, dir)
	for _, obj in ipairs(getModeFadeTargets()) do
		if obj:IsA("TextLabel") then trackTween(TweenService:Create(obj, info, { TextTransparency = targetAlpha }))
		elseif obj:IsA("TextButton") then trackTween(TweenService:Create(obj, info, { TextTransparency = targetAlpha, BackgroundTransparency = targetAlpha }))
		elseif obj:IsA("Frame") then trackTween(TweenService:Create(obj, info, { BackgroundTransparency = targetAlpha })) end
	end
end

local function applyPageContent()
	centerStack.Position = UDim2.fromScale(0.5, 0.5)
	if not pageActive then
		wordmarkLbl.Visible = true; subRow.Visible = false; infoLbl.Visible = false; standbyClockHolder.Visible = false
		statusLbl.Visible = true; statusLbl.AnchorPoint = Vector2.new(0.5, 0.5); statusLbl.Position = UDim2.new(0.5, 0, 0.5, 16)
		statusLbl.TextColor3 = nightModeEnabled and C_RED or C_GRAY; statusLbl.TextSize = CLOCK_SIZE; statusLbl.Text = formatDateTimeNow()
		return
	end
	local key = PAGE_SEQUENCE[pageIndex]
	if key == "CLOCK" then
		wordmarkLbl.Visible = false; infoLbl.Visible = false; statusLbl.Visible = false; standbyClockHolder.Visible = true
		standbyAnimToken += 1; resetStandbySlotsInstant(); lastStandbyText = ""; updateStandbyClock(formatClockOnly(), false)
		subRow.Visible = true
		local subColor = nightModeEnabled and C_RED or C_GRAY
		elapsedSubLbl.TextColor3 = subColor; elapsedSubLbl.Text = formatElapsed(os.clock() - blackoutStartedClock)
		inTimeSubLbl.TextColor3 = subColor; inTimeSubLbl.Text = "IN " .. blackoutEnteredClockText
	elseif key == "INFO" then
		wordmarkLbl.Visible = false; subRow.Visible = false; statusLbl.Visible = false; standbyClockHolder.Visible = false
		infoLbl.Visible = true; infoLbl.TextColor3 = nightModeEnabled and C_RED or getChosenClockColor(); infoLbl.Text = buildProfileLines()
	end
end

local function switchSceneSequential(showMode, updatePageFn)
	sceneToken += 1; standbyAnimToken += 1; isSceneTransitioning = true; cancelAllTrackedTweens()
	local myToken = sceneToken; syncModeVisuals()
	if showMode then
		modeStack.Visible = false; centerStack.Visible = true
		tweenCenterTransparency(1, FADE_OUT_DURATION, Enum.EasingDirection.In)
		task.delay(FADE_OUT_DURATION, function()
			if sceneToken ~= myToken then return end
			centerStack.Visible = false; resetStandbySlotsInstant(); modeStack.Visible = true; setModeTransparency(1)
			tweenModeTransparency(0, FADE_IN_DURATION, Enum.EasingDirection.Out)
			task.delay(FADE_IN_DURATION, function() if sceneToken == myToken then isSceneTransitioning = false end end)
		end)
	elseif updatePageFn then
		modeStack.Visible = false; centerStack.Visible = true
		tweenCenterTransparency(1, FADE_OUT_DURATION, Enum.EasingDirection.In)
		task.delay(FADE_OUT_DURATION, function()
			if sceneToken ~= myToken then return end
			updatePageFn(); applyPageContent(); setCenterTransparency(1)
			tweenCenterTransparency(0, FADE_IN_DURATION, Enum.EasingDirection.Out)
			task.delay(FADE_IN_DURATION, function() if sceneToken == myToken then isSceneTransitioning = false end end)
		end)
	else
		centerStack.Visible = false; modeStack.Visible = true
		tweenModeTransparency(1, FADE_OUT_DURATION, Enum.EasingDirection.In)
		task.delay(FADE_OUT_DURATION, function()
			if sceneToken ~= myToken then return end
			modeStack.Visible = false; applyPageContent(); centerStack.Visible = true; setCenterTransparency(1)
			tweenCenterTransparency(0, FADE_IN_DURATION, Enum.EasingDirection.Out)
			task.delay(FADE_IN_DURATION, function() if sceneToken == myToken then isSceneTransitioning = false end end)
		end)
	end
end

local function cyclePageOnDoubleTap()
	if modeStack.Visible then switchSceneSequential(false, nil); return end
	switchSceneSequential(false, function()
		if not pageActive then pageActive = true; pageIndex = 1
		else pageIndex += 1; if pageIndex > #PAGE_SEQUENCE then pageActive = false; pageIndex = 0 end end
	end)
end

local function cancelHold() holdActive = false; holdToken += 1 end
local function startHold(pos)
	cancelHold(); holdActive = true; holdTriggered = false; holdStartPos = pos; holdToken += 1
	local myToken = holdToken
	task.delay(LONG_PRESS_DURATION, function()
		if holdToken == myToken and holdActive and blackOutGui.Enabled then
			holdTriggered = true; switchSceneSequential(not modeStack.Visible, nil)
		end
	end)
end

local function cancelTwoFingerExitHold() twoFingerExitActive = false; twoFingerExitToken += 1 end
local function startTwoFingerExitHold()
	if twoFingerExitActive or lockModeEnabled then return end
	twoFingerExitActive = true; twoFingerExitToken += 1
	local myToken = twoFingerExitToken
	task.delay(TWO_FINGER_EXIT_HOLD_DURATION, function()
		if twoFingerExitToken == myToken and twoFingerExitActive and blackOutGui.Enabled and not lockModeEnabled then
			twoFingerExitActive = false; closeBlackout(false)
		end
	end)
end

local function openBlackout()
	local now = os.clock()
	if now - lastToggleAt < 0.25 or isBlackoutAnimating then return end
	lastToggleAt = now; openedAt = now; blackoutStartedClock = now; blackoutEnteredClockText = formatClockOnly()
	lastSingleTapAt = 0; cancelTwoFingerExitHold(); table.clear(activeTouches); cancelHold()
	sceneToken += 1; standbyAnimToken += 1; blackoutToken += 1; isSceneTransitioning = false; isBlackoutAnimating = true
	local myToken = blackoutToken
	cancelAllTrackedTweens()
	modeStack.Visible = false; centerStack.Visible = true; setCenterTransparency(1)
	pageActive = false; pageIndex = 0; lockOrientationOnEnter(); muteAllAudio(); applyPageContent(); syncModeVisuals()
	blackOutBg.BackgroundTransparency = 1
	blackOutGui.Enabled = true
	toggleBtn.Text = "ON"; toggleBtn.TextColor3 = C_ORANGE

	local info = TweenInfo.new(BLACKOUT_FADE_IN_DURATION, FADE_STYLE, Enum.EasingDirection.Out)
	trackTween(TweenService:Create(blackOutBg, info, { BackgroundTransparency = 0 }))
	tweenCenterTransparency(0, BLACKOUT_FADE_IN_DURATION, Enum.EasingDirection.Out)
	task.delay(BLACKOUT_FADE_IN_DURATION, function()
		if blackoutToken == myToken then
			isBlackoutAnimating = false
		end
	end)
end

function closeBlackout(force)
	if lockModeEnabled and not force then return end
	if not blackOutGui.Enabled or isBlackoutAnimating then return end
	lastSingleTapAt = 0; cancelTwoFingerExitHold(); table.clear(activeTouches); cancelHold()
	sceneToken += 1; standbyAnimToken += 1; blackoutToken += 1; isSceneTransitioning = false; isBlackoutAnimating = true
	local myToken = blackoutToken
	cancelAllTrackedTweens()

	local info = TweenInfo.new(BLACKOUT_FADE_OUT_DURATION, FADE_STYLE, Enum.EasingDirection.In)
	trackTween(TweenService:Create(blackOutBg, info, { BackgroundTransparency = 1 }))
	if modeStack.Visible then
		tweenModeTransparency(1, BLACKOUT_FADE_OUT_DURATION, Enum.EasingDirection.In)
	else
		tweenCenterTransparency(1, BLACKOUT_FADE_OUT_DURATION, Enum.EasingDirection.In)
	end

	task.delay(BLACKOUT_FADE_OUT_DURATION, function()
		if blackoutToken ~= myToken then return end
		blackOutGui.Enabled = false
		blackOutBg.BackgroundTransparency = 1
		modeStack.Visible = false; centerStack.Visible = true; setCenterTransparency(0)
		pageActive = false; pageIndex = 0; restoreAllAudio(); restoreOrientationOnExit(); applyPageContent(); syncModeVisuals()
		toggleBtn.Text = "BO"; toggleBtn.TextColor3 = C_WHITE
		isBlackoutAnimating = false
	end)
end

local function countActiveTouches() local n = 0; for _ in pairs(activeTouches) do n += 1 end; return n end
local function isInsideModeStack(pos)
	if not modeStack.Visible then return false end
	local p, s = modeStack.AbsolutePosition, modeStack.AbsoluteSize
	return pos.X >= p.X and pos.X <= p.X + s.X and pos.Y >= p.Y and pos.Y <= p.Y + s.Y
end

nightTrack.Activated:Connect(function() nightModeEnabled = not nightModeEnabled; syncModeVisuals() end)
lockTrack.Activated:Connect(function() lockModeEnabled = not lockModeEnabled; if lockModeEnabled then cancelTwoFingerExitHold() end; syncModeVisuals() end)
toggleBtn.Activated:Connect(function()
	if blackOutGui.Enabled then
		closeBlackout(false)
	else
		openBlackout()
	end
end)

UserInputService.InputBegan:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.F8 then if blackOutGui.Enabled then closeBlackout(false) else openBlackout() end; return end
	if not blackOutGui.Enabled or isBlackoutAnimating or (os.clock() - openedAt) < OPEN_INPUT_GUARD then return end
	if input.UserInputType == Enum.UserInputType.Touch then
		activeTouches[input] = true; local n = countActiveTouches()
		if n >= 2 then cancelHold(); startTwoFingerExitHold()
		elseif n == 1 and not isInsideModeStack(input.Position) then startHold(input.Position) end
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 and not isInsideModeStack(input.Position) then
		startHold(input.Position)
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if holdActive and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType.MouseMovement) then
		if (input.Position - holdStartPos).Magnitude > 18 then cancelHold() end
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if not blackOutGui.Enabled or isBlackoutAnimating then return end
	local now = os.clock()
	if input.UserInputType == Enum.UserInputType.Touch then
		activeTouches[input] = nil; local remaining = countActiveTouches()
		if remaining < 2 then cancelTwoFingerExitHold() end
		if remaining == 0 then
			local wasTriggered = holdTriggered; cancelHold()
			if wasTriggered or isInsideModeStack(input.Position) or (now - openedAt) < OPEN_INPUT_GUARD then return end
			if (now - lastSingleTapAt) <= SINGLE_DOUBLE_TAP_WINDOW then lastSingleTapAt = 0; cyclePageOnDoubleTap() else lastSingleTapAt = now end
		end
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
		local wasTriggered = holdTriggered; cancelHold()
		if wasTriggered or isInsideModeStack(input.Position) or (now - openedAt) < OPEN_INPUT_GUARD then return end
		if (now - lastSingleTapAt) <= SINGLE_DOUBLE_TAP_WINDOW then lastSingleTapAt = 0; cyclePageOnDoubleTap() else lastSingleTapAt = now end
	end
end)

local clockAcc = 0
RunService.RenderStepped:Connect(function(dt)
	if isDestroyed or not blackOutGui.Enabled then return end
	if lockedOrientation ~= nil then setDeviceOrientation(lockedOrientation) end
	clockAcc += dt
	if clockAcc >= 0.25 then
		clockAcc = 0
		if modeStack.Visible or isBlackoutAnimating then return end
		if pageActive and PAGE_SEQUENCE[pageIndex] == "CLOCK" then
			elapsedSubLbl.Text = formatElapsed(os.clock() - blackoutStartedClock)
			updateStandbyClock(formatClockOnly(), true)
		elseif not pageActive then
			statusLbl.Text = formatDateTimeNow()
		end
	end
end)

-- [초기 상태] 모션 없이 즉시 메인 블랙아웃 화면으로 시작 + 첫 실행 1회 "안녕하세요" 인트로
do
	local now = os.clock()
	openedAt = now
	blackoutStartedClock = now
	blackoutEnteredClockText = formatClockOnly()
	pageActive = false
	pageIndex = 0
	lockOrientationOnEnter()
	muteAllAudio()
	applyPageContent()
	syncModeVisuals()
	setCenterTransparency(0)
	blackOutBg.BackgroundTransparency = 0
	blackOutGui.Enabled = true
	toggleBtn.Text = "ON"
	toggleBtn.TextColor3 = C_ORANGE

	local introGui = Instance.new("ScreenGui")
	introGui.Name = "ValentineIntroGui"
	configureGui(introGui, 2147483647, Enum.ZIndexBehavior.Global, true, true)

	local introBg = Instance.new("Frame")
	introBg.Size = UDim2.new(1.3, 0, 1.3, 180)
	introBg.AnchorPoint = Vector2.new(0.5, 0.5)
	introBg.Position = UDim2.fromScale(0.5, 0.5)
	introBg.BackgroundColor3 = C_BLACK
	introBg.BackgroundTransparency = 0
	introBg.BorderSizePixel = 0
	introBg.ZIndex = 500
	introBg.Parent = introGui

	local introLbl = Instance.new("TextLabel")
	introLbl.AnchorPoint = Vector2.new(0.5, 0.5)
	introLbl.Position = UDim2.fromScale(0.5, 0.5)
	introLbl.Size = UDim2.new(0.9, 0, 0, 64)
	introLbl.BackgroundTransparency = 1
	introLbl.Text = "안녕하세요"
	introLbl.TextColor3 = C_WHITE
	introLbl.TextTransparency = 1
	introLbl.Font = INTRO_FONT
	introLbl.TextSize = 30
	introLbl.ZIndex = 501
	introLbl.Parent = introBg

	task.spawn(function()
		local tIn = TweenService:Create(introLbl, TweenInfo.new(INTRO_FADE_IN, FADE_STYLE, Enum.EasingDirection.Out), { TextTransparency = 0 })
		tIn:Play()
		tIn.Completed:Wait()
		task.wait(INTRO_HOLD)
		local tOutLbl = TweenService:Create(introLbl, TweenInfo.new(INTRO_FADE_OUT, FADE_STYLE, Enum.EasingDirection.In), { TextTransparency = 1 })
		local tOutBg = TweenService:Create(introBg, TweenInfo.new(INTRO_FADE_OUT, FADE_STYLE, Enum.EasingDirection.In), { BackgroundTransparency = 1 })
		tOutLbl:Play()
		tOutBg:Play()
		tOutBg.Completed:Wait()
		pcall(function() introGui:Destroy() end)
	end)
end
