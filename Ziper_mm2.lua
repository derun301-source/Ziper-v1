local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local TeleportService = game:GetService("TeleportService")
local StarterGui = game:GetService("StarterGui")
local Debris = game:GetService("Debris")
local Stats = game:GetService("Stats")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local camera = workspace.CurrentCamera

local ZIPER_ICON_ASSET_ID = "rbxassetid://0"

local OLD_GUI = playerGui:FindFirstChild("ZiperMM2UnifiedGui")
if OLD_GUI then OLD_GUI:Destroy() end

local AuraColors = {
	Color3.fromRGB(34, 197, 94),
	Color3.fromRGB(74, 222, 128),
	Color3.fromRGB(16, 185, 129),
	Color3.fromRGB(163, 230, 53),
	Color3.fromRGB(45, 212, 191),
}

local SkyPresets = {
	["snow"] = "rbxassetid://159454299",
	["snow 2"] = "rbxassetid://159454299",
	["night snow"] = "rbxassetid://12064107",
	["purple nebula"] = "rbxassetid://159454288",
	["blue nebula"] = "rbxassetid://149939775",
	["realistic space"] = "rbxassetid://149939775",
}

local State = {
	fly = false, flySpeed = 60, noclip = false, antifling = false, ghost = false,
	antiaim = false, invisibility = false, spin = false, boost = false,
	fov = 70, aspectRatio = false,
	espPlayers = true, espGun = true, espTraps = true, autofarm = false,
	roleNotify = false, silentAim = false, friendMark = false,
	collapseTrade = false, draggableTrade = false,
	waterProtect = false, removeBarrier = false, fadeDisabler = false,
	anticoin = false, fog = false, timeLock = false, colorCorrection = false,
	worldTint = false, shaders = false, chams = true, trails = false,
	chinaHat = false, korbloxLeg = false, auraName = "ribbon", auraColorIndex = 1,
	sounds = {
		gunKill = "rbxassetid://12222225",
		gunshot = "rbxassetid://131961136",
		knifeKill = "rbxassetid://9118823108",
	},
}

local roleCache = {}
local flyBV, flyBG

local espFolder = playerGui:FindFirstChild("ZiperUnifiedESP")
if espFolder then espFolder:Destroy() end
espFolder = Instance.new("Folder")
espFolder.Name = "ZiperUnifiedESP"
espFolder.Parent = playerGui

local function getAuraColor() return AuraColors[State.auraColorIndex] or AuraColors[1] end

local function notify(text)
	pcall(function()
		StarterGui:SetCore("SendNotification", { Title = "Ziper MM2", Text = text, Duration = 3 })
	end)
end

local function toolMatches(inst, kind)
	if not inst or not inst:IsA("Tool") then return false end
	local name = string.lower(inst.Name)
	if kind == "knife" then
		return name == "knife" or string.find(name, "knife", 1, true) ~= nil or string.find(name, "blade", 1, true) ~= nil
	elseif kind == "gun" then
		return name == "gun" or name == "revolver" or string.find(name, "gun", 1, true) ~= nil or string.find(name, "pistol", 1, true) ~= nil
	end
	return false
end

local function detectRole(plr)
	local char = plr.Character
	local bp = plr:FindFirstChildOfClass("Backpack")
	local function scan(container, kind)
		if not container then return false end
		for _, child in ipairs(container:GetChildren()) do
			if toolMatches(child, kind) then return true end
		end
		return false
	end
	if scan(char, "knife") or scan(bp, "knife") then roleCache[plr.UserId] = "Murderer" return "Murderer" end
	if scan(char, "gun") or scan(bp, "gun") then roleCache[plr.UserId] = "Sheriff" return "Sheriff" end
	local attrRole = plr:GetAttribute("Role") or (char and char:GetAttribute("Role"))
	if type(attrRole) == "string" then
		local l = string.lower(attrRole)
		if string.find(l, "murd", 1, true) then roleCache[plr.UserId] = "Murderer" return "Murderer" end
		if string.find(l, "sher", 1, true) then roleCache[plr.UserId] = "Sheriff" return "Sheriff" end
	end
	return roleCache[plr.UserId] or "Innocent"
end

local function getRole(plr)
	local role = detectRole(plr)
	if role == "Murderer" then return role, Color3.fromRGB(239, 68, 68) end
	if role == "Sheriff" then return role, Color3.fromRGB(59, 130, 246) end
	return "Innocent", Color3.fromRGB(34, 197, 94)
end

local function clearESP()
	for _, v in ipairs(espFolder:GetChildren()) do v:Destroy() end
	for _, plr in ipairs(Players:GetPlayers()) do
		local hl = plr.Character and plr.Character:FindFirstChild("ZiperChams")
		if hl then hl:Destroy() end
	end
end

local function ensureHighlight(char, col)
	local hl = char:FindFirstChild("ZiperChams")
	if not hl then
		hl = Instance.new("Highlight")
		hl.Name, hl.DepthMode, hl.Parent = "ZiperChams", Enum.HighlightDepthMode.AlwaysOnTop, char
	end
	hl.Adornee, hl.FillColor, hl.OutlineColor = char, col, Color3.fromRGB(255, 255, 255)
	hl.FillTransparency, hl.OutlineTransparency, hl.Enabled = 0.45, 0.05, true
end

local function refreshESP()
	for _, v in ipairs(espFolder:GetChildren()) do v:Destroy() end
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr == player then continue end
		local char = plr.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not hrp then
			local oldHl = char and char:FindFirstChild("ZiperChams")
			if oldHl then oldHl:Destroy() end
			continue
		end
		local role, col = getRole(plr)
		local isFriend = false
		pcall(function() isFriend = player:IsFriendsWith(plr.UserId) end)
		if State.friendMark and isFriend then col = Color3.fromRGB(163, 230, 53) end
		local showPlayer = State.espPlayers or (State.friendMark and isFriend)
		local oldHl = char:FindFirstChild("ZiperChams")
		if State.chams and showPlayer and (not hum or hum.Health > 0) then
			ensureHighlight(char, col)
		elseif oldHl then
			oldHl:Destroy()
		end
		if showPlayer then
			local bb = Instance.new("BillboardGui")
			bb.Size, bb.StudsOffset, bb.AlwaysOnTop, bb.Adornee, bb.Parent =
				UDim2.fromOffset(150, 28), Vector3.new(0, 3.3, 0), true, hrp, espFolder
			local lbl = Instance.new("TextLabel")
			lbl.Size, lbl.BackgroundTransparency, lbl.TextColor3, lbl.TextStrokeTransparency =
				UDim2.fromScale(1, 1), 1, col, 0.15
			lbl.Font, lbl.TextSize, lbl.Text, lbl.Parent = Enum.Font.GothamBold, 12, plr.DisplayName .. " [" .. role .. "]", bb
		end
	end
	if State.espGun then
		local gunDrop = workspace:FindFirstChild("GunDrop", true)
		if gunDrop and gunDrop:IsA("BasePart") then
			local box = Instance.new("BoxHandleAdornment")
			box.Adornee, box.Size, box.Color3, box.Transparency, box.AlwaysOnTop, box.Parent =
				gunDrop, gunDrop.Size + Vector3.new(0.8, 0.8, 0.8), Color3.fromRGB(74, 222, 128), 0.3, true, espFolder
		end
	end
	if State.espTraps then
		for _, obj in ipairs(workspace:GetChildren()) do
			if string.find(string.lower(obj.Name), "trap", 1, true) and obj:IsA("BasePart") then
				local box = Instance.new("BoxHandleAdornment")
				box.Adornee, box.Size, box.Color3, box.Transparency, box.AlwaysOnTop, box.Parent =
					obj, obj.Size + Vector3.new(0.5, 0.5, 0.5), Color3.fromRGB(239, 68, 68), 0.35, true, espFolder
			end
		end
	end
end

local function setFly(enabled)
	State.fly = enabled
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if flyBV then flyBV:Destroy() flyBV = nil end
	if flyBG then flyBG:Destroy() flyBG = nil end
	if enabled and hrp and hum then
		hum.PlatformStand = true
		flyBV = Instance.new("BodyVelocity")
		flyBV.MaxForce, flyBV.Velocity, flyBV.Parent = Vector3.new(1e5, 1e5, 1e5), Vector3.zero, hrp
		flyBG = Instance.new("BodyGyro")
		flyBG.MaxTorque, flyBG.P, flyBG.CFrame, flyBG.Parent = Vector3.new(1e5, 1e5, 1e5), 1e4, hrp.CFrame, hrp
	elseif hum then
		hum.PlatformStand = false
	end
end

local function flingRole(targetRole)
	local myHRP = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not myHRP then return end
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr == player then continue end
		local tHRP = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
		if getRole(plr) == targetRole and tHRP then
			local oldCF = myHRP.CFrame
			local bav = Instance.new("BodyAngularVelocity")
			bav.AngularVelocity, bav.MaxTorque, bav.Parent = Vector3.new(0, 9999, 0), Vector3.new(math.huge, math.huge, math.huge), myHRP
			for _ = 1, 15 do myHRP.CFrame = tHRP.CFrame task.wait(0.03) end
			bav:Destroy()
			myHRP.CFrame = oldCF
			notify("Flinged " .. targetRole)
			return
		end
	end
	notify(targetRole .. " not found")
end

local function setSkybox(presetName)
	local sky = Lighting:FindFirstChildOfClass("Sky") or Instance.new("Sky")
	sky.Parent = Lighting
	local id = SkyPresets[presetName]
	if not id then return end
	sky.SkyboxBk, sky.SkyboxDn, sky.SkyboxFt = id, id, id
	sky.SkyboxLf, sky.SkyboxRt, sky.SkyboxUp = id, id, id
	notify("Skybox: " .. presetName)
end

local function applyLighting()
	Lighting.FogEnd = State.fog and 90 or 100000
	if State.timeLock then Lighting.ClockTime = 0 end
	local cc = Lighting:FindFirstChild("ZiperCC") or Instance.new("ColorCorrectionEffect")
	cc.Name, cc.Enabled = "ZiperCC", State.colorCorrection or State.worldTint or State.shaders
	cc.Contrast, cc.Saturation = State.shaders and 0.18 or 0, State.shaders and 0.2 or 0
	cc.TintColor, cc.Parent = State.worldTint and Color3.fromRGB(205, 255, 220) or Color3.new(1, 1, 1), Lighting
	local bloom = Lighting:FindFirstChild("ZiperBloom") or Instance.new("BloomEffect")
	bloom.Name, bloom.Enabled, bloom.Intensity, bloom.Size, bloom.Parent = "ZiperBloom", State.shaders, 0.6, 20, Lighting
end

local function applyOtherMods()
	for _, part in ipairs(workspace:GetDescendants()) do
		if part:IsA("BasePart") then
			local n = string.lower(part.Name)
			if State.removeBarrier and (string.find(n, "barrier", 1, true) or string.find(n, "border", 1, true)) then
				part.CanCollide, part.Transparency = false, 1
			elseif State.waterProtect and string.find(n, "water", 1, true) then
				part.CanCollide = true
			elseif State.fadeDisabler and string.find(n, "fade", 1, true) then
				part.Transparency = 0
			elseif State.anticoin and string.find(n, "coin", 1, true) then
				part.Transparency = 1
			end
		end
	end
end

local function applyCharacterMods(char)
	if not char then return end
	local hrp = char:WaitForChild("HumanoidRootPart", 5)
	local head = char:WaitForChild("Head", 5)
	if not hrp or not head then return end
	local col = getAuraColor()
	local trans = State.invisibility and 0.85 or (State.ghost and 0.55 or 0)
	for _, p in ipairs(char:GetDescendants()) do
		if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then p.Transparency = math.max(p.Transparency, trans) end
	end
	local oldHat = char:FindFirstChild("ZiperChinaHat") if oldHat then oldHat:Destroy() end
	if State.chinaHat then
		local cone = Instance.new("Part")
		cone.Name, cone.Shape, cone.Size, cone.Color, cone.Material, cone.Transparency, cone.CanCollide, cone.Massless, cone.Parent =
			"ZiperChinaHat", Enum.PartType.Cone, Vector3.new(2.6, 1.1, 2.6), col, Enum.Material.Neon, 0.25, false, true, char
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1, weld.Parent = head, cone, cone
		cone.CFrame = head.CFrame * CFrame.new(0, 1.15, 0)
	end
	local leg = char:FindFirstChild("Right Leg") or char:FindFirstChild("RightLowerLeg")
	if leg then leg.Transparency = State.korbloxLeg and 1 or 0 end
	local oldAura = hrp:FindFirstChild("ZiperAura") if oldAura then oldAura:Destroy() end
	if State.auraName ~= "" then
		local light = Instance.new("PointLight")
		light.Name, light.Color, light.Range, light.Brightness, light.Parent = "ZiperAura", col, 10, 2.5, hrp
	end
	local oldTrail = hrp:FindFirstChild("ZiperTrail") if oldTrail then oldTrail:Destroy() end
	if State.trails then
		local a0 = Instance.new("Attachment", hrp) a0.Position = Vector3.new(0, 1, 0)
		local a1 = Instance.new("Attachment", hrp) a1.Position = Vector3.new(0, -1, 0)
		local trail = Instance.new("Trail")
		trail.Name, trail.Attachment0, trail.Attachment1, trail.Color, trail.Lifetime, trail.Parent =
			"ZiperTrail", a0, a1, ColorSequence.new(col), 0.35, hrp
	end
end

local function playTestSound(key)
	local s = Instance.new("Sound")
	s.SoundId, s.Volume, s.Parent = State.sounds[key] or "rbxassetid://12222225", 1, workspace
	s:Play()
	Debris:AddItem(s, 3)
end

task.spawn(function()
	while true do
		task.wait(15)
		local active = 0
		for _, plr in ipairs(Players:GetPlayers()) do
			local r = detectRole(plr)
			if r == "Murderer" or r == "Sheriff" then active += 1 end
		end
		if active == 0 then table.clear(roleCache) end
	end
end)

_G.ZiperAPI = {
	iconId = ZIPER_ICON_ASSET_ID, player = player, playerGui = playerGui, camera = camera,
	State = State, AuraColors = AuraColors, SkyPresets = SkyPresets,
	notify = notify, getRole = getRole, clearESP = clearESP, refreshESP = refreshESP,
	setFly = setFly, flingRole = flingRole, setSkybox = setSkybox,
	applyLighting = applyLighting, applyOtherMods = applyOtherMods,
	applyCharacterMods = applyCharacterMods, playTestSound = playTestSound,
	getFlyRefs = function() return flyBV, flyBG end,
	TeleportService = TeleportService, Stats = Stats, Lighting = Lighting,
	Players = Players, RunService = RunService,
}
local API = _G.ZiperAPI
if not API then warn("[Ziper MM2] Сначала запусти Блок 1 (Ziper_mm2.lua)") return end

local playerGui = API.playerGui

local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn, gui.Parent = "ZiperMM2UnifiedGui", false, playerGui

local main = Instance.new("Frame")
main.Size, main.Position = UDim2.fromOffset(620, 360), UDim2.fromScale(0.18, 0.17)
main.BackgroundColor3, main.BackgroundTransparency, main.BorderSizePixel, main.Active, main.Draggable, main.Parent =
	Color3.fromRGB(10, 16, 13), 0.26, 0, true, true, gui
Instance.new("UICorner", main).CornerRadius = UDim.new(0, 18)
local mainStroke = Instance.new("UIStroke", main)
mainStroke.Color, mainStroke.Transparency = Color3.fromRGB(74, 222, 128), 0.35

local topBar = Instance.new("Frame")
topBar.Size, topBar.BackgroundColor3, topBar.BackgroundTransparency, topBar.BorderSizePixel, topBar.Parent =
	UDim2.new(1, 0, 0, 38), Color3.fromRGB(13, 24, 19), 0.32, 0, main
Instance.new("UICorner", topBar).CornerRadius = UDim.new(0, 18)

local icon = Instance.new("ImageLabel")
icon.Size, icon.Position, icon.BackgroundTransparency = UDim2.fromOffset(26, 26), UDim2.fromOffset(10, 6), 1
icon.Image, icon.ScaleType, icon.Parent = API.iconId or "rbxassetid://0", Enum.ScaleType.Fit, topBar

local title = Instance.new("TextLabel")
title.Size, title.Position, title.BackgroundTransparency = UDim2.fromOffset(180, 38), UDim2.fromOffset(42, 0), 1
title.Text, title.TextXAlignment, title.TextColor3 = "Ziper  MM2", Enum.TextXAlignment.Left, Color3.fromRGB(134, 239, 172)
title.Font, title.TextSize, title.Parent = Enum.Font.GothamBold, 14, topBar

local minBtn = Instance.new("TextButton")
minBtn.Size, minBtn.Position, minBtn.BackgroundColor3, minBtn.BackgroundTransparency =
	UDim2.fromOffset(30, 28), UDim2.new(1, -72, 0, 5), Color3.fromRGB(20, 38, 29), 0.25
minBtn.Text, minBtn.TextColor3, minBtn.Parent = "—", Color3.fromRGB(187, 247, 208), topBar
Instance.new("UICorner", minBtn).CornerRadius = UDim.new(0, 10)

local closeBtn = Instance.new("TextButton")
closeBtn.Size, closeBtn.Position, closeBtn.BackgroundColor3, closeBtn.BackgroundTransparency =
	UDim2.fromOffset(30, 28), UDim2.new(1, -36, 0, 5), Color3.fromRGB(21, 128, 61), 0.2
closeBtn.Text, closeBtn.TextColor3, closeBtn.Parent = "X", Color3.new(1, 1, 1), topBar
Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 10)

local side = Instance.new("ScrollingFrame")
side.Size, side.Position, side.BackgroundColor3, side.BackgroundTransparency =
	UDim2.new(0, 78, 1, -46), UDim2.fromOffset(6, 42), Color3.fromRGB(12, 20, 16), 0.38
side.ScrollBarThickness, side.CanvasSize, side.AutomaticCanvasSize, side.BorderSizePixel, side.Parent =
	2, UDim2.new(0, 0, 0, 0), Enum.AutomaticSize.Y, 0, main
Instance.new("UICorner", side).CornerRadius = UDim.new(0, 14)
local sideLayout = Instance.new("UIListLayout")
sideLayout.Padding, sideLayout.HorizontalAlignment, sideLayout.Parent = UDim.new(0, 6), Enum.HorizontalAlignment.Center, side
Instance.new("UIPadding", side).PaddingTop = UDim.new(0, 8)

local searchBox = Instance.new("TextBox")
searchBox.Size, searchBox.Position, searchBox.BackgroundColor3, searchBox.BackgroundTransparency =
	UDim2.fromOffset(176, 28), UDim2.new(1, -188, 0, 44), Color3.fromRGB(17, 30, 24), 0.28
searchBox.PlaceholderText, searchBox.Text, searchBox.TextColor3, searchBox.Font, searchBox.TextSize, searchBox.Parent =
	"search", "", Color3.fromRGB(220, 252, 231), Enum.Font.Gotham, 12, main
Instance.new("UICorner", searchBox).CornerRadius = UDim.new(0, 11)
local searchStroke = Instance.new("UIStroke", searchBox)
searchStroke.Color, searchStroke.Transparency = Color3.fromRGB(34, 197, 94), 0.45

local content = Instance.new("ScrollingFrame")
content.Size, content.Position, content.BackgroundTransparency = UDim2.new(1, -98, 1, -88), UDim2.fromOffset(90, 80), 1
content.ScrollBarThickness, content.ScrollBarImageColor3, content.CanvasSize, content.AutomaticCanvasSize, content.Parent =
	3, Color3.fromRGB(74, 222, 128), UDim2.new(0, 0, 0, 0), Enum.AutomaticSize.Y, main
local grid = Instance.new("UIGridLayout")
grid.CellSize, grid.CellPadding, grid.Parent = UDim2.fromOffset(250, 42), UDim2.fromOffset(10, 10), content

local settingsPopup = Instance.new("Frame")
settingsPopup.Size, settingsPopup.Position, settingsPopup.BackgroundColor3, settingsPopup.BackgroundTransparency =
	UDim2.fromOffset(244, 152), UDim2.fromScale(0.55, 0.45), Color3.fromRGB(14, 24, 19), 0.22
settingsPopup.Visible, settingsPopup.Active, settingsPopup.Draggable, settingsPopup.Parent = false, true, true, gui
Instance.new("UICorner", settingsPopup).CornerRadius = UDim.new(0, 16)
local popStroke = Instance.new("UIStroke", settingsPopup)
popStroke.Color, popStroke.Transparency = Color3.fromRGB(74, 222, 128), 0.35

local popupTitle = Instance.new("TextLabel")
popupTitle.Size, popupTitle.Position, popupTitle.BackgroundTransparency = UDim2.new(1, -38, 0, 28), UDim2.fromOffset(12, 2), 1
popupTitle.Text, popupTitle.TextXAlignment, popupTitle.TextColor3, popupTitle.Font, popupTitle.TextSize, popupTitle.Parent =
	"Settings", Enum.TextXAlignment.Left, Color3.fromRGB(134, 239, 172), Enum.Font.GothamBold, 12, settingsPopup

local popupClose = Instance.new("TextButton")
popupClose.Size, popupClose.Position, popupClose.BackgroundColor3, popupClose.BackgroundTransparency =
	UDim2.fromOffset(24, 24), UDim2.new(1, -30, 0, 5), Color3.fromRGB(22, 101, 52), 0.2
popupClose.Text, popupClose.TextColor3, popupClose.Parent = "X", Color3.new(1, 1, 1), settingsPopup
Instance.new("UICorner", popupClose).CornerRadius = UDim.new(0, 8)

local popupBody = Instance.new("Frame")
popupBody.Size, popupBody.Position, popupBody.BackgroundTransparency, popupBody.Parent =
	UDim2.new(1, -18, 1, -38), UDim2.fromOffset(9, 32), 1, settingsPopup
popupClose.MouseButton1Click:Connect(function() settingsPopup.Visible = false end)

local reopen = Instance.new("TextButton")
reopen.Size, reopen.Position, reopen.BackgroundColor3, reopen.BackgroundTransparency =
	UDim2.fromOffset(108, 32), UDim2.fromScale(0.03, 0.2), Color3.fromRGB(13, 24, 19), 0.25
reopen.Text, reopen.Visible, reopen.Active, reopen.Draggable, reopen.Parent = "", false, true, true, gui
Instance.new("UICorner", reopen).CornerRadius = UDim.new(0, 12)
local reStroke = Instance.new("UIStroke", reopen)
reStroke.Color, reStroke.Transparency = Color3.fromRGB(74, 222, 128), 0.35

local reopenIcon = Instance.new("ImageLabel")
reopenIcon.Size, reopenIcon.Position, reopenIcon.BackgroundTransparency = UDim2.fromOffset(22, 22), UDim2.fromOffset(7, 5), 1
reopenIcon.Image, reopenIcon.ScaleType, reopenIcon.Parent = API.iconId or "rbxassetid://0", Enum.ScaleType.Fit, reopen
local reopenLabel = Instance.new("TextLabel")
reopenLabel.Size, reopenLabel.Position, reopenLabel.BackgroundTransparency = UDim2.new(1, -34, 1, 0), UDim2.fromOffset(33, 0), 1
reopenLabel.Text, reopenLabel.TextXAlignment, reopenLabel.TextColor3, reopenLabel.Font, reopenLabel.TextSize, reopenLabel.Parent =
	"Ziper MM2", Enum.TextXAlignment.Left, Color3.fromRGB(134, 239, 172), Enum.Font.GothamBold, 11, reopen

API.UI = {
	gui = gui, main = main, side = side, content = content, searchBox = searchBox,
	minBtn = minBtn, closeBtn = closeBtn, reopen = reopen,
	popupBody = popupBody, settingsPopup = settingsPopup, popupTitle = popupTitle,
}
local API = _G.ZiperAPI
local UI = API and API.UI
if not API or not UI then warn("[Ziper MM2] Сначала запусти Блок 1 и Блок 2") return end

local State, notify, refreshESP, clearESP, setFly, flingRole, setSkybox =
	API.State, API.notify, API.refreshESP, API.clearESP, API.setFly, API.flingRole, API.setSkybox
local applyLighting, applyOtherMods, applyCharacterMods, playTestSound =
	API.applyLighting, API.applyOtherMods, API.applyCharacterMods, API.playTestSound
local player, playerGui, camera = API.player, API.playerGui, API.camera
local gui, main, side, content, searchBox = UI.gui, UI.main, UI.side, UI.content, UI.searchBox

local function openPopup(titleText, buildFn)
	for _, c in ipairs(UI.popupBody:GetChildren()) do c:Destroy() end
	UI.popupTitle.Text = titleText
	buildFn(UI.popupBody)
	UI.settingsPopup.Visible = true
end

local function clearContent()
	for _, c in ipairs(content:GetChildren()) do if c:IsA("GuiObject") then c:Destroy() end end
end

local function addToggle(label, getFn, setFn, onGear)
	local b = Instance.new("Frame")
	b.BackgroundColor3, b.BackgroundTransparency, b.Parent = Color3.fromRGB(15, 28, 22), 0.3, content
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 12)
	local st = Instance.new("UIStroke", b)
	st.Color, st.Transparency = Color3.fromRGB(34, 197, 94), 0.5

	local hit = Instance.new("TextButton")
	hit.Size, hit.BackgroundTransparency, hit.Text, hit.Parent = UDim2.new(1, onGear and -38 or 0, 1, 0), 1, "", b
	local t = Instance.new("TextLabel")
	t.Size, t.Position, t.BackgroundTransparency, t.Text, t.TextXAlignment, t.TextColor3, t.Font, t.TextSize, t.Parent =
		UDim2.new(1, -58, 1, 0), UDim2.fromOffset(12, 0), 1, label, Enum.TextXAlignment.Left, Color3.fromRGB(220, 252, 231), Enum.Font.GothamMedium, 12, hit
	local status = Instance.new("TextLabel")
	status.Size, status.Position = UDim2.fromOffset(42, 24), UDim2.new(1, -48, 0.5, -12)
	status.BackgroundColor3 = getFn() and Color3.fromRGB(22, 163, 74) or Color3.fromRGB(32, 48, 40)
	status.BackgroundTransparency = 0.2
	status.Text, status.TextColor3, status.Font, status.TextSize, status.Parent =
		getFn() and "ON" or "OFF", Color3.new(1, 1, 1), Enum.Font.GothamBold, 10, hit
	Instance.new("UICorner", status).CornerRadius = UDim.new(0, 9)

	hit.MouseButton1Click:Connect(function()
		local nv = not getFn()
		setFn(nv)
		status.Text = nv and "ON" or "OFF"
		status.BackgroundColor3 = nv and Color3.fromRGB(22, 163, 74) or Color3.fromRGB(32, 48, 40)
	end)
	if onGear then
		local gear = Instance.new("TextButton")
		gear.Size, gear.Position, gear.BackgroundColor3, gear.BackgroundTransparency =
			UDim2.fromOffset(28, 28), UDim2.new(1, -34, 0.5, -14), Color3.fromRGB(20, 46, 33), 0.25
		gear.Text, gear.TextColor3, gear.Parent = "⚙", Color3.fromRGB(134, 239, 172), b
		Instance.new("UICorner", gear).CornerRadius = UDim.new(0, 9)
		gear.MouseButton1Click:Connect(onGear)
	end
end

local function addBtn(label, fn)
	local b = Instance.new("TextButton")
	b.BackgroundColor3, b.BackgroundTransparency, b.Text, b.TextColor3, b.Font, b.TextSize, b.Parent =
		Color3.fromRGB(17, 34, 26), 0.28, label, Color3.fromRGB(187, 247, 208), Enum.Font.GothamMedium, 12, content
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 12)
	local st = Instance.new("UIStroke", b)
	st.Color, st.Transparency = Color3.fromRGB(34, 197, 94), 0.5
	b.MouseButton1Click:Connect(fn)
end

local tabButtons, currentTab = {}, "mm2"

local function renderTab(tab, filter)
	currentTab = tab
	for name, btn in pairs(tabButtons) do
		local active = (name == tab)
		btn.BackgroundColor3 = active and Color3.fromRGB(22, 163, 74) or Color3.fromRGB(16, 30, 24)
		btn.BackgroundTransparency = active and 0.15 or 0.35
		btn.TextColor3 = active and Color3.new(1, 1, 1) or Color3.fromRGB(187, 247, 208)
	end
	clearContent()
	filter = string.lower(filter or "")
	local function item(name, builder)
		if filter ~= "" and not string.find(string.lower(name), filter, 1, true) then return end
		builder()
	end
	if tab == "mm2" then
		item("players esp", function() addToggle("players esp", function() return State.espPlayers end, function(v) State.espPlayers = v refreshESP() end) end)
		item("dropped gun esp", function() addToggle("dropped gun esp", function() return State.espGun end, function(v) State.espGun = v refreshESP() end) end)
		item("traps esp", function() addToggle("traps esp", function() return State.espTraps end, function(v) State.espTraps = v refreshESP() end) end)
		item("fling sheriff", function() addBtn("fling sheriff", function() flingRole("Sheriff") end) end)
		item("fling murderer", function() addBtn("fling murderer", function() flingRole("Murderer") end) end)
		item("grab gun drop", function() addBtn("grab gun drop", function()
			local gun = workspace:FindFirstChild("GunDrop", true)
			local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if gun and gun:IsA("BasePart") and hrp then hrp.CFrame = gun.CFrame + Vector3.new(0, 2, 0) else notify("GunDrop not found") end
		end) end)
	elseif tab == "roles" then
		item("silent aimbot", function() addToggle("silent aimbot", function() return State.silentAim end, function(v) State.silentAim = v end) end)
		item("role notification", function() addToggle("role notification", function() return State.roleNotify end, function(v) State.roleNotify = v end) end)
	elseif tab == "autofarm" then
		item("auto farm (teleport)", function() addToggle("auto farm (teleport)", function() return State.autofarm end, function(v) State.autofarm = v end) end)
	elseif tab == "other" then
		item("water protection", function() addToggle("water protection", function() return State.waterProtect end, function(v) State.waterProtect = v applyOtherMods() end) end)
		item("remove barrier", function() addToggle("remove barrier", function() return State.removeBarrier end, function(v) State.removeBarrier = v applyOtherMods() end) end)
		item("fade disabler", function() addToggle("fade disabler", function() return State.fadeDisabler end, function(v) State.fadeDisabler = v applyOtherMods() end) end)
		item("anticoin", function() addToggle("anticoin", function() return State.anticoin end, function(v) State.anticoin = v applyOtherMods() end) end)
	elseif tab == "visuals" then
		for _, k in ipairs({"chams","chinaHat","korbloxLeg","trails","fog","timeLock","colorCorrection","worldTint","shaders"}) do
			item(k, function() addToggle(k, function() return State[k] end, function(v)
				State[k] = v refreshESP() applyLighting() applyCharacterMods(player.Character)
			end) end)
		end
	elseif tab == "skybox" then
		for name in pairs(API.SkyPresets) do item(name, function() addBtn(name, function() setSkybox(name) end) end) end
	elseif tab == "auras" then
		for _, aura in ipairs({"crimson king","daemon of cards","angel wings","starlight","heavenly","ribbon"}) do
			item(aura, function() addBtn(aura, function() State.auraName = aura applyCharacterMods(player.Character) notify("Aura: " .. aura) end) end)
		end
		item("aura color", function() addBtn("cycle aura color", function()
			State.auraColorIndex = (State.auraColorIndex % #API.AuraColors) + 1
			applyCharacterMods(player.Character) notify("Aura color updated")
		end) end)
	elseif tab == "trade" then
		item("collapse trade gui", function() addToggle("collapse trade gui", function() return State.collapseTrade end, function(v)
			State.collapseTrade = v local tGui = playerGui:FindFirstChild("TradeGUI") if tGui then tGui.Enabled = not v end
		end) end)
		item("draggable menu", function() addToggle("draggable menu", function() return State.draggableTrade end, function(v)
			State.draggableTrade = v local tGui = playerGui:FindFirstChild("TradeGUI") local fr = tGui and tGui:FindFirstChildOfClass("Frame") if fr then fr.Active, fr.Draggable = v, v end
		end) end)
	elseif tab == "sounds" then
		item("test gun kill", function() addBtn("test gun kill", function() playTestSound("gunKill") end) end)
		item("test gunshot", function() addBtn("test gunshot", function() playTestSound("gunshot") end) end)
		item("test knife kill", function() addBtn("test knife kill", function() playTestSound("knifeKill") end) end)
		item("edit sound ids", function() addBtn("edit sound ids", function() openPopup("Sound IDs", function(body)
			local box = Instance.new("TextBox") box.Size, box.BackgroundColor3, box.BackgroundTransparency, box.Text, box.TextColor3, box.Parent = UDim2.new(1, 0, 0, 34), Color3.fromRGB(20, 38, 29), 0.2, State.sounds.gunKill, Color3.new(1, 1, 1), body
			Instance.new("UICorner", box).CornerRadius = UDim.new(0, 10)
			local save = Instance.new("TextButton") save.Size, save.Position, save.BackgroundColor3, save.Text, save.TextColor3, save.Parent = UDim2.new(1, 0, 0, 32), UDim2.fromOffset(0, 44), Color3.fromRGB(22, 163, 74), "Save gunKill ID", Color3.new(1, 1, 1), body
			Instance.new("UICorner", save).CornerRadius = UDim.new(0, 10)
			save.MouseButton1Click:Connect(function() State.sounds.gunKill = box.Text notify("gunKill updated") end)
		end) end) end)
	elseif tab == "move" then
		item("fly", function() addToggle("fly", function() return State.fly end, function(v) setFly(v) end, function() openPopup("Fly Speed", function(body)
			local box = Instance.new("TextBox") box.Size, box.BackgroundColor3, box.BackgroundTransparency, box.Text, box.TextColor3, box.Parent = UDim2.new(1, 0, 0, 36), Color3.fromRGB(20, 38, 29), 0.2, tostring(State.flySpeed), Color3.new(1, 1, 1), body
			Instance.new("UICorner", box).CornerRadius = UDim.new(0, 10)
			box.FocusLost:Connect(function() local n = tonumber(box.Text) if n and n > 0 and n <= 300 then State.flySpeed = n notify("Fly speed: " .. n) end end)
		end) end) end)
		for _, k in ipairs({"noclip","antifling","ghost","antiaim","invisibility","spin","boost"}) do
			item(k, function() addToggle(k, function() return State[k] end, function(v) State[k] = v applyCharacterMods(player.Character) end) end)
		end
	elseif tab == "screen" then
		item("fov toggle", function() addBtn("fov 70 / 95", function() State.fov = (State.fov == 70) and 95 or 70 camera.FieldOfView = State.fov notify("FOV: " .. State.fov) end) end)
		item("aspect ratio", function() addToggle("aspect ratio", function() return State.aspectRatio end, function(v) State.aspectRatio = v camera.FieldOfView = v and 105 or State.fov end) end)
		item("fps boost", function() addBtn("fps boost", function()
			API.Lighting.GlobalShadows = false
			for _, p in ipairs(workspace:GetDescendants()) do if p:IsA("BasePart") then p.Material = Enum.Material.SmoothPlastic end end
			notify("FPS boost applied")
		end) end)
		item("get ping", function() addBtn("get ping", function()
			local ok, ping = pcall(function() return math.floor(API.Stats.Network.ServerStatsItem["Data Ping"]:GetValue()) end)
			notify("Ping: " .. (ok and tostring(ping) .. " ms" or "N/A"))
		end) end)
		item("rejoin", function() addBtn("rejoin", function() API.TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, player) end) end)
	end
end

for _, t in ipairs({"mm2","roles","autofarm","other","visuals","skybox","auras","trade","sounds","move","screen"}) do
	local b = Instance.new("TextButton")
	b.Size, b.BackgroundColor3, b.BackgroundTransparency, b.Text, b.TextColor3, b.Font, b.TextSize, b.Parent =
		UDim2.fromOffset(66, 28), Color3.fromRGB(16, 30, 24), 0.35, t, Color3.fromRGB(187, 247, 208), Enum.Font.GothamBold, 10, side
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 10)
	tabButtons[t] = b
	b.MouseButton1Click:Connect(function() renderTab(t, searchBox.Text) end)
end
searchBox:GetPropertyChangedSignal("Text"):Connect(function() renderTab(currentTab, searchBox.Text) end)

UI.minBtn.MouseButton1Click:Connect(function() main.Visible, UI.reopen.Visible = false, true end)
UI.reopen.MouseButton1Click:Connect(function() main.Visible, UI.reopen.Visible = true, false end)
UI.closeBtn.MouseButton1Click:Connect(function() setFly(false) clearESP() gui:Destroy() end)

task.spawn(function()
	while gui.Parent do
		pcall(refreshESP)
		if State.roleNotify then
			local mur, sh = "?", "?"
			for _, plr in ipairs(API.Players:GetPlayers()) do
				local r = API.getRole(plr)
				if r == "Murderer" then mur = plr.DisplayName end
				if r == "Sheriff" then sh = plr.DisplayName end
			end
			notify("Murder: " .. mur .. " | Sheriff: " .. sh)
		end
		task.wait(4)
	end
end)

task.spawn(function()
	while gui.Parent do
		if State.autofarm then
			local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if hrp then
				for _, v in ipairs(workspace:GetDescendants()) do
					if v:IsA("BasePart") and (v.Name == "CoinServer" or v.Name == "Coin") then
						hrp.CFrame = v.CFrame + Vector3.new(0, 1.5, 0) task.wait(0.35) break
					end
				end
			end
		end
		task.wait(0.5)
	end
end)

API.RunService.Stepped:Connect(function()
	local char = player.Character
	if State.noclip and char then
		for _, p in ipairs(char:GetDescendants()) do if p:IsA("BasePart") then p.CanCollide = false end end
	end
end)

API.RunService.RenderStepped:Connect(function(dt)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local flyBV, flyBG = API.getFlyRefs()
	if State.fly and hrp and hum and flyBV and flyBG then
		local camCF, raw = camera.CFrame, hum.MoveDirection
		local dir = Vector3.zero
		if raw.Magnitude > 0.05 then
			local rel = camCF:VectorToObjectSpace(raw)
			dir = (camCF.LookVector * -rel.Z) + (camCF.RightVector * rel.X)
		end
		flyBV.Velocity = (dir.Magnitude > 0.01) and (dir.Unit * State.flySpeed) or Vector3.zero
		flyBG.CFrame = CFrame.lookAt(hrp.Position, hrp.Position + camCF.LookVector)
	end
	if State.spin and hrp then hrp.CFrame = hrp.CFrame * CFrame.Angles(0, math.rad(360 * dt), 0) end
	if hum then
		if State.boost then
			hum.WalkSpeed = 28
			if hum.UseJumpPower then hum.JumpPower = 70 else hum.JumpHeight = 14 end
		elseif hum.WalkSpeed == 28 then
			hum.WalkSpeed = 16
			if hum.UseJumpPower then hum.JumpPower = 50 else hum.JumpHeight = 7.2 end
		end
	end
	if State.antiaim and hrp then hrp.CFrame = hrp.CFrame * CFrame.Angles(0, math.rad(720 * dt), 0) end
	if State.silentAim then
		for _, plr in ipairs(API.Players:GetPlayers()) do
			if plr ~= player and API.getRole(plr) == "Murderer" then
				local tHRP = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
				if tHRP then camera.CFrame = CFrame.lookAt(camera.CFrame.Position, tHRP.Position) end break
			end
		end
	end
end)

player.CharacterAdded:Connect(function(char)
	task.wait(0.6) setFly(false) applyCharacterMods(char) refreshESP()
end)

renderTab("mm2", "")
refreshESP()
