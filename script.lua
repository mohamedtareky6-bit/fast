-- ZEZ Auto Farm Only (Clean & Minimal)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local camera = Workspace.CurrentCamera

local state = {
	autoFarmLevel = false,
	autoFarmRaid = false,
	raidElement = "Flame",
	farmHeight = 14,
	farmSpeed = 260,
	attackDelay = 0.12,
	attackRange = 85,
	multiTarget = true,
	maxTargets = 12,
}

local running = true
local activeTween = nil
local lastAttack = 0
local currentSea = "Sea1"

local QUEST_SEA1 = {
	{ id = "BanditQuest1",  tier = 1, level = 1,   mob = "Bandit" },
	{ id = "JungleQuest",   tier = 1, level = 10,  mob = "Monkey" },
	{ id = "JungleQuest",   tier = 2, level = 15,  mob = "Gorilla" },
	{ id = "BuggyQuest1",   tier = 1, level = 30,  mob = "Pirate" },
	{ id = "DesertQuest",   tier = 1, level = 60,  mob = "Desert Bandit" },
	{ id = "SnowQuest",     tier = 1, level = 90,  mob = "Snow Bandit" },
	{ id = "MarineQuest2",  tier = 1, level = 120, mob = "Chief Petty Officer" },
	{ id = "SkyQuest",      tier = 1, level = 150, mob = "Sky Bandit" },
	{ id = "PrisonerQuest", tier = 1, level = 190, mob = "Prisoner" },
	{ id = "ColosseumQuest",tier = 1, level = 250, mob = "Toga Warrior" },
	{ id = "MagmaQuest",    tier = 1, level = 300, mob = "Military Soldier" },
	{ id = "FishmanQuest",  tier = 1, level = 375, mob = "Fishman Warrior" },
	{ id = "SkyExp1Quest",  tier = 1, level = 450, mob = "God's Guard" },
	{ id = "SkyExp2Quest",  tier = 1, level = 525, mob = "Royal Squad" },
	{ id = "FountainQuest", tier = 1, level = 625, mob = "Galley Pirate" },
}

local QUEST_SEA2 = {
	{ id = "Area1Quest",        tier = 1, level = 700,  mob = "Raider" },
	{ id = "Area2Quest",        tier = 1, level = 775,  mob = "Swan Pirate" },
	{ id = "MarineQuest3",      tier = 1, level = 875,  mob = "Marine Lieutenant" },
	{ id = "ZombieQuest",       tier = 1, level = 950,  mob = "Zombie" },
	{ id = "SnowMountainQuest", tier = 1, level = 1000, mob = "Snow Trooper" },
	{ id = "IceSideQuest",      tier = 1, level = 1100, mob = "Lab Subordinate" },
	{ id = "FireSideQuest",     tier = 1, level = 1175, mob = "Magma Ninja" },
	{ id = "ShipQuest1",        tier = 1, level = 1250, mob = "Ship Deckhand" },
	{ id = "FrostQuest",        tier = 1, level = 1350, mob = "Arctic Warrior" },
	{ id = "ForgottenQuest",    tier = 1, level = 1425, mob = "Sea Soldier" },
}

local QUEST_SEA3 = {
	{ id = "PiratePortQuest",     tier = 1, level = 1500, mob = "Pirate Millionaire" },
	{ id = "DragonCrewQuest",     tier = 1, level = 1575, mob = "Dragon Crew Warrior" },
	{ id = "VenomCrewQuest",      tier = 4, level = 1700, mob = "Marine Commodore" },
	{ id = "HauntedQuest1",       tier = 1, level = 1975, mob = "Reborn Skeleton" },
	{ id = "NutsIslandQuest",     tier = 1, level = 2075, mob = "Peanut Scout" },
	{ id = "IceCreamIslandQuest", tier = 1, level = 2125, mob = "Ice Cream Chef" },
	{ id = "CakeQuest2",          tier = 1, level = 2250, mob = "Baking Staff" },
	{ id = "ChocQuest1",          tier = 1, level = 2300, mob = "Cocoa Warrior" },
	{ id = "CandyQuest1",         tier = 1, level = 2400, mob = "Candy Pirate" },
	{ id = "TikiQuest1",          tier = 1, level = 2450, mob = "Isle Outlaw" },
	{ id = "SubmergedQuest1",     tier = 1, level = 2600, mob = "Reef Bandit" },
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
	Sea2 = Vector3.new(-6530.7, 304.8, -4798.4),
	Sea3 = Vector3.new(-5010.1, 315.0, -2816.5),
}

local fireprompt = (type(fireproximityprompt) == "function" and fireproximityprompt) or function() end
local fireclick = (type(fireclickdetector) == "function" and fireclickdetector) or function() end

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
	if (root.Position - pos).Magnitude < 6 then return end
	root.AssemblyLinearVelocity = Vector3.zero
	local dur = math.clamp((root.Position - pos).Magnitude / math.max(speed or 260, 1), 0.05, 60)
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
	if ok and type(sea) == "string" and sea ~= "" then currentSea = sea end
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

local function equipWeapon()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (char and hum) then return nil end
	local tool = char:FindFirstChildOfClass("Tool")
	if tool and not string.find(tool.Name, "Microchip", 1, true) then return tool end
	local bp = player:FindFirstChild("Backpack")
	if bp then
		for _, t in ipairs(bp:GetChildren()) do
			if t:IsA("Tool") and not string.find(t.Name, "Microchip", 1, true) then
				pcall(function() hum:EquipTool(t) end)
				return t
			end
		end
	end
	return tool
end

local function attackTargets(targets)
	if #targets == 0 then return end
	local tool = equipWeapon()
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

local function triggerRaidButton(pos)
	for _, d in ipairs(Workspace:GetDescendants()) do
		if d:IsA("ProximityPrompt") or d:IsA("ClickDetector") then
			local part = d:FindFirstAncestorWhichIsA("BasePart")
			if part and (part.Position - pos).Magnitude <= 50 then
				if d:IsA("ProximityPrompt") then pcall(fireprompt, d)
				else pcall(fireclick, d) end
			end
		end
	end
end

-- UI
local guiParent = player:FindFirstChildOfClass("PlayerGui") or player:WaitForChild("PlayerGui", 5)
pcall(function()
	if guiParent and guiParent:FindFirstChild("ZezAutoFarmGui") then
		guiParent.ZezAutoFarmGui:Destroy()
	end
end)

local gui = Instance.new("ScreenGui")
gui.Name = "ZezAutoFarmGui"
gui.ResetOnSpawn = false
gui.Parent = guiParent

local frame = Instance.new("Frame")
frame.Size = UDim2.fromOffset(250, 195)
frame.Position = UDim2.fromOffset(24, 150)
frame.BackgroundColor3 = Color3.fromRGB(16, 16, 20)
frame.Active = true
frame.Draggable = true
frame.Parent = gui
Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 10)

local statusLbl = Instance.new("TextLabel")
statusLbl.Size = UDim2.new(1, -16, 0, 32)
statusLbl.Position = UDim2.fromOffset(8, 8)
statusLbl.BackgroundColor3 = Color3.fromRGB(26, 26, 32)
statusLbl.TextColor3 = Color3.fromRGB(230, 230, 240)
statusLbl.Font = Enum.Font.SourceSansBold
statusLbl.TextSize = 13
statusLbl.Text = "Status: Idle"
statusLbl.Parent = frame
Instance.new("UICorner", statusLbl).CornerRadius = UDim.new(0, 7)

local function makeBtn(text, y, fn)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, -16, 0, 40)
	b.Position = UDim2.fromOffset(8, y)
	b.BackgroundColor3 = Color3.fromRGB(32, 32, 38)
	b.TextColor3 = Color3.fromRGB(255, 110, 110)
	b.Font = Enum.Font.SourceSansBold
	b.TextSize = 14
	b.Text = text
	b.Parent = frame
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)
	b.MouseButton1Click:Connect(function() fn(b) end)
	return b
end

local function refreshBtn(btn, label, on)
	btn.Text = label .. (on and ": ON" or ": OFF")
	btn.TextColor3 = on and Color3.fromRGB(100, 255, 150) or Color3.fromRGB(255, 110, 110)
	btn.BackgroundColor3 = on and Color3.fromRGB(22, 48, 32) or Color3.fromRGB(32, 32, 38)
end

local levelBtn, raidBtn, elemBtn
levelBtn = makeBtn("Auto Farm Level: OFF", 48, function()
	state.autoFarmLevel = not state.autoFarmLevel
	if state.autoFarmLevel then state.autoFarmRaid = false end
	refreshBtn(levelBtn, "Auto Farm Level", state.autoFarmLevel)
	refreshBtn(raidBtn, "Auto Farm Raid", state.autoFarmRaid)
end)

raidBtn = makeBtn("Auto Farm Raid: OFF", 96, function()
	state.autoFarmRaid = not state.autoFarmRaid
	if state.autoFarmRaid then state.autoFarmLevel = false end
	refreshBtn(levelBtn, "Auto Farm Level", state.autoFarmLevel)
	refreshBtn(raidBtn, "Auto Farm Raid", state.autoFarmRaid)
end)

local ELEMENTS = { "Flame", "Ice", "Quake", "Dark", "Light", "Sand", "Magma", "Rumble", "Buddha", "Dough", "Phoenix" }
local elemIdx = 1
elemBtn = makeBtn("Raid Chip: Flame", 144, function()
	elemIdx = (elemIdx % #ELEMENTS) + 1
	state.raidElement = ELEMENTS[elemIdx]
	elemBtn.Text = "Raid Chip: " .. state.raidElement
	elemBtn.TextColor3 = Color3.fromRGB(255, 205, 105)
end)
elemBtn.TextColor3 = Color3.fromRGB(255, 205, 105)

-- Attack loop
RunService.Heartbeat:Connect(function()
	if not running or not (state.autoFarmLevel or state.autoFarmRaid) then return end
	local now = os.clock()
	if now - lastAttack < state.attackDelay then return end
	local targets = collectEnemies(nil, state.attackRange)
	if #targets > 0 then
		lastAttack = now
		attackTargets(targets)
	end
end)

-- Farm loop
task.spawn(function()
	local lastQuestReq = 0
	while running do
		task.wait(0.35)
		if state.autoFarmLevel then
			local q = getBestQuest()
			if os.clock() - lastQuestReq > 4 then
				lastQuestReq = os.clock()
				local remote = commF()
				if remote then pcall(function() remote:InvokeServer("StartQuest", q.id, q.tier) end) end
			end
			local enemies = collectEnemies(q.mob, 700)
			if #enemies > 0 then
				statusLbl.Text = "Level Farm: " .. q.mob
				flyTo(enemies[1].hrp.Position + Vector3.new(0, state.farmHeight, 0), state.farmSpeed)
			else
				local sp = MOB_SPAWNS[q.mob]
				if sp then
					statusLbl.Text = "Moving: " .. q.mob
					flyTo(sp + Vector3.new(0, state.farmHeight + 4, 0), state.farmSpeed)
				end
			end
		elseif state.autoFarmRaid then
			local enemies = collectEnemies(nil, 900)
			if #enemies > 0 then
				statusLbl.Text = "Raid: Fighting"
				flyTo(enemies[1].hrp.Position + Vector3.new(0, state.farmHeight, 0), state.farmSpeed)
			else
				local pos = RAID_LOC[detectSea()]
				if pos then
					statusLbl.Text = "Raid: " .. state.raidElement
					flyTo(pos + Vector3.new(0, 5, 0), state.farmSpeed)
					triggerRaidButton(pos)
				end
			end
		else
			cancelTween()
			statusLbl.Text = "Status: Idle"
		end
	end
end)
