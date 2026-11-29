local run = function(func)
	func()
end
local cloneref = cloneref or function(obj)
	return obj
end

local playersService = cloneref(game:GetService('Players'))
local replicatedStorage = cloneref(game:GetService('ReplicatedStorage'))
local runService = cloneref(game:GetService('RunService'))
local inputService = cloneref(game:GetService('UserInputService'))
local tweenService = cloneref(game:GetService('TweenService'))
local httpService = cloneref(game:GetService('HttpService'))
local textChatService = cloneref(game:GetService('TextChatService'))
local collectionService = cloneref(game:GetService('CollectionService'))
local contextActionService = cloneref(game:GetService('ContextActionService'))
local guiService = cloneref(game:GetService('GuiService'))
local coreGui = cloneref(game:GetService('CoreGui'))
local starterGui = cloneref(game:GetService('StarterGui'))
local debrisService = cloneref(game:GetService('Debris'))

local gameCamera = workspace.CurrentCamera
local lplr = playersService.LocalPlayer

local vape = shared.vape
local entitylib = vape.Libraries.entity
local targetinfo = vape.Libraries.targetinfo
local sessioninfo = vape.Libraries.sessioninfo
local uipallet = vape.Libraries.uipallet
local tween = vape.Libraries.tween
local color = vape.Libraries.color
local whitelist = vape.Libraries.whitelist
local prediction = vape.Libraries.prediction
local getfontbounds = vape.Libraries.getfontbounds
local getvapeasset = vape.Libraries.getvapeasset

local ClientEvents = replicatedStorage:WaitForChild('ClientEvents', 10) or replicatedStorage:FindFirstChild('ClientEvents')
local ServerEvents = replicatedStorage:WaitForChild('ServerEvents', 10) or replicatedStorage:FindFirstChild('ServerEvents')
local Customization = replicatedStorage:WaitForChild('Customization', 10) or replicatedStorage:FindFirstChild('Customization')
local SkinSystem = replicatedStorage:WaitForChild('SkinSystem', 10) or replicatedStorage:FindFirstChild('SkinSystem')
local Bullet = replicatedStorage:WaitForChild('Bullet', 10) or replicatedStorage:FindFirstChild('Bullet')

local ClientModule
task.spawn(function()
	local success, mod = pcall(function()
		return require(replicatedStorage:WaitForChild('ClientModule', 5))
	end)
	if success then
		ClientModule = mod
	end
end)

local function getTool()
	local char = lplr.Character
	if not char then return nil end
	for _, tool in char:GetChildren() do
		if tool:IsA('Tool') and tool:GetAttribute('ToolType') then
			return tool
		end
	end
	return nil
end

local function isEnemy(plr)
	if not plr or plr == lplr then return false end
	if lplr.Team and plr.Team then
		return plr.Team ~= lplr.Team
	end
	return true
end

local function isAlive(plr, char)
	char = char or (plr and plr.Character)
	if not char then return false end
	local hum = char:FindFirstChildOfClass('Humanoid')
	return hum and hum.Health > 0
end

local function collection(tags, module, customadd, customremove)
	tags = typeof(tags) ~= 'table' and {tags} or tags
	local objs, connections = {}, {}

	for _, tag in tags do
		table.insert(connections, collectionService:GetInstanceAddedSignal(tag):Connect(function(v)
			if customadd then
				customadd(objs, v, tag)
				return
			end
			table.insert(objs, v)
		end))
		table.insert(connections, collectionService:GetInstanceRemovedSignal(tag):Connect(function(v)
			if customremove then
				customremove(objs, v, tag)
				return
			end
			v = table.find(objs, v)
			if v then
				table.remove(objs, v)
			end
		end))

		for _, v in collectionService:GetTagged(tag) do
			if customadd then
				customadd(objs, v, tag)
				continue
			end
			table.insert(objs, v)
		end
	end

	local cleanFunc = function(self)
		for _, v in connections do
			v:Disconnect()
		end
		table.clear(connections)
		table.clear(objs)
		table.clear(self)
	end
	if module then
		module:Clean(cleanFunc)
	end
	return objs, cleanFunc
end

for _, v in {'AutoClicker', 'TriggerBot', 'HitBoxes'} do
	vape:Remove(v)
end


run(function()
	local WeaponMods
	local NoRecoil
	local NoSpread
	local FastReload
	local FastReloadSlider
	local RapidFire
	local RateOfFireSlider
	local InstantCycle
	
	local origAttributes = {}
	
	local function saveOrig(tool, attr)
		if not origAttributes[tool] then
			origAttributes[tool] = {}
		end
		if origAttributes[tool][attr] == nil then
			origAttributes[tool][attr] = tool:GetAttribute(attr)
		end
	end
	
	local function applyModsToTool(tool)
		if not tool or not tool:IsA('Tool') then return end
	
		if NoRecoil.Enabled then
			saveOrig(tool, 'Recoil')
			tool:SetAttribute('Recoil', 0)
		end
	
		if NoSpread.Enabled then
			saveOrig(tool, 'SpreadDefault')
			tool:SetAttribute('SpreadDefault', 100000)
	
			local bloom = tool:FindFirstChild('Bloom')
			if bloom and bloom:IsA('NumberValue') then
				bloom.Value = 0
			end
		end
	
		if FastReload.Enabled then
			saveOrig(tool, 'ReloadTimeMultiplier')
			tool:SetAttribute('ReloadTimeMultiplier', FastReloadSlider.Value)
		end
	
		if RapidFire.Enabled then
			saveOrig(tool, 'rateOfFire')
			saveOrig(tool, 'FireDelay')
			tool:SetAttribute('rateOfFire', RateOfFireSlider.Value)
			tool:SetAttribute('FireDelay', 0.05)
		end
	
		if InstantCycle.Enabled then
			tool:SetAttribute('CanFire', true)
		end
	end
	
	local function restoreTool(tool)
		if not tool or not origAttributes[tool] then return end
		for attr, val in origAttributes[tool] do
			if val ~= nil then
				tool:SetAttribute(attr, val)
			end
		end
		origAttributes[tool] = nil
	end
	
	WeaponMods = vape.Categories.Combat:CreateModule({
		Name = 'WeaponMods',
		Function = function(callback)
			if callback then
				WeaponMods:Clean(runService.Heartbeat:Connect(function()
					local tool = getTool()
					if tool then
						applyModsToTool(tool)
					end
				end))
	
				local char = lplr.Character
				if char then
					for _, v in char:GetChildren() do
						if v:IsA('Tool') then
							applyModsToTool(v)
						end
					end
					WeaponMods:Clean(char.ChildAdded:Connect(function(child)
						if child:IsA('Tool') then
							task.wait(0.05)
							applyModsToTool(child)
						end
					end))
				end
	
				WeaponMods:Clean(lplr.CharacterAdded:Connect(function(newChar)
					task.wait(0.5)
					for _, v in newChar:GetChildren() do
						if v:IsA('Tool') then
							applyModsToTool(v)
						end
					end
					WeaponMods:Clean(newChar.ChildAdded:Connect(function(child)
						if child:IsA('Tool') then
							task.wait(0.05)
							applyModsToTool(child)
						end
					end))
				end))
			else
				local tool = getTool()
				if tool then
					restoreTool(tool)
				end
				table.clear(origAttributes)
			end
		end,
		Tooltip = 'Modify weapon attributes: no recoil, no spread, rapid fire, and fast reload.'
	})
	
	NoRecoil = WeaponMods:CreateToggle({
		Name = 'No Recoil',
		Default = true,
		Tooltip = 'Eliminates weapon recoil kick'
	})
	
	NoSpread = WeaponMods:CreateToggle({
		Name = 'No Spread',
		Default = true,
		Tooltip = 'Removes bullet spread and bloom for perfect accuracy'
	})
	
	FastReload = WeaponMods:CreateToggle({
		Name = 'Fast Reload',
		Default = true,
		Function = function(callback)
			if FastReloadSlider and FastReloadSlider.Object then
				FastReloadSlider.Object.Visible = callback
			end
		end
	})
	
	FastReloadSlider = WeaponMods:CreateSlider({
		Name = 'Reload Speed Mult',
		Min = 0.1,
		Max = 1,
		Default = 0.25,
		Decimal = 100,
		Darker = true,
		Visible = true,
		Suffix = function(val)
			return 'x'
		end
	})
	
	RapidFire = WeaponMods:CreateToggle({
		Name = 'Rapid Fire',
		Default = false,
		Function = function(callback)
			if RateOfFireSlider and RateOfFireSlider.Object then
				RateOfFireSlider.Object.Visible = callback
			end
		end,
		Tooltip = 'Increases rate of fire on weapons'
	})
	
	RateOfFireSlider = WeaponMods:CreateSlider({
		Name = 'Fire Rate (RPM)',
		Min = 300,
		Max = 1200,
		Default = 850,
		Darker = true,
		Visible = false,
		Suffix = function(val)
			return ' RPM'
		end
	})
	
	InstantCycle = WeaponMods:CreateToggle({
		Name = 'Instant Bolt Cycle',
		Default = true,
		Tooltip = 'Allows immediate firing without waiting for bolt cycling delays'
	})
	
end)

run(function()
	local AntiAim
	local Mode
	local Method
	local XMode
	local YMode
	local ZMode
	local Speed
	local Range
	local JitterSpeed
	local FakeAngle
	local FakeDelay
	
	local runService = game:GetService('RunService')
	local playersService = game:GetService('Players')
	local lplr = playersService.LocalPlayer
	local entitylib = vape and vape.Libraries and vape.Libraries.Entity or _G.entitylib
	
	local setLookRemote = ReplicatedStorage and ReplicatedStorage:FindFirstChild('SetLookAngles')
	
	local function getRoot()
		if entitylib and entitylib.character and entitylib.character.RootPart then
			return entitylib.character.RootPart
		end
		local char = lplr and lplr.Character
		if char then
			return char:FindFirstChild('HumanoidRootPart') or char:FindFirstChild('Torso')
		end
		return nil
	end
	
	local function getHumanoid()
		if entitylib and entitylib.character and entitylib.character.Humanoid then
			return entitylib.character.Humanoid
		end
		local char = lplr and lplr.Character
		if char then
			return char:FindFirstChildOfClass('Humanoid')
		end
		return nil
	end
	
	local function setRootCFrame(cf)
		local root = getRoot()
		if not root then return end
		local hum = getHumanoid()
		if hum then
			hum.AutoRotate = false
		end
		root.CFrame = cf
	end
	
	local function setAngularVelocity(vx, vy, vz)
		local root = getRoot()
		if not root then return end
		local orig = root.AssemblyAngularVelocity
		root.AssemblyAngularVelocity = Vector3.new(
			XMode.Enabled and vx or orig.X,
			YMode.Enabled and vy or orig.Y,
			ZMode.Enabled and vz or orig.Z
		)
	end
	
	local lastJitter = 0
	local fakeAngleActive = false
	
	AntiAim = vape.Categories.Blatant:CreateModule({
		Name = 'AntiAim',
		Function = function(callback)
			if callback then
				AntiAim:Clean(runService.PreSimulation:Connect(function()
					if not entitylib or not entitylib.isAlive then return end
	
					local root = getRoot()
					if not root then return end
	
					local now = os.clock()
	
					if Mode.Value == 'Spin' then
						if Method.Value == 'CFrame' then
							local hum = getHumanoid()
							if hum and hum.Sit then return end
							local val = math.rad((now * (20 * Speed.Value)) % 360)
							local x, y, z = root.CFrame:ToOrientation()
							root.CFrame = CFrame.new(root.Position) *
								CFrame.Angles(XMode.Enabled and val or x,
												YMode.Enabled and val or y,
												ZMode.Enabled and val or z)
						elseif Method.Value == 'RotVelocity' then
							if getHumanoid() and getHumanoid().Sit then return end
							setAngularVelocity(Speed.Value, Speed.Value, Speed.Value)
						end
	
					elseif Mode.Value == 'Jitter' then
						if now - lastJitter >= (1 / math.max(JitterSpeed.Value, 1)) then
							lastJitter = now
							local angX = math.rad(math.random(-Range.Value, Range.Value))
							local angY = math.rad(math.random(-Range.Value, Range.Value))
							local angZ = math.rad(math.random(-Range.Value, Range.Value))
							root.CFrame = CFrame.new(root.Position) *
								CFrame.Angles(XMode.Enabled and angX or 0,
											YMode.Enabled and angY or 0,
											ZMode.Enabled and angZ or 0)
						end
	
					elseif Mode.Value == 'LookAngles' then
						if setLookRemote and setLookRemote:IsA('RemoteEvent') then
							local pitch = math.rad(math.random(-80, 80))
							local yaw = math.rad(math.random(-180, 180))
							local roll = math.rad(math.random(-180, 180))
							pcall(function()
								setLookRemote:FireServer(pitch, yaw, roll)
							end)
						end
	
					elseif Mode.Value == 'FakeAngle' then
						if now - (fakeAngleActive and 0 or 0) >= (1 / math.max(FakeDelay.Value, 1)) then
							fakeAngleActive = not fakeAngleActive
							local angY = fakeAngleActive and math.rad(FakeAngle.Value) or 0
							root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, angY, 0)
						end
					end
				end))
			else
				local root = getRoot()
				if root then
					local hum = getHumanoid()
					if hum then
						hum.AutoRotate = true
					end
				end
				fakeAngleActive = false
			end
		end,
		Tooltip = 'Disrupts your character aim angles to confuse enemy aim assist.'
	})
	
	Mode = AntiAim:CreateDropdown({
		Name = 'Mode',
		List = {'Spin', 'Jitter', 'LookAngles', 'FakeAngle'},
		Tooltip = 'Spin - Rotates your character continuously\nJitter - Randomly snaps angles\nLookAngles - Manipulates server look angles\nFakeAngle - Alternates between real and fake yaw'
	})
	
	Method = AntiAim:CreateDropdown({
		Name = 'Spin Method',
		List = {'CFrame', 'RotVelocity'},
		Tooltip = 'CFrame - Directly sets character orientation\nRotVelocity - Sets physics angular velocity'
	})
	
	XMode = AntiAim:CreateToggle({
		Name = 'Spin X',
		Default = false
	})
	
	YMode = AntiAim:CreateToggle({
		Name = 'Spin Y',
		Default = true
	})
	
	ZMode = AntiAim:CreateToggle({
		Name = 'Spin Z',
		Default = false
	})
	
	Speed = AntiAim:CreateSlider({
		Name = 'Spin Speed',
		Min = 1,
		Max = 100,
		Default = 40
	})
	
	Range = AntiAim:CreateSlider({
		Name = 'Jitter Range',
		Min = 1,
		Max = 180,
		Default = 90,
		Suffix = function(val)
			return val == 1 and '°' or '°'
		end
	})
	
	JitterSpeed = AntiAim:CreateSlider({
		Name = 'Jitter Rate',
		Min = 1,
		Max = 60,
		Default = 20,
		Suffix = function(val)
			return val == 1 and 'hz' or 'hz'
		end
	})
	
	FakeAngle = AntiAim:CreateSlider({
		Name = 'Fake Yaw',
		Min = 1,
		Max = 360,
		Default = 90,
		Suffix = function(val)
			return val == 1 and '°' or '°'
		end
	})
	
	FakeDelay = AntiAim:CreateSlider({
		Name = 'Fake Delay',
		Min = 1,
		Max = 60,
		Default = 20,
		Suffix = function(val)
			return val == 1 and 'hz' or 'hz'
		end
	})
	
	-- Visibility toggles based on mode
	local function updateVisibility()
		local isSpin = Mode.Value == 'Spin'
		local isJitter = Mode.Value == 'Jitter'
		local isFake = Mode.Value == 'FakeAngle'
	
		Method.Object.Visible = isSpin
		XMode.Object.Visible = isSpin or isJitter
		YMode.Object.Visible = isSpin or isJitter
		ZMode.Object.Visible = isSpin or isJitter
		Speed.Object.Visible = isSpin
		Range.Object.Visible = isJitter
		JitterSpeed.Object.Visible = isJitter
		FakeAngle.Object.Visible = isFake
		FakeDelay.Object.Visible = isFake
	end
	
	Mode.Function = function(_)
		updateVisibility()
	end
	
end)

run(function()
	local KillAura
	local Targets
	local AttackRange
	local AngleSlider
	local MaxTargets
	local Mouse
	local Face
	local BoxAttackColor
	local Particles, Boxes = {}, {}
	local AttackDelay = {}
	
	local HitRemote
	local MeleeRemote
	
	task.spawn(function()
		HitRemote = ClientEvents and (ClientEvents:WaitForChild('Hit', 5) or ClientEvents:FindFirstChild('Hit'))
		MeleeRemote = ServerEvents and (ServerEvents:WaitForChild('Melee', 5) or ServerEvents:FindFirstChild('Melee'))
	end)
	
	KillAura = vape.Categories.Blatant:CreateModule({
		Name = 'KillAura',
		Function = function(callback)
			if callback then
				repeat
					local attacked = {}
					local tool = getTool()
					if not tool then
						task.wait(0.1)
						continue
					end
	
					local plrs = entitylib.AllPosition({
						Range = AttackRange.Value,
						Wallcheck = Targets.Walls.Enabled or nil,
						Part = 'RootPart',
						Players = Targets.Players.Enabled,
						NPCs = Targets.NPCs.Enabled,
						Limit = MaxTargets.Value
					})
	
					if #plrs > 0 then
						local selfpos = entitylib.character.RootPart.Position
						local localfacing = entitylib.character.RootPart.CFrame.LookVector * Vector3.new(1, 0, 1)
	
						if tool.Parent ~= lplr.Character and entitylib.character.Humanoid then
							entitylib.character.Humanoid:EquipTool(tool)
						end
	
						for _, v in plrs do
							if not isEnemy(v.Player) then continue end
	
							local delta = (v.RootPart.Position - selfpos)
							local dot = localfacing.Unit:Dot((delta * Vector3.new(1, 0, 1)).Unit)
							local angle = math.acos(math.clamp(dot, -1, 1))
							if angle > (math.rad(AngleSlider.Value) / 2) then continue end
	
							table.insert(attacked, {
								Entity = v,
								Check = BoxAttackColor
							})
							targetinfo.Targets[v] = os.clock() + 1
	
							if (os.clock() - (AttackDelay[v.Character] or 0)) < 0.25 then
								continue
							end
	
							if Mouse.Enabled and not inputService:IsMouseButtonPressed(0) then
								continue
							end
	
							if HitRemote then
								pcall(function()
									HitRemote:FireServer(tool, v.Character)
								end)
							end
							if MeleeRemote then
								pcall(function()
									MeleeRemote:FireServer({Tool = tool, Character = lplr.Character}, v.RootPart, v.Character:FindFirstChildOfClass('Humanoid'))
								end)
							end
	
							AttackDelay[v.Character] = os.clock()
						end
					end
	
					for i, v in Boxes do
						v.Adornee = attacked[i] and attacked[i].Entity.RootPart or nil
						if v.Adornee then
							v.Color3 = Color3.fromHSV(attacked[i].Check.Hue, attacked[i].Check.Sat, attacked[i].Check.Value)
							v.Transparency = 1 - attacked[i].Check.Opacity
						end
					end
	
					for i, v in Particles do
						v.Position = attacked[i] and attacked[i].Entity.RootPart.Position or Vector3.new(9e9, 9e9, 9e9)
						v.Parent = attacked[i] and gameCamera or nil
					end
	
					if Face.Enabled and attacked[1] then
						local vec = attacked[1].Entity.RootPart.Position * Vector3.new(1, 0, 1)
						entitylib.character.RootPart.CFrame = CFrame.lookAt(
							entitylib.character.RootPart.Position,
							Vector3.new(vec.X, entitylib.character.RootPart.Position.Y + 0.01, vec.Z)
						)
					end
	
					task.wait(0.03)
				until not KillAura.Enabled
			else
				for _, v in Boxes do
					v.Adornee = nil
				end
				for _, v in Particles do
					v.Parent = nil
				end
				table.clear(AttackDelay)
			end
		end,
		Tooltip = 'Automatically attacks enemies around you with melee / bayonet.'
	})
	
	Targets = KillAura:CreateTargets({Players = true, NPCs = true})
	
	AttackRange = KillAura:CreateSlider({
		Name = 'Attack range',
		Min = 1,
		Max = 20,
		Default = 16,
		Suffix = function(val)
			return val == 1 and 'stud' or 'studs'
		end
	})
	
	AngleSlider = KillAura:CreateSlider({
		Name = 'Max angle',
		Min = 1,
		Max = 360,
		Default = 180
	})
	
	MaxTargets = KillAura:CreateSlider({
		Name = 'Max targets',
		Min = 1,
		Max = 10,
		Default = 5
	})
	
	Mouse = KillAura:CreateToggle({
		Name = 'Require mouse down',
		Default = false
	})
	
	Face = KillAura:CreateToggle({
		Name = 'Face target',
		Default = false
	})
	
	KillAura:CreateToggle({
		Name = 'Show target',
		Function = function(callback)
			if BoxAttackColor and BoxAttackColor.Object then
				BoxAttackColor.Object.Visible = callback
			end
			if callback then
				for i = 1, 10 do
					local box = Instance.new('BoxHandleAdornment')
					box.Adornee = nil
					box.AlwaysOnTop = true
					box.Size = Vector3.new(3, 5, 3)
					box.CFrame = CFrame.new(0, -0.5, 0)
					box.ZIndex = 0
					box.Parent = vape.holder or workspace
					Boxes[i] = box
				end
			else
				for _, v in Boxes do
					v:Destroy()
				end
				table.clear(Boxes)
			end
		end
	})
	
	BoxAttackColor = KillAura:CreateColorSlider({
		Name = 'Target Color',
		Darker = true,
		DefaultHue = 0.6,
		DefaultOpacity = 0.5,
		Visible = false
	})
	
end)

run(function()
	local BulletTracers
	local Mode
	local Material
	local Color
	local Lifetime
	local Thickness
	local Fade
	local ModifyGameBullets
	local drawingobjs = {}
	local origBulletBeamColor
	local origBulletLightColor
	
	local function getMuzzlePosition(tool)
		if not tool then
			return gameCamera.CFrame.Position + (gameCamera.CFrame.LookVector * 2) - Vector3.new(0, 0.5, 0)
		end
	
		local hold = tool:FindFirstChild('Hold')
		if hold then
			local effects = hold:FindFirstChild('Effects')
			if effects and effects:IsA('BasePart') then
				return effects.Position
			end
			local muzzle = hold:FindFirstChild('Muzzle')
			if muzzle and muzzle:IsA('BasePart') then
				return muzzle.Position
			end
			if hold:IsA('BasePart') then
				return hold.Position
			end
		end
	
		local handle = tool:FindFirstChild('Handle')
		if handle and handle:IsA('BasePart') then
			return handle.Position
		end
	
		local char = lplr.Character
		if char and char:FindFirstChild('Head') then
			return char.Head.Position
		end
	
		return gameCamera.CFrame.Position
	end
	
	local function spawnTracer(origin, target)
		if not origin or not target then return end
	
		local tracerColor = Color3.fromHSV(Color.Hue, Color.Sat, Color.Value)
	
		if Mode.Value == 'Drawing' and Drawing then
			local obj = Drawing.new('Line')
			obj.Thickness = math.clamp(Thickness.Value * 15, 1, 10)
			obj.Color = tracerColor
			obj.Transparency = Color.Opacity
			drawingobjs[obj] = {origin, target, os.clock()}
			task.delay(Lifetime.Value, function()
				drawingobjs[obj] = nil
				pcall(function()
					obj.Visible = false
					obj:Remove()
				end)
			end)
		else
			local delta = (target - origin)
			local dist = delta.Magnitude
			if dist <= 0.5 then return end
			if dist > 2000 then dist = 2000 end
	
			local part = Instance.new('Part')
			part.Size = Vector3.new(Thickness.Value, Thickness.Value, dist)
			part.CFrame = CFrame.lookAt(origin + (delta.Unit * (dist / 2)), target)
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.CastShadow = false
			part.Anchored = true
			part.Material = Enum.Material[Material.Value] or Enum.Material.Neon
			part.Color = tracerColor
			part.Transparency = 1 - Color.Opacity
			part.Parent = vape.holder or workspace
	
			if Fade.Enabled then
				local tween = tweenService:Create(part, TweenInfo.new(Lifetime.Value, Enum.EasingStyle.Linear), {
					Transparency = 1
				})
				tween.Completed:Connect(function()
					tween:Destroy()
				end)
				tween:Play()
			end
	
			debrisService:AddItem(part, Lifetime.Value)
		end
	end
	
	local function updateTemplateBullet()
		if not ModifyGameBullets.Enabled then return end
		if not Bullet then return end
	
		local tracerColor = Color3.fromHSV(Color.Hue, Color.Sat, Color.Value)
		local beam = Bullet:FindFirstChild('Beam')
		if beam and beam:IsA('Beam') then
			if not origBulletBeamColor then
				origBulletBeamColor = beam.Color
			end
			beam.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, tracerColor),
				ColorSequenceKeypoint.new(1, tracerColor)
			})
			beam.Width0 = Thickness.Value
			beam.Width1 = Thickness.Value
		end
	
		local light = Bullet:FindFirstChild('Light')
		if light and light:IsA('PointLight') then
			if not origBulletLightColor then
				origBulletLightColor = light.Color
			end
			light.Color = tracerColor
		end
	end
	
	BulletTracers = vape.Categories.Render:CreateModule({
		Name = 'BulletTracers',
		Function = function(callback)
			if callback then
				updateTemplateBullet()
	
				local shootEvent = ServerEvents and ServerEvents:FindFirstChild('Shoot')
				if shootEvent then
					local oldFire
					oldFire = hookfunction(shootEvent.FireServer, function(self, ...)
						local args = {...}
						local p546 = args[1]
						local targetPos = args[2]
	
						task.spawn(function()
							local origin
							if p546 and typeof(p546) == 'table' and p546.Tool then
								origin = getMuzzlePosition(p546.Tool)
							else
								origin = getMuzzlePosition(getTool())
							end
	
							if typeof(targetPos) == 'Vector3' then
								spawnTracer(origin, targetPos)
							end
						end)
	
						return oldFire(self, ...)
					end)
	
					BulletTracers:Clean(function()
						if oldFire then
							hookfunction(shootEvent.FireServer, oldFire)
						end
					end)
				end
	
				local lastAmmo = {}
				local function watchTool(tool)
					if not tool or not tool:IsA('Tool') then return end
					local ammo = tool:FindFirstChild('AmmoLoaded')
					if ammo and ammo:IsA('IntValue') then
						lastAmmo[tool] = ammo.Value
						local conn = ammo:GetPropertyChangedSignal('Value'):Connect(function()
							local oldVal = lastAmmo[tool] or ammo.Value
							if ammo.Value < oldVal then
								task.spawn(function()
									local origin = getMuzzlePosition(tool)
									local mouseRay = gameCamera:ViewportPointToRay(gameCamera.ViewportSize.X / 2, gameCamera.ViewportSize.Y / 2)
									local rayParams = RaycastParams.new()
									rayParams.FilterType = Enum.RaycastFilterType.Exclude
									rayParams.FilterDescendantsInstances = {lplr.Character, gameCamera}
									local res = workspace:Raycast(mouseRay.Origin, mouseRay.Direction * 1000, rayParams)
									local target = res and res.Position or (mouseRay.Origin + mouseRay.Direction * 1000)
									spawnTracer(origin, target)
								end)
							end
							lastAmmo[tool] = ammo.Value
						end)
						BulletTracers:Clean(conn)
					end
				end
	
				local char = lplr.Character
				if char then
					for _, v in char:GetChildren() do
						watchTool(v)
					end
					BulletTracers:Clean(char.ChildAdded:Connect(watchTool))
				end
	
				BulletTracers:Clean(lplr.CharacterAdded:Connect(function(newChar)
					task.wait(0.5)
					for _, v in newChar:GetChildren() do
						watchTool(v)
					end
					BulletTracers:Clean(newChar.ChildAdded:Connect(watchTool))
				end))
	
				BulletTracers:Clean(workspace.DescendantAdded:Connect(function(v)
					if not ModifyGameBullets.Enabled then return end
					if v.Name == 'Bullet' then
						local tracerColor = Color3.fromHSV(Color.Hue, Color.Sat, Color.Value)
						local beam = v:FindFirstChild('Beam')
						if beam and beam:IsA('Beam') then
							beam.Color = ColorSequence.new({
								ColorSequenceKeypoint.new(0, tracerColor),
								ColorSequenceKeypoint.new(1, tracerColor)
							})
							beam.Width0 = Thickness.Value
							beam.Width1 = Thickness.Value
						end
						local light = v:FindFirstChild('Light')
						if light and light:IsA('PointLight') then
							light.Color = tracerColor
						end
					end
				end))
	
				BulletTracers:Clean(runService.RenderStepped:Connect(function()
					for obj, data in drawingobjs do
						local from, vis1 = gameCamera:WorldToViewportPoint(data[1])
						local to, vis2 = gameCamera:WorldToViewportPoint(data[2])
						if vis1 or vis2 then
							obj.Visible = true
							obj.From = Vector2.new(from.X, from.Y)
							obj.To = Vector2.new(to.X, to.Y)
							if Fade.Enabled then
								local progress = math.clamp((os.clock() - data[3]) / Lifetime.Value, 0, 1)
								obj.Transparency = Color.Opacity * (1 - progress)
							end
						else
							obj.Visible = false
						end
					end
				end))
			else
				for obj in drawingobjs do
					pcall(function()
						obj.Visible = false
						obj:Remove()
					end)
				end
				table.clear(drawingobjs)
	
				if Bullet then
					local beam = Bullet:FindFirstChild('Beam')
					if beam and beam:IsA('Beam') and origBulletBeamColor then
						beam.Color = origBulletBeamColor
					end
					local light = Bullet:FindFirstChild('Light')
					if light and light:IsA('PointLight') and origBulletLightColor then
						light.Color = origBulletLightColor
					end
				end
			end
		end,
		Tooltip = 'Draws visible bullet traces and customizes game bullet beams.'
	})
	
	Mode = BulletTracers:CreateDropdown({
		Name = 'Mode',
		List = {'3D Beam', 'Drawing'},
		Default = '3D Beam'
	})
	
	Material = BulletTracers:CreateDropdown({
		Name = 'Material',
		List = {'Neon', 'ForceField', 'Glass', 'SmoothPlastic'},
		Default = 'Neon'
	})
	
	Color = BulletTracers:CreateColorSlider({
		Name = 'Tracer Color',
		DefaultHue = 0.08,
		DefaultSat = 0.9,
		DefaultValue = 1,
		DefaultOpacity = 0.8,
		Function = function()
			if BulletTracers.Enabled then
				updateTemplateBullet()
			end
		end
	})
	
	Lifetime = BulletTracers:CreateSlider({
		Name = 'Lifetime',
		Min = 0.05,
		Max = 2,
		Default = 0.35,
		Decimal = 10,
		Suffix = function(val)
			return val == 1 and 'sec' or 'secs'
		end
	})
	
	Thickness = BulletTracers:CreateSlider({
		Name = 'Thickness',
		Min = 0.02,
		Max = 0.5,
		Default = 0.1,
		Decimal = 100,
		Function = function()
			if BulletTracers.Enabled then
				updateTemplateBullet()
			end
		end
	})
	
	Fade = BulletTracers:CreateToggle({
		Name = 'Fade',
		Default = true
	})
	
	ModifyGameBullets = BulletTracers:CreateToggle({
		Name = 'Modify In-game Bullets',
		Default = true,
		Function = function(callback)
			if callback and BulletTracers.Enabled then
				updateTemplateBullet()
			end
		end,
		Tooltip = 'Also modifies the game bullet beams & lights'
	})
	
end)

run(function()
	local GrenadeTrajectory
	local Color
	local LineCount
	local TrajectoryPoints = {}
	local LandingMarker
	
	local cloneref = cloneref or function(obj) return obj end
	local runService = cloneref(game:GetService('RunService'))
	local playersService = cloneref(game:GetService('Players'))
	local gameCamera = workspace.CurrentCamera
	local lplr = playersService.LocalPlayer
	local vape = shared.vape
	
	local function getEquippedGrenade()
		local char = lplr.Character
		if not char then return nil end
		for _, tool in pairs(char:GetChildren()) do
			if tool:IsA('Tool') then
				if tool:GetAttribute('CanThrow') or tool:GetAttribute('CanLaunchGrenade') or tool.Name:lower():find('grenade') or tool.Name:lower():find('bomb') then
					return tool
				end
			end
		end
		return nil
	end
	
	local function cleanTrajectory()
		for _, p in ipairs(TrajectoryPoints) do
			p:Destroy()
		end
		table.clear(TrajectoryPoints)
		if LandingMarker then
			LandingMarker:Destroy()
			LandingMarker = nil
		end
	end
	
	local function createPointPart()
		local part = Instance.new('Part')
		part.Size = Vector3.new(0.12, 0.12, 1)
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Material = Enum.Material.Neon
		part.Color = Color3.fromHSV(Color.Hue, Color.Sat, Color.Value)
		part.Transparency = 1 - Color.Opacity
		part.Parent = workspace
		return part
	end
	
	local function updateTrajectory()
		local tool = getEquippedGrenade()
		if not tool then
			cleanTrajectory()
			return
		end
	
		local char = lplr.Character
		if not char then return end
		local head = char:FindFirstChild('Head')
		if not head then return end
	
		local origin = head.Position
		local lookDir = gameCamera.CFrame.LookVector
		local velocity = tool:GetAttribute('LauncherVelocity') or 80
		local gravity = Vector3.new(0, -(tool:GetAttribute('LauncherGravity') or workspace.Gravity), 0)
	
		local currentPos = origin
		local currentVel = lookDir * velocity
		local dt = 0.04
		local maxSteps = math.clamp(LineCount.Value, 20, 100)
	
		local rayParams = RaycastParams.new()
		rayParams.FilterDescendantsInstances = {char}
		rayParams.FilterType = Enum.RaycastFilterType.Exclude
	
		local points = {currentPos}
		local hitPos = nil
	
		for i = 1, maxSteps do
			local nextPos = currentPos + (currentVel * dt) + (0.5 * gravity * dt * dt)
			local ray = workspace:Raycast(currentPos, nextPos - currentPos, rayParams)
			if ray then
				table.insert(points, ray.Position)
				hitPos = ray.Position
				break
			end
			table.insert(points, nextPos)
			currentVel = currentVel + (gravity * dt)
			currentPos = nextPos
		end
	
		-- Render segments
		local segCount = #points - 1
		while #TrajectoryPoints > segCount do
			local last = table.remove(TrajectoryPoints)
			last:Destroy()
		end
		while #TrajectoryPoints < segCount do
			table.insert(TrajectoryPoints, createPointPart())
		end
	
		for i = 1, segCount do
			local pA = points[i]
			local pB = points[i + 1]
			local part = TrajectoryPoints[i]
			local dist = (pB - pA).Magnitude
			part.Size = Vector3.new(0.12, 0.12, dist)
			part.CFrame = CFrame.lookAt((pA + pB) / 2, pB)
			part.Color = Color3.fromHSV(Color.Hue, Color.Sat, Color.Value)
			part.Transparency = 1 - Color.Opacity
		end
	
		-- Landing circle marker
		if hitPos then
			if not LandingMarker then
				LandingMarker = Instance.new('Part')
				LandingMarker.Shape = Enum.PartType.Cylinder
				LandingMarker.Size = Vector3.new(0.1, 4, 4)
				LandingMarker.Anchored = true
				LandingMarker.CanCollide = false
				LandingMarker.CanQuery = false
				LandingMarker.CanTouch = false
				LandingMarker.Material = Enum.Material.Neon
				LandingMarker.Parent = workspace
			end
			LandingMarker.Color = Color3.fromHSV(Color.Hue, Color.Sat, Color.Value)
			LandingMarker.Transparency = 1 - (Color.Opacity * 0.8)
			LandingMarker.CFrame = CFrame.new(hitPos) * CFrame.Angles(0, 0, math.rad(90))
		elseif LandingMarker then
			LandingMarker:Destroy()
			LandingMarker = nil
		end
	end
	
	local category = (vape.Categories and vape.Categories.Render) or vape.Render
	
	GrenadeTrajectory = category:CreateModule({
		Name = 'GrenadeTrajectory',
		Function = function(callback)
			if callback then
				GrenadeTrajectory:Clean(runService.RenderStepped:Connect(function()
					updateTrajectory()
				end))
			else
				cleanTrajectory()
			end
		end,
		Tooltip = 'Shows predicted flight path and impact point for thrown grenades'
	})
	
	Color = GrenadeTrajectory:CreateColorSlider({
		Name = 'Trajectory Color',
		DefaultHue = 0.33,
		DefaultSat = 0.9,
		DefaultValue = 1,
		DefaultOpacity = 0.7
	})
	
	LineCount = GrenadeTrajectory:CreateSlider({
		Name = 'Precision Steps',
		Min = 20,
		Max = 80,
		Default = 50
	})
	
end)

run(function()
	local CustomizationChanger
	local Nation
	local Uniform
	local Role
	local Hat
	local FaceDropdown
	local FacialHairDropdown
	local WeaponSkinDropdown
	local GhillieToggle
	local ArmorToggle
	local WebbingToggle
	local AutoApplyToggle
	
	local function attachAccessory(char, acc)
		if not char or not acc then return end
		if ClientModule and ClientModule.addAccoutrement then
			pcall(function()
				ClientModule.addAccoutrement(char, acc)
			end)
		else
			local handle = acc:FindFirstChild('Handle')
			local head = char:FindFirstChild('Head')
			if handle and head then
				acc.Parent = char
				local weld = Instance.new('Weld')
				weld.Name = acc.Name
				weld.Part0 = head
				weld.Part1 = handle
				weld.C0 = CFrame.new(0, 0.5, 0)
				weld.C1 = acc.AttachmentPoint or CFrame.new()
				weld.Parent = head
			else
				acc.Parent = char
			end
		end
	end
	
	local function applyWeaponSkin(tool)
		if not tool or WeaponSkinDropdown.Value == 'None' then return end
		if not SkinSystem then return end
	
		pcall(function()
			local applySkinModule = SkinSystem:FindFirstChild('Modules') and SkinSystem.Modules:FindFirstChild('ApplySkin')
			if applySkinModule then
				local ApplySkin = require(applySkinModule)
				ApplySkin(tool, WeaponSkinDropdown.Value .. '|1|0|0|0')
			end
		end)
	end
	
	local function applyCustomization()
		local char = lplr.Character
		if not char or not char:FindFirstChild('HumanoidRootPart') then return end
	
		local vis = char:FindFirstChild('Visualised')
		if vis then
			vis:Destroy()
		end
	
		local uniformsFolder = Customization and Customization:FindFirstChild('Theatre') and Customization.Theatre:FindFirstChild('Uniforms')
		local nationFolder = uniformsFolder and uniformsFolder:FindFirstChild(Nation.Value)
		local uniformFolder = nationFolder and (nationFolder:FindFirstChild(Uniform.Value) or nationFolder:FindFirstChild('Infantry'))
	
		if uniformFolder then
			local curYear = workspace:GetAttribute('Year')
			local yearName = curYear and tostring(curYear) or '1918'
			local yearFolder = uniformFolder:FindFirstChild(yearName)
				or uniformFolder:FindFirstChild('1918')
				or uniformFolder:FindFirstChild('1917')
				or uniformFolder:FindFirstChild('1916')
				or uniformFolder:FindFirstChild('1915')
				or uniformFolder:FindFirstChild('1914')
	
			if yearFolder then
				local roleFolder = Role.Value == 'Officer' and (yearFolder:FindFirstChild('Officer') or yearFolder:FindFirstChild('Ranker'))
					or (yearFolder:FindFirstChild('Ranker') or yearFolder:FindFirstChild('Officer'))
	
				if roleFolder then
					local shirtObj = roleFolder:FindFirstChild('Shirt')
					local pantsObj = roleFolder:FindFirstChild('Pants')
	
					local charShirt = char:FindFirstChildOfClass('Shirt') or char:FindFirstChild('Shirt')
					local charPants = char:FindFirstChildOfClass('Pants') or char:FindFirstChild('Pants')
	
					if not charShirt then
						charShirt = Instance.new('Shirt')
						charShirt.Name = 'Shirt'
						charShirt.Parent = char
					end
					if not charPants then
						charPants = Instance.new('Pants')
						charPants.Name = 'Pants'
						charPants.Parent = char
					end
	
					if shirtObj and shirtObj:IsA('Shirt') then
						charShirt.ShirtTemplate = shirtObj.ShirtTemplate
					end
					if pantsObj and pantsObj:IsA('Pants') then
						charPants.PantsTemplate = pantsObj.PantsTemplate
					end
	
					if Hat.Value ~= 'Default' then
						for _, old in char:GetChildren() do
							if old.Name == 'Hat' or (old:IsA('Accessory') and old:GetAttribute('Hat') == true) then
								old:Destroy()
							end
						end
	
						local hatVal
						if Hat.Value == 'Hat 1' and roleFolder:FindFirstChild('Hat1') then
							hatVal = roleFolder.Hat1.Value
						elseif Hat.Value == 'Hat 2' and roleFolder:FindFirstChild('Hat2') then
							hatVal = roleFolder.Hat2.Value
						elseif Hat.Value == 'Hat 3' and roleFolder:FindFirstChild('Hat3') then
							hatVal = roleFolder.Hat3.Value
						elseif Hat.Value == 'Hat 4' and roleFolder:FindFirstChild('Hat4') then
							hatVal = roleFolder.Hat4.Value
						elseif Hat.Value == 'Hat 5' and roleFolder:FindFirstChild('Hat5') then
							hatVal = roleFolder.Hat5.Value
						elseif roleFolder:FindFirstChild('Hat1') then
							hatVal = roleFolder.Hat1.Value
						end
	
						if hatVal then
							local newHat = hatVal:Clone()
							newHat.Name = 'Hat'
							newHat:SetAttribute('Hat', true)
							attachAccessory(char, newHat)
						end
					end
	
					if WebbingToggle.Enabled and roleFolder:FindFirstChild('Webbing') and roleFolder.Webbing.Value then
						local oldWebbing = char:FindFirstChild('Webbing')
						if oldWebbing then oldWebbing:Destroy() end
						local newWebbing = roleFolder.Webbing.Value:Clone()
						newWebbing.Name = 'Webbing'
						attachAccessory(char, newWebbing)
					end
	
					if ArmorToggle.Enabled and nationFolder:FindFirstChild('Armor') and nationFolder.Armor.Value then
						local oldArmor = char:FindFirstChild('Armor')
						if oldArmor then oldArmor:Destroy() end
						local newArmor = nationFolder.Armor.Value:Clone()
						newArmor.Name = 'Armor'
						attachAccessory(char, newArmor)
					end
				end
			end
		end
	
		if FaceDropdown.Value ~= 'Default' and Customization and Customization:FindFirstChild('Faces') then
			local faceObj = Customization.Faces:FindFirstChild(FaceDropdown.Value)
			local head = char:FindFirstChild('Head')
			local charFace = head and head:FindFirstChild('face')
			if charFace and faceObj and faceObj:IsA('Decal') then
				charFace.Texture = faceObj.Texture
			end
		end
	
		if FacialHairDropdown.Value ~= 'Default' and Customization and Customization:FindFirstChild('Accessories') and Customization.Accessories:FindFirstChild('FacialHair') then
			local oldFh = char:FindFirstChild('FacialHair')
			if oldFh then oldFh:Destroy() end
			if FacialHairDropdown.Value ~= 'None' then
				local fhObj = Customization.Accessories.FacialHair:FindFirstChild(FacialHairDropdown.Value)
				if fhObj then
					local newFh = fhObj:Clone()
					newFh.Name = 'FacialHair'
					attachAccessory(char, newFh)
				end
			end
		end
	
		if GhillieToggle.Enabled then
			local oldGhillie = char:FindFirstChild('GhillieSuit')
			if oldGhillie then oldGhillie:Destroy() end
	
			local ghillieAsset
			pcall(function()
				local classSystem = replicatedStorage:FindFirstChild('ClassSystem')
				local assets = classSystem and classSystem:FindFirstChild('Assets')
				local ghillies = assets and assets:FindFirstChild('Ghillie')
				if ghillies then
					ghillieAsset = ghillies:FindFirstChild('Ghillie_Green') or ghillies:GetChildren()[1]
				end
			end)
	
			if ghillieAsset then
				local newG = ghillieAsset:Clone()
				newG.Name = 'GhillieSuit'
				attachAccessory(char, newG)
			end
		end
	
		local curTool = getTool()
		if curTool then
			applyWeaponSkin(curTool)
		end
	end
	
	CustomizationChanger = vape.Categories.Utility:CreateModule({
		Name = 'CustomizationChanger',
		Function = function(callback)
			if callback then
				applyCustomization()
	
				if AutoApplyToggle.Enabled then
					CustomizationChanger:Clean(lplr.CharacterAdded:Connect(function()
						task.wait(0.7)
						applyCustomization()
					end))
	
					CustomizationChanger:Clean(lplr:GetPropertyChangedSignal('Team'):Connect(function()
						task.wait(0.5)
						applyCustomization()
					end))
				end
	
				local char = lplr.Character
				if char then
					CustomizationChanger:Clean(char.ChildAdded:Connect(function(child)
						if child:IsA('Tool') then
							task.wait(0.1)
							applyWeaponSkin(child)
						end
					end))
				end
	
				CustomizationChanger:Clean(lplr.CharacterAdded:Connect(function(newChar)
					CustomizationChanger:Clean(newChar.ChildAdded:Connect(function(child)
						if child:IsA('Tool') then
							task.wait(0.1)
							applyWeaponSkin(child)
						end
					end))
				end))
			end
		end,
		Tooltip = 'Change your player uniform, hat, face, facial hair, weapon skin, and armor.'
	})
	
	Nation = CustomizationChanger:CreateDropdown({
		Name = 'Nation',
		List = {
			'Germany',
			'France',
			'Britain',
			'Russia',
			'United States',
			'Ottoman Empire',
			'Italy',
			'Austria Hungary',
			'Bulgaria'
		},
		Default = 'Germany',
		Function = function()
			if CustomizationChanger.Enabled then
				applyCustomization()
			end
		end
	})
	
	Uniform = CustomizationChanger:CreateDropdown({
		Name = 'Uniform Type',
		List = {
			'Infantry',
			'Sturmtruppen',
			'Jagers',
			'Chasseurs Alpins',
			'Highlander',
			'Sikh',
			'Canadian',
			'ANZAC',
			'Serbian',
			'Harlem Hellfighter',
			'US Marines',
			'Alpini',
			'Carabinieri',
			'Kaiserschutzen',
			'Arabian',
			'Stormtroop'
		},
		Default = 'Infantry',
		Function = function()
			if CustomizationChanger.Enabled then
				applyCustomization()
			end
		end
	})
	
	Role = CustomizationChanger:CreateDropdown({
		Name = 'Role',
		List = {'Ranker', 'Officer'},
		Default = 'Ranker',
		Function = function()
			if CustomizationChanger.Enabled then
				applyCustomization()
			end
		end
	})
	
	Hat = CustomizationChanger:CreateDropdown({
		Name = 'Hat',
		List = {'Default', 'Hat 1', 'Hat 2', 'Hat 3', 'Hat 4', 'Hat 5'},
		Default = 'Hat 1',
		Function = function()
			if CustomizationChanger.Enabled then
				applyCustomization()
			end
		end
	})
	
	FaceDropdown = CustomizationChanger:CreateDropdown({
		Name = 'Face',
		List = {
			'Default',
			'Face1',
			'Face2',
			'Face3',
			'Face4',
			'Face5',
			'Face6',
			'Face7',
			'Face8',
			'Face9',
			'Face10',
			'Face11',
			'Face12',
			'Face13',
			'Face14',
			'Face15',
			'Face16',
			'Face17',
			'Face18',
			'Face19',
			'Face20',
			'Face21'
		},
		Default = 'Default',
		Function = function()
			if CustomizationChanger.Enabled then
				applyCustomization()
			end
		end
	})
	
	FacialHairDropdown = CustomizationChanger:CreateDropdown({
		Name = 'Facial Hair',
		List = {
			'Default',
			'None',
			'Beard',
			'Big Beard',
			'English Moustache',
			'Fancy',
			'Franz Josef',
			'Handlebar Chin Puff',
			'Handlebar Goatee',
			'Handlebar Moustache',
			'Moustache',
			'Moustache Chin Puff',
			'Mutton Chops',
			'Small Moustache',
			'St. Nicholas Beard',
			'Walrus Moustache'
		},
		Default = 'Default',
		Function = function()
			if CustomizationChanger.Enabled then
				applyCustomization()
			end
		end
	})
	
	WeaponSkinDropdown = CustomizationChanger:CreateDropdown({
		Name = 'Weapon Skin',
		List = {
			'None',
			'BlueRust',
			'GreenCamo',
			'Forest',
			'FrostedCamo',
			'Ironwork',
			'Lozenge',
			'TheyShallNotPass',
			'Stitch',
			'Tropics',
			'ShatteredIron',
			'Carpenter',
			'BrassPoppy',
			'DesertFront',
			'FancyTurkey'
		},
		Default = 'None',
		Function = function()
			if CustomizationChanger.Enabled then
				applyCustomization()
			end
		end
	})
	
	GhillieToggle = CustomizationChanger:CreateToggle({
		Name = 'Ghillie Suit',
		Default = false,
		Function = function()
			if CustomizationChanger.Enabled then
				applyCustomization()
			end
		end
	})
	
	ArmorToggle = CustomizationChanger:CreateToggle({
		Name = 'Trench Armor',
		Default = false,
		Function = function()
			if CustomizationChanger.Enabled then
				applyCustomization()
			end
		end
	})
	
	WebbingToggle = CustomizationChanger:CreateToggle({
		Name = 'Webbing Equipment',
		Default = true,
		Function = function()
			if CustomizationChanger.Enabled then
				applyCustomization()
			end
		end
	})
	
	AutoApplyToggle = CustomizationChanger:CreateToggle({
		Name = 'Auto Apply on Respawn',
		Default = true
	})
	
	CustomizationChanger:CreateToggle({
		Name = 'Apply Now',
		Default = false,
		Function = function()
			applyCustomization()
		end
	})
	
end)