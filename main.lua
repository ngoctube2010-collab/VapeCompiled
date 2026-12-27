repeat task.wait() until game:IsLoaded()
if shared.vape then shared.vape:Uninject() end

local vape
local loadstring = function(...)
	local res, err = loadstring(...)
	if err and vape then
		vape:CreateNotification('Vape', 'Failed to load : '..err, 30, 'alert')
	end
	return res
end
local queue_on_teleport = queue_on_teleport or function() end
local isfile = isfile or function(file)
	local suc, res = pcall(function()
		return readfile(file)
	end)
	return suc and res ~= nil and res ~= ''
end
local cloneref = cloneref or function(obj)
	return obj
end
local playersService = cloneref(game:GetService('Players'))
local inputService = cloneref(game:GetService('UserInputService'))
local guiService = cloneref(game:GetService('GuiService'))
local httpService = cloneref(game:GetService('HttpService'))

local function downloadFile(path, func)
	if not isfile(path) then
		local suc, res = pcall(function()
			return game:HttpGet('https://raw.githubusercontent.com/ngoctube2010-collab/VapeCompiled/'..readfile('newvape/profiles/commit.txt')..'/'..select(1, path:gsub('newvape/', '')), true)
		end)
		if not suc or res:sub(1, 1) == '<' then
			error(res)
		end
		if path:find('.lua') then
			res = '--This watermark is used to delete the file if its cached, remove it to make the file persist after vape updates.\n'..res
		end
		writefile(path, res)
	end
	return (func or readfile)(path)
end

local function finishLoading()
	if not vape or not vape.Load then return end
	vape.Init = nil
	vape:Load()
	task.spawn(function()
		repeat
			vape:Save()
			task.wait(10)
		until not vape.Loaded
	end)

	local teleportedServers
	vape:Clean(playersService.LocalPlayer.OnTeleport:Connect(function()
		if (not teleportedServers) and (not shared.VapeIndependent) then
			teleportedServers = true
			local teleportScript = [[
				shared.vapereload = true
				if shared.VapeDeveloper then
					loadstring(readfile('newvape/loader.lua'), 'loader')()
				else
					loadstring(game:HttpGet('https://raw.githubusercontent.com/ngoctube2010-collab/VapeCompiled/'..readfile('newvape/profiles/commit.txt')..'/loader.lua', true), 'loader')()
				end
			]]

			if shared.VapeDeveloper then
				teleportScript = 'shared.VapeDeveloper = true\n'..teleportScript
			end

			if shared.VapeCustomProfile then
				teleportScript = 'shared.VapeCustomProfile = "'..shared.VapeCustomProfile..'"\n'..teleportScript
			end

			vape:Save()
			queue_on_teleport(teleportScript)
		end
	end))

	if request and identifyexecutor and not shared.VapeDeveloper then
		task.spawn(request, {
			Url = 'https://inhaler.dev/script/metrics.txt',
			Method = 'GET',
			Headers = {
				['User-Agent'] = select(1, identifyexecutor())
			}
		})

		task.spawn(request, {
			Url = 'https://inhaler.dev/script/metrics_game.txt',
			Method = 'GET',
			Headers = {
				['User-Agent'] = vape.Place or game.PlaceId
			}
		})
	end

	if not shared.vapereload then
		if not vape.Categories then return end
		if vape.Settings.GUI.Options['GUI bind indicator'].Enabled then
			vape:CreateNotification('Finished Loading', vape.VapeButton and 'Press the button in the top right to open GUI' or 'Press '..table.concat(vape.GUIBind.Keys, ' + '):upper()..' to open GUI', 5)
		end
	end
end

if not isfile('newvape/profiles/gui.txt') then
	writefile('newvape/profiles/gui.txt', 'new')
end
local gui = 'new'--readfile('newvape/profiles/gui.txt')

if not isfolder('newvape/assets/'..gui) then
	makefolder('newvape/assets/'..gui)
end
vape = loadstring(downloadFile('newvape/guis/'..gui..'.lua'), 'gui')()
shared.vape = vape

if Drawing and Drawing.new and not Drawing.__vape_mobile_wrapped and inputService.TouchEnabled and not inputService.KeyboardEnabled then
	local origDrawing = Drawing
	local origNew = Drawing.new
	local posProps = {
		Position = true,
		From = true,
		To = true,
		PointA = true,
		PointB = true,
		PointC = true,
		PointD = true
	}
	local wrappedDrawing = setmetatable({
		__vape_mobile_wrapped = true,
		new = function(objtype)
			local ok, rawObj = pcall(origNew, objtype)
			if not ok or not rawObj then
				return rawObj
			end
			local stored = {}
			local proxy = newproxy(true)
			local meta = getmetatable(proxy)
			meta.__index = function(_, key)
				if stored[key] ~= nil then
					return stored[key]
				end
				local s, val = pcall(function()
					return rawObj[key]
				end)
				if not s then
					return nil
				end
				if type(val) == 'function' then
					return function(_, ...)
						return val(rawObj, ...)
					end
				end
				return val
			end
			meta.__newindex = function(_, key, val)
				if posProps[key] and typeof(val) == 'Vector2' then
					stored[key] = val
					val = val - guiService:GetGuiInset()
				else
					stored[key] = nil
				end
				pcall(function()
					rawObj[key] = val
				end)
			end
			return proxy
		end
	}, {__index = origDrawing})

	if getgenv then
		getgenv().Drawing = wrappedDrawing
	end
	Drawing = wrappedDrawing
	if vape and vape.Clean then
		vape:Clean(function()
			if getgenv and getgenv().Drawing == wrappedDrawing then
				getgenv().Drawing = origDrawing
			end
			if Drawing == wrappedDrawing then
				Drawing = origDrawing
			end
		end)
	end
end

if not shared.VapeIndependent then
	loadstring(downloadFile('newvape/games/universal.lua'), 'universal')()
	if isfile('newvape/games/'..game.PlaceId..'.lua') then
		loadstring(readfile('newvape/games/'..game.PlaceId..'.lua'), tostring(game.PlaceId))(...)
	else
		if not shared.VapeDeveloper then
			local suc, gamesData = pcall(downloadFile, 'newvape/games.json')
			local ok, games = false, nil
			if suc then
				ok, games = pcall(httpService.JSONDecode, httpService, gamesData)
			end

			if not (ok and type(games) == 'table') or table.find(games, game.PlaceId) then
				local success, data = pcall(downloadFile, 'newvape/games/'..game.PlaceId..'.lua')
				if success then
					loadstring(data, tostring(game.PlaceId))(...)
				end
			end
		end
	end

	finishLoading()
else
	vape.Init = finishLoading
	return vape
end