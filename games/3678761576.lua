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