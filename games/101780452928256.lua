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
local collectionService = cloneref(game:GetService('CollectionService'))
local proximityPromptService = cloneref(game:GetService('ProximityPromptService'))

local gameCamera = workspace.CurrentCamera
local lplr = playersService.LocalPlayer

local vape = shared.vape
local entitylib = vape.Libraries.entity
local targetinfo = vape.Libraries.targetinfo

local ls = {}
shared.vapeLootScoot = ls

ls.tierOrder = {
	Common = 1,
	Uncommon = 2,
	Rare = 3,
	Epic = 4,
	Legendary = 5,
	Exclusive = 6,
	Contraband = 7
}

ls.minTierMap = {
	['All'] = 1,
	['Uncommon+'] = 2,
	['Rare+'] = 3,
	['Epic+'] = 4,
	['Legendary+'] = 5,
	['Exclusive+'] = 6,
	['Contraband'] = 7
}

ls.tierColors = {
	Common = Color3.fromRGB(220, 220, 220),
	Uncommon = Color3.fromRGB(115, 220, 115),
	Rare = Color3.fromRGB(90, 165, 255),
	Epic = Color3.fromRGB(185, 100, 255),
	Legendary = Color3.fromRGB(255, 185, 60),
	Exclusive = Color3.fromRGB(255, 95, 160),
	Contraband = Color3.fromRGB(255, 65, 65),
	Gun = Color3.fromRGB(255, 225, 110),
	Tape = Color3.fromRGB(120, 240, 255)
}

local Pistol1911 = replicatedStorage:WaitForChild('Pistol1911', 10) or replicatedStorage:FindFirstChild('Pistol1911')

task.spawn(function()
	if Pistol1911 then
		local sharedMod = Pistol1911:WaitForChild('PistolShared', 5)
		if sharedMod then
			local ok, mod = pcall(require, sharedMod)
			if ok and type(mod) == 'table' then
				ls.PistolShared = mod
			end
		end
	end

	local catalogMod = replicatedStorage:WaitForChild('LootCatalog', 5)
	if catalogMod then
		local ok, mod = pcall(require, catalogMod)
		if ok and type(mod) == 'table' then
			ls.LootCatalog = mod
		end
	end
end)

local enemyTags = {
	'Mutant',
	'Boss',
	'ChefBoss',
	'LifeguardBoss',
	'Mama',
	'Sipper'
}

local ignoredNpcTags = {
	'HireNPC',
	'Decoy',
	'SubAvoid'
}

function ls.isEnemyModel(model)
	if not model or not model:IsA('Model') then
		return false
	end

	for _, tag in ignoredNpcTags do
		if collectionService:HasTag(model, tag) then
			return false
		end
	end

	for _, tag in enemyTags do
		if collectionService:HasTag(model, tag) then
			return true
		end
	end

	if model:GetAttribute('Mutant') ~= nil or model:GetAttribute('Boss') ~= nil then
		return true
	end

	return false
end

function ls.getGunTool()
	local char = lplr.Character
	if not char then return nil end

	for _, child in char:GetChildren() do
		if child:IsA('Tool') then
			local gunId = child:GetAttribute('GunId')
			if gunId ~= nil then
				return child
			end
			if ls.PistolShared and ls.PistolShared.Guns and ls.PistolShared.Guns[child.Name] then
				return child
			end
		end
	end

	return char:FindFirstChildOfClass('Tool')
end

function ls.getGunStats(tool)
	if not tool or not ls.PistolShared then return nil end

	if type(ls.PistolShared.statsOf) == 'function' then
		local ok, stats = pcall(ls.PistolShared.statsOf, tool)
		if ok and type(stats) == 'table' then
			return stats
		end
	end

	local gunId = tool:GetAttribute('GunId') or tool.Name
	return ls.PistolShared.Guns and ls.PistolShared.Guns[gunId] or nil
end

function ls.passesThrough(part)
	if not part then return true end
	if ls.PistolShared and type(ls.PistolShared.passesThrough) == 'function' then
		local ok, res = pcall(ls.PistolShared.passesThrough, part)
		if ok then
			return res
		end
	end

	if part:IsA('BasePart') and part.Transparency >= 0.9 then
		return true
	end

	local parent = part.Parent
	while parent and parent ~= workspace do
		if collectionService:HasTag(parent, 'LootItem') or collectionService:HasTag(parent, 'LootTool') or parent.Name == 'LootAuraFx' or parent.Name == 'HeldTricksCopies' then
			return true
		end
		parent = parent.Parent
	end

	return false
end

function ls.getLootMeta(inst, kind)
	if kind == 'GunDrop' or kind == 'ShopDrop' then
		local name = inst:GetAttribute('GunId') or inst:GetAttribute('DisplayName') or inst.Name
		return {
			name = tostring(name),
			tier = 'Legendary',
			rank = 5,
			color = ls.tierColors.Gun,
			mutated = false,
			value = 0,
			kind = kind
		}
	elseif kind == 'LoreTape' then
		local name = inst:GetAttribute('DisplayName') or inst.Name
		return {
			name = tostring(name),
			tier = 'Legendary',
			rank = 5,
			color = ls.tierColors.Tape,
			mutated = false,
			value = 0,
			kind = kind
		}
	end

	local catalog = ls.LootCatalog
	local code = inst:GetAttribute('Code')
	local itemType = inst:GetAttribute('Type') or inst:GetAttribute('ItemType') or inst:GetAttribute('ItemName') or inst.Name
	local itemEntry
	if catalog and catalog.ITEMS then
		if code and catalog.ITEMS[code] then
			itemEntry = catalog.ITEMS[code]
		elseif itemType and catalog.code then
			local resolved = catalog.code(itemType)
			if resolved then
				code = resolved
				itemEntry = catalog.ITEMS[resolved]
			end
		end
	end

	local tier = inst:GetAttribute('Tier') or inst:GetAttribute('Rarity') or (itemEntry and itemEntry[2]) or 'Common'
	local rank = ls.tierOrder[tier] or 1
	local displayName = inst:GetAttribute('DisplayName') or inst:GetAttribute('ItemName') or (itemEntry and itemEntry[3]) or inst.Name

	local mutRaw = inst:GetAttribute('Mutation') or inst:GetAttribute('MutationId')
	local mutName = inst:GetAttribute('MutationName')
	if (type(mutName) ~= 'string' or mutName == '') and mutRaw ~= nil and catalog and catalog.mutationName then
		mutName = catalog.mutationName(mutRaw)
	end
	local mutated = (type(mutName) == 'string' and mutName ~= '' and mutName ~= 'None') or (type(mutRaw) == 'number' and mutRaw > 0)
	if mutated and type(mutName) == 'string' then
		displayName = mutName .. ' ' .. tostring(displayName)
	end

	local value = tonumber(inst:GetAttribute('Value'))
	if not value and catalog and catalog.value then
		local size = tonumber(inst:GetAttribute('Size')) or 1
		local ok, val = pcall(catalog.value, code or tier, tonumber(mutRaw) or 0, size)
		if ok and type(val) == 'number' then
			value = val
		end
	end

	return {
		name = tostring(displayName),
		tier = tier,
		rank = rank,
		color = ls.tierColors[tier] or ls.tierColors.Common,
		mutated = mutated,
		value = value or 0,
		kind = kind or 'LootItem'
	}
end

function ls.getReloadRemote()
	return Pistol1911 and Pistol1911:FindFirstChild('ReloadRequest')
end

run(function()
	entitylib.targetCheck = function(entity)
		if entity.Player then
			return false
		end
		if entity.NPC then
			return ls.isEnemyModel(entity.Character)
		end
		return false
	end

	for _, entity in entitylib.List do
		entity.Targetable = entitylib.targetCheck(entity)
	end
end)

vape:Remove('Killaura')


run(function()
	local AutoReload
	local Threshold
	local lastReload = 0
	
	local ammoAttrs = {'Ammo', 'Mag', 'Clip', 'MagAmmo', 'Bullets'}
	
	local function getCurrentAmmo(tool)
		if tool then
			for _, attr in ammoAttrs do
				local val = tool:GetAttribute(attr)
				if type(val) == 'number' then
					return val
				end
			end
		end
	
		local pgui = lplr:FindFirstChild('PlayerGui')
		local cluster = pgui and pgui:FindFirstChild('TouchCluster')
		local ammoBtn = cluster and cluster:FindFirstChild('Ammo')
		if ammoBtn then
			for _, desc in ammoBtn:GetDescendants() do
				if desc:IsA('TextLabel') and desc.Text ~= '' then
					local num = tonumber(desc.Text:match('^(%d+)'))
					if num then
						return num
					end
				end
			end
		end
	
		return nil
	end
	
	local function triggerReload()
		local remote = ls.getReloadRemote()
		if remote then
			pcall(function()
				remote:FireServer()
			end)
		end
	end
	
	AutoReload = vape.Categories.Combat:CreateModule({
		Name = 'AutoReload',
		Function = function(callback)
			if callback then
				repeat
					local tool = ls.getGunTool()
					if tool then
						local ammo = getCurrentAmmo(tool)
						if ammo and ammo <= Threshold.Value and os.clock() - lastReload > 1.2 then
							lastReload = os.clock()
							triggerReload()
						end
					end
					task.wait(0.15)
				until not AutoReload.Enabled
			end
		end,
		Tooltip = 'Automatically fires ReloadRequest when magazine is empty or low'
	})
	Threshold = AutoReload:CreateSlider({
		Name = 'Ammo Threshold',
		Min = 0,
		Max = 10,
		Default = 0
	})
	
end)

run(function()
	local TriggerBot
	local ShootDelay
	local Distance
	local RespectFireRate
	local HeadshotOnly
	local rayCheck = RaycastParams.new()
	rayCheck.FilterType = Enum.RaycastFilterType.Exclude
	local delayCheck = os.clock()
	
	local function getTriggerBotTarget()
		if not gameCamera then
			gameCamera = workspace.CurrentCamera
			if not gameCamera then return nil end
		end
	
		local filter = {lplr.Character, gameCamera}
		rayCheck.FilterDescendantsInstances = filter
	
		local origin = gameCamera.CFrame.Position
		local dir = gameCamera.CFrame.LookVector * Distance.Value
	
		for _ = 1, 6 do
			local ray = workspace:Raycast(origin, dir, rayCheck)
			if not ray or not ray.Instance then
				return nil
			end
	
			if ls.passesThrough(ray.Instance) then
				table.insert(filter, ray.Instance)
				rayCheck.FilterDescendantsInstances = filter
				continue
			end
	
			if HeadshotOnly.Enabled and ray.Instance.Name ~= 'Head' then
				return nil
			end
	
			for _, entity in entitylib.List do
				if entity.Targetable and entity.NPC and entity.Character and ray.Instance:IsDescendantOf(entity.Character) and entitylib.isVulnerable(entity) then
					return entity, ray
				end
			end
	
			return nil
		end
	
		return nil
	end
	
	local function getShotCooldown(tool)
		local cooldown = ShootDelay.Value
		if RespectFireRate.Enabled and tool then
			local stats = ls.getGunStats(tool)
			local interval = stats and tonumber(stats.FireInterval)
			if interval and interval > cooldown then
				cooldown = interval
			end
		end
		return cooldown
	end
	
	TriggerBot = vape.Categories.Combat:CreateModule({
		Name = 'TriggerBot',
		Function = function(callback)
			if callback then
				repeat
					local target = getTriggerBotTarget()
					if target and delayCheck < os.clock() then
						local tool = ls.getGunTool()
						if tool then
							tool:Activate()
							targetinfo.Targets[target] = os.clock() + 1
							delayCheck = os.clock() + getShotCooldown(tool)
						end
					end
					task.wait()
				until not TriggerBot.Enabled
			end
		end,
		Tooltip = 'Automatically activates your gun when an enemy enters your crosshair'
	})
	RespectFireRate = TriggerBot:CreateToggle({
		Name = 'Respect Fire Rate',
		Default = true,
		Tooltip = 'Matches your gun FireInterval from PistolShared'
	})
	HeadshotOnly = TriggerBot:CreateToggle({
		Name = 'Headshot Only',
		Default = false
	})
	ShootDelay = TriggerBot:CreateSlider({
		Name = 'Next Shot Delay',
		Min = 0,
		Max = 1,
		Default = 0.05,
		Decimal = 100,
		Suffix = function(val)
			return val == 1 and 'second' or 'seconds'
		end
	})
	Distance = TriggerBot:CreateSlider({
		Name = 'Distance',
		Min = 10,
		Max = 1000,
		Default = 300,
		Suffix = function(val)
			return val == 1 and 'stud' or 'studs'
		end
	})
	
end)

run(function()
	local LootESP
	local MinTier
	local AlwaysMutated
	local ShowGuns
	local ShowTapes
	local ShowDistance
	local MaxDistance
	local MaxLabels
	
	local trackedLoot = {}
	local labelPool = {}
	
	local function getInstPos(inst)
		if not inst or not inst.Parent then return nil end
		if inst:IsA('BasePart') then
			return inst.Position
		elseif inst:IsA('Model') then
			local primary = inst.PrimaryPart or inst:FindFirstChildWhichIsA('BasePart')
			if primary then
				return primary.Position
			end
			local ok, cf = pcall(inst.GetPivot, inst)
			if ok then
				return cf.Position
			end
		end
		return nil
	end
	
	local function addTracked(inst, kind)
		if not inst or not inst:IsDescendantOf(workspace) then return end
		trackedLoot[inst] = kind
	end
	
	local function removeTracked(inst)
		trackedLoot[inst] = nil
	end
	
	local function getPoolLabel(idx)
		local lbl = labelPool[idx]
		if not lbl then
			lbl = Drawing.new('Text')
			lbl.Size = 14
			lbl.Center = true
			lbl.Outline = true
			lbl.Visible = false
			labelPool[idx] = lbl
		end
		return lbl
	end
	
	local function hidePoolFrom(startIdx)
		for i = startIdx, #labelPool do
			labelPool[i].Visible = false
		end
	end
	
	local lootTags = {'LootItem', 'LootTool', 'GunDrop', 'ShopDrop', 'LoreTape'}
	
	LootESP = vape.Categories.Render:CreateModule({
		Name = 'LootESP',
		Function = function(callback)
			if callback then
				for _, tag in lootTags do
					for _, inst in collectionService:GetTagged(tag) do
						addTracked(inst, tag)
					end
					LootESP:Clean(collectionService:GetInstanceAddedSignal(tag):Connect(function(inst)
						addTracked(inst, tag)
					end))
					LootESP:Clean(collectionService:GetInstanceRemovedSignal(tag):Connect(function(inst)
						removeTracked(inst)
					end))
				end
	
				LootESP:Clean(runService.RenderStepped:Connect(function()
					if not gameCamera then
						gameCamera = workspace.CurrentCamera
						if not gameCamera then return end
					end
	
					local camPos = gameCamera.CFrame.Position
					local minRank = ls.minTierMap[MinTier.Value] or 1
					local maxDist = MaxDistance.Value
					local candidates = {}
	
					for inst, kind in trackedLoot do
						if not inst or not inst.Parent then
							trackedLoot[inst] = nil
							continue
						end
						if (kind == 'GunDrop' or kind == 'ShopDrop') and not ShowGuns.Enabled then continue end
						if kind == 'LoreTape' and not ShowTapes.Enabled then continue end
	
						local pos = getInstPos(inst)
						if not pos then continue end
						local dist = (pos - camPos).Magnitude
						if dist > maxDist then continue end
	
						local meta = ls.getLootMeta(inst, kind)
						if kind ~= 'GunDrop' and kind ~= 'ShopDrop' and kind ~= 'LoreTape' then
							if meta.rank < minRank and not (AlwaysMutated.Enabled and meta.mutated) then
								continue
							end
						end
	
						local screenPos, onScreen = gameCamera:WorldToViewportPoint(pos)
						if not onScreen or screenPos.Z <= 0 then continue end
	
						table.insert(candidates, {
							dist = dist,
							x = screenPos.X,
							y = screenPos.Y,
							name = meta.name,
							color = meta.color
						})
					end
	
					table.sort(candidates, function(a, b)
						return a.dist < b.dist
					end)
	
					local count = math.min(#candidates, MaxLabels.Value)
					for i = 1, count do
						local c = candidates[i]
						local lbl = getPoolLabel(i)
						lbl.Position = Vector2.new(c.x, c.y)
						lbl.Color = c.color
						lbl.Text = ShowDistance.Enabled and string.format('%s [%dm]', c.name, math.floor(c.dist)) or c.name
						lbl.Visible = true
					end
					hidePoolFrom(count + 1)
				end))
			else
				table.clear(trackedLoot)
				hidePoolFrom(1)
			end
		end,
		Tooltip = 'Highlights nearby loot, guns, and lore tapes with rarity filtering'
	})
	MinTier = LootESP:CreateDropdown({
		Name = 'Min Tier',
		List = {'All', 'Uncommon+', 'Rare+', 'Epic+', 'Legendary+', 'Exclusive+', 'Contraband'}
	})
	AlwaysMutated = LootESP:CreateToggle({
		Name = 'Always Show Mutated',
		Default = true
	})
	ShowGuns = LootESP:CreateToggle({
		Name = 'Show Guns',
		Default = true
	})
	ShowTapes = LootESP:CreateToggle({
		Name = 'Show Tapes',
		Default = true
	})
	ShowDistance = LootESP:CreateToggle({
		Name = 'Show Distance',
		Default = true
	})
	MaxDistance = LootESP:CreateSlider({
		Name = 'Max Distance',
		Min = 25,
		Max = 1000,
		Default = 250,
		Suffix = function(val)
			return val == 1 and 'stud' or 'studs'
		end
	})
	MaxLabels = LootESP:CreateSlider({
		Name = 'Max Labels',
		Min = 5,
		Max = 80,
		Default = 35
	})
	
end)

run(function()
	local TruckESP
	local ShowTruck
	local ShowBoss
	local labelPool = {}
	local bossTags = {'Boss', 'ChefBoss', 'LifeguardBoss', 'Mama'}
	
	local function getPos(inst)
		if not inst or not inst.Parent then return nil end
		if inst:IsA('BasePart') then
			return inst.Position
		elseif inst:IsA('Model') then
			local part = inst:FindFirstChild('HumanoidRootPart') or inst.PrimaryPart or inst:FindFirstChildWhichIsA('BasePart')
			if part then
				return part.Position
			end
			local ok, cf = pcall(inst.GetPivot, inst)
			if ok then
				return cf.Position
			end
		end
		return nil
	end
	
	local function getLabel(idx)
		local lbl = labelPool[idx]
		if not lbl then
			lbl = Drawing.new('Text')
			lbl.Size = 16
			lbl.Center = true
			lbl.Outline = true
			lbl.Visible = false
			labelPool[idx] = lbl
		end
		return lbl
	end
	
	local function hideFrom(idx)
		for i = idx, #labelPool do
			labelPool[i].Visible = false
		end
	end
	
	TruckESP = vape.Categories.Render:CreateModule({
		Name = 'TruckESP',
		Function = function(callback)
			if callback then
				TruckESP:Clean(runService.RenderStepped:Connect(function()
					if not gameCamera then
						gameCamera = workspace.CurrentCamera
						if not gameCamera then return end
					end
	
					local camPos = gameCamera.CFrame.Position
					local idx = 0
	
					if ShowTruck.Enabled then
						for _, truck in collectionService:GetTagged('ContainerTruck') do
							local pos = getPos(truck)
							if pos then
								local sp, onScreen = gameCamera:WorldToViewportPoint(pos + Vector3.new(0, 6, 0))
								if onScreen and sp.Z > 0 then
									idx += 1
									local lbl = getLabel(idx)
									lbl.Position = Vector2.new(sp.X, sp.Y)
									lbl.Color = Color3.fromRGB(100, 255, 140)
									lbl.Text = string.format('[TRUCK] %dm', math.floor((pos - camPos).Magnitude))
									lbl.Visible = true
								end
							end
						end
					end
	
					if ShowBoss.Enabled then
						local seen = {}
						for _, tag in bossTags do
							for _, boss in collectionService:GetTagged(tag) do
								if seen[boss] or collectionService:HasTag(boss, 'Decoy') then continue end
								seen[boss] = true
								local hum = boss:FindFirstChildOfClass('Humanoid')
								if hum and hum.Health <= 0 then continue end
								local pos = getPos(boss)
								if pos then
									local sp, onScreen = gameCamera:WorldToViewportPoint(pos + Vector3.new(0, 5, 0))
									if onScreen and sp.Z > 0 then
										idx += 1
										local lbl = getLabel(idx)
										lbl.Position = Vector2.new(sp.X, sp.Y)
										lbl.Color = Color3.fromRGB(255, 85, 85)
										local hpText = hum and string.format(' (%d HP)', math.ceil(hum.Health)) or ''
										lbl.Text = string.format('[BOSS] %dm%s', math.floor((pos - camPos).Magnitude), hpText)
										lbl.Visible = true
									end
								end
							end
						end
					end
	
					hideFrom(idx + 1)
				end))
			else
				hideFrom(1)
			end
		end,
		Tooltip = 'Shows the extraction ContainerTruck and active Bosses'
	})
	ShowTruck = TruckESP:CreateToggle({
		Name = 'Show Truck',
		Default = true
	})
	ShowBoss = TruckESP:CreateToggle({
		Name = 'Show Boss',
		Default = true
	})
	
end)

run(function()
	local AutoLoot
	local AutoTrigger
	local InstantHold
	local MinTier
	local AlwaysMutated
	local MinValue
	local LootItems
	local GunsAndDrops
	local LoreTapes
	local IncludeRevive
	local IncludeOther
	local Cooldown
	local shownPrompts = {}
	local savedDurations = {}
	local lastTrigger = 0
	
	local lootTagKinds = {'LootItem', 'LootTool', 'GunDrop', 'ShopDrop', 'LoreTape'}
	
	local function findLootTarget(prompt)
		local p = prompt.Parent
		while p and p ~= workspace do
			for _, tag in lootTagKinds do
				if collectionService:HasTag(p, tag) then
					return p, tag
				end
			end
			p = p.Parent
		end
	
		local action = string.lower(prompt.ActionText or '')
		if action:find('take') or action:find('pick') or action:find('grab') or action:find('loot') then
			return prompt.Parent, 'LootItem'
		end
	
		return nil, nil
	end
	
	local function isRevivePrompt(prompt)
		local action = string.lower(prompt.ActionText or '')
		return action:find('revive') ~= nil or action:find('patch') ~= nil or action:find('heal') ~= nil
	end
	
	local function passesLootFilter(inst, kind)
		if kind == 'GunDrop' or kind == 'ShopDrop' then
			return GunsAndDrops.Enabled
		end
		if kind == 'LoreTape' then
			return LoreTapes.Enabled
		end
		if not LootItems.Enabled then
			return false
		end
	
		local meta = ls.getLootMeta(inst, kind)
		local minRank = ls.minTierMap[MinTier.Value] or 1
	
		if MinValue.Value > 0 and meta.value > 0 and meta.value < MinValue.Value then
			if not (AlwaysMutated.Enabled and meta.mutated) then
				return false
			end
		end
	
		if meta.rank < minRank then
			if not (AlwaysMutated.Enabled and meta.mutated) then
				return false
			end
		end
	
		return true
	end
	
	local function shouldTrigger(prompt)
		if not prompt or not prompt.Parent or not prompt.Enabled then
			return false
		end
	
		local lootInst, lootKind = findLootTarget(prompt)
		if lootInst then
			return passesLootFilter(lootInst, lootKind)
		end
	
		if IncludeRevive.Enabled and isRevivePrompt(prompt) then
			return true
		end
	
		return IncludeOther.Enabled
	end
	
	AutoLoot = vape.Categories.World:CreateModule({
		Name = 'AutoLoot',
		Function = function(callback)
			if callback then
				AutoLoot:Clean(proximityPromptService.PromptShown:Connect(function(prompt)
					shownPrompts[prompt] = true
					if InstantHold.Enabled and not savedDurations[prompt] then
						savedDurations[prompt] = prompt.HoldDuration
						prompt.HoldDuration = 0
					end
				end))
	
				AutoLoot:Clean(proximityPromptService.PromptHidden:Connect(function(prompt)
					shownPrompts[prompt] = nil
					if savedDurations[prompt] ~= nil then
						pcall(function()
							prompt.HoldDuration = savedDurations[prompt]
						end)
						savedDurations[prompt] = nil
					end
				end))
	
				repeat
					if AutoTrigger.Enabled and fireproximityprompt and os.clock() - lastTrigger >= Cooldown.Value then
						for prompt in shownPrompts do
							if shouldTrigger(prompt) then
								lastTrigger = os.clock()
								pcall(fireproximityprompt, prompt)
								break
							end
						end
					end
					task.wait(0.05)
				until not AutoLoot.Enabled
			else
				table.clear(shownPrompts)
				for prompt, dur in savedDurations do
					if prompt and prompt.Parent then
						pcall(function()
							prompt.HoldDuration = dur
						end)
					end
				end
				table.clear(savedDurations)
			end
		end,
		Tooltip = 'Automatically picks up loot with rarity, mutation, and value filters'
	})
	AutoTrigger = AutoLoot:CreateToggle({
		Name = 'Auto Trigger',
		Default = true
	})
	InstantHold = AutoLoot:CreateToggle({
		Name = 'Instant Hold',
		Default = true
	})
	MinTier = AutoLoot:CreateDropdown({
		Name = 'Min Tier',
		List = {'All', 'Uncommon+', 'Rare+', 'Epic+', 'Legendary+', 'Exclusive+', 'Contraband'}
	})
	AlwaysMutated = AutoLoot:CreateToggle({
		Name = 'Always Take Mutated',
		Default = true
	})
	MinValue = AutoLoot:CreateSlider({
		Name = 'Min Value',
		Min = 0,
		Max = 10000,
		Default = 0,
		Tooltip = 'Minimum item value (0 disables value filter)'
	})
	LootItems = AutoLoot:CreateToggle({
		Name = 'Loot Items',
		Default = true
	})
	GunsAndDrops = AutoLoot:CreateToggle({
		Name = 'Guns & Drops',
		Default = true
	})
	LoreTapes = AutoLoot:CreateToggle({
		Name = 'Lore Tapes',
		Default = true
	})
	IncludeRevive = AutoLoot:CreateToggle({
		Name = 'Auto Revive',
		Default = true
	})
	IncludeOther = AutoLoot:CreateToggle({
		Name = 'Other Prompts',
		Default = false
	})
	Cooldown = AutoLoot:CreateSlider({
		Name = 'Cooldown',
		Min = 0.05,
		Max = 1,
		Default = 0.15,
		Decimal = 100,
		Suffix = function(val)
			return val == 1 and 'second' or 'seconds'
		end
	})
	
end)

run(function()
	local AutoSearch
	local InstantHold
	local UsePromptRange
	local Range
	local IncludeSafes
	local Cooldown
	
	local trackedPrompts = {}
	local savedDurations = {}
	local lastAttempt = {}
	local lastTrigger = 0
	
	local blockedTags = {'LootItem', 'LootTool', 'GunDrop', 'ShopDrop', 'LoreTape', 'ContainerTruck'}
	local searchKeywords = {'search', 'pod', 'bin', 'drawer', 'locker', 'chest', 'crate', 'trunk', 'cabinet', 'stash'}
	local safeKeywords = {'safe', 'open', 'crack', 'hack', 'vault'}
	local ignoreKeywords = {'revive', 'patch', 'heal', 'take', 'pick', 'grab', 'buy', 'shop', 'sell', 'bank', 'drop', 'board', 'drive'}
	
	local function getPromptPos(prompt)
		local p = prompt.Parent
		if not p then return nil end
		if p:IsA('Attachment') then
			return p.WorldPosition
		elseif p:IsA('BasePart') then
			return p.Position
		elseif p:IsA('Model') then
			local part = p.PrimaryPart or p:FindFirstChildWhichIsA('BasePart')
			if part then
				return part.Position
			end
			local ok, cf = pcall(p.GetPivot, p)
			if ok then
				return cf.Position
			end
		end
		return nil
	end
	
	local function isSearchPrompt(prompt)
		if not prompt or not prompt:IsA('ProximityPrompt') then
			return false, nil, false
		end
	
		local p = prompt.Parent
		local searchableAncestor = nil
		while p and p ~= workspace do
			for _, tag in blockedTags do
				if collectionService:HasTag(p, tag) then
					return false, nil, false
				end
			end
			if p:GetAttribute('Searchable') ~= nil or collectionService:HasTag(p, 'SearchPop') then
				searchableAncestor = p
				break
			end
			p = p.Parent
		end
	
		local text = string.lower((prompt.ActionText or '') .. ' ' .. (prompt.ObjectText or '') .. ' ' .. prompt.Name)
		for _, bad in ignoreKeywords do
			if text:find(bad) then
				return false, nil, false
			end
		end
	
		if searchableAncestor then
			return true, searchableAncestor, false
		end
	
		for _, kw in searchKeywords do
			if text:find(kw) then
				return true, prompt.Parent, false
			end
		end
	
		for _, kw in safeKeywords do
			if text:find(kw) then
				return true, prompt.Parent, true
			end
		end
	
		return false, nil, false
	end
	
	local function trackPrompt(prompt)
		local ok, target, isSafe = isSearchPrompt(prompt)
		if ok then
			trackedPrompts[prompt] = {
				target = target,
				isSafe = isSafe
			}
			if InstantHold.Enabled and savedDurations[prompt] == nil then
				savedDurations[prompt] = prompt.HoldDuration
				prompt.HoldDuration = 0
			end
		end
	end
	
	local function untrackPrompt(prompt)
		trackedPrompts[prompt] = nil
		lastAttempt[prompt] = nil
		if savedDurations[prompt] ~= nil then
			if prompt and prompt.Parent then
				pcall(function()
					prompt.HoldDuration = savedDurations[prompt]
				end)
			end
			savedDurations[prompt] = nil
		end
	end
	
	local function isAlreadySearched(prompt, target)
		if not prompt.Enabled then return true end
		if prompt:GetAttribute('Searched') == true then return true end
		if target then
			if target:GetAttribute('Searched') == true or target:GetAttribute('Opened') == true then
				return true
			end
		end
		return false
	end
	
	AutoSearch = vape.Categories.World:CreateModule({
		Name = 'AutoSearch',
		Function = function(callback)
			if callback then
				AutoSearch:Clean(workspace.DescendantAdded:Connect(function(inst)
					if inst:IsA('ProximityPrompt') then
						trackPrompt(inst)
					end
				end))
	
				AutoSearch:Clean(workspace.DescendantRemoving:Connect(function(inst)
					if trackedPrompts[inst] then
						untrackPrompt(inst)
					end
				end))
	
				AutoSearch:Clean(proximityPromptService.PromptShown:Connect(function(prompt)
					if not trackedPrompts[prompt] then
						trackPrompt(prompt)
					end
				end))
	
				task.spawn(function()
					for _, inst in workspace:GetDescendants() do
						if not AutoSearch.Enabled then break end
						if inst:IsA('ProximityPrompt') then
							trackPrompt(inst)
						end
					end
				end)
	
				repeat
					local now = os.clock()
					if fireproximityprompt and now - lastTrigger >= Cooldown.Value then
						local root = lplr.Character and lplr.Character:FindFirstChild('HumanoidRootPart')
						local origin = root and root.Position or (gameCamera and gameCamera.CFrame.Position)
						if origin then
							local bestPrompt, bestDist = nil, math.huge
							for prompt, info in trackedPrompts do
								if not prompt or not prompt.Parent then
									untrackPrompt(prompt)
									continue
								end
								if info.isSafe and not IncludeSafes.Enabled then continue end
								if isAlreadySearched(prompt, info.target) then continue end
								if lastAttempt[prompt] and now - lastAttempt[prompt] < 1 then continue end
	
								local pos = getPromptPos(prompt)
								if not pos then continue end
								local dist = (pos - origin).Magnitude
								local maxDist = UsePromptRange.Enabled and (prompt.MaxActivationDistance + 2) or Range.Value
								if dist <= maxDist and dist < bestDist then
									bestPrompt = prompt
									bestDist = dist
								end
							end
	
							if bestPrompt then
								lastTrigger = now
								lastAttempt[bestPrompt] = now
								pcall(fireproximityprompt, bestPrompt)
							end
						end
					end
					task.wait(0.05)
				until not AutoSearch.Enabled
			else
				table.clear(trackedPrompts)
				table.clear(lastAttempt)
				for prompt, dur in savedDurations do
					if prompt and prompt.Parent then
						pcall(function()
							prompt.HoldDuration = dur
						end)
					end
				end
				table.clear(savedDurations)
			end
		end,
		Tooltip = 'Automatically searches nearby Searchable pods, props, and containers'
	})
	InstantHold = AutoSearch:CreateToggle({
		Name = 'Instant Hold',
		Default = true
	})
	UsePromptRange = AutoSearch:CreateToggle({
		Name = 'Use Prompt Range',
		Default = true
	})
	Range = AutoSearch:CreateSlider({
		Name = 'Search Range',
		Min = 5,
		Max = 35,
		Default = 15,
		Suffix = function(val)
			return val == 1 and 'stud' or 'studs'
		end
	})
	IncludeSafes = AutoSearch:CreateToggle({
		Name = 'Include Safes / Doors',
		Default = true
	})
	Cooldown = AutoSearch:CreateSlider({
		Name = 'Cooldown',
		Min = 0.05,
		Max = 1,
		Default = 0.15,
		Decimal = 100,
		Suffix = function(val)
			return val == 1 and 'second' or 'seconds'
		end
	})
	
end)