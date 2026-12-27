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

	local _, vim = pcall(function()
		return cloneref(game:GetService('VirtualInputManager'))
	end)

	local HudLayout, TouchKeys, UiScale
	pcall(function()
		HudLayout = require(replicatedStorage.Shared.Logic.HudLayout)
		TouchKeys = require(replicatedStorage.Client.TouchKeys)
		UiScale = require(replicatedStorage.Client.UI.Scale)
	end)

	sg = {
		Sprint = require(lplr.PlayerScripts.Client.Combat.Sprint),
		Feedback = require(lplr.PlayerScripts.Client.Combat.Feedback),
		CameraController = require(lplr.PlayerScripts.Client.Controllers.CameraController),
		VelocityTracker = VelocityTracker,
		Weapons = select(2, pcall(function()
			return require(replicatedStorage.Shared.Config.Weapons)
		end)),
		Items = select(2, pcall(function()
			return require(replicatedStorage.Shared.Config.Items)
		end)),
		AimLogic = select(2, pcall(function()
			return require(replicatedStorage.Shared.Logic.Aim)
		end))
	}

	if type(sg.Weapons) ~= 'table' then sg.Weapons = nil end
	if type(sg.Items) ~= 'table' then sg.Items = nil end
	if type(sg.AimLogic) ~= 'table' then sg.AimLogic = nil end

	local touchCache = {}
	local activeTouch = {}
	local sendTouchWorks = nil
	local workingTouchId = 1

	local function getUiScale()
		if UiScale and UiScale.get then
			local ok, scale = pcall(UiScale.get)
			if ok and type(scale) == 'number' and scale > 0 then
				return scale
			end
		end
		return 1
	end

	local function getLayoutRect(field, slotIndex)
		if not (HudLayout and TouchKeys) then
			return nil, 1
		end

		local ok, layout = pcall(function()
			return HudLayout.compute(TouchKeys.screen())
		end)
		if (not ok or type(layout) ~= 'table' or layout.attack == nil) and inputService.TouchEnabled then
			local ok2, layout2 = pcall(function()
				return HudLayout.compute(TouchKeys.screen({touch = true}))
			end)
			if ok2 and type(layout2) == 'table' then
				ok, layout = true, layout2
			end
		end

		if not (ok and type(layout) == 'table') then
			return nil, 1
		end

		local value = layout[field]
		if slotIndex ~= nil then
			value = type(value) == 'table' and value[slotIndex] or nil
		end

		return value, getUiScale()
	end

	local function isEffectivelyVisible(obj)
		if not (obj and obj:IsA('GuiObject') and obj:IsDescendantOf(lplr.PlayerGui)) then
			return false
		end
		if not obj.Visible or obj.AbsoluteSize.X < 16 or obj.AbsoluteSize.Y < 16 then
			return false
		end

		local cur = obj.Parent
		while cur and cur ~= lplr.PlayerGui do
			if cur:IsA('ScreenGui') then
				if not cur.Enabled then
					return false
				end
				break
			elseif cur:IsA('GuiObject') and not cur.Visible then
				return false
			end
			cur = cur.Parent
		end

		return true
	end

	local function getScreenCenter(guiObj)
		local sgGui = guiObj:FindFirstAncestorOfClass('ScreenGui')
		local inset = (sgGui and sgGui.IgnoreGuiInset) and Vector2.zero or guiService:GetGuiInset()
		return guiObj.AbsolutePosition + guiObj.AbsoluteSize / 2 + inset
	end

	local function isLayoutMatch(obj, rx, ry, rw, rh, cx, cy)
		local size = obj.AbsoluteSize
		local center = obj.AbsolutePosition + size / 2
		local pad = 16
		local inside = center.X >= (rx - pad) and center.X <= (rx + rw + pad)
			and center.Y >= (ry - pad) and center.Y <= (ry + rh + pad)
		if not inside then
			return false, math.huge
		end

		local dist = (Vector2.new(cx, cy) - center).Magnitude
		if dist > math.max(rw, rh) * 0.75 then
			return false, math.huge
		end

		local penalty = obj:IsA('GuiButton') and 0 or 500
		return true, dist + penalty + math.abs(size.X - rw) * 0.15
	end

	local function matchesButtonFallback(obj, kind)
		if not obj:IsA('GuiButton') then
			return false
		end

		local name = obj.Name:lower()
		local full = obj:GetFullName():lower()

		if kind == 'throw' then
			if name:find('throw') or name:find('spear') or full:find('throw') then
				return true
			end
			for _, child in obj:GetChildren() do
				if child:IsA('TextLabel') then
					local txt = child.Text:lower()
					if txt == 'throw' or txt == 'spear' then
						return true
					end
				end
			end
		elseif kind == 'attack' then
			if name == 'attack' or name == 'primary' or full:find('attack') or full:find('swing') or full:find('melee') or full:find('slash') then
				return true
			end
			for _, child in obj:GetChildren() do
				if child:IsA('TextLabel') then
					local txt = child.Text:lower()
					if txt == 'attack' or txt == 'swing' or txt == 'hit' then
						return true
					end
				end
			end
		end

		return false
	end

	local function findHudControl(kind, slotIndex)
		local cacheKey = slotIndex and (kind .. '_' .. tostring(slotIndex)) or kind
		local cached = touchCache[cacheKey]
		if cached and isEffectivelyVisible(cached) then
			return cached, getScreenCenter(cached)
		end
		touchCache[cacheKey] = nil

		local layoutField = kind == 'throw' and 'throw' or (kind == 'slot' and 'slots' or 'attack')
		local rect, scale = getLayoutRect(layoutField, slotIndex)
		local bestCtrl, bestScore = nil, math.huge

		if type(rect) == 'table' and rect.x and rect.y and rect.w and rect.h then
			local rx, ry, rw, rh = rect.x * scale, rect.y * scale, rect.w * scale, rect.h * scale
			local cx, cy = rx + rw / 2, ry + rh / 2

			for _, obj in lplr.PlayerGui:GetDescendants() do
				if isEffectivelyVisible(obj) and (obj:IsA('GuiButton') or obj.Active) then
					local ok, score = isLayoutMatch(obj, rx, ry, rw, rh, cx, cy)
					if ok and score < bestScore then
						bestCtrl, bestScore = obj, score
					end
				end
			end

			if bestCtrl then
				touchCache[cacheKey] = bestCtrl
				return bestCtrl, getScreenCenter(bestCtrl)
			end
		end

		if kind == 'attack' or kind == 'throw' then
			for _, obj in lplr.PlayerGui:GetDescendants() do
				if isEffectivelyVisible(obj) and matchesButtonFallback(obj, kind) then
					touchCache[cacheKey] = obj
					return obj, getScreenCenter(obj)
				end
			end
		end

		if type(rect) == 'table' and rect.x and rect.y and rect.w and rect.h then
			return nil, Vector2.new((rect.x + rect.w / 2) * scale, (rect.y + rect.h / 2) * scale)
		end

		return nil, nil
	end

	local function fireSignalList(signal, ...)
		if not getconnections then
			return false
		end
		local ok, conns = pcall(getconnections, signal)
		if not ok or type(conns) ~= 'table' then
			return false
		end
		local fired = false
		for _, conn in conns do
			if conn.Enabled ~= false and conn.Function then
				fired = true
				task.spawn(pcall, conn.Function, ...)
			end
		end
		return fired
	end

	local function triggerGuiControl(ctrl, pos, isDown, fakeInput)
		if not ctrl then
			return false
		end

		if isDown then
			local ok = fireSignalList(ctrl.InputBegan, fakeInput)
			if ctrl:IsA('GuiButton') and firesignal then
				pcall(firesignal, ctrl.MouseButton1Down)
				ok = true
			end
			return ok
		else
			fakeInput.UserInputState = Enum.UserInputState.End
			local ok = fireSignalList(ctrl.InputEnded, fakeInput)
			if ctrl:IsA('GuiButton') and firesignal then
				pcall(firesignal, ctrl.MouseButton1Up)
				pcall(firesignal, ctrl.Activated)
				ok = true
			end
			return ok
		end
	end

	local touchInsetAdjust = Vector2.zero

	local function probeSendTouch(touchId, pos, ctrl)
		local sawUis, sawCtrl = false, false
		local c1 = inputService.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch then
				sawUis = true
			end
		end)
		local c2 = ctrl and ctrl.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch then
				sawCtrl = true
			end
		end)
		local ok = pcall(function()
			vim:SendTouchEvent(touchId, 0, pos.X, pos.Y)
		end)
		task.wait(0.025)
		c1:Disconnect()
		if c2 then
			c2:Disconnect()
		end
		if not ok then
			return false, false
		end
		return sawUis, sawCtrl
	end

	local Touch = {}

	Touch.GetLayoutRect = getLayoutRect
	Touch.FindControl = findHudControl

	Touch.Release = function(holdKey)
		local state = activeTouch[holdKey]
		if not state then
			return
		end
		activeTouch[holdKey] = nil

		if state.mode == 'vim' and vim then
			pcall(function()
				vim:SendTouchEvent(state.touchId, 2, state.pos.X, state.pos.Y)
			end)
		elseif state.mode == 'signal' then
			triggerGuiControl(state.ctrl, state.pos, false, state.fakeInput)
		end
	end

	Touch.Press = function(holdKey, kind, slotIndex)
		Touch.Release(holdKey)

		local ctrl, pos = findHudControl(kind, slotIndex)
		if not pos then
			return false
		end

		if vim and sendTouchWorks ~= false then
			if sendTouchWorks == nil then
				local candidates = {workingTouchId, 0}
				for _, tid in candidates do
					local tryPos = pos + touchInsetAdjust
					local sawUis, sawCtrl = probeSendTouch(tid, tryPos, ctrl)
					if sawUis and (not ctrl or sawCtrl) then
						workingTouchId = tid
						sendTouchWorks = true
						activeTouch[holdKey] = {mode = 'vim', touchId = tid, pos = tryPos}
						return true
					end
					pcall(function()
						vim:SendTouchEvent(tid, 2, tryPos.X, tryPos.Y)
					end)

					if sawUis and ctrl and not sawCtrl then
						local inset = guiService:GetGuiInset()
						if inset.Magnitude > 0 then
							for _, offset in {-inset, inset} do
								local adjPos = pos + offset
								local u2, k2 = probeSendTouch(tid, adjPos, ctrl)
								if u2 and k2 then
									touchInsetAdjust = offset
									workingTouchId = tid
									sendTouchWorks = true
									activeTouch[holdKey] = {mode = 'vim', touchId = tid, pos = adjPos}
									return true
								end
								pcall(function()
									vim:SendTouchEvent(tid, 2, adjPos.X, adjPos.Y)
								end)
							end
						end
					end
				end
				sendTouchWorks = false
			else
				local tryPos = pos + touchInsetAdjust
				local ok = pcall(function()
					vim:SendTouchEvent(workingTouchId, 0, tryPos.X, tryPos.Y)
				end)
				if ok then
					activeTouch[holdKey] = {mode = 'vim', touchId = workingTouchId, pos = tryPos}
					return true
				end
			end
		end

		if ctrl then
			local fakeInput = {
				UserInputType = Enum.UserInputType.Touch,
				UserInputState = Enum.UserInputState.Begin,
				KeyCode = Enum.KeyCode.Unknown,
				Position = Vector3.new(pos.X, pos.Y, 0),
				Delta = Vector3.zero
			}
			if triggerGuiControl(ctrl, pos, true, fakeInput) then
				activeTouch[holdKey] = {mode = 'signal', ctrl = ctrl, pos = pos, fakeInput = fakeInput}
				return true
			end
		end

		return false
	end

	Touch.Tap = function(holdKey, kind, slotIndex, holdS)
		if not Touch.Press(holdKey, kind, slotIndex) then
			return false
		end
		task.wait(holdS or 0.035)
		Touch.Release(holdKey)
		return true
	end

	sg.Touch = Touch

	local aimHooks = {}
	local oldAimHook

	local function syncAimHook()
		if not (sg and sg.CameraController and sg.CameraController.aim) then
			return
		end

		if next(aimHooks) ~= nil then
			if not oldAimHook then
				oldAimHook = hookfunction(sg.CameraController.aim, function(...)
					local res = table.pack(oldAimHook(...))
					local ordered = {}
					for _, entry in aimHooks do
						table.insert(ordered, entry)
					end
					table.sort(ordered, function(a, b)
						return a.priority > b.priority
					end)
					for _, entry in ordered do
						if entry.fn(res, ...) then
							break
						end
					end
					return unpack(res, 1, res.n)
				end)
			end
		elseif oldAimHook then
			if restorefunction then
				restorefunction(sg.CameraController.aim)
			else
				hookfunction(sg.CameraController.aim, oldAimHook)
			end
			oldAimHook = nil
		end
	end

	sg.SetAimHook = function(key, priority, fn)
		if fn then
			aimHooks[key] = {
				priority = priority or 0,
				fn = fn
			}
		else
			aimHooks[key] = nil
		end
		syncAimHook()
	end

	local function bindInventorySnapshot(remotes)
		local snap = remotes and remotes:FindFirstChild('InventorySnapshot')
		if snap and snap:IsA('RemoteEvent') then
			vape:Clean(snap.OnClientEvent:Connect(function(state)
				if type(state) == 'table' then
					sg.Inventory = state
				end
			end))
		end
	end

	local remotesFolder = replicatedStorage:FindFirstChild('Remotes')
	if remotesFolder then
		bindInventorySnapshot(remotesFolder)
	else
		local conn
		conn = replicatedStorage.ChildAdded:Connect(function(child)
			if child.Name == 'Remotes' then
				conn:Disconnect()
				bindInventorySnapshot(child)
			end
		end)
		vape:Clean(conn)
	end

	if not sg.Inventory and getgc then
		pcall(function()
			for _, obj in getgc(true) do
				if type(obj) == 'table'
					and type(rawget(obj, 'hotbar')) == 'table'
					and type(rawget(obj, 'ammo')) == 'table'
					and type(rawget(obj, 'selected')) == 'number'
				then
					sg.Inventory = obj
					break
				end
			end
		end)
	end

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
		for holdKey in table.clone(activeTouch) do
			Touch.Release(holdKey)
		end
		table.clear(touchCache)
		table.clear(aimHooks)
		syncAimHook()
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
	local SilentAura
	
	local function Hook(res)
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
			return true
		end
	
		return false
	end
	
	SilentAura = vape.Categories.Combat:CreateModule({
		Name = 'SilentAura',
		Function = function(callback)
			if callback then
				if sg and sg.SetAimHook then
					sg.SetAimHook('SilentAura', 5, Hook)
				end
			else
				if sg and sg.SetAimHook then
					sg.SetAimHook('SilentAura', 5, nil)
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
	
	local Particles, Boxes, AttackDelay = {}, {}, os.clock()
	local currentTarget
	local swingBusy = false
	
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
	
	local function triggerSwing()
		if swingBusy then
			return
		end
		if guiService.MenuIsOpen then
			return
		end
		if vape.gui and vape.gui.ScaledGui and vape.gui.ScaledGui.ClickGui.Visible then
			return
		end
	
		if inputService.TouchEnabled and sg and sg.Touch then
			swingBusy = true
			pcall(sg.Touch.Tap, 'killaura', 'attack', nil, 0.035)
			swingBusy = false
			return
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
	
	local function hookAim(res)
		local target = currentTarget
	
		if target and target.Character and target.RootPart and target.Health > 0 then
			local closest = getClosestPoint(target, res[1])
			targetinfo.Targets[target] = os.clock() + 1
			res[2] = CFrame.lookAt(res[1], closest).LookVector * res[2].Magnitude
			return true
		end
	
		return false
	end
	
	Killaura = vape.Categories.Blatant:CreateModule({
		Name = 'Killaura',
		Function = function(callback)
			if callback then
				if sg and sg.SetAimHook then
					sg.SetAimHook('Killaura', 10, hookAim)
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
				swingBusy = false
	
				if sg and sg.Touch then
					sg.Touch.Release('killaura')
				end
	
				if sg and sg.SetAimHook then
					sg.SetAimHook('Killaura', 10, nil)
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
	local ProjectileAura
	local Targets
	local TargetPart
	local Range
	local MinRange
	local AngleSlider
	local BowCharge
	local Bows
	local Blowgun
	local Snowballs
	local Spears
	local AutoSwitch
	local SwitchBack
	local KillauraCheck
	local FaceTarget
	local RequireAim
	
	local _, vim = pcall(function()
		return cloneref(game:GetService('VirtualInputManager'))
	end)
	
	local Weapons = sg.Weapons or select(2, pcall(function()
		return require(replicatedStorage.Shared.Config.Weapons)
	end))
	local Items = sg.Items or select(2, pcall(function()
		return require(replicatedStorage.Shared.Config.Items)
	end))
	local AimLogic = sg.AimLogic or select(2, pcall(function()
		return require(replicatedStorage.Shared.Logic.Aim)
	end))
	
	if type(Weapons) ~= 'table' then Weapons = nil end
	if type(Items) ~= 'table' then Items = nil end
	if type(AimLogic) ~= 'table' then AimLogic = nil end
	
	local weaponRows = Weapons and Weapons.rows or {}
	local modelToId = {}
	local idLookup = {}
	
	for id in weaponRows do
		idLookup[id:lower()] = id
	end
	
	if Items and type(Items.byId) == 'table' then
		for id, def in Items.byId do
			if type(id) == 'string' then
				idLookup[id:lower()] = id
				if type(def) == 'table' and type(def.model) == 'string' then
					modelToId[def.model:lower()] = id
				end
			end
		end
	end
	
	local numberKeys = {
		Enum.KeyCode.One,
		Enum.KeyCode.Two,
		Enum.KeyCode.Three,
		Enum.KeyCode.Four,
		Enum.KeyCode.Five,
		Enum.KeyCode.Six
	}
	
	local rayCheck = RaycastParams.new()
	rayCheck.FilterType = Enum.RaycastFilterType.Exclude
	rayCheck.RespectCanCollide = true
	
	local arcRayCheck = RaycastParams.new()
	arcRayCheck.FilterType = Enum.RaycastFilterType.Exclude
	arcRayCheck.RespectCanCollide = true
	
	local fireDelays = {}
	local currentTarget
	local isThrowingSpear = false
	local heldMode
	local lastSolvedDir
	local lastSolvedAt = 0
	local lastPitchSent = 0
	local oldZero, oldSight
	
	local function normalizeName(name)
		return tostring(name):lower():gsub('^%s+', ''):gsub('%s+$', ''):gsub('[%s%-]+', '_')
	end
	
	local function resolveWeapon(raw)
		if type(raw) ~= 'string' or raw == '' then
			return nil, nil
		end
	
		local rawLower = raw:lower()
		local norm = normalizeName(raw)
		local id = idLookup[norm] or idLookup[rawLower] or modelToId[rawLower]
		if id and weaponRows[id] then
			return id, weaponRows[id]
		end
	
		return nil, nil
	end
	
	local function isWeaponClassEnabled(className)
		if className == 'bow' then
			return Bows.Enabled
		elseif className == 'blowgun' then
			return Blowgun.Enabled
		elseif className == 'throw' then
			return Snowballs.Enabled
		elseif className == 'spear' then
			return Spears.Enabled
		end
		return false
	end
	
	local function hasAmmoFor(className)
		if className ~= 'bow' and className ~= 'blowgun' then
			return true
		end
	
		local inv = sg.Inventory
		if type(inv) ~= 'table' or type(inv.ammo) ~= 'table' then
			return true
		end
	
		local ammoList = Items and Items.ammoFor and Items.ammoFor[className]
		if type(ammoList) ~= 'table' then
			return true
		end
	
		local total = 0
		for _, kind in ammoList do
			total += (inv.ammo[kind] or 0)
		end
		return total > 0
	end
	
	local function getHeldWeapon()
		local char = lplr.Character
		if not char then
			return nil, nil
		end
	
		for _, attr in {'Held', 'HeldItem', 'Item', 'Weapon', 'ItemId'} do
			local id, weapon = resolveWeapon(char:GetAttribute(attr))
			if id then
				return id, weapon
			end
		end
	
		for _, child in char:GetChildren() do
			if child:IsA('Tool') or child:IsA('Model') then
				for _, attr in {'ItemId', 'Item', 'Weapon'} do
					local id, weapon = resolveWeapon(child:GetAttribute(attr))
					if id then
						return id, weapon
					end
				end
	
				local id, weapon = resolveWeapon(child.Name)
				if id then
					return id, weapon
				end
			end
		end
	
		local inv = sg.Inventory
		if type(inv) == 'table' and type(inv.selected) == 'number' and inv.selected >= 1 and type(inv.hotbar) == 'table' then
			local entry = inv.hotbar[inv.selected]
			if type(entry) == 'table' then
				return resolveWeapon(entry.item)
			end
		end
	
		return nil, nil
	end
	
	local classPriority = {
		bow = 400,
		blowgun = 300,
		throw = 200,
		spear = 100
	}
	
	local function findBestProjectileSlot()
		local inv = sg.Inventory
		if type(inv) ~= 'table' or type(inv.hotbar) ~= 'table' then
			return nil, nil, nil
		end
	
		local now = os.clock()
		local bestSlot, bestId, bestWeapon, bestScore = nil, nil, nil, -math.huge
	
		for slot = 1, 6 do
			local entry = inv.hotbar[slot]
			if type(entry) == 'table' and type(entry.item) == 'string' then
				local id, weapon = resolveWeapon(entry.item)
				if id and weapon and isWeaponClassEnabled(weapon.class) and hasAmmoFor(weapon.class) then
					local def = Items and Items.byId and Items.byId[id]
					local rank = def and def.rank or 1
					local readyBonus = (fireDelays[id] or 0) <= now and 1000 or 0
					local score = readyBonus + (classPriority[weapon.class] or 0) + rank * 10
					if score > bestScore then
						bestSlot, bestId, bestWeapon, bestScore = slot, id, weapon, score
					end
				end
			end
		end
	
		return bestSlot, bestId, bestWeapon
	end
	
	local function releaseInput()
		if not heldMode then
			return
		end
	
		local mode = heldMode
		heldMode = nil
	
		if mode == 'touch_primary' or mode == 'touch_secondary' then
			if sg and sg.Touch then
				sg.Touch.Release(mode)
			end
		elseif mode == 'pc_mouse1' and mouse1release then
			mouse1release()
		elseif mode == 'pc_mouse2' and mouse2release then
			mouse2release()
		elseif mode == 'pc_vim1' and vim then
			local vp = gameCamera.ViewportSize
			vim:SendMouseButtonEvent(vp.X / 2, vp.Y / 2, 0, false, game, 0)
		elseif mode == 'pc_vim2' and vim then
			local vp = gameCamera.ViewportSize
			vim:SendMouseButtonEvent(vp.X / 2, vp.Y / 2, 1, false, game, 0)
		end
	end
	
	local function pressInput(kind)
		if heldMode then
			releaseInput()
		end
	
		if guiService.MenuIsOpen then
			return false
		end
		if vape.gui and vape.gui.ScaledGui and vape.gui.ScaledGui.ClickGui.Visible then
			return false
		end
	
		if inputService.TouchEnabled then
			if sg and sg.Touch then
				local holdKey = kind == 'secondary' and 'touch_secondary' or 'touch_primary'
				local touchKind = kind == 'secondary' and 'throw' or 'attack'
				if sg.Touch.Press(holdKey, touchKind) then
					heldMode = holdKey
					return true
				end
			end
			return false
		end
	
		local activeCheck = isrbxactive or iswindowactive
		local isActive = not activeCheck or activeCheck()
	
		if kind == 'secondary' then
			if mouse2press and mouse2release and isActive then
				heldMode = 'pc_mouse2'
				mouse2press()
				return true
			elseif vim then
				local vp = gameCamera.ViewportSize
				heldMode = 'pc_vim2'
				vim:SendMouseButtonEvent(vp.X / 2, vp.Y / 2, 1, true, game, 0)
				return true
			end
		else
			if mouse1press and mouse1release and isActive then
				heldMode = 'pc_mouse1'
				mouse1press()
				return true
			elseif vim then
				local vp = gameCamera.ViewportSize
				heldMode = 'pc_vim1'
				vim:SendMouseButtonEvent(vp.X / 2, vp.Y / 2, 0, true, game, 0)
				return true
			end
		end
	
		return false
	end
	
	local function switchHotbarSlot(slot, targetId, equipS)
		if slot < 1 or slot > 6 then
			return false
		end
	
		local switched = false
		if inputService.TouchEnabled and sg and sg.Touch then
			switched = sg.Touch.Tap('projectile_slot', 'slot', slot, 0.03)
		elseif vim and numberKeys[slot] then
			local activeCheck = isrbxactive or iswindowactive
			if not activeCheck or activeCheck() then
				vim:SendKeyEvent(true, numberKeys[slot], false, game)
				task.wait(0.02)
				vim:SendKeyEvent(false, numberKeys[slot], false, game)
				switched = true
			end
		end
	
		if not switched or not sg.Inventory or sg.Inventory.selected ~= slot then
			local remotes = replicatedStorage:FindFirstChild('Remotes')
			local sel = remotes and remotes:FindFirstChild('InventorySelect')
			if sel and sel:IsA('RemoteEvent') then
				sel:FireServer(slot)
				switched = true
			end
		end
	
		if not switched then
			return false
		end
	
		local deadline = os.clock() + math.max(0.15, (equipS or 0.3) - 0.08)
		while ProjectileAura.Enabled and entitylib.isAlive and os.clock() < deadline do
			if guiService.MenuIsOpen or (vape.gui and vape.gui.ScaledGui and vape.gui.ScaledGui.ClickGui.Visible) then
				return false
			end
			task.wait(0.03)
		end
	
		if targetId then
			local curId = getHeldWeapon()
			if curId ~= targetId and not (sg.Inventory and sg.Inventory.selected == slot) then
				local remotes = replicatedStorage:FindFirstChild('Remotes')
				local sel = remotes and remotes:FindFirstChild('InventorySelect')
				if sel and sel:IsA('RemoteEvent') then
					sel:FireServer(slot)
					task.wait(math.max(0.12, (equipS or 0.3) - 0.1))
				end
			end
		end
	
		return ProjectileAura.Enabled and entitylib.isAlive
	end
	
	local function getProjectileStats(weapon, isDrawing)
		local char = lplr.Character
		local act = char and char:GetAttribute('Act')
	
		if weapon.class == 'bow' and weapon.bow then
			local bow = weapon.bow
			local minDraw = bow.minDraw or 0.25
			local draw = math.clamp(BowCharge.Value / 100, minDraw, 1)
	
			if isDrawing and act == 'draw' and char then
				local actAt = char:GetAttribute('ActAt')
				if type(actAt) == 'number' then
					local ok, now = pcall(function()
						return workspace:GetServerTimeNow()
					end)
					if ok and now >= actAt and (now - actAt) < 10 then
						draw = math.clamp((now - actAt) / bow.drawS, minDraw, 1)
					end
				end
			end
	
			local speed = bow.speedMin + (bow.speedMax - bow.speedMin) * draw
			return speed, bow.gravity, bow.maxFlight or 3
		elseif weapon.class == 'blowgun' and weapon.blowgun then
			return weapon.blowgun.speed, weapon.blowgun.gravity, weapon.blowgun.maxFlight or 1.5
		elseif weapon.class == 'throw' and weapon.throw then
			return weapon.throw.speed, weapon.throw.gravity, weapon.throw.maxFlight or 1.5
		elseif weapon.class == 'spear' and weapon.thrown then
			return weapon.thrown.speed, weapon.thrown.gravity, weapon.thrown.maxFlight or 2.5
		end
	
		return nil, nil, nil
	end
	
	local function getExcludeList(extraChar)
		local list = {gameCamera, lplr.Character}
		if extraChar then
			table.insert(list, extraChar)
		end
		for _, ent in entitylib.List do
			if ent.Character then
				table.insert(list, ent.Character)
			end
		end
		for _, leaf in collectionService:GetTagged('Leaf') do
			table.insert(list, leaf)
		end
		return list
	end
	
	local function isEntityValid(ent)
		if not ent or not ent.Character or not ent.RootPart or ent.Health <= 0 then
			return false
		end
		if ent.Character:GetAttribute('Alive') == false then
			return false
		end
		local myPod = lplr:GetAttribute('Pod')
		local entPod = ent.Character:GetAttribute('Pod')
		if type(myPod) == 'number' and type(entPod) == 'number' and myPod ~= entPod then
			return false
		end
		return true
	end
	
	local function isArcClear(origin, unitDir, speed, gravity, flightTime, targetChar)
		if not Targets.Walls.Enabled then
			return true
		end
	
		arcRayCheck.FilterDescendantsInstances = getExcludeList(targetChar)
		local v0 = unitDir * speed
		local prev = origin
		local steps = 6
	
		for i = 1, steps do
			local t = flightTime * (i / steps)
			local nextPos = origin + v0 * t + Vector3.new(0, -0.5 * gravity * t * t, 0)
			local seg = nextPos - prev
			if seg.Magnitude > 1e-4 then
				local hit = workspace:Raycast(prev, seg, arcRayCheck)
				if hit then
					return false
				end
			end
			prev = nextPos
		end
	
		return true
	end
	
	local function solveTarget(origin, ent, weapon, isDrawing)
		local speed, gravity, maxFlight = getProjectileStats(weapon, isDrawing)
		if not speed or not gravity then
			return nil, nil, nil
		end
	
		local targetPart = ent[TargetPart.Value] or ent.RootPart
		if not targetPart then
			return nil, nil, nil
		end
	
		local vel = sg.VelocityTracker and sg.VelocityTracker:Get(ent.RootPart, 0.15) or ent.RootPart.AssemblyLinearVelocity
		if vel.Magnitude < 0.5 then
			vel = Vector3.zero
		end
	
		rayCheck.FilterDescendantsInstances = getExcludeList(ent.Character)
		rayCheck.CollisionGroup = targetPart.CollisionGroup
	
		local calc = prediction.SolveTrajectory(
			origin,
			speed,
			gravity,
			targetPart.Position,
			vel,
			workspace.Gravity,
			ent.HipHeight,
			nil,
			rayCheck
		)
	
		if not calc then
			return nil, nil, nil
		end
	
		local launchVec = calc - origin
		if launchVec.Magnitude < 1e-4 then
			return nil, nil, nil
		end
	
		local unitDir = launchVec.Unit
		local v0 = unitDir * speed
		local relXZ = Vector2.new(v0.X - vel.X, v0.Z - vel.Z)
		local dispXZ = Vector2.new(targetPart.Position.X - origin.X, targetPart.Position.Z - origin.Z)
		local estT = (dispXZ.Magnitude > 0.05 and relXZ.Magnitude > 1e-3)
			and (dispXZ.Magnitude / relXZ.Magnitude)
			or ((targetPart.Position - origin).Magnitude / math.max(speed, 1))
	
		if maxFlight and estT > maxFlight then
			return nil, nil, nil
		end
	
		if not isArcClear(origin, unitDir, speed, gravity, estT, ent.Character) then
			return nil, nil, nil
		end
	
		return calc, unitDir, estT
	end
	
	local function findBestTarget(origin, weapon, isDrawing)
		if not entitylib.isAlive then
			return nil, nil, nil
		end
	
		local entities = entitylib.AllPosition({
			Range = Range.Value,
			Part = 'RootPart',
			Players = Targets.Players.Enabled,
			NPCs = Targets.NPCs.Enabled,
			Origin = origin
		})
	
		if #entities == 0 then
			return nil, nil, nil
		end
	
		local localPos = entitylib.character.RootPart.Position
		local lookFlat = gameCamera.CFrame.LookVector * Vector3.new(1, 0, 1)
		local maxHalfAngle = math.rad(AngleSlider.Value) / 2
	
		for _, ent in entities do
			if not isEntityValid(ent) then
				continue
			end
	
			local delta = ent.RootPart.Position - localPos
			if delta.Magnitude < MinRange.Value then
				continue
			end
	
			if AngleSlider.Value < 360 then
				local flat = delta * Vector3.new(1, 0, 1)
				if flat.Magnitude > 0.001 and lookFlat.Magnitude > 0.001 then
					if math.abs(lookFlat:Angle(flat)) > maxHalfAngle then
						continue
					end
				end
			end
	
			local calc, unitDir = solveTarget(origin, ent, weapon, isDrawing)
			if calc and unitDir then
				return ent, calc, unitDir
			end
		end
	
		return nil, nil, nil
	end
	
	local function getEyeOrigin()
		if not entitylib.isAlive then
			return gameCamera.CFrame.Position
		end
		if entitylib.character.Head then
			return entitylib.character.Head.Position + Vector3.new(0, 0.1, 0)
		end
		return entitylib.character.RootPart.Position + Vector3.new(0, 1.5, 0)
	end
	
	local function faceDirection(targetPos)
		if not (FaceTarget.Enabled and entitylib.isAlive and targetPos) then
			return
		end
		local root = entitylib.character.RootPart
		local pos = root.Position
		local flatTarget = Vector3.new(targetPos.X, pos.Y, targetPos.Z)
		if (flatTarget - pos).Magnitude > 0.05 then
			root.CFrame = CFrame.lookAt(pos, flatTarget)
		end
	end
	
	local function syncServerAimPitch(unitDir)
		if not unitDir then
			return
		end
		local pitchDeg = math.clamp(math.deg(math.asin(math.clamp(unitDir.Y, -1, 1))), -80, 80)
		local char = lplr.Character
		local curPitch = char and char:GetAttribute('AimPitch')
		if type(curPitch) ~= 'number' or math.abs(pitchDeg - curPitch) > 15 then
			if (os.clock() - lastPitchSent) >= 0.25 then
				local remotes = replicatedStorage:FindFirstChild('Remotes')
				local combatAim = remotes and remotes:FindFirstChild('CombatAim')
				if combatAim and (combatAim:IsA('RemoteEvent') or combatAim:IsA('UnreliableRemoteEvent')) then
					lastPitchSent = os.clock()
					pcall(function()
						combatAim:FireServer(pitchDeg)
					end)
				end
			end
		end
	end
	
	local function isKillauraBusy()
		if not (KillauraCheck.Enabled and vape.Modules and vape.Modules.Killaura and vape.Modules.Killaura.Enabled) then
			return false
		end
	
		local kaRange = 14
		local kaOpt = vape.Modules.Killaura.Options and vape.Modules.Killaura.Options['Attack range']
		if kaOpt and type(kaOpt.Value) == 'number' then
			kaRange = kaOpt.Value
		end
	
		local near = entitylib.EntityPosition({
			Range = kaRange,
			Part = 'RootPart',
			Players = Targets.Players.Enabled,
			NPCs = Targets.NPCs.Enabled
		})
		return near ~= nil
	end
	
	local function isRecentSolvedDir(vec)
		if not lastSolvedDir or (os.clock() - lastSolvedAt) > 0.05 then
			return false
		end
		if type(vec) ~= 'table' and typeof(vec) ~= 'Vector3' then
			return false
		end
		local x, y, z = vec.x, vec.y, vec.z
		if type(x) ~= 'number' or type(y) ~= 'number' or type(z) ~= 'number' then
			return false
		end
		local v = Vector3.new(x, y, z)
		if v.Magnitude < 1e-4 then
			return false
		end
		return v.Unit:Dot(lastSolvedDir) > 0.999
	end
	
	local function aimHook(res)
		if not (ProjectileAura.Enabled and entitylib.isAlive) then
			return false
		end
		if typeof(res[1]) ~= 'Vector3' or typeof(res[2]) ~= 'Vector3' then
			return false
		end
	
		local id, weapon = getHeldWeapon()
		if not (id and weapon and isWeaponClassEnabled(weapon.class) and hasAmmoFor(weapon.class)) then
			return false
		end
	
		if weapon.class == 'spear' then
			local char = lplr.Character
			if not isThrowingSpear and (not char or char:GetAttribute('Act') ~= 'raise') then
				return false
			end
		end
	
		local origin = res[1]
		local ent, calc, unitDir
	
		if currentTarget and isEntityValid(currentTarget) then
			calc, unitDir = solveTarget(origin, currentTarget, weapon, true)
			if calc and unitDir then
				ent = currentTarget
			end
		end
	
		if not ent then
			ent, calc, unitDir = findBestTarget(origin, weapon, true)
		end
	
		if ent and unitDir then
			targetinfo.Targets[ent] = os.clock() + 1
			local mag = res[2].Magnitude
			res[2] = unitDir * (mag > 0 and mag or 1)
			lastSolvedDir = unitDir
			lastSolvedAt = os.clock()
			return true
		end
	
		return false
	end
	
	ProjectileAura = vape.Categories.Blatant:CreateModule({
		Name = 'ProjectileAura',
		Function = function(callback)
			if callback then
				if sg and sg.SetAimHook then
					sg.SetAimHook('ProjectileAura', 20, aimHook)
				end
	
				if AimLogic and AimLogic.zero and not oldZero then
					local ok, orig = pcall(hookfunction, AimLogic.zero, function(p2, p3, ...)
						if ProjectileAura.Enabled and isRecentSolvedDir(p3) then
							return p3
						end
						return oldZero(p2, p3, ...)
					end)
					if ok then
						oldZero = orig
					end
				end
	
				if AimLogic and AimLogic.sight and not oldSight then
					local ok, orig = pcall(hookfunction, AimLogic.sight, function(p23, ...)
						if ProjectileAura.Enabled and isRecentSolvedDir(p23) then
							return p23
						end
						return oldSight(p23, ...)
					end)
					if ok then
						oldSight = orig
					end
				end
	
				repeat
					local menuOpen = guiService.MenuIsOpen or (vape.gui and vape.gui.ScaledGui and vape.gui.ScaledGui.ClickGui.Visible)
					local char = lplr.Character
					local blockedState = not entitylib.isAlive or menuOpen or (char and (char:GetAttribute('HandsUp') == true or char:GetAttribute('Frozen') == true))
	
					if blockedState then
						releaseInput()
						isThrowingSpear = false
						currentTarget = nil
						task.wait(0.05)
						continue
					end
	
					if RequireAim.Enabled and not inputService.TouchEnabled and not inputService:IsMouseButtonPressed(0) then
						releaseInput()
						isThrowingSpear = false
						currentTarget = nil
						task.wait()
						continue
					end
	
					local heldId, heldWeapon = getHeldWeapon()
					local heldReady = heldId and heldWeapon and isWeaponClassEnabled(heldWeapon.class) and hasAmmoFor(heldWeapon.class)
	
					local activeSlot, activeId, activeWeapon
					local switchedFromSlot
	
					if heldReady then
						activeId, activeWeapon = heldId, heldWeapon
					elseif AutoSwitch.Enabled and not isKillauraBusy() then
						local slot, id, weapon = findBestProjectileSlot()
						if slot and id and weapon then
							activeSlot, activeId, activeWeapon = slot, id, weapon
						end
					end
	
					if not activeId or not activeWeapon then
						releaseInput()
						isThrowingSpear = false
						currentTarget = nil
						task.wait(0.05)
						continue
					end
	
					if (fireDelays[activeId] or 0) > os.clock() then
						task.wait(0.03)
						continue
					end
	
					local eyeOrigin = getEyeOrigin()
					local ent, calc, unitDir = findBestTarget(eyeOrigin, activeWeapon, false)
	
					if not ent then
						currentTarget = nil
						task.wait(0.05)
						continue
					end
	
					if activeSlot and (not sg.Inventory or sg.Inventory.selected ~= activeSlot) then
						local prev = sg.Inventory and sg.Inventory.selected or 0
						if not switchHotbarSlot(activeSlot, activeId, activeWeapon.equipS) then
							task.wait(0.05)
							continue
						end
						if prev >= 1 and prev ~= activeSlot then
							switchedFromSlot = prev
						end
	
						eyeOrigin = getEyeOrigin()
						ent, calc, unitDir = findBestTarget(eyeOrigin, activeWeapon, false)
						if not ent then
							if SwitchBack.Enabled and switchedFromSlot then
								switchHotbarSlot(switchedFromSlot)
							end
							task.wait(0.05)
							continue
						end
					end
	
					currentTarget = ent
					targetinfo.Targets[ent] = os.clock() + 1
	
					local manualHold = RequireAim.Enabled and not inputService.TouchEnabled
	
					if activeWeapon.class == 'bow' and activeWeapon.bow then
						local bow = activeWeapon.bow
						local targetDraw = math.clamp(BowCharge.Value / 100, bow.minDraw or 0.25, 1)
						local holdTime = bow.drawS * targetDraw + 0.02
	
						if manualHold then
							faceDirection(calc)
							syncServerAimPitch(unitDir)
							task.wait()
						else
							if pressInput('primary') then
								local startAt = os.clock()
								while ProjectileAura.Enabled and entitylib.isAlive and (os.clock() - startAt) < holdTime do
									if guiService.MenuIsOpen or (vape.gui and vape.gui.ScaledGui and vape.gui.ScaledGui.ClickGui.Visible) then
										break
									end
	
									local liveId = getHeldWeapon()
									if liveId ~= activeId then
										break
									end
	
									local liveOrigin = getEyeOrigin()
									local liveEnt, liveCalc, liveDir = findBestTarget(liveOrigin, activeWeapon, true)
									if liveEnt then
										currentTarget = liveEnt
										calc = liveCalc
										unitDir = liveDir
										targetinfo.Targets[liveEnt] = os.clock() + 1
										faceDirection(liveCalc)
										syncServerAimPitch(liveDir)
									end
	
									task.wait()
								end
	
								if ProjectileAura.Enabled and entitylib.isAlive then
									faceDirection(calc)
									syncServerAimPitch(unitDir)
								end
								releaseInput()
								task.wait(0.03)
								fireDelays[activeId] = os.clock() + (bow.nockS or 0.35) + 0.05
							end
						end
					elseif activeWeapon.class == 'blowgun' and activeWeapon.blowgun then
						faceDirection(calc)
						syncServerAimPitch(unitDir)
						if pressInput('primary') then
							task.wait(inputService.TouchEnabled and 0.035 or 0.02)
							releaseInput()
							fireDelays[activeId] = os.clock() + (activeWeapon.blowgun.interval or 0.4) + 0.04
						end
					elseif activeWeapon.class == 'throw' and activeWeapon.throw then
						local holdTime = math.max(0.04, (activeWeapon.throw.raiseS or 0.12) + 0.02)
						faceDirection(calc)
						syncServerAimPitch(unitDir)
						if pressInput('primary') then
							local startAt = os.clock()
							while ProjectileAura.Enabled and entitylib.isAlive and (os.clock() - startAt) < holdTime do
								local liveOrigin = getEyeOrigin()
								local liveEnt, liveCalc, liveDir = findBestTarget(liveOrigin, activeWeapon, false)
								if liveEnt then
									currentTarget = liveEnt
									calc = liveCalc
									unitDir = liveDir
									faceDirection(liveCalc)
									syncServerAimPitch(liveDir)
								end
								task.wait()
							end
							if ProjectileAura.Enabled and entitylib.isAlive then
								faceDirection(calc)
								syncServerAimPitch(unitDir)
							end
							releaseInput()
							task.wait(0.02)
							fireDelays[activeId] = os.clock() + (activeWeapon.throw.interval or 0.6) + 0.04
						end
					elseif activeWeapon.class == 'spear' and activeWeapon.thrown then
						local holdTime = (activeWeapon.thrown.raiseS or 0.35) + 0.03
						isThrowingSpear = true
						faceDirection(calc)
						syncServerAimPitch(unitDir)
						if pressInput('secondary') then
							local startAt = os.clock()
							while ProjectileAura.Enabled and entitylib.isAlive and (os.clock() - startAt) < holdTime do
								if guiService.MenuIsOpen or (vape.gui and vape.gui.ScaledGui and vape.gui.ScaledGui.ClickGui.Visible) then
									break
								end
								local liveOrigin = getEyeOrigin()
								local liveEnt, liveCalc, liveDir = findBestTarget(liveOrigin, activeWeapon, false)
								if liveEnt then
									currentTarget = liveEnt
									calc = liveCalc
									unitDir = liveDir
									faceDirection(liveCalc)
									syncServerAimPitch(liveDir)
								end
								task.wait()
							end
							if ProjectileAura.Enabled and entitylib.isAlive then
								faceDirection(calc)
								syncServerAimPitch(unitDir)
							end
							releaseInput()
							task.wait(0.03)
							fireDelays[activeId] = os.clock() + 0.5
						end
						isThrowingSpear = false
					end
	
					if SwitchBack.Enabled and switchedFromSlot and ProjectileAura.Enabled and entitylib.isAlive then
						task.wait(0.06)
						switchHotbarSlot(switchedFromSlot)
					end
	
					task.wait()
				until not ProjectileAura.Enabled
			else
				releaseInput()
				isThrowingSpear = false
				currentTarget = nil
				lastSolvedDir = nil
				lastSolvedAt = 0
	
				if sg and sg.SetAimHook then
					sg.SetAimHook('ProjectileAura', 20, nil)
				end
	
				if oldZero and AimLogic and AimLogic.zero then
					pcall(function()
						if restorefunction then
							restorefunction(AimLogic.zero)
						else
							hookfunction(AimLogic.zero, oldZero)
						end
					end)
					oldZero = nil
				end
	
				if oldSight and AimLogic and AimLogic.sight then
					pcall(function()
						if restorefunction then
							restorefunction(AimLogic.sight)
						else
							hookfunction(AimLogic.sight, oldSight)
						end
					end)
					oldSight = nil
				end
			end
		end,
		Tooltip = 'Automatically aims and fires projectiles at nearby enemies.'
	})
	Targets = ProjectileAura:CreateTargets({
		Players = true,
		NPCs = true,
		Walls = true
	})
	TargetPart = ProjectileAura:CreateDropdown({
		Name = 'Part',
		List = {'RootPart', 'Head'}
	})
	Range = ProjectileAura:CreateSlider({
		Name = 'Range',
		Min = 10,
		Max = 250,
		Default = 120,
		Suffix = function(val)
			return val == 1 and 'stud' or 'studs'
		end
	})
	MinRange = ProjectileAura:CreateSlider({
		Name = 'Min range',
		Min = 0,
		Max = 30,
		Default = 0,
		Suffix = function(val)
			return val == 1 and 'stud' or 'studs'
		end
	})
	AngleSlider = ProjectileAura:CreateSlider({
		Name = 'Max angle',
		Min = 1,
		Max = 360,
		Default = 360
	})
	BowCharge = ProjectileAura:CreateSlider({
		Name = 'Bow charge',
		Min = 25,
		Max = 100,
		Default = 100,
		Suffix = '%'
	})
	Bows = ProjectileAura:CreateToggle({
		Name = 'Bows',
		Default = true
	})
	Blowgun = ProjectileAura:CreateToggle({
		Name = 'Blowgun',
		Default = true
	})
	Snowballs = ProjectileAura:CreateToggle({
		Name = 'Snowballs',
		Default = true
	})
	Spears = ProjectileAura:CreateToggle({
		Name = 'Spears',
		Default = false
	})
	AutoSwitch = ProjectileAura:CreateToggle({
		Name = 'Auto switch',
		Default = true,
		Function = function(callback)
			if SwitchBack then
				SwitchBack.Object.Visible = callback
			end
			if KillauraCheck then
				KillauraCheck.Object.Visible = callback
			end
		end
	})
	SwitchBack = ProjectileAura:CreateToggle({
		Name = 'Switch back',
		Default = false,
		Darker = true,
		Visible = true
	})
	KillauraCheck = ProjectileAura:CreateToggle({
		Name = 'Pause in Killaura',
		Default = true,
		Darker = true,
		Visible = true
	})
	FaceTarget = ProjectileAura:CreateToggle({
		Name = 'Face target',
		Default = true
	})
	RequireAim = ProjectileAura:CreateToggle({
		Name = 'Require mouse down',
		Default = false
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