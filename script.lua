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
    local byName = nil
    for _, child in ipairs(Workspace:GetChildren()) do
        local tc = child:FindFirstChild("TeamColor")
        if tc then
            local ok, val = pcall(function() return tc.Value end)
            if ok and val == LocalPlayer.TeamColor then
                return child
            end
        end
        if child.Name == (LocalPlayer.TeamColor.Name .. "Zone") then
            byName = child
        end
    end
    return byName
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
local function repickTool(t)
    local char = LocalPlayer.Character
    if not char or not t then return false end
    if t.Parent == char then return true end
    if t.Parent == RS_BUILDING_PARTS then return false end
    local backpack = LocalPlayer:FindFirstChild("Backpack")
    if not backpack then return false end
    local ok = false
    pcall(function()
        t.Parent = backpack
        task.wait()
        t.Parent = char
        ok = true
    end)
    local t0 = os.clock()
    while os.clock() - t0 < 0.5 do
        if t.Parent == char then return true end
        task.wait(0.03)
    end
    return t.Parent == char
end

local function getTool(name)
    local t = findToolAnywhere(name)
    if not t then
        warnOnce("noTool_" .. name, "инструмент не найден: " .. name)
        return nil
    end
    local char = LocalPlayer.Character
    if char and t.Parent ~= char then
        if not repickTool(t) then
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
    end
    return t
end

local function toolRF(tool, rfName)
    if not tool then return nil end
    return tool:FindFirstChild(rfName or "RF") or tool:FindFirstChildWhichIsA("RemoteFunction")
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

local function placeBlock(name, zone, relCF, anchored, worldCF, secCF, rfHint)
    local rf = rfHint
    if not rf then
        local tool = getTool("BuildingTool")
        if not tool then
            warnOnce("noBT", "BuildingTool недоступен — ставка блоков невозможна")
            return false
        end
        rf = toolRF(tool)
        if not rf then
            warnOnce("noBT_RF", "нет RF у BuildingTool — ставка блоков невозможна")
            return false
        end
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
    local okZ, zs = pcall(function() return zone.Size end)
    if not okZ or not zs or zs.Z == 0 then
        local okB, bcf, bsz = pcall(function() return zone:GetBoundingBox() end)
        zs = (okB and bsz) or Vector3.new(120, 12, 120)
    end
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
                            local towerRF = DupeState.buildRF
                            if not towerRF or not towerRF.Parent then
                                local bt = getTool("BuildingTool")
                                towerRF = toolRF(bt)
                                DupeState.buildRF = towerRF
                            end
                            if towerRF then
                                task.spawn(function()
                                    pcall(function()
                                        towerRF:InvokeServer(miss.name, getBlockID(miss.name), wood, relCF, false, woodCF * relCF, false)
                                    end)
                                end)
                            end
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
            local found = nil
            for attempt = 1, 2 do
                local tool = getTool("BuildingTool")
                local rf = toolRF(tool)
                if not rf then
                    break
                end
                local before = snapshot(folder)
                local ok = placeBlock(e.name, zone, rel, true, e.worldCF, nil, rf)
                if ok then
                    local t0 = os.clock()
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
                end
                if found then
                    break
                end
            end
            if found then
                e.placedBlock = found
            end
            placed = placed + 1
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
        local ctrlEntry = nil
        for _, e in ipairs(ana.flat) do
            if e.model == bind.controller then
                ctrlEntry = e
                break
            end
        end
        local myController = ctrlEntry and modelOf(ctrlEntry)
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

local function getScreenSize()
    local s = Vector2.new(1280, 720)
    pcall(function()
        local vp = Workspace.CurrentCamera and Workspace.CurrentCamera.ViewportSize
        if vp then s = Vector2.new(vp.X, vp.Y) end
    end)
    return s
end

local function dragify(frame, holder)
    holder = holder or frame
    local dragging = false
    local moved = false
    local accX, accY = 0, 0
    holder.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            moved = false
            accX, accY = 0, 0
        end
    end)
    UserInput.InputChanged:Connect(function(input)
        if not dragging then return end
        if input.UserInputType ~= Enum.UserInputType.MouseMovement and input.UserInputType ~= Enum.UserInputType.Touch then return end
        accX = accX + input.Delta.X
        accY = accY + input.Delta.Y
        if math.abs(accX) + math.abs(accY) > 8 then moved = true end
        local vp = gui.AbsoluteSize
        if vp.X < 2 or vp.Y < 2 then vp = getScreenSize() end
        local inset = 0
        pcall(function() inset = GuiService:GetGuiInset().Y end)
        local nx = math.clamp(frame.AbsolutePosition.X + input.Delta.X, 0, math.max(0, vp.X - frame.AbsoluteSize.X))
        local ny = math.clamp(frame.AbsolutePosition.Y + input.Delta.Y, inset, math.max(0, vp.Y - frame.AbsoluteSize.Y))
        frame.Position = UDim2.new(0, nx, 0, ny)
    end)
    UserInput.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)
    return { moved = function() return moved end }
end

local openBtn = new("TextButton", {
    Name = "OpenBtn",
    Size = UDim2.new(0, 44, 0, 44),
    Position = UDim2.new(0, 12, 0.35, 0),
    BackgroundColor3 = Color3.fromRGB(12, 12, 14),
    Text = "🌊",
    TextColor3 = THEME.Accent,
    Font = THEME.FontBold,
    TextSize = 20,
    AutoButtonColor = true,
    ZIndex = 5,
}, gui)
corner(10, openBtn)
new("UIStroke", { Color = THEME.Accent, Transparency = 0.25, Thickness = 1.5 }, openBtn)
new("UIGradient", {
    Color = ColorSequence.new(Color3.fromRGB(214, 128, 28), Color3.fromRGB(60, 34, 8)),
    Rotation = 90,
}, openBtn)
local openDrag = dragify(openBtn, openBtn)

local scr0 = getScreenSize()
local WIN_W = math.min(560, math.floor(scr0.X * 0.94))
local WIN_H = math.min(540, math.floor(scr0.Y * 0.85))
if WIN_W < 320 then WIN_W = 320 end
if WIN_H < 340 then WIN_H = 340 end

local win = new("Frame", {
    Name = "MainWindow",
    Size = UDim2.new(0, WIN_W, 0, WIN_H),
    Position = UDim2.new(0.5, -WIN_W / 2, 0.5, -WIN_H / 2),
    BackgroundColor3 = Color3.fromRGB(10, 10, 12),
    BorderSizePixel = 0,
    ClipsDescendants = true,
    Active = true,
    Visible = true,
    ZIndex = 2,
}, gui)
corner(12, win)
new("UIStroke", { Color = THEME.Accent, Transparency = 0.2, Thickness = 1.5 }, win)

local topBar = new("Frame", {
    Size = UDim2.new(1, 0, 0, 36),
    BackgroundColor3 = Color3.fromRGB(18, 18, 20),
    BorderSizePixel = 0,
    ZIndex = 3,
}, win)
corner(12, topBar)
new("Frame", {
    Size = UDim2.new(1, 0, 0, 12),
    Position = UDim2.new(0, 0, 1, -12),
    BackgroundColor3 = Color3.fromRGB(18, 18, 20),
    BorderSizePixel = 0,
    ZIndex = 3,
}, topBar)
new("Frame", {
    Size = UDim2.new(1, -20, 0, 2),
    Position = UDim2.new(0, 10, 1, -3),
    BackgroundColor3 = THEME.Accent,
    BackgroundTransparency = 0.35,
    BorderSizePixel = 0,
    ZIndex = 4,
}, topBar)
new("TextLabel", {
    Size = UDim2.new(0, 22, 1, 0),
    Position = UDim2.new(0, 10, 0, 0),
    BackgroundTransparency = 1,
    Text = "🌊",
    TextSize = 15,
    TextColor3 = THEME.Text,
    Font = THEME.FontBold,
    TextXAlignment = Enum.TextXAlignment.Left,
    ZIndex = 4,
}, topBar)
new("TextLabel", {
    Size = UDim2.new(1, -230, 1, 0),
    Position = UDim2.new(0, 34, 0, 0),
    BackgroundTransparency = 1,
    Text = "BABFT DUPE + BUILD",
    TextColor3 = THEME.Accent,
    Font = THEME.FontBold,
    TextSize = 13,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
    ZIndex = 4,
}, topBar)
local goldLbl = new("TextLabel", {
    Size = UDim2.new(0, 90, 1, 0),
    Position = UDim2.new(1, -140, 0, 0),
    BackgroundTransparency = 1,
    Text = "💰 -",
    TextColor3 = Color3.fromRGB(255, 200, 70),
    Font = THEME.FontBold,
    TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Right,
    ZIndex = 4,
}, topBar)
local minBtn = new("TextButton", {
    Size = UDim2.new(0, 26, 0, 24),
    Position = UDim2.new(1, -54, 0, 6),
    BackgroundColor3 = THEME.CardLine,
    Text = "—",
    TextColor3 = THEME.Text,
    Font = THEME.FontBold,
    TextSize = 13,
    ZIndex = 4,
}, topBar)
corner(7, minBtn)
local closeBtn = new("TextButton", {
    Size = UDim2.new(0, 26, 0, 24),
    Position = UDim2.new(1, -30, 0, 6),
    BackgroundColor3 = THEME.Bad,
    Text = "X",
    TextColor3 = THEME.Text,
    Font = THEME.FontBold,
    TextSize = 12,
    ZIndex = 4,
}, topBar)
corner(7, closeBtn)
closeBtn.MouseButton1Click:Connect(function()
    win.Visible = false
end)
dragify(win, topBar)

trackConn(UserInput.InputBegan:Connect(function(input, gp)
    if not gp and input.KeyCode == Enum.KeyCode.RightShift then
        win.Visible = not win.Visible
    end
end))

openBtn.MouseButton1Click:Connect(function()
    if openDrag.moved() then return end
    win.Visible = not win.Visible
end)

local sidebar = new("Frame", {
    Size = UDim2.new(0, 76, 1, -36),
    Position = UDim2.new(0, 0, 0, 36),
    BackgroundTransparency = 1,
    ZIndex = 3,
}, win)
new("Frame", {
    Size = UDim2.new(0, 1, 1, -20),
    Position = UDim2.new(0, 78, 0, 10),
    BackgroundColor3 = THEME.Accent,
    BackgroundTransparency = 0.55,
    BorderSizePixel = 0,
    ZIndex = 3,
}, win)
new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center }, sidebar)
new("UIPadding", { PaddingTop = UDim.new(0, 10) }, sidebar)

local content = new("Frame", {
    Size = UDim2.new(1, -92, 1, -48),
    Position = UDim2.new(0, 86, 0, 40),
    BackgroundTransparency = 1,
    ZIndex = 3,
}, win)

local pageAnalyze = new("Frame", { Size = UDim2.new(1, 0, 1, -32), BackgroundTransparency = 1, ZIndex = 3 }, content)
local pageDupe = new("Frame", { Size = UDim2.new(1, 0, 1, -32), BackgroundTransparency = 1, Visible = false, ZIndex = 3 }, content)
local pageBuild = new("Frame", { Size = UDim2.new(1, 0, 1, -32), BackgroundTransparency = 1, Visible = false, ZIndex = 3 }, content)

local statusLbl = new("TextLabel", {
    Size = UDim2.new(1, 0, 0, 26),
    Position = UDim2.new(0, 0, 1, -26),
    BackgroundColor3 = THEME.Card,
    Text = "Готов",
    TextColor3 = THEME.Text,
    Font = THEME.Font,
    TextSize = 11,
    TextWrapped = true,
    ClipsDescendants = true,
    ZIndex = 4,
}, content)
corner(8, statusLbl)

local selFrame = new("Frame", {
    Size = UDim2.new(1, 0, 0, 32),
    BackgroundColor3 = THEME.Card,
    ZIndex = 4,
}, pageAnalyze)
corner(8, selFrame)
local selectedPlr = nil
local selBtn = new("TextButton", {
    Size = UDim2.new(1, -112, 1, -8),
    Position = UDim2.new(0, 6, 0, 4),
    BackgroundTransparency = 1,
    Text = "Выбери игрока...",
    TextColor3 = THEME.Dim,
    Font = THEME.Font,
    TextSize = 12,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
    ZIndex = 5,
}, selFrame)
local dropList = new("ScrollingFrame", {
    Size = UDim2.new(1, 0, 0, 0),
    Position = UDim2.new(0, 0, 0, 36),
    BackgroundColor3 = THEME.Card,
    BorderSizePixel = 0,
    ScrollBarThickness = 6,
    ScrollBarImageColor3 = THEME.Accent,
    CanvasSize = UDim2.new(0, 0, 0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
    Visible = false,
    ZIndex = 6,
}, selFrame)
corner(8, dropList)
new("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }, dropList)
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
                ZIndex = 22,
                LayoutOrder = #dropList:GetChildren(),
            }, dropList)
            corner(6, row)
            new("Frame", {
                Size = UDim2.new(0, 8, 0, 8),
                Position = UDim2.new(0, 8, 0.5, -4),
                BackgroundColor3 = p.TeamColor.Color,
                BorderSizePixel = 0,
                ZIndex = 23,
            }, row)
            row.MouseButton1Click:Connect(function()
                selectedPlr = p
                selBtn.Text = p.Name
                selBtn.TextColor3 = THEME.Text
                dropList.Visible = false
                dropOpen = false
                selFrame.ZIndex = 4
                dropList.ZIndex = 6
                selFrame.Size = UDim2.new(1, 0, 0, 32)
            end)
        end
    end
end
selBtn.MouseButton1Click:Connect(function()
    dropOpen = not dropOpen
    if dropOpen then
        refreshDrop()
        local rows = #Players:GetPlayers() - 1
        local h = math.min(rows * 29 + 8, 190)
        selFrame.ZIndex = 20
        dropList.ZIndex = 21
        dropList.Visible = true
        dropList.Size = UDim2.new(1, 0, 0, h)
        selFrame.Size = UDim2.new(1, 0, 0, 32 + h + 4)
    else
        dropList.Visible = false
        selFrame.ZIndex = 4
        dropList.ZIndex = 6
        selFrame.Size = UDim2.new(1, 0, 0, 32)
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

local analyzeBtn = new("TextButton", {
    Size = UDim2.new(0, 96, 1, -8),
    Position = UDim2.new(1, -100, 0, 4),
    BackgroundColor3 = THEME.Accent,
    Text = "АНАЛИЗ",
    TextColor3 = Color3.fromRGB(20, 20, 20),
    Font = THEME.FontBold,
    TextSize = 12,
    ZIndex = 5,
}, selFrame)
corner(8, analyzeBtn)

local contentH = WIN_H - 48 - 32
local vwH = math.clamp(math.floor(contentH * 0.48), 170, math.max(170, contentH - 180))
local view3D = new("ViewportFrame", {
    Size = UDim2.new(1, 0, 0, vwH),
    Position = UDim2.new(0, 0, 0, 38),
    BackgroundColor3 = Color3.fromRGB(8, 8, 10),
    BorderSizePixel = 0,
    Ambient = Color3.fromRGB(170, 170, 170),
    LightColor = Color3.fromRGB(255, 255, 255),
    ZIndex = 4,
}, pageAnalyze)
corner(10, view3D)
new("UIStroke", { Color = THEME.Accent, Transparency = 0.6, Thickness = 1 }, view3D)
new("TextLabel", {
    Size = UDim2.new(0, 130, 0, 14),
    Position = UDim2.new(0, 6, 1, -16),
    BackgroundTransparency = 1,
    Text = "тяни пальцем — крутить",
    TextColor3 = THEME.Dim,
    Font = THEME.Font,
    TextSize = 9,
    TextXAlignment = Enum.TextXAlignment.Left,
    ZIndex = 6,
}, view3D)
local worldModel = new("WorldModel", {}, view3D)
local vcam = new("Camera", {}, view3D)
view3D.CurrentCamera = vcam
vcam.CameraType = Enum.CameraType.Scriptable

local yaw, pitch, dist = 0.7, -0.45, 30
local vdrag = false
local render3D, clear3D
local lastAna, lastAnaName = nil, nil

view3D.InputBegan:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
        vdrag = true
    end
end)
view3D.InputChanged:Connect(function(i)
    if not vdrag then return end
    if i.UserInputType ~= Enum.UserInputType.MouseMovement and i.UserInputType ~= Enum.UserInputType.Touch then return end
    yaw = yaw + i.Delta.X * 0.02
    pitch = math.clamp(pitch + i.Delta.Y * 0.02, -1.4, 0.4)
end)
trackConn(UserInput.InputEnded:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
        vdrag = false
    end
end))

clear3D = function()
    for _, c in ipairs(worldModel:GetChildren()) do
        pcall(function() c:Destroy() end)
    end
end

render3D = function(plrName, ana)
    clear3D()
    lastAna, lastAnaName = ana, plrName
    if not ana or #ana.flat == 0 then return end
    local minX, minY, minZ = math.huge, math.huge, math.huge
    local maxX, maxY, maxZ = -math.huge, -math.huge, -math.huge
    for _, e in ipairs(ana.flat) do
        local p = e.worldCF.Position
        local sx, sy, sz = p.X + e.size.X / 2, p.Y + e.size.Y / 2, p.Z + e.size.Z / 2
        local ex, ey, ez = p.X - e.size.X / 2, p.Y - e.size.Y / 2, p.Z - e.size.Z / 2
        if sx > maxX then maxX = sx end
        if sy > maxY then maxY = sy end
        if sz > maxZ then maxZ = sz end
        if ex < minX then minX = ex end
        if ey < minY then minY = ey end
        if ez < minZ then minZ = ez end
    end
    local center = Vector3.new((minX + maxX) / 2, (minY + maxY) / 2, (minZ + maxZ) / 2)
    local diag = Vector3.new(maxX - minX, maxY - minY, maxZ - minZ).Magnitude
    dist = math.max(diag, 2) / math.tan(math.rad(30)) * 0.56 + 2
    local n = 0
    for _, e in ipairs(ana.flat) do
        n = n + 1
        if n > 400 then break end
        local cf = e.worldCF
        local pos = cf.Position - center
        local part = Instance.new("Part")
        part.Anchored = true
        part.CanCollide = false
        part.CastShadow = false
        part.Size = e.size
        part.Color = e.color
        part.Transparency = e.transparency
        part.CFrame = CFrame.new(pos) * (cf - cf.Position)
        pcall(function() part.Parent = worldModel end)
    end
end

trackConn(RunService.RenderStepped:Connect(function(dt)
    if not pageAnalyze.Visible or not win.Visible then return end
    if not vdrag then yaw = yaw + dt * 0.7 end
    pcall(function()
        vcam.CFrame = CFrame.fromEulerAnglesYXZ(pitch, yaw, 0) * CFrame.new(0, 0, dist)
    end)
end))

local dupeBtn = new("TextButton", {
    Size = UDim2.new(1, 0, 0, 30),
    Position = UDim2.new(0, 0, 0, 38 + vwH + 6),
    BackgroundColor3 = THEME.Accent,
    Text = "КОПИРОВАТЬ БИЛД",
    TextColor3 = Color3.fromRGB(20, 20, 20),
    Font = THEME.FontBold,
    TextSize = 12,
    ZIndex = 4,
}, pageAnalyze)
corner(8, dupeBtn)

local statLbl = new("TextLabel", {
    Size = UDim2.new(1, 0, 0, 26),
    Position = UDim2.new(0, 0, 0, 38 + vwH + 40),
    BackgroundTransparency = 1,
    Text = "Нажми АНАЛИЗ, выбрав игрока",
    TextColor3 = THEME.Dim,
    Font = THEME.Font,
    TextSize = 10,
    TextWrapped = true,
    TextXAlignment = Enum.TextXAlignment.Left,
    ZIndex = 4,
}, pageAnalyze)

local missList = new("ScrollingFrame", {
    Size = UDim2.new(1, 0, 1, -(38 + vwH + 70)),
    Position = UDim2.new(0, 0, 0, 38 + vwH + 70),
    BackgroundColor3 = THEME.Main,
    BorderSizePixel = 0,
    ScrollBarThickness = 3,
    ScrollBarImageColor3 = THEME.Accent,
    CanvasSize = UDim2.new(0, 0, 0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
    ZIndex = 4,
}, pageAnalyze)
corner(8, missList)
new("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }, missList)

local unitPrice = {}
local rebuildMissing, buyMissingOne
local function getGold()
    local dv = LocalPlayer:FindFirstChild("Data")
    if dv then
        local g = dv:FindFirstChild("Gold")
        if g then return g.Value end
    end
    return 0
end
local function countOf(name)
    local dv = LocalPlayer:FindFirstChild("Data")
    if dv then
        local c = dv:FindFirstChild(name)
        if c then
            local n = tonumber(c.Value)
            if n then return math.floor(n) end
        end
    end
    return 0
end
local function updateGold()
    goldLbl.Text = "💰 " .. tostring(getGold())
end
local goldVal = LocalPlayer:FindFirstChild("Data")
goldVal = goldVal and goldVal:FindFirstChild("Gold")
if goldVal then
    trackConn(goldVal.Changed:Connect(function(v)
        goldLbl.Text = "💰 " .. tostring(v)
    end))
end
updateGold()

function rebuildMissing()
    for _, c in ipairs(missList:GetChildren()) do
        if c:IsA("TextButton") or c:IsA("TextLabel") or c:IsA("Frame") then
            c:Destroy()
        end
    end
    local ord = 0
    if #State.missing > 0 then
        ord = ord + 1
        new("TextLabel", {
            Size = UDim2.new(1, -6, 0, 20),
            BackgroundTransparency = 1,
            Text = "НЕ ХВАТАЕТ (" .. #State.missing .. "):",
            TextColor3 = THEME.Accent,
            Font = THEME.FontBold,
            TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Left,
            LayoutOrder = 0,
            ZIndex = 5,
        }, missList)
    end
    for i, m in ipairs(State.missing) do
        ord = ord + 1
        local row = new("Frame", {
            Size = UDim2.new(1, -6, 0, 30),
            BackgroundColor3 = THEME.Card,
            LayoutOrder = ord,
            ZIndex = 5,
        }, missList)
        corner(6, row)
        new("TextLabel", {
            Size = UDim2.new(0.42, 0, 1, 0),
            Position = UDim2.new(0, 8, 0, 0),
            BackgroundTransparency = 1,
            Text = m.name .. (m.have == 0 and " (0)" or ""),
            TextColor3 = m.have == 0 and THEME.Bad or THEME.Text,
            Font = THEME.Font,
            TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
            ZIndex = 6,
        }, row)
        local unit = unitPrice[m.name]
        local costText = "?"
        if unit then costText = tostring(math.ceil(unit * m.missing)) .. "g" end
        new("TextLabel", {
            Size = UDim2.new(0.32, -10, 1, 0),
            Position = UDim2.new(0.42, 0, 0, 0),
            BackgroundTransparency = 1,
            Text = m.have .. "/" .. m.need .. " -" .. m.missing .. "  " .. costText,
            TextColor3 = THEME.Dim,
            Font = THEME.Font,
            TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Right,
            TextTruncate = Enum.TextTruncate.AtEnd,
            ZIndex = 6,
        }, row)
        local buyB = new("TextButton", {
            Size = UDim2.new(0, 62, 0, 20),
            Position = UDim2.new(1, -66, 0.5, -10),
            BackgroundColor3 = THEME.Good,
            Text = "Докупить",
            TextColor3 = Color3.fromRGB(12, 24, 12),
            Font = THEME.FontBold,
            TextSize = 10,
            ZIndex = 7,
        }, row)
        corner(6, buyB)
        buyB.MouseButton1Click:Connect(function()
            if State.busy then return end
            State.busy = true
            State.stopFlag = false
            task.spawn(function()
                local ok, err = pcall(buyMissingOne, m)
                if not ok then
                    setStatus("Ошибка покупки: " .. tostring(err))
                end
                State.busy = false
            end)
        end)
    end
    if State.analysis and next(State.analysis.counts) then
        ord = ord + 1
        new("TextLabel", {
            Size = UDim2.new(1, -6, 0, 20),
            BackgroundTransparency = 1,
            Text = "В ПОСТРОЙКЕ:",
            TextColor3 = THEME.Accent,
            Font = THEME.FontBold,
            TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Left,
            LayoutOrder = 1000,
            ZIndex = 5,
        }, missList)
        local arr = {}
        for name, cnt in pairs(State.analysis.counts) do
            arr[#arr + 1] = { name = name, n = cnt }
        end
        table.sort(arr, function(a, b) return a.n > b.n end)
        for i, e in ipairs(arr) do
            ord = ord + 1
            local row = new("Frame", {
                Size = UDim2.new(1, -6, 0, 22),
                BackgroundColor3 = THEME.Card,
                BackgroundTransparency = 0.4,
                LayoutOrder = 1000 + i,
                ZIndex = 5,
            }, missList)
            corner(6, row)
            new("TextLabel", {
                Size = UDim2.new(0.7, 0, 1, 0),
                Position = UDim2.new(0, 8, 0, 0),
                BackgroundTransparency = 1,
                Text = e.name,
                TextColor3 = THEME.Text,
                Font = THEME.Font,
                TextSize = 10,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd,
                ZIndex = 6,
            }, row)
            new("TextLabel", {
                Size = UDim2.new(0.25, -6, 1, 0),
                Position = UDim2.new(0.75, 0, 0, 0),
                BackgroundTransparency = 1,
                Text = "x" .. e.n,
                TextColor3 = THEME.Accent,
                Font = THEME.FontBold,
                TextSize = 10,
                TextXAlignment = Enum.TextXAlignment.Right,
                ZIndex = 6,
            }, row)
        end
    end
end

function buyMissingOne(m)
    if not m or m.missing <= 0 then return end
    local goldBefore = getGold()
    setStatus("Покупаю " .. m.name .. " x" .. m.missing .. "...")
    local ok = pcall(function()
        Workspace.ItemBoughtFromShop:InvokeServer(m.name, m.missing)
    end)
    task.wait(0.35)
    local goldAfter = getGold()
    local newHave = countOf(m.name)
    if ok and goldAfter < goldBefore then
        local spent = goldBefore - goldAfter
        local got = newHave - m.have
        if got > 0 then
            unitPrice[m.name] = spent / got
        end
    else
        setStatus("Не купилось — похоже, не хватает золота 💰 " .. goldAfter)
    end
    if State.analysis then
        State.missing = computeMissing(State.analysis)
    end
    rebuildMissing()
    updateGold()
end

local dupeBtn2 = new("TextButton", {
    Size = UDim2.new(1, 0, 0, 32),
    Position = UDim2.new(0, 0, 0, 0),
    BackgroundColor3 = THEME.Accent,
    Text = "ДЮП ПОРШНЯМИ",
    TextColor3 = Color3.fromRGB(20, 20, 20),
    Font = THEME.FontBold,
    TextSize = 12,
    ZIndex = 4,
}, pageDupe)
corner(8, dupeBtn2)
local infBtn = new("TextButton", {
    Size = UDim2.new(1, 0, 0, 32),
    Position = UDim2.new(0, 0, 0, 40),
    BackgroundColor3 = THEME.AccentDim,
    Text = "INF ДЮП",
    TextColor3 = THEME.Text,
    Font = THEME.FontBold,
    TextSize = 12,
    ZIndex = 4,
}, pageDupe)
corner(8, infBtn)
local clearBtn = new("TextButton", {
    Size = UDim2.new(1, 0, 0, 30),
    Position = UDim2.new(0, 0, 0, 80),
    BackgroundColor3 = THEME.CardLine,
    Text = "ОЧИСТИТЬ ЗОНУ",
    TextColor3 = THEME.Text,
    Font = THEME.FontBold,
    TextSize = 12,
    ZIndex = 4,
}, pageDupe)
corner(8, clearBtn)
local stopBtn = new("TextButton", {
    Size = UDim2.new(1, 0, 0, 30),
    Position = UDim2.new(0, 0, 0, 118),
    BackgroundColor3 = THEME.Bad,
    Text = "СТОП",
    TextColor3 = THEME.Text,
    Font = THEME.FontBold,
    TextSize = 12,
    ZIndex = 4,
}, pageDupe)
corner(8, stopBtn)
new("TextLabel", {
    Size = UDim2.new(1, 0, 0, 40),
    Position = UDim2.new(0, 0, 0, 156),
    BackgroundTransparency = 1,
    Text = "При дюпе тебя телепортирует к машине — увидишь весь процесс. Сначала выбери игрока и нажми АНАЛИЗ.",
    TextColor3 = THEME.Dim,
    Font = THEME.Font,
    TextSize = 10,
    TextWrapped = true,
    ZIndex = 4,
}, pageDupe)

local buildBtn = new("TextButton", {
    Size = UDim2.new(1, 0, 0, 32),
    Position = UDim2.new(0, 0, 0, 0),
    BackgroundColor3 = THEME.Accent,
    Text = "НАЧАТЬ БИЛД",
    TextColor3 = Color3.fromRGB(20, 20, 20),
    Font = THEME.FontBold,
    TextSize = 12,
    ZIndex = 4,
}, pageBuild)
corner(8, buildBtn)
local stopBtn2 = new("TextButton", {
    Size = UDim2.new(1, 0, 0, 30),
    Position = UDim2.new(0, 0, 0, 40),
    BackgroundColor3 = THEME.Bad,
    Text = "СТОП",
    TextColor3 = THEME.Text,
    Font = THEME.FontBold,
    TextSize = 12,
    ZIndex = 4,
}, pageBuild)
corner(8, stopBtn2)
new("TextLabel", {
    Size = UDim2.new(1, 0, 0, 40),
    Position = UDim2.new(0, 0, 0, 78),
    BackgroundTransparency = 1,
    Text = "Ставит скопированную постройку в твою зону. Ход фаз видно внизу.",
    TextColor3 = THEME.Dim,
    Font = THEME.Font,
    TextSize = 10,
    TextWrapped = true,
    ZIndex = 4,
}, pageBuild)
stopBtn2.MouseButton1Click:Connect(function()
    State.stopFlag = true
    setStatus("СТОП: останавливаю...")
end)

local tabBtns = {}
local function mkTabBtn(txt, order, tabName)
    local b = new("TextButton", {
        Size = UDim2.new(0, 68, 0, 30),
        BackgroundColor3 = THEME.Card,
        Text = txt,
        TextColor3 = THEME.Dim,
        Font = THEME.FontBold,
        TextSize = 11,
        AutoButtonColor = false,
        BorderSizePixel = 0,
        LayoutOrder = order,
        ClipsDescendants = true,
        ZIndex = 4,
    }, sidebar)
    corner(8, b)
    tabBtns[tabName] = b
    return b
end
mkTabBtn("АНАЛИЗ", 1, "analyze")
mkTabBtn("ДЮП", 2, "dupe")
mkTabBtn("БИЛД", 3, "build")

local function selectTab(name)
    for tabName, btn in pairs(tabBtns) do
        local active = (tabName == name)
        btn.BackgroundColor3 = active and THEME.Accent or THEME.Card
        btn.TextColor3 = active and Color3.fromRGB(15, 15, 15) or THEME.Dim
    end
    pageAnalyze.Visible = (name == "analyze")
    pageDupe.Visible = (name == "dupe")
    pageBuild.Visible = (name == "build")
    if name == "analyze" then
        if lastAna then
            render3D(lastAnaName, lastAna)
        end
    else
        clear3D()
    end
end
trackConn(tabBtns.analyze.MouseButton1Click:Connect(function() selectTab("analyze") end))
trackConn(tabBtns.dupe.MouseButton1Click:Connect(function() selectTab("dupe") end))
trackConn(tabBtns.build.MouseButton1Click:Connect(function() selectTab("build") end))
selectTab("analyze")

local minimized = false
minBtn.MouseButton1Click:Connect(function()
    minimized = not minimized
    content.Visible = not minimized
    win.Size = minimized and UDim2.new(0, WIN_W, 0, 40) or UDim2.new(0, WIN_W, 0, WIN_H)
end)
State.statusCb = function(text)
    statusLbl.Text = text
end

local function setBusy(v)
    State.busy = v
    analyzeBtn.AutoButtonColor = not v
    dupeBtn.AutoButtonColor = not v
    dupeBtn2.AutoButtonColor = not v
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
        render3D(selectedPlr.Name, ana)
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
        local ana = State.analysis
        State.missing = computeMissing(ana)
        if #State.missing > 0 then
            setStatus("Не хватает " .. #State.missing .. " видов блоков — сначала дюпаю поршнями...")
            local ok = pistonDupe(ana)
            if ok then
                placeDupedBlocks(ana)
            end
            State.missing = computeMissing(ana)
            if #State.missing > 0 then
                setStatus("После дюпа всё ещё не хватает " .. #State.missing .. " видов — ставлю что есть")
            end
        end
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
        setStatus("КОПИРОВАНИЕ ГОТОВО!")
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

dupeBtn2.MouseButton1Click:Connect(function()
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