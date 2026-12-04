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

for _, v in {'AutoClicker', 'TriggerBot', 'HitBoxes', 'Killaura', 'SilentAim'} do
	vape:Remove(v)
end


run(function()
	local SilentAim
	local Mode
	local TargetPart
	local MagicBullet
	local FOV
	local ShowFOV
	local MaxDistance
	local HitChance
	local Wallcheck
	
	local hooked = false
	local oldNamecall
	local fovCircle
	local rand = Random.new()
	
	local function updateFOVCircle()
		if not fovCircle then return end
		if SilentAim.Enabled and ShowFOV.Enabled and FOV.Value < 360 then
			fovCircle.Visible = true
			fovCircle.Radius = FOV.Value * 3
			fovCircle.Position = gameCamera.ViewportSize / 2
		else
			fovCircle.Visible = false
		end
	end
	
	local function getTarget()
		if rand:NextNumber(0, 100) > HitChance.Value then
			return nil, math.huge
		end
	
		local myChar = lplr.Character
		local myRoot = myChar and myChar:FindFirstChild('HumanoidRootPart')
		if not myRoot then return nil, math.huge end
	
		local camPos = gameCamera.CFrame.Position
		local screenCenter = gameCamera.ViewportSize / 2
		local bestPart = nil
		local bestScore = math.huge
		local bestDist = math.huge
	
		for _, plr in playersService:GetPlayers() do
			if not isEnemy(plr) then continue end
			local char = plr.Character
			if not isAlive(plr, char) then continue end
	
			local partName = TargetPart.Value
			if partName == 'Random' then
				partName = rand:NextInteger(1, 2) == 1 and 'Head' or 'HumanoidRootPart'
			end
			local part = char:FindFirstChild(partName) or char:FindFirstChild('HumanoidRootPart') or char:FindFirstChild('Head')
			if not part then continue end
	
			local dist = (part.Position - myRoot.Position).Magnitude
			if dist > MaxDistance.Value then continue end
	
			if Wallcheck.Enabled then
				local params = RaycastParams.new()
				params.FilterDescendantsInstances = {myChar, char}
				params.FilterType = Enum.RaycastFilterType.Exclude
				params.IgnoreWater = true
				if workspace:Raycast(camPos, part.Position - camPos, params) then
					continue
				end
			end
	
			if Mode.Value == 'Mouse' or FOV.Value < 360 then
				local screenPos, onScreen = gameCamera:WorldToViewportPoint(part.Position)
				if not onScreen then continue end
				local fovDist = (Vector2.new(screenPos.X, screenPos.Y) - screenCenter).Magnitude
				if FOV.Value < 360 and fovDist > FOV.Value * 3 then continue end
				local score = Mode.Value == 'Mouse' and fovDist or dist
				if score < bestScore then
					bestScore = score
					bestPart = part
					bestDist = dist
				end
			else
				if dist < bestScore then
					bestScore = dist
					bestPart = part
					bestDist = dist
				end
			end
		end
	
		return bestPart, bestDist
	end
	
	SilentAim = vape.Categories.Combat:CreateModule({
		Name = 'SilentAim',
		Function = function(callback)
			if callback then
				if not hooked then
					if not hookmetamethod then
						vape:CreateNotification('SilentAim', 'Executor does not support hookmetamethod', 5, 'alert')
						SilentAim:Toggle()
						return
					end
	
					hooked = true
					local wrap = newcclosure or function(f) return f end
	
					oldNamecall = hookmetamethod(game, '__namecall', wrap(function(self, ...)
						if SilentAim.Enabled and not checkcaller() then
							local method = getnamecallmethod()
	
							if self == workspace and (method == 'Raycast' or method == 'raycast') then
								local origin, direction, params = ...
								if typeof(origin) == 'Vector3' and typeof(direction) == 'Vector3' and typeof(params) == 'RaycastParams' and params.CollisionGroup == 'Projectiles' then
									local targetPart = getTarget()
									if targetPart then
										local newDir = (targetPart.Position - origin).Unit * direction.Magnitude
										return oldNamecall(self, origin, newDir, params)
									end
								end
							elseif (method == 'FireServer' or method == 'fireServer') and typeof(self) == 'Instance' and self.Name == 'Shoot' and self.Parent == ServerEvents then
								local argc = select('#', ...)
								local args = {...}
								local targetPart, dist = getTarget()
								if targetPart then
									args[2] = targetPart.Position
	
									if MagicBullet.Enabled and argc >= 5 then
										local toolObj = args[1]
										local count = 1
										if typeof(toolObj) == 'table' and toolObj.Tool and typeof(toolObj.Tool) == 'Instance' then
											count = tonumber(toolObj.Tool:GetAttribute('Projectiles')) or 1
										end
	
										local hits = {}
										local normal = (gameCamera.CFrame.Position - targetPart.Position).Unit
										for i = 1, count do
											hits[i] = {
												Instance = targetPart,
												Position = targetPart.Position,
												Normal = normal,
												Material = targetPart.Material
											}
										end
	
										args[4] = 0
										args[5] = hits
									elseif argc >= 5 and dist <= 100 then
										local hits = args[5]
										if typeof(hits) == 'table' and #hits == 0 then
											args[2] = targetPart.Position
										end
									end
	
									return oldNamecall(self, table.unpack(args, 1, argc))
								end
							end
						end
						return oldNamecall(self, ...)
					end))
				end
	
				if Drawing and not fovCircle then
					fovCircle = Drawing.new('Circle')
					fovCircle.Thickness = 1
					fovCircle.NumSides = 64
					fovCircle.Filled = false
					fovCircle.Color = Color3.fromRGB(255, 255, 255)
					fovCircle.Transparency = 0.7
				end
	
				SilentAim:Clean(runService.RenderStepped:Connect(updateFOVCircle))
			else
				if fovCircle then
					fovCircle.Visible = false
				end
			end
		end,
		Tooltip = 'Redirects aim and bullets to enemy hitboxes'
	})
	Mode = SilentAim:CreateDropdown({
		Name = 'Mode',
		List = {'Mouse', 'Distance'},
		Default = 'Mouse'
	})
	TargetPart = SilentAim:CreateDropdown({
		Name = 'Target Part',
		List = {'Head', 'HumanoidRootPart', 'Random'},
		Default = 'Head'
	})
	MagicBullet = SilentAim:CreateToggle({
		Name = 'Magic Bullet',
		Default = true
	})
	FOV = SilentAim:CreateSlider({
		Name = 'FOV',
		Min = 10,
		Max = 360,
		Default = 180,
		Decimal = 1
	})
	ShowFOV = SilentAim:CreateToggle({
		Name = 'Show FOV',
		Default = false
	})
	MaxDistance = SilentAim:CreateSlider({
		Name = 'Max Distance',
		Min = 50,
		Max = 1000,
		Default = 500,
		Decimal = 1
	})
	HitChance = SilentAim:CreateSlider({
		Name = 'Hit Chance',
		Min = 1,
		Max = 100,
		Default = 100,
		Decimal = 1
	})
	Wallcheck = SilentAim:CreateToggle({
		Name = 'Wallcheck',
		Default = false
	})
	
end)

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
	local AutoDig
	local Mode
	local Range
	local Delay
	local AutoEquip
	local OnlyTerrain
	
	local lastDig = 0
	
	local function findSpade(char)
		if char then
			for _, tool in char:GetChildren() do
				if tool:IsA('Tool') then
					local name = tool.Name:lower()
					if name:find('spade') or name:find('shovel') or tool:GetAttribute('ToolType') == 'Spade' then
						return tool, true
					end
				end
			end
		end
	
		local backpack = lplr:FindFirstChildOfClass('Backpack')
		if backpack then
			for _, tool in backpack:GetChildren() do
				if tool:IsA('Tool') then
					local name = tool.Name:lower()
					if name:find('spade') or name:find('shovel') or tool:GetAttribute('ToolType') == 'Spade' then
						return tool, false
					end
				end
			end
		end
	
		return nil, false
	end
	
	local function getDigPosition(char, root)
		local params = RaycastParams.new()
		params.FilterDescendantsInstances = {char}
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.IgnoreWater = true
	
		local result
		if Mode.Value == 'Trench' then
			local origin = root.Position + Vector3.new(0, 1, 0)
			result = workspace:Raycast(origin, Vector3.new(0, -12, 0), params)
			if not result then
				local frontOrigin = root.Position + root.CFrame.LookVector * 3 + Vector3.new(0, 2, 0)
				result = workspace:Raycast(frontOrigin, Vector3.new(0, -12, 0), params)
			end
		else
			local origin = gameCamera.CFrame.Position
			local direction = gameCamera.CFrame.LookVector * Range.Value
			result = workspace:Raycast(origin, direction, params)
		end
	
		if not result then return nil end
		if OnlyTerrain.Enabled and not result.Instance:IsA('Terrain') then
			return nil
		end
		return result.Position
	end
	
	AutoDig = vape.Categories.Utility:CreateModule({
		Name = 'AutoDig',
		Function = function(callback)
			if callback then
				AutoDig:Clean(runService.Heartbeat:Connect(function()
					local now = os.clock()
					if now - lastDig < Delay.Value then return end
	
					local char = lplr.Character
					if not char then return end
					local hum = char:FindFirstChildOfClass('Humanoid')
					local root = char:FindFirstChild('HumanoidRootPart')
					if not hum or hum.Health <= 0 or not root then return end
	
					local spade, equipped = findSpade(char)
					if not spade then return end
	
					if not equipped then
						if AutoEquip.Enabled then
							hum:EquipTool(spade)
						end
						return
					end
	
					local digRemote = ServerEvents and ServerEvents:FindFirstChild('Dig')
					if not digRemote then return end
	
					local hitPos = getDigPosition(char, root)
					if not hitPos then return end
	
					lastDig = now
					task.spawn(function()
						pcall(function()
							digRemote:InvokeServer({
								Tool = spade,
								Character = char,
								Player = lplr
							}, hitPos)
						end)
					end)
				end))
			end
		end,
		Tooltip = 'Automatically digs terrain with your Spade'
	})
	Mode = AutoDig:CreateDropdown({
		Name = 'Mode',
		List = {'Cursor', 'Trench'},
		Default = 'Cursor',
		Function = function(val)
			if Range and Range.Object then
				Range.Object.Visible = val == 'Cursor'
			end
		end
	})
	Range = AutoDig:CreateSlider({
		Name = 'Range',
		Min = 4,
		Max = 25,
		Default = 12,
		Decimal = 1
	})
	Delay = AutoDig:CreateSlider({
		Name = 'Delay',
		Min = 0.05,
		Max = 1,
		Default = 0.25,
		Decimal = 100
	})
	AutoEquip = AutoDig:CreateToggle({
		Name = 'Auto Equip',
		Default = false
	})
	OnlyTerrain = AutoDig:CreateToggle({
		Name = 'Only Terrain',
		Default = true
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
	local HeadAccessory
	local TorsoAccessory
	local CapeAccessory
	local ArmAccessory
	local MedalAccessory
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
				local hum = char:FindFirstChildOfClass('Humanoid')
				if hum then
					pcall(function()
						hum:AddAccessory(acc)
					end)
				else
					acc.Parent = char
				end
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
	
					for _, old in char:GetChildren() do
						if old.Name == 'Hat' or (old:IsA('Accessory') and old:GetAttribute('Hat') == true) then
							old:Destroy()
						end
					end
	
					if Hat.Value ~= 'Default' then
	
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
	
					local oldWebbing = char:FindFirstChild('Webbing')
					if oldWebbing then oldWebbing:Destroy() end
					if WebbingToggle.Enabled and roleFolder:FindFirstChild('Webbing') and roleFolder.Webbing.Value then
						local newWebbing = roleFolder.Webbing.Value:Clone()
						newWebbing.Name = 'Webbing'
						attachAccessory(char, newWebbing)
					end
	
					local oldArmor = char:FindFirstChild('Armor')
					if oldArmor then oldArmor:Destroy() end
					if ArmorToggle.Enabled and nationFolder:FindFirstChild('Armor') and nationFolder.Armor.Value then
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
	
		-- Accessories System (Head, Torso, Cape, Arm, Medal)
		local cosmeticsFolder = Customization and Customization:FindFirstChild('Accessories') and Customization.Accessories:FindFirstChild('Cosmetics')
		if cosmeticsFolder then
			-- Head Accessory
			local oldHeadAcc = char:FindFirstChild('CustomHeadAccessory')
			if oldHeadAcc then oldHeadAcc:Destroy() end
			if HeadAccessory and HeadAccessory.Value ~= 'None' then
				local item = cosmeticsFolder:FindFirstChild(HeadAccessory.Value)
				if item and item:IsA('Accessory') then
					local clone = item:Clone()
					clone.Name = 'CustomHeadAccessory'
					attachAccessory(char, clone)
				end
			end
	
			-- Torso Accessory
			local oldTorsoAcc = char:FindFirstChild('CustomTorsoAccessory')
			if oldTorsoAcc then oldTorsoAcc:Destroy() end
			if TorsoAccessory and TorsoAccessory.Value ~= 'None' then
				local item = cosmeticsFolder:FindFirstChild(TorsoAccessory.Value)
				if item and item:IsA('Accessory') then
					local clone = item:Clone()
					clone.Name = 'CustomTorsoAccessory'
					attachAccessory(char, clone)
				end
			end
	
			-- Cape Accessory
			local oldCapeAcc = char:FindFirstChild('CustomCapeAccessory')
			if oldCapeAcc then oldCapeAcc:Destroy() end
			if CapeAccessory and CapeAccessory.Value ~= 'None' then
				local item = cosmeticsFolder:FindFirstChild(CapeAccessory.Value)
				if item and item:IsA('Accessory') then
					local clone = item:Clone()
					clone.Name = 'CustomCapeAccessory'
					attachAccessory(char, clone)
				end
			end
	
			-- Arm Accessory
			local oldArmAcc = char:FindFirstChild('CustomArmAccessory')
			if oldArmAcc then oldArmAcc:Destroy() end
			if ArmAccessory and ArmAccessory.Value ~= 'None' then
				local item = cosmeticsFolder:FindFirstChild(ArmAccessory.Value)
				if item and item:IsA('Accessory') then
					local clone = item:Clone()
					clone.Name = 'CustomArmAccessory'
					attachAccessory(char, clone)
				end
			end
	
			-- Medal Accessory
			local oldMedalAcc = char:FindFirstChild('CustomMedalAccessory')
			if oldMedalAcc then oldMedalAcc:Destroy() end
			if MedalAccessory and MedalAccessory.Value ~= 'None' then
				local item = cosmeticsFolder:FindFirstChild(MedalAccessory.Value)
				if item and item:IsA('Accessory') then
					local clone = item:Clone()
					clone.Name = 'CustomMedalAccessory'
					attachAccessory(char, clone)
				end
			end
		end
	
		-- Sync attributes on CustomizationSelections if present
		pcall(function()
			local customSelections = lplr:FindFirstChild('CustomizationSelections')
			if customSelections then
				local headAcc = customSelections:FindFirstChild('HeadAccessories')
				if headAcc and HeadAccessory and HeadAccessory.Value ~= 'None' then
					headAcc:SetAttribute('Cosmetic1', HeadAccessory.Value)
				end
				local torsoAcc = customSelections:FindFirstChild('TorsoAccessories')
				if torsoAcc then
					if TorsoAccessory and TorsoAccessory.Value ~= 'None' then
						torsoAcc:SetAttribute('Cosmetic1', TorsoAccessory.Value)
					end
					if CapeAccessory and CapeAccessory.Value ~= 'None' then
						torsoAcc:SetAttribute('Cosmetic2', CapeAccessory.Value)
					end
				end
				local armAcc = customSelections:FindFirstChild('ArmAccessories')
				if armAcc and ArmAccessory and ArmAccessory.Value ~= 'None' then
					armAcc:SetAttribute('Cosmetic1', ArmAccessory.Value)
				end
				local medalAcc = customSelections:FindFirstChild('MedalAccessories')
				if medalAcc and MedalAccessory and MedalAccessory.Value ~= 'None' then
					medalAcc:SetAttribute('Cosmetic1', MedalAccessory.Value)
				end
			end
		end)
	
		local oldGhillie = char:FindFirstChild('GhillieSuit')
		if oldGhillie then oldGhillie:Destroy() end
		if GhillieToggle.Enabled then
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
		Tooltip = 'Change your player uniform, hat, face, facial hair, accessories, weapon skin, and armor.'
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
	
	HeadAccessory = CustomizationChanger:CreateDropdown({
		Name = 'Head Accessory',
		List = {
			'None',
			'Gasmask',
			'M2GasMask',
			'Tipo Ad Imbuto GasMask',
			'Balaclava',
			'Bandana',
			'Goggles',
			'Aviation Goggles',
			'Inuit Snow Goggles',
			"Dead Men's Goggles",
			"Dead Men's Mask",
			'HalloweenSkullMask',
			'SplatterMask',
			'Glasses',
			'Monocle',
			'Eyepatch',
			'Eye Bandage',
			'Jaw Bandage',
			'Wheat',
			'Woven Helmet'
		},
		Default = 'None',
		Function = function()
			if CustomizationChanger.Enabled then
				applyCustomization()
			end
		end
	})
	
	TorsoAccessory = CustomizationChanger:CreateDropdown({
		Name = 'Torso Accessory',
		List = {
			'None',
			'LeatherJerkin',
			'Chest Bandage',
			'Stomach Bandage',
			'Scarf Large',
			'Scarf Small',
			'Fourragere Red',
			'Fourragere Red&Green',
			'Fourragere Yellow&Green',
			'Bratwurst Bandolier',
			'GrenadePouches'
		},
		Default = 'None',
		Function = function()
			if CustomizationChanger.Enabled then
				applyCustomization()
			end
		end
	})
	
	CapeAccessory = CustomizationChanger:CreateDropdown({
		Name = 'Cape Accessory',
		List = {
			'None',
			'Cape',
			'Black Pelt Cape',
			'Grizzly Pelt Cape',
			'Polar Pelt Cape',
			'HalloweenTatteredCape',
			'Season1 Royal Cape',
			'USIndependenceCape',
			'OvercoatCape',
			"Dead Men's Cape"
		},
		Default = 'None',
		Function = function()
			if CustomizationChanger.Enabled then
				applyCustomization()
			end
		end
	})
	
	ArmAccessory = CustomizationChanger:CreateDropdown({
		Name = 'Arm Accessory',
		List = {
			'None',
			'Glove Left',
			'Glove Right',
			'Wrist Watch',
			'Left Arm Bandage',
			'Right Arm Bandage'
		},
		Default = 'None',
		Function = function()
			if CustomizationChanger.Enabled then
				applyCustomization()
			end
		end
	})
	
	MedalAccessory = CustomizationChanger:CreateDropdown({
		Name = 'Medal Accessory',
		List = {
			'None',
			'Service Medal',
			'GoldValorAccessory',
			'SilverValorAccessory',
			'Gold Aiguillette'
		},
		Default = 'None',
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