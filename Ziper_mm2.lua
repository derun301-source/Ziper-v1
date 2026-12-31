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
		AimSmoothness = 0.14,
		AimLead = 0.08,
		ShootCooldown = 0.32,
		ShootRange = 200,
		SnapWindow = 0.05,
		SnapReturn = false,
		WalkSpeed = 24,
		FlySpeed = 42,
	},
	State = {
		RoleESP = false,
		GunESP = false,
		PredictMarker = false,
		AutoGrab = false,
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

Ziper.State.AutoGrab = Ziper.State.AutoGrab or false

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
	for _, obj in ipairs(Workspace:GetDescendants()) do
		if obj:IsA("BasePart") and (obj.Name == "GunDrop" or string.find(string.lower(obj.Name), "gundrop", 1, true)) then
			return obj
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

local function hasGunInInventory(): boolean
	for _, container in ipairs({ LocalPlayer:FindFirstChildOfClass("Backpack"), LocalPlayer.Character }) do
		if container then
			for _, item in ipairs(container:GetChildren()) do
				if item:IsA("Tool") then
					local n = string.lower(item.Name)
					if string.find(n, "gun", 1, true) or string.find(n, "revolver", 1, true) then
						return true
					end
				end
			end
		end
	end
	return false
end

function Ziper.GrabGunDrop(): boolean
	local gun = Ziper.FindGunDrop()
	local hrp = Ziper.GetHRP()
	if not gun or not hrp then
		return false
	end

	if firetouchinterest then
		pcall(function()
			firetouchinterest(hrp, gun, 0)
			task.wait(0.03)
			firetouchinterest(hrp, gun, 1)
		end)
	end

	local prev = hrp.CFrame
	local deadline = os.clock() + 0.8
	while os.clock() < deadline and gun.Parent do
		hrp.CFrame = gun.CFrame + Vector3.new(0, 1.5, 0)
		if hasGunInInventory() then
			break
		end
		task.wait(0.05)
	end
	if hrp.Parent and not hasGunInInventory() then
		hrp.CFrame = prev
	end
	return hasGunInInventory()
end

function Ziper.SetAutoGrab(on: boolean)
	Ziper.State.AutoGrab = on
	Ziper.Disc("AutoGrab")
	if not on then
		return
	end

	local acc = 0
	local busy = false
	Ziper.Conns.AutoGrab = RunService.Heartbeat:Connect(function(dt: number)
		if busy or not Ziper.State.AutoGrab then
			return
		end
		acc += dt
		if acc < 0.25 then
			return
		end
		acc = 0

		if hasGunInInventory() then
			return
		end
		local gun = Ziper.FindGunDrop()
		local hrp = Ziper.GetHRP()
		if not gun or not hrp then
			return
		end

		busy = true
		task.spawn(function()
			pcall(function()
				Ziper.GrabGunDrop()
			end)
			task.wait(0.35)
			busy = false
		end)
	end)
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

Ziper.Config.SnapWindow = Ziper.Config.SnapWindow or 0.05
Ziper.Config.SnapReturn = Ziper.Config.SnapReturn == nil and false or Ziper.Config.SnapReturn
Ziper.State.SnapOnShot = Ziper.State.SnapOnShot or false
Ziper.State.SnapReturn = Ziper.State.SnapReturn or false
Ziper.State.PredictMarker = Ziper.State.PredictMarker or false

local flyVel: LinearVelocity? = nil
local flyAlign: AlignOrientation? = nil
local flyAtt: Attachment? = nil
local flyConn: RBXScriptConnection? = nil
local predictPart: Part? = nil

local function getEquippedGunTool(): Tool?
	local char = LocalPlayer.Character
	if not char then
		return nil
	end
	for _, child in ipairs(char:GetChildren()) do
		if child:IsA("Tool") then
			local n = string.lower(child.Name)
			if string.find(n, "gun", 1, true) or string.find(n, "revolver", 1, true) then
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
	local vel = hrp.AssemblyLinearVelocity
	local clampedVel = Vector3.new(
		math.clamp(vel.X, -35, 35),
		math.clamp(vel.Y, -15, 15),
		math.clamp(vel.Z, -35, 35)
	)
	return hrp.Position + clampedVel * math.clamp(Ziper.Config.AimLead or 0.08, 0, 0.16)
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
		local alpha = math.clamp(Ziper.Config.AimSmoothness or 0.14, 0.04, 0.35)
		cam.CFrame = cam.CFrame:Lerp(desired, alpha)
	end)
end

function Ziper.SetSnapOnShot(on: boolean)
	Ziper.State.SnapOnShot = on
	Ziper.Disc("SnapOnShot")
	if not on then
		return
	end
	local lastShot = 0
	Ziper.Conns.SnapOnShot = RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if now - lastShot < (Ziper.Config.ShootCooldown or 0.32) then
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
		if (myHrp.Position - tHrp.Position).Magnitude > (Ziper.Config.ShootRange or 200) then
			return
		end
		local aimPos = getPredictedMurdererPos() or tHrp.Position
		lastShot = now
		local oldCam = cam.CFrame
		cam.CFrame = CFrame.lookAt(cam.CFrame.Position, aimPos)
		pcall(function()
			gun:Activate()
		end)
		if Ziper.Config.SnapReturn then
			task.delay(Ziper.Config.SnapWindow or 0.05, function()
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
	local lastShot = 0
	Ziper.Conns.AutoShoot = RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if now - lastShot < (Ziper.Config.ShootCooldown or 0.32) then
			return
		end
		local gun = getEquippedGunTool()
		local myHrp = Ziper.GetHRP()
		local target = Ziper.GetMurderer()
		local tHrp = target and Ziper.GetHRP(target)
		if not gun or not myHrp or not tHrp then
			return
		end
		if (myHrp.Position - tHrp.Position).Magnitude > (Ziper.Config.ShootRange or 200) then
			return
		end
		lastShot = now
		pcall(function()
			gun:Activate()
		end)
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
	if flyConn then
		flyConn:Disconnect()
		flyConn = nil
	end
	if flyVel then flyVel:Destroy() flyVel = nil end
	if flyAlign then flyAlign:Destroy() flyAlign = nil end
	if flyAtt then flyAtt:Destroy() flyAtt = nil end
end

function Ziper.SetFly(on: boolean)
	Ziper.State.Fly = on
	clearFly()
	local char = LocalPlayer.Character
	local hrp = Ziper.GetHRP()
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not on then
		if hum then
			hum.PlatformStand = false
		end
		return
	end
	if not hrp or not hum then
		return
	end

	hum.PlatformStand = true
	local att = Instance.new("Attachment")
	att.Name = "ZiperFlyAtt"
	att.Parent = hrp
	flyAtt = att

	local lv = Instance.new("LinearVelocity")
	lv.Attachment0 = att
	lv.MaxForce = math.huge
	lv.VectorVelocity = Vector3.zero
	lv.Parent = hrp
	flyVel = lv

	local ao = Instance.new("AlignOrientation")
	ao.Attachment0 = att
	ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
	ao.MaxTorque = math.huge
	ao.Responsiveness = 25
	ao.Parent = hrp
	flyAlign = ao

	flyConn = RunService.RenderStepped:Connect(function()
		local cam = Workspace.CurrentCamera
		if not cam or not flyVel or not flyAlign or not hrp.Parent then
			return
		end
		local move = hum.MoveDirection
		local flatLook = Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
		if flatLook.Magnitude > 0.001 then
			flatLook = flatLook.Unit
		end
		local right = Vector3.new(cam.CFrame.RightVector.X, 0, cam.CFrame.RightVector.Z)
		if right.Magnitude > 0.001 then
			right = right.Unit
		end

		local dir = Vector3.zero
		if move.Magnitude >= 0.05 then
			dir = (cam.CFrame.LookVector * move.Z + cam.CFrame.RightVector * move.X)
			if dir.Magnitude > 0.001 then
				dir = dir.Unit
			end
		end

		flyVel.VectorVelocity = dir * (Ziper.Config.FlySpeed or 42)
		flyAlign.CFrame = CFrame.lookAt(hrp.Position, hrp.Position + flatLook)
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
-- Ziper GUI (connected to _G.ZiperEngine)
local Players = game:GetService("Players")
local TeleportService = game:GetService("TeleportService")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer
local playerGui = LocalPlayer:WaitForChild("PlayerGui")
local Ziper = _G.ZiperEngine

local WHITE = Color3.new(1, 1, 1)
local BG = Color3.fromRGB(65, 65, 72)
local PANEL = Color3.fromRGB(115, 115, 125)
local TITLE_FONT = Enum.Font.Michroma

local function make(class, props, parent)
	local obj = Instance.new(class)
	for k, v in pairs(props) do
		obj[k] = v
	end
	obj.Parent = parent
	return obj
end

local function round(obj, r)
	make("UICorner", { CornerRadius = UDim.new(0, r) }, obj)
end

local function stroke(obj, thickness, transparency)
	return make("UIStroke", {
		Color = WHITE,
		Thickness = thickness,
		Transparency = transparency,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, obj)
end

local function glow(obj, radius)
	stroke(obj, 1.5, 0.15)
	for _, g in ipairs({ { 4, 0.8 }, { 8, 0.9 }, { 13, 0.95 } }) do
		local layer = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, obj)
		round(layer, radius)
		stroke(layer, g[1], g[2])
	end
end

local function button(parent, text, height)
	local b = make("TextButton", {
		Size = UDim2.new(1, 0, 0, height),
		BackgroundColor3 = PANEL,
		BackgroundTransparency = 0.5,
		Text = text,
		Font = Enum.Font.GothamMedium,
		TextSize = 13,
		TextColor3 = WHITE,
		AutoButtonColor = false,
	}, parent)
	round(b, 10)
	return b
end

local function list(parent)
	make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, parent)
end

---------------- ОКНО ----------------
local gui = make("ScreenGui", {
	Name = "Ziper",
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, playerGui)

local main = make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(420, 270),
	Active = true,
	BackgroundColor3 = BG,
	BackgroundTransparency = 0.25,
}, gui)
round(main, 16)
glow(main, 16)
local scale = make("UIScale", {}, main)

local top = make("Frame", { Size = UDim2.new(1, 0, 0, 48), BackgroundTransparency = 1, Active = true }, main)

local title = make("TextLabel", {
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Text = "Ziper",
	Font = TITLE_FONT,
	TextSize = 24,
	TextColor3 = WHITE,
}, top)
make("UIStroke", { Color = WHITE, Thickness = 2, Transparency = 0.75 }, title)

make("Frame", {
	Position = UDim2.new(0, 16, 1, -1),
	Size = UDim2.new(1, -32, 0, 1),
	BackgroundColor3 = WHITE,
	BackgroundTransparency = 0.5,
	BorderSizePixel = 0,
}, top)

local close = button(top, "×", 30)
close.AnchorPoint = Vector2.new(1, 0.5)
close.Position = UDim2.new(1, -10, 0.5, 0)
close.Size = UDim2.fromOffset(30, 30)
close.TextSize = 22

---------------- ВКЛАДКИ ----------------
local sidebar = make("Frame", {
	Position = UDim2.fromOffset(12, 60),
	Size = UDim2.new(0, 110, 1, -72),
	BackgroundTransparency = 1,
}, main)
list(sidebar)

local tabs = {}

local function addTab(name)
	local tab = button(sidebar, name, 34)
	local line = stroke(tab, 1, 1)
	local page = make("ScrollingFrame", {
		Position = UDim2.fromOffset(132, 58),
		Size = UDim2.new(1, -142, 1, -68),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 3,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Visible = false,
	}, main)
	list(page)
	make("UIPadding", {
		PaddingTop = UDim.new(0, 2),
		PaddingBottom = UDim.new(0, 2),
		PaddingLeft = UDim.new(0, 2),
		PaddingRight = UDim.new(0, 6),
	}, page)

	local function show()
		for _, t in ipairs(tabs) do
			t.page.Visible = false
			t.line.Transparency = 1
		end
		page.Visible = true
		line.Transparency = 0.2
	end
	tab.Activated:Connect(show)
	table.insert(tabs, { page = page, line = line })
	if #tabs == 1 then
		show()
	end
	return page
end

local function addToggle(page, text, callback)
	local row = button(page, "   " .. text, 38)
	row.TextXAlignment = Enum.TextXAlignment.Left

	local track = make("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(40, 20),
		BackgroundColor3 = BG,
	}, row)
	round(track, 10)
	local knob = make("Frame", {
		Position = UDim2.fromOffset(2, 2),
		Size = UDim2.fromOffset(16, 16),
		BackgroundColor3 = WHITE,
	}, track)
	round(knob, 8)

	local on = false
	row.Activated:Connect(function()
		on = not on
		local info = TweenInfo.new(0.15)
		TweenService:Create(knob, info, {
			Position = UDim2.fromOffset(on and 22 or 2, 2),
			BackgroundColor3 = on and BG or WHITE,
		}):Play()
		TweenService:Create(track, info, { BackgroundColor3 = on and WHITE or BG }):Play()
		if callback then
			callback(on)
		end
	end)
end

local function addAction(page, text, callback)
	local row = button(page, text, 36)
	row.Font = Enum.Font.GothamBold
	row.Activated:Connect(function()
		if callback then
			callback()
		end
	end)
end

---------------- ФУНКЦИИ ZIPER ----------------
local mainTab = addTab("Главная")
local visualTab = addTab("Визуал")
local combatTab = addTab("Бой")
local playerTab = addTab("Игрок")
local settingsTab = addTab("Настройки")

-- Главная
local statusRow = button(mainTab, "Murderer: --  |  Sheriff: --", 36)
statusRow.Active = false
local gunRow = button(mainTab, "Gun Drop: Checking...", 36)
gunRow.Active = false
addToggle(mainTab, "Auto Grab", Ziper.SetAutoGrab)
addAction(mainTab, "Grab Gun Drop", function()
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
		statusRow.Text = string.format("Murderer: %s  |  Sheriff: %s", m, s)
		gunRow.Text = "Gun Drop: " .. (Ziper.FindGunDrop() and "Available" or "None")
		task.wait(1)
	end
end)

-- Визуал
addToggle(visualTab, "Role ESP", Ziper.SetRoleESP)
addToggle(visualTab, "Gun Drop ESP", Ziper.SetGunESP)
addToggle(visualTab, "Predict Marker", Ziper.SetPredictMarker)
addToggle(visualTab, "Fog Preset", Ziper.SetFog)

-- Бой
addToggle(combatTab, "Snap on Shot", Ziper.SetSnapOnShot)
addToggle(combatTab, "Snap Return Cam", Ziper.SetSnapReturn)
addToggle(combatTab, "Auto Shoot", Ziper.SetAutoShoot)
addToggle(combatTab, "Aim Assist", Ziper.SetAimAssist)
addToggle(combatTab, "Coin Auto-Farm", Ziper.SetCoinFarm)
addToggle(combatTab, "Knife Aura", Ziper.SetKnifeAura)

-- Игрок
addToggle(playerTab, "NoClip", Ziper.SetNoClip)
addToggle(playerTab, "Fly", Ziper.SetFly)
addToggle(playerTab, "Anti-AFK", Ziper.SetAntiAFK)

-- Настройки
addToggle(settingsTab, "Прозрачнее", function(on)
	main.BackgroundTransparency = on and 0.5 or 0.25
end)
addAction(settingsTab, "Rejoin Server", function()
	TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer)
end)
addAction(settingsTab, "Server Hop", Ziper.ServerHop)

---------------- ОТКРЫТЬ / ЗАКРЫТЬ ----------------
local open = button(gui, "Z", 48)
open.Size = UDim2.fromOffset(48, 48)
open.Position = UDim2.new(0, 16, 0.5, -24)
open.BackgroundColor3 = BG
open.BackgroundTransparency = 0.25
open.Font = TITLE_FONT
open.TextSize = 20
glow(open, 10)

local activeScaleTween = nil

local function setOpen(state)
	if activeScaleTween then
		activeScaleTween:Cancel()
		activeScaleTween = nil
	end
	main.Visible = state
	open.Visible = not state
	if state then
		scale.Scale = 0.9
		activeScaleTween = TweenService:Create(scale, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Scale = 1 })
		activeScaleTween:Play()
	end
end

close.Activated:Connect(function() setOpen(false) end)
open.Activated:Connect(function() setOpen(true) end)
UIS.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == Enum.KeyCode.RightShift then
		setOpen(not main.Visible)
	end
end)
setOpen(true)

---------------- ПЕРЕТАСКИВАНИЕ (мышь и палец) ----------------
local dragging = false
local dragStart, startPos

top.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch then
		dragging = true
		dragStart = input.Position
		startPos = main.Position
	end
end)

UIS.InputChanged:Connect(function(input)
	if dragging and dragStart and startPos then
		if input.UserInputType == Enum.UserInputType.MouseMovement
			or input.UserInputType == Enum.UserInputType.Touch then
			local d = input.Position - dragStart
			main.Position = UDim2.new(
				startPos.X.Scale, startPos.X.Offset + d.X,
				startPos.Y.Scale, startPos.Y.Offset + d.Y
			)
		end
	end
end)

UIS.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch then
		dragging = false
	end
end)
