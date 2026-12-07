if game.PlaceId ~= 537413528 then
    warn("[DUPE] Это не Build A Boat For Treasure")
    return
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInput = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer
local player = LocalPlayer
local Backpack = player:WaitForChild("Backpack")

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

local CONTROLLER_NAMES = {
    Switch = true, SwitchBig = true, Button = true, CarSeat = true,
    PilotSeat = true, SensorBlock = true, RemoteController = true,
    Lever = true, Gate = true, Delay = true,
}

local State = {
    building = false,
    stopBuild = false,
    blockDelay = 0.25,
    copyProps = true,
    copyMech = true,
    replaceBlocks = true,
    seen = {},
    conns = {},
    busy = false,
    analysis = nil,
    analysisPlr = nil,
    missing = {},
    gui = nil,
    statusCb = nil,
}

local warnedOnce = {}
local function warnOnce(key, msg)
    if warnedOnce[key] then return end
    warnedOnce[key] = true
    warn("[DUPE] " .. (msg or key))
end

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

local BKEYS = {
    BindFire = true, BindActivate = true,
    BindUp = true, BindDown = true,
    BindLeft = true, BindRight = true,
}

local PORT_ACTIONS = {
    Piston     = { BindUp = "Push", BindDown = "Pull" },
    Servo      = { BindLeft = "Left", BindRight = "Right" },
    Motor      = { BindUp = "Forward", BindDown = "Backward" },
    HugeMotor  = { BindUp = "Forward", BindDown = "Backward" },
    BoatMotor  = { BindUp = "Forward", BindDown = "Backward", BindLeft = "Left", BindRight = "Right" },
    CarSeat    = { BindUp = "Forward", BindDown = "Backward", BindLeft = "Left", BindRight = "Right" },
    PilotSeat  = { BindUp = "Forward", BindDown = "Backward", BindLeft = "Left", BindRight = "Right" },
    LightBulb  = { BindFire = "Activate", BindActivate = "Activate" },
    Switch     = { BindFire = "Activate", BindActivate = "Activate" },
    Button     = { BindFire = "Activate", BindActivate = "Activate" },
}

local BLOCKED_PROPS = {
    Health = true, LastGlobalTick = true, Anchored = true, Legacy = true,
    BindUp = true, BindDown = true, BindLeft = true, BindRight = true,
    BindFire = true, BindActivate = true, ControllerRef = true,
}

local TWO_PART = { Spring = true, Rope = true, Bar = true }

local NUM_PROP_REMOTE = {
    Stiffness = "Stiffness",
    Damping = "Damping",
    TargetLength = "Target length",
    MaxLength = "Max length",
    MinLength = "Min length",
    Length = "Length",
    AngleLimit = "Angle limit",
    ExtendLength = "Piston length",
    ServoTorque = "Servo torque",
    ServoSpeed = "Servo speed",
    WheelTorque = "Wheel torque",
    MaxSpeed = "Wheel speed",
    WaitDuration = "Delay time",
    MaxForce = "Jet force",
    FuseTime = "Fuse time",
    FlightDistance = "Flight distance",
    SemitoneOffset = "Key",
}

local BOOL_PROP_REMOTE = {
    MatchRotation = "Match rotation",
    ShowConstraint = "Show constraint",
    Invertible = "Invertible",
    ReverseRotation = "Reverse rotation",
    ReverseSpin = "Reverse spin",
    ShowCrosshairs = "Crosshairs",
}

local function blocksFolderOf(plrName)
    local f = workspace:FindFirstChild("Blocks")
    return f and f:FindFirstChild(plrName)
end

local function zoneObjOf(plrName)
    local plr = Players:FindFirstChild(plrName)
    if not plr then return nil end
    local res = nil
    pcall(function()
        for _, z in ipairs(workspace:GetChildren()) do
            if z ~= workspace.Blocks then
                local tc = z:FindFirstChild("TeamColor")
                if tc and tc.Value == plr.TeamColor then
                    res = z
                    break
                end
                local ok, ztc = pcall(function() return z.TeamColor end)
                if ok and ztc == plr.TeamColor then
                    res = z
                    break
                end
            end
        end
    end)
    return res
end

local function waitAlive()
    local ch = player.Character
    if ch and ch:FindFirstChild("Humanoid") and ch:FindFirstChild("HumanoidRootPart") then
        return ch
    end
    player.CharacterAdded:Wait()
    task.wait(0.5)
    return player.Character
end

local function getTool(name)
    local ch = player.Character
    if ch and ch:FindFirstChild(name) then return ch:FindFirstChild(name) end
    local b = Backpack:FindFirstChild(name)
    if b and ch and ch:FindFirstChild("Humanoid") then
        ch.Humanoid:EquipTool(b)
        local t0 = os.clock()
        while os.clock() - t0 < 2 do
            ch = player.Character
            if ch and ch:FindFirstChild(name) then return ch:FindFirstChild(name) end
            task.wait(0.1)
        end
    end
    return ch and ch:FindFirstChild(name)
end

local NOT_BLOCKS = { Gold = true }

local function getOwned()
    local owned = {}
    local data = player:FindFirstChild("Data")
    if not data then return owned end
    for _, c in ipairs(data:GetChildren()) do
        local num = tonumber(c.Value)
        if num and num > 0 and not NOT_BLOCKS[c.Name] then owned[c.Name] = num end
    end
    return owned
end

local function getBlockAmount(name, owned)
    if owned and owned[name] then return owned[name] end
    local data = player:FindFirstChild("Data")
    if data then
        local c = data:FindFirstChild(name)
        if c then
            local num = tonumber(c.Value)
            if num then return math.floor(num) end
        end
    end
    return 0
end

local function getRealBlockCount(name)
    local data = player:FindFirstChild("Data")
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

local function bestOwnedBlock(owned)
    local best, bestN = nil, 0
    for name, amt in pairs(owned) do
        if amt > bestN then best, bestN = name, amt end
    end
    return best, bestN
end

local function ownBlocksFolder()
    return blocksFolderOf(player.Name)
end

local function zoneOf(plr)
    if not plr then return nil end
    return zoneObjOf(plr.Name)
end

local function zoneCFOfZone(zone)
    if not zone then return CFrame.new() end
    if zone:IsA("BasePart") then return zone.CFrame end
    local ok, cf = pcall(function()
        local c, _ = zone:GetBoundingBox()
        return c
    end)
    if ok and cf then return cf end
    local ok2, piv = pcall(function() return zone:GetPivot() end)
    if ok2 and piv then return piv end
    local pp = zone:FindFirstChildWhichIsA("BasePart")
    return pp and pp.CFrame or CFrame.new()
end

local function idOfBlockUp(inst, map)
    local cur = inst
    while cur and cur ~= workspace do
        if map[cur] then return map[cur], cur end
        cur = cur.Parent
    end
    return nil, nil
end

local function isSeatController(blk)
    if blk.Name == "CarSeat" or blk.Name == "PilotSeat" then return true end
    if blk:FindFirstChildOfClass("VehicleSeat") or blk:FindFirstChildOfClass("Seat") then return true end
    return false
end

local function getTargetPorts(targetBlock)
    local ports = {}
    local seenP = {}
    local function checkObj(obj)
        if not obj or seenP[obj] then return end
        if (obj:IsA("IntValue") or obj:IsA("NumberValue") or obj:IsA("ObjectValue")) and obj.Name ~= "Health" then
            local actChild = obj:FindFirstChild("ActionName")
            local isBind = BKEYS[obj.Name] == true or obj.Name:sub(1, 4) == "Bind"
            if actChild or isBind then
                seenP[obj] = true
                local action = actChild and tostring(actChild.Value) or obj.Name
                local keyVal = (obj:IsA("IntValue") or obj:IsA("NumberValue")) and obj.Value or -1
                if (keyVal == -1 or keyVal == nil or keyVal <= 0) and obj:FindFirstChild("DefaultInputKeyCode") then
                    keyVal = obj.DefaultInputKeyCode.Value
                end
                table.insert(ports, { port = obj.Name, action = action, key = keyVal or -1 })
            end
        end
    end
    for _, ch in ipairs(targetBlock:GetChildren()) do checkObj(ch) end
    if #ports == 0 then
        local pa = PORT_ACTIONS[targetBlock.Name]
        if pa then
            for portName, action in pairs(pa) do
                local key = -1
                if action == "Left" or action == "Right" then key = (action == "Left") and 97 or 100 end
                if action == "Forward" or action == "Backward" then key = (action == "Forward") and 119 or 115 end
                table.insert(ports, { port = portName, action = action, key = key })
            end
        end
    end
    return ports
end

local function readPropsOf(model)
    local bools, nums = {}, {}
    for _, d in ipairs(model:GetDescendants()) do
        if d:IsA("BoolValue") and not BLOCKED_PROPS[d.Name] then
            bools[d.Name] = d.Value
        elseif (d:IsA("IntValue") or d:IsA("NumberValue")) and not BLOCKED_PROPS[d.Name] then
            nums[d.Name] = d.Value
        end
    end
    return bools, nums
end

local function readMechData(m, pp, bools, nums)
    pcall(function()
        local bn = m.Name
        if bn == "Spring" then
            local spc = pp:FindFirstChildOfClass("SpringConstraint")
            if spc then
                nums.Stiffness = spc.Stiffness
                nums.Damping = spc.Damping
                nums.TargetLength = spc.FreeLength
                bools.Invertible = spc.LimitsEnabled
                bools.ShowConstraint = spc.Visible
            end
            local pcc = pp:FindFirstChildOfClass("PrismaticConstraint")
            if pcc then
                nums.MaxLength = pcc.UpperLimit
                nums.MinLength = pcc.LowerLimit
            end
        elseif bn == "Bar" or bn == "Rope" then
            local rc = pp:FindFirstChildOfClass("RodConstraint") or pp:FindFirstChildOfClass("RopeConstraint")
            if rc then
                nums.Length = rc.Length
                if bn == "Bar" and rc:IsA("RodConstraint") then nums.AngleLimit = rc.LimitAngle0 end
                bools.ShowConstraint = rc.Visible
            end
            local ao = pp:FindFirstChildOfClass("AlignOrientation")
            if ao then bools.MatchRotation = ao.Enabled end
        elseif bn == "Servo" then
            local hc = pp:FindFirstChildOfClass("HingeConstraint")
            if hc then
                nums.ServoTorque = hc.ServoMaxTorque
                nums.ServoSpeed = hc.AngularSpeed
            end
        elseif bn == "Motor" or bn == "HugeMotor" or bn:find("Wheel") then
            local hc = pp:FindFirstChildOfClass("HingeConstraint")
            if hc then nums.WheelTorque = hc.MotorMaxTorque end
        end
    end)
end

local function readBuild(plrName)
    local folder = blocksFolderOf(plrName)
    if not folder then return nil end
    local entries = {}
    local blockToId = {}
    local idc = 0
    for _, m in ipairs(folder:GetChildren()) do
        if m:IsA("Model") and m:FindFirstChild("PPart") then
            idc = idc + 1
            blockToId[m] = idc
            local pp = m.PPart
            local cf = pp.CFrame
            local bools, nums = {}, {}
            if State.copyProps then
                bools, nums = readPropsOf(m)
                readMechData(m, pp, bools, nums)
            end
            local secCF = nil
            if TWO_PART[m.Name] then
                local bestD = -1
                for _, p2 in ipairs(m:GetChildren()) do
                    if p2:IsA("BasePart") and p2 ~= pp then
                        local d = (p2.Position - pp.Position).Magnitude
                        if d > bestD then
                            bestD = d
                            secCF = p2.CFrame
                        end
                    end
                end
                if not secCF then
                    for _, c in ipairs(pp:GetChildren()) do
                        if c:IsA("RopeConstraint") or c:IsA("RodConstraint")
                            or c:IsA("SpringConstraint") or c:IsA("PrismaticConstraint") then
                            for _, att in ipairs({ c.Attachment0, c.Attachment1 }) do
                                if att and att.Parent and att.Parent:IsA("BasePart") and att.Parent ~= pp then
                                    secCF = att.Parent.CFrame
                                    break
                                end
                            end
                        end
                        if secCF then break end
                    end
                end
            end
            table.insert(entries, {
                id = idc,
                name = m.Name,
                model = m,
                cf = cf,
                secCF = secCF,
                size = pp.Size,
                color = pp.Color,
                transparency = pp.Transparency,
                cancollide = pp.CanCollide,
                anchored = pp.Anchored,
                bools = bools,
                nums = nums,
                binds = {},
            })
        end
    end
    table.sort(entries, function(a, b)
        local at = TWO_PART[a.name] and 1 or 0
        local bt = TWO_PART[b.name] and 1 or 0
        if at ~= bt then return at < bt end
        return a.cf.Position.Y < b.cf.Position.Y
    end)
    if State.copyMech then
        for _, ctrl in ipairs(folder:GetChildren()) do
            if ctrl:IsA("Model") and ctrl:FindFirstChild("PPart")
                and (CONTROLLER_NAMES[ctrl.Name] or isSeatController(ctrl)) then
                local cid = blockToId[ctrl]
                if cid then
                    local connected = {}
                    for _, d in ipairs(ctrl:GetDescendants()) do
                        if d:IsA("Beam") then
                            for _, att in ipairs({ d.Attachment0, d.Attachment1 }) do
                                if att then
                                    local tid, tb = idOfBlockUp(att, blockToId)
                                    if tid and tb and tb ~= ctrl then connected[tb] = tid end
                                end
                            end
                        end
                    end
                    for _, blk in ipairs(folder:GetChildren()) do
                        if blk ~= ctrl then
                            for _, d in ipairs(blk:GetDescendants()) do
                                if d:IsA("ObjectValue") and d.Value then
                                    local v = d.Value
                                    if v == ctrl or (typeof(v) == "Instance" and v:IsDescendantOf(ctrl)) then
                                        connected[blk] = blockToId[blk]
                                        break
                                    end
                                end
                            end
                        end
                    end
                    local isSeat = isSeatController(ctrl)
                    local seenRow = {}
                    for tb, tid in pairs(connected) do
                        for _, p in ipairs(getTargetPorts(tb)) do
                            local key = isSeat and p.key or -1
                            local rk = tostring(tid) .. "|" .. p.port .. "|" .. tostring(key)
                            if not seenRow[rk] then
                                seenRow[rk] = true
                                for _, e in ipairs(entries) do
                                    if e.id == cid then
                                        table.insert(e.binds, { tid, p.port, key })
                                        break
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    return entries
end

local function snapshotOwn(seen)
    seen = seen or {}
    local f = ownBlocksFolder()
    if f then
        for _, m in ipairs(f:GetChildren()) do
            if m:IsA("Model") then seen[m] = true end
        end
    end
    return seen
end

local function findNewBlock(seen, timeout)
    local t0 = os.clock()
    while os.clock() - t0 < (timeout or 0.45) do
        local f = ownBlocksFolder()
        if f then
            for _, m in ipairs(f:GetChildren()) do
                if m:IsA("Model") and m:FindFirstChild("PPart") and not seen[m] then
                    seen[m] = true
                    return m
                end
            end
        end
        task.wait(0.05)
    end
    return nil
end

local function placeOne(entry, myZone, relOf, owned, useName)
    local bName = useName or entry.name
    local amt = math.max(1, getBlockAmount(bName, owned))
    local target = relOf(entry.cf)
    entry.targetCF = target
    local rel = zoneCFOfZone(myZone):ToObjectSpace(target)
    local bt = getTool("BuildingTool")
    local placeRF = bt and bt:FindFirstChild("RF")
    if not placeRF then
        warnOnce("norf", "[DUPE] BuildingTool с RF не найден — возьми его в руки")
        return nil
    end
    local anchored = entry.anchored
    local secTarget = nil
    if entry.secCF then
        secTarget = relOf(entry.secCF)
    end
    local ok = pcall(function()
        if secTarget then
            placeRF:InvokeServer(bName, amt, myZone, nil, true, target, secTarget)
        else
            placeRF:InvokeServer(bName, amt, myZone, rel, anchored, target, false)
        end
    end)
    if not ok then
        warnOnce("invfail", "[DUPE] InvokeServer вернул ошибку")
        return nil
    end
    local b = findNewBlock(State.seen, 0.45)
    if not b then
        warnOnce("notplaced", "[DUPE] Первый блок не встал: " .. bName)
    end
    return b
end

local function phasePlace(entries, myZone, theirZone)
    local base = zoneCFOfZone(myZone)
    local src = zoneCFOfZone(theirZone)
    local function relOf(cf) return base * src:ToObjectSpace(cf) end
    warn("[DUPE] zone=" .. myZone:GetFullName() .. " | src=" .. theirZone:GetFullName())
    local owned = getOwned()
    local fallbackName = State.replaceBlocks and bestOwnedBlock(owned) or nil
    local failed = {}
    local placed = 0
    for i, entry in ipairs(entries) do
        if State.stopBuild then break end
        if placed >= MAX_BLOCKS then break end
        setStatus("Ставлю блоки " .. i .. "/" .. #entries)
        local b = placeOne(entry, myZone, relOf, owned, nil)
        if b then
            entry.placed = b
            placed = placed + 1
        else
            if fallbackName and fallbackName ~= entry.name and getBlockAmount(fallbackName, owned) > 0 then
                b = placeOne(entry, myZone, relOf, owned, fallbackName)
                if b then
                    entry.placed = b
                    placed = placed + 1
                end
            end
        end
        if not entry.placed then
            table.insert(failed, entry)
            if #failed == 1 then
                warn("[DUPE] НЕ ВСТАЛ первый блок: " .. entry.name .. " — статус внизу покажет прогресс")
            end
        end
        task.wait(State.blockDelay)
    end
    if not State.stopBuild and #failed > 0 then
        setStatus("Достройка: " .. #failed .. " блоков")
        local still = {}
        for _, entry in ipairs(failed) do
            if State.stopBuild then break end
            local b = placeOne(entry, myZone, relOf, getOwned(), nil)
            if b then
                entry.placed = b
                placed = placed + 1
            else
                table.insert(still, entry)
            end
            task.wait(State.blockDelay)
        end
        failed = still
    end
    return placed, failed
end

local function fixTwoPartAnchors(entries)
    local st = getTool("PropertiesTool")
    local prf = st and st:FindFirstChild("SetPropertieRF")
    if not prf then return 0 end
    local n = 0
    for _, entry in ipairs(entries) do
        if State.stopBuild then break end
        local b = entry.placed
        if b and TWO_PART[entry.name] and b:FindFirstChild("PPart") then
            local pp = b.PPart
            if pp.Anchored ~= entry.anchored then
                pcall(function()
                    prf:InvokeServer("Anchored", { b }, tostring(entry.anchored))
                end)
                task.wait(0.08)
                if pp.Anchored ~= entry.anchored then
                    pcall(function() prf:InvokeServer("Anchored", { b }) end)
                    task.wait(0.08)
                end
                if pp.Anchored == entry.anchored then n = n + 1 end
            end
        end
    end
    return n
end

local function phaseScale(entries)
    local st = getTool("ScalingTool")
    local scaleRF = st and st:FindFirstChild("RF")
    if not scaleRF then return 0 end
    local n = 0
    for _, entry in ipairs(entries) do
        if State.stopBuild then break end
        local b = entry.placed
        if b and b:FindFirstChild("PPart") then
            local sz = entry.size
            if math.abs(sz.X - 2) > 0.05 or math.abs(sz.Y - 2) > 0.05 or math.abs(sz.Z - 2) > 0.05 then
                pcall(function()
                    scaleRF:InvokeServer(b, sz, entry.targetCF or entry.cf)
                end)
                n = n + 1
                task.wait(State.blockDelay * 0.5)
            end
        end
    end
    return n
end

local function phasePaint(entries)
    local pTool = getTool("PaintingTool")
    local paintRF = pTool and pTool:FindFirstChild("RF")
    if not paintRF then return 0 end
    local pairsList = {}
    for _, entry in ipairs(entries) do
        local b = entry.placed
        if b and b:FindFirstChild("PPart") then
            table.insert(pairsList, { b, entry.color })
        end
    end
    local done = 0
    for i = 1, #pairsList, 100 do
        if State.stopBuild then break end
        local chunk = {}
        for j = i, math.min(i + 99, #pairsList) do
            chunk[#chunk + 1] = pairsList[j]
        end
        pcall(function() paintRF:InvokeServer(chunk) end)
        done = done + #chunk
        setStatus("Краска " .. done .. "/" .. #pairsList)
        task.wait(0.15)
    end
    return done
end

local function transpStr(t)
    return tostring(math.floor(t * 100 + 0.5))
end

local function setOtherPartsTransp(b, t)
    pcall(function()
        for _, d in ipairs(b:GetDescendants()) do
            if d:IsA("BasePart") and d.Name ~= "PPart" then
                d.Transparency = t
            end
        end
    end)
end

local function applyTransparency(propRF, b, target)
    local cur = nil
    pcall(function() cur = b.PPart.Transparency end)
    if cur and math.abs(cur - target) <= 0.02 then
        setOtherPartsTransp(b, target)
        return
    end
    pcall(function() propRF:InvokeServer("Transparency", { b }, transpStr(target)) end)
    task.wait(0.12)
    cur = nil
    pcall(function() cur = b.PPart.Transparency end)
    if not cur or math.abs(cur - target) > 0.02 then
        local steps = math.ceil(target / 0.25)
        for s = 1, steps do
            pcall(function() propRF:InvokeServer("Transparency", { b }, transpStr(s * 0.25)) end)
        end
        task.wait(0.12)
    end
    setOtherPartsTransp(b, target)
end

local function readNumValue(b, propName)
    local v = nil
    pcall(function()
        local pv = b:FindFirstChild(propName) or b:FindFirstChild(propName, true)
        if pv and (pv:IsA("IntValue") or pv:IsA("NumberValue")) then v = pv.Value end
    end)
    return v
end

local function phaseProps(entries)
    local prTool = getTool("PropertiesTool")
    local propRF = prTool and (prTool:FindFirstChild("SetPropertieRF") or prTool:FindFirstChild("RF"))
    if not propRF then return 0 end
    local n = 0
    local tGroups, tOrder = {}, {}
    for _, entry in ipairs(entries) do
        local b = entry.placed
        if b and b:FindFirstChild("PPart") and entry.transparency > 0.01 then
            local key = transpStr(entry.transparency)
            if not tGroups[key] then
                tGroups[key] = {}
                tOrder[#tOrder + 1] = key
            end
            table.insert(tGroups[key], entry)
        end
    end
    for _, key in ipairs(tOrder) do
        if State.stopBuild then break end
        local g = tGroups[key]
        for i = 1, #g, 100 do
            local chunk = {}
            for j = i, math.min(i + 99, #g) do
                chunk[#chunk + 1] = g[j].placed
            end
            pcall(function() propRF:InvokeServer("Transparency", chunk, key) end)
            n = n + #chunk
        end
        setStatus("Прозрачность " .. key .. "%...")
        task.wait(0.15)
        for _, entry in ipairs(g) do
            if State.stopBuild then break end
            applyTransparency(propRF, entry.placed, entry.transparency)
        end
    end
    for _, entry in ipairs(entries) do
        if State.stopBuild then break end
        local b = entry.placed
        if b and b:FindFirstChild("PPart") then
            for propName, val in pairs(entry.nums) do
                local rname = NUM_PROP_REMOTE[propName] or propName
                if propName == "Speed" then
                    if entry.name == "Piston" then rname = "Piston speed" end
                    if entry.name == "Servo" then rname = "Servo speed" end
                    if entry.name == "JetTurbine" then rname = "Jet speed" end
                end
                local sval = tostring(val)
                if rname == "Servo torque" or rname == "Wheel torque" then
                    local tv = tonumber(val) or 0
                    if tv > 1000 then sval = tostring(tv / 1000000) end
                end
                pcall(function()
                    propRF:InvokeServer(rname, { b }, sval)
                end)
                n = n + 1
                task.wait(0.08)
                local got = readNumValue(b, propName)
                if got ~= nil and math.abs(tonumber(got) - tonumber(val)) > 0.001 then
                    pcall(function()
                        propRF:InvokeServer(rname, { b }, sval)
                    end)
                end
            end
            for propName, val in pairs(entry.bools) do
                local rname2 = BOOL_PROP_REMOTE[propName] or propName
                local cur = nil
                pcall(function()
                    local pv = b:FindFirstChild(propName) or b:FindFirstChild(propName, true)
                    if pv and pv:IsA("BoolValue") then cur = pv.Value end
                end)
                if cur ~= val then
                    pcall(function()
                        propRF:InvokeServer(rname2, { b })
                    end)
                    n = n + 1
                    task.wait(0.08)
                    local cur2 = nil
                    pcall(function()
                        local pv2 = b:FindFirstChild(propName) or b:FindFirstChild(propName, true)
                        if pv2 and pv2:IsA("BoolValue") then cur2 = pv2.Value end
                    end)
                    if cur2 ~= val then
                        pcall(function()
                            propRF:InvokeServer(rname2, { b }, tostring(val))
                        end)
                    end
                end
            end
        end
    end
    return n
end

local function getBlockCC(b)
    if TWO_PART[b.Name] then
        local any = false
        pcall(function()
            for _, d in ipairs(b:GetDescendants()) do
                if d:IsA("BasePart") and d.CanCollide then any = true end
            end
        end)
        return any
    end
    local pp = b:FindFirstChild("PPart")
    return pp and pp.CanCollide or false
end

local function setOtherPartsCC(b, v)
    pcall(function()
        for _, d in ipairs(b:GetDescendants()) do
            if d:IsA("BasePart") and d.Name ~= "PPart" then
                d.CanCollide = v
            end
        end
    end)
end

local function phaseCollision(entries)
    local prTool = getTool("PropertiesTool")
    local propRF = prTool and (prTool:FindFirstChild("SetPropertieRF") or prTool:FindFirstChild("RF"))
    if not propRF then return 0 end
    local ccOff, ccOn = {}, {}
    for _, entry in ipairs(entries) do
        local b = entry.placed
        if b and b:FindFirstChild("PPart") then
            local want = entry.cancollide and true or false
            if getBlockCC(b) ~= want then
                if want then
                    ccOn[#ccOn + 1] = b
                else
                    ccOff[#ccOff + 1] = b
                end
            end
        end
    end
    local n = 0
    for _, list in ipairs({ ccOff, ccOn }) do
        for i = 1, #list, 40 do
            if State.stopBuild then break end
            local chunk = {}
            for j = i, math.min(i + 39, #list) do
                chunk[#chunk + 1] = list[j]
            end
            pcall(function() propRF:InvokeServer("Collision", chunk) end)
            n = n + #chunk
            task.wait(0.1)
        end
    end
    if n == 0 then return 0 end
    for _, entry in ipairs(entries) do
        local b = entry.placed
        if b and TWO_PART[entry.name] and b:FindFirstChild("PPart") then
            setOtherPartsCC(b, entry.cancollide and true or false)
        end
    end
    task.wait(0.2)
    for _, entry in ipairs(entries) do
        if State.stopBuild then break end
        local b = entry.placed
        if b and b:FindFirstChild("PPart") then
            local want = entry.cancollide and true or false
            if getBlockCC(b) ~= want then
                pcall(function() propRF:InvokeServer("Collision", { b }, tostring(want)) end)
                task.wait(0.1)
                if getBlockCC(b) ~= want then
                    pcall(function() propRF:InvokeServer("Collision", { b }) end)
                    task.wait(0.1)
                end
                if TWO_PART[entry.name] then
                    setOtherPartsCC(b, want)
                end
            end
        end
    end
    return n
end

local function phaseBinds(entries)
    local bTool = getTool("BindTool")
    local bindRF = bTool and bTool:FindFirstChild("RF")
    if not bindRF then return 0 end
    local idToNew = {}
    for _, entry in ipairs(entries) do
        if entry.placed and entry.placed.Parent then
            idToNew[entry.id] = entry.placed
        end
    end
    local done = 0
    for _, entry in ipairs(entries) do
        if State.stopBuild then break end
        local ctrl = entry.placed
        if ctrl and ctrl.Parent and #entry.binds > 0 then
            local keyedActs, keyedKeys, unkeyedActs = {}, {}, {}
            local isSeat = isSeatController(ctrl)
            for _, row in ipairs(entry.binds) do
                local tid, portName, key = row[1], row[2], row[3]
                local target = idToNew[tid]
                if target then
                    local action = nil
                    local pa = PORT_ACTIONS[target.Name]
                    if pa and pa[portName] then
                        action = pa[portName]
                    else
                        local pv = target:FindFirstChild(portName)
                        if pv then
                            local ac = pv:FindFirstChild("ActionName")
                            action = ac and tostring(ac.Value) or portName
                        end
                    end
                    if action then
                        local portObj = target:FindFirstChild(portName)
                        if portObj and key and key > 0 then
                            keyedActs[action] = keyedActs[action] or {}
                            table.insert(keyedActs[action], portObj)
                            keyedKeys[action] = key
                        elseif portObj then
                            unkeyedActs[action] = unkeyedActs[action] or {}
                            table.insert(unkeyedActs[action], portObj)
                        end
                    end
                end
            end
            local ok = false
            if next(keyedActs) then
                ok = pcall(function()
                    bindRF:InvokeServer(keyedActs, { ctrl }, keyedKeys, false, isSeat)
                end)
            end
            if next(unkeyedActs) then
                local ok2 = pcall(function()
                    bindRF:InvokeServer(unkeyedActs, { ctrl }, {}, false, false)
                end)
                ok = ok or ok2
            end
            if ok then done = done + 1 end
        end
    end
    return done
end

local function phaseActivate(entries)
    waitAlive()
    local n = 0
    for _, entry in ipairs(entries) do
        local b = entry.placed
        if b and b.Parent and CONTROLLER_NAMES[b.Name] then
            local pp = b:FindFirstChild("PPart")
            local cd = pp and pp:FindFirstChildOfClass("ClickDetector")
            if cd and typeof(fireclickdetector) == "function" then
                pcall(fireclickdetector, cd)
                n = n + 1
            end
        end
    end
    return n
end

local function clearZone()
    local f = ownBlocksFolder()
    if not f then return 0 end
    local delRF = nil
    local dTool = getTool("DeleteTool") or getTool("DeletingTool")
    if dTool then delRF = dTool:FindFirstChild("RF") end
    local n = 0
    for _, m in ipairs(f:GetChildren()) do
        if State.stopBuild then break end
        if m:IsA("Model") then
            if delRF then
                pcall(function() delRF:InvokeServer(m) end)
            end
            n = n + 1
            task.wait(0.05)
        end
    end
    return n
end

local function computeMissing(ana)
    local list = {}
    local counts = ana and ana.counts or {}
    for name, need in pairs(counts) do
        local have = getRealBlockCount(name)
        if have < need then
            list[#list + 1] = { name = name, need = need, have = have, missing = need - have }
        end
    end
    table.sort(list, function(a, b)
        return a.missing > b.missing
    end)
    return list
end

local function analyzeBuild(plrName)
    local entries = readBuild(plrName)
    if not entries then
        return nil
    end
    local counts = {}
    local mechCount = 0
    local minX, minY, minZ = math.huge, math.huge, math.huge
    local maxX, maxY, maxZ = -math.huge, -math.huge, -math.huge
    for _, e in ipairs(entries) do
        e.worldCF = e.cf
        counts[e.name] = (counts[e.name] or 0) + 1
        if CONTROLLER_NAMES[e.name] or isSeatController(e.model) then
            mechCount = mechCount + 1
        end
        local p = e.cf.Position
        local sx, sy, sz = p.X + e.size.X / 2, p.Y + e.size.Y / 2, p.Z + e.size.Z / 2
        local ex, ey, ez = p.X - e.size.X / 2, p.Y - e.size.Y / 2, p.Z - e.size.Z / 2
        if sx > maxX then maxX = sx end
        if sy > maxY then maxY = sy end
        if sz > maxZ then maxZ = sz end
        if ex < minX then minX = ex end
        if ey < minY then minY = ey end
        if ez < minZ then minZ = ez end
    end
    local sizeText = "0x0x0"
    if #entries > 0 then
        sizeText = string.format("%.0fx%.0fx%.0f", maxX - minX, maxY - minY, maxZ - minZ)
    end
    return {
        flat = entries,
        counts = counts,
        mechCount = mechCount,
        sizeText = sizeText,
    }
end

local function copyBuildMain(plrName, okMsg)
    local plr = Players:FindFirstChild(plrName)
    if not plr then
        setStatus("Игрок вышел — сделай АНАЛИЗ заново")
        return
    end
    local myZone = zoneOf(LocalPlayer)
    local theirZone = zoneOf(plr)
    if not myZone then
        setStatus("Не нашёл свою зону!")
        return
    end
    if not theirZone then
        setStatus("Не нашёл зону " .. plrName)
        return
    end
    State.building = true
    State.stopBuild = false
    State.seen = snapshotOwn()
    setStatus("Читаю постройку " .. plrName .. "...")
    local ok, entries = pcall(readBuild, plrName)
    if not ok or not entries or #entries == 0 then
        setStatus("У " .. plrName .. " нет блоков")
        State.building = false
        return
    end
    setStatus("Прочитал " .. #entries .. " блоков")
    local counts = {}
    for _, e in ipairs(entries) do
        counts[e.name] = (counts[e.name] or 0) + 1
    end
    State.missing = computeMissing({ counts = counts })
    if #State.missing > 0 then
        setStatus("Не хватает " .. #State.missing .. " видов — докупи зелёными кнопками, ставлю что есть (блоки в твоей зоне тоже считаются занятыми)")
    end
    local placed, failed = phasePlace(entries, myZone, theirZone)
    setStatus("Поставлено " .. placed .. "/" .. #entries)
    if State.stopBuild then
        setStatus("Остановлено. Поставлено " .. placed)
        State.building = false
        return
    end
    setStatus("Масштаб...")
    phaseScale(entries)
    setStatus("Краска...")
    phasePaint(entries)
    setStatus("Свойства...")
    phaseProps(entries)
    setStatus("Коллизия...")
    phaseCollision(entries)
    setStatus("Якоря верёвок...")
    fixTwoPartAnchors(entries)
    setStatus("Механизмы...")
    local nb = phaseBinds(entries)
    setStatus("Биндов: " .. nb)
    phaseActivate(entries)
    local leftN = 0
    for _ in pairs(failed or {}) do
        leftN = leftN + 1
    end
    if leftN > 0 then
        setStatus("Готово. Блоков не встало: " .. leftN)
    else
        setStatus((okMsg or "ГОТОВО") .. " Поставлено " .. placed .. " блоков")
    end
    State.building = false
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
    return getRealBlockCount(name)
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
            State.stopBuild = false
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

local clearBtn = new("TextButton", {
    Size = UDim2.new(1, 0, 0, 30),
    Position = UDim2.new(0, 0, 0, 0),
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
    Position = UDim2.new(0, 0, 0, 38),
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
    Position = UDim2.new(0, 0, 0, 76),
    BackgroundTransparency = 1,
    Text = "Очищает твою зону от блоков. СТОП останавливает копирование и билд.",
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
    State.stopBuild = true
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
    buildBtn.AutoButtonColor = not v
end

local function runAsync(fn)
    task.spawn(function()
        setBusy(true)
        State.stopBuild = false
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
        local ana = analyzeBuild(selectedPlr.Name)
        if not ana or #ana.flat == 0 then
            setStatus("У игрока нет блоков или зона пуста")
            State.analysis = nil
            State.missing = {}
            rebuildMissing()
            statLbl.Text = "Нет данных"
            return
        end
        State.analysis = ana
        State.analysisPlr = selectedPlr.Name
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
        copyBuildMain(State.analysisPlr, "КОПИРОВАНИЕ ГОТОВО!")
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
        copyBuildMain(State.analysisPlr, "БИЛД ГОТОВ!")
    end)
end)

clearBtn.MouseButton1Click:Connect(function()
    if State.busy then
        return
    end
    runAsync(function()
        local n = clearZone()
        setStatus("Удалено блоков: " .. n)
    end)
end)

stopBtn.MouseButton1Click:Connect(function()
    State.stopBuild = true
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
    State.stopBuild = true
    for _, c in ipairs(State.conns) do
        pcall(function()
            c:Disconnect()
        end)
    end
    State.conns = {}
    if State.gui then
        pcall(function()
            State.gui:Destroy()
        end)
    end
    getgenv().BABFT_DUPE_UNLOAD = nil
end

setStatus("[DUPE] Скрипт загружен " .. os.date("%H:%M:%S"))