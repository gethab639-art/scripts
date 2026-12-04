if game.PlaceId ~= 537413528 then
    game:GetService("Players").LocalPlayer:Kick("Запусти этот скрипт в игре Build A Boat For Treasure!")
    return
end

pcall(setfpscap, 999)
warn("[BABFT PRO v10.10] запускаюсь...")

local Players      = game:GetService("Players")
local VirtualUser  = game:GetService("VirtualUser")
local Lighting     = game:GetService("Lighting")
local UIS          = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer

pcall(function() game:GetService("CoreGui").BABFT_PRO_GUI:Destroy() end)
pcall(function() player:WaitForChild("PlayerGui", 5).BABFT_PRO_GUI:Destroy() end)

local State = {
    farm      = false,
    farming   = false,
    god       = false,
    noclip    = false,
    infjump   = false,
    autoLeave = false,
    speed     = 16,
    jump      = 50,
    goldTarget= 5000,
    flySpeed  = 500,
    tpMode    = true,
    tpDelay   = 1.5,
    quiet     = false,
    building  = false,
    target    = "",
    runs      = 0,
    buildDelay= 0.08,
    unanchor  = false,
    copyMech  = true,
    copyProps = true,
    autoBuild = false,
    seen      = {},
    unloaded  = false,
    runTried  = false,
}

local MAX_BLOCKS = 500

local playerData = player:WaitForChild("Data", 15)
if not playerData then
    warn("[BABFT PRO] не дождался player.Data за 15с, продолжаю без него")
end

local ZONE_MAP = {
    black   = "BlackZone",
    blue    = "Really blueZone",
    green   = "CamoZone",
    red     = "Really redZone",
    white   = "WhiteZone",
    yellow  = "New YellerZone",
    magenta = "MagentaZone",
}

local function dl(urls, minSize)
    minSize = minSize or 10000
    for _, url in ipairs(urls) do
        local ok, body = pcall(function() return game:HttpGet(url) end)
        if ok and type(body) == "string" and #body > minSize then
            warn("[BABFT PRO] библиотека скачана: " .. url)
            return body
        end
        warn("[BABFT PRO] не скачалось: " .. url)
        task.wait(0.3)
    end
    return nil
end

local libSrc = dl({
    "https://raw.githubusercontent.com/deividcomsono/Obsidian/refs/heads/main/Library.lua",
    "https://cdn.jsdelivr.net/gh/deividcomsono/Obsidian@main/Library.lua",
    "https://raw.githack.com/deividcomsono/Obsidian/main/Library.lua",
    "https://cdn.statically.io/gh/deividcomsono/Obsidian/main/Library.lua",
}, 50000)
local okLib, Library = false, nil
if libSrc then
    local fn = loadstring(libSrc)
    if fn then
        okLib, Library = pcall(fn)
        if not okLib then
            warn("[BABFT PRO] ошибка внутри библиотеки: " .. tostring(Library))
        end
    else
        warn("[BABFT PRO] loadstring недоступен в твоём экзекуторе")
    end
else
    warn("[BABFT PRO] все зеркала библиотеки недоступны — проверь интернет/VPN")
end
if not okLib or type(Library) ~= "table" then
    player:Kick("Панель не загрузилась. Открой консоль (F9), посмотри последнюю строку [BABFT PRO] и запусти ещё раз")
    return
end
warn("[BABFT PRO] библиотека загрузилась, создаю окно...")

local THEMES = {
    ["Серая"] = {
        light = true,
        Background = {188, 190, 194},
        Main = {208, 210, 214},
        Accent = {90, 96, 104},
        Outline = {150, 153, 158},
        Font = {34, 36, 40},
    },
    ["Белая"] = {
        light = true,
        Background = {233, 235, 240},
        Main = {247, 248, 251},
        Accent = {60, 120, 216},
        Outline = {203, 208, 218},
        Font = {28, 30, 36},
    },
    ["Тёмная"] = {
        light = false,
        Background = {32, 34, 40},
        Main = {44, 47, 56},
        Accent = {88, 101, 242},
        Outline = {62, 66, 78},
        Font = {235, 237, 242},
    },
    ["Чёрная"] = {
        light = false,
        Background = {18, 18, 21},
        Main = {27, 27, 32},
        Accent = {0, 170, 160},
        Outline = {44, 44, 50},
        Font = {230, 230, 235},
    },
    ["Синяя"] = {
        light = false,
        Background = {24, 32, 50},
        Main = {33, 45, 70},
        Accent = {70, 130, 240},
        Outline = {52, 64, 92},
        Font = {228, 238, 252},
    },
    ["Красная"] = {
        light = false,
        Background = {40, 20, 22},
        Main = {54, 26, 30},
        Accent = {220, 60, 60},
        Outline = {74, 38, 42},
        Font = {245, 230, 232},
    },
    ["Оранжевая"] = {
        light = false,
        Background = {42, 30, 20},
        Main = {56, 40, 26},
        Accent = {240, 130, 40},
        Outline = {78, 56, 38},
        Font = {250, 238, 226},
    },
    ["Зелёная"] = {
        light = false,
        Background = {20, 34, 24},
        Main = {28, 46, 32},
        Accent = {60, 180, 90},
        Outline = {40, 62, 46},
        Font = {228, 244, 232},
    },
    ["Розовая"] = {
        light = false,
        Background = {38, 24, 32},
        Main = {50, 32, 42},
        Accent = {230, 90, 160},
        Outline = {70, 46, 60},
        Font = {246, 232, 240},
    },
    ["Жёлтая"] = {
        light = false,
        Background = {40, 36, 18},
        Main = {54, 48, 24},
        Accent = {230, 200, 50},
        Outline = {76, 68, 34},
        Font = {248, 244, 224},
    },
}

local savedTheme = "Серая"
pcall(function()
    if getgenv().BABFT_THEME and THEMES[getgenv().BABFT_THEME] then
        savedTheme = getgenv().BABFT_THEME
    end
end)

if type(Library.Scheme) == "table" then
    pcall(function()
        local t = THEMES[savedTheme]
        Library.IsLightTheme = t.light
        Library.Scheme.BackgroundColor = Color3.fromRGB(table.unpack(t.Background))
        Library.Scheme.MainColor = Color3.fromRGB(table.unpack(t.Main))
        Library.Scheme.AccentColor = Color3.fromRGB(table.unpack(t.Accent))
        Library.Scheme.OutlineColor = Color3.fromRGB(table.unpack(t.Outline))
        Library.Scheme.FontColor = Color3.fromRGB(table.unpack(t.Font))
    end)
end

local Window = Library:CreateWindow({
    Title = "BABFT PRO",
    Footer = "v10.10 | без ключа",
    NotifySide = "Right",
    ShowCustomCursor = false,
    Size = UDim2.fromOffset(480, 310),
})

local lastTheme = savedTheme

local function findLibGui()
    local candidates = {}
    pcall(function()
        if Library.ScreenGui then
            table.insert(candidates, Library.ScreenGui)
        end
    end)
    pcall(function()
        if Window.ScreenGui then
            table.insert(candidates, Window.ScreenGui)
        end
    end)
    local parents = {}
    pcall(function() table.insert(parents, game:GetService("CoreGui")) end)
    pcall(function()
        if typeof(gethui) == "function" then
            table.insert(parents, gethui())
        end
    end)
    pcall(function() table.insert(parents, player:FindFirstChild("PlayerGui")) end)
    for _, par in ipairs(parents) do
        pcall(function()
            for _, g in ipairs(par:GetChildren()) do
                if g:IsA("ScreenGui") then
                    table.insert(candidates, g)
                end
            end
        end)
    end
    for _, g in ipairs(candidates) do
        local found = false
        pcall(function()
            for _, d in ipairs(g:GetDescendants()) do
                if d:IsA("TextLabel") and d.Text == "BABFT PRO" then
                    found = true
                    return
                end
            end
        end)
        if found then return g end
    end
    return candidates[1]
end

local function applyThemeLive(name)
    local t = THEMES[name]
    if not t then return end
    local old = THEMES[lastTheme] or THEMES["Серая"]
    local oldBG = Color3.fromRGB(table.unpack(old.Background))
    local oldMain = Color3.fromRGB(table.unpack(old.Main))
    local oldAccent = Color3.fromRGB(table.unpack(old.Accent))
    local oldOutline = Color3.fromRGB(table.unpack(old.Outline))
    local oldFont = Color3.fromRGB(table.unpack(old.Font))
    local newBG = Color3.fromRGB(table.unpack(t.Background))
    local newMain = Color3.fromRGB(table.unpack(t.Main))
    local newAccent = Color3.fromRGB(table.unpack(t.Accent))
    local newOutline = Color3.fromRGB(table.unpack(t.Outline))
    local newFont = Color3.fromRGB(table.unpack(t.Font))
    pcall(function()
        Library.IsLightTheme = t.light
        Library.Scheme.BackgroundColor = newBG
        Library.Scheme.MainColor = newMain
        Library.Scheme.AccentColor = newAccent
        Library.Scheme.OutlineColor = newOutline
        Library.Scheme.FontColor = newFont
    end)
    local gui = findLibGui()
    if gui then
        local function mapColor(c)
            if c == oldBG then return newBG end
            if c == oldMain then return newMain end
            if c == oldAccent then return newAccent end
            if c == oldOutline then return newOutline end
            return nil
        end
        for _, d in ipairs(gui:GetDescendants()) do
            pcall(function()
                if d:IsA("GuiObject") then
                    local nc = mapColor(d.BackgroundColor3)
                    if nc then
                        d.BackgroundColor3 = nc
                    end
                end
                if d:IsA("TextLabel") or d:IsA("TextButton") or d:IsA("TextBox") then
                    local nc = mapColor(d.TextColor3)
                    if nc then
                        d.TextColor3 = nc
                    end
                end
                if d:IsA("UIStroke") then
                    local nc = mapColor(d.Color)
                    if nc then
                        d.Color = nc
                    end
                end
                if d:IsA("ImageLabel") or d:IsA("ImageButton") then
                    local nc = mapColor(d.ImageColor3)
                    if nc then
                        d.ImageColor3 = nc
                    end
                end
            end)
        end
    end
    lastTheme = name
    pcall(function() getgenv().BABFT_THEME = name end)
end

local Tabs = {
    Farm = Window:AddTab("Фарм", "zap"),
    Copy = Window:AddTab("Копия", "hammer"),
    Misc = Window:AddTab("Игрок", "user"),
    Settings = Window:AddTab("Настройки", "settings"),
}

local function claimGold()
    pcall(function() workspace.ClaimRiverResultsGold:FireServer() end)
end

local lastStatus = "Готов к работе"
local StatusLabel = nil

local function setStatus(text)
    lastStatus = text
    if StatusLabel then
        pcall(function() StatusLabel:SetText(text) end)
    end
end

local function notify(text, dur)
    if State.quiet then return end
    dur = dur or 3
    local ok = pcall(function() Library:Notify(text, dur) end)
    if not ok then
        pcall(function()
            Library:Notify({Title = "BABFT PRO", Content = text, Duration = dur})
        end)
    end
end

local function getRealGold()
    if playerData and playerData:FindFirstChild("Gold") then
        return playerData.Gold.Value
    end
    return 0
end

local function getBlockAmount(name)
    if playerData then
        local v = playerData:FindFirstChild(name)
        if v and v:IsA("ValueBase") then
            local ok, val = pcall(function() return v.Value end)
            if ok and type(val) == "number" then return val end
        end
    end
    return 9
end

local function waitAlive(timeout)
    local deadline = os.clock() + (timeout or 30)
    while os.clock() < deadline do
        local char = player.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum and hum.Health > 0 and char:FindFirstChild("HumanoidRootPart") then
            return true
        end
        task.wait(0.2)
    end
    return false
end

local function getTool(name)
    local char = player.Character
    local t = char and char:FindFirstChild(name)
    if t then return t end
    local bp = player:FindFirstChild("Backpack")
    t = bp and bp:FindFirstChild(name)
    if t and char and char:FindFirstChildOfClass("Humanoid") then
        pcall(function() char.Humanoid:EquipTool(t) end)
        local deadline = os.clock() + 2
        while os.clock() < deadline do
            local c = player.Character
            t = c and c:FindFirstChild(name)
            if t then return t end
            task.wait(0.05)
        end
    end
    return t
end

local function zoneOf(plr)
    if not plr then return nil end
    local teamColor = nil
    pcall(function() teamColor = plr.TeamColor end)
    if teamColor then
        for _, v in ipairs(workspace:GetChildren()) do
            local tc = v:FindFirstChild("TeamColor")
            if tc and tostring(tc.Value) == tostring(teamColor) then
                return v
            end
        end
    end
    local teamName = ""
    pcall(function() if plr.Team then teamName = plr.Team.Name end end)
    local zn = ZONE_MAP[teamName]
    if zn then
        local z = workspace:FindFirstChild(zn)
        if z then return z end
    end
    local fallback = workspace:FindFirstChild(teamName .. "Zone")
    if fallback then return fallback end
    return workspace:FindFirstChild("BlackZone")
end

local function ownBlocksFolder()
    local f = workspace:FindFirstChild("Blocks")
    return f and f:FindFirstChild(player.Name)
end

local function markSeen()
    State.seen = {}
    local f = ownBlocksFolder()
    if f then
        for _, m in ipairs(f:GetChildren()) do
            State.seen[m] = true
        end
    end
end

local function findNewBlock()
    local f = ownBlocksFolder()
    if not f then return nil end
    for _, m in ipairs(f:GetChildren()) do
        if m:IsA("Model") and not State.seen[m] then
            State.seen[m] = true
            return m
        end
    end
    return nil
end

local function placeBlock(name, worldCF, anchored, zone)
    zone = zone or zoneOf(player)
    if not zone then
        zone = workspace:FindFirstChild("BlackZone")
    end
    if not zone then return nil end
    local tool = getTool("BuildingTool")
    if not (tool and tool:FindFirstChild("RF")) then
        return nil
    end
    local rel = CFrame.new()
    pcall(function() rel = zone.CFrame:ToObjectSpace(worldCF) end)
    local amount = getBlockAmount(name)
    local ok = pcall(function()
        tool.RF:InvokeServer(name, amount, zone, rel, anchored and true or false, worldCF, false)
    end)
    if not ok then return nil end
    local deadline = os.clock() + 0.45
    while os.clock() < deadline do
        local m = findNewBlock()
        if m then return m end
        task.wait(0.03)
    end
    return nil
end

local function rescaleBlock(model, newSize, worldCF)
    local tool = getTool("ScalingTool")
    if not (tool and tool:FindFirstChild("RF")) then return end
    pcall(function()
        tool.RF:InvokeServer(model, newSize, worldCF)
    end)
end

local function paintBlock(model, color)
    local tool = getTool("PaintingTool")
    if not (tool and tool:FindFirstChild("RF")) then return false end
    local ok = pcall(function()
        tool.RF:InvokeServer({ { model, color } })
    end)
    if not ok then return false end
    local pp = model:FindFirstChild("PPart")
    local deadline = os.clock() + 0.4
    while os.clock() < deadline do
        local p2 = model:FindFirstChild("PPart")
        if p2 and p2.Color == color then return true end
        task.wait(0.04)
    end
    return false
end

local MECH_NAMES = { Hinge=true, Spring=true, Motor=true, Servo=true, ["Motor Servo"]=true, Piston=true, Rod=true, Winch=true, Propeller=true, Turbine=true, Wheel=true, Turret=true }
local JOINT_CLASSES = { Snap=true, Weld=true, WeldConstraint=true, Motor6D=true }
local CONSTRAINT_CLASSES = { HingeConstraint=true, SpringConstraint=true, RodConstraint=true, PrismaticConstraint=true, BallSocketConstraint=true, CylindricalConstraint=true }

local function hasConstraints(model)
    local found = false
    pcall(function()
        for _, d in ipairs(model:GetDescendants()) do
            if CONSTRAINT_CLASSES[d.ClassName] then found = true break end
        end
    end)
    return found
end

local function isMechBlock(model)
    if MECH_NAMES[model.Name] then return true end
    return hasConstraints(model)
end

local function otherPartOf(j, ownPart)
    local cn = j.ClassName
    if JOINT_CLASSES[cn] then
        if j.Part0 == ownPart then return j.Part1 end
        if j.Part1 == ownPart then return j.Part0 end
    elseif CONSTRAINT_CLASSES[cn] then
        local a0, a1 = j.Attachment0, j.Attachment1
        if a0 and a0.Parent == ownPart then return a1 and a1.Parent end
        if a1 and a1.Parent == ownPart then return a0 and a0.Parent end
    end
    return nil
end

local function findConnectedBlocks(mech, folder)
    local pp = mech:FindFirstChild("PPart")
    if not pp then return {} end
    local out, seen = {}, {}
    pcall(function()
        for _, d in ipairs(mech:GetDescendants()) do
            if JOINT_CLASSES[d.ClassName] or CONSTRAINT_CLASSES[d.ClassName] then
                local other = otherPartOf(d, pp)
                if other and other:IsA("BasePart") and other ~= pp then
                    local m = other.Parent
                    if m and m:IsA("Model") and m ~= mech and m.Parent == folder and m:FindFirstChild("PPart") and not seen[m] then
                        seen[m] = true
                        table.insert(out, m)
                    end
                end
            end
        end
    end)
    return out
end

local function linkExists(mech, target)
    local tp = target:FindFirstChild("PPart")
    local mp = mech:FindFirstChild("PPart")
    if not (tp and mp) then return false end
    local found = false
    pcall(function()
        for _, d in ipairs(mech:GetDescendants()) do
            if JOINT_CLASSES[d.ClassName] or CONSTRAINT_CLASSES[d.ClassName] then
                local other = otherPartOf(d, mp)
                if other and other:IsA("BasePart") and other:IsDescendantOf(target) then found = true break end
            end
        end
    end)
    return found
end

local function findWrenchTool()
    local t = getTool("Wrench")
    if t then return t end
    local bp = player:FindFirstChild("Backpack")
    local char = player.Character
    local found = nil
    local function scan(c)
        for _, tool in ipairs(c:GetChildren()) do
            if tool:IsA("Tool") and string.find(string.lower(tool.Name), "wrench", 1, true) then
                found = tool
                return true
            end
        end
        return false
    end
    if bp and scan(bp) and char and char:FindFirstChildOfClass("Humanoid") then
        pcall(function() char.Humanoid:EquipTool(found) end)
        task.wait(0.2)
        local c2 = player.Character
        found = c2 and c2:FindFirstChild(found.Name) or found
    end
    return found
end

local WRENCH_PATTERN = nil
local function wrenchRemote(tool)
    local r = tool:FindFirstChild("RF") or tool:FindFirstChildOfClass("RemoteFunction")
    if r then return r, false end
    return tool:FindFirstChildOfClass("RemoteEvent"), true
end

local function tryWrenchCall(tool, mech, target, pi)
    local r, isEvent = wrenchRemote(tool)
    if not r then return end
    local mp = mech:FindFirstChild("PPart")
    local tp = target:FindFirstChild("PPart")
    if pi == 1 then
        if isEvent then r:FireServer(mech, target) else r:InvokeServer(mech, target) end
    elseif pi == 2 and mp and tp then
        if isEvent then r:FireServer(mp, tp) else r:InvokeServer(mp, tp) end
    elseif pi == 3 then
        if isEvent then r:FireServer({{mech, target}}) else r:InvokeServer({{mech, target}}) end
    end
end

local function wrenchPair(mech, target)
    if linkExists(mech, target) then return true end
    local tool = findWrenchTool()
    if not tool then return false end
    local patterns = WRENCH_PATTERN and { WRENCH_PATTERN } or { 1, 2, 3 }
    for _, pi in ipairs(patterns) do
        if pcall(tryWrenchCall, tool, mech, target, pi) then
            local deadline = os.clock() + 0.35
            while os.clock() < deadline do
                if linkExists(mech, target) then
                    WRENCH_PATTERN = pi
                    return true
                end
                task.wait(0.05)
            end
        end
    end
    return linkExists(mech, target)
end

local function getPropertiesTool()
    return getTool("PropertiesTool")
end

local function setBlockProp(model, propName, value)
    local tool = getPropertiesTool()
    if not tool then return false end
    local rf = tool:FindFirstChild("SetPropertieRF") or tool:FindFirstChildOfClass("RemoteFunction")
    if not rf then return false end
    if value ~= nil then
        local ok = pcall(function() rf:InvokeServer(propName, { model }, value) end)
        if ok then return true end
    end
    return pcall(function() rf:InvokeServer(propName, { model }) end)
end

local function readBlockProps(model)
    local pr = {}
    local pp = model:FindFirstChild("PPart")
    if pp then
        pr.transparency = pp.Transparency
        pr.collide = pp.CanCollide
        pr.shadow = pp.CastShadow
        pcall(function()
            if pp.CustomPhysicalProperties then
                pr.density = pp.CustomPhysicalProperties.Density
            end
        end)
    end
    pr.attrs = {}
    pcall(function()
        for k, v in pairs(model:GetAttributes()) do
            pr.attrs[k] = v
        end
    end)
    return pr
end

local function applyBlockProps(model, pr)
    local pp = model:FindFirstChild("PPart")
    if pp then
        if pr.transparency and pr.transparency > 0.01 and math.abs(pp.Transparency - pr.transparency) > 0.01 then
            local steps = math.ceil(pr.transparency / 0.25)
            for _ = 1, steps do
                setBlockProp(model, "Transparency")
                task.wait(0.05)
            end
            local p2 = model:FindFirstChild("PPart")
            if p2 and p2.Transparency > pr.transparency + 0.1 then
                setBlockProp(model, "Transparency")
            end
        end
        if pr.collide == false and pp.CanCollide ~= false then
            setBlockProp(model, "Collision")
        end
        if pr.shadow == false and pp.CastShadow ~= false then
            setBlockProp(model, "Shadow")
            local p3 = model:FindFirstChild("PPart")
            if p3 and p3.CastShadow ~= false then
                setBlockProp(model, "CastShadow")
            end
        end
        if pr.density and pr.density > 0 then
            setBlockProp(model, "Density", pr.density)
        end
    end
    if pr.attrs then
        for k, v in pairs(pr.attrs) do
            setBlockProp(model, k, v)
        end
    end
end

local buildMat = "Wood"

local function buildPreset(kind)
    if State.building then
        notify("Уже строю, подожди...", 3)
        return
    end
    local zone = zoneOf(player)
    if not zone then
        notify("Не нашёл твою зону", 3)
        return
    end
    if not waitAlive(20) then
        notify("Персонаж мёртв, не могу строить", 3)
        return
    end
    State.building = true
    markSeen()
    local base = zone.CFrame
    local placed = 0
    local function put(dx, dy, dz)
        if placed >= MAX_BLOCKS or not State.building or State.unloaded then return end
        local m = placeBlock(buildMat, base * CFrame.new(dx, dy, dz), true, zone)
        if m then
            placed = placed + 1
        end
        task.wait(State.buildDelay)
    end
    if kind == "Плот 5x5" then
        for x = -2, 2 do
            for z = -2, 2 do
                put(x * 4, 2, z * 4)
            end
        end
    elseif kind == "Круг" then
        for a = 0, 345, 15 do
            local rad = math.rad(a)
            local dx = math.floor(math.cos(rad) * 2 + 0.5) * 4
            local dz = math.floor(math.sin(rad) * 2 + 0.5) * 4
            put(dx, 2, dz)
        end
    elseif kind == "Стена" then
        for x = -2, 2 do
            for y = 0, 3 do
                put(x * 4, 2 + y * 4, -8)
            end
        end
    elseif kind == "Башня 3x3" then
        for y = 0, 4 do
            for x = -1, 1 do
                for z = -1, 1 do
                    put(x * 4, 2 + y * 4, z * 4)
                end
            end
        end
    elseif kind == "Дорожка 3x10" then
        for z = 0, 9 do
            for x = -1, 1 do
                put(x * 4, 2, z * 4)
            end
        end
    end
    State.building = false
    setStatus("Быстрая постройка: " .. placed .. " блоков (" .. kind .. ")")
    notify("Готово: " .. placed .. " блоков", 3)
end

local function snapshotBuild(plrName)
    local f = workspace:FindFirstChild("Blocks")
    f = f and f:FindFirstChild(plrName)
    if not f then return nil end
    local blocks = {}
    for _, m in ipairs(f:GetChildren()) do
        if m:IsA("Model") and m:FindFirstChild("PPart") then
            local p = m.PPart
            local cf = p.CFrame
            local comps = {cf:GetComponents()}
            local col = p.Color
            local props = nil
            if State.copyProps then
                props = readBlockProps(m)
            end
            table.insert(blocks, {
                name = m.Name,
                model = m,
                cf = comps,
                size = {p.Size.X, p.Size.Y, p.Size.Z},
                color = {col.R, col.G, col.B},
                anchored = p.Anchored,
                props = props,
            })
        end
    end
    table.sort(blocks, function(a, b)
        return a.cf[2] < b.cf[2]
    end)
    local idxByModel = {}
    for i, b in ipairs(blocks) do
        idxByModel[b.model] = i
    end
    local conn = {}
    for i, b in ipairs(blocks) do
        if isMechBlock(b.model) then
            for _, other in ipairs(findConnectedBlocks(b.model, f)) do
                local j = idxByModel[other]
                if j and j ~= i then
                    table.insert(conn, {a = i, b = j})
                end
            end
        end
    end
    blocks.conn = conn
    return blocks
end

local function countBlocks(plrName)
    local f = workspace:FindFirstChild("Blocks")
    f = f and f:FindFirstChild(plrName)
    if not f then return 0 end
    local n = 0
    for _, m in ipairs(f:GetChildren()) do
        if m:IsA("Model") then n = n + 1 end
    end
    return n
end

local function buildFromSnapshot(blocks, myZone, theirZone)
    if not blocks or #blocks == 0 then return 0 end
    State.building = true
    markSeen()
    local used = {}
    local placedCount = 0
    local placed = {}
    local function tryPlace(b)
        local have = getBlockAmount(b.name)
        local u = used[b.name] or 0
        if u >= have then return nil end
        local cf = CFrame.new(table.unpack(b.cf))
        if myZone and theirZone then
            cf = myZone.CFrame * theirZone.CFrame:ToObjectSpace(cf)
        end
        local wantAnchored = b.anchored
        if State.unanchor then
            wantAnchored = false
        end
        local model = placeBlock(b.name, cf, wantAnchored, myZone)
        if model then
            used[b.name] = u + 1
            placedCount = placedCount + 1
            local sz = Vector3.new(table.unpack(b.size))
            local pp = model:FindFirstChild("PPart")
            if pp and (math.abs(sz.X - pp.Size.X) > 0.05 or math.abs(sz.Y - pp.Size.Y) > 0.05 or math.abs(sz.Z - pp.Size.Z) > 0.05) then
                rescaleBlock(model, sz, cf)
            end
            if State.copyProps and b.props then
                applyBlockProps(model, b.props)
            end
            if b.color then
                local wantCol = Color3.new(b.color[1], b.color[2], b.color[3])
                local p4 = model:FindFirstChild("PPart")
                if not p4 or p4.Color ~= wantCol then
                    paintBlock(model, wantCol)
                end
            end
        end
        return model
    end
    for idx, b in ipairs(blocks) do
        if not State.building or State.unloaded then break end
        if placedCount >= MAX_BLOCKS then break end
        setStatus("Строю: " .. placedCount .. " / " .. #blocks)
        local pm = tryPlace(b)
        if pm then
            placed[idx] = pm
            task.wait(State.buildDelay)
        else
            task.wait(0.05)
        end
    end
    local missing = {}
    for idx, b in ipairs(blocks) do
        if not placed[idx] then
            table.insert(missing, idx)
        end
    end
    local pass = 0
    while #missing > 0 and pass < 2 and State.building and not State.unloaded and placedCount < MAX_BLOCKS do
        pass = pass + 1
        setStatus("Проверка: достраиваю " .. #missing .. " блоков (" .. pass .. "/2)")
        local still = {}
        for _, idx in ipairs(missing) do
            if not State.building or State.unloaded or placedCount >= MAX_BLOCKS then break end
            local pm = tryPlace(blocks[idx])
            if pm then
                placed[idx] = pm
                task.wait(State.buildDelay)
            else
                table.insert(still, idx)
            end
        end
        missing = still
    end
    local connDone, connTotal = 0, 0
    if State.copyMech and blocks.conn and #blocks.conn > 0 then
        connTotal = #blocks.conn
        if not findWrenchTool() then
            notify("Гаечный ключ не найден в инвентаре!", 4)
        else
            setStatus("Подключаю механизмы гаечным ключом...")
            for _, c in ipairs(blocks.conn) do
                if not State.building or State.unloaded then break end
                local mA, mB = placed[c.a], placed[c.b]
                if mA and mB then
                    if wrenchPair(mA, mB) then
                        connDone = connDone + 1
                    end
                    task.wait(0.15)
                end
            end
        end
    end
    State.building = false
    setStatus("Поставлено: " .. placedCount .. " / " .. #blocks)
    notify("Постройка готова: " .. placedCount .. " блоков", 3)
    if connTotal > 0 then
        setStatus("Механизмы: " .. connDone .. " / " .. connTotal)
        notify("Гаечный ключ: " .. connDone .. " / " .. connTotal .. " соединений", 4)
    end
    return placedCount
end

local function copyPlayerBuild(plrName)
    if State.building then
        setStatus("Уже строю, подожди...")
        return
    end
    if not waitAlive(20) then
        setStatus("Персонаж мёртв, не могу строить")
        return
    end
    setStatus("Сканирую постройку: " .. plrName)
    local blocks = snapshotBuild(plrName)
    if not blocks or #blocks == 0 then
        setStatus("У игрока " .. plrName .. " нет блоков")
        notify("У игрока нет блоков", 3)
        return
    end
    setStatus("Найдено блоков: " .. #blocks .. ". Начинаю копию...")
    local myZone = zoneOf(player)
    local theirZone = zoneOf(Players:FindFirstChild(plrName))
    buildFromSnapshot(blocks, myZone, theirZone)
end

local function copyBestBuild()
    local bestName = ""
    local bestCount = 0
    for _, pl in ipairs(Players:GetPlayers()) do
        if pl ~= player then
            local c = countBlocks(pl.Name)
            if c > bestCount then
                bestCount = c
                bestName = pl.Name
            end
        end
    end
    if bestName == "" then
        setStatus("На сервере нет чужих построек")
        notify("На сервере нет чужих построек", 3)
        return
    end
    setStatus("Лучшая постройка: " .. bestName .. " (" .. bestCount .. " блоков)")
    copyPlayerBuild(bestName)
end

local function applyGod()
    if not State.god then return end
    local char = player.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum then
        pcall(function()
            hum.MaxHealth = 1e9
            hum.Health = 1e9
        end)
    end
end

local function applyStats()
    local char = player.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum then
        pcall(function()
            hum.UseJumpPower = true
            hum.WalkSpeed = State.speed
            hum.JumpPower = State.jump
        end)
    end
end

player.Idled:Connect(function()
    pcall(function()
        VirtualUser:CaptureController()
        VirtualUser:ClickButton2(Vector2.new())
    end)
end)

player.CharacterAdded:Connect(function()
    task.wait(1)
    applyGod()
    applyStats()
    if State.farm then
        claimGold()
    end
end)

local FARM_WAYPOINTS = {
    Vector3.new(-49.6203003, 52.1805964, 668.363831),
    Vector3.new(-49.0358887, 44.6002235, 1283.07361),
    Vector3.new(-54.21815872192383, 61.31955337524414, 1362.96435546875),
    Vector3.new(-51.05792999267578, 58.07366180419922, 2137.30810546875),
    Vector3.new(-56.77909469604492, 53.95687484741211, 2907.669921875),
    Vector3.new(-60.69740676879883, 57.617332458496094, 3674.162841796875),
    Vector3.new(-54.92622375488281, 55.52228546142578, 4441.00341796875),
    Vector3.new(-56.729576110839844, 55.55670928955078, 5212.1337890625),
    Vector3.new(-56.330936431884766, 67.23455810546875, 5981.82958984375),
    Vector3.new(-54.3404541015625, 44.643558502197266, 6759.51904296875),
    Vector3.new(-52.860652923583984, 40.938262939453125, 7537.98193359375),
    Vector3.new(-39.3001823425293, 62.53487014770508, 8301.2998046875),
    Vector3.new(-45.933799743652344, 67.70562744140625, 8816.8271484375),
}

local CHEST_POS = Vector3.new(-55.7633247, -359.302094, 9496.33789)

local function getChestTrigger()
    local ok, trig = pcall(function()
        return workspace.BoatStages.NormalStages.TheEnd.GoldenChest.Trigger
    end)
    if ok and trig then return trig end
    local old = workspace:FindFirstChild("GoldenChest")
    if old then
        return old:FindFirstChild("Trigger") or old:FindFirstChild("Collider") or old
    end
    return nil
end

local function makeFarmPlatform()
    local p = Instance.new("Part")
    p.Name = "BABFTFarmPlat"
    p.Size = Vector3.new(8, 1, 8)
    p.Anchored = true
    p.CanCollide = true
    p.Transparency = 1
    p.Parent = workspace
    return p
end

local function tweenHRP(hrp, pos, speed, plat)
    local dist = (pos - hrp.Position).Magnitude
    local dur = math.max(dist / (speed or State.flySpeed), 0.05)
    local tw = TweenService:Create(hrp, TweenInfo.new(dur, Enum.EasingStyle.Linear), {CFrame = CFrame.new(pos)})
    local done = false
    tw.Completed:Connect(function()
        done = true
    end)
    tw:Play()
    local t0 = os.clock()
    while not done and os.clock() - t0 < dur + 5 do
        if not State.farm or State.unloaded then
            pcall(function() tw:Cancel() end)
            return false
        end
        local c = player.Character
        local h = c and c:FindFirstChild("HumanoidRootPart")
        if not h or h ~= hrp or hrp.Parent == nil then
            pcall(function() tw:Cancel() end)
            return false
        end
        if plat and h then
            pcall(function()
                plat.CFrame = h.CFrame - Vector3.new(0, 4.5, 0)
            end)
        end
        task.wait(0.03)
    end
    return done
end

local function holdChest(targetPos, maxHolds, isActive)
    local check = isActive or function() return true end
    local goldBefore = getRealGold()
    local sawRun = Lighting.ClockTime == 14
    local grace = os.clock() + (sawRun and (maxHolds or 20) * 2 or 8)
    while not State.unloaded and check() and os.clock() < grace do
        setStatus("Сундук: ТП...")
        local c = player.Character
        local h = c and c:FindFirstChild("HumanoidRootPart")
        if not h then
            return false
        end
        local trig = getChestTrigger()
        pcall(function()
            h.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
        end)
        if trig then
            pcall(function() h.CFrame = trig.CFrame end)
            pcall(function()
                firetouchinterest(h, trig, 0)
                task.wait(0.05)
                firetouchinterest(h, trig, 1)
            end)
        else
            pcall(function() h.CFrame = CFrame.new(targetPos) end)
        end
        claimGold()
        task.wait(0.3)
        if getRealGold() > goldBefore then
            return true
        end
        if Lighting.ClockTime == 14 then
            sawRun = true
            grace = os.clock() + (maxHolds or 20) * 2
        elseif sawRun then
            claimGold()
            task.wait(0.5)
            return true
        end
    end
    return false
end

local function getStagePart(i)
    local ok, part = pcall(function()
        return workspace.BoatStages.NormalStages["CaveStage" .. i].DarknessPart
    end)
    if ok and part and part:IsA("BasePart") then
        return part
    end
    return nil
end

local function flyRoute(targetPos)
    local char = player.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not hrp then
        return false
    end
    local plat = makeFarmPlatform()
    setStatus("Фарм: плывём по реке...")
    local ok = true
    for _, wp in ipairs(FARM_WAYPOINTS) do
        if not State.farm or State.unloaded then
            ok = false
            break
        end
        local c = player.Character
        local h = c and c:FindFirstChild("HumanoidRootPart")
        if not h then
            ok = false
            break
        end
        hrp = h
        local reached = tweenHRP(hrp, wp, State.flySpeed, plat)
        if not reached then
            ok = false
            break
        end
        claimGold()
        task.wait(0.25)
    end
    if ok then
        setStatus("Фарм: забираю сундук...")
        local c = player.Character
        local h = c and c:FindFirstChild("HumanoidRootPart")
        if h then
            hrp = h
            local dive = tweenHRP(hrp, targetPos, State.flySpeed, plat)
            if dive then
                ok = holdChest(targetPos, 20, function() return State.farm end)
            else
                ok = false
            end
        else
            ok = false
        end
    end
    if plat then
        pcall(function() plat:Destroy() end)
    end
    return ok
end

local function cleanupPlatforms()
    for _, v in ipairs(workspace:GetChildren()) do
        if v.Name == "BABFTFarmPlat" then
            pcall(function() v:Destroy() end)
        end
    end
end

local function farmRun()
    State.runTried = false
    cleanupPlatforms()
    if not waitAlive(30) then
        return false
    end
    if not State.farm or State.unloaded then
        return false
    end
    if State.autoBuild then
        setStatus("Автостройка плота...")
        local z0 = zoneOf(player)
        local c0 = player.Character
        local h0 = c0 and c0:FindFirstChild("HumanoidRootPart")
        if z0 and h0 then
            pcall(function()
                h0.CFrame = z0.CFrame + Vector3.new(0, 15, 0)
            end)
        end
        task.wait(1)
        buildPreset("Плот 5x5")
        if not State.farm or State.unloaded then
            cleanupPlatforms()
            return false
        end
    end
    setStatus("Фарм: жду начало прогона...")
    local runWait = 0
    while State.farm and not State.unloaded and Lighting.ClockTime ~= 14 and runWait < 35 do
        task.wait(0.5)
        runWait = runWait + 0.5
    end
    if not State.farm or State.unloaded then
        return false
    end
    State.runTried = true
    local runSeen = Lighting.ClockTime == 14
    if not runSeen then
        setStatus("Фарм: быстрый старт...")
    end
    local char = player.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not hrp then
        return false
    end
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum then
        pcall(function()
            hum.MaxHealth = 1e9
            hum.Health = 1e9
        end)
    end
    local chestCF = nil
    pcall(function()
        chestCF = workspace.BoatStages.NormalStages.TheEnd.GoldenChest.Trigger.CFrame
    end)
    local targetPos = CHEST_POS
    if chestCF then
        targetPos = chestCF.Position
    end
    local ok = true
    if State.tpMode then
        for i = 1, 10 do
            if not State.farm or State.unloaded then
                ok = false
                break
            end
            local c = player.Character
            local h = c and c:FindFirstChild("HumanoidRootPart")
            if not h then
                ok = false
                break
            end
            local hum0 = c and c:FindFirstChildOfClass("Humanoid")
            if hum0 and hum0.Health <= 0 then
                ok = false
                break
            end
            local part = getStagePart(i)
            if part then
                local basePos = part.CFrame.Position
                local platY = basePos.Y - 2.5
                local temp = nil
                pcall(function()
                    temp = Instance.new("Part")
                    temp.Name = "BABFTFarmPlat"
                    temp.Size = Vector3.new(8, 1, 8)
                    temp.Anchored = true
                    temp.CanCollide = true
                    temp.Transparency = 1
                    temp.Position = Vector3.new(basePos.X, platY, basePos.Z)
                    temp.Parent = workspace
                end)
                pcall(function()
                    h.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
                end)
                pcall(function()
                    h.CFrame = CFrame.new(basePos.X, platY + 4, basePos.Z)
                end)
                pcall(function()
                    h.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
                end)
                setStatus("Фарм: зона " .. i .. "/10 (стена)")
                local tEnd = os.clock() + math.max(State.tpDelay, 0.5)
                local died = false
                while os.clock() < tEnd do
                    if not State.farm or State.unloaded then break end
                    local c2 = player.Character
                    local h2 = c2 and c2:FindFirstChild("HumanoidRootPart")
                    local hum2 = c2 and c2:FindFirstChildOfClass("Humanoid")
                    if hum2 and hum2.Health <= 0 then
                        died = true
                        break
                    end
                    if h2 and temp then
                        pcall(function()
                            temp.Position = h2.Position - Vector3.new(0, 3.5, 0)
                        end)
                    end
                    task.wait(0.05)
                end
                if not died then
                    local c3 = player.Character
                    local h3 = c3 and c3:FindFirstChild("HumanoidRootPart")
                    if h3 and temp then
                        local deepY = basePos.Y - 2.5
                        pcall(function()
                            temp.Position = Vector3.new(basePos.X, deepY, basePos.Z + 200)
                        end)
                        pcall(function()
                            h3.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
                        end)
                        pcall(function()
                            h3.CFrame = CFrame.new(basePos.X, deepY + 4, basePos.Z + 200)
                        end)
                        pcall(function()
                            h3.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
                        end)
                        setStatus("Фарм: зона " .. i .. "/10 (внутри)")
                        local t2 = os.clock() + math.max(State.tpDelay, 0.5)
                        while os.clock() < t2 do
                            if not State.farm or State.unloaded then break end
                            local c4 = player.Character
                            local h4 = c4 and c4:FindFirstChild("HumanoidRootPart")
                            local hum4 = c4 and c4:FindFirstChildOfClass("Humanoid")
                            if hum4 and hum4.Health <= 0 then
                                died = true
                                break
                            end
                            if h4 and temp then
                                pcall(function()
                                    temp.Position = h4.Position - Vector3.new(0, 3.5, 0)
                                end)
                            end
                            task.wait(0.05)
                        end
                    end
                end
                claimGold()
                pcall(function() temp:Destroy() end)
                if died then
                    ok = false
                    break
                end
                if Lighting.ClockTime == 14 then
                    runSeen = true
                elseif runSeen then
                    ok = false
                    break
                end
            end
        end
        if ok then
            for i = 1, 2 do
                claimGold()
                task.wait(0.4)
            end
            setStatus("Все зоны собраны, ресет за золотом...")
            task.wait(1)
        end
    else
        ok = flyRoute(targetPos)
    end
    if ok then
        for i = 1, 3 do
            claimGold()
            task.wait(0.4)
        end
        setStatus("Прогон готов! Ресет...")
        task.wait(1)
        local c = player.Character
        local hum2 = c and c:FindFirstChildOfClass("Humanoid")
        if hum2 and hum2.Health > 0 then
            pcall(function() hum2.Health = 0 end)
        end
    end
    cleanupPlatforms()
    return ok
end

local function farmLoop()
    if State.farming then return end
    State.farming = true
    while State.farm and not State.unloaded do
        applyGod()
        setStatus("Фарм: новый прогон...")
        local ran, res = pcall(farmRun)
        local success = false
        if ran and res == true then
            success = true
        end
        if not ran then
            setStatus("Ошибка фарма: " .. tostring(res))
            task.wait(2)
        end
        if State.farm and not State.unloaded then
            if success then
                State.runs = State.runs + 1
                notify("Прогон " .. State.runs .. " готов", 3)
            elseif State.runTried then
                local c = player.Character
                local hum = c and c:FindFirstChildOfClass("Humanoid")
                if hum and hum.Health > 0 then
                    pcall(function() hum.Health = 0 end)
                end
            end
            State.runTried = false
            waitAlive(30)
            task.wait(1)
        end
    end
    State.farming = false
end

local function tpToZone()
    local zone = zoneOf(player)
    local char = player.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if zone and hrp then
        hrp.CFrame = zone.CFrame + Vector3.new(0, 15, 0)
        setStatus("Телепорт в свою зону")
    else
        setStatus("Не нашёл зону или персонажа")
    end
end

local TP_TEAM = {
    ["Чёрная зона"] = "BlackTeam",
    ["Синяя зона"] = "Really blueTeam",
    ["Зелёная зона"] = "CamoTeam",
    ["Красная зона"] = "Really redTeam",
    ["Белая зона"] = "WhiteTeam",
    ["Жёлтая зона"] = "New YellerTeam",
    ["Розовая зона"] = "MagentaTeam",
}

local TP_ZONE = {
    ["Чёрная зона"] = "BlackZone",
    ["Синяя зона"] = "Really blueZone",
    ["Зелёная зона"] = "CamoZone",
    ["Красная зона"] = "Really redZone",
    ["Белая зона"] = "WhiteZone",
    ["Жёлтая зона"] = "New YellerZone",
    ["Розовая зона"] = "MagentaZone",
}

local function tpToName(name)
    local char = player.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not hrp then
        setStatus("Нет персонажа")
        return
    end
    local cf = nil
    if name == "Сундук (конец)" then
        local trig = getChestTrigger()
        if trig then cf = trig.CFrame end
        if not cf then cf = CFrame.new(CHEST_POS) end
    elseif name == "Спавн" then
        local sp = workspace:FindFirstChild("SpawnLocation")
        if sp then cf = sp.CFrame end
        if not cf then
            local z = zoneOf(player)
            if z then cf = z.CFrame end
        end
    else
        local teamPart = nil
        pcall(function()
            teamPart = workspace.Teams[TP_TEAM[name]].Spawns.SpawnLocation
        end)
        if teamPart then
            cf = teamPart.CFrame
        else
            local z = workspace:FindFirstChild(TP_ZONE[name])
            if z then cf = z.CFrame end
        end
    end
    if cf then
        hrp.CFrame = cf + Vector3.new(0, 5, 0)
        setStatus("Телепорт: " .. name)
    else
        setStatus("Не нашёл: " .. name)
    end
end

local function getFirework()
    local remote = workspace:FindFirstChild("CheckCodeFunction")
    if not remote then
        notify("Ремоут кодов не найден", 3)
        return
    end
    setStatus("Получаю фейерверк...")
    task.spawn(function()
        local sent = false
        for attempt = 1, 3 do
            local ok = pcall(function()
                if remote:IsA("RemoteEvent") then
                    remote:FireServer("chillthrill709 was here")
                else
                    remote:InvokeServer("chillthrill709 was here")
                end
            end)
            if ok then
                sent = true
                break
            end
            task.wait(0.5)
        end
        if sent then
            setStatus("Фейерверк: код отправлен")
            notify("Код на фейерверк отправлен! Открой инвентарь блоков и найди Firework. Если нет — нажми кнопку ещё раз", 6)
        else
            setStatus("Фейерверк: ошибка")
            notify("Не получилось отправить код, попробуй ещё раз", 3)
        end
    end)
end

local BABFT_CODES = {
    {code = "hi", reward = "5 золота"},
    {code = "=D", reward = "5 золота"},
    {code = "=P", reward = "5 золота"},
    {code = "chillthrill709 was here", reward = "Фейерверк"},
    {code = "Squid Army", reward = "22 льда + 22 золота"},
    {code = "Be a big f00t print", reward = "Блоки"},
    {code = "Reindeer", reward = "Блок"},
}

local function sendCode(remote, code)
    local ok = pcall(function()
        if remote:IsA("RemoteEvent") then
            remote:FireServer(code)
        else
            remote:InvokeServer(code)
        end
    end)
    return ok
end

local function redeemAllCodes()
    task.spawn(function()
        local remote = workspace:FindFirstChild("CheckCodeFunction")
        if not remote then
            notify("Ремоут кодов не найден", 3)
            return
        end
        local sent = 0
        for i, c in ipairs(BABFT_CODES) do
            setStatus("Код " .. i .. "/" .. #BABFT_CODES .. ": " .. c.code .. "...")
            if sendCode(remote, c.code) then
                sent = sent + 1
            end
            task.wait(0.8)
        end
        setStatus("Коды: отправлено " .. sent .. "/" .. #BABFT_CODES)
        notify("Коды отправлены: " .. sent .. " из " .. #BABFT_CODES .. ". Если код уже активирован раньше — повторно он не начисляется", 6)
    end)
end

local function removeWater()
    local n = 0
    for _, v in ipairs(workspace:GetDescendants()) do
        if v:IsA("BasePart") and v.Name == "Water" then
            pcall(function() v.Parent = nil end)
            n = n + 1
        end
    end
    setStatus("Убрано частей воды: " .. n)
    notify("Убрано частей воды: " .. n, 3)
end

local function rejoinServer()
    setStatus("Перезаходжу на сервер...")
    task.wait(0.3)
    if #Players:GetPlayers() <= 1 then
        player:Kick("Перезаходжу...")
        task.wait(1)
        game:GetService("TeleportService"):Teleport(game.PlaceId, player)
    else
        game:GetService("TeleportService"):TeleportToPlaceInstance(game.PlaceId, game.JobId, player)
    end
end

local FarmBox  = Tabs.Farm:AddLeftGroupbox("Фарм золота")
local StatsBox = Tabs.Farm:AddRightGroupbox("Статистика")

StatusLabel = StatsBox:AddLabel("Статус: " .. lastStatus)
local GoldLabel = StatsBox:AddLabel("Золото: ...")
local RunsLabel = StatsBox:AddLabel("Прогонов: 0")

local startGold = getRealGold()

FarmBox:AddToggle("BABFTFarm", {
    Text = "Авто фарм",
    Default = false,
    Callback = function(v)
        State.farm = v
        if v then
            task.spawn(farmLoop)
        end
    end,
})

FarmBox:AddToggle("BABFTGod", {
    Text = "Год мод",
    Default = false,
    Callback = function(v)
        State.god = v
        if v then
            applyGod()
            notify("Год мод включён", 2)
        end
    end,
})

FarmBox:AddDropdown("BABFTFarmMode", {
    Values = {"Телепорт", "Полёт"},
    Default = "Телепорт",
    Multi = false,
    Text = "Режим фарма",
    Tooltip = "Телепорт быстрее, полёт надёжнее",
    Callback = function(v)
        State.tpMode = (v == "Телепорт")
    end,
})

FarmBox:AddSlider("BABFTTpDelay", {
    Text = "Задержка ТП",
    Default = 1.5,
    Min = 0.5,
    Max = 3,
    Rounding = 1,
    Suffix = "сек",
    Callback = function(v)
        State.tpDelay = v
    end,
})

FarmBox:AddSlider("BABFTFlySpeed", {
    Text = "Скорость полёта",
    Default = 500,
    Min = 150,
    Max = 1500,
    Rounding = 0,
    Suffix = "ст/с",
    Callback = function(v)
        State.flySpeed = v
    end,
})

FarmBox:AddToggle("BABFTAutoLeave", {
    Text = "Авто перезаход при золоте",
    Default = false,
    Callback = function(v)
        State.autoLeave = v
    end,
})

FarmBox:AddSlider("BABFTGoldTarget", {
    Text = "Цель золота",
    Default = 5000,
    Min = 1000,
    Max = 50000,
    Rounding = 0,
    Suffix = "золота",
    Callback = function(v)
        State.goldTarget = v
    end,
})

StatsBox:AddButton({
    Text = "Получить фейерверк",
    Func = getFirework,
})

StatsBox:AddButton({
    Text = "Убрать воду (нет урона)",
    Func = removeWater,
})

local CodesBox = Tabs.Farm:AddRightGroupbox("Коды")

CodesBox:AddLabel("hi, =D, =P — золото; Squid Army — лёд + золото; chillthrill709 was here — фейерверк; Be a big f00t print, Reindeer — блоки")

CodesBox:AddButton({
    Text = "Активировать все коды (7)",
    Func = redeemAllCodes,
})

local PickBox = Tabs.Copy:AddLeftGroupbox("Выбор игрока")
local ActBox  = Tabs.Copy:AddRightGroupbox("Действия")

local playerNames = {}
local nameMap = {}

local TargetDropdown = PickBox:AddDropdown("BABFTTarget", {
    Values = {"нет игроков"},
    Default = "нет игроков",
    Multi = false,
    Text = "Игрок",
    Tooltip = "Чью постройку копировать",
    Callback = function(v)
        if v and nameMap[v] then
            State.target = nameMap[v]
            setStatus("Цель: " .. v)
        end
    end,
})

local TEAM_RU = {
    black = "ЧЁРНЫЙ",
    blue = "СИНИЙ",
    ["really blue"] = "СИНИЙ",
    green = "ЗЕЛЁНЫЙ",
    camo = "ЗЕЛЁНЫЙ",
    red = "КРАСНЫЙ",
    ["really red"] = "КРАСНЫЙ",
    white = "БЕЛЫЙ",
    yellow = "ЖЁЛТЫЙ",
    ["new yeller"] = "ЖЁЛТЫЙ",
    magenta = "РОЗОВЫЙ",
    pink = "РОЗОВЫЙ",
    orange = "ОРАНЖЕВЫЙ",
    ["deep orange"] = "ОРАНЖЕВЫЙ",
    purple = "ФИОЛЕТОВЫЙ",
    violet = "ФИОЛЕТОВЫЙ",
    cyan = "ГОЛУБОЙ",
    teal = "БИРЮЗОВЫЙ",
    lime = "САЛАТОВЫЙ",
    brown = "КОРИЧНЕВЫЙ",
    gray = "СЕРЫЙ",
    grey = "СЕРЫЙ",
    ["dark stone grey"] = "СЕРЫЙ",
    ["medium stone grey"] = "СЕРЫЙ",
    ["light stone grey"] = "СЕРЫЙ",
}

local function teamLabel(pl)
    local key = ""
    pcall(function()
        if pl.Team and pl.Team.Name and pl.Team.Name ~= "" then
            key = pl.Team.Name
        else
            key = tostring(pl.TeamColor)
        end
    end)
    key = string.lower(key)
    key = key:gsub("^%s+", ""):gsub("%s+$", "")
    if key == "" then return "ИГРОК" end
    return TEAM_RU[key] or string.upper(key)
end

local function updatePlayerList()
    playerNames = {}
    nameMap = {}
    for _, pl in ipairs(Players:GetPlayers()) do
        if pl ~= player then
            local label = pl.Name .. " [" .. teamLabel(pl) .. "]"
            table.insert(playerNames, label)
            nameMap[label] = pl.Name
        end
    end
    if #playerNames == 0 then
        playerNames = {"нет игроков"}
    end
    pcall(function() TargetDropdown:SetValues(playerNames) end)
end

PickBox:AddButton({
    Text = "Обновить список игроков",
    Func = function()
        updatePlayerList()
        notify("Список обновлён", 2)
    end,
})

PickBox:AddButton({
    Text = "Кто на какой команде",
    Func = function()
        local parts = {}
        for _, pl in ipairs(Players:GetPlayers()) do
            if pl ~= player then
                table.insert(parts, pl.Name .. " — " .. teamLabel(pl))
            end
        end
        if #parts == 0 then
            notify("На сервере нет других игроков", 3)
        else
            notify(table.concat(parts, " | "), 8)
            setStatus("Команды: " .. table.concat(parts, ", "))
        end
    end,
})

ActBox:AddButton({
    Text = "Копировать постройку",
    Func = function()
        if State.target == "" then
            notify("Сначала выбери игрока в списке!", 3)
            return
        end
        task.spawn(copyPlayerBuild, State.target)
    end,
})

ActBox:AddButton({
    Text = "Скопировать ЛУЧШУЮ постройку",
    Func = function()
        task.spawn(copyBestBuild)
    end,
})

ActBox:AddButton({
    Text = "Остановить стройку",
    Func = function()
        State.building = false
        setStatus("Стройка остановлена")
    end,
})

ActBox:AddToggle("BABFTUnanchor", {
    Text = "Ставить без анкера (для лодки)",
    Default = false,
    Callback = function(v)
        State.unanchor = v
    end,
})

ActBox:AddToggle("BABFTCopyMech", {
    Text = "Копировать механизмы (гаечный ключ)",
    Default = true,
    Callback = function(v)
        State.copyMech = v
    end,
})

ActBox:AddToggle("BABFTCopyProps", {
    Text = "Копировать отвёрткой свойства",
    Default = true,
    Callback = function(v)
        State.copyProps = v
    end,
})

ActBox:AddButton({
    Text = "Дебаг механизмов (в консоль)",
    Func = function()
        if State.target == "" then
            notify("Сначала выбери игрока в списке!", 3)
            return
        end
        local f = workspace:FindFirstChild("Blocks")
        f = f and f:FindFirstChild(State.target)
        if not f then
            notify("У игрока нет блоков", 3)
            return
        end
        local lines = {}
        table.insert(lines, "== TOOLS ==")
        local bp = player:FindFirstChild("Backpack")
        if bp then
            for _, t in ipairs(bp:GetChildren()) do
                if t:IsA("Tool") then
                    local rems = {}
                    for _, r in ipairs(t:GetDescendants()) do
                        if r:IsA("RemoteFunction") or r:IsA("RemoteEvent") then
                            table.insert(rems, r.ClassName .. ":" .. r.Name)
                        end
                    end
                    table.insert(lines, t.Name .. " [" .. table.concat(rems, ", ") .. "]")
                end
            end
        end
        local shown = 0
        for _, m in ipairs(f:GetChildren()) do
            if m:IsA("Model") and shown < 3 and isMechBlock(m) then
                shown = shown + 1
                table.insert(lines, "== MECH " .. m.Name .. " ==")
                local pp = m:FindFirstChild("PPart")
                if pp then
                    for _, d in ipairs(pp:GetChildren()) do
                        local extra = ""
                        if JOINT_CLASSES[d.ClassName] and d.Part1 and d.Part1.Parent then
                            extra = " -> " .. d.Part1.Parent.Name
                        end
                        if CONSTRAINT_CLASSES[d.ClassName] and d.Attachment1 and d.Attachment1.Parent and d.Attachment1.Parent.Parent then
                            extra = " -> " .. d.Attachment1.Parent.Parent.Name
                        end
                        table.insert(lines, "   " .. d.ClassName .. " '" .. d.Name .. "'" .. extra)
                    end
                    table.insert(lines, "   props: " .. (function()
                        local pp2 = {}
                        if pp.Transparency > 0.01 then table.insert(pp2, "Transparency=" .. pp.Transparency) end
                        if not pp.CanCollide then table.insert(pp2, "Collision=false") end
                        if not pp.CastShadow then table.insert(pp2, "Shadow=false") end
                        if pp.CustomPhysicalProperties then table.insert(pp2, "Density=" .. pp.CustomPhysicalProperties.Density) end
                        if #pp2 == 0 then return "нет" end
                        return table.concat(pp2, ", ")
                    end)())
                end
            end
        end
        if shown == 0 then
            table.insert(lines, "механизмов у игрока не найдено")
        end
        local text = table.concat(lines, "\n")
        warn("[BABFT DEBUG]\n" .. text)
        if setclipboard then pcall(setclipboard, text) end
        notify("Дебаг в консоль (F9) и в буфер обмена", 4)
    end,
})

local QuickBox  = Tabs.Copy:AddLeftGroupbox("Быстрые постройки")
QuickBox:AddDropdown("BABFTBuildMat", {
    Values = {"Wood", "Plastic", "Metal", "Glass", "Truss"},
    Default = "Wood",
    Multi = false,
    Text = "Материал блоков",
    Tooltip = "Из чего строить (нужны блоки в инвентаре)",
    Callback = function(v)
        buildMat = v
    end,
})
QuickBox:AddButton({
    Text = "Плот 5x5",
    Func = function()
        task.spawn(buildPreset, "Плот 5x5")
    end,
})
QuickBox:AddButton({
    Text = "Круг",
    Func = function()
        task.spawn(buildPreset, "Круг")
    end,
})
QuickBox:AddButton({
    Text = "Стена",
    Func = function()
        task.spawn(buildPreset, "Стена")
    end,
})
QuickBox:AddButton({
    Text = "Башня 3x3",
    Func = function()
        task.spawn(buildPreset, "Башня 3x3")
    end,
})
QuickBox:AddButton({
    Text = "Дорожка 3x10",
    Func = function()
        task.spawn(buildPreset, "Дорожка 3x10")
    end,
})
QuickBox:AddToggle("BABFTAutoBuild", {
    Text = "Автостройка плота перед прогоном",
    Default = false,
    Tooltip = "Перед каждым прогоном строит плот 5x5 в твоей зоне",
    Callback = function(v)
        State.autoBuild = v
    end,
})

local MoveBox  = Tabs.Misc:AddLeftGroupbox("Передвижение")
local TPBox    = Tabs.Misc:AddLeftGroupbox("Телепорты")
local CheatBox = Tabs.Misc:AddRightGroupbox("Моды")
local SrvBox   = Tabs.Misc:AddRightGroupbox("Сервер")

MoveBox:AddSlider("BABFTSpeed", {
    Text = "Скорость",
    Default = 16,
    Min = 4,
    Max = 150,
    Rounding = 0,
    Callback = function(v)
        State.speed = v
        applyStats()
    end,
})

MoveBox:AddSlider("BABFTJump", {
    Text = "Сила прыжка",
    Default = 50,
    Min = 0,
    Max = 300,
    Rounding = 0,
    Callback = function(v)
        State.jump = v
        applyStats()
    end,
})

CheatBox:AddToggle("BABFTNoclip", {
    Text = "Ноклип (сквозь стены)",
    Default = false,
    Callback = function(v)
        State.noclip = v
        if not v then
            local char = player.Character
            if char then
                for _, p in ipairs(char:GetChildren()) do
                    if p:IsA("BasePart") then
                        p.CanCollide = true
                    end
                end
            end
        end
    end,
})

CheatBox:AddToggle("BABFTInfJump", {
    Text = "Бесконечный прыжок",
    Default = false,
    Callback = function(v)
        State.infjump = v
    end,
})

local tpNames = {
    "Чёрная зона", "Синяя зона", "Зелёная зона", "Красная зона",
    "Белая зона", "Жёлтая зона", "Розовая зона", "Сундук (конец)", "Спавн",
}
local tpSelected = "Спавн"

TPBox:AddDropdown("BABFTTp", {
    Values = tpNames,
    Default = "Спавн",
    Multi = false,
    Text = "Куда",
    Tooltip = "Выбери место телепорта",
    Callback = function(v)
        tpSelected = v
    end,
})

TPBox:AddButton({
    Text = "Телепортироваться",
    Func = function()
        tpToName(tpSelected)
    end,
})

TPBox:AddButton({
    Text = "Телепорт в свою зону",
    Func = tpToZone,
})

SrvBox:AddButton({
    Text = "Перезайти на сервер",
    Func = rejoinServer,
})

SrvBox:AddButton({
    Text = "Выгрузить скрипт",
    Func = function()
        State.farm = false
        State.building = false
        State.unloaded = true
        Library:Unload()
    end,
})

local ThemeBox = Tabs.Settings:AddLeftGroupbox("Стиль панели")
local SetBox   = Tabs.Settings:AddRightGroupbox("Настройки скрипта")

ThemeBox:AddDropdown("BABFTTheme", {
    Values = {"Серая", "Белая", "Тёмная", "Чёрная", "Синяя", "Красная", "Оранжевая", "Зелёная", "Розовая", "Жёлтая"},
    Default = savedTheme,
    Multi = false,
    Text = "Тема (меняется сразу)",
    Tooltip = "Выбери тему — панель перекрасится сразу",
    Callback = function(v)
        applyThemeLive(v)
        notify("Тема: " .. tostring(v), 2)
    end,
})

ThemeBox:AddButton({
    Text = "Сбросить тему на серую",
    Func = function()
        applyThemeLive("Серая")
        notify("Тема сброшена", 2)
    end,
})

SetBox:AddSlider("BABFTBuildDelay", {
    Text = "Задержка стройки",
    Default = 80,
    Min = 2,
    Max = 500,
    Rounding = 0,
    Suffix = "мс",
    Callback = function(v)
        State.buildDelay = v / 1000
    end,
})

SetBox:AddToggle("BABFTQuiet", {
    Text = "Выключить уведомления",
    Default = false,
    Callback = function(v)
        State.quiet = v
    end,
})

pcall(function()
    Window:OnUnload(function()
        State.unloaded = true
    end)
end)

task.spawn(function()
    while not State.unloaded do
        if State.god then
            applyGod()
        end
        if State.noclip then
            local char = player.Character
            if char then
                for _, p in ipairs(char:GetChildren()) do
                    if p:IsA("BasePart") then
                        p.CanCollide = false
                    end
                end
            end
        end
        task.wait(0.4)
    end
end)

task.spawn(function()
    while not State.unloaded do
        pcall(function()
            StatusLabel:SetText("Статус: " .. lastStatus)
            GoldLabel:SetText("Золото: " .. tostring(getRealGold()) .. " (+" .. tostring(getRealGold() - startGold) .. ")")
            RunsLabel:SetText("Прогонов: " .. tostring(State.runs))
        end)
        if State.autoLeave and getRealGold() >= State.goldTarget then
            notify("Цель золота достигнута, перезаходжу...", 3)
            task.wait(1)
            rejoinServer()
        end
        task.wait(0.5)
    end
end)

pcall(function()
    UIS.JumpRequest:Connect(function()
        if not State.infjump or State.unloaded then return end
        local char = player.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum then
            pcall(function() hum:ChangeState(Enum.HumanoidStateType.Jumping) end)
        end
    end)
end)

updatePlayerList()
Players.PlayerAdded:Connect(function()
    task.wait(2)
    updatePlayerList()
end)
Players.PlayerRemoving:Connect(function()
    task.wait(1)
    updatePlayerList()
end)

markSeen()
setStatus("Готово! Включи Авто фарм или выбери игрока на вкладке Копия.")
notify("BABFT PRO v10.10 загружен", 3)