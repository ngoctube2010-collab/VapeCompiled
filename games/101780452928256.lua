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

	local upgradesMod = replicatedStorage:WaitForChild('RunUpgrades', 5)
	if upgradesMod then
		local ok, mod = pcall(require, upgradesMod)
		if ok and type(mod) == 'table' then
			ls.RunUpgrades = mod
		end
	end

	local classesMod = replicatedStorage:WaitForChild('Classes', 5)
	if classesMod then
		local ok, mod = pcall(require, classesMod)
		if ok and type(mod) == 'table' then
			ls.Classes = mod
		end
	end
end)

local enemyTags = {
	'Mutant',
	'Boss',
	'BladeBoss',
	'ChefBoss',
	'WardenBoss',
	'LifeguardBoss',
	'Mama',
	'Sipper',
	'Lurker'
}

local ignoredNpcTags = {
	'HireNPC',
	'Decoy',
	'SubAvoid'
}

local vehicleNames = {
	CraneBike = true,
	CraneCar = true,
	CranePickup = true
}

local function isVehicleModel(model)
	if model:GetAttribute('ChaseVehicle') == true or model:GetAttribute('Role') == 'Tyre' or model:GetAttribute('Surface') ~= nil then
		return true
	end
	if vehicleNames[model.Name] then
		return true
	end
	local hum = model:FindFirstChildOfClass('Humanoid')
	if hum and (hum.DisplayName == 'Crane Bike' or hum.DisplayName == 'Crane Car' or hum.DisplayName == 'Gun Truck') then
		return true
	end
	return false
end

function ls.isEnemyModel(model)
	if not model or not model:IsA('Model') then
		return false
	end

	-- Stop arena models also carry Boss/SharkArena attributes
	if model:GetAttribute('SharkArena') == true or (model:GetAttribute('Boss') ~= nil and model:FindFirstChild('Frame') ~= nil) then
		return false
	end

	if isVehicleModel(model) then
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

	if model:GetAttribute('Mutant') ~= nil or model:GetAttribute('Boss') ~= nil or model:GetAttribute('BossName') ~= nil or model:GetAttribute('Lurker') ~= nil then
		return true
	end

	if string.find(string.lower(model.Name), 'lurker', 1, true) then
		return true
	end

	local hum = model:FindFirstChildOfClass('Humanoid')
	if hum and string.find(string.lower(hum.DisplayName), 'lurker', 1, true) then
		return true
	end

	return false
end

function ls.isGunTool(tool)
	if not tool or not tool:IsA('Tool') then
		return false
	end
	if collectionService:HasTag(tool, 'LootTool') or collectionService:HasTag(tool, 'LootItem') then
		return false
	end
	if tool:GetAttribute('GunId') ~= nil then
		return true
	end
	if ls.PistolShared and ls.PistolShared.Guns and ls.PistolShared.Guns[tool.Name] then
		return true
	end
	return tool:FindFirstChild('Root') ~= nil and tool:FindFirstChild('Handle') ~= nil
end

function ls.getGunTool()
	local char = lplr.Character
	if not char then return nil end

	for _, child in char:GetChildren() do
		if ls.isGunTool(child) then
			return child
		end
	end

	return nil
end

local ammoAttrs = {'Ammo', 'Mag', 'Clip', 'MagAmmo', 'Bullets'}

function ls.getAmmo(tool)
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

function ls.isLootTool(tool)
	if not tool or not tool:IsA('Tool') or ls.isGunTool(tool) then
		return false
	end
	if collectionService:HasTag(tool, 'LootTool') or collectionService:HasTag(tool, 'LootItem') then
		return true
	end
	return tool:GetAttribute('Code') ~= nil or tool:GetAttribute('Tier') ~= nil or tool:GetAttribute('Value') ~= nil
end

function ls.getMaxSlots()
	if ls.RunUpgrades and type(ls.RunUpgrades.slotsOf) == 'function' then
		local ok, slots = pcall(ls.RunUpgrades.slotsOf, lplr)
		if ok and type(slots) == 'number' and slots > 0 then
			return slots
		end
	end

	local bpLevel = math.clamp(math.floor(tonumber(lplr:GetAttribute('BackpackLevel')) or 0), 0, 3)
	local smugglerBonus = lplr:GetAttribute('Class') == 'Smuggler' and 1 or 0
	return 5 + bpLevel + smugglerBonus
end

function ls.getCarriedLootCount()
	local count = 0
	local bp = lplr:FindFirstChildOfClass('Backpack')
	if bp then
		for _, child in bp:GetChildren() do
			if ls.isLootTool(child) then
				count += 1
			end
		end
	end
	local char = lplr.Character
	if char then
		for _, child in char:GetChildren() do
			if ls.isLootTool(child) then
				count += 1
			end
		end
	end
	return count
end

function ls.getTruck()
	return collectionService:GetTagged('ContainerTruck')[1] or workspace:FindFirstChild('ContainerTruck')
end

local function getInstCFrame(inst)
	if not inst then return nil end
	if inst:IsA('Attachment') then
		return inst.WorldCFrame
	elseif inst:IsA('BasePart') then
		return inst.CFrame
	elseif inst:IsA('Model') then
		local ok, cf = pcall(inst.GetPivot, inst)
		if ok then
			return cf
		end
	end
	return nil
end

function ls.getTruckFloorCFrame(truck)
	truck = truck or ls.getTruck()
	if not truck then return nil end

	local floor = truck:FindFirstChild('Floor', true)
	if floor and floor:IsA('BasePart') then
		return CFrame.new(floor.Position + Vector3.new(0, floor.Size.Y / 2 + 3.5, 0)) * floor.CFrame.Rotation
	end

	local piv = getInstCFrame(truck)
	return piv and (piv * CFrame.new(0, 4, 0)) or nil
end

function ls.findTruckPrompt(truck, keywords)
	truck = truck or ls.getTruck()
	if not truck then return nil, nil end

	for _, desc in truck:GetDescendants() do
		if desc:IsA('ProximityPrompt') then
			local parts = {
				desc.ActionText or '',
				desc.ObjectText or '',
				desc.Name or '',
				desc.Parent and desc.Parent.Name or ''
			}
			local text = string.lower(table.concat(parts, ' '))
			for _, kw in keywords do
				if text:find(kw) then
					return desc, getInstCFrame(desc.Parent)
				end
			end
		end
	end

	return nil, nil
end

function ls.getTruckCotTarget(truck)
	truck = truck or ls.getTruck()
	if not truck then return nil, nil end

	local prompt, cf = ls.findTruckPrompt(truck, {'cot', 'bed', 'rest', 'lie', 'heal', 'revive', 'bunk', 'climb'})
	if prompt then
		return prompt, cf
	end

	for _, desc in truck:GetDescendants() do
		if desc:IsA('Model') or desc:IsA('BasePart') then
			local n = string.lower(desc.Name)
			if n:find('cot') or n:find('bed') or n:find('bunk') then
				local p = desc:FindFirstChildWhichIsA('ProximityPrompt', true)
				return p, getInstCFrame(desc)
			end
		end
	end

	return nil, ls.getTruckFloorCFrame(truck)
end

function ls.getTruckDropTarget(truck, destMode)
	truck = truck or ls.getTruck()
	if not truck then return nil, nil end

	if destMode == 'Truck Pen' then
		local prompt, cf = ls.findTruckPrompt(truck, {'pen', 'bank', 'deposit', 'drop', 'safe', 'stash', 'store'})
		if cf then
			return prompt, cf
		end
		for _, desc in truck:GetDescendants() do
			if desc:IsA('Model') or desc:IsA('BasePart') then
				local n = string.lower(desc.Name)
				if n:find('pen') or n:find('safe') or n:find('dropzone') or n:find('deposit') then
					return desc:FindFirstChildWhichIsA('ProximityPrompt', true), getInstCFrame(desc)
				end
			end
		end
	elseif destMode == 'Truck Ramp' then
		local prompt, cf = ls.findTruckPrompt(truck, {'ramp', 'back', 'door'})
		if cf then
			return prompt, cf
		end
		local floor = truck:FindFirstChild('Floor', true)
		if floor and floor:IsA('BasePart') then
			return nil, floor.CFrame * CFrame.new(0, floor.Size.Y / 2 + 3.5, floor.Size.Z / 2 - 4)
		end
	end

	return nil, ls.getTruckFloorCFrame(truck)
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

local guiService = cloneref(game:GetService('GuiService'))
local virtualInputManager
pcall(function()
	virtualInputManager = cloneref(game:GetService('VirtualInputManager'))
end)

local activeHoldInputs = {}
local activeTouchHolds = {}
local touchHoldId = 99
local actionLabels = {
	['USE'] = true,
	['THROW'] = true,
	['PATCH UP'] = true,
	['SET IT DOWN'] = true,
	['CALL'] = true
}

local function getButtonCenter(btn)
	local pos = btn.AbsolutePosition
	local size = btn.AbsoluteSize
	local inset = guiService:GetGuiInset()
	return pos.X + size.X * 0.5, pos.Y + size.Y * 0.5 + inset.Y
end

local function invokeSignal(signal, checkFn, ...)
	if getconnections then
		local ok, conns = pcall(getconnections, signal)
		if ok and type(conns) == 'table' then
			for _, conn in conns do
				if conn.Enabled ~= false then
					if conn.Function then
						pcall(conn.Function, ...)
						if not checkFn or checkFn() then
							return true
						end
					end
					if type(conn.Fire) == 'function' then
						pcall(conn.Fire, conn, ...)
						if not checkFn or checkFn() then
							return true
						end
					end
				end
			end
		end
	end

	if firesignal then
		local ok = pcall(firesignal, signal, ...)
		if ok and (not checkFn or checkFn()) then
			return true
		end
	end

	return false
end

local function getFireButtons()
	local pgui = lplr:FindFirstChild('PlayerGui')
	local cluster = pgui and pgui:FindFirstChild('TouchCluster')
	if not cluster then return {} end

	local btns = {}
	for _, name in {'Fire', 'FireL'} do
		local btn = cluster:FindFirstChild(name)
		if btn and btn:IsA('GuiObject') and btn.Visible then
			local lbl = btn:FindFirstChild('Label')
			local txt = lbl and lbl:IsA('TextLabel') and lbl.Text or ''
			if not actionLabels[txt] then
				table.insert(btns, btn)
			end
		end
	end
	return btns
end

local function releaseButtonHold(btn)
	local touchPos = activeTouchHolds[btn]
	if touchPos then
		activeTouchHolds[btn] = nil
		if virtualInputManager then
			pcall(virtualInputManager.SendTouchEvent, virtualInputManager, touchPos.id, 2, touchPos.x, touchPos.y)
		end
	end

	local fakeInput = activeHoldInputs[btn]
	if not fakeInput then
		return touchPos ~= nil
	end
	activeHoldInputs[btn] = nil
	fakeInput.UserInputState = Enum.UserInputState.End

	local function isReleased()
		return btn:GetAttribute('Pressed') ~= true
	end

	if getconnections then
		local ok, conns = pcall(getconnections, inputService.InputEnded)
		if ok and type(conns) == 'table' then
			for _, conn in conns do
				if conn.Enabled ~= false and (conn.Function or type(conn.Fire) == 'function') then
					local match = true
					if conn.Function and debug and debug.getupvalues then
						local uOk, ups = pcall(debug.getupvalues, conn.Function)
						if uOk and type(ups) == 'table' then
							match = false
							for _, val in ups do
								if val == btn then
									match = true
									break
								end
							end
						end
					end
					if match then
						if conn.Function then
							pcall(conn.Function, fakeInput)
							if isReleased() then return true end
						end
						if type(conn.Fire) == 'function' then
							pcall(conn.Fire, conn, fakeInput)
							if isReleased() then return true end
						end
					end
				end
			end
		end
	end

	if firesignal then
		pcall(firesignal, inputService.InputEnded, fakeInput)
		if isReleased() then
			return true
		end
	end

	return false
end

local function pressButtonHold(btn)
	if activeHoldInputs[btn] or activeTouchHolds[btn] then
		if btn:GetAttribute('Pressed') == true then
			return true
		end
		releaseButtonHold(btn)
	end

	local function isPressed()
		return btn:GetAttribute('Pressed') == true
	end

	for _, inputType in {Enum.UserInputType.MouseButton1, Enum.UserInputType.Touch} do
		local fakeInput = {
			UserInputType = inputType,
			UserInputState = Enum.UserInputState.Begin,
			KeyCode = Enum.KeyCode.Unknown,
			Position = Vector3.zero,
			Delta = Vector3.zero
		}
		if invokeSignal(btn.InputBegan, isPressed, fakeInput) then
			activeHoldInputs[btn] = fakeInput
			return true
		end
	end

	if virtualInputManager then
		local x, y = getButtonCenter(btn)
		local id = touchHoldId
		local ok = pcall(virtualInputManager.SendTouchEvent, virtualInputManager, id, 0, x, y)
		if ok then
			activeTouchHolds[btn] = {id = id, x = x, y = y}
			return true
		end
	end

	return false
end

function ls.setFiring(holding, tool)
	if holding then
		local usedTouch = false
		for _, btn in getFireButtons() do
			if pressButtonHold(btn) then
				usedTouch = true
			end
		end
		return usedTouch
	end

	for btn in table.clone(activeHoldInputs) do
		releaseButtonHold(btn)
	end
	for btn in table.clone(activeTouchHolds) do
		releaseButtonHold(btn)
	end
	if tool then
		pcall(tool.Deactivate, tool)
	end
	return true
end

function ls.fireOnce(tool)
	ls.setFiring(false, tool)

	local usedTouch = false
	for _, btn in getFireButtons() do
		if pressButtonHold(btn) then
			usedTouch = true
		end
	end

	if usedTouch then
		task.delay(0.03, function()
			for btn in table.clone(activeHoldInputs) do
				releaseButtonHold(btn)
			end
			for btn in table.clone(activeTouchHolds) do
				releaseButtonHold(btn)
			end
		end)
		return true
	end

	if tool then
		pcall(function()
			tool:Deactivate()
			tool:Activate()
		end)
		task.delay(0.03, function()
			pcall(tool.Deactivate, tool)
		end)
		return true
	end

	return false
end

function ls.fireAuto(tool, minDelay)
	if not tool then
		ls.setFiring(false)
		return minDelay or 0.05
	end

	local stats = ls.getGunStats(tool)
	local interval = (stats and tonumber(stats.FireInterval)) or 0.1
	local cooldown = math.max(minDelay or 0, interval)

	if stats and stats.Automatic and (minDelay or 0) <= interval then
		if ls.setFiring(true, tool) then
			return 0
		end
	end

	ls.fireOnce(tool)
	return cooldown
end

vape:Clean(function()
	ls.setFiring(false)
end)

run(function()
	local oldTargetCheck = entitylib.targetCheck
	local oldIsVulnerable = entitylib.isVulnerable
	local oldAddEntity = entitylib.addEntity

	local function getNpcRootPart(char, hum)
		local root = (hum and hum.RootPart)
			or char:FindFirstChild('HumanoidRootPart')
			or char.PrimaryPart
			or char:FindFirstChild('Torso')
			or char:FindFirstChild('UpperTorso')
			or char:FindFirstChild('Root')
			or char:FindFirstChildWhichIsA('BasePart')
		return root and cloneref(root) or nil
	end

	entitylib.targetCheck = function(entity)
		if entity.Player then
			return false
		end
		if entity.NPC then
			return ls.isEnemyModel(entity.Character)
		end
		return false
	end

	entitylib.isVulnerable = function(entity)
		if entity.Character and entity.Character:GetAttribute('Dead') then
			return false
		end
		return oldIsVulnerable(entity)
	end

	entitylib.addEntity = function(char, plr, teamfunc, spawntime)
		if plr then
			return oldAddEntity(char, plr, teamfunc, spawntime)
		end
		if not char or isVehicleModel(char) or entitylib.getEntity(char) or entitylib.EntityThreads[char] then
			return
		end

		entitylib.EntityThreads[char] = task.spawn(function()
			local expire = os.clock() + 5
			local hum = char:FindFirstChildOfClass('Humanoid')
			while not hum and char.Parent and os.clock() < expire do
				task.wait()
				hum = char:FindFirstChildOfClass('Humanoid')
			end

			local humrootpart = hum and getNpcRootPart(char, hum)
			if hum and not humrootpart then
				local rootExpire = os.clock() + 3
				while not humrootpart and char.Parent and os.clock() < rootExpire do
					task.wait()
					humrootpart = getNpcRootPart(char, hum)
				end
			end

			local head = humrootpart and cloneref(char:FindFirstChild('Head') or humrootpart)
			if hum and humrootpart and char.Parent then
				local entity = {
					Connections = {},
					Character = char,
					Health = hum.Health,
					Head = head,
					Humanoid = hum,
					HumanoidRootPart = humrootpart,
					HipHeight = hum.HipHeight + (humrootpart.Size.Y / 2) + (hum.RigType == Enum.HumanoidRigType.R6 and 2 or 0),
					MaxHealth = hum.MaxHealth,
					NPC = true,
					Player = nil,
					RootPart = humrootpart,
					SpawnTime = spawntime or 0,
					TeamCheck = teamfunc
				}

				entity.Targetable = entitylib.targetCheck(entity)

				for _, connection in entitylib.getUpdateConnections(entity) do
					table.insert(entity.Connections, connection:Connect(function()
						entity.Health = hum.Health
						entity.MaxHealth = hum.MaxHealth
						entitylib.Events.EntityUpdated:Fire(entity)
					end))
				end

				table.insert(entity.Connections, char.AttributeChanged:Connect(function()
					local newTargetable = entitylib.targetCheck(entity)
					if entity.Targetable ~= newTargetable then
						entity.Targetable = newTargetable
						entitylib.Events.EntityUpdated:Fire(entity)
					end
				end))

				table.insert(entitylib.List, entity)
				entitylib.Events.EntityAdded:Fire(entity)
			end

			entitylib.EntityThreads[char] = nil
		end)
	end

	local function refreshEntity(inst)
		if not inst or not inst:IsA('Model') then
			return
		end
		local entity = entitylib.getEntity(inst)
		if entity then
			local newTargetable = entitylib.targetCheck(entity)
			if entity.Targetable ~= newTargetable then
				entity.Targetable = newTargetable
				entitylib.Events.EntityUpdated:Fire(entity)
			end
		elseif ls.isEnemyModel(inst) and inst:FindFirstChildOfClass('Humanoid') then
			entitylib.addNPC(inst)
		end
	end

	for _, tag in enemyTags do
		vape:Clean(collectionService:GetInstanceAddedSignal(tag):Connect(refreshEntity))
		vape:Clean(collectionService:GetInstanceRemovedSignal(tag):Connect(refreshEntity))
		for _, inst in collectionService:GetTagged(tag) do
			refreshEntity(inst)
		end
	end

	for _, tag in ignoredNpcTags do
		vape:Clean(collectionService:GetInstanceAddedSignal(tag):Connect(refreshEntity))
		vape:Clean(collectionService:GetInstanceRemovedSignal(tag):Connect(refreshEntity))
	end

	for _, entity in entitylib.List do
		entity.Targetable = entitylib.targetCheck(entity)
	end

	vape:Clean(function()
		entitylib.targetCheck = oldTargetCheck
		entitylib.isVulnerable = oldIsVulnerable
		entitylib.addEntity = oldAddEntity
	end)
end)

vape:Remove('Killaura')


run(function()
	local AutoReload
	local Threshold
	local lastReload = 0
	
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
						local ammo = ls.getAmmo(tool)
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
	local GunMod
	local NoRecoil
	local NoSpread
	local ForceAuto
	local RapidFire
	local FireIntervalMult
	local FastReload
	local ReloadMult
	local InstantDraw
	local NoSlowdown
	local NoFalloff
	local NoOverheat
	
	local origGunStats = {}
	local origHeatStats = {}
	local origRootAttrs = {}
	local origStatsOf = nil
	
	local reloadFields = {
		'ReloadTime',
		'ReloadTimeEmpty',
		'ReloadStart',
		'ReloadShell',
		'ReloadEnd',
		'ReloadTimeThumb',
		'ReloadTimeEmptyThumb'
	}
	
	local recoilRootAttrs = {
		KickScale = 0,
		KickUp = 0,
		KickBack = 0,
		KickFlip = 0,
		SlideKick = 0,
		SteadyRecoil = 1
	}
	
	local trackedFields = {
		'FireInterval',
		'Automatic',
		'Action',
		'Spread',
		'DrawTime',
		'MoveSpeed',
		'Control',
		'FalloffStart',
		'FalloffEnd',
		'FalloffMin',
		'ReloadTime',
		'ReloadTimeEmpty',
		'ReloadStart',
		'ReloadShell',
		'ReloadEnd',
		'ReloadTimeThumb',
		'ReloadTimeEmptyThumb'
	}
	
	local function cacheGunDefaults(guns)
		for id, stats in guns do
			if type(stats) ~= 'table' then continue end
			if not origGunStats[id] then
				local saved = {}
				for _, field in trackedFields do
					saved[field] = stats[field]
				end
				origGunStats[id] = saved
			end
			if type(stats.Heat) == 'table' and not origHeatStats[id] then
				origHeatStats[id] = {
					spinUp = stats.Heat.spinUp,
					cool = stats.Heat.cool,
					grace = stats.Heat.grace,
					lock = stats.Heat.lock
				}
			end
		end
	end
	
	local function applyStatsMod(stats, baseStats, baseHeat)
		if type(stats) ~= 'table' then return end
		baseStats = baseStats or stats
	
		if NoRecoil.Enabled then
			stats.Control = 100
		elseif baseStats.Control ~= nil then
			stats.Control = baseStats.Control
		end
	
		if NoSpread.Enabled then
			stats.Spread = 0
		else
			stats.Spread = baseStats.Spread
		end
	
		if ForceAuto.Enabled then
			stats.Automatic = true
			stats.Action = 'AUTO'
		else
			stats.Automatic = baseStats.Automatic
			stats.Action = baseStats.Action
		end
	
		if RapidFire.Enabled and type(baseStats.FireInterval) == 'number' then
			stats.FireInterval = math.max(0.025, baseStats.FireInterval * FireIntervalMult.Value)
		elseif baseStats.FireInterval ~= nil then
			stats.FireInterval = baseStats.FireInterval
		end
	
		if FastReload.Enabled then
			for _, field in reloadFields do
				if type(baseStats[field]) == 'number' then
					stats[field] = math.max(0.05, baseStats[field] * ReloadMult.Value)
				end
			end
		else
			for _, field in reloadFields do
				stats[field] = baseStats[field]
			end
		end
	
		if InstantDraw.Enabled and baseStats.DrawTime ~= nil then
			stats.DrawTime = 0.01
		else
			stats.DrawTime = baseStats.DrawTime
		end
	
		if NoSlowdown.Enabled and baseStats.MoveSpeed ~= nil then
			stats.MoveSpeed = 1
		else
			stats.MoveSpeed = baseStats.MoveSpeed
		end
	
		if NoFalloff.Enabled then
			if baseStats.FalloffStart ~= nil then stats.FalloffStart = 1000 end
			if baseStats.FalloffEnd ~= nil then stats.FalloffEnd = 1000 end
			if baseStats.FalloffMin ~= nil then stats.FalloffMin = 1 end
		else
			stats.FalloffStart = baseStats.FalloffStart
			stats.FalloffEnd = baseStats.FalloffEnd
			stats.FalloffMin = baseStats.FalloffMin
		end
	
		if type(stats.Heat) == 'table' then
			if NoOverheat.Enabled then
				stats.Heat.spinUp = 0
				stats.Heat.cool = 0.01
				stats.Heat.grace = 0
				stats.Heat.lock = 0
			elseif baseHeat then
				stats.Heat.spinUp = baseHeat.spinUp
				stats.Heat.cool = baseHeat.cool
				stats.Heat.grace = baseHeat.grace
				stats.Heat.lock = baseHeat.lock
			end
		end
	end
	
	local function applyRootAttrs(tool)
		if not ls.isGunTool(tool) then return end
		local root = tool:FindFirstChild('Root')
		if not root then return end
	
		if not origRootAttrs[root] then
			local saved = {}
			for attr in recoilRootAttrs do
				saved[attr] = root:GetAttribute(attr)
			end
			origRootAttrs[root] = saved
		end
	
		local saved = origRootAttrs[root]
		for attr, modVal in recoilRootAttrs do
			if NoRecoil.Enabled then
				root:SetAttribute(attr, modVal)
			else
				root:SetAttribute(attr, saved[attr])
			end
		end
	end
	
	local function restoreAllRootAttrs()
		for root, saved in origRootAttrs do
			if root and root.Parent then
				for attr, val in saved do
					pcall(function()
						root:SetAttribute(attr, val)
					end)
				end
			end
		end
		table.clear(origRootAttrs)
	end
	
	local function applyAllGuns()
		local sharedMod = ls.PistolShared
		if sharedMod and type(sharedMod.Guns) == 'table' then
			cacheGunDefaults(sharedMod.Guns)
			for id, stats in sharedMod.Guns do
				if type(stats) == 'table' then
					applyStatsMod(stats, origGunStats[id], origHeatStats[id])
				end
			end
	
			if type(sharedMod.statsOf) == 'function' and not origStatsOf then
				origStatsOf = sharedMod.statsOf
				sharedMod.statsOf = function(tool)
					local res = origStatsOf(tool)
					if GunMod.Enabled and type(res) == 'table' then
						local gunId = tool and (tool:GetAttribute('GunId') or tool.Name) or sharedMod.Starter
						if res ~= sharedMod.Guns[gunId] then
							local clone = table.clone(res)
							if type(res.Heat) == 'table' then
								clone.Heat = table.clone(res.Heat)
							end
							applyStatsMod(clone, origGunStats[gunId] or res, origHeatStats[gunId])
							clone.MagSize = res.MagSize
							clone.Reserve = res.Reserve
							return clone
						end
					end
					return res
				end
			end
		end
	
		local bp = lplr:FindFirstChildOfClass('Backpack')
		if bp then
			for _, child in bp:GetChildren() do
				applyRootAttrs(child)
			end
		end
		local char = lplr.Character
		if char then
			for _, child in char:GetChildren() do
				applyRootAttrs(child)
			end
		end
	end
	
	local function restoreAllGuns()
		local sharedMod = ls.PistolShared
		if sharedMod then
			if origStatsOf then
				sharedMod.statsOf = origStatsOf
				origStatsOf = nil
			end
			if type(sharedMod.Guns) == 'table' then
				for id, saved in origGunStats do
					local stats = sharedMod.Guns[id]
					if type(stats) == 'table' then
						for field, val in saved do
							stats[field] = val
						end
						local heatSaved = origHeatStats[id]
						if type(stats.Heat) == 'table' and heatSaved then
							stats.Heat.spinUp = heatSaved.spinUp
							stats.Heat.cool = heatSaved.cool
							stats.Heat.grace = heatSaved.grace
							stats.Heat.lock = heatSaved.lock
						end
					end
				end
			end
		end
	
		restoreAllRootAttrs()
	end
	
	local function hookContainer(container)
		if not container then return end
		for _, child in container:GetChildren() do
			applyRootAttrs(child)
		end
		GunMod:Clean(container.ChildAdded:Connect(function(child)
			task.wait(0.05)
			if GunMod.Enabled then
				applyRootAttrs(child)
			end
		end))
	end
	
	GunMod = vape.Categories.Combat:CreateModule({
		Name = 'GunMod',
		Function = function(callback)
			if callback then
				if not ls.PistolShared then
					task.spawn(function()
						for _ = 1, 25 do
							if not GunMod.Enabled then return end
							if ls.PistolShared then
								applyAllGuns()
								return
							end
							task.wait(0.25)
						end
					end)
				end
				applyAllGuns()
				hookContainer(lplr:FindFirstChildOfClass('Backpack'))
				hookContainer(lplr.Character)
	
				GunMod:Clean(lplr.CharacterAdded:Connect(function(newChar)
					task.wait(0.3)
					if GunMod.Enabled then
						applyAllGuns()
						hookContainer(newChar)
						hookContainer(lplr:FindFirstChildOfClass('Backpack'))
					end
				end))
	
				GunMod:Clean(runService.RenderStepped:Connect(function()
					if NoRecoil.Enabled and gameCamera and gameCamera:GetAttribute('ShotShake') ~= nil then
						gameCamera:SetAttribute('ShotShake', CFrame.identity)
					end
				end))
			else
				restoreAllGuns()
			end
		end,
		Tooltip = 'Modifies gun stats: no recoil, no spread, full auto, rapid fire, fast reload, and more'
	})
	NoRecoil = GunMod:CreateToggle({
		Name = 'No Recoil',
		Default = true,
		Function = function()
			if GunMod.Enabled then applyAllGuns() end
		end
	})
	NoSpread = GunMod:CreateToggle({
		Name = 'No Spread',
		Default = true,
		Function = function()
			if GunMod.Enabled then applyAllGuns() end
		end
	})
	ForceAuto = GunMod:CreateToggle({
		Name = 'Force Automatic',
		Default = true,
		Function = function()
			if GunMod.Enabled then applyAllGuns() end
		end
	})
	RapidFire = GunMod:CreateToggle({
		Name = 'Rapid Fire',
		Default = false,
		Function = function(callback)
			if FireIntervalMult and FireIntervalMult.Object then
				FireIntervalMult.Object.Visible = callback
			end
			if GunMod.Enabled then applyAllGuns() end
		end
	})
	FireIntervalMult = GunMod:CreateSlider({
		Name = 'Fire Delay Mult',
		Min = 0.1,
		Max = 1,
		Default = 0.5,
		Decimal = 100,
		Darker = true,
		Visible = false,
		Function = function()
			if GunMod.Enabled then applyAllGuns() end
		end,
		Suffix = function()
			return 'x'
		end
	})
	FastReload = GunMod:CreateToggle({
		Name = 'Fast Reload',
		Default = true,
		Function = function(callback)
			if ReloadMult and ReloadMult.Object then
				ReloadMult.Object.Visible = callback
			end
			if GunMod.Enabled then applyAllGuns() end
		end
	})
	ReloadMult = GunMod:CreateSlider({
		Name = 'Reload Time Mult',
		Min = 0.1,
		Max = 1,
		Default = 0.4,
		Decimal = 100,
		Darker = true,
		Visible = true,
		Function = function()
			if GunMod.Enabled then applyAllGuns() end
		end,
		Suffix = function()
			return 'x'
		end
	})
	InstantDraw = GunMod:CreateToggle({
		Name = 'Instant Draw',
		Default = true,
		Function = function()
			if GunMod.Enabled then applyAllGuns() end
		end
	})
	NoSlowdown = GunMod:CreateToggle({
		Name = 'No Move Slowdown',
		Default = true,
		Function = function()
			if GunMod.Enabled then applyAllGuns() end
		end
	})
	NoFalloff = GunMod:CreateToggle({
		Name = 'No Damage Falloff',
		Default = true,
		Function = function()
			if GunMod.Enabled then applyAllGuns() end
		end
	})
	NoOverheat = GunMod:CreateToggle({
		Name = 'No Overheat / SpinUp',
		Default = true,
		Function = function()
			if GunMod.Enabled then applyAllGuns() end
		end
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
					local char = lplr.Character
					local hum = char and char:FindFirstChildOfClass('Humanoid')
					local canShoot = char and hum and hum.Health > 0 and not char:GetAttribute('Knocked') and not char:GetAttribute('OnCot')
					local tool = canShoot and ls.getGunTool() or nil
					local ammo = tool and ls.getAmmo(tool)
					local target = (tool and ammo ~= 0) and getTriggerBotTarget() or nil
	
					if target then
						targetinfo.Targets[target] = os.clock() + 1
						local stats = ls.getGunStats(tool)
						local interval = stats and tonumber(stats.FireInterval) or 0.1
						local cooldown = getShotCooldown(tool)
						local wantHold = stats and stats.Automatic == true and ShootDelay.Value <= interval
	
						if wantHold and ls.setFiring(true, tool) then
							delayCheck = os.clock() + cooldown
						elseif delayCheck < os.clock() then
							ls.fireOnce(tool)
							delayCheck = os.clock() + cooldown
						end
					else
						ls.setFiring(false, tool)
					end
					task.wait()
				until not TriggerBot.Enabled
				ls.setFiring(false)
			else
				ls.setFiring(false)
			end
		end,
		Tooltip = 'Automatically fires semi & automatic guns when an enemy enters your crosshair'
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
	local AutoRest
	local Mode
	local InstantHold
	local ReturnAfterRevive
	local Cooldown
	
	local lastAction = 0
	local savedReturnCF = nil
	local wasDowned = false
	
	local function triggerPrompt(prompt)
		if not prompt or not prompt.Parent or not prompt.Enabled or not fireproximityprompt then
			return false
		end
	
		local origHold = prompt.HoldDuration
		if InstantHold.Enabled and origHold > 0 then
			pcall(function()
				prompt.HoldDuration = 0
			end)
		end
	
		local ok = pcall(fireproximityprompt, prompt)
	
		if InstantHold.Enabled and origHold > 0 and prompt.Parent then
			task.delay(0.1, function()
				if prompt and prompt.Parent then
					pcall(function()
						prompt.HoldDuration = origHold
					end)
				end
			end)
		end
	
		return ok
	end
	
	AutoRest = vape.Categories.World:CreateModule({
		Name = 'AutoRest',
		Function = function(callback)
			if callback then
				savedReturnCF = nil
				wasDowned = false
	
				repeat
					local char = lplr.Character
					local hum = char and char:FindFirstChildOfClass('Humanoid')
					local hrp = char and char:FindFirstChild('HumanoidRootPart')
	
					if char and hum and hrp and hum.Health > 0 and not char:GetAttribute('AllowDeath') then
						local knocked = char:GetAttribute('Knocked') == true
						local onCot = char:GetAttribute('OnCot') == true
	
						if knocked then
							wasDowned = true
							if Mode.Value == 'Reset' then
								if os.clock() - lastAction >= Cooldown.Value then
									lastAction = os.clock()
									pcall(function()
										hum.Health = 0
										hum:ChangeState(Enum.HumanoidStateType.Dead)
									end)
									if hum.Health > 0 then
										pcall(char.BreakJoints, char)
									end
								end
							elseif not onCot and os.clock() - lastAction >= Cooldown.Value then
								local truck = ls.getTruck()
								local prompt, cotCF = ls.getTruckCotTarget(truck)
								if cotCF then
									if ReturnAfterRevive.Enabled and not savedReturnCF then
										savedReturnCF = hrp.CFrame
									end
	
									lastAction = os.clock()
									if (hrp.Position - cotCF.Position).Magnitude > 6 then
										hrp.AssemblyLinearVelocity = Vector3.zero
										hrp.CFrame = cotCF + Vector3.new(0, 2.5, 0)
										task.wait(0.08)
									end
	
									if not prompt then
										prompt = ls.getTruckCotTarget(truck)
									end
									if prompt then
										triggerPrompt(prompt)
									end
								end
							end
						elseif wasDowned and not onCot then
							wasDowned = false
							if ReturnAfterRevive.Enabled and savedReturnCF then
								local ret = savedReturnCF
								savedReturnCF = nil
								task.wait(0.25)
								if AutoRest.Enabled and lplr.Character == char and hrp.Parent and hum.Health > 0 and not char:GetAttribute('Knocked') then
									hrp.AssemblyLinearVelocity = Vector3.zero
									hrp.CFrame = ret
								end
							end
						end
					else
						wasDowned = false
						savedReturnCF = nil
					end
	
					task.wait(0.1)
				until not AutoRest.Enabled
			else
				savedReturnCF = nil
				wasDowned = false
			end
		end,
		Tooltip = 'Automatically rests on the Truck Cot or resets your character when downed'
	})
	Mode = AutoRest:CreateDropdown({
		Name = 'Mode',
		List = {'Truck Cot', 'Reset'},
		Function = function(val)
			if InstantHold and InstantHold.Object then
				InstantHold.Object.Visible = val == 'Truck Cot'
			end
			if ReturnAfterRevive and ReturnAfterRevive.Object then
				ReturnAfterRevive.Object.Visible = val == 'Truck Cot'
			end
		end
	})
	InstantHold = AutoRest:CreateToggle({
		Name = 'Instant Hold',
		Default = true
	})
	ReturnAfterRevive = AutoRest:CreateToggle({
		Name = 'Return After Revive',
		Default = false
	})
	Cooldown = AutoRest:CreateSlider({
		Name = 'Cooldown',
		Min = 0.2,
		Max = 5,
		Default = 0.6,
		Decimal = 10,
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

run(function()
	local AutoTruckTP
	local Destination
	local SlotsLeft
	local WaitUntilEmptied
	local AutoDeposit
	local TPBack
	local SafeDistance
	local Cooldown
	
	local lastTP = 0
	local waitingEmpty = false
	local savedReturnCF = nil
	
	AutoTruckTP = vape.Categories.World:CreateModule({
		Name = 'AutoTruckTP',
		Function = function(callback)
			if callback then
				waitingEmpty = false
				savedReturnCF = nil
	
				repeat
					local char = lplr.Character
					local hum = char and char:FindFirstChildOfClass('Humanoid')
					local hrp = char and char:FindFirstChild('HumanoidRootPart')
	
					if char and hum and hrp and hum.Health > 0 and not hum.SeatPart and not char:GetAttribute('Knocked') and not char:GetAttribute('OnCot') then
						local carried = ls.getCarriedLootCount()
						local maxSlots = ls.getMaxSlots()
						local triggerCount = math.max(1, maxSlots - SlotsLeft.Value)
	
						if carried < triggerCount then
							if waitingEmpty and carried == 0 and TPBack.Enabled and savedReturnCF then
								local ret = savedReturnCF
								savedReturnCF = nil
								waitingEmpty = false
								task.wait(0.2)
								if AutoTruckTP.Enabled and lplr.Character == char and hrp.Parent and hum.Health > 0 then
									hrp.AssemblyLinearVelocity = Vector3.zero
									hrp.CFrame = ret
								end
							elseif not WaitUntilEmptied.Enabled or carried == 0 then
								waitingEmpty = false
								savedReturnCF = nil
							end
						elseif not (WaitUntilEmptied.Enabled and waitingEmpty) and os.clock() - lastTP >= Cooldown.Value then
							local truck = ls.getTruck()
							local prompt, destCF = ls.getTruckDropTarget(truck, Destination.Value)
							if destCF then
								local dist = (hrp.Position - destCF.Position).Magnitude
								if dist > SafeDistance.Value then
									if TPBack.Enabled and not savedReturnCF then
										savedReturnCF = hrp.CFrame
									end
									lastTP = os.clock()
									waitingEmpty = true
									hrp.AssemblyLinearVelocity = Vector3.zero
									hrp.CFrame = destCF
	
									if AutoDeposit.Enabled and prompt and prompt.Enabled and fireproximityprompt then
										task.wait(0.1)
										pcall(fireproximityprompt, prompt)
									end
								else
									waitingEmpty = true
								end
							end
						end
					end
	
					task.wait(0.2)
				until not AutoTruckTP.Enabled
			else
				waitingEmpty = false
				savedReturnCF = nil
			end
		end,
		Tooltip = 'Automatically teleports to the Truck / Home when your loot inventory is full'
	})
	Destination = AutoTruckTP:CreateDropdown({
		Name = 'Destination',
		List = {'Truck Floor', 'Truck Pen', 'Truck Ramp'}
	})
	SlotsLeft = AutoTruckTP:CreateSlider({
		Name = 'Trigger Slots Left',
		Min = 0,
		Max = 4,
		Default = 0,
		Tooltip = '0 = teleport only when completely full'
	})
	WaitUntilEmptied = AutoTruckTP:CreateToggle({
		Name = 'Wait Until Emptied',
		Default = true
	})
	AutoDeposit = AutoTruckTP:CreateToggle({
		Name = 'Auto Deposit Prompt',
		Default = false,
		Tooltip = 'Fires any deposit/pen/bank ProximityPrompt found at the destination'
	})
	TPBack = AutoTruckTP:CreateToggle({
		Name = 'Return When Emptied',
		Default = false
	})
	SafeDistance = AutoTruckTP:CreateSlider({
		Name = 'Truck Safe Radius',
		Min = 8,
		Max = 50,
		Default = 20,
		Suffix = function(val)
			return val == 1 and 'stud' or 'studs'
		end
	})
	Cooldown = AutoTruckTP:CreateSlider({
		Name = 'Cooldown',
		Min = 1,
		Max = 15,
		Default = 3,
		Suffix = function(val)
			return val == 1 and 'second' or 'seconds'
		end
	})
end)