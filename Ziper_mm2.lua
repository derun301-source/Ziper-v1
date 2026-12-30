--!strict
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer

local Ziper = _G.ZiperEngine or {
	Config = {
		CoinRadius = 250,
		CoinDelay = 0.22,
		AimSmoothness = 0.22,
		AimLead = 0.14,
		ShootCooldown = 0.25,
		ShootRange = 220,
		SnapWindow = 0.06,
		SnapReturn = false,
		WalkSpeed = 24,
		FlySpeed = 48,
	},
	State = {
		RoleESP = false,
		GunESP = false,
		PredictMarker = false,
		CoinFarm = false,
		AimAssist = false,
		AutoShoot = false,
		SnapOnShot = false,
		SnapReturn = false,
		KnifeAura = false,
		NoClip = false,
		Fly = false,
		AntiAFK = false,
		Fog = false,
		LastShot = 0,
	},
	Conns = {} :: { [string]: RBXScriptConnection? },
	Highlights = {} :: { [Player]: Highlight },
}
_G.ZiperEngine = Ziper

local ROLE_COLORS: { [string]: Color3 } = {
	Murderer = Color3.fromRGB(235, 55, 55),
	Sheriff = Color3.fromRGB(55, 145, 255),
	Innocent = Color3.fromRGB(65, 215, 120),
}

local gunBox: SelectionBox? = nil
local savedFog: { Start: number, End: number, Color: Color3 }? = nil

function Ziper.Disc(key: string)
	if Ziper.Conns[key] then
		Ziper.Conns[key]:Disconnect()
		Ziper.Conns[key] = nil
	end
end

function Ziper.GetHRP(plr: Player?): BasePart?
	local p = plr or LocalPlayer
	local char = p.Character
	return char and (char:FindFirstChild("HumanoidRootPart") :: BasePart?)
end

function Ziper.IsAlive(plr: Player): boolean
	if plr == LocalPlayer then
		return false
	end
	local char = plr.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	return hum ~= nil and hum.Health > 0 and Ziper.GetHRP(plr) ~= nil
end

local function hasTool(plr: Player, kw: string): boolean
	local lower = string.lower(kw)
	for _, container in ipairs({ plr:FindFirstChildOfClass("Backpack"), plr.Character }) do
		if container then
			for _, item in ipairs(container:GetChildren()) do
				if item:IsA("Tool") and string.find(string.lower(item.Name), lower, 1, true) then
					return true
				end
			end
		end
	end
	return false
end

function Ziper.DetectRoles(): { [string]: string }
	local roles: { [string]: string } = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		if hasTool(plr, "knife") then
			roles[plr.Name] = "Murderer"
		elseif hasTool(plr, "gun") or hasTool(plr, "revolver") then
			roles[plr.Name] = "Sheriff"
		else
			roles[plr.Name] = "Innocent"
		end
	end
	return roles
end

function Ziper.GetMurderer(): Player?
	for _, plr in ipairs(Players:GetPlayers()) do
		if hasTool(plr, "knife") and Ziper.IsAlive(plr) then
			return plr
		end
	end
	return nil
end

local function clearHL(plr: Player)
	local hl = Ziper.Highlights[plr]
	if hl then
		hl:Destroy()
		Ziper.Highlights[plr] = nil
	end
end

function Ziper.SetRoleESP(on: boolean)
	Ziper.State.RoleESP = on
	Ziper.Disc("RoleESP")
	if not on then
		for plr in pairs(Ziper.Highlights) do
			clearHL(plr)
		end
		return
	end
	local acc = 0
	Ziper.Conns.RoleESP = RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < 0.3 then
			return
		end
		acc = 0
		local roles = Ziper.DetectRoles()
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr == LocalPlayer then
				continue
			end
			local char = plr.Character
			if not char then
				clearHL(plr)
				continue
			end
			local hl = Ziper.Highlights[plr]
			if not hl or hl.Adornee ~= char then
				clearHL(plr)
				local nh = Instance.new("Highlight")
				nh.Name = "ZiperRoleESP"
				nh.Adornee = char
				nh.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
				nh.FillTransparency = 0.65
				nh.Parent = char
				Ziper.Highlights[plr] = nh
				hl = nh
			end
			local col = ROLE_COLORS[roles[plr.Name] or "Innocent"]
			hl.FillColor = col
			hl.OutlineColor = col
		end
	end)
end

function Ziper.FindGunDrop(): BasePart?
	for _, obj in ipairs(Workspace:GetChildren()) do
		if obj.Name == "GunDrop" and obj:IsA("BasePart") then
			return obj
		end
		if obj:IsA("Model") and string.find(string.lower(obj.Name), "gun", 1, true) then
			local part = obj:FindFirstChildWhichIsA("BasePart", true)
			if part then
				return part
			end
		end
	end
	return nil
end

function Ziper.SetGunESP(on: boolean)
	Ziper.State.GunESP = on
	Ziper.Disc("GunESP")
	if gunBox then
		gunBox:Destroy()
		gunBox = nil
	end
	if not on then
		return
	end
	Ziper.Conns.GunESP = RunService.RenderStepped:Connect(function()
		local gun = Ziper.FindGunDrop()
		if not gun then
			if gunBox then
				gunBox:Destroy()
				gunBox = nil
			end
			return
		end
		if not gunBox or gunBox.Adornee ~= gun then
			if gunBox then
				gunBox:Destroy()
			end
			local box = Instance.new("SelectionBox")
			box.Name = "ZiperGunESP"
			box.Adornee = gun
			box.Color3 = Color3.fromRGB(255, 215, 0)
			box.LineThickness = 0.08
			box.Parent = gun
			gunBox = box
		end
	end)
end

function Ziper.GrabGunDrop(): boolean
	local gun = Ziper.FindGunDrop()
	local hrp = Ziper.GetHRP()
	if not gun or not hrp then
		return false
	end
	local prev = hrp.CFrame
	if firetouchinterest then
		pcall(function()
			firetouchinterest(hrp, gun, 0)
			task.wait(0.05)
			firetouchinterest(hrp, gun, 1)
		end)
	end
	if not LocalPlayer.Backpack:FindFirstChild("Gun") then
		hrp.CFrame = gun.CFrame + Vector3.new(0, 2, 0)
		task.wait(0.15)
		hrp.CFrame = prev
	end
	return true
end

function Ziper.SetFog(on: boolean)
	Ziper.State.Fog = on
	if on then
		if not savedFog then
			savedFog = { Start = Lighting.FogStart, End = Lighting.FogEnd, Color = Lighting.FogColor }
		end
		Lighting.FogStart = 0
		Lighting.FogEnd = 80
		Lighting.FogColor = Color3.fromRGB(180, 180, 190)
	elseif savedFog then
		Lighting.FogStart = savedFog.Start
		Lighting.FogEnd = savedFog.End
		Lighting.FogColor = savedFog.Color
	end
end

function Ziper.SetCoinFarm(on: boolean)
	Ziper.State.CoinFarm = on
	if not on then
		return
	end
	task.spawn(function()
		while Ziper.State.CoinFarm do
			local hrp = Ziper.GetHRP()
			if hrp then
				local best: BasePart? = nil
				local bestDist = Ziper.Config.CoinRadius
				for _, desc in ipairs(Workspace:GetDescendants()) do
					if desc:IsA("BasePart") and (desc.Name == "Coin_Server" or desc.Name == "Coin") then
						local d = (hrp.Position - desc.Position).Magnitude
						if d < bestDist then
							bestDist = d
							best = desc
						end
					end
				end
				if best then
					if firetouchinterest then
						pcall(function()
							firetouchinterest(hrp, best, 0)
							task.wait(0.05)
							firetouchinterest(hrp, best, 1)
						end)
					else
						hrp.CFrame = best.CFrame + Vector3.new(0, 1.5, 0)
					end
				end
			end
			task.wait(Ziper.Config.CoinDelay)
		end
	end)
end

Players.PlayerRemoving:Connect(clearHL)
--!strict
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")
local VirtualUser = game:GetService("VirtualUser")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer
local Ziper = _G.ZiperEngine

Ziper.Config.SnapWindow = Ziper.Config.SnapWindow or 0.06
Ziper.Config.SnapReturn = Ziper.Config.SnapReturn == nil and false or Ziper.Config.SnapReturn
Ziper.State.SnapOnShot = Ziper.State.SnapOnShot or false
Ziper.State.SnapReturn = Ziper.State.SnapReturn or false
Ziper.State.PredictMarker = Ziper.State.PredictMarker or false

local flyBV: BodyVelocity? = nil
local flyBG: BodyGyro? = nil
local predictPart: Part? = nil

local function getEquippedGunTool(): Tool?
	local char = LocalPlayer.Character
	if not char then
		return nil
	end
	for _, child in ipairs(char:GetChildren()) do
		if child:IsA("Tool") then
			local lower = string.lower(child.Name)
			if string.find(lower, "gun", 1, true) or string.find(lower, "revolver", 1, true) then
				return child
			end
		end
	end
	return nil
end

local function getPredictedMurdererPos(): Vector3?
	local target = Ziper.GetMurderer()
	local hrp = target and Ziper.GetHRP(target)
	if not hrp then
		return nil
	end
	return hrp.Position + hrp.AssemblyLinearVelocity * Ziper.Config.AimLead
end

local function ensurePredictMarker(): Part?
	if predictPart and predictPart.Parent == Workspace then
		return predictPart
	end
	local p = Instance.new("Part")
	p.Name = "ZiperPredictMarker"
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.new(0.65, 0.65, 0.65)
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromRGB(255, 65, 65)
	p.Transparency = 0.25
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Parent = Workspace
	predictPart = p
	return p
end

local function clearPredictMarker()
	if predictPart then
		predictPart:Destroy()
		predictPart = nil
	end
end

function Ziper.SetPredictMarker(on: boolean)
	Ziper.State.PredictMarker = on
	Ziper.Disc("PredictMarker")
	if not on then
		clearPredictMarker()
		return
	end
	Ziper.Conns.PredictMarker = RunService.RenderStepped:Connect(function()
		local pos = getPredictedMurdererPos()
		if not pos then
			clearPredictMarker()
			return
		end
		local marker = ensurePredictMarker()
		if marker then
			marker.Position = pos
		end
	end)
end

function Ziper.SetSnapReturn(on: boolean)
	Ziper.Config.SnapReturn = on
	Ziper.State.SnapReturn = on
end

function Ziper.SetAimAssist(on: boolean)
	Ziper.State.AimAssist = on
	Ziper.Disc("AimAssist")
	if not on then
		return
	end
	Ziper.Conns.AimAssist = RunService.RenderStepped:Connect(function()
		local cam = Workspace.CurrentCamera
		local predicted = getPredictedMurdererPos()
		if not cam or not predicted then
			return
		end
		local desired = CFrame.lookAt(cam.CFrame.Position, predicted)
		cam.CFrame = cam.CFrame:Lerp(desired, Ziper.Config.AimSmoothness)
	end)
end

function Ziper.SetSnapOnShot(on: boolean)
	Ziper.State.SnapOnShot = on
	Ziper.Disc("SnapOnShot")
	if not on then
		return
	end
	local lastSnap = 0
	Ziper.Conns.SnapOnShot = RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if now - lastSnap < Ziper.Config.ShootCooldown then
			return
		end
		local gun = getEquippedGunTool()
		local cam = Workspace.CurrentCamera
		local myHrp = Ziper.GetHRP()
		local target = Ziper.GetMurderer()
		local tHrp = target and Ziper.GetHRP(target)
		if not gun or not cam or not myHrp or not tHrp then
			return
		end
		if (myHrp.Position - tHrp.Position).Magnitude > Ziper.Config.ShootRange then
			return
		end

		local aimPos = tHrp.Position + tHrp.AssemblyLinearVelocity * Ziper.Config.AimLead
		local oldCam = cam.CFrame
		lastSnap = now

		cam.CFrame = CFrame.lookAt(cam.CFrame.Position, aimPos)
		local remote = gun:FindFirstChildWhichIsA("RemoteEvent", true)
		if remote then
			pcall(function()
				remote:FireServer(aimPos, tHrp)
			end)
		else
			pcall(function()
				gun:Activate()
			end)
		end

		if Ziper.Config.SnapReturn then
			task.delay(Ziper.Config.SnapWindow, function()
				if Workspace.CurrentCamera and Ziper.State.SnapOnShot then
					Workspace.CurrentCamera.CFrame = oldCam
				end
			end)
		end
	end)
end

function Ziper.SetAutoShoot(on: boolean)
	Ziper.State.AutoShoot = on
	Ziper.Disc("AutoShoot")
	if not on then
		return
	end
	Ziper.Conns.AutoShoot = RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if now - Ziper.State.LastShot < Ziper.Config.ShootCooldown then
			return
		end
		local gun = getEquippedGunTool()
		local myHrp = Ziper.GetHRP()
		local target = Ziper.GetMurderer()
		local tHrp = target and Ziper.GetHRP(target)
		if not gun or not myHrp or not tHrp then
			return
		end
		if (myHrp.Position - tHrp.Position).Magnitude > Ziper.Config.ShootRange then
			return
		end
		local aimPos = tHrp.Position + tHrp.AssemblyLinearVelocity * Ziper.Config.AimLead
		local remote = gun:FindFirstChildWhichIsA("RemoteEvent", true)
		Ziper.State.LastShot = now
		if remote then
			pcall(function()
				remote:FireServer(aimPos, tHrp)
			end)
		else
			pcall(function()
				gun:Activate()
			end)
		end
	end)
end

function Ziper.SetKnifeAura(on: boolean)
	Ziper.State.KnifeAura = on
	Ziper.Disc("KnifeAura")
	if not on then
		return
	end
	Ziper.Conns.KnifeAura = RunService.Heartbeat:Connect(function()
		local char = LocalPlayer.Character
		local myHrp = Ziper.GetHRP()
		if not char or not myHrp then
			return
		end
		local knife = char:FindFirstChild("Knife") :: Tool?
		if not knife then
			return
		end
		for _, plr in ipairs(Players:GetPlayers()) do
			if Ziper.IsAlive(plr) then
				local tHrp = Ziper.GetHRP(plr)
				if tHrp and (myHrp.Position - tHrp.Position).Magnitude <= 12 then
					pcall(function()
						knife:Activate()
					end)
					break
				end
			end
		end
	end)
end

function Ziper.SetNoClip(on: boolean)
	Ziper.State.NoClip = on
	Ziper.Disc("NoClip")
	if not on then
		return
	end
	Ziper.Conns.NoClip = RunService.Stepped:Connect(function()
		local char = LocalPlayer.Character
		if not char then
			return
		end
		for _, part in ipairs(char:GetDescendants()) do
			if part:IsA("BasePart") then
				part.CanCollide = false
			end
		end
	end)
end

local function clearFly()
	Ziper.Disc("Fly")
	if flyBV then
		flyBV:Destroy()
		flyBV = nil
	end
	if flyBG then
		flyBG:Destroy()
		flyBG = nil
	end
end

function Ziper.SetFly(on: boolean)
	Ziper.State.Fly = on
	clearFly()
	if not on then
		return
	end
	local hrp = Ziper.GetHRP()
	local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
	if not hrp or not hum then
		return
	end
	local bv = Instance.new("BodyVelocity")
	bv.MaxForce = Vector3.one * 1e5
	bv.Parent = hrp
	flyBV = bv

	local bg = Instance.new("BodyGyro")
	bg.MaxTorque = Vector3.one * 1e5
	bg.P = 1e4
	bg.CFrame = hrp.CFrame
	bg.Parent = hrp
	flyBG = bg

	Ziper.Conns.Fly = RunService.RenderStepped:Connect(function()
		local cam = Workspace.CurrentCamera
		if not cam or not flyBV or not flyBG then
			return
		end
		flyBV.Velocity = hum.MoveDirection * Ziper.Config.FlySpeed
		flyBG.CFrame = CFrame.lookAt(hrp.Position, hrp.Position + cam.CFrame.LookVector)
	end)
end

function Ziper.SetAntiAFK(on: boolean)
	Ziper.State.AntiAFK = on
	Ziper.Disc("AntiAFK")
	if not on then
		return
	end
	Ziper.Conns.AntiAFK = LocalPlayer.Idled:Connect(function()
		VirtualUser:CaptureController()
		VirtualUser:ClickButton2(Vector2.zero)
	end)
end

function Ziper.ServerHop()
	local cursor = ""
	for _ = 1, 5 do
		local url = string.format(
			"https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100%s",
			game.PlaceId,
			cursor ~= "" and ("&cursor=" .. cursor) or ""
		)
		local ok, raw = pcall(function()
			return game:HttpGet(url)
		end)
		if not ok then
			break
		end
		local decoded = HttpService:JSONDecode(raw)
		for _, srv in ipairs(decoded.data or {}) do
			if srv.playing < srv.maxPlayers and srv.id ~= game.JobId then
				TeleportService:TeleportToPlaceInstance(game.PlaceId, srv.id, LocalPlayer)
				return
			end
		end
		cursor = decoded.nextPageCursor or ""
		if cursor == "" then
			break
		end
	end
end
--!strict
local Players = game:GetService("Players")
local TeleportService = game:GetService("TeleportService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer
local Ziper = _G.ZiperEngine

local FULL_SIZE = UDim2.fromOffset(490, 320)
local CLOSED_SIZE = UDim2.fromOffset(0, 0)

local gui = Instance.new("ScreenGui")
gui.Name = "Ziper"
gui.ResetOnSpawn = false
gui.Parent = LocalPlayer:WaitForChild("PlayerGui")

local main = Instance.new("Frame")
main.Size = FULL_SIZE
main.Position = UDim2.new(0.5, -245, 0.5, -160)
main.BackgroundColor3 = Color3.fromRGB(20, 20, 23)
main.BackgroundTransparency = 0.12
main.BorderSizePixel = 0
main.Parent = gui
Instance.new("UICorner", main).CornerRadius = UDim.new(0, 10)

local border = Instance.new("UIStroke", main)
border.Color = Color3.fromRGB(190, 190, 200)
border.Transparency = 0.65
border.Thickness = 1

local uiScale = Instance.new("UIScale", main)
uiScale.Scale = 0.25

do
	local dragging = false
	local dragStart: Vector2? = nil
	local startPos: UDim2? = nil
	main.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = main.Position
		end
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject)
		if dragging and dragStart and startPos then
			if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
				local delta = input.Position - dragStart
				main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
			end
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
end

local toggleBtn = Instance.new("TextButton")
toggleBtn.Name = "ZiperToggle"
toggleBtn.Size = UDim2.fromOffset(86, 34)
toggleBtn.Position = UDim2.new(0, 14, 0.5, -17)
toggleBtn.BackgroundColor3 = Color3.fromRGB(24, 24, 28)
toggleBtn.BackgroundTransparency = 0.1
toggleBtn.BorderSizePixel = 0
toggleBtn.AutoButtonColor = false
toggleBtn.Text = "ZIPER"
toggleBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
toggleBtn.Font = Enum.Font.GothamBlack
toggleBtn.TextSize = 12
toggleBtn.Parent = gui
Instance.new("UICorner", toggleBtn).CornerRadius = UDim.new(0, 8)

local toggleStroke = Instance.new("UIStroke", toggleBtn)
toggleStroke.Color = Color3.fromRGB(190, 190, 200)
toggleStroke.Transparency = 0.65
toggleStroke.Thickness = 1

local isOpen = true
local isAnimating = false
local activeTween: Tween? = nil

local function setMenuOpen(open: boolean)
	if isAnimating and activeTween then
		activeTween:Cancel()
	end
	isOpen = open
	isAnimating = true

	if open then
		main.Visible = true
		main.Size = FULL_SIZE
		main.BackgroundTransparency = 0.65
		border.Transparency = 0.9
		uiScale.Scale = 0.25

		local tScale = TweenService:Create(uiScale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		local tBg = TweenService:Create(main, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 0.12 })
		local tStroke = TweenService:Create(border, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Transparency = 0.65 })
		activeTween = tScale
		tScale:Play()
		tBg:Play()
		tStroke:Play()
		tScale.Completed:Connect(function()
			if isOpen then
				isAnimating = false
			end
		end)
	else
		local tScale = TweenService:Create(uiScale, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.25 })
		local tBg = TweenService:Create(main, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { BackgroundTransparency = 1 })
		local tStroke = TweenService:Create(border, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 1 })
		activeTween = tScale
		tScale:Play()
		tBg:Play()
		tStroke:Play()
		tScale.Completed:Connect(function()
			if not isOpen then
				main.Visible = false
				main.Size = CLOSED_SIZE
				isAnimating = false
			end
		end)
	end
end

do
	local dragging = false
	local dragStart: Vector2? = nil
	local startPos: UDim2? = nil
	local moved = false

	toggleBtn.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			moved = false
			dragStart = input.Position
			startPos = toggleBtn.Position
		end
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject)
		if dragging and dragStart and startPos then
			if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
				local delta = input.Position - dragStart
				if delta.Magnitude > 6 then
					moved = true
				end
				toggleBtn.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
			end
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
	toggleBtn.MouseButton1Click:Connect(function()
		if not moved then
			setMenuOpen(not isOpen)
		end
	end)
	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if not gameProcessed and input.KeyCode == Enum.KeyCode.RightControl then
			setMenuOpen(not isOpen)
		end
	end)
end

local title = Instance.new("TextLabel")
title.Size = UDim2.fromOffset(200, 55)
title.Position = UDim2.fromOffset(20, 5)
title.BackgroundTransparency = 1
title.Text = "ZIPER"
title.TextColor3 = Color3.fromRGB(255, 255, 255)
title.TextSize = 30
title.Font = Enum.Font.GothamBlack
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = main

local titleStroke = Instance.new("UIStroke", title)
titleStroke.Color = Color3.fromRGB(255, 255, 255)
titleStroke.Thickness = 0.6
titleStroke.Transparency = 0.4

local subtitle = Instance.new("TextLabel")
subtitle.Size = UDim2.fromOffset(200, 20)
subtitle.Position = UDim2.fromOffset(22, 48)
subtitle.BackgroundTransparency = 1
subtitle.Text = "PREMIUM INTERFACE"
subtitle.TextColor3 = Color3.fromRGB(125, 125, 135)
subtitle.TextSize = 9
subtitle.Font = Enum.Font.GothamMedium
subtitle.TextXAlignment = Enum.TextXAlignment.Left
subtitle.Parent = main

local line = Instance.new("Frame")
line.Size = UDim2.new(1, -30, 0, 1)
line.Position = UDim2.fromOffset(15, 75)
line.BackgroundColor3 = Color3.fromRGB(100, 100, 110)
line.BackgroundTransparency = 0.65
line.BorderSizePixel = 0
line.Parent = main

local sidebar = Instance.new("Frame")
sidebar.Size = UDim2.fromOffset(125, 225)
sidebar.Position = UDim2.fromOffset(12, 87)
sidebar.BackgroundColor3 = Color3.fromRGB(27, 27, 31)
sidebar.BackgroundTransparency = 0.15
sidebar.BorderSizePixel = 0
sidebar.Parent = main
Instance.new("UICorner", sidebar).CornerRadius = UDim.new(0, 7)

local content = Instance.new("Frame")
content.Size = UDim2.fromOffset(325, 225)
content.Position = UDim2.fromOffset(150, 87)
content.BackgroundTransparency = 1
content.Parent = main

local heading = Instance.new("TextLabel")
heading.Size = UDim2.new(1, 0, 0, 32)
heading.BackgroundTransparency = 1
heading.Text = "Welcome to Ziper"
heading.TextColor3 = Color3.fromRGB(245, 245, 250)
heading.Font = Enum.Font.GothamBold
heading.TextSize = 20
heading.TextXAlignment = Enum.TextXAlignment.Left
heading.Parent = content

local desc = Instance.new("TextLabel")
desc.Size = UDim2.new(1, 0, 0, 22)
desc.Position = UDim2.fromOffset(0, 30)
desc.BackgroundTransparency = 1
desc.Text = "A clean and minimal experience."
desc.TextColor3 = Color3.fromRGB(135, 135, 145)
desc.Font = Enum.Font.GothamMedium
desc.TextSize = 11
desc.TextXAlignment = Enum.TextXAlignment.Left
desc.Parent = content

local pages: { [string]: ScrollingFrame } = {}
local tabButtons: { [string]: TextButton } = {}

local function createPage(name: string): ScrollingFrame
	local sf = Instance.new("ScrollingFrame")
	sf.Name = name
	sf.Size = UDim2.new(1, -5, 1, -60)
	sf.Position = UDim2.fromOffset(0, 60)
	sf.BackgroundTransparency = 1
	sf.BorderSizePixel = 0
	sf.ScrollBarThickness = 3
	sf.CanvasSize = UDim2.fromOffset(0, 0)
	sf.AutomaticCanvasSize = Enum.AutomaticSize.Y
	sf.Visible = false
	sf.Parent = content
	local layout = Instance.new("UIListLayout", sf)
	layout.Padding = UDim.new(0, 7)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	return sf
end

local function makeToggle(parent: ScrollingFrame, text: string, default: boolean, onToggle: (boolean) -> ())
	local state = default
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, -4, 0, 38)
	btn.BackgroundColor3 = Color3.fromRGB(32, 32, 37)
	btn.BackgroundTransparency = 0.1
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = false
	btn.Font = Enum.Font.GothamMedium
	btn.TextSize = 11
	btn.TextXAlignment = Enum.TextXAlignment.Left
	btn.Parent = parent
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)
	local function refresh()
		btn.Text = string.format("   %s   [%s]", text, state and "ON" or "OFF")
		btn.TextColor3 = state and Color3.fromRGB(120, 235, 165) or Color3.fromRGB(210, 210, 220)
	end
	refresh()
	btn.MouseButton1Click:Connect(function()
		state = not state
		refresh()
		onToggle(state)
	end)
end

local function makeAction(parent: ScrollingFrame, text: string, onClick: () -> ())
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, -4, 0, 38)
	btn.BackgroundColor3 = Color3.fromRGB(38, 38, 45)
	btn.BackgroundTransparency = 0.1
	btn.BorderSizePixel = 0
	btn.Font = Enum.Font.GothamBold
	btn.Text = "   " .. text
	btn.TextColor3 = Color3.fromRGB(240, 240, 248)
	btn.TextSize = 11
	btn.TextXAlignment = Enum.TextXAlignment.Left
	btn.Parent = parent
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)
	btn.MouseButton1Click:Connect(onClick)
end

local function makeInfoBox(parent: ScrollingFrame, text: string): TextLabel
	local box = Instance.new("Frame")
	box.Size = UDim2.new(1, -4, 0, 42)
	box.BackgroundColor3 = Color3.fromRGB(32, 32, 37)
	box.BackgroundTransparency = 0.1
	box.BorderSizePixel = 0
	box.Parent = parent
	Instance.new("UICorner", box).CornerRadius = UDim.new(0, 6)
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -20, 1, 0)
	lbl.Position = UDim2.fromOffset(12, 0)
	lbl.BackgroundTransparency = 1
	lbl.Text = text
	lbl.TextColor3 = Color3.fromRGB(210, 210, 220)
	lbl.Font = Enum.Font.GothamMedium
	lbl.TextSize = 11
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Parent = box
	return lbl
end

local tabs = { "HOME", "VISUAL", "MISC", "SETTINGS", "ABOUT" }
local pageMeta: { [string]: { Title: string, Desc: string } } = {
	HOME = { Title = "Welcome to Ziper", Desc = "MM2 status & quick controls." },
	VISUAL = { Title = "Visuals", Desc = "ESP, gun highlight, marker & fog." },
	MISC = { Title = "Combat & Farm", Desc = "Snap-on-shot, aim, coins & aura." },
	SETTINGS = { Title = "Session & Movement", Desc = "NoClip, Fly, Anti-AFK & server tools." },
	ABOUT = { Title = "About Ziper", Desc = "Custom mobile/PC MM2 interface." },
}

for _, name in ipairs(tabs) do
	pages[name] = createPage(name)
end

local function switchTab(name: string)
	for k, sf in pairs(pages) do
		sf.Visible = (k == name)
	end
	for k, btn in pairs(tabButtons) do
		local active = (k == name)
		btn.BackgroundTransparency = active and 0 or 1
		btn.TextColor3 = active and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(145, 145, 155)
	end
	local meta = pageMeta[name]
	if meta then
		heading.Text = meta.Title
		desc.Text = meta.Desc
	end
end

for i, name in ipairs(tabs) do
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, -12, 0, 35)
	btn.Position = UDim2.fromOffset(6, 8 + (i - 1) * 41)
	btn.BackgroundColor3 = Color3.fromRGB(45, 45, 51)
	btn.BackgroundTransparency = i == 1 and 0 or 1
	btn.Text = "   " .. name
	btn.TextColor3 = i == 1 and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(145, 145, 155)
	btn.TextSize = 11
	btn.Font = Enum.Font.GothamBold
	btn.TextXAlignment = Enum.TextXAlignment.Left
	btn.AutoButtonColor = false
	btn.Parent = sidebar
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 5)
	tabButtons[name] = btn
	btn.MouseButton1Click:Connect(function()
		switchTab(name)
	end)
end

local statusLbl = makeInfoBox(pages.HOME, "Murderer: --  |  Sheriff: --")
local gunLbl = makeInfoBox(pages.HOME, "Gun Drop: Checking...")
makeAction(pages.HOME, "Grab Gun Drop", function()
	Ziper.GrabGunDrop()
end)

task.spawn(function()
	while gui.Parent do
		local roles = Ziper.DetectRoles()
		local m, s = "None", "None"
		for plrName, r in pairs(roles) do
			if r == "Murderer" then m = plrName end
			if r == "Sheriff" then s = plrName end
		end
		statusLbl.Text = string.format("Murderer: %s  |  Sheriff: %s", m, s)
		gunLbl.Text = "Gun Drop: " .. (Ziper.FindGunDrop() and "Available" or "None")
		task.wait(1)
	end
end)

makeToggle(pages.VISUAL, "Role ESP", false, Ziper.SetRoleESP)
makeToggle(pages.VISUAL, "Gun Drop ESP", false, Ziper.SetGunESP)
makeToggle(pages.VISUAL, "Predict Marker", false, Ziper.SetPredictMarker)
makeToggle(pages.VISUAL, "Fog Preset", false, Ziper.SetFog)

makeToggle(pages.MISC, "Snap on Shot", false, Ziper.SetSnapOnShot)
makeToggle(pages.MISC, "Snap Return Cam", false, Ziper.SetSnapReturn)
makeToggle(pages.MISC, "Auto Shoot (Sheriff)", false, Ziper.SetAutoShoot)
makeToggle(pages.MISC, "Aim Assist", false, Ziper.SetAimAssist)
makeToggle(pages.MISC, "Coin Auto-Farm", false, Ziper.SetCoinFarm)
makeToggle(pages.MISC, "Knife Aura", false, Ziper.SetKnifeAura)

makeToggle(pages.SETTINGS, "NoClip", false, Ziper.SetNoClip)
makeToggle(pages.SETTINGS, "Fly", false, Ziper.SetFly)
makeToggle(pages.SETTINGS, "Anti-AFK", false, Ziper.SetAntiAFK)
makeAction(pages.SETTINGS, "Rejoin Server", function()
	TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer)
end)
makeAction(pages.SETTINGS, "Server Hop", Ziper.ServerHop)

makeInfoBox(pages.ABOUT, "ZIPER  /  Mobile + PC MM2 Hub")
makeInfoBox(pages.ABOUT, "Executor: Delta / Luau")
makeInfoBox(pages.ABOUT, "Test on alt before main.")

switchTab("HOME")
setMenuOpen(true)
