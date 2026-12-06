if game.PlaceId ~= 537413528 then
    warn("[DUPE] Это не Build A Boat For Treasure")
    return
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInput = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer

if getgenv().BABFT_DUPE_UNLOAD then
    pcall(getgenv().BABFT_DUPE_UNLOAD)
    getgenv().BABFT_DUPE_UNLOAD = nil
end

local THEME = {
    Bg = Color3.fromRGB(16, 16, 20),
    Main = Color3.fromRGB(24, 24, 30),
    Card = Color3.fromRGB(33, 33, 41),
    CardLine = Color3.fromRGB(46, 46, 56),
    Accent = Color3.fromRGB(255, 170, 40),
    AccentDim = Color3.fromRGB(120, 84, 24),
    Text = Color3.fromRGB(235, 235, 240),
    Dim = Color3.fromRGB(148, 148, 160),
    Good = Color3.fromRGB(95, 205, 125),
    Bad = Color3.fromRGB(235, 90, 90),
    Font = Enum.Font.Gotham,
    FontBold = Enum.Font.GothamBold,
}

local MAX_BLOCKS = 500
local PAINT_BATCH = 500
local TRANSP_BATCH = 100
local COLLISION_BATCH = 40
local MACHINE_CAP = 95
local DUPE_HEIGHT = 1000
local DUPE_WATCH = 2.5
local BLOCK_DELAY = 0.08

local TWO_PART = { Rope = true, Spring = true, Bar = true }
local NOT_BLOCKS = { Gold = true }
local CONTROLLER_NAMES = {
    Switch = true, SwitchBig = true, Button = true, CarSeat = true,
    PilotSeat = true, SensorBlock = true, RemoteController = true,
    Lever = true, Gate = true, Delay = true,
}

local PORT_FALLBACK = {
    Piston = { "Push", "Pull" },
    Servo = { "Left", "Right" },
    Motor = { "Forward", "Backward" },
    HugeMotor = { "Forward", "Backward" },
}

local NUM_PROP_REMOTE = {
    Torque = "Torque", Speed = "Speed", PistonSpeed = "Piston speed",
    PistonLength = "Piston length", MaxForce = "Jet force",
    FuseTime = "Fuse time", FlightDistance = "Flight distance",
    SemitoneOffset = "Key", JetSpeed = "Jet speed",
}

local State = {
    conns = {},
    busy = false,
    stopFlag = false,
    analysis = nil,
    missing = {},
    gui = nil,
    statusCb = nil,
}

local function trackConn(c)
    if c then
        State.conns[#State.conns + 1] = c
    end
    return c
end

local function setStatus(text)
    if State.statusCb then
        State.statusCb(tostring(text or ""))
    end
    print("[DUPE] " .. tostring(text or ""))
end

local function getRealBlockCount(name)
    local data = LocalPlayer:FindFirstChild("Data")
    if data then
        local item = data:FindFirstChild(name)
        if item and item.Value ~= nil then
            local used = item:FindFirstChild("Used")
            local usedVal = (used and tonumber(used.Value)) or 0
            local total = tonumber(item.Value) or 0
            return math.max(0, math.floor(total - usedVal))
        end
    end
    return 0
end

local function getBlockID(name)
    local data = LocalPlayer:FindFirstChild("Data")
    if data then
        local item = data:FindFirstChild(name)
        if item and tonumber(item.Value) then
            return math.floor(tonumber(item.Value))
        end
    end
    return 1
end

local function getBlocksFolder(who)
    local root = Workspace:FindFirstChild("Blocks")
    if not root then
        return nil
    end
    return root:FindFirstChild(who)
end

local function getMyZone()
    for _, child in ipairs(Workspace:GetChildren()) do
        if child:IsA("Model") or child:IsA("Folder") then
            local tc = child:FindFirstChild("TeamColor")
            if tc and tc:IsA("ValueBase") and tc.Value == LocalPlayer.TeamColor then
                return child
            end
            if child.Name == (LocalPlayer.TeamColor.Name .. "Zone") then
                return child
            end
        end
    end
    return Workspace:FindFirstChild("BlackZone")
end

local function zoneCFrame(zone)
    if not zone then
        return CFrame.new()
    end
    local pp = zone:FindFirstChild("PrimaryPart") or zone:FindFirstChildWhichIsA("BasePart", true)
    if pp then
        return pp.CFrame
    end
    return zone:GetPivot()
end

local warnedOnce = {}
local function warnOnce(key, msg)
    if warnedOnce[key] then return end
    warnedOnce[key] = true
    warn("[DUPE] " .. (msg or key))
end
local RS_BUILDING_PARTS = nil
pcall(function()
    RS_BUILDING_PARTS = game:GetService("ReplicatedStorage"):FindFirstChild("BuildingParts")
end)
local function findToolAnywhere(name)
    local char = LocalPlayer.Character
    if char then
        local t = char:FindFirstChild(name)
        if t then return t end
    end
    local backpack = LocalPlayer:FindFirstChild("Backpack")
    if backpack then
        local t = backpack:FindFirstChild(name)
        if t then return t end
    end
    if RS_BUILDING_PARTS then
        local ok, t = pcall(function() return RS_BUILDING_PARTS:FindFirstChild(name) end)
        if ok and t then return t end
    end
    return nil
end
local function getTool(name)
    local t = findToolAnywhere(name)
    if not t then
        warnOnce("noTool_" .. name, "инструмент не найден: " .. name)
        return nil
    end
    local char = LocalPlayer.Character
    if char and t.Parent ~= char and t.Parent ~= RS_BUILDING_PARTS then
        pcall(function()
            local hum = char:FindFirstChildOfClass("Humanoid")
            if hum then hum:EquipTool(t) end
        end)
        local t0 = os.clock()
        while os.clock() - t0 < 1 do
            char = LocalPlayer.Character
            if char and t.Parent == char then break end
            task.wait(0.05)
        end
    end
    return t
end

local function snapshot(folder)
    local map = {}
    if folder then
        for _, b in ipairs(folder:GetChildren()) do
            map[b] = true
        end
    end
    return map
end

local function findNewBlocks(folder, before)
    local out = {}
    if folder then
        for _, b in ipairs(folder:GetChildren()) do
            if not before[b] then
                out[#out + 1] = b
            end
        end
    end
    return out
end

local function waitAlive(seconds)
    local t0 = os.clock()
    while os.clock() - t0 < (seconds or 1) do
        if State.stopFlag then
            return false
        end
        task.wait(0.03)
    end
    return true
end

local function blockPPart(model)
    if not model then
        return nil
    end
    return model:FindFirstChild("PPart") or model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart")
end

local function isControllerBlock(model)
    if not model then
        return false
    end
    if CONTROLLER_NAMES[model.Name] then
        return true
    end
    if model:FindFirstChildWhichIsA("Seat", true) or model:FindFirstChildWhichIsA("VehicleSeat", true) then
        return true
    end
    return false
end

local function readBindsOf(folder)
    local binds = {}
    if not folder then
        return binds
    end
    local function ownerOf(inst)
        local cur = inst
        while cur and cur.Parent do
            if cur.Parent == folder then
                return cur
            end
            cur = cur.Parent
        end
        return nil
    end
    for _, model in ipairs(folder:GetChildren()) do
        if isControllerBlock(model) then
            local actions, keys = {}, {}
            local isSeat = false
            pcall(function()
                isSeat = model:FindFirstChildWhichIsA("Seat", true) ~= nil
                    or model:FindFirstChildWhichIsA("VehicleSeat", true) ~= nil
                for _, d in ipairs(model:GetDescendants()) do
                    if d:IsA("Beam") then
                        local a0 = d:FindFirstChild("Attachment0")
                        local a1 = d:FindFirstChild("Attachment1")
                        local other = nil
                        if a0 and ownerOf(a0) == model and a1 then
                            other = a1
                        elseif a1 and ownerOf(a1) == model and a0 then
                            other = a0
                        end
                        if other then
                            local target = ownerOf(other)
                            if target and target ~= model then
                                local portName = other.Name
                                local action = portName
                                local key = nil
                                for _, pv in ipairs(other:GetChildren()) do
                                    if pv:IsA("IntValue") then
                                        key = tonumber(pv.Value)
                                    elseif pv:IsA("StringValue") and pv.Name == "ActionName" then
                                        action = pv.Value
                                    end
                                end
                                if portName:sub(1, 4) ~= "Bind" then
                                    local fb = PORT_FALLBACK[target.Name]
                                    action = fb and fb[1] or "Activate"
                                end
                                actions[action] = actions[action] or {}
                                table.insert(actions[action], { obj = other, target = target })
                                if key then
                                    keys[action] = key
                                end
                            end
                        end
                    elseif d:IsA("ObjectValue") and d.Value and d.Value:IsA("Instance") then
                        local target = ownerOf(d.Value)
                        if target and target ~= model then
                            local action = d.Name
                            if action:sub(1, 4) ~= "Bind" then
                                local fb = PORT_FALLBACK[target.Name]
                                action = fb and fb[1] or "Activate"
                            end
                            actions[action] = actions[action] or {}
                            table.insert(actions[action], { obj = d, target = target })
                        end
                    end
                end
            end)
            local hasAny = false
            for _ in pairs(actions) do
                hasAny = true
            end
            if hasAny then
                binds[#binds + 1] = { controller = model, actions = actions, keys = keys, isSeat = isSeat }
            end
        end
    end
    return binds
end

local function readBuild(plr)
    local folder = getBlocksFolder(plr.Name)
    if not folder then
        return nil
    end
    local flat, counts, mechCount = {}, {}, 0
    local minX, minY, minZ = math.huge, math.huge, math.huge
    local maxX, maxY, maxZ = -math.huge, -math.huge, -math.huge
    for _, model in ipairs(folder:GetChildren()) do
        local pp = blockPPart(model)
        if pp and not TWO_PART[model.Name] then
            local cf = model:GetPivot()
            local size = pp.Size
            local entry = {
                model = model,
                name = model.Name,
                worldCF = cf,
                size = size,
                color = pp.Color,
                transparency = pp.Transparency,
                cancollide = pp.CanCollide,
                anchored = pp.Anchored,
                castShadow = pp.CastShadow,
                density = pp.CustomPhysicalProperties and pp.CustomPhysicalProperties.Density or nil,
                attrs = {},
            }
            pcall(function()
                for k, v in pairs(model:GetAttributes()) do
                    entry.attrs[k] = v
                end
            end)
            flat[#flat + 1] = entry
            counts[model.Name] = (counts[model.Name] or 0) + 1
            if isControllerBlock(model) then
                mechCount = mechCount + 1
            end
            local sx, sy, sz = cf.Position.X + size.X / 2, cf.Position.Y + size.Y / 2, cf.Position.Z + size.Z / 2
            local ex, ey, ez = cf.Position.X - size.X / 2, cf.Position.Y - size.Y / 2, cf.Position.Z - size.Z / 2
            if sx > maxX then maxX = sx end
            if sy > maxY then maxY = sy end
            if sz > maxZ then maxZ = sz end
            if ex < minX then minX = ex end
            if ey < minY then minY = ey end
            if ez < minZ then minZ = ez end
        end
    end
    local sizeText = "0x0x0"
    if #flat > 0 then
        sizeText = string.format("%.0fx%.0fx%.0f", maxX - minX, maxY - minY, maxZ - minZ)
    end
    return {
        flat = flat,
        counts = counts,
        mechCount = mechCount,
        sizeText = sizeText,
        binds = readBindsOf(folder),
    }
end

local function computeMissing(ana)
    local list = {}
    for name, need in pairs(ana.counts) do
        if not TWO_PART[name] and not NOT_BLOCKS[name] then
            local have = getRealBlockCount(name)
            if have < need then
                list[#list + 1] = { name = name, need = need, have = have, missing = need - have }
            end
        end
    end
    table.sort(list, function(a, b)
        return a.missing > b.missing
    end)
    return list
end

local function pistonExtend(piston)
    local char = LocalPlayer.Character
    if not piston or not char then
        return false
    end
    local ok = pcall(function()
        local q = ReplicatedStorage:WaitForChild("InputLocalScript", 3):WaitForChild("QueueBlocksRequest", 3)
        q:FireServer({ { piston, true, false, false, char, true, false, true, true, false } })
    end)
    return ok
end

local function pistonRetract(piston)
    local char = LocalPlayer.Character
    if not piston or not char then
        return false
    end
    local ok = pcall(function()
        local q = ReplicatedStorage:WaitForChild("InputLocalScript", 3):WaitForChild("QueueBlocksRequest", 3)
        q:FireServer({ { piston, true, false, false, char, true, false, true, false, true } })
    end)
    return ok
end

local function propSet(model, propName, value)
    local tool = getTool("PropertiesTool")
    if not tool then
        return false
    end
    local rf = tool:FindFirstChild("SetPropertieRF") or tool:FindFirstChildWhichIsA("RemoteFunction")
    if not rf then
        return false
    end
    return pcall(function()
        rf:InvokeServer(propName, { model }, value)
    end)
end

local function forceAnchor(models)
    local tool = getTool("PropertiesTool")
    if not tool then
        return 0
    end
    local rf = tool:FindFirstChild("SetPropertieRF") or tool:FindFirstChildWhichIsA("RemoteFunction")
    if not rf then
        return 0
    end
    local done = 0
    for i = 1, #models, 50 do
        local batch = {}
        for j = i, math.min(i + 49, #models) do
            batch[#batch + 1] = models[j]
        end
        pcall(function()
            rf:InvokeServer("Anchored", batch, "true")
        end)
        for _, m in ipairs(batch) do
            local pp = blockPPart(m)
            if pp then
                pcall(function()
                    pp.Anchored = true
                end)
            end
        end
        done = done + #batch
    end
    return done
end

local function placeBlock(name, zone, relCF, anchored, worldCF, secCF)
    local tool = getTool("BuildingTool")
    if not tool then
        warnOnce("noBT", "BuildingTool недоступен — ставка блоков невозможна")
        return false
    end
    local rf = tool:FindFirstChild("RF") or tool:FindFirstChildWhichIsA("RemoteFunction")
    if not rf then
        warnOnce("noBT_RF", "нет RF у BuildingTool — ставка блоков невозможна")
        return false
    end
    if TWO_PART[name] then
        return pcall(function()
            rf:InvokeServer(name, getBlockID(name), zone, nil, true, worldCF, secCF)
        end)
    end
    return pcall(function()
        rf:InvokeServer(name, getBlockID(name), zone, relCF, anchored and true or false, worldCF, false)
    end)
end

local function trowelMove(models, oldCF, newCF, op)
    local tool = getTool("TrowelTool")
    if not tool then
        return false
    end
    local rf = tool:FindFirstChild("OperationRF") or tool:FindFirstChildWhichIsA("RemoteFunction")
    if not rf then
        return false
    end
    return pcall(function()
        rf:InvokeServer(models, oldCF, newCF, op or "Move")
    end)
end

local function scaleBlock(model, newSize, cf)
    local tool = getTool("ScalingTool")
    if not tool then
        return false
    end
    local rf = tool:FindFirstChild("RF") or tool:FindFirstChildWhichIsA("RemoteFunction")
    if not rf then
        return false
    end
    return pcall(function()
        rf:InvokeServer(model, newSize, cf)
    end)
end

local function deleteBlock(model)
    local tool = getTool("DeleteTool")
    if not tool then
        return false
    end
    local rf = tool:FindFirstChild("RF") or tool:FindFirstChildWhichIsA("RemoteFunction")
    if not rf then
        return false
    end
    return pcall(function()
        rf:InvokeServer(model)
    end)
end

local DupeState = {
    helperPiston = nil,
    helperBase = nil,
    woodPart = nil,
    stackUp = Vector3.new(0, 1, 0),
    towerTop = 4.0,
    machineCount = 0,
    machinePlaced = 0,
    machineBlocks = {},
    allPairs = {},
    platform = nil,
    keeperConn = nil,
    oldPlayerCF = nil,
    oldCamCF = nil,
}

local function stopKeeper()
    if DupeState.keeperConn then
        pcall(function()
            DupeState.keeperConn:Disconnect()
        end)
        DupeState.keeperConn = nil
    end
end

local function startKeeper()
    if DupeState.keeperConn then
        return
    end
    DupeState.keeperConn = RunService.Heartbeat:Connect(function()
        local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
        local plat = DupeState.platform
        if plat and plat.Parent and hrp and hrp.Parent then
            local center = plat.Position + Vector3.new(0, 2.5, 0)
            if (hrp.Position - center).Magnitude > 2 or hrp.Position.Y < plat.Position.Y + 0.5 then
                hrp.AssemblyLinearVelocity = Vector3.zero
                hrp.AssemblyAngularVelocity = Vector3.zero
                hrp.CFrame = CFrame.new(center)
            end
        end
    end)
    trackConn(DupeState.keeperConn)
end

local function restorePlayer()
    stopKeeper()
    if DupeState.platform then
        pcall(function()
            DupeState.platform:Destroy()
        end)
        DupeState.platform = nil
    end
    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if hrp and DupeState.oldPlayerCF then
        pcall(function()
            hrp.Anchored = false
            hrp.AssemblyLinearVelocity = Vector3.zero
            hrp.CFrame = DupeState.oldPlayerCF + Vector3.new(0, 4, 0)
        end)
    end
    local cam = Workspace.CurrentCamera
    if cam then
        pcall(function()
            local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
            cam.CameraType = Enum.CameraType.Custom
            cam.CameraSubject = hum
            if DupeState.oldCamCF then
                cam.CFrame = DupeState.oldCamCF
            end
        end)
    end
end

local function spawnMachine(zone, zc)
    DupeState.machineCount = DupeState.machineCount + 1
    local zs = zone.Size
    local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
    DupeState.oldPlayerCF = DupeState.oldPlayerCF or (hrp and hrp.CFrame)
    local cam = Workspace.CurrentCamera
    DupeState.oldCamCF = DupeState.oldCamCF or (cam and cam.CFrame)
    local playerRel = hrp and zc:PointToObjectSpace(hrp.Position) or Vector3.new(0, 0, zs.Z * 0.4)
    local backSignZ = (playerRel.Z >= 0) and 1 or -1
    local backZ = backSignZ * (zs.Z / 2 - 5)
    local colX = Vector3.new(backSignZ, 0, 0)
    local colY = Vector3.new(0, 0, backSignZ)
    local colZ = Vector3.new(0, -1, 0)
    local pistonRel = CFrame.fromMatrix(Vector3.new(0, DUPE_HEIGHT, backZ), colX, colY, colZ)
    local pistonWorld = zc * pistonRel
    local folder = getBlocksFolder(LocalPlayer.Name)
    local beforeP = snapshot(folder)
    if not placeBlock("Piston", zone, pistonRel, true, pistonWorld) then
        return false
    end
    local t0 = os.clock()
    DupeState.helperPiston = nil
    while os.clock() - t0 < 1.5 do
        for _, b in ipairs(findNewBlocks(folder, beforeP)) do
            if b.Name == "Piston" then
                DupeState.helperPiston = b
            end
        end
        if DupeState.helperPiston then
            break
        end
        task.wait()
    end
    local piston = DupeState.helperPiston
    local pistonPart = piston and blockPPart(piston)
    if not piston or not pistonPart then
        warnOnce("noPistonSpawn", "Piston не появился после ставки — машина не собрана")
        return false
    end
    propSet(piston, "Piston length", "10.5")
    propSet(piston, "Piston speed", "600")
    local topPart = piston:FindFirstChild("TopPart") or piston:FindFirstChild("TopPart", true) or pistonPart
    if topPart and topPart ~= pistonPart then
        pcall(function()
            topPart.Anchored = false
            topPart.CanCollide = false
        end)
        propSet(piston, "Anchored", false)
        propSet(piston, "Collision", false)
    end
    pistonRetract(piston)
    task.wait(0.05)
    if not DupeState.platform or not DupeState.platform.Parent then
        local plat = Instance.new("Part")
        plat.Name = "DUPE_Platform"
        plat.Size = Vector3.new(14, 1, 14)
        plat.Anchored = true
        plat.Transparency = 0.6
        plat.Color = Color3.fromRGB(0, 170, 255)
        plat.CanCollide = true
        plat.Parent = Workspace
        DupeState.platform = plat
    end
    DupeState.platform.CFrame = CFrame.new(pistonPart.Position + Vector3.new(0, -1, 4))
    if hrp then
        pcall(function()
            hrp.Anchored = false
            hrp.AssemblyLinearVelocity = Vector3.zero
            hrp.AssemblyAngularVelocity = Vector3.zero
            hrp.CFrame = CFrame.new(pistonPart.Position + Vector3.new(0, 2.5, 4))
        end)
    end
    startKeeper()
    if cam and pistonPart then
        pcall(function()
            cam.CameraSubject = pistonPart
            local pp = pistonPart.Position
            cam.CFrame = CFrame.new(pp + Vector3.new(18, 10, 18), pp)
        end)
    end
    local topSizeX = (topPart and topPart.Size and topPart.Size.X) or 2
    local offset = topSizeX / 2 + 1
    local woodRel = CFrame.new(-offset, 0, 0)
    local beforeW = snapshot(folder)
    if not placeBlock("WoodBlock", topPart, woodRel, false, topPart.CFrame * woodRel) then
        return false
    end
    t0 = os.clock()
    DupeState.helperBase = nil
    while os.clock() - t0 < 1.5 do
        for _, b in ipairs(findNewBlocks(folder, beforeW)) do
            if b.Name == "WoodBlock" then
                DupeState.helperBase = b
            end
        end
        if DupeState.helperBase then
            break
        end
        task.wait()
    end
    local wood = DupeState.helperBase
    local woodPart = wood and blockPPart(wood)
    if not wood or not woodPart then
        warnOnce("noWood", "WoodBlock машины не найден — дюп невозможен")
        return false
    end
    DupeState.woodPart = woodPart
    local addHeight = 6
    local woodCF = woodPart.CFrame
    local upIn = woodCF:VectorToObjectSpace(Vector3.new(0, 1, 0))
    local absX, absY, absZ = math.abs(upIn.X), math.abs(upIn.Y), math.abs(upIn.Z)
    local newSize, newCF
    if absY >= absX and absY >= absZ then
        local s = (upIn.Y >= 0) and 1 or -1
        newSize = Vector3.new(2, 2 + addHeight, 2)
        newCF = woodCF * CFrame.new(0, s * addHeight / 2, 0)
        DupeState.stackUp = Vector3.new(0, s, 0)
    elseif absZ >= absX and absZ >= absY then
        local s = (upIn.Z >= 0) and 1 or -1
        newSize = Vector3.new(2, 2, 2 + addHeight)
        newCF = woodCF * CFrame.new(0, 0, s * addHeight / 2)
        DupeState.stackUp = Vector3.new(0, 0, s)
    else
        local s = (upIn.X >= 0) and 1 or -1
        newSize = Vector3.new(2 + addHeight, 2, 2)
        newCF = woodCF * CFrame.new(s * addHeight / 2, 0, 0)
        DupeState.stackUp = Vector3.new(s, 0, 0)
    end
    scaleBlock(wood, newSize, newCF)
    DupeState.towerTop = 4.0
    DupeState.machinePlaced = 0
    DupeState.machineBlocks = {}
    return true
end

local function finalizeMachine()
    local piston = DupeState.helperPiston
    if piston then
        pistonExtend(piston)
        task.wait(0.06)
    end
    local all = {}
    for _, m in ipairs(DupeState.machineBlocks) do
        all[#all + 1] = m
    end
    if #all > 0 then
        forceAnchor(all)
    end
    task.wait(0.05)
    if DupeState.helperBase then
        deleteBlock(DupeState.helperBase)
        DupeState.helperBase = nil
        DupeState.woodPart = nil
    end
    if piston then
        deleteBlock(piston)
        DupeState.helperPiston = nil
    end
    local t0 = os.clock()
    while os.clock() - t0 < 1 do
        if getRealBlockCount("Piston") >= 1 and getRealBlockCount("WoodBlock") >= 1 then
            break
        end
        task.wait(0.03)
    end
    DupeState.machinePlaced = 0
    DupeState.machineBlocks = {}
end

local function pistonDupe(ana)
    local zone = getMyZone()
    if not zone then
        setStatus("Ошибка: твоя зона не найдена")
        return false
    end
    local zc = zoneCFrame(zone)
    if getRealBlockCount("Piston") < 1 or getRealBlockCount("WoodBlock") < 1 then
        setStatus("Нужны Piston и WoodBlock (по 1 шт) — купи вручную")
        return false
    end
    DupeState.allPairs = {}
    for _, miss in ipairs(State.missing) do
        if State.stopFlag then
            break
        end
        if miss.have < 1 then
            setStatus(miss.name .. ": 0 шт — купи 1 вручную, дюпу нужно от чего размножаться")
            waitAlive(1)
        else
            local targets = {}
            for _, e in ipairs(ana.flat) do
                if e.name == miss.name and not e.preBlock then
                    targets[#targets + 1] = e
                end
            end
            if #targets == 0 then
                setStatus("Дюп " .. miss.name .. ": нечего копировать")
            else
                setStatus("Дюп " .. miss.name .. ": нужно " .. #targets)
                if not spawnMachine(zone, zc) then
                    for retry = 1, 3 do
                        if State.stopFlag then
                            break
                        end
                        waitAlive(0.15)
                        if spawnMachine(zone, zc) then
                            break
                        end
                    end
                end
                if not DupeState.helperPiston then
                    setStatus("Дюп: не удалось поставить машину (нужен Piston+WoodBlock)")
                    break
                end
                local placed, fails = 0, 0
                while placed < #targets and not State.stopFlag do
                    if DupeState.machinePlaced >= MACHINE_CAP or not DupeState.helperPiston then
                        finalizeMachine()
                        local ok = false
                        for retry = 1, 3 do
                            if spawnMachine(zone, zc) then
                                ok = true
                                break
                            end
                            waitAlive(0.1)
                        end
                        if not ok then
                            break
                        end
                    end
                    local have = getRealBlockCount(miss.name)
                    if have < 1 then
                        local t0 = os.clock()
                        while os.clock() - t0 < DUPE_WATCH do
                            have = getRealBlockCount(miss.name)
                            if have >= 1 then
                                break
                            end
                            task.wait()
                        end
                        if have < 1 then
                            break
                        end
                    end
                    local remainType = #targets - placed
                    local remainMachine = MACHINE_CAP - DupeState.machinePlaced
                    local batchSize = math.min(have, remainType, remainMachine)
                    local folder = getBlocksFolder(LocalPlayer.Name)
                    local before = snapshot(folder)
                    local blkH = 2
                    local top = DupeState.towerTop or 4
                    for k = 1, batchSize do
                        local off = top + blkH / 2 - 0.05
                        top = top + blkH - 0.05
                        local relCF = CFrame.new(DupeState.stackUp * off)
                        local wood = DupeState.woodPart
                        local woodCF = wood and wood.CFrame
                        if not woodCF then
                            warnOnce("noWoodCF", "нет woodCF — блоки на башню не ставятся")
                        end
                        if woodCF then
                            task.spawn(function()
                                pcall(function()
                                    local rf = getTool("BuildingTool")
                                    rf = rf and (rf:FindFirstChild("RF") or rf:FindFirstChildWhichIsA("RemoteFunction"))
                                    if rf then
                                        rf:InvokeServer(miss.name, getBlockID(miss.name), wood, relCF, false, woodCF * relCF, false)
                                    end
                                end)
                            end)
                        end
                    end
                    local got = {}
                    local t0 = os.clock()
                    while os.clock() - t0 < 1.5 do
                        for _, b in ipairs(folder:GetChildren()) do
                            if b.Name == miss.name and not before[b] then
                                local bp = blockPPart(b)
                                if bp then
                                    local isNew = true
                                    for _, g in ipairs(got) do
                                        if g == b then
                                            isNew = false
                                            break
                                        end
                                    end
                                    if isNew then
                                        got[#got + 1] = b
                                    end
                                end
                            end
                        end
                        if #got >= batchSize then
                            break
                        end
                        task.wait()
                    end
                    if #got > 0 then
                        fails = 0
                        for _, b in ipairs(got) do
                            placed = placed + 1
                            DupeState.machinePlaced = DupeState.machinePlaced + 1
                            DupeState.towerTop = (DupeState.towerTop or 4) + blkH - 0.05
                            DupeState.machineBlocks[#DupeState.machineBlocks + 1] = b
                            local entry = targets[placed]
                            if entry then
                                entry.preBlock = b
                                DupeState.allPairs[#DupeState.allPairs + 1] = { block = b, entry = entry }
                            end
                        end
                        pistonExtend(DupeState.helperPiston)
                        task.wait(0.1)
                        if DupeState.machinePlaced < MACHINE_CAP and placed < #targets then
                            pistonRetract(DupeState.helperPiston)
                            task.wait(0.1)
                        end
                        setStatus(string.format("Дюп %s: %d/%d", miss.name, placed, #targets))
                    else
                        fails = fails + 1
                        warnOnce("batchFail_" .. miss.name, "блоки " .. miss.name .. " не ставятся на башню (попытка " .. fails .. ")")
                        task.wait(0.4)
                        if fails >= 3 or getRealBlockCount(miss.name) == 0 then
                            break
                        end
                    end
                end
                finalizeMachine()
            end
        end
    end
    restorePlayer()
    setStatus("Дюп готов: " .. #DupeState.allPairs .. " блоков. Раскидываю по местам...")
    return true
end

local function placeDupedBlocks(ana)
    if #DupeState.allPairs == 0 then
        return 0
    end
    local toFreeze = {}
    for _, pair in ipairs(DupeState.allPairs) do
        toFreeze[#toFreeze + 1] = pair.block
    end
    for _, e in ipairs(ana.flat) do
        if e.preBlock then
            toFreeze[#toFreeze + 1] = e.preBlock
        end
    end
    forceAnchor(toFreeze)
    local moved = {}
    for j, pair in ipairs(DupeState.allPairs) do
        if State.stopFlag then
            break
        end
        local blk = pair.block
        local entry = pair.entry
        if blk and blk.Parent and entry then
            local curCF = blk:GetPivot()
            local targetCF = entry.worldCF
            local dist = (curCF.Position - targetCF.Position).Magnitude
            local angDiff = (curCF.LookVector - targetCF.LookVector).Magnitude
            if dist > 0.05 or angDiff > 0.02 then
                moved[#moved + 1] = blk
                task.spawn(function()
                    pcall(function()
                        trowelMove({ blk }, curCF, targetCF, "Move")
                    end)
                end)
                task.wait(0.015)
            end
        end
        if j % 50 == 0 or j == #DupeState.allPairs then
            setStatus("Раскидка: " .. j .. "/" .. #DupeState.allPairs)
        end
    end
    task.wait(0.35)
    for i = 1, #moved, 25 do
        local batch = {}
        for j = i, math.min(i + 24, #moved) do
            batch[#batch + 1] = moved[j]
        end
        if #batch > 0 then
            local pivot = batch[1]:GetPivot()
            task.spawn(function()
                pcall(function()
                    trowelMove(batch, pivot, pivot, "Rotate")
                end)
            end)
            task.wait(0.03)
        end
    end
    forceAnchor(toFreeze)
    setStatus("Раскидка готова")
    return #moved
end

local INF_SIZE_A = Vector3.new(251.79899597168, 1.1754999560161e-38, 298.99996948242)
local INF_SIZE_B = Vector3.new(298.99996948242, 1.1754999560161e-38, 251.79899597168)
local INF_Y = -3.0000000054978e38

local function infDupe(ana)
    local zone = getMyZone()
    if not zone then
        setStatus("Ошибка: твоя зона не найдена")
        return false
    end
    local zc = zoneCFrame(zone)
    local bt = getTool("BuildingTool")
    local btRF = bt and (bt:FindFirstChild("RF") or bt:FindFirstChildWhichIsA("RemoteFunction"))
    local st = getTool("ScalingTool")
    local stRF = st and (st:FindFirstChild("RF") or st:FindFirstChildWhichIsA("RemoteFunction"))
    if not btRF or not stRF then
        setStatus("INF дюп: нужны BuildingTool и ScalingTool")
        return false
    end
    local folder = getBlocksFolder(LocalPlayer.Name)
    if not folder then
        setStatus("INF дюп: не нашёл папку блоков")
        return false
    end
    local zonePos = zc.Position
    local infSize = INF_SIZE_A
    if math.abs(zc.LookVector.X) > 0.5 then
        infSize = INF_SIZE_B
    end
    local infCF = CFrame.new(zonePos.X, INF_Y, zonePos.Z)
    for _, miss in ipairs(State.missing) do
        if State.stopFlag then
            break
        end
        local targets = 0
        for _, e in ipairs(ana.flat) do
            if e.name == miss.name then
                targets = targets + 1
            end
        end
        local have = getRealBlockCount(miss.name)
        local missing = targets - have
        if missing <= 0 then
            setStatus(miss.name .. ": хватает (" .. have .. " шт)")
        else
            local scaleCalls = math.max(1, math.ceil(missing / 4) + 1)
            setStatus("INF " .. miss.name .. ": +" .. missing .. " (" .. scaleCalls .. " скейлов)")
            local got = 0
            for n = 1, scaleCalls do
                if State.stopFlag then
                    break
                end
                local before = snapshot(folder)
                pcall(function()
                    btRF:InvokeServer(miss.name, getBlockID(miss.name), zone, CFrame.new(0, INF_Y, 0), true)
                end)
                local dupBlock = nil
                local t0 = os.clock()
                while os.clock() - t0 < 2 and not dupBlock do
                    for _, b in ipairs(findNewBlocks(folder, before)) do
                        if b.Name == miss.name then
                            dupBlock = b
                            break
                        end
                    end
                    task.wait()
                end
                if not dupBlock then
                    warnOnce("infNoBlock_" .. miss.name, "INF: блок не заспавнился за миром")
                else
                    task.spawn(function()
                        pcall(function()
                            stRF:InvokeServer(dupBlock, infSize, infCF)
                        end)
                    end)
                    got = got + 1
                end
                task.wait(0.1)
                if n % 5 == 0 or n == scaleCalls then
                    setStatus("INF " .. miss.name .. ": скейл " .. n .. "/" .. scaleCalls .. ", есть " .. getRealBlockCount(miss.name))
                end
            end
            local t0 = os.clock()
            while os.clock() - t0 < 8 do
                if getRealBlockCount(miss.name) >= targets then
                    break
                end
                task.wait(0.2)
            end
            setStatus("INF " .. miss.name .. ": готово, есть " .. getRealBlockCount(miss.name) .. "/" .. targets .. " (скейлов " .. got .. ")")
        end
    end
    setStatus("INF дюп завершён. Жми НАЧАТЬ БИЛД")
    return true
end

local function clearMyZone(folder)
    if not folder then
        return 0
    end
    local list = {}
    for _, b in ipairs(folder:GetChildren()) do
        list[#list + 1] = b
    end
    for _, b in ipairs(list) do
        if State.stopFlag then
            break
        end
        pcall(function()
            deleteBlock(b)
        end)
        task.wait(0.02)
    end
    return #list
end

local function phasePlace(ana)
    local zone = getMyZone()
    if not zone then
        setStatus("Ошибка: зона не найдена")
        return false
    end
    local zc = zoneCFrame(zone)
    local folder = getBlocksFolder(LocalPlayer.Name)
    local placed = 0
    for i, e in ipairs(ana.flat) do
        if State.stopFlag then
            return false
        end
        if placed >= MAX_BLOCKS then
            setStatus("Лимит " .. MAX_BLOCKS .. " блоков достигнут")
            break
        end
        if e.preBlock and e.preBlock.Parent then
            placed = placed + 1
        else
            local rel = zc:ToObjectSpace(e.worldCF)
            local ok = placeBlock(e.name, zone, rel, true, e.worldCF)
            if ok then
                local before = snapshot(folder)
                local t0 = os.clock()
                local found = nil
                while os.clock() - t0 < 0.45 do
                    for _, b in ipairs(findNewBlocks(folder, before)) do
                        if b.Name == e.name and not found then
                            found = b
                        end
                    end
                    if found then
                        break
                    end
                    task.wait()
                end
                if found then
                    e.placedBlock = found
                end
                placed = placed + 1
            end
            task.wait(BLOCK_DELAY)
        end
        if i % 10 == 0 or i == #ana.flat then
            setStatus("Стройка: " .. i .. "/" .. #ana.flat)
        end
    end
    return true
end

local function phaseScale(ana)
    local done = 0
    for i, e in ipairs(ana.flat) do
        if State.stopFlag then
            return false
        end
        local model = e.preBlock and e.preBlock.Parent and e.preBlock or e.placedBlock
        if model and model.Parent then
            local pp = blockPPart(model)
            if pp then
                local d = (pp.Size - e.size).Magnitude
                if d > 0.05 then
                    scaleBlock(model, e.size, e.worldCF)
                    done = done + 1
                    task.wait(0.03)
                end
            end
        end
        if i % 25 == 0 then
            setStatus("Масштаб: " .. i .. "/" .. #ana.flat)
        end
    end
    setStatus("Масштаб: применено " .. done)
    return true
end

local function phasePaint(ana)
    local pairsList = {}
    for _, e in ipairs(ana.flat) do
        local model = e.preBlock and e.preBlock.Parent and e.preBlock or e.placedBlock
        if model and model.Parent then
            local pp = blockPPart(model)
            if pp and (pp.Color - e.color).Magnitude > 0.01 then
                pairsList[#pairsList + 1] = { model, e.color }
            end
        end
    end
    if #pairsList == 0 then
        setStatus("Краска: все цвета совпадают")
        return true
    end
    local tool = getTool("PaintingTool")
    if not tool then
        setStatus("Нет PaintingTool")
        return false
    end
    local rf = tool:FindFirstChild("RF") or tool:FindFirstChildWhichIsA("RemoteFunction")
    if not rf then
        return false
    end
    for i = 1, #pairsList, PAINT_BATCH do
        if State.stopFlag then
            return false
        end
        local batch = {}
        for j = i, math.min(i + PAINT_BATCH - 1, #pairsList) do
            batch[#batch + 1] = pairsList[j]
        end
        pcall(function()
            rf:InvokeServer(batch)
        end)
        setStatus("Краска: " .. math.min(i + PAINT_BATCH - 1, #pairsList) .. "/" .. #pairsList)
        task.wait(0.1)
    end
    return true
end

local function modelOf(e)
    return e.preBlock and e.preBlock.Parent and e.preBlock or e.placedBlock
end

local function phaseProps(ana)
    local tool = getTool("PropertiesTool")
    if not tool then
        setStatus("Нет PropertiesTool")
        return false
    end
    local rf = tool:FindFirstChild("SetPropertieRF") or tool:FindFirstChildWhichIsA("RemoteFunction")
    if not rf then
        return false
    end
    local transpGroups = {}
    for _, e in ipairs(ana.flat) do
        if e.transparency > 0.01 then
            local model = modelOf(e)
            if model and model.Parent then
                local pp = blockPPart(model)
                if pp and math.abs(pp.Transparency - e.transparency) > 0.01 then
                    local key = tostring(math.floor(e.transparency * 100 + 0.5))
                    transpGroups[key] = transpGroups[key] or {}
                    table.insert(transpGroups[key], model)
                end
            end
        end
    end
    for key, list in pairs(transpGroups) do
        for i = 1, #list, TRANSP_BATCH do
            if State.stopFlag then
                return false
            end
            local batch = {}
            for j = i, math.min(i + TRANSP_BATCH - 1, #list) do
                batch[#batch + 1] = list[j]
            end
            pcall(function()
                rf:InvokeServer("Transparency", batch, key)
            end)
            task.wait(0.05)
        end
    end
    local ccOff, ccOn = {}, {}
    for _, e in ipairs(ana.flat) do
        local model = modelOf(e)
        if model and model.Parent then
            local pp = blockPPart(model)
            if pp and pp.CanCollide ~= e.cancollide then
                if e.cancollide then
                    ccOn[#ccOn + 1] = model
                else
                    ccOff[#ccOff + 1] = model
                end
            end
        end
    end
    for _, list in ipairs({ ccOff, ccOn }) do
        for i = 1, #list, COLLISION_BATCH do
            if State.stopFlag then
                return false
            end
            local batch = {}
            for j = i, math.min(i + COLLISION_BATCH - 1, #list) do
                batch[#batch + 1] = list[j]
            end
            pcall(function()
                rf:InvokeServer("Collision", batch)
            end)
            task.wait(0.05)
        end
    end
    local unanchorList = {}
    for _, e in ipairs(ana.flat) do
        local model = modelOf(e)
        if model and model.Parent and not e.anchored then
            unanchorList[#unanchorList + 1] = model
        end
    end
    for i = 1, #unanchorList, 50 do
        local batch = {}
        for j = i, math.min(i + 49, #unanchorList) do
            batch[#batch + 1] = unanchorList[j]
        end
        pcall(function()
            rf:InvokeServer("Anchored", batch, "false")
        end)
        for _, m in ipairs(batch) do
            local pp = blockPPart(m)
            if pp then
                pcall(function()
                    pp.Anchored = false
                end)
            end
        end
        task.wait(0.05)
    end
    local propCalls = 0
    for _, e in ipairs(ana.flat) do
        if State.stopFlag then
            return false
        end
        local model = modelOf(e)
        if model and model.Parent then
            local pp = blockPPart(model)
            if pp then
                if e.castShadow == false and pp.CastShadow then
                    propSet(model, "CastShadow", false)
                    propCalls = propCalls + 1
                end
                if e.density then
                    local cur = pp.CustomPhysicalProperties and pp.CustomPhysicalProperties.Density
                    if cur and math.abs(cur - e.density) > 0.001 then
                        propSet(model, "Density", tostring(e.density))
                        propCalls = propCalls + 1
                    end
                end
                for k, v in pairs(e.attrs) do
                    local remoteName = NUM_PROP_REMOTE[k] or k
                    local ok = pcall(function()
                        rf:InvokeServer(remoteName, { model }, tostring(v))
                    end)
                    if ok then
                        propCalls = propCalls + 1
                    end
                end
            end
        end
    end
    setStatus("Свойства: " .. propCalls .. " вызовов")
    return true
end

local function findPortsOn(model, action)
    local ports = {}
    for _, d in ipairs(model:GetDescendants()) do
        if d.Name == ("Bind" .. tostring(action)) or (d:IsA("StringValue") and d.Name == "ActionName" and d.Value == action) then
            ports[#ports + 1] = d
        end
    end
    if #ports == 0 then
        ports[1] = model
    end
    return ports
end

local function phaseBinds(ana)
    if #ana.binds == 0 then
        setStatus("Механизмы: связей нет")
        return true
    end
    local tool = getTool("BindTool")
    if not tool then
        setStatus("Нет BindTool")
        return false
    end
    local rf = tool:FindFirstChild("RF") or tool:FindFirstChildWhichIsA("RemoteFunction")
    if not rf then
        return false
    end
    local done = 0
    for _, bind in ipairs(ana.binds) do
        if State.stopFlag then
            return false
        end
        local myController = bind.controller.placedBlock or bind.controller.preBlock
        if myController and myController.Parent then
            local acts, keys = {}, {}
            local keyed = false
            for action, ports in pairs(bind.actions) do
                local myPorts = {}
                for _, p in ipairs(ports) do
                    local targetEntry = nil
                    for _, e in ipairs(ana.flat) do
                        if e.model == p.target then
                            targetEntry = e
                            break
                        end
                    end
                    local targetModel = targetEntry and modelOf(targetEntry)
                    if targetModel and targetModel.Parent then
                        for _, mp in ipairs(findPortsOn(targetModel, action)) do
                            myPorts[#myPorts + 1] = mp
                        end
                    end
                end
                if #myPorts > 0 then
                    acts[action] = myPorts
                    if bind.keys[action] then
                        keys[action] = bind.keys[action]
                        keyed = true
                    end
                end
            end
            local hasActs = false
            for _ in pairs(acts) do
                hasActs = true
            end
            if hasActs then
                local ok
                if keyed then
                    ok = pcall(function()
                        rf:InvokeServer(acts, { myController }, keys, false, bind.isSeat)
                    end)
                else
                    ok = pcall(function()
                        rf:InvokeServer(acts, { myController }, {}, false, false)
                    end)
                end
                if ok then
                    done = done + 1
                end
            end
        end
    end
    setStatus("Механизмы: связано " .. done .. "/" .. #ana.binds)
    return true
end

local function new(class, props, parent)
    local ok, inst = pcall(function()
        local i = Instance.new(class)
        for k, v in pairs(props) do
            i[k] = v
        end
        i.Parent = parent
        return i
    end)
    if ok then
        return inst
    end
    return nil
end

local function corner(r, parent)
    new("UICorner", { CornerRadius = UDim.new(0, r) }, parent)
end

local gui = new("ScreenGui", {
    Name = "BABFT_DUPE_GUI",
    ResetOnSpawn = false,
    IgnoreGuiInset = true,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, (gethui and gethui()) or game:GetService("CoreGui"))
State.gui = gui

local function dragify(frame, holder)
    local dragging = false
    holder.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
        end
    end)
    UserInput.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)
    UserInput.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local vp = gui.AbsoluteSize
            local inset = GuiService:GetGuiInset().Y
            local nx = math.clamp(frame.AbsolutePosition.X + input.Delta.X, 0, math.max(0, vp.X - frame.AbsoluteSize.X))
            local ny = math.clamp(frame.AbsolutePosition.Y + input.Delta.Y, inset, math.max(0, vp.Y - frame.AbsoluteSize.Y))
            frame.Position = UDim2.new(0, nx, 0, ny)
        end
    end)
end

local btnSize = 46
local openBtn = new("TextButton", {
    Name = "OpenBtn",
    Size = UDim2.new(0, btnSize, 0, btnSize),
    Position = UDim2.new(0, 8, 0.5, -btnSize / 2),
    BackgroundColor3 = Color3.fromRGB(10, 10, 10),
    Text = "🌊",
    TextColor3 = THEME.Accent,
    Font = THEME.FontBold,
    TextSize = 20,
    AutoButtonColor = true,
    ZIndex = 5,
}, gui)
corner(8, openBtn)
new("UIStroke", { Color = THEME.AccentDim, Thickness = 2 }, openBtn)
new("UIGradient", {
    Color = ColorSequence.new(Color3.fromRGB(72, 52, 160), Color3.fromRGB(28, 26, 48)),
    Rotation = 90,
}, openBtn)
dragify(openBtn, openBtn)

local win = new("Frame", {
    Name = "MainWindow",
    Size = UDim2.new(0, 340, 0, 460),
    Position = UDim2.new(0.5, -170, 0.5, -230),
    BackgroundColor3 = THEME.Bg,
    Visible = false,
    ClipsDescendants = true,
    ZIndex = 2,
}, gui)
corner(10, win)
new("UIStroke", { Color = THEME.CardLine, Thickness = 1 }, win)
dragify(win, win)
openBtn.MouseButton1Click:Connect(function()
    win.Visible = not win.Visible
end)

local topBar = new("Frame", {
    Size = UDim2.new(1, 0, 0, 34),
    BackgroundColor3 = THEME.Main,
    ZIndex = 3,
}, win)
corner(10, topBar)
new("Frame", {
    Size = UDim2.new(1, 0, 0, 10),
    Position = UDim2.new(0, 0, 1, -10),
    BackgroundColor3 = THEME.Main,
    BorderSizePixel = 0,
    ZIndex = 3,
}, topBar)
new("TextLabel", {
    Size = UDim2.new(1, -70, 1, 0),
    Position = UDim2.new(0, 12, 0, 0),
    BackgroundTransparency = 1,
    Text = "BABFT DUPE + BUILD",
    TextColor3 = THEME.Accent,
    Font = THEME.FontBold,
    TextSize = 13,
    TextXAlignment = Enum.TextXAlignment.Left,
    ZIndex = 4,
}, topBar)
local minBtn = new("TextButton", {
    Size = UDim2.new(0, 26, 0, 26),
    Position = UDim2.new(1, -32, 0, 4),
    BackgroundColor3 = THEME.Card,
    Text = "—",
    TextColor3 = THEME.Text,
    Font = THEME.FontBold,
    TextSize = 14,
    ZIndex = 4,
}, topBar)
corner(6, minBtn)
minBtn.MouseButton1Click:Connect(function()
    win.Visible = false
end)

local body = new("Frame", {
    Size = UDim2.new(1, -16, 1, -56),
    Position = UDim2.new(0, 8, 0, 42),
    BackgroundTransparency = 1,
    ZIndex = 3,
}, win)

local selFrame = new("Frame", {
    Size = UDim2.new(1, 0, 0, 34),
    BackgroundColor3 = THEME.Card,
    ZIndex = 4,
}, body)
corner(8, selFrame)
local selectedPlr = nil
local selBtn = new("TextButton", {
    Size = UDim2.new(1, -12, 1, -8),
    Position = UDim2.new(0, 6, 0, 4),
    BackgroundTransparency = 1,
    Text = "Выбери игрока...",
    TextColor3 = THEME.Dim,
    Font = THEME.Font,
    TextSize = 12,
    TextXAlignment = Enum.TextXAlignment.Left,
    ZIndex = 5,
}, selFrame)
local dropList = new("ScrollingFrame", {
    Size = UDim2.new(1, 0, 0, 0),
    Position = UDim2.new(0, 0, 0, 36),
    BackgroundColor3 = THEME.Card,
    BorderSizePixel = 0,
    ScrollBarThickness = 3,
    ScrollBarImageColor3 = THEME.Accent,
    CanvasSize = UDim2.new(0, 0, 0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
    Visible = false,
    ZIndex = 6,
}, selFrame)
corner(8, dropList)
local dropOpen = false
local function refreshDrop()
    for _, c in ipairs(dropList:GetChildren()) do
        if c:IsA("TextButton") then
            c:Destroy()
        end
    end
    local players = Players:GetPlayers()
    for _, p in ipairs(players) do
        if p ~= LocalPlayer then
            local row = new("TextButton", {
                Size = UDim2.new(1, -6, 0, 26),
                BackgroundColor3 = THEME.Main,
                Text = "     " .. p.Name,
                TextColor3 = THEME.Text,
                Font = THEME.Font,
                TextSize = 12,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 7,
                LayoutOrder = #dropList:GetChildren(),
            }, dropList)
            corner(6, row)
            new("Frame", {
                Size = UDim2.new(0, 8, 0, 8),
                Position = UDim2.new(0, 8, 0.5, -4),
                BackgroundColor3 = p.TeamColor.Color,
                BorderSizePixel = 0,
                ZIndex = 8,
            }, row)
            row.MouseButton1Click:Connect(function()
                selectedPlr = p
                selBtn.Text = p.Name
                selBtn.TextColor3 = THEME.Text
                dropList.Visible = false
                dropOpen = false
                selFrame.Size = UDim2.new(1, 0, 0, 34)
            end)
        end
    end
end
selBtn.MouseButton1Click:Connect(function()
    dropOpen = not dropOpen
    if dropOpen then
        refreshDrop()
        local rows = #Players:GetPlayers() - 1
        local h = math.min(rows * 28 + 6, 120)
        dropList.Visible = true
        dropList.Size = UDim2.new(1, 0, 0, h)
        selFrame.Size = UDim2.new(1, 0, 0, 34 + h + 4)
    else
        dropList.Visible = false
        selFrame.Size = UDim2.new(1, 0, 0, 34)
    end
end)
trackConn(Players.PlayerAdded:Connect(function()
    if dropOpen then
        refreshDrop()
    end
end))
trackConn(Players.PlayerRemoving:Connect(function(p)
    if selectedPlr == p then
        selectedPlr = nil
        selBtn.Text = "Выбери игрока..."
        selBtn.TextColor3 = THEME.Dim
    end
end))

local statLbl = new("TextLabel", {
    Size = UDim2.new(1, 0, 0, 44),
    Position = UDim2.new(0, 0, 0, 40),
    BackgroundColor3 = THEME.Card,
    Text = "Нажми АНАЛИЗ, выбрав игрока",
    TextColor3 = THEME.Dim,
    Font = THEME.Font,
    TextSize = 11,
    TextWrapped = true,
    ZIndex = 4,
}, body)
corner(8, statLbl)

local missList = new("ScrollingFrame", {
    Size = UDim2.new(1, 0, 1, -236),
    Position = UDim2.new(0, 0, 0, 190),
    BackgroundColor3 = THEME.Main,
    BorderSizePixel = 0,
    ScrollBarThickness = 3,
    ScrollBarImageColor3 = THEME.Accent,
    CanvasSize = UDim2.new(0, 0, 0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
    ZIndex = 4,
}, body)
corner(8, missList)
new("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }, missList)

local function rebuildMissing()
    for _, c in ipairs(missList:GetChildren()) do
        if c:IsA("TextButton") then
            c:Destroy()
        end
    end
    if #State.missing == 0 then
        new("TextLabel", {
            Size = UDim2.new(1, -6, 0, 24),
            BackgroundTransparency = 1,
            Text = "Всё хватает или анализ не сделан",
            TextColor3 = THEME.Dim,
            Font = THEME.Font,
            TextSize = 11,
            ZIndex = 5,
        }, missList)
    end
    for i, m in ipairs(State.missing) do
        local row = new("TextButton", {
            Size = UDim2.new(1, -6, 0, 24),
            BackgroundColor3 = THEME.Card,
            Text = "",
            ZIndex = 5,
            LayoutOrder = i,
        }, missList)
        corner(6, row)
        new("TextLabel", {
            Size = UDim2.new(0.55, 0, 1, 0),
            Position = UDim2.new(0, 8, 0, 0),
            BackgroundTransparency = 1,
            Text = m.name .. (m.have == 0 and "  (купи 1!)" or ""),
            TextColor3 = m.have == 0 and THEME.Bad or THEME.Text,
            Font = THEME.Font,
            TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 6,
        }, row)
        new("TextLabel", {
            Size = UDim2.new(0.4, -8, 1, 0),
            Position = UDim2.new(0.55, 0, 0, 0),
            BackgroundTransparency = 1,
            Text = m.have .. " / " .. m.need .. "  (-" .. m.missing .. ")",
            TextColor3 = THEME.Accent,
            Font = THEME.Font,
            TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Right,
            ZIndex = 6,
        }, row)
    end
end

local function mkBtn(text, color, yPos)
    local b = new("TextButton", {
        Size = UDim2.new(0.5, -4, 0, 30),
        Position = UDim2.new(0, 0, 0, yPos),
        BackgroundColor3 = color,
        Text = text,
        TextColor3 = THEME.Text,
        Font = THEME.FontBold,
        TextSize = 12,
        ZIndex = 4,
    }, body)
    corner(8, b)
    return b
end

local analyzeBtn = mkBtn("АНАЛИЗ", THEME.CardLine, 86)
analyzeBtn.Position = UDim2.new(0, 0, 0, 86)
local dupeBtn = mkBtn("ДЮП ПОРШНЯМИ", THEME.AccentDim, 86)
dupeBtn.Position = UDim2.new(0.5, 4, 0, 86)
local buildBtn = mkBtn("НАЧАТЬ БИЛД", THEME.AccentDim, 120)
local clearBtn = mkBtn("ОЧИСТИТЬ ЗОНУ", THEME.CardLine, 120)
clearBtn.Position = UDim2.new(0.5, 4, 0, 120)
local stopBtn = mkBtn("СТОП", THEME.Bad, 154)
local infBtn = mkBtn("INF ДЮП", THEME.AccentDim, 154)
infBtn.Position = UDim2.new(0.5, 4, 0, 154)

local statusLbl = new("TextLabel", {
    Size = UDim2.new(1, 0, 0, 34),
    Position = UDim2.new(0, 0, 1, -40),
    BackgroundColor3 = THEME.Card,
    Text = "Готов",
    TextColor3 = THEME.Text,
    Font = THEME.Font,
    TextSize = 11,
    TextWrapped = true,
    ClipsDescendants = true,
    ZIndex = 4,
}, win)
corner(8, statusLbl)
State.statusCb = function(text)
    statusLbl.Text = text
end

local function setBusy(v)
    State.busy = v
    analyzeBtn.AutoButtonColor = not v
    dupeBtn.AutoButtonColor = not v
    buildBtn.AutoButtonColor = not v
    infBtn.AutoButtonColor = not v
end

local function runAsync(fn)
    task.spawn(function()
        setBusy(true)
        State.stopFlag = false
        local ok, err = pcall(fn)
        if not ok then
            setStatus("Ошибка: " .. tostring(err))
        end
        setBusy(false)
    end)
end

analyzeBtn.MouseButton1Click:Connect(function()
    if State.busy then
        return
    end
    if not selectedPlr or not selectedPlr.Parent then
        setStatus("Сначала выбери игрока!")
        return
    end
    runAsync(function()
        setStatus("Анализирую " .. selectedPlr.Name .. "...")
        local ana = readBuild(selectedPlr)
        if not ana or #ana.flat == 0 then
            setStatus("У игрока нет блоков или зона пуста")
            State.analysis = nil
            State.missing = {}
            rebuildMissing()
            statLbl.Text = "Нет данных"
            return
        end
        State.analysis = ana
        State.missing = computeMissing(ana)
        rebuildMissing()
        statLbl.Text = selectedPlr.Name .. "  |  Блоков: " .. #ana.flat
            .. "  |  Типов: " .. (function()
                local n = 0
                for _ in pairs(ana.counts) do
                    n = n + 1
                end
                return n
            end)()
            .. "  |  Механизмов: " .. ana.mechCount .. "  |  Размер: " .. ana.sizeText
        setStatus("Анализ готов: " .. #ana.flat .. " блоков, не хватает типов: " .. #State.missing)
    end)
end)

dupeBtn.MouseButton1Click:Connect(function()
    if State.busy then
        return
    end
    if not State.analysis then
        setStatus("Сначала сделай АНАЛИЗ")
        return
    end
    runAsync(function()
        local ok = pistonDupe(State.analysis)
        if ok then
            placeDupedBlocks(State.analysis)
        end
    end)
end)

buildBtn.MouseButton1Click:Connect(function()
    if State.busy then
        return
    end
    if not State.analysis then
        setStatus("Сначала сделай АНАЛИЗ")
        return
    end
    runAsync(function()
        local ana = State.analysis
        setStatus("Фаза: размещение")
        if not phasePlace(ana) then
            return
        end
        setStatus("Фаза: масштаб")
        phaseScale(ana)
        setStatus("Фаза: краска")
        phasePaint(ana)
        setStatus("Фаза: свойства")
        phaseProps(ana)
        setStatus("Фаза: механизмы")
        phaseBinds(ana)
        setStatus("БИЛД ГОТОВ!")
    end)
end)

infBtn.MouseButton1Click:Connect(function()
    if State.busy then
        return
    end
    if not State.analysis then
        setStatus("Сначала сделай АНАЛИЗ")
        return
    end
    runAsync(function()
        infDupe(State.analysis)
    end)
end)

clearBtn.MouseButton1Click:Connect(function()
    if State.busy then
        return
    end
    runAsync(function()
        local n = clearMyZone(getBlocksFolder(LocalPlayer.Name))
        setStatus("Удалено блоков: " .. n)
    end)
end)

stopBtn.MouseButton1Click:Connect(function()
    State.stopFlag = true
    setStatus("СТОП: останавливаю...")
end)

local antiAFK
antiAFK = LocalPlayer.Idled:Connect(function()
    pcall(function()
        local vu = game:GetService("VirtualUser")
        vu:CaptureController()
        vu:ClickButton2(Vector2.new())
    end)
end)
trackConn(antiAFK)

getgenv().BABFT_DUPE_UNLOAD = function()
    State.stopFlag = true
    for _, c in ipairs(State.conns) do
        pcall(function()
            c:Disconnect()
        end)
    end
    State.conns = {}
    restorePlayer()
    if State.gui then
        pcall(function()
            State.gui:Destroy()
        end)
    end
    getgenv().BABFT_DUPE_UNLOAD = nil
end

setStatus("[DUPE] Скрипт загружен " .. os.date("%H:%M:%S"))