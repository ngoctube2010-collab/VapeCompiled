local run = function(func)
	func()
end
local cloneref = cloneref or function(obj)
	return obj
end

local vapeEvents = setmetatable({}, {
	__index = function(self, index)
		self[index] = Instance.new('BindableEvent')
		return self[index]
	end
})

local playersService = cloneref(game:GetService('Players'))
local inputService = cloneref(game:GetService('UserInputService'))
local replicatedStorage = cloneref(game:GetService('ReplicatedStorage'))
local replicatedFirst = cloneref(game:GetService('ReplicatedFirst'))
local collectionService = cloneref(game:GetService('CollectionService'))
local textChatService = cloneref(game:GetService('TextChatService'))
local runService = cloneref(game:GetService('RunService'))
local guiService = cloneref(game:GetService('GuiService'))
local coreGui = cloneref(game:GetService('CoreGui'))
local contextActionService = cloneref(game:GetService('ContextActionService'))

local gameCamera = workspace.CurrentCamera
local lplr = playersService.LocalPlayer
local vape = shared.vape
local entitylib = vape.Libraries.entity
local whitelist = vape.Libraries.whitelist
local prediction = vape.Libraries.prediction
local targetinfo = vape.Libraries.targetinfo
local sessioninfo = vape.Libraries.sessioninfo
local getfontbounds = vape.Libraries.getfontbounds

local sg = {}
local VelocityTracker = {Entries = setmetatable({}, {__mode = 'k'})}
local clickQueue = {}
local clickThread = nil

local function canClickButton(target)
	if (not target.Visible) and (not guiService.MenuIsOpen) then
		return false
	end

	local pos = target.AbsolutePosition + target.AbsoluteSize / 2
	if gethui and gethui():IsA('BasePlayerGui') then
		for _, obj in gethui():GetGuiObjectsAtPosition(pos.X, pos.Y) do
			if obj:IsA('GuiButton') then
				return obj == target
			end
		end
	end

	for _, obj in coreGui:GetGuiObjectsAtPosition(pos.X, pos.Y) do
		if obj:IsA('GuiButton') then
			return obj == target
		end
	end

	for _, obj in lplr.PlayerGui:GetGuiObjectsAtPosition(pos.X, pos.Y) do
		if obj:IsA('GuiButton') then
			return obj == target
		end
	end

	return false
end

local function clickButton(obj)
	if not (obj and obj:IsA('TextButton')) then
		return
	end

	if not table.find(clickQueue, obj) then
		table.insert(clickQueue, obj)

		if not clickThread then
			task.spawn(function()
				clickThread = coroutine.running()

				repeat
					local i, button = next(clickQueue)
					if i then
						table.remove(clickQueue, i)

						if canClickButton(button) then
							local cPos = (button.AbsolutePosition + button.AbsoluteSize / 2) + guiService:GetGuiInset()

							if inputService.TouchEnabled then
								vim:SendTouchEvent(0, 0, cPos.X, cPos.Y)
								vim:SendTouchEvent(0, 2, cPos.X, cPos.Y)
							else
								vim:SendMouseButtonEvent(cPos.X, cPos.Y, 0, true, gui, 0)
								vim:SendMouseButtonEvent(cPos.X, cPos.Y, 0, false, gui, 0)
							end

							task.wait(0.016)
						end
					else
						clickThread = nil
						break
					end
				until false
			end)
		end
	end
end

local function getCaller()
	for i = 1, 7 do
		if debug.validlevel(i) and not isexecutorclosure(debug.info(i, 'f')) then
			return debug.info(i, 'ns')
		end
	end
end

local function hideStack()
	if setstackhidden then
		local ffunctions = {debug.info(1, 'f'), debug.info(2, 'f'), debug.info(3, 'f'), debug.info(4, 'f'), debug.info(5, 'f')}
		for _, func in ffunctions do
			if isexecutorclosure(func) then
				setstackhidden(func, true)
			end
		end

		table.clear(ffunctions)
	end
end

local function isFriend(plr, recolor)
	if vape.Categories.Friends.Options['Use friends'].Enabled then
		local friend = table.find(vape.Categories.Friends.ListEnabled, plr.Name) and true
		if recolor then
			friend = friend and vape.Categories.Friends.Options['Recolor visuals'].Enabled
		end
		return friend
	end
	return nil
end

local function isTarget(plr)
	return table.find(vape.Categories.Targets.ListEnabled, plr.Name) and true
end

local function notif(...)
	return vape:CreateNotification(...)
end

local function removeTags(str)
	str = str:gsub('<br%s*/>', '\n')
	return (str:gsub('<[^<>]->', ''))
end

local function safeget(...)
	local args = {...}
	local obj = table.remove(args, 1)

	for index, dir in args do
		obj = rawget(obj, dir)

		if not obj then
			return nil
		end
	end

	return obj
end

local function argCheck(expected, ...)
	if select('#', ...) > #expected then
		return false
	end

	for index, value in {...} do
		if not table.find(expected[index], typeof(value)) then
			return false
		end
	end

	return true
end

run(function()
	local function waitForChildOfType(obj, name, timeout, prop, namecheck)
		local expireTime = os.clock() + timeout

		repeat
			local result = prop and obj[name] or obj:FindFirstChildWhichIsA(name)
			if result and namecheck then
				if result.Name ~= namecheck then
					result = nil
				end
			end

			if result then
				return cloneref(result)
			end

			task.wait()
		until expireTime < os.clock()
	end

	entitylib.getUpdateConnections = function(entity)
		local hum = entity.Humanoid
		return {
			hum:GetPropertyChangedSignal('Health'),
			hum:GetPropertyChangedSignal('MaxHealth'),
			entity.Character:GetAttributeChangedSignal('Armor'),
			{
				Connect = function()
					entity.Friend = entity.Player and isFriend(entity.Player) or nil
					entity.Target = entity.Player and isTarget(entity.Player) or nil
					return {
						Disconnect = function() end
					}
				end
			}
		}
	end

	entitylib.targetCheck = function(entity)
		if entity.NPC then return true end
		if isFriend(entity.Player) then return false end
		if not select(2, whitelist:get(entity.Player)) then return false end
		return true
	end

	entitylib.isVulnerable = function(entity)
		return entity.Health > 0 and not entity.Character.FindFirstChildWhichIsA(entity.Character, 'ForceField')
	end

	entitylib.addEntity = function(char, plr, teamfunc, spawntime)
		if not char then
			return
		end

		entitylib.EntityThreads[char] = task.spawn(function()
			local hum = waitForChildOfType(char, 'Humanoid', 10)
			local humrootpart = hum and waitForChildOfType(hum, 'RootPart', workspace.StreamingEnabled and math.huge or 10, true, 'HumanoidRootPart')
			local head = cloneref(char:WaitForChild('Head', 10) or humrootpart or workspace)

			if hum and humrootpart then
				local entity = {
					Connections = {},
					Character = char,
					Health = hum.Health + (char:GetAttribute('Armor') or 0),
					Head = head,
					Humanoid = hum,
					HumanoidRootPart = humrootpart,
					HipHeight = hum.HipHeight + (humrootpart.Size.Y / 2) + (hum.RigType == Enum.HumanoidRigType.R6 and 2 or 0),
					MaxHealth = hum.MaxHealth,
					NPC = plr == nil,
					Player = plr,
					RootPart = humrootpart,
					SpawnTime = spawntime or 0,
					TeamCheck = teamfunc
				}

				if plr == lplr then
					entitylib.character = entity
					entitylib.isAlive = true
					entitylib.Events.LocalAdded:Fire(entity)
				else
					entity.Targetable = entitylib.targetCheck(entity)

					for _, connection in entitylib.getUpdateConnections(entity) do
						table.insert(entity.Connections, connection:Connect(function()
							entity.Health = hum.Health + (char:GetAttribute('Armor') or 0)
							entity.MaxHealth = hum.MaxHealth
							entitylib.Events.EntityUpdated:Fire(entity)
						end))
					end

					table.insert(entitylib.List, entity)
					entitylib.Events.EntityAdded:Fire(entity)
				end
			end

			entitylib.EntityThreads[char] = nil
		end)
	end

	local oldstart = entitylib.start
	local function customEntity(entity)
		local plr = playersService:GetPlayerByUserId(entity:GetAttribute('UserId'))
		if plr == nil then
			entitylib.addEntity(entity, plr)
		end
	end

	entitylib.start = function()
		oldstart()
		if entitylib.Running then
			for _, entity in collectionService:GetTagged('Contestant') do
				customEntity(entity)
			end

			table.insert(entitylib.Connections, collectionService:GetInstanceAddedSignal('Contestant'):Connect(customEntity))
			table.insert(entitylib.Connections, collectionService:GetInstanceRemovedSignal('Contestant'):Connect(function(entity)
				local plr = playersService:GetPlayerByUserId(entity:GetAttribute('UserId'))
				if plr == nil then
					entitylib.removeEntity(entity)
				end
			end))
		end
	end
end)
entitylib.start()

run(function()
	if not replicatedFirst:GetAttribute('BootDone') then
		repeat
			task.wait()
		until replicatedFirst:GetAttribute('BootDone') or vape.Loaded == nil

		if vape.Loaded == nil then
			return
		end
	end

	sg = {
		Sprint = require(lplr.PlayerScripts.Client.Combat.Sprint),
		Feedback = require(lplr.PlayerScripts.Client.Combat.Feedback),
		CameraController = require(lplr.PlayerScripts.Client.Controllers.CameraController)
	}

	vape:Clean(task.spawn(function()
		repeat
			for _, entity in entitylib.List do
				if not VelocityTracker.Entries[entity.RootPart] then
					VelocityTracker.Entries[entity.RootPart] = {}
				end

				local entry = VelocityTracker.Entries[entity.RootPart]
				repeat
					local _, obj = next(entry)
					if obj and (os.clock() - obj[2]) > 0.5 then
						table.remove(entry, 1)
					else
						break
					end
				until false

				table.insert(entry, {entity.RootPart.AssemblyLinearVelocity, os.clock()})
			end

			task.wait()
		until false
	end))

	vape:Clean(function()
		table.clear(clickQueue)

		if clickThread then
			task.cancel(clickThread)
			clickThread = nil
		end
	end)
end)

run(function()
	function VelocityTracker:Get(root, diff)
		local entry = self.Entries[root]

		if entry and diff then
			local final, count = Vector3.zero, 0
			local ctime = os.clock()

			for _, velo in entry do
				if (ctime - velo[2]) <= diff then
					final += velo[1]
					count += 1
				end
			end

			if count > 0 then
				final /= count
				return Vector3.new(final.X, root.AssemblyLinearVelocity.Y, final.Z)
			end
		end

		return root.AssemblyLinearVelocity
	end
end)

for _, v in {'AutoClicker', 'TriggerBot', 'HitBoxes', 'Killaura', 'AutoRejoin', 'Disabler', 'MurderMystery', 'Parkour', 'Wallhop'} do
	vape:Remove(v)
end

run(function()
	local SilentAim
	local old
	
	local function Hook(...)
		local res = table.pack(old(...))
		local entity = entitylib.EntityPosition({
			Part = 'RootPart',
			Range = 25,
			Players = true,
			Origin = res[1]
		})
	
		if entity then
			local cmag, closest = 9999, entity.RootPart.Position
			for _, part in entity.Character:GetChildren() do
				if part:IsA('BasePart') then
					local pos = part:GetClosestPointOnSurface(res[1])
					local mag = (pos - res[1]).Magnitude
					if mag < cmag then
						closest, cmag = pos, mag
					end
				end
			end
	
			targetinfo.Targets[entity] = os.clock() + 1
			res[2] = CFrame.lookAt(res[1], closest).LookVector * res[2].Magnitude
		end
	
		return unpack(res, 1, res.n)
	end
	
	SilentAura = vape.Categories.Combat:CreateModule({
		Name = 'SilentAura',
		Function = function(callback)
			if callback then
				old = hookfunction(sg.CameraController.aim, function(...)
					return Hook(...)
				end)
			else
				if old then
					restorefunction(sg.CameraController.aim)
					old = nil
				end
			end
		end,
		Tooltip = 'silly'
	})
end)

run(function()
	local Sprint
	
	Sprint = vape.Categories.Combat:CreateModule({
		Name = 'Sprint',
		Function = function(callback)
			if callback then
				repeat
					if not debug.getupvalue(sg.Sprint.set, 3) then
						sg.Sprint.set('key', true)
					end
	
					task.wait(0.05)
				until not Sprint.Enabled
			end
		end,
		Tooltip = 'Sets your sprinting to true.'
	})
end)

run(function()
	local Velocity
	local Chance
	local Targeting
	local rand, old = Random.new()
	
	local function velocityFunction(...)
		if rand:NextNumber(0, 100) > Chance.Value then return old(...) end
	
		local args = table.pack(...)
		local check = (not Targeting.Enabled) or entitylib.EntityPosition({
			Range = 50,
			Part = 'RootPart',
			Players = true
		})
	
		if check then
			return
		end
	
		return old(unpack(args, 1, args.n))
	end
	
	Velocity = vape.Categories.Combat:CreateModule({
		Name = 'Velocity',
		Function = function(callback)
			if callback then
				old = hookfunction(debug.getupvalue(sg.Feedback.hurt, 7), function(...)
					return velocityFunction(...)
				end)
			else
				if old then
					restorefunction(debug.getupvalue(sg.Feedback.hurt, 7))
					old = nil
				end
			end
		end,
		Tooltip = 'Reduces knockback taken'
	})
	Horizontal = Velocity:CreateSlider({
		Name = 'Horizontal',
		Min = 0,
		Max = 100,
		Default = 0,
		Suffix = '%'
	})
	Vertical = Velocity:CreateSlider({
		Name = 'Vertical',
		Min = 0,
		Max = 100,
		Default = 0,
		Suffix = '%'
	})
	Chance = Velocity:CreateSlider({
		Name = 'Chance',
		Min = 0,
		Max = 100,
		Default = 100,
		Suffix = '%'
	})
	Targeting = Velocity:CreateToggle({Name = 'Only when targeting'})
end)

run(function()
	local Killaura
	local Targets
	local CPS
	local SwingRange
	local AttackRange
	local AngleSlider
	local Max
	local Mouse
	local BoxSwingColor
	local BoxAttackColor
	local ParticleTexture
	local ParticleColor1
	local ParticleColor2
	local ParticleSize
	local Face
	
	local _, vim = pcall(function()
		return cloneref(game:GetService('VirtualInputManager'))
	end)
	
	local HudLayout, TouchKeys
	pcall(function()
		HudLayout = require(replicatedStorage.Shared.Logic.HudLayout)
		TouchKeys = require(replicatedStorage.Client.TouchKeys)
	end)
	
	local Particles, Boxes, AttackDelay = {}, {}, os.clock()
	local currentTarget
	local oldAim
	local cachedAttackBtn
	
	local function getClosestPoint(entity, origin)
		local cmag, closest = math.huge, entity.RootPart.Position
		for _, part in entity.Character:GetChildren() do
			if part:IsA('BasePart') then
				local pos = part:GetClosestPointOnSurface(origin)
				local mag = (pos - origin).Magnitude
				if mag < cmag then
					closest, cmag = pos, mag
				end
			end
		end
		return closest
	end
	
	local function getLayoutAttackCenter()
		if not (HudLayout and TouchKeys) then
			return nil
		end
	
		local ok, layout = pcall(function()
			return HudLayout.compute(TouchKeys.screen())
		end)
		local rect = ok and type(layout) == 'table' and layout.attack or nil
		if type(rect) == 'table' and rect.x and rect.y and rect.w and rect.h then
			return rect
		end
	
		return nil
	end
	
	local function findTouchAttackButton()
		if cachedAttackBtn and cachedAttackBtn:IsDescendantOf(lplr.PlayerGui) and cachedAttackBtn.Visible then
			return cachedAttackBtn
		end
	
		cachedAttackBtn = nil
		local rect = getLayoutAttackCenter()
		local bestByPos
	
		for _, obj in lplr.PlayerGui:GetDescendants() do
			if obj:IsA('GuiButton') and obj.Visible then
				local full = obj:GetFullName():lower()
				if full:find('attack') or full:find('swing') or full:find('hit') or full:find('slash') or full:find('melee') then
					cachedAttackBtn = obj
					return obj
				end
	
				for _, child in obj:GetChildren() do
					if child:IsA('TextLabel') then
						local txt = child.Text:lower()
						if txt == 'attack' or txt == 'swing' or txt == 'hit' then
							cachedAttackBtn = obj
							return obj
						end
					end
				end
	
				if rect and not bestByPos then
					local pos = obj.AbsolutePosition
					if math.abs(pos.X - rect.x) <= 8 and math.abs(pos.Y - rect.y) <= 8 and obj.AbsoluteSize.X >= 20 then
						bestByPos = obj
					end
				end
			end
		end
	
		if bestByPos then
			cachedAttackBtn = bestByPos
			return bestByPos
		end
	
		return nil
	end
	
	local function triggerSwing()
		if guiService.MenuIsOpen then
			return
		end
		if vape.gui and vape.gui.ScaledGui and vape.gui.ScaledGui.ClickGui.Visible then
			return
		end
	
		if inputService.TouchEnabled then
			local btn = findTouchAttackButton()
			if btn then
				if vim then
					local sgGui = btn:FindFirstAncestorOfClass('ScreenGui')
					local inset = (sgGui and sgGui.IgnoreGuiInset) and Vector2.zero or guiService:GetGuiInset()
					local cPos = btn.AbsolutePosition + btn.AbsoluteSize / 2 + inset
					vim:SendTouchEvent(5, 0, cPos.X, cPos.Y)
					task.wait(0.016)
					vim:SendTouchEvent(5, 2, cPos.X, cPos.Y)
					return
				elseif firesignal then
					pcall(firesignal, btn.Activated)
					return
				end
			end
	
			local rect = getLayoutAttackCenter()
			if rect and vim then
				local cx, cy = rect.x + rect.w / 2, rect.y + rect.h / 2
				vim:SendTouchEvent(5, 0, cx, cy)
				task.wait(0.016)
				vim:SendTouchEvent(5, 2, cx, cy)
				return
			end
		end
	
		local activeCheck = isrbxactive or iswindowactive
		if not inputService.TouchEnabled and mouse1click and (not activeCheck or activeCheck()) then
			mouse1click()
		elseif vim then
			local vp = gameCamera.ViewportSize
			local x, y = vp.X / 2, vp.Y / 2
			vim:SendMouseButtonEvent(x, y, 0, true, game, 0)
			task.wait(0.016)
			vim:SendMouseButtonEvent(x, y, 0, false, game, 0)
		end
	end
	
	local function hookAim(...)
		local res = table.pack(oldAim(...))
		local target = currentTarget
	
		if target and target.Character and target.RootPart and target.Health > 0 then
			local closest = getClosestPoint(target, res[1])
			targetinfo.Targets[target] = os.clock() + 1
			res[2] = CFrame.lookAt(res[1], closest).LookVector * res[2].Magnitude
		end
	
		return unpack(res, 1, res.n)
	end
	
	Killaura = vape.Categories.Blatant:CreateModule({
		Name = 'Killaura',
		Function = function(callback)
			if callback then
				if sg and sg.CameraController and sg.CameraController.aim then
					oldAim = hookfunction(sg.CameraController.aim, function(...)
						return hookAim(...)
					end)
				end
	
				repeat
					local attacked = {}
					local allow = entitylib.isAlive and (not Mouse.Enabled or inputService.TouchEnabled or inputService:IsMouseButtonPressed(0))
	
					if allow then
						local entities = entitylib.AllPosition({
							Range = SwingRange.Value,
							Wallcheck = Targets.Walls.Enabled or nil,
							Part = 'RootPart',
							Players = Targets.Players.Enabled,
							NPCs = Targets.NPCs.Enabled,
							Limit = Max.Value
						})
	
						if #entities > 0 then
							local localPos = entitylib.character.RootPart.Position
							local localFacing = entitylib.character.RootPart.CFrame.LookVector * Vector3.new(1, 0, 1)
	
							for _, entity in entities do
								local delta = entity.RootPart.Position - localPos
								local flat = delta * Vector3.new(1, 0, 1)
								if flat.Magnitude > 0.001 and localFacing.Magnitude > 0.001 then
									local angle = math.abs(localFacing:Angle(flat))
									if angle > (math.rad(AngleSlider.Value) / 2) then
										continue
									end
								end
	
								targetinfo.Targets[entity] = os.clock() + 1
								table.insert(attacked, {
									Entity = entity,
									Check = delta.Magnitude > AttackRange.Value and BoxSwingColor or BoxAttackColor
								})
							end
						end
					end
	
					currentTarget = attacked[1] and attacked[1].Entity or nil
	
					if attacked[1] and (attacked[1].Entity.RootPart.Position - entitylib.character.RootPart.Position).Magnitude <= AttackRange.Value then
						if AttackDelay < os.clock() then
							AttackDelay = os.clock() + (1 / CPS.GetRandomValue())
							task.spawn(triggerSwing)
						end
					end
	
					for index, box in Boxes do
						box.Adornee = attacked[index] and attacked[index].Entity.RootPart or nil
						if box.Adornee then
							box.Color3 = Color3.fromHSV(attacked[index].Check.Hue, attacked[index].Check.Sat, attacked[index].Check.Value)
							box.Transparency = 1 - attacked[index].Check.Opacity
						end
					end
	
					for index, particle in Particles do
						particle.Position = attacked[index] and attacked[index].Entity.RootPart.Position or Vector3.new(math.huge, math.huge, math.huge)
						particle.Parent = attacked[index] and gameCamera or nil
					end
	
					if Face.Enabled and attacked[1] and entitylib.isAlive then
						local vec = attacked[1].Entity.RootPart.Position * Vector3.new(1, 0, 1)
						entitylib.character.RootPart.CFrame = CFrame.lookAt(entitylib.character.RootPart.Position, Vector3.new(vec.X, entitylib.character.RootPart.Position.Y + 0.01, vec.Z))
					end
	
					task.wait()
				until not Killaura.Enabled
			else
				currentTarget = nil
	
				if oldAim and sg and sg.CameraController and sg.CameraController.aim then
					restorefunction(sg.CameraController.aim)
					oldAim = nil
				end
	
				for _, box in Boxes do
					box.Adornee = nil
				end
	
				for _, particle in Particles do
					particle.Parent = nil
				end
			end
		end,
		Tooltip = 'Attack players around you\nwithout aiming at them.'
	})
	Targets = Killaura:CreateTargets({
		Players = true
	})
	CPS = Killaura:CreateRangeSlider({
		Name = 'Attacks per Second',
		Min = 1,
		Max = 20,
		DefaultMin = 8,
		DefaultMax = 12
	})
	SwingRange = Killaura:CreateSlider({
		Name = 'Swing range',
		Min = 1,
		Max = 30,
		Default = 14,
		Suffix = function(val)
			return val == 1 and 'stud' or 'studs'
		end
	})
	AttackRange = Killaura:CreateSlider({
		Name = 'Attack range',
		Min = 1,
		Max = 30,
		Default = 14,
		Suffix = function(val)
			return val == 1 and 'stud' or 'studs'
		end
	})
	AngleSlider = Killaura:CreateSlider({
		Name = 'Max angle',
		Min = 1,
		Max = 360,
		Default = 360
	})
	Max = Killaura:CreateSlider({
		Name = 'Max targets',
		Min = 1,
		Max = 10,
		Default = 10
	})
	Mouse = Killaura:CreateToggle({
		Name = 'Require mouse down'
	})
	Killaura:CreateToggle({
		Name = 'Show target',
		Function = function(callback)
			BoxSwingColor.Object.Visible = callback
			BoxAttackColor.Object.Visible = callback
	
			if callback then
				for i = 1, 10 do
					local box = Instance.new('BoxHandleAdornment')
					box.Adornee = nil
					box.AlwaysOnTop = true
					box.CFrame = CFrame.new(0, -0.5, 0)
					box.Size = Vector3.new(3, 5, 3)
					box.ZIndex = 0
					box.Parent = vape.holder
					Boxes[i] = box
				end
			else
				for _, box in Boxes do
					box:Destroy()
				end
				table.clear(Boxes)
			end
		end
	})
	BoxSwingColor = Killaura:CreateColorSlider({
		Name = 'Target Color',
		Darker = true,
		DefaultHue = 0.6,
		DefaultOpacity = 0.5,
		Visible = false
	})
	BoxAttackColor = Killaura:CreateColorSlider({
		Name = 'Attack Color',
		Darker = true,
		DefaultOpacity = 0.5,
		Visible = false
	})
	Killaura:CreateToggle({
		Name = 'Target particles',
		Function = function(callback)
			ParticleTexture.Object.Visible = callback
			ParticleColor1.Object.Visible = callback
			ParticleColor2.Object.Visible = callback
			ParticleSize.Object.Visible = callback
	
			if callback then
				for i = 1, 10 do
					local part = Instance.new('Part')
					part.Size = Vector3.new(2, 4, 2)
					part.Anchored = true
					part.CanCollide = false
					part.Transparency = 1
					part.CanQuery = false
					part.Parent = Killaura.Enabled and gameCamera or nil
					local particles = Instance.new('ParticleEmitter')
					particles.Brightness = 1.5
					particles.Size = NumberSequence.new(ParticleSize.Value)
					particles.Shape = Enum.ParticleEmitterShape.Sphere
					particles.Texture = ParticleTexture.Value
					particles.Transparency = NumberSequence.new(0)
					particles.Lifetime = NumberRange.new(0.4)
					particles.Speed = NumberRange.new(16)
					particles.Rate = 128
					particles.Drag = 16
					particles.ShapePartial = 1
					particles.Color = ColorSequence.new({
						ColorSequenceKeypoint.new(0, Color3.fromHSV(ParticleColor1.Hue, ParticleColor1.Sat, ParticleColor1.Value)),
						ColorSequenceKeypoint.new(1, Color3.fromHSV(ParticleColor2.Hue, ParticleColor2.Sat, ParticleColor2.Value))
					})
					particles.Parent = part
					Particles[i] = part
				end
			else
				for _, particle in Particles do
					particle:Destroy()
				end
				table.clear(Particles)
			end
		end
	})
	ParticleTexture = Killaura:CreateTextBox({
		Name = 'Texture',
		Default = 'rbxassetid://14736249347',
		Function = function()
			for _, particle in Particles do
				particle.ParticleEmitter.Texture = ParticleTexture.Value
			end
		end,
		Darker = true,
		Visible = false
	})
	ParticleColor1 = Killaura:CreateColorSlider({
		Name = 'Color Begin',
		Function = function(hue, sat, val)
			for _, particle in Particles do
				particle.ParticleEmitter.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromHSV(hue, sat, val)),
					ColorSequenceKeypoint.new(1, Color3.fromHSV(ParticleColor2.Hue, ParticleColor2.Sat, ParticleColor2.Value))
				})
			end
		end,
		Darker = true,
		Visible = false
	})
	ParticleColor2 = Killaura:CreateColorSlider({
		Name = 'Color End',
		Function = function(hue, sat, val)
			for _, particle in Particles do
				particle.ParticleEmitter.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromHSV(ParticleColor1.Hue, ParticleColor1.Sat, ParticleColor1.Value)),
					ColorSequenceKeypoint.new(1, Color3.fromHSV(hue, sat, val))
				})
			end
		end,
		Darker = true,
		Visible = false
	})
	ParticleSize = Killaura:CreateSlider({
		Name = 'Size',
		Min = 0,
		Max = 1,
		Default = 0.2,
		Decimal = 100,
		Function = function(val)
			for _, particle in Particles do
				particle.ParticleEmitter.Size = NumberSequence.new(val)
			end
		end,
		Darker = true,
		Visible = false
	})
	Face = Killaura:CreateToggle({
		Name = 'Face target'
	})
	
end)

run(function()
	local AutoChest
	local Mode
	local Range
	local Delay
	
	local Reveal = nil
	do
		local sharedFolder = replicatedStorage:FindFirstChild('Shared')
		local logicFolder = sharedFolder and sharedFolder:FindFirstChild('Logic')
		local revealModule = logicFolder and logicFolder:FindFirstChild('Reveal')
		if revealModule then
			local ok, mod = pcall(require, revealModule)
			if ok then
				Reveal = mod
			end
		end
	end
	
	local function getChestId(obj)
		if not obj or not obj:IsA('Model') then
			return nil
		end
	
		local id = obj:GetAttribute('ChestId') or obj:GetAttribute('Id') or obj:GetAttribute('id')
		if type(id) == 'string' and id ~= '' then
			return id
		end
	
		local primary = obj.PrimaryPart
		if primary then
			local pid = primary:GetAttribute('ChestId') or primary:GetAttribute('Id') or primary:GetAttribute('id')
			if type(pid) == 'string' and pid ~= '' then
				return pid
			end
		end
	
		if obj:HasTag('Chest') or obj:GetAttribute('State') ~= nil or obj:GetAttribute('Kind') ~= nil or obj:FindFirstChild('Hinge') or (primary and primary:FindFirstChild('PromptAt')) then
			if obj.Name ~= 'Chest' and obj.Name ~= '' then
				return obj.Name
			end
		end
	
		return nil
	end
	
	local function getChestPosition(obj)
		if obj.PrimaryPart then
			return obj.PrimaryPart.Position
		end
		return obj:GetPivot().Position
	end
	
	local function takeWithWait(chestTake, chestId, index, item, cards)
		local ok, reason = chestTake:InvokeServer(chestId, index, item)
		if not ok and reason == 'NotYet' then
			local waitTime = 0.2
			if Reveal and type(cards) == 'table' then
				local minOk, minSec = pcall(Reveal.serverMinSeconds, cards)
				if minOk and type(minSec) == 'number' and minSec > 0 then
					waitTime = minSec + 0.05
				end
			end
	
			local deadline = os.clock() + math.max(waitTime + 1.5, 8)
			local waited = false
			repeat
				if not waited and waitTime > 0.2 then
					waited = true
					local target = os.clock() + waitTime
					while AutoChest.Enabled and entitylib.isAlive and os.clock() < target do
						task.wait(0.05)
					end
				else
					task.wait(0.1)
				end
	
				if not AutoChest.Enabled or not entitylib.isAlive then
					return false, 'Cancelled'
				end
	
				ok, reason = chestTake:InvokeServer(chestId, index, item)
			until ok or reason ~= 'NotYet' or os.clock() >= deadline
		end
	
		return ok, reason
	end
	
	local function lootChest(remotes, chestId)
		local chestOpen = remotes:FindFirstChild('ChestOpen')
		local chestTake = remotes:FindFirstChild('ChestTake')
		local chestClose = remotes:FindFirstChild('ChestClose')
		if not (chestOpen and chestTake) then
			return 'MissingRemotes'
		end
	
		local ok, reason, data = chestOpen:InvokeServer(chestId)
		if not ok then
			return reason or 'Failed'
		end
	
		local cards = type(data) == 'table' and data.cards or nil
		local takeOk, takeReason = takeWithWait(chestTake, chestId, 0, nil, cards)
	
		if Mode.Value == 'All' and type(cards) == 'table' and takeReason ~= 'Empty' and takeReason ~= 'TooFar' and takeReason ~= 'NotFound' and takeReason ~= 'Cancelled' then
			for index, card in cards do
				if not AutoChest.Enabled or not entitylib.isAlive then
					break
				end
				if type(card) == 'table' and not card.taken and type(card.item) == 'string' then
					local cardOk, cardReason = takeWithWait(chestTake, chestId, index, card.item, cards)
					if not cardOk and (cardReason == 'Empty' or cardReason == 'TooFar' or cardReason == 'NotFound' or cardReason == 'Full') then
						if cardReason == 'Empty' or cardReason == 'TooFar' or cardReason == 'NotFound' then
							break
						end
					end
				end
			end
		end
	
		if chestClose then
			pcall(function()
				chestClose:FireServer(chestId)
			end)
		end
	
		return takeOk and 'Success' or (takeReason or 'Done')
	end
	
	AutoChest = vape.Categories.World:CreateModule({
		Name = 'AutoChest',
		Function = function(callback)
			if callback then
				local chests = {}
				local cooldowns = {}
	
				local function addChest(obj)
					local id = getChestId(obj)
					if id then
						chests[obj] = id
					end
				end
	
				for _, obj in workspace:GetDescendants() do
					addChest(obj)
				end
	
				AutoChest:Clean(workspace.DescendantAdded:Connect(addChest))
				AutoChest:Clean(workspace.DescendantRemoving:Connect(function(obj)
					chests[obj] = nil
				end))
				AutoChest:Clean(function()
					table.clear(chests)
					table.clear(cooldowns)
				end)
	
				repeat
					local remotes = replicatedStorage:FindFirstChild('Remotes')
					if entitylib.isAlive and remotes then
						local origin = (entitylib.character.Head or entitylib.character.RootPart).Position
						local now = os.clock()
						local bestChest, bestId, bestDist = nil, nil, Range.Value
	
						for obj, id in chests do
							if obj.Parent and obj:GetAttribute('Locked') ~= true and obj:GetAttribute('State') ~= 'empty' then
								if (cooldowns[id] or 0) <= now then
									local dist = (origin - getChestPosition(obj)).Magnitude
									if dist <= bestDist then
										bestDist = dist
										bestChest = obj
										bestId = id
									end
								end
							end
						end
	
						if bestChest and bestId then
							local status = lootChest(remotes, bestId)
							if status == 'Success' or status == 'None' then
								cooldowns[bestId] = os.clock() + 3
							elseif status == 'Empty' or status == 'Locked' or status == 'Claimed' or status == 'NotReady' then
								cooldowns[bestId] = os.clock() + 1.5
							elseif status == 'NotFound' then
								cooldowns[bestId] = os.clock() + 10
							else
								cooldowns[bestId] = os.clock() + 0.5
							end
						end
					end
	
					task.wait(math.max(0.05, Delay.Value))
				until not AutoChest.Enabled
			end
		end,
		Tooltip = 'Automatically opens and loots nearby chests.'
	})
	Mode = AutoChest:CreateDropdown({
		Name = 'Mode',
		List = {'Upgrades', 'All'}
	})
	Range = AutoChest:CreateSlider({
		Name = 'Range',
		Min = 1,
		Max = 15,
		Default = 10,
		Suffix = 'studs'
	})
	Delay = AutoChest:CreateSlider({
		Name = 'Delay',
		Min = 0,
		Max = 1,
		Decimal = 10,
		Default = 0.3,
		Suffix = 's'
	})
	
end)