if game.PlaceId ~= 537413528 then
    warn("[STUDIO] запусти скрипт в Build A Boat For Treasure")
    return
end

pcall(function() if getgenv().BABFT_STUDIO_UNLOAD then getgenv().BABFT_STUDIO_UNLOAD() end end)
warn("[STUDIO] стартую, версия v17...")

local Players      = game:GetService("Players")
local RunService   = game:GetService("RunService")
local UserInput    = game:GetService("UserInputService")
local GuiService   = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")


local player   = Players.LocalPlayer

local function backpackOf()
    local b = player:FindFirstChildOfClass("Backpack")
    if b then return b end
    return player:WaitForChild("Backpack", 10)
end

local State = {
    building   = false,
    stopBuild  = false,
    blockDelay = 0.02,
    buildMode  = "fast",
    copyProps  = true,
    copyMech   = true,
    replaceBlocks = true,
    conns      = {},
    turboBatch = 60,
    gap        = 100,
    maxBlocks  = 1500,
    clearBatch = 40,
    propBatch  = 20,
    propWait   = 0.06,
    scaleWait  = 0.03,
    bindWait   = 0.05,
    lastAct    = os.clock(),
    paintBatch = 50,
    paintWait  = 0.1,
    paintParallel = true,
}

local MODE_PRESETS = {
    fast   = { batch = 60, gap = 100, delay = 0.02, hb = 2, settle = 0, paintBatch = 60, paintWait = 0.05, paintParallel = true },
    normal = { batch = 40, gap = 70,  delay = 0.05, hb = 3, settle = 0.05, paintBatch = 25, paintWait = 0.25, paintParallel = true },
    slow   = { batch = 20, gap = 40,  delay = 0.1,  hb = 4, settle = 0.1, paintBatch = 10, paintWait = 0.5, paintParallel = false },
}

local CONTROLLER_NAMES = {
    SwitchBig = true, Button = true, CarSeat = true, Switch = true,
    SensorBlock = true, RemoteController = true, PilotSeat = true,
    Lever = true, Gate = true, Delay = true,
}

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

local function teamNameOf(plr)
    local t = plr and plr.Team
    if t and t.Name and t.Name ~= "" then return t.Name end
    local ok, tc = pcall(function() return tostring(plr.TeamColor) end)
    if ok and tc then return tc end
    return "?"
end

local function teamColorOf(plr)
    local c = nil
    pcall(function() c = plr.TeamColor.Color end)
    if c then return c end
    return Color3.fromRGB(120, 200, 255)
end

local function blocksFolderOf(plrName)
    local f = workspace:FindFirstChild("Blocks")
    return f and f:FindFirstChild(plrName)
end

local function countBlocksOf(plrName)
    local f = blocksFolderOf(plrName)
    if not f then return 0 end
    local n = 0
    for _, m in ipairs(f:GetChildren()) do
        if m:IsA("Model") and m:FindFirstChild("PPart") then n = n + 1 end
    end
    return n
end

local function zoneObjOf(plrName)
    local plr = Players:FindFirstChild(plrName)
    if not plr then return nil end
    local ptc = nil
    pcall(function() ptc = plr.TeamColor end)
    if not ptc then return nil end
    local bestPart, bestVol = nil, -1
    local anyMatch = nil
    pcall(function()
        for _, z in ipairs(workspace:GetChildren()) do
            if z ~= workspace.Blocks then
                local match = false
                local tc = z:FindFirstChild("TeamColor")
                if tc then
                    local v = nil
                    pcall(function() v = tc.Value end)
                    if v ~= nil and (v == ptc or tostring(v) == tostring(ptc)) then match = true end
                end
                if not match then
                    local ok, ztc = pcall(function() return z.TeamColor end)
                    if ok and ztc ~= nil and (ztc == ptc or tostring(ztc) == tostring(ptc)) then match = true end
                end
                if match then
                    if z:IsA("BasePart") then
                        local vol = z.Size.X * z.Size.Y * z.Size.Z
                        if vol > bestVol then
                            bestPart = z
                            bestVol = vol
                        end
                    elseif not anyMatch then
                        anyMatch = z
                    end
                end
            end
        end
    end)
    return bestPart or anyMatch
end

local function zoneBoundsOf(zoneObj)
    if not zoneObj then return nil, nil end
    if zoneObj:IsA("BasePart") then
        return zoneObj.CFrame, zoneObj.Size
    end
    local ok, cf, sz = pcall(function()
        return zoneObj:GetBoundingBox()
    end)
    if ok and cf then return cf, sz end
    return nil, nil
end

local function waitAlive()
    local ch = player.Character
    if ch and ch:FindFirstChild("Humanoid") and ch:FindFirstChild("HumanoidRootPart") then
        local dead = false
        pcall(function() dead = ch.Humanoid.Health <= 0 end)
        if not dead then return ch end
    end
    player.CharacterAdded:Wait()
    task.wait(0.5)
    return player.Character
end

local THEME = {
    Bg      = Color3.fromRGB(22, 19, 8),
    Main    = Color3.fromRGB(32, 27, 10),
    Panel   = Color3.fromRGB(46, 39, 14),
    Accent  = Color3.fromRGB(255, 214, 66),
    Accent2 = Color3.fromRGB(255, 240, 150),
    Gold    = Color3.fromRGB(255, 200, 70),
    Danger  = Color3.fromRGB(255, 85, 95),
    Ok      = Color3.fromRGB(90, 230, 130),
    Text    = Color3.fromRGB(250, 246, 230),
    Dim     = Color3.fromRGB(196, 180, 132),
    Outline = Color3.fromRGB(112, 95, 38),
}

local function setStatus(txt, color)
    State.lastAct = os.clock()
    if State.statusLabel then
        State.statusLabel.Text = txt
        State.statusLabel.TextColor3 = color or THEME.Text
    end
    if State.statusDot then
        State.statusDot.BackgroundColor3 = color or THEME.Ok
    end
end

local function toolReady(t)
    return t ~= nil and (t:FindFirstChild("RF") ~= nil or t:FindFirstChild("SetPropertieRF") ~= nil)
end

local function getTool(name)
    for _ = 1, 8 do
        State.lastAct = os.clock()
        local ch = waitAlive()
        if not ch then
            task.wait(0.2)
        else
            local bp = backpackOf()
            local held = ch:FindFirstChild(name)
            if toolReady(held) then return held end
            if held and bp then
                pcall(function() held.Parent = bp end)
                task.wait(0.05)
            end
            local hum = ch:FindFirstChild("Humanoid")
            local b = bp and (bp:FindFirstChild(name) or bp:WaitForChild(name, 1.5)) or nil
            if hum and b then
                pcall(function() hum:UnequipTools() end)
                task.wait(0.05)
                pcall(function()
                    if b.Parent ~= bp then b.Parent = bp end
                    hum:EquipTool(b)
                end)
                local t0 = os.clock()
                while os.clock() - t0 < 1.5 do
                    ch = player.Character
                    local t = ch and ch:FindFirstChild(name)
                    if toolReady(t) then return t end
                    task.wait(0.05)
                end
                pcall(function()
                    ch = player.Character
                    if ch and b.Parent then b.Parent = ch end
                end)
                ch = player.Character
                if toolReady(ch and ch:FindFirstChild(name)) then return ch:FindFirstChild(name) end
            end
        end
        task.wait(0.2)
    end
    setStatus("Не взялся инструмент " .. name .. ", пробую ещё раз через кнопку", THEME.Danger)
    local ch = player.Character
    return ch and ch:FindFirstChild(name)
end

local function getRF(toolName, rfNames)
    for _ = 1, 3 do
        local t = getTool(toolName)
        if t then
            for _, rn in ipairs(rfNames) do
                local rf = t:FindFirstChild(rn)
                if rf then return t, rf end
            end
        end
        task.wait(0.25)
    end
    return nil
end

local function dropTools()
    pcall(function()
        local ch = player.Character
        if ch and ch:FindFirstChild("Humanoid") then
            ch.Humanoid:UnequipTools()
        end
    end)
end
local conns = State.conns
local function trackConn(c)
    table.insert(conns, c)
    return c
end

local function new(class, props, parent)
    local obj = Instance.new(class)
    for k, v in pairs(props) do
        pcall(function() obj[k] = v end)
    end
    if parent then pcall(function() obj.Parent = parent end) end
    return obj
end

local function corner(obj, r)
    return new("UICorner", { CornerRadius = UDim.new(0, r or 8) }, obj)
end

local function gradient(obj, c1, c2, rot)
    return new("UIGradient", {
        Color = ColorSequence.new(c1, c2),
        Rotation = rot or 90,
    }, obj)
end

local function stroke(obj, color, transparency, thickness)
    return new("UIStroke", {
        Color = color or THEME.Outline,
        Transparency = transparency or 0.4,
        Thickness = thickness or 1,
    }, obj)
end

local guiParent = nil
pcall(function() if gethui then guiParent = gethui() end end)
if not guiParent then
    pcall(function() guiParent = game:GetService("CoreGui") end)
end
if not guiParent then
    guiParent = player:WaitForChild("PlayerGui")
end

local gui = new("ScreenGui", {
    Name = "BABFT_STUDIO",
    ResetOnSpawn = false,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    IgnoreGuiInset = true,
}, guiParent)

local iconBtn = new("TextButton", {
    Size = UDim2.fromOffset(44, 44),
    Position = UDim2.new(0, 12, 0.35, 0),
    BackgroundColor3 = THEME.Panel,
    Text = "🌊",
    TextSize = 18,
    TextColor3 = THEME.Text,
    Font = Enum.Font.GothamBold,
    AutoButtonColor = true,
}, gui)
corner(iconBtn, 10)
gradient(iconBtn, Color3.fromRGB(150, 118, 26), Color3.fromRGB(55, 45, 12), 90)
stroke(iconBtn, THEME.Accent, 0.15, 2)

local function getScreenSize()
    local s = Vector2.new(1280, 720)
    pcall(function()
        local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize
        if vp then s = Vector2.new(vp.X, vp.Y) end
    end)
    return s
end

local scr0 = getScreenSize()
local WIN_W = math.min(660, math.floor(scr0.X * 0.94))
local WIN_H = math.min(600, math.floor(scr0.Y * 0.92))
if WIN_W < 380 then WIN_W = 380 end
if WIN_H < 340 then WIN_H = 340 end

local win = new("Frame", {
    Size = UDim2.fromOffset(WIN_W, WIN_H),
    Position = UDim2.new(0.5, -WIN_W / 2, 0.5, -WIN_H / 2),
    BackgroundColor3 = THEME.Bg,
    BorderSizePixel = 0,
    ClipsDescendants = true,
    Active = true,
    Visible = true,
}, gui)
corner(win, 12)
gradient(win, THEME.Main, THEME.Bg, 115)
stroke(win, THEME.Accent, 0.2, 2)

local topBar = new("Frame", {
    Size = UDim2.new(1, 0, 0, 38),
    BackgroundColor3 = THEME.Panel,
    BorderSizePixel = 0,
}, win)
corner(topBar, 12)
local topGrad = gradient(topBar, Color3.fromRGB(98, 80, 24), THEME.Bg, 0)
new("Frame", {
    Size = UDim2.new(1, 0, 0, 14),
    Position = UDim2.new(0, 0, 1, -14),
    BackgroundColor3 = THEME.Panel,
    BorderSizePixel = 0,
}, topBar)

new("TextLabel", {
    Size = UDim2.new(0, 24, 1, 0),
    Position = UDim2.new(0, 10, 0, 0),
    BackgroundTransparency = 1,
    Text = "\u{1F30A}",
    TextColor3 = THEME.Accent,
    TextSize = 16,
    Font = Enum.Font.GothamBold,
    TextXAlignment = Enum.TextXAlignment.Left,
}, topBar)

new("TextLabel", {
    Size = UDim2.new(0, 220, 1, 0),
    Position = UDim2.new(0, 36, 0, 0),
    BackgroundTransparency = 1,
    Text = "BABFT STUDIO",
    TextColor3 = THEME.Text,
    TextSize = 15,
    Font = Enum.Font.GothamBold,
    TextXAlignment = Enum.TextXAlignment.Left,
}, topBar)

local btnMin = new("TextButton", {
    Size = UDim2.new(0, 28, 0, 24),
    Position = UDim2.new(1, -104, 0, 7),
    BackgroundColor3 = THEME.Outline,
    Text = "-",
    TextColor3 = THEME.Text,
    TextSize = 16,
    Font = Enum.Font.GothamBold,
    BorderSizePixel = 0,
    AutoButtonColor = true,
}, topBar)
corner(btnMin, 7)

local btnClose = new("TextButton", {
    Size = UDim2.new(0, 28, 0, 24),
    Position = UDim2.new(1, -68, 0, 7),
    BackgroundColor3 = THEME.Danger,
    Text = "X",
    TextColor3 = THEME.Text,
    TextSize = 14,
    Font = Enum.Font.GothamBold,
    BorderSizePixel = 0,
    AutoButtonColor = true,
}, topBar)
corner(btnClose, 7)

local statusCard = new("Frame", {
    Size = UDim2.new(1, -374, 1, -12),
    Position = UDim2.new(0, 264, 0, 6),
    BackgroundColor3 = THEME.Bg,
    BorderSizePixel = 0,
    ClipsDescendants = true,
}, topBar)
corner(statusCard, 7)
stroke(statusCard, THEME.Accent, 0.2, 1.4)
local statusDot = new("Frame", {
    Size = UDim2.fromOffset(8, 8),
    Position = UDim2.new(0, 7, 0.5, -4),
    BackgroundColor3 = THEME.Ok,
    BorderSizePixel = 0,
}, statusCard)
corner(statusDot, 3)
State.statusDot = statusDot
local statusLabel = new("TextLabel", {
    Size = UDim2.new(1, -26, 1, 0),
    Position = UDim2.new(0, 20, 0, 0),
    BackgroundTransparency = 1,
    Text = "Готов",
    TextColor3 = THEME.Text,
    TextSize = 10,
    Font = Enum.Font.Gotham,
    TextWrapped = true,
    TextTruncate = Enum.TextTruncate.AtEnd,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextYAlignment = Enum.TextYAlignment.Center,
}, statusCard)
State.statusLabel = statusLabel

local tabRow = new("Frame", {
    Size = UDim2.new(1, -16, 0, 34),
    Position = UDim2.new(0, 8, 0, 38),
    BackgroundColor3 = THEME.Bg,
    BorderSizePixel = 0,
}, win)
corner(tabRow, 9)
stroke(tabRow, THEME.Outline, 0.15, 1)

new("Frame", {
    Size = UDim2.new(0, 1, 1, -12),
    Position = UDim2.new(0.3333, -0.5, 0, 6),
    BackgroundColor3 = THEME.Outline,
    BackgroundTransparency = 0.2,
    BorderSizePixel = 0,
    ZIndex = 2,
}, tabRow)

new("Frame", {
    Size = UDim2.new(0, 1, 1, -12),
    Position = UDim2.new(0.6666, -0.5, 0, 6),
    BackgroundColor3 = THEME.Outline,
    BackgroundTransparency = 0.2,
    BorderSizePixel = 0,
    ZIndex = 2,
}, tabRow)

local pageArea = new("Frame", {
    Size = UDim2.new(1, -16, 1, -78),
    Position = UDim2.new(0, 8, 0, 74),
    BackgroundTransparency = 1,
}, win)

local pageAnalyze = new("Frame", {
    Size = UDim2.new(1, 0, 1, 0),
    BackgroundTransparency = 1,
}, pageArea)

local pageBuild = new("Frame", {
    Size = UDim2.new(1, 0, 1, 0),
    BackgroundTransparency = 1,
    Visible = false,
}, pageArea)

local pageSaves = new("Frame", {
    Size = UDim2.new(1, 0, 1, 0),
    BackgroundTransparency = 1,
    Visible = false,
}, pageArea)

local tabBtns = {}
local function mkTabBtn(txt, xFrac, tabName)
    local b = new("TextButton", {
        Size = UDim2.new(0.3333, -5, 1, -8),
        Position = UDim2.new(xFrac, xFrac == 0 and 2 or 3, 0, 4),
        BackgroundTransparency = 1,
        Text = txt,
        TextColor3 = THEME.Dim,
        TextSize = 13,
        Font = Enum.Font.GothamBold,
        BorderSizePixel = 0,
        AutoButtonColor = false,
        ClipsDescendants = true,
        ZIndex = 2,
    }, tabRow)
    corner(b, 7)
    stroke(b, THEME.Outline, 0.25, 1)
    trackConn(b.MouseEnter:Connect(function()
        if b.TextColor3 == THEME.Dim then b.TextColor3 = THEME.Text end
    end))
    trackConn(b.MouseLeave:Connect(function()
        if b.TextColor3 == THEME.Text then b.TextColor3 = THEME.Dim end
    end))
    tabBtns[tabName] = b
    return b
end

mkTabBtn("АНАЛИЗ-БИЛД", 0, "analyze")
mkTabBtn("НАСТРОЙКИ", 0.3333, "build")
mkTabBtn("СЕЙВЫ", 0.6666, "saves")

local refreshSavesDrop = nil

local function selectTab(name)
    for tabName, btn in pairs(tabBtns) do
        local active = (tabName == name)
        btn.BackgroundTransparency = active and 0 or 1
        if active then btn.BackgroundColor3 = THEME.Accent end
        btn.TextColor3 = active and THEME.Bg or THEME.Dim
        for _, d in ipairs(btn:GetChildren()) do
            if d:IsA("UIGradient") then d:Destroy() end
        end
        if active then gradient(btn, THEME.Accent, THEME.Accent2, 0) end
    end
    pageAnalyze.Visible = (name == "analyze")
    pageBuild.Visible = (name == "build")
    pageSaves.Visible = (name == "saves")
    if name == "saves" and refreshSavesDrop then pcall(refreshSavesDrop) end
end

trackConn(tabBtns.analyze.MouseButton1Click:Connect(function() selectTab("analyze") end))
trackConn(tabBtns.build.MouseButton1Click:Connect(function() selectTab("build") end))
trackConn(tabBtns.saves.MouseButton1Click:Connect(function() selectTab("saves") end))

local minimized = false
trackConn(btnMin.MouseButton1Click:Connect(function()
    minimized = not minimized
    pageArea.Visible = not minimized
    win.Size = minimized and UDim2.fromOffset(WIN_W, 38) or UDim2.fromOffset(WIN_W, WIN_H)
end))

trackConn(btnClose.MouseButton1Click:Connect(function()
    win.Visible = false
end))

trackConn(UserInput.InputBegan:Connect(function(i, gp)
    if not gp and i.KeyCode == Enum.KeyCode.RightShift then
        win.Visible = not win.Visible
    end
end))

local function makeDraggable(handle, target)
    local dragging = false
    local moved = false
    local accX, accY = 0, 0
    local startX, startY = 0, 0
    local function bind(el)
        el.InputBegan:Connect(function(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
                dragging = true
                moved = false
                accX, accY = 0, 0
                local ok, ap = pcall(function() return target.AbsolutePosition end)
                if ok and ap then
                    startX, startY = ap.X, ap.Y
                else
                    startX = target.Position.X.Offset
                    startY = target.Position.Y.Offset
                end
            end
        end)
    end
    bind(handle)
    for _, ch in ipairs(handle:GetChildren()) do
        if ch:IsA("TextLabel") or ch:IsA("Frame") then
            bind(ch)
        end
    end
    trackConn(UserInput.InputChanged:Connect(function(i)
        if not dragging then return end
        if i.UserInputType ~= Enum.UserInputType.MouseMovement and i.UserInputType ~= Enum.UserInputType.Touch then return end
        accX = accX + i.Delta.X
        accY = accY + i.Delta.Y
        local dx, dy = accX, accY
        if math.abs(dx) + math.abs(dy) > 8 then moved = true end
        local scr = getScreenSize()
        pcall(function()
            local gs = gui.AbsoluteSize
            if gs.X > 1 and gs.Y > 1 then scr = gs end
        end)
        local w, h = 40, 40
        pcall(function()
            w = target.AbsoluteSize.X
            h = target.AbsoluteSize.Y
        end)
        local topInset = 0
        pcall(function()
            topInset = GuiService:GetGuiInset().Y
        end)
        local nx = startX + dx
        local ny = startY + dy
        if nx < 0 then nx = 0 end
        if ny < topInset then ny = topInset end
        if nx > scr.X - w then nx = math.max(0, scr.X - w) end
        if ny > scr.Y - h then ny = math.max(0, scr.Y - h) end
        target.Position = UDim2.fromOffset(nx, ny)
    end))
    trackConn(UserInput.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end))
    return {
        moved = function() return moved end,
    }
end

local iconDrag = makeDraggable(iconBtn, iconBtn)
makeDraggable(topBar, win)

trackConn(iconBtn.MouseButton1Click:Connect(function()
    if iconDrag.moved() then return end
    win.Visible = not win.Visible
end))

local OPT2REAL = {}
local typeFilter = nil
local analyzePlayer = nil
local selectedBuildPlayer = nil

local anaHead = new("Frame", {
    Size = UDim2.new(1, 0, 0, 28),
    BackgroundTransparency = 1,
    ZIndex = 20,
}, pageAnalyze)

local nameLabel = new("TextLabel", {
    Size = UDim2.new(0, 170, 1, 0),
    Position = UDim2.fromOffset(0, 0),
    BackgroundTransparency = 1,
    Text = "Выбери игрока",
    TextColor3 = THEME.Text,
    TextSize = 13,
    Font = Enum.Font.GothamBold,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
}, anaHead)

local baseSwatch = new("Frame", {
    Size = UDim2.fromOffset(16, 16),
    Position = UDim2.new(0, 174, 0.5, -8),
    BackgroundColor3 = THEME.Accent,
    BorderSizePixel = 0,
}, anaHead)
corner(baseSwatch, 5)
stroke(baseSwatch, THEME.Outline, 0.2, 1)

local function mkMiniDropdown(parent, options, default, cb, width, pos, onOpen)
    local opts = options
    local cur = default or options[1]
    local row = new("TextButton", {
        Size = UDim2.new(0, width or 190, 0, 22),
        Position = pos or UDim2.new(1, -(width or 190), 0.5, -11),
        BackgroundColor3 = THEME.Panel,
        Text = tostring(cur),
        TextColor3 = THEME.Text,
        TextSize = 13,
        Font = Enum.Font.Gotham,
        TextTruncate = Enum.TextTruncate.AtEnd,
        ZIndex = 20,
    }, parent)
    corner(row, 5)
    local list = new("ScrollingFrame", {
        Size = UDim2.new(0, 230, 0, 160),
        Position = UDim2.fromOffset(0, 26),
        BackgroundColor3 = THEME.Main,
        BorderSizePixel = 0,
        ScrollBarThickness = 3,
        ScrollBarImageColor3 = THEME.Accent,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        Visible = false,
        ZIndex = 21,
    }, row)
    corner(list, 6)
    stroke(list, THEME.Accent, 0.35, 1)
    new("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, list)
    local open = false
    local function rebuild()
        for _, ch in ipairs(list:GetChildren()) do
            if ch:IsA("TextButton") then ch:Destroy() end
        end
        for _, opt in ipairs(opts) do
            local ob = new("TextButton", {
                Size = UDim2.new(1, -4, 0, 22),
                BackgroundColor3 = THEME.Bg,
                Text = tostring(opt),
                TextColor3 = THEME.Text,
                TextSize = 11,
                Font = Enum.Font.Gotham,
                ZIndex = 22,
                TextTruncate = Enum.TextTruncate.AtEnd,
            }, list)
            corner(ob, 4)
            ob.MouseButton1Click:Connect(function()
                cur = opt
                row.Text = tostring(cur)
                list.Visible = false
                open = false
                pcall(cb, cur)
            end)
        end
    end
    rebuild()
    row.MouseButton1Click:Connect(function()
        open = not open
        list.Visible = open
        if open and onOpen then pcall(onOpen) end
    end)
    return {
        Set = function(_, newOpts)
            opts = newOpts
            local found = false
            for _, o in ipairs(newOpts) do
                if o == cur then found = true break end
            end
            if not found then
                cur = newOpts[1]
                row.Text = tostring(cur)
            end
            rebuild()
        end,
    }
end

local refreshOptions = nil

local DROP_W = math.max(120, math.floor((WIN_W - 16) * 0.38 - 8))

local plrDrop = mkMiniDropdown(anaHead, {}, "-", function(disp)
    local real = OPT2REAL[disp] or disp
    selectedBuildPlayer = real
    typeFilter = nil
    pcall(analyzePlayer, real)
end, DROP_W, UDim2.new(0.62, 8, 0.5, -11), function()
    pcall(refreshOptions)
end)

local viewport = new("ViewportFrame", {
    Size = UDim2.new(0.62, -6, 1, -66),
    Position = UDim2.fromOffset(0, 34),
    BackgroundColor3 = Color3.fromRGB(10, 10, 16),
    BorderSizePixel = 0,
    Ambient = Color3.fromRGB(200, 200, 200),
    LightColor = Color3.fromRGB(255, 255, 255),
}, pageAnalyze)
corner(viewport, 10)
stroke(viewport, THEME.Accent, 0.3, 2)

local worldModel = new("WorldModel", {}, viewport)
local cam = new("Camera", {}, viewport)
viewport.CurrentCamera = cam
cam.CameraType = Enum.CameraType.Scriptable

local camDist = 25
local yaw = 0

local function clearViewport()
    for _, ch in ipairs(worldModel:GetChildren()) do
        pcall(function() ch:Destroy() end)
    end
end

local function drawLink(a, b)
    local pa = a.Position
    local pb = b.Position
    if not pa or not pb then return end
    local d = pb - pa
    local len = d.Magnitude
    if len < 0.2 then return end
    pcall(function()
        new("Part", {
            Name = "LinkLine",
            Size = Vector3.new(0.12, 0.12, len),
            CFrame = CFrame.lookAt((pa + pb) / 2, pb),
            Anchored = true,
            CanCollide = false,
            CanTouch = false,
            CanQuery = false,
            Material = Enum.Material.Neon,
            Color = THEME.Accent,
            Transparency = 0.2,
        }, worldModel)
    end)
end

local function scanLinks(folder)
    local links = {}
    local blockSet = {}
    for _, m in ipairs(folder:GetChildren()) do
        if m:IsA("Model") and m:FindFirstChild("PPart") then blockSet[m] = true end
    end
    local function idOfUp(inst)
        local cur = inst
        while cur and cur ~= workspace do
            if blockSet[cur] then return cur end
            cur = cur.Parent
        end
        return nil
    end
    local revMap = {}
    for _, blk in ipairs(folder:GetChildren()) do
        if blk:IsA("Model") and blk:FindFirstChild("PPart") then
            for _, d in ipairs(blk:GetDescendants()) do
                if d:IsA("ObjectValue") and d.Value and typeof(d.Value) == "Instance" then
                    local up = idOfUp(d.Value)
                    if up and up ~= blk then
                        revMap[up] = revMap[up] or {}
                        revMap[up][blk] = true
                    end
                end
            end
        end
    end
    for _, ctrl in ipairs(folder:GetChildren()) do
        if ctrl:IsA("Model") and ctrl:FindFirstChild("PPart")
            and (CONTROLLER_NAMES[ctrl.Name]
                or ctrl:FindFirstChildOfClass("VehicleSeat")
                or ctrl:FindFirstChildOfClass("Seat")) then
            local connected = {}
            for _, d in ipairs(ctrl:GetDescendants()) do
                if d:IsA("Beam") then
                    for _, att in ipairs({ d.Attachment0, d.Attachment1 }) do
                        if att then
                            local tb = idOfUp(att)
                            if tb and tb ~= ctrl then connected[tb] = true end
                        end
                    end
                end
            end
            local rev = revMap[ctrl]
            if rev then
                for blk in pairs(rev) do
                    if blk ~= ctrl then connected[blk] = true end
                end
            end
            for blk in pairs(connected) do
                table.insert(links, { ctrl = ctrl, tgt = blk })
            end
        end
    end
    return links
end

local function renderBuild(folder, zoneObj, filterName)
    clearViewport()
    local zoneCF, zoneSize = zoneBoundsOf(zoneObj)
    local models = {}
    for _, m in ipairs(folder:GetChildren()) do
        if m:IsA("Model") and m:FindFirstChild("PPart") and (not filterName or m.Name == filterName) then
            if zoneCF then
                local rel = zoneCF:PointToObjectSpace(m.PPart.Position)
                local half = zoneSize / 2 + Vector3.new(5, 0, 5)
                if math.abs(rel.X) <= half.X and math.abs(rel.Z) <= half.Z then
                    table.insert(models, m)
                end
            else
                table.insert(models, m)
            end
        end
    end
    if #models == 0 then return nil end
    local minV, maxV = nil, nil
    local corners = {
        Vector3.new(-1, -1, -1), Vector3.new(1, -1, -1),
        Vector3.new(-1, 1, -1), Vector3.new(1, 1, -1),
        Vector3.new(-1, -1, 1), Vector3.new(1, -1, 1),
        Vector3.new(-1, 1, 1), Vector3.new(1, 1, 1),
    }
    for _, m in ipairs(models) do
        local pp = m.PPart
        local half = pp.Size / 2
        for _, c in ipairs(corners) do
            local wp = (pp.CFrame * CFrame.new(c.X * half.X, c.Y * half.Y, c.Z * half.Z)).Position
            if not minV then
                minV, maxV = wp, wp
            else
                minV = Vector3.new(math.min(minV.X, wp.X), math.min(minV.Y, wp.Y), math.min(minV.Z, wp.Z))
                maxV = Vector3.new(math.max(maxV.X, wp.X), math.max(maxV.Y, wp.Y), math.max(maxV.Z, wp.Z))
            end
        end
    end
    local center = (minV + maxV) / 2
    local sizeVec = maxV - minV
    local radius = math.max(sizeVec.Magnitude / 2, 2)
    camDist = radius / math.tan(math.rad(35)) * 1.1 + 2
    local cloneMap = {}
    for _, m in ipairs(models) do
        local pp = m.PPart
        local proxy = nil
        pcall(function()
            local cf = pp.CFrame
            local rel = CFrame.new(cf.Position - center) * (cf - cf.Position)
            if TWO_PART[m.Name] or m.Name == "Piston" then
                local full = m:Clone()
                if full then
                    local cpp = full:FindFirstChild("PPart")
                    if cpp then
                        cpp.CFrame = rel
                        full.Parent = worldModel
                        proxy = cpp
                    else
                        full:Destroy()
                    end
                end
            else
                proxy = pp:Clone()
                if proxy then
                    proxy.Anchored = true
                    proxy.CanCollide = false
                    proxy.CanTouch = false
                    proxy.CanQuery = false
                    proxy.CFrame = rel
                    for _, d in ipairs(proxy:GetChildren()) do
                        if d:IsA("WeldConstraint") or d:IsA("Weld") or d:IsA("Motor6D") then d:Destroy() end
                    end
                    proxy.Parent = worldModel
                end
            end
        end)
        cloneMap[m] = proxy
    end
    local links = scanLinks(folder)
    for i, l in ipairs(links) do
        if i > 200 then break end
        local ca = cloneMap[l.ctrl]
        local cb = cloneMap[l.tgt]
        if ca and cb then drawLink(ca, cb) end
    end
    return sizeVec
end

local INFO_H = 90
local infoPanel = new("Frame", {
    Size = UDim2.new(0.38, -8, 0, INFO_H),
    Position = UDim2.new(0.62, 8, 0, 38),
    BackgroundColor3 = THEME.Panel,
    BorderSizePixel = 0,
}, pageAnalyze)
corner(infoPanel, 10)
stroke(infoPanel, THEME.Outline, 0.3, 1)

local infoLabels = {}
local INFO_KEYS = { "Блоков", "Типов", "Масса", "Размер" }
for i, key in ipairs(INFO_KEYS) do
    local row = new("Frame", {
        Size = UDim2.new(1, -12, 0, 18),
        Position = UDim2.fromOffset(8, 4 + (i - 1) * 20),
        BackgroundTransparency = 1,
    }, infoPanel)
    new("TextLabel", {
        Size = UDim2.new(0.5, 0, 1, 0),
        BackgroundTransparency = 1,
        Text = key .. ":",
        TextColor3 = THEME.Text,
        TextSize = 11,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, row)
    local t2 = new("TextLabel", {
        Size = UDim2.new(0.5, -4, 1, 0),
        Position = UDim2.new(0.5, 4, 0, 0),
        BackgroundTransparency = 1,
        Text = "-",
        TextColor3 = THEME.Text,
        TextSize = 11,
        Font = Enum.Font.GothamBold,
        TextXAlignment = Enum.TextXAlignment.Right,
    }, row)
    infoLabels[key] = t2
end

local function setInfo(key, text)
    pcall(function() infoLabels[key].Text = text end)
end

local typePanel = new("ScrollingFrame", {
    Size = UDim2.new(0.38, -8, 1, -148),
    Position = UDim2.new(0.62, 8, 0, 136),
    BackgroundColor3 = THEME.Panel,
    BorderSizePixel = 0,
    ScrollBarThickness = 4,
    ScrollBarImageColor3 = THEME.Accent,
    CanvasSize = UDim2.new(0, 0, 0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, pageAnalyze)
corner(typePanel, 10)
stroke(typePanel, THEME.Outline, 0.3, 1)
new("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, typePanel)
new("UIPadding", {
    PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4),
    PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 4),
}, typePanel)

local function clearTypeList()
    for _, ch in ipairs(typePanel:GetChildren()) do
        if ch:IsA("Frame") or ch:IsA("TextButton") then ch:Destroy() end
    end
end

local rerenderCurrent = nil

local function fillTypeList(counts, colors)
    clearTypeList()
    local sum = 0
    for _, n in pairs(counts) do
        sum = sum + n
    end
    local arr = {}
    for name, n in pairs(counts) do
        table.insert(arr, { name = name, n = n })
    end
    table.sort(arr, function(a, b) return a.n > b.n end)
    for i, e in ipairs(arr) do
        local pct = 0
        if sum > 0 then pct = math.floor(e.n / sum * 100 + 0.5) end
        local rowF = new("TextButton", {
            Size = UDim2.new(1, 0, 0, 28),
            BackgroundTransparency = 1,
            Text = "",
            AutoButtonColor = false,
            LayoutOrder = i,
        }, typePanel)
        local dot = new("Frame", {
            Size = UDim2.fromOffset(12, 12),
            Position = UDim2.new(0, 2, 0, 3),
            BackgroundColor3 = (colors and colors[e.name]) or THEME.Dim,
            BorderSizePixel = 0,
        }, rowF)
        corner(dot, 6)
        new("TextLabel", {
            Size = UDim2.new(1, -62, 0, 18),
            Position = UDim2.fromOffset(18, 0),
            BackgroundTransparency = 1,
            Text = e.name .. "  x" .. e.n,
            TextColor3 = THEME.Text,
            TextSize = 11,
            Font = Enum.Font.Gotham,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
        }, rowF)
        new("TextLabel", {
            Size = UDim2.fromOffset(38, 18),
            Position = UDim2.new(1, -40, 0, 0),
            BackgroundTransparency = 1,
            Text = pct .. "%",
            TextColor3 = THEME.Text,
            TextSize = 10,
            Font = Enum.Font.GothamBold,
            TextXAlignment = Enum.TextXAlignment.Right,
        }, rowF)
        local barBg = new("Frame", {
            Size = UDim2.new(1, -12, 0, 3),
            Position = UDim2.new(0, 6, 1, -6),
            BackgroundColor3 = THEME.Outline,
            BorderSizePixel = 0,
        }, rowF)
        corner(barBg, 1)
        local fillW = pct / 100
        if fillW < 0.02 then fillW = 0.02 end
        local barFill = new("Frame", {
            Size = UDim2.new(fillW, 0, 1, 0),
            BackgroundColor3 = THEME.Accent2,
            BorderSizePixel = 0,
        }, barBg)
        corner(barFill, 1)
        rowF.MouseButton1Click:Connect(function()
            if typeFilter == e.name then typeFilter = nil else typeFilter = e.name end
            if rerenderCurrent then pcall(rerenderCurrent) end
        end)
    end
end

local curFolder = nil
local curAnalyzed = nil
local liveConns = {}
local livePending = false

local function clearLive()
    for _, c in ipairs(liveConns) do
        pcall(function() c:Disconnect() end)
    end
    liveConns = {}
end

local function scheduleLive(plrName)
    if livePending then return end
    livePending = true
    task.delay(1.5, function()
        livePending = false
        if win.Visible and curAnalyzed == plrName then
            pcall(analyzePlayer, plrName)
        end
    end)
end

function analyzePlayer(plrName)
    local plr = Players:FindFirstChild(plrName)
    nameLabel.Text = plrName
    baseSwatch.BackgroundColor3 = teamColorOf(plr)
    local folder = blocksFolderOf(plrName)
    if not folder then
        setInfo("Блоков", "нет постройки")
        setInfo("Типов", "-")
        setInfo("Масса", "-")
        setInfo("Размер", "-")
        clearViewport()
        clearTypeList()
        clearLive()
        curAnalyzed = nil
        curFolder = nil
        return
    end
    curFolder = folder
    local total = 0
    local mass = 0
    local counts = {}
    local colors = {}
    for _, m in ipairs(folder:GetChildren()) do
        if m:IsA("Model") and m:FindFirstChild("PPart") then
            total = total + 1
            counts[m.Name] = (counts[m.Name] or 0) + 1
            pcall(function() mass = mass + m.PPart:GetMass() end)
            if not colors[m.Name] then
                colors[m.Name] = m.PPart.Color
            end
        end
    end
    local nTypes = 0
    for _ in pairs(counts) do nTypes = nTypes + 1 end
    setInfo("Блоков", tostring(total))
    setInfo("Типов", tostring(nTypes))
    if mass > 0 then
        setInfo("Масса", string.format("%.0f", mass))
    else
        setInfo("Масса", "-")
    end
    local sizeVec = renderBuild(folder, zoneObjOf(plrName), typeFilter)
    if sizeVec then
        setInfo("Размер", string.format("%.0f x %.0f x %.0f", sizeVec.X, sizeVec.Y, sizeVec.Z))
    else
        setInfo("Размер", "-")
    end
    fillTypeList(counts, colors)
    curAnalyzed = plrName
    clearLive()
    table.insert(liveConns, folder.ChildAdded:Connect(function() scheduleLive(plrName) end))
    table.insert(liveConns, folder.ChildRemoved:Connect(function() scheduleLive(plrName) end))
end

rerenderCurrent = function()
    if curFolder and curAnalyzed then
        renderBuild(curFolder, zoneObjOf(curAnalyzed), typeFilter)
    end
end

refreshOptions = function()
    local names = {}
    OPT2REAL = {}
    for _, pl in ipairs(Players:GetPlayers()) do
        local tag = ""
        if pl == player then tag = " (ты)" end
        local disp = pl.Name .. tag .. " [" .. teamNameOf(pl) .. "] " .. countBlocksOf(pl.Name)
        OPT2REAL[disp] = pl.Name
        table.insert(names, disp)
    end
    table.sort(names)
    pcall(function() plrDrop:Set(names) end)
end

trackConn(RunService.RenderStepped:Connect(function(dt)
    if not win.Visible then return end
    pcall(function()
        topGrad.Rotation = (os.clock() * 40) % 360
    end)
    if not pageAnalyze.Visible then return end
    yaw = yaw + dt * 0.5
    pcall(function()
        cam.CFrame = CFrame.fromEulerAnglesYXZ(-0.4, yaw, 0) * CFrame.new(0, 0, camDist)
    end)
end))

local NOT_BLOCKS = { Gold = true }

local function getOwned()
    local owned = {}
    local data = player:FindFirstChild("Data")
    if not data then return owned end
    for _, c in ipairs(data:GetChildren()) do
        local num = tonumber(c.Value)
        if num and num > 0 and not NOT_BLOCKS[c.Name] then
            local used = c:FindFirstChild("Used")
            local usedVal = used and tonumber(used.Value) or 0
            local free = math.floor(num - usedVal)
            if free > 0 then owned[c.Name] = free end
        end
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
            if num then
                local used = c:FindFirstChild("Used")
                local usedVal = used and tonumber(used.Value) or 0
                return math.max(0, math.floor(num - usedVal))
            end
        end
    end
    return 0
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
        local entryById = {}
        for _, e in ipairs(entries) do entryById[e.id] = e end
        local ovByBlock = {}
        for _, blk in ipairs(folder:GetChildren()) do
            local ovs = nil
            for _, d in ipairs(blk:GetDescendants()) do
                if d:IsA("ObjectValue") and d.Value then
                    ovs = ovs or {}
                    table.insert(ovs, d)
                end
            end
            if ovs then ovByBlock[blk] = ovs end
        end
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
                        if blk ~= ctrl and ovByBlock[blk] then
                            for _, d in ipairs(ovByBlock[blk]) do
                                local v = d.Value
                                if v == ctrl or (typeof(v) == "Instance" and v:IsDescendantOf(ctrl)) then
                                    connected[blk] = blockToId[blk]
                                    break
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
                                local ce = entryById[cid]
                                if ce then
                                    table.insert(ce.binds, { tid, p.port, key, p.action })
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

local function phasePlace(entries, myZone, theirZone)
    local base = zoneCFOfZone(myZone)
    local src = zoneCFOfZone(theirZone)
    local function relOf(cf) return base * src:ToObjectSpace(cf) end
    local owned = getOwned()

    local function countNew(before)
        local n = 0
        local f = ownBlocksFolder()
        if f then
            for _, m in ipairs(f:GetChildren()) do
                if m:IsA("Model") and m:FindFirstChild("PPart") and not before[m] then n = n + 1 end
            end
        end
        return n
    end

    local function snapBefore()
        local seen = {}
        local f = ownBlocksFolder()
        if f then
            for _, m in ipairs(f:GetChildren()) do
                if m:IsA("Model") and m:FindFirstChild("PPart") then seen[m] = true end
            end
        end
        return seen
    end

    local function turboFire(list, before, label, budget)
        local bt = getTool("BuildingTool")
        local placeRF = bt and bt:FindFirstChild("RF")
        if not placeRF then return 0 end
        local startN = countNew(before)
        local fired = 0
        local BATCH = State.turboBatch
        local GAP = State.gap
        for i, entry in ipairs(list) do
            if State.stopBuild then break end
            if fired >= (budget or State.maxBlocks) then break end
            local chNow = player.Character
            if not (chNow and toolReady(chNow:FindFirstChild("BuildingTool"))) then
                bt = getTool("BuildingTool")
                placeRF = bt and bt:FindFirstChild("RF")
                if not placeRF then break end
                local mp = MODE_PRESETS[State.buildMode] or MODE_PRESETS.fast
                if mp.settle > 0 then
                    task.wait(mp.settle)
                end
            end
            local bName = entry.name
            local amt = math.max(1, getBlockAmount(bName, owned))
            local target = relOf(entry.cf)
            entry.targetCF = target
            local rel = myZone.CFrame:ToObjectSpace(target)
            local secTarget = entry.secCF and relOf(entry.secCF) or nil
            task.spawn(function()
                pcall(function()
                    if secTarget then
                        placeRF:InvokeServer(bName, amt, myZone, nil, true, target, secTarget)
                    else
                        placeRF:InvokeServer(bName, amt, myZone, rel, true, true)
                    end
                end)
            end)
            fired = fired + 1
            if State.blockDelay > 0 then
                task.wait(State.blockDelay)
            end
            if fired % BATCH == 0 then
                setStatus(label .. " " .. i .. "/" .. #list)
                local hb = (MODE_PRESETS[State.buildMode] or MODE_PRESETS.fast).hb
                for _ = 1, hb do
                    RunService.Heartbeat:Wait()
                end
            end
            if fired % 10 == 0 then
                local pending = fired + startN - countNew(before)
                if pending > GAP then
                    local t0 = os.clock()
                    while os.clock() - t0 < 0.3 and not State.stopBuild do
                        task.wait(0.05)
                        if fired + startN - countNew(before) <= GAP / 2 then break end
                    end
                end
            end
        end
        if not State.stopBuild and fired > 0 then
            setStatus("Жду блоки от сервера...")
            local t0 = os.clock()
            local lastN = -1
            while os.clock() - t0 < 2 and not State.stopBuild do
                task.wait(0.1)
                local n = countNew(before)
                if n >= startN + fired then break end
                if n == lastN and os.clock() - t0 > 0.6 then break end
                lastN = n
            end
        end
        return fired
    end

    local function matchNew(before, list)
        local newBlocks = {}
        local f1 = ownBlocksFolder()
        if f1 then
            for _, m in ipairs(f1:GetChildren()) do
                if m:IsA("Model") and m:FindFirstChild("PPart") and not before[m] then
                    table.insert(newBlocks, m)
                end
            end
        end
        local usedMap = {}
        for _, entry in ipairs(list or entries) do
            if State.stopBuild then break end
            if not entry.placed then
                local tpos = entry.targetCF and entry.targetCF.Position
                if tpos then
                    local best, bestD = nil, 2
                    for _, m in ipairs(newBlocks) do
                        if not usedMap[m] then
                            local d = (m.PPart.Position - tpos).Magnitude
                            if d < bestD then
                                bestD = d
                                best = m
                            end
                        end
                    end
                    if best then
                        usedMap[best] = true
                        entry.placed = best
                    end
                end
            end
        end
    end

    local groups, order = {}, {}
    for _, entry in ipairs(entries) do
        if not groups[entry.name] then
            groups[entry.name] = {}
            order[#order + 1] = entry.name
        end
        table.insert(groups[entry.name], entry)
    end

    local before = snapBefore()

    local function reconcileByPosition(list)
        local f = ownBlocksFolder()
        if not f then return end
        local newBlocks = {}
        for _, m in ipairs(f:GetChildren()) do
            if m:IsA("Model") and m:FindFirstChild("PPart") and not before[m] then
                table.insert(newBlocks, m)
            end
        end
        if #newBlocks == 0 then return end
        local used = {}
        for _, entry in ipairs(list) do
            if not entry.placed and entry.targetCF then
                local tp = entry.targetCF.Position
                local best, bestD = nil, 0.5
                for _, m in ipairs(newBlocks) do
                    if not used[m] then
                        local d = (m.PPart.Position - tp).Magnitude
                        if d < bestD then
                            bestD = d
                            best = m
                        end
                    end
                end
                if best then
                    used[best] = true
                    entry.placed = best
                end
            end
        end
    end

    local firedAll = 0
    for gi, bName in ipairs(order) do
        if State.stopBuild then break end
        local g = groups[bName]
        local budget = State.maxBlocks - firedAll
        if budget <= 0 then break end
        local firedN = turboFire(g, before, "Ставлю " .. bName .. " " .. gi .. "/" .. #order, budget)
        firedAll = firedAll + firedN
        if not State.stopBuild then matchNew(before, g) end
        if firedN == 0 then
            task.wait(0.5)
            local retryG = {}
            for _, e in ipairs(g) do
                if not e.placed then retryG[#retryG + 1] = e end
            end
            firedN = turboFire(retryG, before, "Доставляю " .. bName .. " " .. gi .. "/" .. #order, budget)
            firedAll = firedAll + firedN
            if not State.stopBuild then matchNew(before, retryG) end
            if firedN == 0 then break end
        end
    end

    local placed = 0
    local failed = {}
    for _, entry in ipairs(entries) do
        if entry.placed then
            placed = placed + 1
        else
            table.insert(failed, entry)
        end
    end

    if not State.stopBuild and #failed > 0 then
        setStatus("Сверяю поставленное...")
        reconcileByPosition(failed)
        placed = 0
        failed = {}
        for _, entry in ipairs(entries) do
            if entry.placed then
                placed = placed + 1
            else
                table.insert(failed, entry)
            end
        end
    end

    local passes = 0
    while not State.stopBuild and #failed > 0 and passes < 2 do
        passes = passes + 1
        setStatus("Жду оставшиеся блоки от сервера...")
        local tHold = os.clock()
        while os.clock() - tHold < 1 and not State.stopBuild do
            task.wait(0.1)
        end
        reconcileByPosition(failed)
        placed = 0
        failed = {}
        for _, entry in ipairs(entries) do
            if entry.placed then
                placed = placed + 1
            else
                table.insert(failed, entry)
            end
        end
        if #failed == 0 then break end
        local retryGroups, retryOrder = {}, {}
        for _, entry in ipairs(failed) do
            if not retryGroups[entry.name] then
                retryGroups[entry.name] = {}
                retryOrder[#retryOrder + 1] = entry.name
            end
            table.insert(retryGroups[entry.name], entry)
        end
        for gi, bName in ipairs(retryOrder) do
            if State.stopBuild then break end
            setStatus("Доставляю " .. bName .. " (" .. #failed .. " шт)...")
            local firedN = turboFire(retryGroups[bName], before, "Доставляю " .. bName .. " " .. gi .. "/" .. #retryOrder, State.maxBlocks)
            if not State.stopBuild then matchNew(before, retryGroups[bName]) end
            if firedN == 0 then break end
        end
        placed = 0
        failed = {}
        for _, entry in ipairs(entries) do
            if entry.placed then
                placed = placed + 1
            else
                table.insert(failed, entry)
            end
        end
        if not State.stopBuild and #failed > 0 then
            reconcileByPosition(failed)
            placed = 0
            failed = {}
            for _, entry in ipairs(entries) do
                if entry.placed then
                    placed = placed + 1
                else
                    table.insert(failed, entry)
                end
            end
        end
    end

    return placed, failed
end

local function fixTwoPartAnchors(entries)
    local st, prf = getRF("PropertiesTool", { "SetPropertieRF" })
    if not prf then return 0 end
    local n = 0
    for _, entry in ipairs(entries) do
        if State.stopBuild then break end
        local b = entry.placed
        if b and TWO_PART[entry.name] and b:FindFirstChild("PPart") then
            local pp = b.PPart
            if pp.Anchored ~= entry.anchored then
                setStatus("Якоря верёвок: " .. entry.name)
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
    local st, scaleRF = getRF("ScalingTool", { "RF" })
    if not scaleRF then return 0 end
    local jobs = {}
    for _, entry in ipairs(entries) do
        local b = entry.placed
        if b and b:FindFirstChild("PPart") then
            local sz = entry.size
            if math.abs(sz.X - 2) > 0.05 or math.abs(sz.Y - 2) > 0.05 or math.abs(sz.Z - 2) > 0.05 then
                jobs[#jobs + 1] = { b, sz, entry.targetCF or entry.cf }
            end
        end
    end
    local n = #jobs
    if n == 0 then return 0 end
    local BATCH = 10
    for i = 1, n, BATCH do
        if State.stopBuild then break end
        local chNow = player.Character
        if not (chNow and toolReady(chNow:FindFirstChild("ScalingTool"))) then
            st = getTool("ScalingTool")
            scaleRF = st and st:FindFirstChild("RF")
            if not scaleRF then break end
        end
        for j = i, math.min(i + BATCH - 1, n) do
            local job = jobs[j]
            task.spawn(function()
                pcall(function() scaleRF:InvokeServer(job[1], job[2], job[3]) end)
            end)
        end
        setStatus("Масштаб " .. math.min(i + BATCH - 1, n) .. "/" .. n)
        task.wait(State.scaleWait)
    end
    if not State.stopBuild then task.wait(0.2) end
    return n
end

local function readColor(b)
    local c = nil
    pcall(function() c = b.PPart.Color end)
    return c
end

local function colorClose(c1, c2)
    if not c1 or not c2 then return false end
    return math.abs(c1.R - c2.R) <= 0.01
        and math.abs(c1.G - c2.G) <= 0.01
        and math.abs(c1.B - c2.B) <= 0.01
end

local function paintOne(paintRF, b, color)
    local tries = {
        function() paintRF:InvokeServer({ { b, color } }) end,
        function() paintRF:InvokeServer({ { b, { color.R, color.G, color.B } } }) end,
        function() paintRF:InvokeServer(b, color) end,
    }
    for _, fire in ipairs(tries) do
        pcall(fire)
        task.wait(0.05)
        if colorClose(readColor(b), color) then return true end
    end
    return false
end

local function phasePaint(entries)
    local pairsList = {}
    for _, entry in ipairs(entries) do
        local b = entry.placed
        if b and b:FindFirstChild("PPart") then
            table.insert(pairsList, { b, entry.color })
        end
    end
    local n = #pairsList
    if n == 0 then return 0 end
    local pTool, paintRF = getRF("PaintingTool", { "RF" })
    if not paintRF then return 0 end
    local processed = 0
    local retry = {}
    local function checkTool()
        local chNow = player.Character
        if not (chNow and toolReady(chNow:FindFirstChild("PaintingTool"))) then
            pTool = getTool("PaintingTool")
            paintRF = pTool and pTool:FindFirstChild("RF")
        end
        return paintRF ~= nil
    end
    local function fireChunked(list, size)
        local chunk = {}
        local sends = {}
        for _, pr in ipairs(list) do
            if State.stopBuild then break end
            chunk[#chunk + 1] = pr
            if #chunk >= (size or 25) then
                sends[#sends + 1] = chunk
                chunk = {}
            end
        end
        if #chunk > 0 then sends[#sends + 1] = chunk end
        for _, send in ipairs(sends) do
            task.spawn(function()
                pcall(function() paintRF:InvokeServer(send) end)
            end)
        end
    end

    local function fireWave(list)
        for pass = 1, 3 do
            if State.stopBuild then break end
            if not checkTool() then break end
            if not State.paintParallel then
                for _, pr in ipairs(list) do
                    if State.stopBuild then break end
                    if not colorClose(readColor(pr[1]), pr[2]) then
                        paintOne(paintRF, pr[1], pr[2])
                    end
                end
                local left = {}
                for _, pr in ipairs(list) do
                    if State.stopBuild then break end
                    if not colorClose(readColor(pr[1]), pr[2]) then
                        left[#left + 1] = pr
                    end
                end
                list = left
            else
                if pass == 1 then
                    fireChunked(list)
                elseif pass == 2 then
                    fireChunked(list, 8)
                else
                    for _, pr in ipairs(list) do
                        if State.stopBuild then break end
                        State.lastAct = os.clock()
                        if not colorClose(readColor(pr[1]), pr[2]) then
                            paintOne(paintRF, pr[1], pr[2])
                        end
                    end
                end
                task.wait(State.paintWait)
                local left = {}
                for _, pr in ipairs(list) do
                    if State.stopBuild then break end
                    if not colorClose(readColor(pr[1]), pr[2]) then
                        left[#left + 1] = pr
                    end
                end
                list = left
            end
            if #list == 0 or State.stopBuild then break end
        end
        return list
    end
    for i = 1, n, State.paintBatch do
        if State.stopBuild then break end
        if not checkTool() then break end
        local top = math.min(i + State.paintBatch - 1, n)
        local slice = {}
        for j = i, top do
            slice[#slice + 1] = pairsList[j]
        end
        if State.paintParallel then
            fireChunked(slice)
        else
            for _, pr in ipairs(slice) do
                pcall(function() paintRF:InvokeServer({ { pr[1], pr[2] } }) end)
            end
        end
        processed = processed + #slice
        task.wait(State.paintWait)
        for _, pr in ipairs(slice) do
            if not colorClose(readColor(pr[1]), pr[2]) then
                retry[#retry + 1] = pr
            end
        end
        setStatus("Краска " .. processed .. "/" .. n)
    end
    if #retry > 0 and not State.stopBuild then
        if not checkTool() then retry = {} end
        setStatus("Краска " .. processed .. "/" .. n .. " (докрашиваю)")
        retry = fireWave(retry)
    end
    local failed = {}
    for _, pr in ipairs(pairsList) do
        if not colorClose(readColor(pr[1]), pr[2]) then
            failed[#failed + 1] = pr
        end
    end
    if #failed > 0 and not State.stopBuild then
        if not checkTool() then failed = {} end
        task.wait(0.2)
        failed = fireWave(failed)
    end
    local final = 0
    for _, pr in ipairs(pairsList) do
        if colorClose(readColor(pr[1]), pr[2]) then final = final + 1 end
    end
    if final >= n then
        setStatus("Краска " .. final .. "/" .. n, THEME.Ok)
    else
        setStatus("Краска " .. final .. "/" .. n .. " сервер не принял", THEME.Danger)
    end
    return final
end

local function transpStr(t)
    return string.format("%g", math.floor(math.clamp(t, 0, 1) * 100 + 0.5) / 100)
end

local function pctStr(t)
    return tostring(math.floor(t * 100 + 0.5))
end

local function readTransp(b)
    local cur = nil
    pcall(function() cur = b.PPart.Transparency end)
    return cur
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

local function setLocalTransp(b, t)
    pcall(function()
        local pp = b:FindFirstChild("PPart")
        if pp then pp.Transparency = t end
    end)
    setOtherPartsTransp(b, t)
end

local function applyTransparency(propRF, b, target)
    local cur = readTransp(b)
    if cur and math.abs(cur - target) <= 0.02 then
        setOtherPartsTransp(b, target)
        return
    end
    local tries = { transpStr(target), target, pctStr(target) }
    for _, v in ipairs(tries) do
        pcall(function() propRF:InvokeServer("Transparency", { b }, v) end)
        task.wait(0.12)
        cur = readTransp(b)
        if cur and math.abs(cur - target) <= 0.02 then
            setOtherPartsTransp(b, target)
            return
        end
    end
    if cur and cur >= 0.99 and target < 0.99 then
        pcall(function() propRF:InvokeServer("Transparency", { b }, transpStr(0)) end)
        task.wait(0.1)
        setOtherPartsTransp(b, 0)
        return
    end
    setLocalTransp(b, target)
end

local function readNumValue(b, propName)
    local v = nil
    pcall(function()
        local pv = b:FindFirstChild(propName) or b:FindFirstChild(propName, true)
        if pv and (pv:IsA("IntValue") or pv:IsA("NumberValue")) then v = pv.Value end
    end)
    return v
end

local function readConstraintValues(b)
    local vals = {}
    pcall(function()
        local pp = b:FindFirstChild("PPart")
        if not pp then return end
        local spc = pp:FindFirstChildOfClass("SpringConstraint")
        if spc then
            vals.Stiffness = spc.Stiffness
            vals.Damping = spc.Damping
            vals.TargetLength = spc.FreeLength
            local pcc = pp:FindFirstChildOfClass("PrismaticConstraint")
            if pcc then
                vals.MaxLength = pcc.UpperLimit
                vals.MinLength = pcc.LowerLimit
            end
        end
        local rc = pp:FindFirstChildOfClass("RodConstraint") or pp:FindFirstChildOfClass("RopeConstraint")
        if rc then
            vals.Length = rc.Length
            if rc:IsA("RodConstraint") then vals.AngleLimit = rc.LimitAngle0 end
        end
    end)
    return vals
end

local function forceConstraintValues(b, vals)
    pcall(function()
        local pp = b:FindFirstChild("PPart")
        if not pp then return end
        local spc = pp:FindFirstChildOfClass("SpringConstraint")
        if spc then
            if vals.Stiffness then spc.Stiffness = vals.Stiffness end
            if vals.Damping then spc.Damping = vals.Damping end
            if vals.TargetLength then spc.FreeLength = vals.TargetLength end
            local pcc = pp:FindFirstChildOfClass("PrismaticConstraint")
            if pcc then
                if vals.MaxLength then pcc.UpperLimit = vals.MaxLength end
                if vals.MinLength then pcc.LowerLimit = vals.MinLength end
            end
        end
        local rc = pp:FindFirstChildOfClass("RodConstraint") or pp:FindFirstChildOfClass("RopeConstraint")
        if rc then
            if vals.Length then rc.Length = vals.Length end
            if rc:IsA("RodConstraint") and vals.AngleLimit then rc.LimitAngle0 = vals.AngleLimit end
        end
    end)
end

local function phaseProps(entries)
    local prTool, propRF = getRF("PropertiesTool", { "SetPropertieRF", "RF" })
    if not propRF then return 0 end
    local n = 0

    local anchFalse, anchTrue = {}, {}
    for _, entry in ipairs(entries) do
        local b = entry.placed
        if b and b.Parent and b:FindFirstChild("PPart") and b.PPart.Anchored ~= entry.anchored then
            if entry.anchored then
                anchTrue[#anchTrue + 1] = b
            else
                anchFalse[#anchFalse + 1] = b
            end
        end
    end
    if #anchFalse > 0 or #anchTrue > 0 then
        setStatus("Якоря блоков...")
        local function anchorList(list, val)
            for i = 1, #list, 50 do
                local chunk = {}
                for j = i, math.min(i + 49, #list) do
                    chunk[#chunk + 1] = list[j]
                end
                pcall(function() propRF:InvokeServer("Anchored", chunk, tostring(val)) end)
                task.wait(0.15)
            end
        end
        anchorList(anchFalse, false)
        anchorList(anchTrue, true)
        for _, e2 in ipairs(entries) do
            local b2 = e2.placed
            if b2 and b2.Parent and b2:FindFirstChild("PPart") and b2.PPart.Anchored ~= e2.anchored then
                pcall(function() propRF:InvokeServer("Anchored", { b2 }, tostring(e2.anchored)) end)
                task.wait(0.08)
                if b2.PPart.Anchored ~= e2.anchored then
                    pcall(function() propRF:InvokeServer("Anchored", { b2 }) end)
                    task.wait(0.08)
                end
                if b2.PPart.Anchored == e2.anchored then n = n + 1 end
            end
        end
    end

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
        local numV = tonumber(key) or 0
        setStatus("Прозрачность " .. pctStr(numV) .. "%...")
        for i = 1, #g, 100 do
            local chunkE = {}
            for j = i, math.min(i + 99, #g) do
                chunkE[#chunkE + 1] = g[j]
            end
            pcall(function()
                local chunk = {}
                for _, e in ipairs(chunkE) do chunk[#chunk + 1] = e.placed end
                propRF:InvokeServer("Transparency", chunk, key)
            end)
            task.wait(0.15)
            local badE = {}
            for _, e in ipairs(chunkE) do
                local cur = readTransp(e.placed)
                if not cur or math.abs(cur - e.transparency) > 0.02 then
                    badE[#badE + 1] = e
                end
            end
            if #badE > 0 then
                pcall(function()
                    local chunk = {}
                    for _, e in ipairs(badE) do chunk[#chunk + 1] = e.placed end
                    propRF:InvokeServer("Transparency", chunk, numV)
                end)
                task.wait(0.15)
                badE = {}
                for _, e in ipairs(chunkE) do
                    local cur = readTransp(e.placed)
                    if not cur or math.abs(cur - e.transparency) > 0.02 then
                        badE[#badE + 1] = e
                    end
                end
            end
            n = n + #chunkE
            for _, e in ipairs(badE) do
                if State.stopBuild then break end
                applyTransparency(propRF, e.placed, e.transparency)
            end
        end
    end

    for _, entry in ipairs(entries) do
        if State.stopBuild then break end
        local b = entry.placed
        if b and b.Parent and b:FindFirstChild("PPart") and entry.transparency > 0.01 then
            setOtherPartsTransp(b, entry.transparency)
        end
    end

    local propJobs, jobOrder = {}, {}
    local boolJobs, boolOrder = {}, {}
    for _, entry in ipairs(entries) do
        local b = entry.placed
        if b and b:FindFirstChild("PPart") then
            if not TWO_PART[entry.name] then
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
                    local key = rname .. "|" .. sval
                    if not propJobs[key] then
                        propJobs[key] = { rname = rname, sval = sval, items = {} }
                        jobOrder[#jobOrder + 1] = key
                    end
                    table.insert(propJobs[key].items, { b = b, propName = propName, val = val })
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
                    if not boolJobs[rname2] then
                        boolJobs[rname2] = {}
                        boolOrder[#boolOrder + 1] = rname2
                    end
                    table.insert(boolJobs[rname2], { b = b, propName = propName, val = val })
                end
            end
        end
    end

    for _, key in ipairs(jobOrder) do
        local job = propJobs[key]
        for i = 1, #job.items, State.propBatch do
            if State.stopBuild then break end
            local chunk = {}
            for j = i, math.min(i + State.propBatch - 1, #job.items) do
                chunk[#chunk + 1] = job.items[j]
            end
            setStatus("Отвёртка: " .. job.rname .. " " .. math.min(i + State.propBatch - 1, #job.items) .. "/" .. #job.items)
            pcall(function()
                local models = {}
                for _, it in ipairs(chunk) do models[#models + 1] = it.b end
                propRF:InvokeServer(job.rname, models, job.sval)
            end)
            task.wait(State.propWait)
            for _, it in ipairs(chunk) do
                local got = readNumValue(it.b, it.propName)
                if got ~= nil and math.abs(tonumber(got) - tonumber(it.val)) > 0.001 then
                    pcall(function()
                        propRF:InvokeServer(job.rname, { it.b }, job.sval)
                    end)
                    task.wait(0.05)
                end
                n = n + 1
            end
        end
    end

    for _, rname2 in ipairs(boolOrder) do
        local list = boolJobs[rname2]
        for i = 1, #list, State.propBatch do
            if State.stopBuild then break end
            local models = {}
            for j = i, math.min(i + State.propBatch - 1, #list) do
                models[#models + 1] = list[j].b
            end
            setStatus("Отвёртка: " .. rname2 .. " " .. math.min(i + State.propBatch - 1, #list) .. "/" .. #list)
            pcall(function()
                propRF:InvokeServer(rname2, models)
            end)
            task.wait(State.propWait)
            for j2 = i, math.min(i + State.propBatch - 1, #list) do
                local it = list[j2]
                local cur2 = nil
                pcall(function()
                    local pv2 = it.b:FindFirstChild(it.propName) or it.b:FindFirstChild(it.propName, true)
                    if pv2 and pv2:IsA("BoolValue") then cur2 = pv2.Value end
                end)
                if cur2 ~= it.val then
                    pcall(function()
                        propRF:InvokeServer(rname2, { it.b }, tostring(it.val))
                    end)
                    task.wait(0.05)
                end
                n = n + 1
            end
        end
    end
    return n
end

local function phaseConstraintProps(entries)
    local prTool, propRF = getRF("PropertiesTool", { "SetPropertieRF", "RF" })
    if not propRF then return 0 end
    local n = 0
    local totalTP = 0
    for _, entry in ipairs(entries) do
        if entry.placed and TWO_PART[entry.name] and next(entry.nums) then totalTP = totalTP + 1 end
    end
    local idxTP = 0
    for _, entry in ipairs(entries) do
        if State.stopBuild then break end
        local b = entry.placed
        if b and b.Parent and TWO_PART[entry.name] and next(entry.nums) then
            idxTP = idxTP + 1
            setStatus("Пружины/верёвки " .. idxTP .. "/" .. totalTP)
            for propName, val in pairs(entry.nums) do
                if State.stopBuild then break end
                local want = tonumber(val)
                if want then
                    local rname = NUM_PROP_REMOTE[propName] or propName
                    local done = false
                    for attempt = 1, 3 do
                        pcall(function()
                            if attempt == 2 then
                                propRF:InvokeServer(rname, { b }, want)
                            else
                                propRF:InvokeServer(rname, { b }, tostring(want))
                            end
                        end)
                        task.wait(0.12)
                        local cur = readConstraintValues(b)[propName]
                        if cur ~= nil and math.abs(cur - want) <= 0.02 * math.max(1, math.abs(want)) then
                            done = true
                            break
                        end
                    end
                    if done then
                        n = n + 1
                    else
                        forceConstraintValues(b, { [propName] = want })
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
    local prTool, propRF = getRF("PropertiesTool", { "SetPropertieRF", "RF" })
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

local bindLines = {}

local function clearBindLines()
    for _, trio in ipairs(bindLines) do
        pcall(function() trio[1]:Destroy() end)
        pcall(function() trio[2]:Destroy() end)
        pcall(function() trio[3]:Destroy() end)
    end
    bindLines = {}
end

local function drawBindLine(fromModel, toModel)
    pcall(function()
        local pa = fromModel:FindFirstChild("PPart")
        local pb = toModel:FindFirstChild("PPart")
        if not pa or not pb then return end
        local a0 = new("Attachment", {}, pa)
        local a1 = new("Attachment", {}, pb)
        local beam = new("Beam", {
            Attachment0 = a0,
            Attachment1 = a1,
            Width0 = 0.15,
            Width1 = 0.15,
            FaceCamera = true,
            LightEmission = 1,
            Color = ColorSequence.new(THEME.Accent, Color3.fromRGB(255, 120, 200)),
            Transparency = NumberSequence.new(0.1),
        }, pa)
        table.insert(bindLines, { a0, a1, beam })
        State.lastAct = os.clock()
    end)
end

local function phaseBinds(entries)
    local bTool, bindRF = getRF("BindTool", { "RF" })
    if not bindRF then return 0 end
    local idToNew = {}
    for _, entry in ipairs(entries) do
        if entry.placed and entry.placed.Parent then
            idToNew[entry.id] = entry.placed
        end
    end
    local done = 0
    local total = 0
    for _, entry in ipairs(entries) do
        if State.stopBuild then break end
        local ctrl = entry.placed
        if ctrl and ctrl.Parent and #entry.binds > 0 then
            total = total + 1
            setStatus("Механизмы: " .. ctrl.Name)
            local keyedActs, keyedKeys, unkeyedActs = {}, {}, {}
            local isSeat = isSeatController(ctrl)
            for _, row in ipairs(entry.binds) do
                local tid, portName, key = row[1], row[2], row[3]
                local target = idToNew[tid]
                if target then
                    local action = row[4]
                    if not action or action == "" then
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
                    bindRF:InvokeServer(unkeyedActs, { ctrl }, {}, false, isSeat)
                end)
                ok = ok or ok2
            end
            task.wait(State.bindWait)
            if ok then
                done = done + 1
                local drawn = {}
                for _, row in ipairs(entry.binds) do
                    local tgt = idToNew[row[1]]
                    if tgt and tgt.Parent and not drawn[tgt] then
                        drawn[tgt] = true
                        drawBindLine(ctrl, tgt)
                    end
                end
            end
        end
    end
    return done, total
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

local function planMissing(entries)
    local owned = getOwned()
    local needed = {}
    for _, e in ipairs(entries) do needed[e.name] = (needed[e.name] or 0) + 1 end
    local missing = {}
    for name, cnt in pairs(needed) do
        local have = getBlockAmount(name, owned)
        if have < cnt then
            missing[name] = cnt - have
        end
    end
    return owned, missing
end

local function dupeBlockScale(name, need)
    local myZone = zoneOf(player)
    if not myZone then return false end
    local bt = getTool("BuildingTool")
    local placeRF = bt and bt:FindFirstChild("RF")
    if not placeRF then return false end
    local have = getBlockAmount(name)
    if have < 1 then return false end
    local f = ownBlocksFolder()
    if not f then return false end
    local beforeMap = {}
    for _, m in ipairs(f:GetChildren()) do beforeMap[m] = true end
    local okPlace = pcall(function()
        placeRF:InvokeServer(name, have, myZone, CFrame.new(0, 2, 0), true, true)
    end)
    if not okPlace then return false end
    setStatus("Дюп " .. name .. ": ставлю сид...")
    local dupBlock = nil
    local t0 = os.clock()
    while os.clock() - t0 < 4 do
        for _, m in ipairs(f:GetChildren()) do
            if m:IsA("Model") and m.Name == name and not beforeMap[m] and m:FindFirstChild("PPart") then
                dupBlock = m
                break
            end
        end
        if dupBlock then break end
        task.wait(0.05)
    end
    if not dupBlock then return false end
    local st = getTool("ScalingTool")
    local scaleRF = st and st:FindFirstChild("RF")
    if not scaleRF then return false end
    local dupeSize = Vector3.new(251.79899597168, 1.1754999560161e-38, 298.99996948242)
    pcall(function()
        if math.abs(myZone.CFrame.LookVector.X) > 0.5 then
            dupeSize = Vector3.new(298.99996948242, 1.1754999560161e-38, 251.79899597168)
        end
    end)
    local dupeCF = nil
    pcall(function()
        dupeCF = CFrame.new(myZone.Position.X, -3.0000000054978e38, myZone.Position.Z, 1, 0, 0, 0, 1, 0, 0, 0, 1)
    end)
    if not dupeCF then return false end
    local calls = math.max(1, math.ceil((need - have) / 4) + 1)
    setStatus("Дюп " .. name .. ": масштаб " .. calls .. " вызовов")
    for i = 1, calls do
        task.spawn(function()
            pcall(function() scaleRF:InvokeServer(dupBlock, dupeSize, dupeCF) end)
        end)
        task.wait(0.03)
        if i % 10 == 0 then State.lastAct = os.clock() end
    end
    local got = false
    local t1 = os.clock()
    setStatus("Дюп " .. name .. ": жду реакцию сервера...")
    while os.clock() - t1 < 3 do
        if getBlockAmount(name) > have then
            got = true
            break
        end
        task.wait(0.1)
        State.lastAct = os.clock()
    end
    pcall(function()
        local dt = getTool("DeleteTool") or getTool("DeletingTool")
        local delRF = dt and dt:FindFirstChild("RF")
        if delRF and dupBlock.Parent then delRF:InvokeServer(dupBlock) end
    end)
    return got
end

local function isRegularName(name)
    if type(name) ~= "string" then return false end
    return string.find(string.lower(name), "block", 1, true) ~= nil
end

local function dupeBlockPiston(name, need)
    local myZone = zoneOf(player)
    if not myZone then return 0 end
    if getBlockAmount(name) < 1 then return 0 end
    if getBlockAmount("Piston") < 1 or getBlockAmount("WoodBlock") < 1 then return 0 end
    local bt = getTool("BuildingTool")
    local placeRF = bt and bt:FindFirstChild("RF")
    if not placeRF then return 0 end
    local f = ownBlocksFolder()
    if not f then return 0 end
    local ch = waitAlive()
    local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
    if not hrp then return 0 end
    local zoneCF, zoneSize = zoneBoundsOf(myZone)
    if not zoneCF or not zoneSize then return 0 end
    local oldHRP = hrp.CFrame
    local halfZ = zoneSize.Z / 2
    local playerRel = zoneCF:PointToObjectSpace(hrp.Position)
    local backSignZ = (playerRel.Z >= 0) and 1 or -1
    local backZ = backSignZ * (halfZ - 5)
    local colX = Vector3.new(backSignZ, 0, 0)
    local colY = Vector3.new(0, 0, backSignZ)
    local colZ = Vector3.new(0, -1, 0)
    local MAX_PER_MACHINE = 95
    local standPlatform = nil
    local keeperConn = nil

    local function stopKeeper()
        if keeperConn then
            pcall(function() keeperConn:Disconnect() end)
            keeperConn = nil
        end
    end

    local function startKeeper()
        if keeperConn then return end
        keeperConn = RunService.Heartbeat:Connect(function()
            if standPlatform and standPlatform.Parent and hrp and hrp.Parent then
                local center = standPlatform.Position + Vector3.new(0, 2.5, 0)
                if hrp.Anchored then hrp.Anchored = false end
                if (hrp.Position - center).Magnitude > 2.0 then
                    hrp.AssemblyLinearVelocity = Vector3.zero
                    hrp.AssemblyAngularVelocity = Vector3.zero
                    hrp.CFrame = CFrame.new(center)
                end
            end
        end)
    end

    local function restorePlayer()
        stopKeeper()
        if standPlatform then
            pcall(function() standPlatform:Destroy() end)
            standPlatform = nil
        end
        pcall(function()
            hrp.Anchored = false
            hrp.AssemblyLinearVelocity = Vector3.zero
            hrp.AssemblyAngularVelocity = Vector3.zero
            hrp.CFrame = oldHRP + Vector3.new(0, 4, 0)
        end)
    end

    local function fireQueue(piston, extend)
        pcall(function()
            local rs = game:GetService("ReplicatedStorage")
            local ils = rs:FindFirstChild("InputLocalScript") or rs:WaitForChild("InputLocalScript", 2)
            if not ils then return end
            local q = ils:WaitForChild("QueueBlocksRequest", 2)
            if not q then return end
            local char = player.Character or ch
            if extend then
                q:FireServer({{piston, true, false, false, char, true, false, true, true, false}})
            else
                q:FireServer({{piston, true, false, false, char, true, false, true, false, true}})
            end
        end)
    end

    local function repickTool()
        local bTool = nil
        pcall(function()
            local bp = backpackOf()
            bTool = player.Character:FindFirstChild("BuildingTool") or (bp and bp:FindFirstChild("BuildingTool"))
        end)
        if bTool then
            pcall(function()
                local bp2 = backpackOf()
                if not bp2 then return end
                bTool.Parent = bp2
                task.wait()
                bTool.Parent = player.Character
                task.wait()
                placeRF = bTool:FindFirstChild("RF")
            end)
        end
    end

    local function snapBefore(map)
        for _, b in ipairs(f:GetChildren()) do map[b] = true end
    end

    local function waitNew(nm, beforeMap, maxWait)
        local t0 = os.clock()
        while os.clock() - t0 < (maxWait or 1.5) do
            for _, b in ipairs(f:GetChildren()) do
                if b.Name == nm and not beforeMap[b] then return b end
            end
            task.wait(0.03)
        end
        return nil
    end

    local function forceAnchor(blocks)
        local prTool = getTool("PropertiesTool")
        local propRF = prTool and (prTool:FindFirstChild("SetPropertieRF") or prTool:FindFirstChild("RF"))
        for _, b in ipairs(blocks) do
            if b and b.Parent and b:FindFirstChild("PPart") then
                pcall(function() b.PPart.Anchored = true end)
                if propRF then
                    pcall(function() propRF:InvokeServer("Anchored", {b}, "true") end)
                end
            end
        end
    end

    local function spawnMachine(elevY)
        setStatus("Дюп " .. name .. ": поршень и шток...")
        local pistonCF = CFrame.fromMatrix(Vector3.new(0, elevY, backZ), colX, colY, colZ)
        local before = {}
        snapBefore(before)
        pcall(function()
            placeRF:InvokeServer("Piston", math.max(1, getBlockAmount("Piston")), myZone, pistonCF, true, true)
        end)
        local piston = waitNew("Piston", before, 1.0)
        if not piston then return nil end
        local pp = piston:FindFirstChild("PPart") or piston.PrimaryPart or piston:FindFirstChildWhichIsA("BasePart")
        if not pp then return nil end
        pcall(function()
            if not standPlatform or not standPlatform.Parent then
                standPlatform = Instance.new("Part")
                standPlatform.Name = "BABFT_STUDIO_DupePlatform"
                standPlatform.Size = Vector3.new(14, 1, 14)
                standPlatform.Anchored = true
                standPlatform.Transparency = 0.5
                standPlatform.Color = Color3.fromRGB(255, 140, 40)
                standPlatform.Material = Enum.Material.SmoothPlastic
                standPlatform.CanCollide = true
                standPlatform.Parent = workspace
            end
            standPlatform.CFrame = CFrame.new(pp.Position + Vector3.new(0, -1, 4))
            hrp.Anchored = false
            hrp.AssemblyLinearVelocity = Vector3.zero
            hrp.AssemblyAngularVelocity = Vector3.zero
            hrp.CFrame = CFrame.new(pp.Position + Vector3.new(0, 2.5, 4))
        end)
        startKeeper()
        local prTool = getTool("PropertiesTool")
        local propRF = prTool and (prTool:FindFirstChild("SetPropertieRF") or prTool:FindFirstChild("RF"))
        if propRF then
            pcall(function() propRF:InvokeServer("Piston length", {piston}, "10.5") end)
            pcall(function() propRF:InvokeServer("Piston speed", {piston}, "600") end)
        end
        local topPart = piston:FindFirstChild("TopPart", true) or pp
        if topPart ~= pp then
            pcall(function()
                topPart.Anchored = false
                topPart.CanCollide = false
            end)
            if propRF then
                pcall(function() propRF:InvokeServer("Anchored", {topPart}, "false") end)
                pcall(function() propRF:InvokeServer("Collision", {topPart}, "false") end)
            end
        end
        fireQueue(piston, false)
        task.wait(0.04)
        local topSizeX = 2
        pcall(function() topSizeX = topPart.Size.X end)
        local offset = (topSizeX / 2) + 1
        repickTool()
        local beforeWood = {}
        snapBefore(beforeWood)
        pcall(function()
            placeRF:InvokeServer("WoodBlock", math.max(1, getBlockAmount("WoodBlock")), topPart, CFrame.new(-offset, 0, 0), false, true)
        end)
        local wood = waitNew("WoodBlock", beforeWood, 1.0)
        if not wood then return nil end
        local woodPart = wood:FindFirstChild("PPart") or wood.PrimaryPart or topPart
        local addHeight = 6
        local stackUp = Vector3.new(0, 1, 0)
        local scaledCF = nil
        local scaledSize = Vector3.new(2, 2 + addHeight, 2)
        pcall(function()
            local woodCF = woodPart.CFrame
            local upInWood = woodCF:VectorToObjectSpace(Vector3.new(0, 1, 0))
            local absX, absY, absZ = math.abs(upInWood.X), math.abs(upInWood.Y), math.abs(upInWood.Z)
            if absY >= absX and absY >= absZ then
                local signY = (upInWood.Y >= 0) and 1 or -1
                scaledSize = Vector3.new(2, 2 + addHeight, 2)
                scaledCF = woodCF * CFrame.new(0, signY * (addHeight / 2), 0)
                stackUp = Vector3.new(0, signY, 0)
            elseif absZ >= absX and absZ >= absY then
                local signZ = (upInWood.Z >= 0) and 1 or -1
                scaledSize = Vector3.new(2, 2, 2 + addHeight)
                scaledCF = woodCF * CFrame.new(0, 0, signZ * (addHeight / 2))
                stackUp = Vector3.new(0, 0, signZ)
            else
                local signX = (upInWood.X >= 0) and 1 or -1
                scaledSize = Vector3.new(2 + addHeight, 2, 2)
                scaledCF = woodCF * CFrame.new(signX * (addHeight / 2), 0, 0)
                stackUp = Vector3.new(signX, 0, 0)
            end
        end)
        if not scaledCF then
            pcall(function()
                scaledCF = woodPart.CFrame * CFrame.new(0, addHeight / 2, 0)
            end)
        end
        local st = getTool("ScalingTool")
        local scaleRF = st and st:FindFirstChild("RF")
        if scaleRF and scaledCF then
            pcall(function() scaleRF:InvokeServer(wood, scaledSize, scaledCF) end)
        end
        repickTool()
        return piston, wood, woodPart, stackUp
    end

    local function finalizeMachine(piston, wood, blocks)
        setStatus("Дюп " .. name .. ": собираю машинку...")
        if #blocks > 0 then
            forceAnchor(blocks)
            task.wait(0.06)
        end
        fireQueue(piston, true)
        task.wait(0.06)
        repickTool()
        task.wait(0.04)
        local dTool = getTool("DeleteTool") or getTool("DeletingTool")
        local delRF = dTool and dTool:FindFirstChild("RF")
        if delRF then
            for _, b in ipairs(blocks) do
                if b and b.Parent then
                    pcall(function() delRF:InvokeServer(b) end)
                end
            end
            if wood and wood.Parent then pcall(function() delRF:InvokeServer(wood) end) end
            if piston and piston.Parent then pcall(function() delRF:InvokeServer(piston) end) end
        end
        local t0 = os.clock()
        while os.clock() - t0 < 1.0 do
            if getBlockAmount("Piston") >= 1 and getBlockAmount("WoodBlock") >= 1 then break end
            task.wait(0.03)
        end
    end

    local totalDuped = 0
    local elevY = 1000
    local towerTop = 4.0
    local machPlaced = 0
    local machBlocks = {}
    local piston, wood, woodPart, stackUp = spawnMachine(elevY)
    if not piston then
        restorePlayer()
        return 0
    end
    local fails = 0
    local tAll = os.clock()
    setStatus("Поршневая машинка: дюпаю " .. name .. "...")
    while totalDuped < need and not State.stopBuild do
        if os.clock() - tAll > 90 then break end
        if machPlaced >= MAX_PER_MACHINE or not piston.Parent then
            finalizeMachine(piston, wood, machBlocks)
            machBlocks = {}
            towerTop = 4.0
            machPlaced = 0
            elevY = elevY + 12
            piston, wood, woodPart, stackUp = spawnMachine(elevY)
            if not piston then break end
        end
        local haveNow = getBlockAmount(name)
        if haveNow < 1 then
            setStatus("Дюп " .. name .. ": жду блоки...")
            local t0 = os.clock()
            while os.clock() - t0 < 1.5 do
                haveNow = getBlockAmount(name)
                if haveNow >= 1 then break end
                task.wait(0.05)
                State.lastAct = os.clock()
            end
            if getBlockAmount(name) < 1 then break end
        end
        local batch = math.min(getBlockAmount(name), need - totalDuped, MAX_PER_MACHINE - machPlaced)
        if batch < 1 then break end
        local before = {}
        snapBefore(before)
        local batchTop = towerTop
        for k = 1, batch do
            if State.stopBuild then break end
            local center = batchTop + 1.0 - 0.05
            batchTop = batchTop + 2.0 - 0.05
            pcall(function()
                placeRF:InvokeServer(name, math.max(1, getBlockAmount(name)), woodPart, CFrame.new(stackUp * center), false, true)
            end)
        end
        local placedList = {}
        local placedMap = {}
        local t1 = os.clock()
        while os.clock() - t1 < 1.5 do
            for _, b in ipairs(f:GetChildren()) do
                if b.Name == name and not before[b] and not placedMap[b] then
                    placedMap[b] = true
                    table.insert(placedList, b)
                end
            end
            if #placedList >= batch then break end
            task.wait(0.03)
            State.lastAct = os.clock()
        end
        if #placedList > 0 then
            fails = 0
            for _, b in ipairs(placedList) do
                totalDuped = totalDuped + 1
                machPlaced = machPlaced + 1
                table.insert(machBlocks, b)
            end
            towerTop = batchTop
            setStatus("Поршневой дюп " .. name .. ": " .. totalDuped .. "/" .. need)
            fireQueue(piston, true)
            task.wait(0.1)
            repickTool()
            task.wait(0.08)
            if machPlaced < MAX_PER_MACHINE and totalDuped < need then
                fireQueue(piston, false)
                task.wait(0.1)
            end
        else
            fails = fails + 1
            setStatus("Дюп " .. name .. ": фейл " .. fails .. ", пересобираю...")
            task.wait(0.4)
            if fails >= 2 then
                finalizeMachine(piston, wood, machBlocks)
                machBlocks = {}
                towerTop = 4.0
                machPlaced = 0
                elevY = elevY + 12
                piston, wood, woodPart, stackUp = spawnMachine(elevY)
                if not piston or fails >= 4 then break end
            end
        end
    end
    finalizeMachine(piston, wood, machBlocks)
    restorePlayer()
    if totalDuped > 0 then
        setStatus("Дюп " .. name .. ": +" .. totalDuped .. " шт", THEME.Ok)
    end
    return totalDuped
end

local function phaseDupe(missing)
    if next(missing) == nil then return {} end
    local still = {}
    local total = 0
    for _ in pairs(missing) do total = total + 1 end
    local i = 0
    for name, cnt in pairs(missing) do
        i = i + 1
        if State.stopBuild then
            still[name] = cnt
        else
            local deficit = cnt - getBlockAmount(name)
            if deficit <= 0 then
                State.lastAct = os.clock()
            else
                setStatus("Дюпаю " .. name .. " +" .. deficit .. " (" .. i .. "/" .. total .. ")")
                if isRegularName(name) then
                    pcall(dupeBlockScale, name, deficit)
                else
                    pcall(dupeBlockPiston, name, deficit)
                end
                local have = getBlockAmount(name)
                if have < cnt then still[name] = cnt - have end
                task.wait(0.15)
            end
        end
    end
    return still
end

local function clearZone()
    local f = ownBlocksFolder()
    if not f then return 0 end
    local list = {}
    for _, m in ipairs(f:GetChildren()) do
        if m:IsA("Model") then table.insert(list, m) end
    end
    local n = #list
    if n == 0 then return 0 end
    local dTool = getTool("DeleteTool") or getTool("DeletingTool")
    local delRF = dTool and dTool:FindFirstChild("RF") or nil
    if not delRF then return 0 end
    local BATCH = State.clearBatch
    for i = 1, n, BATCH do
        if State.stopBuild then break end
        local chNow = player.Character
        if not (chNow and dTool and toolReady(chNow:FindFirstChild(dTool.Name))) then
            dTool = getTool("DeleteTool") or getTool("DeletingTool")
            delRF = dTool and dTool:FindFirstChild("RF") or nil
            if not delRF then break end
        end
        for j = i, math.min(i + BATCH - 1, n) do
            local m = list[j]
            if m and m.Parent then
                task.spawn(function()
                    pcall(function() delRF:InvokeServer(m) end)
                end)
            end
        end
        setStatus("Чищу зону " .. math.min(i + BATCH - 1, n) .. "/" .. n)
        RunService.Heartbeat:Wait()
    end
    if not State.stopBuild then
        local t0 = os.clock()
        while os.clock() - t0 < 2 do
            local left = 0
            for _, m in ipairs(f:GetChildren()) do
                if m:IsA("Model") then left = left + 1 end
            end
            if left == 0 then break end
            task.wait(0.1)
        end
    end
    return n
end

local function runBuildPipeline(entries, myZone, theirZone)
    local okM, missing = pcall(planMissing, entries)
    if not okM or not missing then missing = {} end
    local missCount = 0
    for _ in pairs(missing) do missCount = missCount + 1 end
    if missCount > 0 then
        local missParts = {}
        for name, cnt in pairs(missing) do
            table.insert(missParts, name .. " x" .. cnt)
        end
        table.sort(missParts)
        setStatus("Не хватает: " .. table.concat(missParts, ", "))
        task.wait(0.3)
        local okD, still = pcall(phaseDupe, missing)
        if not okD or not still then still = {} end
        local stillN = 0
        for _ in pairs(still) do stillN = stillN + 1 end
        if stillN > 0 then
            if State.replaceBlocks then
                setStatus(stillN .. " видов не задюпалось — заменю другими")
            else
                setStatus(stillN .. " видов не хватило после дюпа", THEME.Danger)
            end
        else
            setStatus("Все блоки на месте!", THEME.Ok)
        end
    end

    local okP, placed, failed = pcall(phasePlace, entries, myZone, theirZone)
    if not okP then
        placed, failed = 0, {}
    end
    setStatus("Поставлено " .. placed .. "/" .. #entries)
    if State.stopBuild then
        setStatus("Остановлено. Поставлено " .. placed, THEME.Danger)
        clearBindLines()
        dropTools()
        return
    end

    if not State.stopBuild and State.copyProps then
        setStatus("Масштаб...")
        pcall(phaseScale, entries)
        setStatus("Краска...")
        pcall(phasePaint, entries)
        setStatus("Свойства...")
        pcall(phaseProps, entries)
        setStatus("Пружины/верёвки...")
        pcall(phaseConstraintProps, entries)
        setStatus("Коллизия...")
        pcall(phaseCollision, entries)
    end

    if not State.stopBuild then
        setStatus("Якоря верёвок...")
        pcall(fixTwoPartAnchors, entries)
    end

    if not State.stopBuild and State.copyMech then
        setStatus("Механизмы...")
        local okB, b, bt = pcall(phaseBinds, entries)
        setStatus("Биндов: " .. (okB and (b .. "/" .. (bt or 0)) or "0/0"))
        pcall(phaseActivate, entries)
    end

    local leftN = 0
    for _ in pairs(failed or {}) do leftN = leftN + 1 end
    if leftN > 0 then
        setStatus("Готово. Блоков не хватило: " .. leftN, THEME.Danger)
    else
        setStatus("Готово! Поставлено " .. placed .. " блоков", THEME.Ok)
    end
    task.delay(3, clearBindLines)
    dropTools()
end

local LIFT_STEP = 120
local LIFT_MAX_ITER = 8

local function maxYOfEntries(entries)
    local m = -math.huge
    for _, e in ipairs(entries) do
        local y = e.cf and e.cf.Position.Y
        if y and y > m then m = y end
    end
    return m
end

local function readBuildWithLift(plrName, theirZone)
    local best = readBuild(plrName)
    if not best or #best == 0 then return best end
    local ch = waitAlive()
    local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
    if not hrp then return best end
    local maxSeen = maxYOfEntries(best)
    if maxSeen - hrp.Position.Y <= 130 then return best end
    local theirPos = zoneCFOfZone(theirZone).Position
    local oldCF = hrp.CFrame
    local wasAnchored = hrp.Anchored
    local function restore()
        pcall(function()
            hrp.Anchored = wasAnchored
            hrp.AssemblyLinearVelocity = Vector3.zero
            hrp.AssemblyAngularVelocity = Vector3.zero
            hrp.CFrame = oldCF + Vector3.new(0, 3, 0)
        end)
    end
    setStatus("Постройка высоко — поднимаюсь дозагружать верх...", THEME.Accent2)
    local okL = pcall(function()
        for _ = 1, LIFT_MAX_ITER do
            if State.stopBuild then break end
            State.lastAct = os.clock()
            pcall(function()
                hrp.Anchored = true
                hrp.CFrame = CFrame.new(theirPos.X, maxSeen + LIFT_STEP, theirPos.Z)
            end)
            local t0 = os.clock()
            while os.clock() - t0 < 0.9 and not State.stopBuild do
                task.wait(0.05)
            end
            local nextRead = readBuild(plrName)
            local nNext = nextRead and #nextRead or 0
            if nNext > #best then
                best = nextRead
                local newMax = maxYOfEntries(best)
                if newMax <= maxSeen + 1 then break end
                maxSeen = newMax
            else
                break
            end
        end
    end)
    restore()
    if okL then
        setStatus("Прочитал " .. #best .. " блоков (верх догружен)", THEME.Ok)
    end
    return best
end

local function copyBuild(plrName)
    if State.building then
        setStatus("Копирование уже идёт, жми СТОП", THEME.Danger)
        return
    end
    local plr = Players:FindFirstChild(plrName)
    if not plr then
        setStatus(plrName .. " вышел с сервера", THEME.Danger)
        return
    end
    local theirZone = zoneOf(plr)
    local myZone = zoneOf(player)
    if not myZone then
        setStatus("Не нашёл СВОЮ зону (TeamColor: " .. teamNameOf(player) .. ")", THEME.Danger)
        return
    end
    if not theirZone then
        setStatus("Не нашёл зону " .. plrName .. " (TeamColor: " .. teamNameOf(plr) .. ")", THEME.Danger)
        return
    end
    if not blocksFolderOf(plrName) then
        setStatus("У " .. plrName .. " нет папки блоков", THEME.Danger)
        return
    end

    State.building = true
    State.stopBuild = false
    task.spawn(function()
        local okAll, errAll = pcall(function()
        setStatus("Беру BuildingTool...")
        getTool("BuildingTool")
        setStatus("Читаю постройку " .. plrName .. "...")
        local ok, entries = pcall(readBuildWithLift, plrName, theirZone)
        if not ok then
            setStatus("Ошибка чтения постройки " .. plrName, THEME.Danger)
            return
        end
        if not entries or #entries == 0 then
            setStatus("У " .. plrName .. " нет блоков для копии", THEME.Danger)
            return
        end

        setStatus("Прочитал " .. #entries .. " блоков")
        runBuildPipeline(entries, myZone, theirZone)
        end)
        if not okAll then
            setStatus("Сбой копирования: " .. tostring(errAll), THEME.Danger)
        end
        State.building = false
    end)
end

local buildStrip = new("Frame", {
    Size = UDim2.new(0.62, -6, 0, 24),
    Position = UDim2.new(0, 0, 1, -28),
    BackgroundTransparency = 1,
}, pageAnalyze)

local function stripBtn(txt, xF, xO, wF, wO, cb)
    local b = new("TextButton", {
        Size = UDim2.new(wF, wO, 0, 22),
        Position = UDim2.new(xF, xO, 0, 1),
        BackgroundColor3 = THEME.Accent,
        Text = txt,
        TextColor3 = THEME.Bg,
        TextSize = 12,
        Font = Enum.Font.GothamBold,
        BorderSizePixel = 0,
        AutoButtonColor = true,
        ClipsDescendants = true,
    }, buildStrip)
    corner(b, 8)
    trackConn(b.MouseButton1Click:Connect(cb))
    return b
end

local function mkSectionHead(txt, yPos, parent)
    new("TextLabel", {
        Size = UDim2.new(1, 0, 0, 14),
        Position = UDim2.new(0, 0, 0, yPos),
        BackgroundTransparency = 1,
        Text = txt,
        TextColor3 = THEME.Text,
        TextSize = 10,
        Font = Enum.Font.GothamBold,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, parent)
    local line = new("Frame", {
        Size = UDim2.new(1, 0, 0, 1),
        Position = UDim2.new(0, 0, 0, yPos + 14),
        BackgroundColor3 = THEME.Outline,
        BackgroundTransparency = 0.4,
        BorderSizePixel = 0,
    }, parent)
    gradient(line, THEME.Accent, THEME.Outline, 0)
    return yPos + 20
end

local function mkToggle(txt, yPos, parent, getF, setF)
    local row = new("Frame", {
        Size = UDim2.new(1, 0, 0, 26),
        Position = UDim2.new(0, 0, 0, yPos),
        BackgroundColor3 = THEME.Panel,
        BackgroundTransparency = 0.35,
        BorderSizePixel = 0,
    }, parent)
    corner(row, 8)
    new("TextLabel", {
        Size = UDim2.new(1, -70, 1, 0),
        Position = UDim2.new(0, 10, 0, 0),
        BackgroundTransparency = 1,
        Text = txt,
        TextColor3 = THEME.Text,
        TextSize = 11,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, row)
    local pill = new("TextButton", {
        Size = UDim2.new(0, 44, 0, 20),
        Position = UDim2.new(1, -54, 0.5, -10),
        BackgroundColor3 = getF() and THEME.Accent or THEME.Outline,
        Text = "",
        BorderSizePixel = 0,
        AutoButtonColor = false,
    }, row)
    corner(pill, 10)
    local knob = new("Frame", {
        Size = UDim2.new(0, 16, 0, 16),
        Position = getF() and UDim2.new(1, -19, 0.5, -8) or UDim2.new(0, 3, 0.5, -8),
        BackgroundColor3 = THEME.Text,
        BorderSizePixel = 0,
    }, pill)
    corner(knob, 8)
    local function visual()
        local on = getF()
        pcall(function()
            TweenService:Create(pill, TweenInfo.new(0.12), { BackgroundColor3 = on and THEME.Accent or THEME.Outline }):Play()
            TweenService:Create(knob, TweenInfo.new(0.12), { Position = on and UDim2.new(1, -19, 0.5, -8) or UDim2.new(0, 3, 0.5, -8) }):Play()
        end)
    end
    trackConn(pill.MouseButton1Click:Connect(function()
        setF(not getF())
        visual()
    end))
    return row
end

local function mkSlider(txt, yPos, parent, minV, maxV, getF, setF)
    local row = new("Frame", {
        Size = UDim2.new(1, 0, 0, 36),
        Position = UDim2.new(0, 0, 0, yPos),
        BackgroundColor3 = THEME.Panel,
        BackgroundTransparency = 0.35,
        BorderSizePixel = 0,
    }, parent)
    corner(row, 8)
    new("TextLabel", {
        Size = UDim2.new(0.6, -30, 0, 14),
        Position = UDim2.new(0, 10, 0, 4),
        BackgroundTransparency = 1,
        Text = txt,
        TextColor3 = THEME.Text,
        TextSize = 11,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, row)
    local valLbl = new("TextLabel", {
        Size = UDim2.new(0, 58, 0, 16),
        Position = UDim2.new(1, -68, 0, 3),
        BackgroundColor3 = THEME.Bg,
        Text = "",
        TextColor3 = THEME.Text,
        TextSize = 11,
        Font = Enum.Font.GothamBold,
        TextXAlignment = Enum.TextXAlignment.Center,
        TextYAlignment = Enum.TextYAlignment.Center,
    }, row)
    corner(valLbl, 6)
    stroke(valLbl, THEME.Outline, 0.2, 1)
    local bar = new("Frame", {
        Size = UDim2.new(1, -88, 0, 8),
        Position = UDim2.new(0, 10, 0, 22),
        BackgroundColor3 = THEME.Bg,
        BorderSizePixel = 0,
    }, row)
    corner(bar, 5)
    stroke(bar, THEME.Outline, 0.15, 1)
    local fill = new("Frame", {
        Size = UDim2.new(0.5, 0, 1, 0),
        BackgroundColor3 = THEME.Accent,
        BorderSizePixel = 0,
    }, bar)
    corner(fill, 5)
    gradient(fill, THEME.Accent, THEME.Accent2, 0)
    local knob = new("Frame", {
        Size = UDim2.fromOffset(16, 16),
        Position = UDim2.new(0.5, -8, 0.5, -8),
        BackgroundColor3 = THEME.Text,
        BorderSizePixel = 0,
        ZIndex = 2,
    }, bar)
    corner(knob, 8)
    stroke(knob, THEME.Accent, 0.1, 1.5)
    local dragging = false
    local function fmt(v)
        if maxV - minV > 5 then
            return tostring(math.floor(v + 0.5))
        end
        return string.format("%.2f", v)
    end
    local function draw()
        local rel = (getF() - minV) / (maxV - minV)
        rel = math.clamp(rel, 0, 1)
        fill.Size = UDim2.new(rel, 0, 1, 0)
        knob.Position = UDim2.new(rel, -8, 0.5, -8)
        valLbl.Text = fmt(getF())
    end
    local function upd(x)
        local rel = math.clamp((x - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1)
        setF(minV + (maxV - minV) * rel)
        draw()
    end
    local function begin(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            upd(i.Position.X)
        end
    end
    trackConn(bar.InputBegan:Connect(begin))
    trackConn(knob.InputBegan:Connect(begin))
    trackConn(UserInput.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end))
    trackConn(UserInput.InputChanged:Connect(function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            upd(i.Position.X)
        end
    end))
    draw()
    return {
        Refresh = draw,
    }
end

stripBtn("КОПИРОВАТЬ", 0, 2, 0.4, -4, function()
    if not selectedBuildPlayer or not Players:FindFirstChild(selectedBuildPlayer) then
        setStatus("Сначала выбери игрока в списке сверху!", THEME.Danger)
        return
    end
    copyBuild(selectedBuildPlayer)
end)
stripBtn("ОЧИСТИТЬ", 0.4, 2, 0.3, -3, function()
    if State.building then return end
    State.stopBuild = false
    setStatus("Чищу зону...")
    task.spawn(function()
        local n = clearZone()
        setStatus("Удалено блоков: " .. n, THEME.Ok)
    end)
end)
stripBtn("СТОП", 0.7, 3, 0.3, -5, function()
    State.stopBuild = true
    setStatus("Останавливаю...", THEME.Danger)
end)

local setCol = new("ScrollingFrame", {
    Size = UDim2.new(1, -16, 1, -12),
    Position = UDim2.fromOffset(8, 6),
    BackgroundTransparency = 1,
    ScrollBarThickness = 4,
    ScrollBarImageColor3 = THEME.Accent,
    CanvasSize = UDim2.new(0, 0, 0, 620),
    BorderSizePixel = 0,
}, pageBuild)

local ySecR = mkSectionHead("НАСТРОЙКИ КОПИРОВАНИЯ", 0, setCol)

local modeSliders = {}

local function refreshModeSliders()
    for _, s in ipairs(modeSliders) do
        s.Refresh()
    end
end

local presetFast = new("TextButton", {
    Size = UDim2.new(0.333, -4, 0, 28),
    Position = UDim2.new(0, 0, 0, ySecR + 2),
    BackgroundColor3 = THEME.Accent,
    Text = "БЫСТРЫЙ БИЛД",
    TextColor3 = THEME.Bg,
    TextSize = 12,
    Font = Enum.Font.GothamBold,
    BorderSizePixel = 0,
    AutoButtonColor = true,
    ClipsDescendants = true,
}, setCol)
corner(presetFast, 8)
gradient(presetFast, THEME.Accent, THEME.Accent2, 0)
stroke(presetFast, THEME.Accent, 0.2, 1)

local presetNormal = new("TextButton", {
    Size = UDim2.new(0.333, -4, 0, 28),
    Position = UDim2.new(0.333, 2, 0, ySecR + 2),
    BackgroundColor3 = THEME.Panel,
    Text = "СРЕДНИЙ БИЛД",
    TextColor3 = THEME.Text,
    TextSize = 12,
    Font = Enum.Font.GothamBold,
    BorderSizePixel = 0,
    AutoButtonColor = true,
    ClipsDescendants = true,
}, setCol)
corner(presetNormal, 8)
stroke(presetNormal, THEME.Outline, 0.2, 1)

local presetSlow = new("TextButton", {
    Size = UDim2.new(0.333, -4, 0, 28),
    Position = UDim2.new(0.666, 4, 0, ySecR + 2),
    BackgroundColor3 = THEME.Panel,
    Text = "МЕДЛЕННЫЙ БИЛД",
    TextColor3 = THEME.Text,
    TextSize = 12,
    Font = Enum.Font.GothamBold,
    BorderSizePixel = 0,
    AutoButtonColor = true,
    ClipsDescendants = true,
}, setCol)
corner(presetSlow, 8)
stroke(presetSlow, THEME.Outline, 0.2, 1)

local function applyMode(mode)
    State.buildMode = mode
    local p = MODE_PRESETS[mode] or MODE_PRESETS.fast
    State.turboBatch = p.batch
    State.gap = p.gap
    State.blockDelay = p.delay
    State.paintBatch = p.paintBatch
    State.paintWait = p.paintWait
    State.paintParallel = p.paintParallel
    local modeBtns = { fast = presetFast, normal = presetNormal, slow = presetSlow }
    for name, btn in pairs(modeBtns) do
        local on = (name == mode)
        btn.BackgroundColor3 = on and THEME.Accent or THEME.Panel
        for _, d in ipairs(btn:GetChildren()) do
            if d:IsA("UIGradient") then d:Destroy() end
        end
        if on then gradient(btn, THEME.Accent, THEME.Accent2, 0) end
    end
    refreshModeSliders()
end

trackConn(presetFast.MouseButton1Click:Connect(function()
    if State.buildMode ~= "fast" then applyMode("fast") end
end))
trackConn(presetNormal.MouseButton1Click:Connect(function()
    if State.buildMode ~= "normal" then applyMode("normal") end
end))
trackConn(presetSlow.MouseButton1Click:Connect(function()
    if State.buildMode ~= "slow" then applyMode("slow") end
end))

local yRow2 = ySecR + 34
mkToggle("Свойства (отвертка)", yRow2, setCol,
    function() return State.copyProps end,
    function(v) State.copyProps = v end)
mkToggle("Механизмы (поршни/моторы)", yRow2 + 30, setCol,
    function() return State.copyMech end,
    function(v) State.copyMech = v end)
mkToggle("Заменять блоки, которых нет", yRow2 + 60, setCol,
    function() return State.replaceBlocks end,
    function(v) State.replaceBlocks = v end)

local ySl = yRow2 + 90
table.insert(modeSliders, mkSlider("Задержка блока", ySl, setCol, 0, 0.5,
    function() return State.blockDelay end,
    function(v) State.blockDelay = v end))
table.insert(modeSliders, mkSlider("Пачка ставки (турбо)", ySl + 40, setCol, 10, 150,
    function() return State.turboBatch end,
    function(v) State.turboBatch = math.floor(v + 0.5) end))
table.insert(modeSliders, mkSlider("Лимит паузы (GAP)", ySl + 80, setCol, 20, 300,
    function() return State.gap end,
    function(v) State.gap = math.floor(v + 0.5) end))
table.insert(modeSliders, mkSlider("Макс блоков за копию", ySl + 120, setCol, 100, 3000,
    function() return State.maxBlocks end,
    function(v) State.maxBlocks = math.floor(v + 0.5) end))
table.insert(modeSliders, mkSlider("Пачка очистки зоны", ySl + 160, setCol, 10, 80,
    function() return State.clearBatch end,
    function(v) State.clearBatch = math.floor(v + 0.5) end))
table.insert(modeSliders, mkSlider("Пауза покраски", ySl + 200, setCol, 0.02, 0.6,
    function() return State.paintWait end,
    function(v) State.paintWait = v end))
table.insert(modeSliders, mkSlider("Пачка покраски", ySl + 240, setCol, 5, 100,
    function() return State.paintBatch end,
    function(v) State.paintBatch = math.floor(v + 0.5) end))
mkSlider("Пауза отвёртки", ySl + 280, setCol, 0.02, 0.3,
    function() return State.propWait end,
    function(v) State.propWait = v end)
mkSlider("Пачка отвёртки", ySl + 320, setCol, 5, 50,
    function() return State.propBatch end,
    function(v) State.propBatch = math.floor(v + 0.5) end)
mkSlider("Пауза масштаба", ySl + 360, setCol, 0.02, 0.3,
    function() return State.scaleWait end,
    function(v) State.scaleWait = v end)
mkSlider("Пауза ключа", ySl + 400, setCol, 0.02, 0.3,
    function() return State.bindWait end,
    function(v) State.bindWait = v end)

applyMode("fast")

local SAVE_DIR = "BABFT_STUDIO_SAVES"

local function savesFsOK()
    return typeof(writefile) == "function"
        and typeof(readfile) == "function"
        and typeof(isfile) == "function"
end

local function sanitizeSaveName(raw)
    local s = tostring(raw or "")
    s = string.gsub(s, "^%s+", "")
    s = string.gsub(s, "%s+$", "")
    s = string.gsub(s, "[%c/\\:%*%?\"<>|]", "_")
    if #s > 40 then s = string.sub(s, 1, 40) end
    return s
end

local function savePathOf(name)
    return SAVE_DIR .. "/" .. name .. ".babft"
end

local function ensureSaveDir()
    pcall(function()
        if typeof(isfolder) == "function" and typeof(makefolder) == "function" and not isfolder(SAVE_DIR) then
            makefolder(SAVE_DIR)
        end
    end)
    pcall(function()
        if not isfile(SAVE_DIR .. "/index.txt") then
            writefile(SAVE_DIR .. "/index.txt", "")
        end
    end)
end

local function listSaves()
    local names = {}
    if not savesFsOK() then return names end
    ensureSaveDir()
    local ok, txt = pcall(function() return readfile(SAVE_DIR .. "/index.txt") end)
    if ok and type(txt) == "string" then
        for line in string.gmatch(txt, "[^\r\n]+") do
            local nm = sanitizeSaveName(line)
            if nm ~= "" then
                local dup = false
                for _, ex in ipairs(names) do
                    if ex == nm then dup = true break end
                end
                local okE, exists = pcall(function() return isfile(savePathOf(nm)) end)
                if okE and exists and not dup then table.insert(names, nm) end
            end
        end
    end
    table.sort(names)
    return names
end

local function writeSaveIndex(names)
    pcall(function()
        writefile(SAVE_DIR .. "/index.txt", table.concat(names, "\n"))
    end)
end

local function cfToArray(cf)
    local ok, a, b, c, d, e, f, g, h, i, j, k, l = pcall(function()
        return cf:GetComponents()
    end)
    if not ok then return nil end
    return { a, b, c, d, e, f, g, h, i, j, k, l }
end

local function cfFromArray(t)
    if type(t) ~= "table" or #t < 12 then return nil end
    return CFrame.new(t[1], t[2], t[3], t[4], t[5], t[6], t[7], t[8], t[9], t[10], t[11], t[12])
end

local function jsonEncodeSave(data)
    local ok, s = pcall(function()
        return game:GetService("HttpService"):JSONEncode(data)
    end)
    if ok then return s end
    return nil
end

local function jsonDecodeSave(txt)
    local ok, d = pcall(function()
        return game:GetService("HttpService"):JSONDecode(txt)
    end)
    if ok then return d end
    return nil
end

local function serializeOwnBuild()
    local myZone = zoneOf(player)
    if not myZone then return nil, "Не нашёл СВОЮ зону (TeamColor: " .. teamNameOf(player) .. ")" end
    if not ownBlocksFolder() then return nil, "Нет папки блоков" end
    setStatus("Читаю свою постройку...")
    local ok, entries = pcall(readBuild, player.Name)
    if not ok or type(entries) ~= "table" or #entries == 0 then
        return nil, "В зоне нет блоков"
    end
    local zoneCF = zoneCFOfZone(myZone)
    local out = {}
    for _, e in ipairs(entries) do
        local rel = nil
        pcall(function() rel = zoneCF:ToObjectSpace(e.cf) end)
        if rel then
            local row = {
                id = e.id,
                name = e.name,
                cf = cfToArray(rel),
                secCF = nil,
                size = { e.size.X, e.size.Y, e.size.Z },
                color = { e.color.R, e.color.G, e.color.B },
                transparency = e.transparency,
                cancollide = e.cancollide,
                anchored = e.anchored,
                bools = e.bools,
                nums = e.nums,
                binds = {},
            }
            if e.secCF then
                local srel = nil
                pcall(function() srel = zoneCF:ToObjectSpace(e.secCF) end)
                if srel then row.secCF = cfToArray(srel) end
            end
            for _, r in ipairs(e.binds or {}) do
                table.insert(row.binds, { r[1], r[2], r[3] })
            end
            table.insert(out, row)
        end
    end
    if #out == 0 then return nil, "Не смог упаковать блоки" end
    return out, nil
end

local function deserializeBuild(data)
    if type(data) ~= "table" or type(data[1]) ~= "table" then return nil end
    local myZone = zoneOf(player)
    if not myZone then return nil end
    local zoneCF = zoneCFOfZone(myZone)
    local oldToNew = {}
    local eByRow = {}
    local entries = {}
    for i, row in ipairs(data) do
        if type(row) == "table" and type(row.name) == "string" then
            local rel = cfFromArray(row.cf)
            if rel then
                local sz = row.size
                local col = row.color
                if type(sz) ~= "table" or #sz < 3 then sz = { 2, 2, 2 } end
                if type(col) ~= "table" or #col < 3 then col = { 1, 1, 1 } end
                local e = {
                    id = i,
                    name = row.name,
                    cf = zoneCF * rel,
                    secCF = nil,
                    size = Vector3.new(sz[1], sz[2], sz[3]),
                    color = Color3.new(col[1], col[2], col[3]),
                    transparency = tonumber(row.transparency) or 0,
                    cancollide = row.cancollide ~= false,
                    anchored = row.anchored == true,
                    bools = {},
                    nums = {},
                    binds = {},
                }
                if type(row.bools) == "table" then
                    for k, v in pairs(row.bools) do e.bools[k] = v end
                end
                if type(row.nums) == "table" then
                    for k, v in pairs(row.nums) do e.nums[k] = v end
                end
                local srel = cfFromArray(row.secCF)
                if srel then e.secCF = zoneCF * srel end
                oldToNew[tonumber(row.id) or i] = i
                eByRow[i] = e
                table.insert(entries, e)
            end
        end
    end
    for i, row in ipairs(data) do
        local e = eByRow[i]
        if e and type(row.binds) == "table" then
            for _, r in ipairs(row.binds) do
                if type(r) == "table" and #r >= 3 then
                    local newId = oldToNew[tonumber(r[1])]
                    if newId then
                        table.insert(e.binds, { newId, tostring(r[2]), tonumber(r[3]) or -1 })
                    end
                end
            end
        end
    end
    return entries
end

local function saveOwnBuild(rawName)
    local name = sanitizeSaveName(rawName)
    if name == "" then
        setStatus("Введи название постройки в поле на вкладке СЕЙВЫ", THEME.Danger)
        return
    end
    if not savesFsOK() then
        setStatus("Экзекьютор не умеет сохранять файлы (нет writefile)", THEME.Danger)
        return
    end
    if State.building then
        setStatus("Стройка идёт, жми СТОП", THEME.Danger)
        return
    end
    local data, err = serializeOwnBuild()
    if not data then
        setStatus("Сейв не удался: " .. tostring(err), THEME.Danger)
        return
    end
    local txt = jsonEncodeSave(data)
    if not txt then
        setStatus("Ошибка упаковки сейва", THEME.Danger)
        return
    end
    ensureSaveDir()
    local okW = pcall(function()
        writefile(savePathOf(name), txt)
    end)
    if not okW then
        setStatus("Не смог записать файл сейва", THEME.Danger)
        return
    end
    local names = listSaves()
    local found = false
    for _, n in ipairs(names) do
        if n == name then found = true break end
    end
    if not found then table.insert(names, name) end
    writeSaveIndex(names)
    setStatus("Сохранил \"" .. name .. "\" (" .. #data .. " блоков)", THEME.Ok)
    if refreshSavesDrop then pcall(refreshSavesDrop) end
end

local function buildFromSave(rawName)
    local name = sanitizeSaveName(rawName)
    if name == "" then
        setStatus("Выбери сейв в списке на вкладке СЕЙВЫ", THEME.Danger)
        return
    end
    if State.building then
        setStatus("Стройка уже идёт, жми СТОП", THEME.Danger)
        return
    end
    if not savesFsOK() then
        setStatus("Экзекьютор не умеет читать файлы (нет readfile)", THEME.Danger)
        return
    end
    local path = savePathOf(name)
    local okF, exists = pcall(function() return isfile(path) end)
    if not (okF and exists) then
        setStatus("Файл сейва не найден: " .. name, THEME.Danger)
        return
    end
    local okR, txt = pcall(function() return readfile(path) end)
    if not okR or type(txt) ~= "string" then
        setStatus("Не смог прочитать сейв", THEME.Danger)
        return
    end
    local data = jsonDecodeSave(txt)
    local entries = nil
    if data then entries = deserializeBuild(data) end
    if not entries or #entries == 0 then
        setStatus("Сейв пустой или битый", THEME.Danger)
        return
    end
    local myZone = zoneOf(player)
    if not myZone then
        setStatus("Не нашёл СВОЮ зону (TeamColor: " .. teamNameOf(player) .. ")", THEME.Danger)
        return
    end
    State.building = true
    State.stopBuild = false
    task.spawn(function()
        local okAll, errAll = pcall(function()
        setStatus("Беру BuildingTool...")
        getTool("BuildingTool")
        setStatus("Строю из сейва \"" .. name .. "\" (" .. #entries .. " блоков)...")
        runBuildPipeline(entries, myZone, myZone)
        end)
        if not okAll then
            setStatus("Сбой стройки из сейва: " .. tostring(errAll), THEME.Danger)
        end
        State.building = false
    end)
end

local function deleteSave(rawName)
    local name = sanitizeSaveName(rawName)
    if name == "" then
        setStatus("Выбери сейв в списке на вкладке СЕЙВЫ", THEME.Danger)
        return
    end
    if not savesFsOK() then
        setStatus("Экзекьютор не умеет удалять файлы", THEME.Danger)
        return
    end
    if typeof(delfile) == "function" then
        pcall(function() delfile(savePathOf(name)) end)
    end
    local names = {}
    for _, n in ipairs(listSaves()) do
        if n ~= name then table.insert(names, n) end
    end
    writeSaveIndex(names)
    setStatus("Удалил сейв \"" .. name .. "\"", THEME.Ok)
    if refreshSavesDrop then pcall(refreshSavesDrop) end
end

local selectedSave = nil

local savesY = mkSectionHead("СВОЙ СЕЙВ", 0, pageSaves)

local nameCard = new("Frame", {
    Size = UDim2.new(1, 0, 0, 50),
    Position = UDim2.new(0, 0, 0, savesY + 2),
    BackgroundColor3 = THEME.Panel,
    BorderSizePixel = 0,
}, pageSaves)
corner(nameCard, 10)
stroke(nameCard, THEME.Outline, 0.3, 1)
gradient(nameCard, THEME.Panel, THEME.Main, 115)

new("TextLabel", {
    Size = UDim2.new(1, -16, 0, 12),
    Position = UDim2.new(0, 10, 0, 6),
    BackgroundTransparency = 1,
    Text = "НАЗВАНИЕ ПОСТРОЙКИ",
    TextColor3 = THEME.Text,
    TextSize = 9,
    Font = Enum.Font.GothamBold,
    TextXAlignment = Enum.TextXAlignment.Left,
}, nameCard)

local saveNameBox = new("TextBox", {
    Size = UDim2.new(1, -132, 0, 22),
    Position = UDim2.new(0, 10, 0, 22),
    BackgroundColor3 = THEME.Bg,
    Text = "",
    PlaceholderText = "Напиши название...",
    PlaceholderColor3 = THEME.Dim,
    TextColor3 = THEME.Text,
    TextSize = 12,
    Font = Enum.Font.Gotham,
    ClearTextOnFocus = false,
    TextXAlignment = Enum.TextXAlignment.Left,
}, nameCard)
corner(saveNameBox, 7)
local boxStroke = stroke(saveNameBox, THEME.Outline, 0.4, 1)
new("UIPadding", {
    PaddingLeft = UDim.new(0, 9),
    PaddingRight = UDim.new(0, 9),
}, saveNameBox)
trackConn(saveNameBox.Focused:Connect(function()
    boxStroke.Color = THEME.Accent
    boxStroke.Transparency = 0.1
end))
trackConn(saveNameBox.FocusLost:Connect(function()
    boxStroke.Color = THEME.Outline
    boxStroke.Transparency = 0.4
end))

local savesSaveBtn = new("TextButton", {
    Size = UDim2.new(0, 118, 0, 22),
    Position = UDim2.new(1, -128, 0, 22),
    BackgroundColor3 = THEME.Accent,
    Text = "СОХРАНИТЬ",
    TextColor3 = THEME.Bg,
    TextSize = 13,
    Font = Enum.Font.GothamBold,
    BorderSizePixel = 0,
    AutoButtonColor = true,
    ClipsDescendants = true,
}, nameCard)
corner(savesSaveBtn, 7)
trackConn(savesSaveBtn.MouseButton1Click:Connect(function()
    saveOwnBuild(saveNameBox.Text)
end))

local savesY2 = mkSectionHead("МОИ СЕЙВЫ", savesY + 60, pageSaves)

local savesDrop = nil

local function syncNameBox(sel)
    if type(sel) == "string" and sel ~= "" and sel ~= "нет сейвов" then
        saveNameBox.Text = sel
    end
end

savesDrop = mkMiniDropdown(pageSaves, { "нет сейвов" }, "-", function(sel)
    selectedSave = sel
    syncNameBox(sel)
end, 300, UDim2.new(0, 0, 0, savesY2), function()
    local names = listSaves()
    if #names == 0 then names = { "нет сейвов" } end
    pcall(function() savesDrop:Set(names) end)
end)

local savesBuildBtn = new("TextButton", {
    Size = UDim2.new(0, 96, 0, 24),
    Position = UDim2.new(0, 0, 0, savesY2 + 32),
    BackgroundColor3 = THEME.Accent,
    Text = "ПОСТРОИТЬ",
    TextColor3 = THEME.Bg,
    TextSize = 12,
    Font = Enum.Font.GothamBold,
    BorderSizePixel = 0,
    AutoButtonColor = true,
    ClipsDescendants = true,
}, pageSaves)
corner(savesBuildBtn, 8)
trackConn(savesBuildBtn.MouseButton1Click:Connect(function()
    if not selectedSave or selectedSave == "нет сейвов" then
        setStatus("Нет сейвов — сначала сохрани постройку", THEME.Danger)
        return
    end
    buildFromSave(selectedSave)
end))

local savesDelBtn = new("TextButton", {
    Size = UDim2.new(0, 96, 0, 24),
    Position = UDim2.new(0, 102, 0, savesY2 + 32),
    BackgroundColor3 = THEME.Accent,
    Text = "УДАЛИТЬ",
    TextColor3 = THEME.Bg,
    TextSize = 12,
    Font = Enum.Font.GothamBold,
    BorderSizePixel = 0,
    AutoButtonColor = true,
    ClipsDescendants = true,
}, pageSaves)
corner(savesDelBtn, 8)
trackConn(savesDelBtn.MouseButton1Click:Connect(function()
    if not selectedSave or selectedSave == "нет сейвов" then
        setStatus("Нет сейва для удаления", THEME.Danger)
        return
    end
    deleteSave(selectedSave)
end))

local savesRefreshBtn = new("TextButton", {
    Size = UDim2.new(0, 96, 0, 24),
    Position = UDim2.new(0, 204, 0, savesY2 + 32),
    BackgroundColor3 = THEME.Accent,
    Text = "ОБНОВИТЬ",
    TextColor3 = THEME.Bg,
    TextSize = 12,
    Font = Enum.Font.GothamBold,
    BorderSizePixel = 0,
    AutoButtonColor = true,
    ClipsDescendants = true,
}, pageSaves)
corner(savesRefreshBtn, 8)
trackConn(savesRefreshBtn.MouseButton1Click:Connect(function()
    if refreshSavesDrop then pcall(refreshSavesDrop) end
    setStatus("Список сейвов обновлён", THEME.Ok)
end))

refreshSavesDrop = function()
    local names = listSaves()
    if #names == 0 then names = { "нет сейвов" } end
    selectedSave = names[1]
    pcall(function() savesDrop:Set(names) end)
    syncNameBox(selectedSave)
end

if not savesFsOK() then
    new("TextLabel", {
        Size = UDim2.new(1, 0, 0, 30),
        Position = UDim2.new(0, 0, 1, -34),
        BackgroundTransparency = 1,
        Text = "Экзекьютор не поддерживает writefile — сейвы работать не будут",
        TextColor3 = THEME.Text,
        TextSize = 10,
        Font = Enum.Font.Gotham,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, pageSaves)
end

trackConn(Players.PlayerAdded:Connect(function()
    task.wait(1)
    pcall(refreshOptions)
end))

trackConn(Players.PlayerRemoving:Connect(function(plr)
    task.wait(1)
    pcall(refreshOptions)
    if nameLabel.Text == plr.Name then
        nameLabel.Text = "Выбери игрока"
        baseSwatch.BackgroundColor3 = THEME.Accent
        clearViewport()
        clearTypeList()
        if curAnalyzed == plr.Name then
            curAnalyzed = nil
            curFolder = nil
            clearLive()
        end
    end
end))

trackConn(player:GetPropertyChangedSignal("Team"):Connect(function()
    task.wait(0.5)
    pcall(waitAlive)
    clearLive()
    pcall(backpackOf)
    setStatus("Сменил команду — зона и инструменты обновлены", THEME.Ok)
    pcall(refreshOptions)
end))

task.spawn(function()
    while gui.Parent do
        task.wait(5)
        if State.building and State.lastAct and os.clock() - State.lastAct > 300 then
            State.building = false
            setStatus("Копирование зависло — сброшено, жми КОПИРОВАТЬ заново", THEME.Danger)
        end
    end
end)

getgenv().BABFT_STUDIO_UNLOAD = function()
    State.stopBuild = true
    clearLive()
    clearBindLines()
    for _, c in ipairs(conns) do
        pcall(function() c:Disconnect() end)
    end
    conns = {}
    pcall(function() gui:Destroy() end)
    getgenv().BABFT_STUDIO_UNLOAD = nil
    warn("[STUDIO] выгружен")
end

task.spawn(function()
    task.wait(0.3)
    pcall(refreshOptions)
end)

selectTab("analyze")
win.Visible = true

warn("[STUDIO] BABFT STUDIO v17 загружен " .. os.date("%H:%M:%S"))