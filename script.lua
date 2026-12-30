-- ZEZ Blox Fruits Script (Completed & Hardened)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local HttpService = game:GetService("HttpService")
local TweenService = game:GetService("TweenService")

local function decodeBytes(tbl)
	local out = table.create(#tbl)
	for i = 1, #tbl do
		out[i] = string.char(tbl[i])
	end
	return table.concat(out)
end

local function s(bytes)
	local ok, res = pcall(decodeBytes, bytes)
	return ok and res or ""
end

local ADMIN_NAME = s({77,111,104,97,109,101,100,95,55,55,55,55,50,50})
local DEFAULT_PASSWORD = s({75,73,78,71})
local API_BASE = s({104,116,116,112,115,58,47,47,122,101,122,45,97,117,116,104,45,97,112,105,46,97,104,109,101,100,102,97,119,113,121,54,51,46,119,111,114,107,101,114,115,46,100,101,118})
local ADMIN_TOKEN = s({90,69,90,95,65,100,109,105,110,95,57,57,56,49})

local INITIAL_CO_ADMINS = {
	[s({65,104,109,101,100,50,51,53,107,49,50,51})] = true,
	[s({69,108,115,104,97,98,97,104,95,50,51})] = true,
}

local SESSION_FILE = "ZEZ_AuthSession.json"
local CO_ADMIN_FILE = "ZEZ_CoAdmins.json"

local player = Players.LocalPlayer
local isAdmin = (player.Name == ADMIN_NAME)
local camera = Workspace.CurrentCamera

local fireprompt = (type(fireproximityprompt) == "function" and fireproximityprompt) or function() end
local fireclick = (type(fireclickdetector) == "function" and fireclickdetector) or function() end
local firetouch = (type(firetouchinterest) == "function" and firetouchinterest) or function() end

local MAX_BOAT_SPEED, ICON_SIZE = 600, 44
local scriptUnloaded, connections = false, {}
local function trackConn(c)
	connections[#connections + 1] = c
	return c
end

local function readJsonFile(path)
	if type(isfile) == "function" and type(readfile) == "function" then
		local ok, exists = pcall(isfile, path)
		if ok and exists then
			local rok, raw = pcall(readfile, path)
			if rok and type(raw) == "string" and #raw > 0 then
				local dok, decoded = pcall(function() return HttpService:JSONDecode(raw) end)
				if dok and type(decoded) == "table" then return decoded end
			end
		end
	end
	return nil
end

local function writeJsonFile(path, data)
	if type(writefile) == "function" then
		local ok, encoded = pcall(function() return HttpService:JSONEncode(data) end)
		if ok then pcall(writefile, path, encoded) end
	end
end

local CO_ADMIN_NAMES = {}
for k, v in pairs(INITIAL_CO_ADMINS) do if v then CO_ADMIN_NAMES[k] = true end end
do
	local savedCo = readJsonFile(CO_ADMIN_FILE)
	if type(savedCo) == "table" then
		for k, v in pairs(savedCo) do
			if type(k) == "string" then CO_ADMIN_NAMES[k] = (v == true) end
		end
	end
end
local function saveCoAdminsLocal() writeJsonFile(CO_ADMIN_FILE, CO_ADMIN_NAMES) end

local function getRequestFunc()
	if type(request) == "function" then return request end
	if type(http_request) == "function" then return http_request end
	if type(http) == "table" and type(http.request) == "function" then return http.request end
	if type(syn) == "table" and type(syn.request) == "function" then return syn.request end
	return nil
end

local function httpRequest(opts)
	local reqFunc = getRequestFunc()
	if type(reqFunc) ~= "function" then
		return false, nil, "No HTTP function"
	end

	local ok, res = pcall(reqFunc, {
		Url = opts.Url,
		Method = opts.Method or "GET",
		Headers = opts.Headers or {},
		Body = opts.Body,
	})
	if not ok or type(res) ~= "table" then
		return false, nil, tostring(res)
	end

	local code = tonumber(res.StatusCode or res.Status or 0) or 0
	if code < 200 or code >= 300 then
		return false, nil, "HTTP " .. tostring(code)
	end

	local body = res.Body
	if type(body) == "string" and #body > 0 then
		local dok, parsed = pcall(function() return HttpService:JSONDecode(body) end)
		return true, (dok and parsed or body), nil
	end
	return true, nil, nil
end

local function apiCheckBanned(uid)
	local ok, data = httpRequest({
		Url = string.format("%s/check?userId=%s", API_BASE, tostring(uid)),
		Method = "GET",
	})
	if ok and type(data) == "table" then
		return data.banned == true, data.reason
	end
	return false, nil
end

local function apiRecordUser(uid, name)
	pcall(function()
		httpRequest({
			Url = API_BASE .. "/register",
			Method = "POST",
			Headers = { ["Content-Type"] = "application/json" },
			Body = HttpService:JSONEncode({
				userId = uid,
				name = name,
				lastSeen = os.date("!%Y-%m-%dT%H:%M:%SZ"),
			}),
		})
	end)
end

local function apiFetchUsers()
	local ok, data, err = httpRequest({
		Url = API_BASE .. "/users",
		Method = "GET",
		Headers = { ["Authorization"] = "Bearer " .. ADMIN_TOKEN },
	})
	if ok and type(data) == "table" and type(data.users) == "table" then
		return true, data.users, nil
	end
	return false, {}, err or "Failed to load users"
end

local function apiSetBan(uid, shouldBan, reason)
	local endpoint = shouldBan and "/ban" or "/unban"
	local ok, _, err = httpRequest({
		Url = API_BASE .. endpoint,
		Method = "POST",
		Headers = {
			["Content-Type"] = "application/json",
			["Authorization"] = "Bearer " .. ADMIN_TOKEN,
		},
		Body = HttpService:JSONEncode({
			userId = tostring(uid),
			reason = reason or "Banned by admin",
		}),
	})
	return ok, err
end

local function apiSetCoAdmin(uid, name, shouldBeCoAdmin)
	local endpoint = shouldBeCoAdmin and "/coadmin" or "/uncoadmin"
	local ok, _, err = httpRequest({
		Url = API_BASE .. endpoint,
		Method = "POST",
		Headers = {
			["Content-Type"] = "application/json",
			["Authorization"] = "Bearer " .. ADMIN_TOKEN,
		},
		Body = HttpService:JSONEncode({
			userId = tostring(uid),
			name = tostring(name),
			coAdmin = shouldBeCoAdmin == true,
		}),
	})
	return ok, err
end

local hasBypass = isAdmin or (CO_ADMIN_NAMES[player.Name] == true)
local currentPasswordLower = string.lower(DEFAULT_PASSWORD)
local savedSession = readJsonFile(SESSION_FILE)
local hasValidSavedSession = (
	type(savedSession) == "table"
	and savedSession.userId == player.UserId
	and type(savedSession.password) == "string"
	and string.lower(savedSession.password) == currentPasswordLower
)

local state = {
	fastAttack = false, autoProximity = true, multiTarget = true, autoFace = false,
	walkOnWater = true, boatSpeedEnabled = false, boatSpeed = 120, AntiLagUsed = false,
	attackDelay = 0.06, attackRange = 75, maxTargets = 12, activeTab = "FARM",
	silentAim = true, camAimbot = false, pvpTeamCheck = false, espPlayers = false,
	pvpMaxDist = 250, pvpSmoothness = 0.25, pvpTargetPart = "Head",
	autoFarmLevel = false, autoFarmRaid = false, raidElement = "Flame",
}

local lastAttack, lastBoatScan, lastEspScan = 0, 0, 0
local currentPvpTarget, cachedBoatSeat = nil, nil
local isLoggedIn, isBannedLocked = false, false

local activeTween = nil
local currentSea = "Sea1"

local QUEST_SEA1 = {
	{ id = "BanditQuest1",  tier = 1, level = 1,   mob = "Bandit",              kills = 5 },
	{ id = "JungleQuest",   tier = 1, level = 10,  mob = "Monkey",              kills = 6 },
	{ id = "JungleQuest",   tier = 2, level = 15,  mob = "Gorilla",             kills = 8 },
	{ id = "BuggyQuest1",   tier = 1, level = 30,  mob = "Pirate",              kills = 8 },
	{ id = "DesertQuest",   tier = 1, level = 60,  mob = "Desert Bandit",       kills = 8 },
	{ id = "SnowQuest",     tier = 1, level = 90,  mob = "Snow Bandit",         kills = 7 },
	{ id = "MarineQuest2",  tier = 1, level = 120, mob = "Chief Petty Officer", kills = 8 },
	{ id = "SkyQuest",      tier = 1, level = 150, mob = "Sky Bandit",          kills = 7 },
	{ id = "PrisonerQuest", tier = 1, level = 190, mob = "Prisoner",            kills = 8 },
	{ id = "ColosseumQuest",tier = 1, level = 250, mob = "Toga Warrior",        kills = 7 },
	{ id = "MagmaQuest",    tier = 1, level = 300, mob = "Military Soldier",    kills = 7 },
	{ id = "FishmanQuest",  tier = 1, level = 375, mob = "Fishman Warrior",     kills = 8 },
	{ id = "SkyExp1Quest",  tier = 1, level = 450, mob = "God's Guard",         kills = 8 },
	{ id = "SkyExp2Quest",  tier = 1, level = 525, mob = "Royal Squad",         kills = 8 },
	{ id = "FountainQuest", tier = 1, level = 625, mob = "Galley Pirate",       kills = 8 },
}

local QUEST_SEA2 = {
	{ id = "Area1Quest",        tier = 1, level = 700,  mob = "Raider",            kills = 8 },
	{ id = "Area2Quest",        tier = 1, level = 775,  mob = "Swan Pirate",       kills = 8 },
	{ id = "MarineQuest3",      tier = 1, level = 875,  mob = "Marine Lieutenant", kills = 8 },
	{ id = "ZombieQuest",       tier = 1, level = 950,  mob = "Zombie",            kills = 8 },
	{ id = "SnowMountainQuest", tier = 1, level = 1000, mob = "Snow Trooper",      kills = 8 },
	{ id = "IceSideQuest",      tier = 1, level = 1100, mob = "Lab Subordinate",   kills = 8 },
	{ id = "FireSideQuest",     tier = 1, level = 1175, mob = "Magma Ninja",       kills = 8 },
	{ id = "ShipQuest1",        tier = 1, level = 1250, mob = "Ship Deckhand",     kills = 8 },
	{ id = "FrostQuest",        tier = 1, level = 1350, mob = "Arctic Warrior",    kills = 8 },
	{ id = "ForgottenQuest",    tier = 1, level = 1425, mob = "Sea Soldier",       kills = 8 },
}

local QUEST_SEA3 = {
	{ id = "PiratePortQuest",     tier = 1, level = 1500, mob = "Pirate Millionaire",  kills = 8 },
	{ id = "DragonCrewQuest",     tier = 1, level = 1575, mob = "Dragon Crew Warrior", kills = 8 },
	{ id = "VenomCrewQuest",      tier = 4, level = 1700, mob = "Marine Commodore",    kills = 8 },
	{ id = "HauntedQuest1",       tier = 1, level = 1975, mob = "Reborn Skeleton",     kills = 8 },
	{ id = "NutsIslandQuest",     tier = 1, level = 2075, mob = "Peanut Scout",        kills = 8 },
	{ id = "IceCreamIslandQuest", tier = 1, level = 2125, mob = "Ice Cream Chef",      kills = 8 },
	{ id = "CakeQuest2",          tier = 1, level = 2250, mob = "Baking Staff",        kills = 8 },
	{ id = "ChocQuest1",          tier = 1, level = 2300, mob = "Cocoa Warrior",       kills = 8 },
	{ id = "CandyQuest1",         tier = 1, level = 2400, mob = "Candy Pirate",        kills = 8 },
	{ id = "TikiQuest1",          tier = 1, level = 2450, mob = "Isle Outlaw",         kills = 8 },
	{ id = "SubmergedQuest1",     tier = 1, level = 2600, mob = "Reef Bandit",         kills = 8 },
}

local MOB_SPAWNS = {
	["Bandit"] = Vector3.new(-1193.9, 12, -549.8),
	["Monkey"] = Vector3.new(-1866.3, 29.9, 21.6),
	["Gorilla"] = Vector3.new(-1266.6, 14.5, -462.0),
	["Pirate"] = Vector3.new(-981.0, 30.4, 3966.8),
	["Desert Bandit"] = Vector3.new(999.9, 7.6, 4490.3),
	["Snow Bandit"] = Vector3.new(1519.5, 78.0, -1510.9),
	["Chief Petty Officer"] = Vector3.new(-4763.7, 13.4, 4288.8),
	["Sky Bandit"] = Vector3.new(-4973.7, 280.7, -1119.4),
	["Prisoner"] = Vector3.new(5278.6, 7.1, 391.6),
	["Toga Warrior"] = Vector3.new(-1973.1, 9.0, -2744.9),
	["Military Soldier"] = Vector3.new(-5623.8, 17.0, 8314.1),
	["Fishman Warrior"] = Vector3.new(60736.8, 23.8, 1396.3),
	["God's Guard"] = Vector3.new(-4082.9, 1087.3, -414.1),
	["Royal Squad"] = Vector3.new(-6706.9, 5551.4, 1155.4),
	["Galley Pirate"] = Vector3.new(5430.4, 78.0, 3953.6),
	["Raider"] = Vector3.new(-612.4, 40.0, 2557.4),
	["Swan Pirate"] = Vector3.new(1067.0, 72.8, 1080.9),
	["Marine Lieutenant"] = Vector3.new(-2583.9, 71.0, -3039.6),
	["Zombie"] = Vector3.new(-5615.0, 49.3, -938.5),
	["Snow Trooper"] = Vector3.new(484.3, 400.8, -5472.4),
	["Lab Subordinate"] = Vector3.new(-5998.3, 90.0, -4386.5),
	["Magma Ninja"] = Vector3.new(-5711.4, 47.4, -5658.5),
	["Ship Deckhand"] = Vector3.new(1157.3, 125.6, 32930.1),
	["Arctic Warrior"] = Vector3.new(6271.3, 27.6, -6151.5),
	["Sea Soldier"] = Vector3.new(-2550.9, 28.5, -9840.0),
	["Pirate Millionaire"] = Vector3.new(-232.9, 57.0, 5757.8),
	["Dragon Crew Warrior"] = Vector3.new(7217.8, 56.6, -680.8),
	["Marine Commodore"] = Vector3.new(2577.3, 75.6, -7739.9),
	["Reborn Skeleton"] = Vector3.new(-8710.1, 141.0, 6112.9),
	["Peanut Scout"] = Vector3.new(-1924.0, 37.3, -10199.7),
	["Ice Cream Chef"] = Vector3.new(-502.4, 64.6, -10873.8),
	["Baking Staff"] = Vector3.new(-1774.1, 34.7, -12850.5),
	["Cocoa Warrior"] = Vector3.new(-128.7, 26.2, -12249.8),
	["Candy Pirate"] = Vector3.new(-1226.8, 36.3, -14777.6),
	["Isle Outlaw"] = Vector3.new(-16351.8, 23.5, -282.5),
	["Reef Bandit"] = Vector3.new(10899.9, -2145.2, 9279.3),
}

local RAID_LOC = {
	Sea2 = { tube = Vector3.new(-6546.1, 310.5, -4767.7), button = Vector3.new(-6530.7, 304.8, -4798.4) },
	Sea3 = { tube = Vector3.new(-5010.1, 315.0, -2816.5), button = Vector3.new(-5010.1, 315.0, -2816.5) },
}

local function commF()
	local r = ReplicatedStorage:FindFirstChild("Remotes")
	return r and r:FindFirstChild("CommF_")
end

local function cancelTween()
	if activeTween then
		pcall(function() activeTween:Cancel() end)
		activeTween = nil
	end
end

local function flyTo(pos, speed)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root or not pos then return end
	local dist = (root.Position - pos).Magnitude
	if dist < 6 then return end
	local spd = math.max(speed or 220, 1)
	local dur = math.clamp(dist / spd, 0.05, 60)
	cancelTween()
	local tw = TweenService:Create(root, TweenInfo.new(dur, Enum.EasingStyle.Linear), { CFrame = CFrame.new(pos) })
	activeTween = tw
	tw.Completed:Connect(function() if activeTween == tw then activeTween = nil end end)
	tw:Play()
end

local function detectSea()
	local ok, sea = pcall(function()
		local realm = ReplicatedStorage:FindFirstChild("Util") and ReplicatedStorage.Util:FindFirstChild("Realm")
		if realm then return require(realm).getCurrentSeaAsync() end
	end)
	if ok and type(sea) == "string" and sea ~= "" then
		currentSea = sea
	end
	return currentSea
end

local function getPlayerLevel()
	local ok, lv = pcall(function() return player.Data.Level.Value end)
	return (ok and tonumber(lv)) or 1
end

local function getBestQuest()
	local sea = detectSea()
	local list = (sea == "Sea3" and QUEST_SEA3) or (sea == "Sea2" and QUEST_SEA2) or QUEST_SEA1
	local lv = getPlayerLevel()
	local best = list[1]
	for _, q in ipairs(list) do
		if q.level <= lv then best = q else break end
	end
	return best
end

local function collectEnemies(nameFilter, maxRange)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local folder = Workspace:FindFirstChild("Enemies")
	if not (root and folder) then return {} end
	local list = {}
	for _, m in ipairs(folder:GetChildren()) do
		if (not nameFilter) or (string.lower(m.Name) == string.lower(nameFilter)) then
			local hum = m:FindFirstChildOfClass("Humanoid")
			local hrp = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart
			if hum and hum.Health > 0 and hrp then
				local d = (hrp.Position - root.Position).Magnitude
				if d <= (maxRange or math.huge) then
					list[#list + 1] = { model = m, hrp = hrp, dist = d }
				end
			end
		end
	end
	table.sort(list, function(a, b) return a.dist < b.dist end)
	return list
end

local function findNearestEnemy(nameFilter, maxRange)
	local list = collectEnemies(nameFilter, maxRange)
	return list[1] and list[1].model or nil
end

local function isRaidChip(t)
	return t:IsA("Tool") and (
		string.find(t.Name, "Microchip", 1, true)
		or string.find(tostring(t:GetAttribute("OriginalName") or ""), "Microchip", 1, true)
	)
end

local function equipWeaponIfNeeded()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (char and hum) then return nil end
	local tool = char:FindFirstChildOfClass("Tool")
	if tool and not isRaidChip(tool) then return tool end
	local bp = player:FindFirstChild("Backpack")
	if bp then
		for _, t in ipairs(bp:GetChildren()) do
			if t:IsA("Tool") and not isRaidChip(t) then
				pcall(function() hum:EquipTool(t) end)
				return t
			end
		end
	end
	return tool
end

local function attackTargets(targets)
	if #targets == 0 then return end
	local tool = equipWeaponIfNeeded()
	local net = ReplicatedStorage:FindFirstChild("Modules")
	net = net and net:FindFirstChild("Net")
	if net then
		local regAtk = net:FindFirstChild("RE/RegisterAttack")
		local regHit = net:FindFirstChild("RE/RegisterHit")
		if regAtk then pcall(function() regAtk:FireServer(0.4) end) end
		if regHit then
			local payload = {}
			local limit = state.multiTarget and math.min(#targets, state.maxTargets) or 1
			for i = 1, limit do
				local entry = targets[i]
				payload[#payload + 1] = { entry.model, entry.hrp }
			end
			pcall(function() regHit:FireServer(targets[1].hrp, payload) end)
		end
	end
	if tool then pcall(function() tool:Activate() end) end
end

local function triggerAround(pos, radius)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local count = 0
	for _, d in ipairs(Workspace:GetDescendants()) do
		if d:IsA("ProximityPrompt") or d:IsA("ClickDetector") or d:IsA("TouchTransmitter") then
			local part = d:FindFirstAncestorWhichIsA("BasePart") or (d.Parent and d.Parent:IsA("BasePart") and d.Parent)
			if part and (part.Position - pos).Magnitude <= (radius or 60) then
				if d:IsA("ProximityPrompt") then pcall(fireprompt, d)
				elseif d:IsA("ClickDetector") then pcall(fireclick, d)
				elseif d:IsA("TouchTransmitter") and root then
					pcall(firetouch, part, root, 0); task.wait(0.05); pcall(firetouch, part, root, 1)
				end
				count = count + 1
			end
		end
	end
	return count
end

local function getGuiParent()
	if type(gethui) == "function" then
		local ok, h = pcall(gethui)
		if ok and typeof(h) == "Instance" then return h end
	end
	return player:FindFirstChildOfClass("PlayerGui") or player:WaitForChild("PlayerGui", 5)
end

local parentGui = getGuiParent()
pcall(function()
	for _, n in ipairs({ "ZezFastAttackGui", "KingFastAttackGui" }) do
		if parentGui and parentGui:FindFirstChild(n) then parentGui[n]:Destroy() end
		local pg = player:FindFirstChildOfClass("PlayerGui")
		if pg and pg:FindFirstChild(n) then pg[n]:Destroy() end
	end
	local plat = Workspace:FindFirstChild("KingWaterPlatform")
	if plat then plat:Destroy() end
end)

local waterPlatform = Instance.new("Part")
waterPlatform.Name = "KingWaterPlatform"
waterPlatform.Size = Vector3.new(14, 1, 14)
waterPlatform.Anchored = true
waterPlatform.CanCollide = false
waterPlatform.Transparency = 1
waterPlatform.Position = Vector3.new(0, -500, 0)
waterPlatform.Parent = Workspace

local screenGui = Instance.new("ScreenGui")
screenGui.Name, screenGui.ResetOnSpawn, screenGui.IgnoreGuiInset, screenGui.DisplayOrder = "ZezFastAttackGui", false, true, 999999
screenGui.Parent = parentGui

local function round(i, r) local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r); c.Parent = i end
local function stroke(i, col, th, tr)
	local s = Instance.new("UIStroke"); s.Color, s.Thickness, s.Transparency = col, th, tr or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = i
end
local function bindClick(btn, fn)
	local busy = false
	btn.MouseButton1Click:Connect(function()
		if scriptUnloaded or busy then return end
		busy = true; pcall(fn); task.defer(function() busy = false end)
	end)
end

local zezButton = Instance.new("TextButton")
zezButton.Size, zezButton.Position = UDim2.fromOffset(ICON_SIZE, ICON_SIZE), UDim2.fromOffset(16, 140)
zezButton.BackgroundColor3, zezButton.TextColor3 = Color3.fromRGB(28, 6, 10), Color3.fromRGB(255, 32, 48)
zezButton.Font, zezButton.TextSize, zezButton.Text, zezButton.BorderSizePixel = Enum.Font.SourceSansBold, 14, "ZEZ", 0
zezButton.Parent = screenGui; round(zezButton, 7); stroke(zezButton, Color3.fromRGB(255, 32, 48), 1.6, 0.05)

local mainFrame = Instance.new("Frame")
mainFrame.Size, mainFrame.Position = UDim2.fromOffset(340, 384), UDim2.fromOffset(72, 140)
mainFrame.BackgroundColor3, mainFrame.BorderSizePixel, mainFrame.Active, mainFrame.Visible = Color3.fromRGB(12, 12, 12), 0, true, false
mainFrame.Parent = screenGui; round(mainFrame, 10); stroke(mainFrame, Color3.fromRGB(90, 20, 28), 1.2)

local gateFrame = Instance.new("Frame")
gateFrame.Size, gateFrame.AnchorPoint, gateFrame.Position = UDim2.fromOffset(356, 224), Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
gateFrame.BackgroundColor3, gateFrame.BorderSizePixel, gateFrame.Active, gateFrame.Visible = Color3.fromRGB(16, 14, 16), 0, true, (not hasBypass)
gateFrame.Parent = screenGui; round(gateFrame, 12); stroke(gateFrame, Color3.fromRGB(255, 36, 54), 1.5)

local gateTitle = Instance.new("TextLabel")
gateTitle.Size, gateTitle.Position, gateTitle.BackgroundTransparency = UDim2.new(1, -20, 0, 30), UDim2.fromOffset(10, 10), 1
gateTitle.Text, gateTitle.TextColor3, gateTitle.Font, gateTitle.TextSize = "ZEZ Login", Color3.fromRGB(255, 70, 90), Enum.Font.SourceSansBold, 18
gateTitle.Parent = gateFrame

local gateNote = Instance.new("TextLabel")
gateNote.Size, gateNote.Position, gateNote.BackgroundTransparency = UDim2.new(1, -24, 0, 24), UDim2.fromOffset(12, 38), 1
gateNote.Text, gateNote.TextColor3, gateNote.Font, gateNote.TextSize = "Enter the script password", Color3.fromRGB(255, 225, 130), Enum.Font.SourceSansBold, 14
gateNote.Parent = gateFrame

local passBox = Instance.new("TextBox")
passBox.Size, passBox.Position = UDim2.new(1, -28, 0, 42), UDim2.fromOffset(14, 70)
passBox.BackgroundColor3, passBox.TextColor3, passBox.Text, passBox.PlaceholderText = Color3.fromRGB(28, 28, 32), Color3.new(1, 1, 1), "", "Password"
passBox.Font, passBox.TextSize, passBox.ClearTextOnFocus, passBox.BorderSizePixel = Enum.Font.SourceSansBold, 14, false, 0
passBox.Parent = gateFrame; round(passBox, 8); stroke(passBox, Color3.fromRGB(80, 80, 90), 1)

local gateStatus = Instance.new("TextLabel")
gateStatus.Size, gateStatus.Position, gateStatus.BackgroundTransparency = UDim2.new(1, -28, 0, 34), UDim2.fromOffset(14, 120), 1
gateStatus.TextColor3, gateStatus.Font, gateStatus.TextSize, gateStatus.TextWrapped = Color3.fromRGB(255, 120, 120), Enum.Font.SourceSansBold, 13, true
gateStatus.Text = "Enter the correct password to unlock."
gateStatus.Parent = gateFrame

local gateBtn = Instance.new("TextButton")
gateBtn.Size, gateBtn.Position = UDim2.new(1, -28, 0, 42), UDim2.fromOffset(14, 164)
gateBtn.BackgroundColor3, gateBtn.TextColor3, gateBtn.Text, gateBtn.BorderSizePixel = Color3.fromRGB(165, 24, 42), Color3.new(1, 1, 1), "Login", 0
gateBtn.Font, gateBtn.TextSize = Enum.Font.SourceSansBold, 16; gateBtn.Parent = gateFrame; round(gateBtn, 8)

local banFrame = Instance.new("Frame")
banFrame.Size, banFrame.AnchorPoint, banFrame.Position = UDim2.fromOffset(340, 185), Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
banFrame.BackgroundColor3, banFrame.BorderSizePixel, banFrame.Active, banFrame.Visible = Color3.fromRGB(24, 10, 14), 0, true, false
banFrame.Parent = screenGui; round(banFrame, 12); stroke(banFrame, Color3.fromRGB(255, 38, 60), 2)

local banTitle = Instance.new("TextLabel")
banTitle.Size, banTitle.Position, banTitle.BackgroundTransparency = UDim2.new(1, -20, 0, 46), UDim2.fromOffset(10, 18), 1
banTitle.Text, banTitle.TextColor3, banTitle.Font, banTitle.TextSize = "You are banned", Color3.fromRGB(255, 65, 85), Enum.Font.SourceSansBold, 28
banTitle.Parent = banFrame

local banReasonLbl = Instance.new("TextLabel")
banReasonLbl.Size, banReasonLbl.Position, banReasonLbl.BackgroundTransparency = UDim2.new(1, -24, 0, 64), UDim2.fromOffset(12, 74), 1
banReasonLbl.Text, banReasonLbl.TextColor3, banReasonLbl.Font, banReasonLbl.TextSize, banReasonLbl.TextWrapped = "Access to ZEZ script has been revoked.", Color3.fromRGB(235, 210, 215), Enum.Font.SourceSansBold, 15, true
banReasonLbl.Parent = banFrame

local banCloseBtn = Instance.new("TextButton")
banCloseBtn.Size, banCloseBtn.Position = UDim2.fromOffset(130, 34), UDim2.new(0.5, -65, 1, -44)
banCloseBtn.BackgroundColor3, banCloseBtn.TextColor3, banCloseBtn.Text, banCloseBtn.BorderSizePixel = Color3.fromRGB(145, 22, 36), Color3.new(1, 1, 1), "Close UI", 0
banCloseBtn.Font, banCloseBtn.TextSize = Enum.Font.SourceSansBold, 14; banCloseBtn.Parent = banFrame; round(banCloseBtn, 8)

local function positionMainNearIcon()
	local vp = (camera and camera.ViewportSize) or Vector2.new(1280, 720)
	local p, s = zezButton.AbsolutePosition, zezButton.AbsoluteSize
	local x = p.X + s.X + 10
	if x + 340 > vp.X - 8 then x = math.max(8, p.X - 350) end
	mainFrame.Position = UDim2.fromOffset(x, math.clamp(p.Y, 8, math.max(8, vp.Y - 392)))
end
task.defer(positionMainNearIcon)

local unloadBtn = Instance.new("TextButton")
unloadBtn.Size, unloadBtn.Position = UDim2.fromOffset(28, 28), UDim2.new(1, -36, 0, 8)
unloadBtn.BackgroundColor3, unloadBtn.TextColor3 = Color3.fromRGB(90, 16, 24), Color3.fromRGB(255, 130, 140)
unloadBtn.Font, unloadBtn.TextSize, unloadBtn.Text, unloadBtn.BorderSizePixel = Enum.Font.SourceSansBold, 18, "X", 0
unloadBtn.Parent = mainFrame; round(unloadBtn, 7)

local confirmFrame = Instance.new("Frame")
confirmFrame.Size, confirmFrame.AnchorPoint, confirmFrame.Position = UDim2.fromOffset(236, 132), Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
confirmFrame.BackgroundColor3, confirmFrame.BorderSizePixel, confirmFrame.Active, confirmFrame.Visible = Color3.fromRGB(22, 12, 14), 0, true, false
confirmFrame.Parent = mainFrame; round(confirmFrame, 10); stroke(confirmFrame, Color3.fromRGB(200, 40, 60), 1.5)

local confirmTitle = Instance.new("TextLabel")
confirmTitle.Size, confirmTitle.Position, confirmTitle.BackgroundTransparency = UDim2.new(1, -16, 0, 48), UDim2.fromOffset(8, 10), 1
confirmTitle.Text, confirmTitle.TextColor3, confirmTitle.TextWrapped = "Remove script & disable all?", Color3.fromRGB(245, 245, 245), true
confirmTitle.Font, confirmTitle.TextSize = Enum.Font.SourceSansBold, 16; confirmTitle.Parent = confirmFrame

local function makeConfirmBtn(txt, xScale, col, txtCol, fn)
	local b = Instance.new("TextButton")
	b.Size, b.Position = UDim2.new(0.42, 0, 0, 38), UDim2.new(xScale, 0, 1, -50)
	b.BackgroundColor3, b.TextColor3, b.Text, b.BorderSizePixel = col, txtCol, txt, 0
	b.Font, b.TextSize = Enum.Font.SourceSansBold, 16; b.Parent = confirmFrame; round(b, 8); bindClick(b, fn)
end

local tabs, pages = {}, {}
local tabNames = isAdmin
	and { "FARM", "THE SEA", "FAST ATTACK", "PVP", "Quality", "ADMIN" }
	or  { "FARM", "THE SEA", "FAST ATTACK", "PVP", "Quality" }
for idx, name in ipairs(tabNames) do
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1 / #tabNames, -4, 0, 30)
	b.Position = UDim2.new((idx - 1) / #tabNames, 2, 0, 42)
	b.Font, b.TextSize, b.Text, b.BorderSizePixel = Enum.Font.SourceSansBold, (isAdmin and 8 or 10), name, 0
	b.Parent = mainFrame; round(b, 7); tabs[name] = b

	local p = Instance.new("Frame")
	p.Size, p.Position, p.BackgroundTransparency = UDim2.new(1, -24, 1, -84), UDim2.fromOffset(12, 78), 1
	p.Parent = mainFrame; pages[name] = p
end

local function styleToggle(btn, active, txt)
	btn.Text = txt .. (active and ": ON" or ": OFF")
	btn.TextColor3 = active and Color3.fromRGB(90, 255, 140) or Color3.fromRGB(255, 90, 90)
	btn.BackgroundColor3 = active and Color3.fromRGB(20, 42, 28) or Color3.fromRGB(28, 28, 28)
end
local function makeToggle(parent, baseTxt, y, h, size, active, onClick)
	local b = Instance.new("TextButton")
	b.Size, b.Position, b.Font, b.TextSize, b.BorderSizePixel = UDim2.new(1, 0, 0, h), UDim2.fromOffset(0, y), Enum.Font.SourceSansBold, size, 0
	b.Parent = parent; round(b, 8); styleToggle(b, active, baseTxt); bindClick(b, function() onClick(b) end); return b
end

local function makeSlider(parent, y, h, minVal, maxVal, step, initialVal, formatFn, onChange)
	local resetWidth = 58
	local card = Instance.new("Frame")
	card.Size, card.Position, card.BackgroundColor3, card.BorderSizePixel =
		UDim2.new(1, -(resetWidth + 6), 0, h), UDim2.fromOffset(0, y), Color3.fromRGB(20, 20, 20), 0
	card.Parent = parent; round(card, 8); stroke(card, Color3.fromRGB(55, 55, 55), 1)

	local restartBtn = Instance.new("TextButton")
	restartBtn.Size, restartBtn.Position, restartBtn.BackgroundColor3, restartBtn.TextColor3, restartBtn.BorderSizePixel =
		UDim2.fromOffset(resetWidth, h), UDim2.new(1, -resetWidth, 0, y), Color3.fromRGB(38, 18, 22), Color3.fromRGB(255, 165, 175), 0
	restartBtn.Font, restartBtn.TextSize, restartBtn.Text = Enum.Font.SourceSansBold, 12, "Restart"
	restartBtn.Parent = parent; round(restartBtn, 8); stroke(restartBtn, Color3.fromRGB(120, 35, 45), 1)

	local lbl = Instance.new("TextLabel")
	lbl.Size, lbl.Position, lbl.BackgroundTransparency = UDim2.new(1, -16, 0, 20), UDim2.fromOffset(8, 4), 1
	lbl.Text, lbl.TextColor3, lbl.Font, lbl.TextSize, lbl.TextXAlignment =
		formatFn(initialVal), Color3.fromRGB(245, 245, 245), Enum.Font.SourceSansBold, 14, Enum.TextXAlignment.Left
	lbl.Parent = card

	local hitbox = Instance.new("TextButton")
	hitbox.Size, hitbox.Position, hitbox.BackgroundTransparency, hitbox.Text, hitbox.AutoButtonColor =
		UDim2.new(1, -16, 0, h - 26), UDim2.fromOffset(8, 24), 1, "", false
	hitbox.Parent = card

	local bg = Instance.new("Frame")
	bg.Size, bg.Position, bg.BackgroundColor3, bg.BorderSizePixel =
		UDim2.new(1, 0, 0, 12), UDim2.new(0, 0, 0.5, -6), Color3.fromRGB(38, 38, 38), 0
	bg.Parent = hitbox; round(bg, 6)

	local initRatio = math.clamp((initialVal - minVal) / (maxVal - minVal), 0, 1)
	local fill = Instance.new("Frame")
	fill.Size, fill.BackgroundColor3, fill.BorderSizePixel = UDim2.new(initRatio, 0, 1, 0), Color3.fromRGB(255, 36, 54), 0
	fill.Parent = bg; round(fill, 6)

	local knob = Instance.new("Frame")
	knob.Size, knob.AnchorPoint, knob.Position = UDim2.fromOffset(18, 20), Vector2.new(0.5, 0.5), UDim2.new(initRatio, 0, 0.5, 0)
	knob.BackgroundColor3, knob.BorderSizePixel = Color3.new(1, 1, 1), 0; knob.Parent = bg; round(knob, 5)

	local function setValue(val)
		local snapped = math.floor((val - minVal) / step + 0.5) * step + minVal
		snapped = math.clamp(tonumber(string.format("%.4f", snapped)), minVal, maxVal)
		local fr = (snapped - minVal) / (maxVal - minVal)
		fill.Size = UDim2.new(fr, 0, 1, 0)
		knob.Position = UDim2.new(fr, 0, 0.5, 0)
		lbl.Text = formatFn(snapped)
		onChange(snapped)
	end

	bindClick(restartBtn, function() setValue(initialVal) end)

	local sliding = false
	local function setFromX(posX)
		if bg.AbsoluteSize.X <= 0 then return end
		local r = math.clamp((posX - bg.AbsolutePosition.X) / bg.AbsoluteSize.X, 0, 1)
		setValue(minVal + r * (maxVal - minVal))
	end

	hitbox.InputBegan:Connect(function(i)
		if not scriptUnloaded and (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then
			sliding = true; setFromX(i.Position.X)
		end
	end)
	trackConn(UserInputService.InputChanged:Connect(function(i)
		if not scriptUnloaded and sliding and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			setFromX(i.Position.X)
		end
	end))
	trackConn(UserInputService.InputEnded:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then sliding = false end
	end))
	return lbl, setValue
end

local refreshAdminList = nil
local function refreshTabs()
	local show = isLoggedIn and (not isBannedLocked) and (not confirmFrame.Visible)
	for name, p in pairs(pages) do
		local active = (state.activeTab == name)
		p.Visible, tabs[name].BackgroundColor3, tabs[name].TextColor3 = show and active,
			active and Color3.fromRGB(68, 16, 24) or Color3.fromRGB(20, 20, 20),
			active and Color3.fromRGB(255, 90, 105) or Color3.fromRGB(150, 150, 150)
	end
	if show and isAdmin and state.activeTab == "ADMIN" and type(refreshAdminList) == "function" then
		task.spawn(refreshAdminList)
	end
end
refreshTabs()
for name, t in pairs(tabs) do bindClick(t, function() state.activeTab = name; refreshTabs() end) end

-- FARM
local farmPage = pages["FARM"]
local farmStatusLbl = Instance.new("TextLabel")
farmStatusLbl.Size, farmStatusLbl.Position, farmStatusLbl.BackgroundColor3, farmStatusLbl.BorderSizePixel =
	UDim2.new(1, 0, 0, 34), UDim2.fromOffset(0, 0), Color3.fromRGB(20, 20, 24), 0
farmStatusLbl.Text, farmStatusLbl.TextColor3, farmStatusLbl.Font, farmStatusLbl.TextSize =
	"Status: Idle", Color3.fromRGB(220, 220, 230), Enum.Font.SourceSansBold, 13
farmStatusLbl.Parent = farmPage; round(farmStatusLbl, 8); stroke(farmStatusLbl, Color3.fromRGB(60, 25, 32), 1)

local autoLevelBtn = makeToggle(farmPage, "Auto Farm Level", 44, 48, 15, state.autoFarmLevel, function(b)
	state.autoFarmLevel = not state.autoFarmLevel
	if state.autoFarmLevel then state.autoFarmRaid = false end
	styleToggle(b, state.autoFarmLevel, "Auto Farm Level")
end)

local autoRaidBtn = makeToggle(farmPage, "Auto Farm Raid", 102, 48, 15, state.autoFarmRaid, function(b)
	state.autoFarmRaid = not state.autoFarmRaid
	if state.autoFarmRaid then state.autoFarmLevel = false end
	styleToggle(b, state.autoFarmRaid, "Auto Farm Raid")
end)

local elemBtn = Instance.new("TextButton")
elemBtn.Size, elemBtn.Position, elemBtn.BorderSizePixel = UDim2.new(1, 0, 0, 38), UDim2.fromOffset(0, 160), 0
elemBtn.BackgroundColor3, elemBtn.TextColor3 = Color3.fromRGB(28, 28, 34), Color3.fromRGB(255, 195, 95)
elemBtn.Font, elemBtn.TextSize, elemBtn.Text = Enum.Font.SourceSansBold, 14, "Raid Chip: " .. state.raidElement
elemBtn.Parent = farmPage; round(elemBtn, 8); stroke(elemBtn, Color3.fromRGB(80, 60, 30), 1)

local RAID_ELEMENTS = { "Flame", "Ice", "Quake", "Dark", "Light", "Sand", "Magma", "Rumble", "Buddha", "Dough", "Phoenix" }
local elemIdx = 1
bindClick(elemBtn, function()
	elemIdx = (elemIdx % #RAID_ELEMENTS) + 1
	state.raidElement = RAID_ELEMENTS[elemIdx]
	elemBtn.Text = "Raid Chip: " .. state.raidElement
end)

-- THE SEA
local seaPage = pages["THE SEA"]
makeSlider(seaPage, 4, 74, 0, MAX_BOAT_SPEED, 1, state.boatSpeed,
	function(v) return string.format("Boat Speed: %d / %d", v, MAX_BOAT_SPEED) end,
	function(v) state.boatSpeed = v end)
makeToggle(seaPage, "Walk on Water", 92, 44, 15, state.walkOnWater, function(b) state.walkOnWater = not state.walkOnWater; styleToggle(b, state.walkOnWater, "Walk on Water") end)
makeToggle(seaPage, "Boat Speed", 148, 44, 15, state.boatSpeedEnabled, function(b) state.boatSpeedEnabled = not state.boatSpeedEnabled; styleToggle(b, state.boatSpeedEnabled, "Boat Speed") end)

-- FAST ATTACK
local attackPage = pages["FAST ATTACK"]
makeToggle(attackPage, "Fast Attack", 0, 36, 15, state.fastAttack, function(b) state.fastAttack = not state.fastAttack; styleToggle(b, state.fastAttack, "Fast Attack") end)
makeToggle(attackPage, "Multi-Target All", 42, 30, 14, state.multiTarget, function(b) state.multiTarget = not state.multiTarget; styleToggle(b, state.multiTarget, "Multi-Target All") end)
makeToggle(attackPage, "Auto on Proximity", 78, 30, 14, state.autoProximity, function(b) state.autoProximity = not state.autoProximity; styleToggle(b, state.autoProximity, "Auto on Proximity") end)
makeToggle(attackPage, "Auto-Face NPC", 114, 30, 14, state.autoFace, function(b) state.autoFace = not state.autoFace; styleToggle(b, state.autoFace, "Auto-Face NPC") end)
makeSlider(attackPage, 152, 62, 0.02, 0.50, 0.01, state.attackDelay, function(v) return string.format("Attack Delay: %.2fs / 0.50s", v) end, function(v) state.attackDelay = v end)
makeSlider(attackPage, 222, 62, 10, 300, 5, state.attackRange, function(v) return string.format("Attack Range: %d / 300", v) end, function(v) state.attackRange = v end)

-- ESP
local function getBodyAimPart(character)
	if not character then return nil end
	return character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso") or character:FindFirstChild("HumanoidRootPart") or character:FindFirstChild("Head")
end
local function getTeamColor(plr)
	local t = plr.Team and string.lower(plr.Team.Name) or ""
	return string.find(t, "marine", 1, true) and Color3.fromRGB(56, 218, 255) or Color3.fromRGB(255, 42, 85)
end
local function clearEsp()
	for _, plr in ipairs(Players:GetPlayers()) do
		local body = plr.Character and getBodyAimPart(plr.Character)
		local ex = body and body:FindFirstChild("HamoPlayerESP")
		if ex then pcall(function() ex:Destroy() end) end
	end
end
local function updateEsp(myRoot)
	if scriptUnloaded or not isLoggedIn or isBannedLocked or not state.espPlayers then clearEsp(); return end
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= player and plr.Character then
			local body = getBodyAimPart(plr.Character)
			local hum = plr.Character:FindFirstChildOfClass("Humanoid")
			local sameTeam = state.pvpTeamCheck and plr.Team == player.Team
			if body and hum and hum.Health > 0 and not sameTeam then
				local bill = body:FindFirstChild("HamoPlayerESP")
				if not bill then
					bill = Instance.new("BillboardGui")
					bill.Name, bill.Adornee, bill.Size, bill.StudsOffset, bill.AlwaysOnTop, bill.MaxDistance =
						"HamoPlayerESP", body, UDim2.new(0, 220, 0, 40), Vector3.new(0, 2.7, 0), true, math.huge
					bill.Parent = body
					local lbl = Instance.new("TextLabel")
					lbl.Name, lbl.Size, lbl.BackgroundTransparency, lbl.TextStrokeTransparency, lbl.Font, lbl.TextSize =
						"Label", UDim2.new(1, 0, 1, 0), 1, 0.2, Enum.Font.Code, 13
					lbl.Parent = bill
				end
				local lbl = bill:FindFirstChild("Label")
				if lbl then
					lbl.TextColor3 = getTeamColor(plr)
					lbl.Text = myRoot and string.format(">[ %s | %dm ]", plr.Name, math.floor((myRoot.Position - body.Position).Magnitude)) or string.format(">[ %s ]", plr.Name)
				end
			elseif body and body:FindFirstChild("HamoPlayerESP") then
				pcall(function() body.HamoPlayerESP:Destroy() end)
			end
		end
	end
end
trackConn(Players.PlayerRemoving:Connect(function(plr)
	local body = plr.Character and getBodyAimPart(plr.Character)
	if body and body:FindFirstChild("HamoPlayerESP") then pcall(function() body.HamoPlayerESP:Destroy() end) end
end))

-- PVP
local pvpPage = pages["PVP"]
makeToggle(pvpPage, "Silent (360)", 0, 30, 14, state.silentAim, function(b) state.silentAim = not state.silentAim; styleToggle(b, state.silentAim, "Silent (360)") end)
makeToggle(pvpPage, "Cam Lock", 34, 28, 13, state.camAimbot, function(b) state.camAimbot = not state.camAimbot; styleToggle(b, state.camAimbot, "Cam Lock") end)
makeToggle(pvpPage, "ESP Players", 66, 28, 13, state.espPlayers, function(b)
	state.espPlayers = not state.espPlayers; styleToggle(b, state.espPlayers, "ESP Players")
	if not state.espPlayers then clearEsp() else pcall(updateEsp, player.Character and player.Character:FindFirstChild("HumanoidRootPart")) end
end)
makeToggle(pvpPage, "Team Check", 98, 28, 13, state.pvpTeamCheck, function(b) state.pvpTeamCheck = not state.pvpTeamCheck; styleToggle(b, state.pvpTeamCheck, "Team Check") end)
local pvpPartBtn = makeToggle(pvpPage, "Target: Head", 130, 28, 13, false, function(b)
	state.pvpTargetPart = (state.pvpTargetPart == "Head") and "HumanoidRootPart" or "Head"
	b.Text = "Target: " .. (state.pvpTargetPart == "Head" and "Head" or "Body")
end)
pvpPartBtn.TextColor3, pvpPartBtn.BackgroundColor3 = Color3.fromRGB(160, 220, 255), Color3.fromRGB(24, 34, 48)
makeSlider(pvpPage, 164, 58, 50, 1000, 10, state.pvpMaxDist, function(v) return string.format("Max Dist: %d / 1000", v) end, function(v) state.pvpMaxDist = v end)
makeSlider(pvpPage, 228, 58, 0.05, 1.00, 0.05, state.pvpSmoothness, function(v) return string.format("Smooth: %.2f / 1.00", v) end, function(v) state.pvpSmoothness = v end)

-- Quality
local qualityPage = pages["Quality"]
makeToggle(qualityPage, "Anti-Lag", 8, 44, 15, false, function(b)
	if state.AntiLagUsed then return end
	state.AntiLagUsed = true; Lighting.GlobalShadows, Lighting.FogEnd = false, 9e9
	task.spawn(function()
		local desc = Workspace:GetDescendants()
		for i = 1, #desc do
			if scriptUnloaded then break end
			local v = desc[i]
			if v:IsA("BasePart") then v.Material, v.Reflectance = Enum.Material.SmoothPlastic, 0
			elseif v:IsA("Decal") or v:IsA("Texture") then v.Transparency = 1
			elseif v:IsA("ParticleEmitter") or v:IsA("Trail") then v.Enabled = false end
			if i % 1200 == 0 then task.wait() end
		end
	end)
	styleToggle(b, true, "Anti-Lag")
end)

local qInfo = Instance.new("TextLabel")
qInfo.Size, qInfo.Position, qInfo.BackgroundColor3, qInfo.BorderSizePixel = UDim2.new(1, 0, 0, 66), UDim2.fromOffset(0, 62), Color3.fromRGB(20, 20, 20), 0
qInfo.Text, qInfo.TextWrapped, qInfo.TextColor3, qInfo.Font, qInfo.TextSize = "Instant-Boot Ultra-Lite Anti-Lag.", true, Color3.fromRGB(185, 185, 185), Enum.Font.SourceSans, 14
qInfo.Parent = qualityPage; round(qInfo, 8)

-- ADMIN PANEL
if isAdmin and pages["ADMIN"] then
	local adminPage = pages["ADMIN"]
	local refreshBtn = Instance.new("TextButton")
	refreshBtn.Size, refreshBtn.Position = UDim2.new(1, 0, 0, 28), UDim2.fromOffset(0, 0)
	refreshBtn.BackgroundColor3, refreshBtn.TextColor3 = Color3.fromRGB(45, 18, 24), Color3.fromRGB(255, 185, 195)
	refreshBtn.Font, refreshBtn.TextSize, refreshBtn.Text, refreshBtn.BorderSizePixel = Enum.Font.SourceSansBold, 13, "Refresh Users", 0
	refreshBtn.Parent = adminPage; round(refreshBtn, 6); stroke(refreshBtn, Color3.fromRGB(120, 35, 45), 1)

	local statusLbl = Instance.new("TextLabel")
	statusLbl.Size, statusLbl.Position, statusLbl.BackgroundTransparency = UDim2.new(1, 0, 0, 20), UDim2.fromOffset(0, 30), 1
	statusLbl.TextXAlignment, statusLbl.Font, statusLbl.TextSize = Enum.TextXAlignment.Left, Enum.Font.SourceSansBold, 12
	statusLbl.TextColor3, statusLbl.Text = Color3.fromRGB(190, 190, 200), "Ready"; statusLbl.Parent = adminPage

	local scroll = Instance.new("ScrollingFrame")
	scroll.Size, scroll.Position = UDim2.new(1, 0, 1, -54), UDim2.fromOffset(0, 54)
	scroll.BackgroundColor3, scroll.BorderSizePixel, scroll.ScrollBarThickness = Color3.fromRGB(16, 16, 18), 0, 5
	scroll.AutomaticCanvasSize, scroll.CanvasSize = Enum.AutomaticSize.Y, UDim2.new(0, 0, 0, 0)
	scroll.Parent = adminPage; round(scroll, 8); stroke(scroll, Color3.fromRGB(70, 22, 30), 1)

	local listLayout = Instance.new("UIListLayout"); listLayout.Padding = UDim.new(0, 6); listLayout.Parent = scroll
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom, pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 6), UDim.new(0, 6), UDim.new(0, 6), UDim.new(0, 6)
	pad.Parent = scroll

	local busyRefresh = false
	refreshAdminList = function()
		if busyRefresh or scriptUnloaded then return end
		busyRefresh = true
		statusLbl.Text = "Loading users..."
		statusLbl.TextColor3 = Color3.fromRGB(255, 215, 120)

		local ok, users, err = apiFetchUsers()
		if not ok then
			statusLbl.Text = "Error: " .. tostring(err)
			statusLbl.TextColor3 = Color3.fromRGB(255, 100, 100)
			busyRefresh = false; return
		end

		for _, child in ipairs(scroll:GetChildren()) do
			if child:IsA("Frame") then child:Destroy() end
		end

		for _, info in ipairs(users) do
			local uidStr = tostring(info.userId or "")
			local nameStr = tostring(info.name or "Unknown")
			local banned = (info.banned == true)
			local isCo = (info.coAdmin == true) or (CO_ADMIN_NAMES[nameStr] == true)

			local row = Instance.new("Frame")
			row.Size, row.BackgroundColor3, row.BorderSizePixel = UDim2.new(1, -4, 0, 46), Color3.fromRGB(26, 26, 30), 0
			row.Parent = scroll; round(row, 6)

			local nameLbl = Instance.new("TextLabel")
			nameLbl.Size, nameLbl.Position, nameLbl.BackgroundTransparency = UDim2.new(1, -158, 1, 0), UDim2.fromOffset(8, 0), 1
			nameLbl.TextXAlignment, nameLbl.TextWrapped, nameLbl.Font, nameLbl.TextSize = Enum.TextXAlignment.Left, true, Enum.Font.SourceSansBold, 11
			nameLbl.TextColor3 = banned and Color3.fromRGB(255, 95, 95) or (isCo and Color3.fromRGB(120, 215, 255) or Color3.fromRGB(235, 235, 235))
			nameLbl.Text = string.format("%s (%s)%s%s", nameStr, uidStr, banned and " [BANNED]" or "", isCo and " [CO]" or "")
			nameLbl.Parent = row

			if nameStr ~= ADMIN_NAME then
				local coBtn = Instance.new("TextButton")
				coBtn.Size, coBtn.Position, coBtn.BorderSizePixel = UDim2.fromOffset(74, 26), UDim2.new(1, -152, 0.5, -13), 0
				coBtn.Font, coBtn.TextSize = Enum.Font.SourceSansBold, 10
				coBtn.BackgroundColor3 = isCo and Color3.fromRGB(120, 82, 24) or Color3.fromRGB(32, 74, 128)
				coBtn.TextColor3, coBtn.Text = Color3.new(1, 1, 1), isCo and "Remove Co" or "Co-Admin"
				coBtn.Parent = row; round(coBtn, 6)

				bindClick(coBtn, function()
					local targetCo = not isCo
					task.spawn(function()
						CO_ADMIN_NAMES[nameStr] = targetCo and true or nil
						saveCoAdminsLocal()
						local cOk, cErr = apiSetCoAdmin(uidStr, nameStr, targetCo)
						statusLbl.Text = cOk and ((targetCo and "Added Co: " or "Removed Co: ") .. nameStr) or ("Local Co saved: " .. tostring(cErr))
						refreshAdminList()
					end)
				end)

				local banBtn = Instance.new("TextButton")
				banBtn.Size, banBtn.Position, banBtn.BorderSizePixel = UDim2.fromOffset(70, 26), UDim2.new(1, -74, 0.5, -13), 0
				banBtn.Font, banBtn.TextSize = Enum.Font.SourceSansBold, 11
				banBtn.BackgroundColor3 = banned and Color3.fromRGB(28, 110, 56) or Color3.fromRGB(165, 24, 42)
				banBtn.TextColor3, banBtn.Text = Color3.new(1, 1, 1), banned and "Unban" or "Ban"
				banBtn.Parent = row; round(banBtn, 6)

				bindClick(banBtn, function()
					local targetBan = not banned
					task.spawn(function()
						local bOk, bErr = apiSetBan(uidStr, targetBan, "Banned via ZEZ ADMIN")
						statusLbl.Text = bOk and ((targetBan and "Banned " or "Unbanned ") .. nameStr) or ("Failed: " .. tostring(bErr))
						refreshAdminList()
					end)
				end)
			end
		end

		statusLbl.Text = string.format("Users: %d", #users)
		statusLbl.TextColor3 = Color3.fromRGB(170, 235, 190)
		busyRefresh = false
	end
	bindClick(refreshBtn, function() task.spawn(refreshAdminList) end)
end

local function disableActiveFeatures()
	state.fastAttack = false
	state.walkOnWater = false
	state.boatSpeedEnabled = false
	state.camAimbot = false
	state.espPlayers = false
	state.autoFarmLevel = false
	state.autoFarmRaid = false
	currentPvpTarget = nil
	cancelTween()
	clearEsp()
	styleToggle(autoLevelBtn, false, "Auto Farm Level")
	styleToggle(autoRaidBtn, false, "Auto Farm Raid")
	waterPlatform.CanCollide = false
	waterPlatform.Position = Vector3.new(0, -500, 0)
end

local function unloadScript()
	scriptUnloaded = true
	disableActiveFeatures()
	for _, c in ipairs(connections) do
		pcall(function() c:Disconnect() end)
	end
	table.clear(connections)
	pcall(function() waterPlatform:Destroy() end)
	pcall(function() screenGui:Destroy() end)
end

makeConfirmBtn("Yes", 0.06, Color3.fromRGB(155, 24, 40), Color3.new(1, 1, 1), unloadScript)
makeConfirmBtn("No", 0.52, Color3.fromRGB(36, 36, 42), Color3.new(1, 1, 1), function()
	confirmFrame.Visible = false
	refreshTabs()
end)

bindClick(unloadBtn, function()
	if not isLoggedIn or isBannedLocked then return end
	confirmFrame.Visible = not confirmFrame.Visible
	refreshTabs()
end)

local function lockAsBanned(reason)
	if isAdmin then return end
	isBannedLocked, isLoggedIn = true, false
	disableActiveFeatures()
	mainFrame.Visible, confirmFrame.Visible, gateFrame.Visible = false, false, false
	banReasonLbl.Text = reason and ("Reason: " .. tostring(reason)) or "Access to ZEZ script has been revoked."
	banFrame.Visible = true
end

local function unlockAfterLogin()
	if isBannedLocked then return end
	isLoggedIn = true
	banFrame.Visible, gateFrame.Visible, mainFrame.Visible, confirmFrame.Visible = false, false, true, false
	refreshTabs(); positionMainNearIcon()
end

bindClick(banCloseBtn, function() banFrame.Visible = false end)

local function attemptLogin()
	if not isAdmin then
		local banned, reason = apiCheckBanned(player.UserId)
		if banned then lockAsBanned(reason); passBox.Text = ""; return end
	end
	local enteredPass = string.lower(string.gsub(passBox.Text or "", "%s+", ""))
	if enteredPass ~= currentPasswordLower then
		gateStatus.Text = "Wrong password! Access denied."; passBox.Text = ""; return
	end
	task.spawn(function() apiRecordUser(player.UserId, player.Name) end)
	writeJsonFile(SESSION_FILE, { userId = player.UserId, name = player.Name, password = currentPasswordLower })
	unlockAfterLogin()
end

task.spawn(function()
	if isAdmin then apiRecordUser(player.UserId, player.Name); unlockAfterLogin(); return end
	local banned, reason = apiCheckBanned(player.UserId)
	if banned then lockAsBanned(reason); return end
	if hasBypass or hasValidSavedSession then apiRecordUser(player.UserId, player.Name); unlockAfterLogin() end
end)

bindClick(gateBtn, attemptLogin)
passBox.FocusLost:Connect(function(enterPressed) if enterPressed and not scriptUnloaded then attemptLogin() end end)

local dragging, moved, dragStart, startPos, lastToggle = false, false, Vector2.zero, zezButton.Position, 0
zezButton.InputBegan:Connect(function(i)
	if not scriptUnloaded and (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then
		dragging, moved, dragStart, startPos = true, false, Vector2.new(i.Position.X, i.Position.Y), zezButton.Position
	end
end)
trackConn(UserInputService.InputChanged:Connect(function(i)
	if scriptUnloaded or not dragging then return end
	if i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch then
		local d = Vector2.new(i.Position.X, i.Position.Y) - dragStart
		if d.Magnitude > 10 then moved = true end
		local vp = (camera and camera.ViewportSize) or Vector2.new(1280, 720)
		zezButton.Position = UDim2.fromOffset(
			math.clamp(startPos.X.Offset + d.X, 8, math.max(8, vp.X - ICON_SIZE - 8)),
			math.clamp(startPos.Y.Offset + d.Y, 8, math.max(8, vp.Y - ICON_SIZE - 8))
		)
		positionMainNearIcon()
	end
end))
trackConn(UserInputService.InputEnded:Connect(function(i)
	if dragging and (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then
		local wasTap = not moved; dragging = false
		if wasTap and os.clock() - lastToggle > 0.18 then
			lastToggle = os.clock()
			if isBannedLocked then
				banFrame.Visible = not banFrame.Visible
			elseif not isLoggedIn then
				gateFrame.Visible = not gateFrame.Visible
			else
				mainFrame.Visib
