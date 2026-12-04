--[[
    BABFT PRO v11.0 — Build A Boat For Treasure (PlaceId 537413528)
    Своя панель (без Obsidian и без загрузок), фарм как у Arbix Hub:
    телепорт к DarknessPart каждой зоны + платформа под ногами + заморозка сундука.
    Копирование построек: блоки, размер, покраска, отвёртка, гаечный ключ.
    Без ключа.
]]

if game.PlaceId ~= 537413528 then
    game:GetService("Players").LocalPlayer:Kick("Запусти этот скрипт в игре Build A Boat For Treasure!")
    return
end

pcall(setfpscap, 999)
warn("[BABFT PRO v11.0] запуск...")

local Players      = game:GetService("Players")
local VirtualUser  = game:GetService("VirtualUser")
local Lighting     = game:GetService("Lighting")
local UIS          = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer

if typeof(getgenv) ~= "function" then getgenv = function() return _G end end

pcall(function() game:GetService("CoreGui").BABFT_PRO_GUI:Destroy() end)
pcall(function() player:WaitForChild("PlayerGui", 5).BABFT_PRO_GUI:Destroy() end)

local State = {
    farm       = false,
    farming    = false,
    god        = false,
    noclip     = false,
    infjump    = false,
    autoLeave  = false,
    speed      = 16,
    jump       = 50,
    goldTarget = 5000,
    flySpeed   = 500,
    tpMode     = true,
    tpDelay    = 2.0,
    quiet      = false,
    building   = false,
    target     = "",
    runs       = 0,
    buildDelay = 0.08,
    unanchor   = false,
    copyMech   = true,
    copyProps  = true,
    autoBuild  = false,
    seen       = {},
    unloaded   = false,
    runTried   = false,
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

local function claimGold()
    pcall(function() workspace.ClaimRiverResultsGold:FireServer() end)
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
    plr = plr or player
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

-- ==================== VUI: собственная панель (с нуля) ====================
local VUI = {}
VUI.Registry = {}
VUI.Repaint = {}

VUI.Themes = {
    ["Серая"]     = {Background = {188, 190, 194}, Main = {208, 210, 214}, Accent = {90, 96, 104},  Outline = {150, 153, 158}, Font = {34, 36, 40}},
    ["Белая"]     = {Background = {233, 235, 240}, Main = {247, 248, 251}, Accent = {60, 120, 216}, Outline = {203, 208, 218}, Font = {28, 30, 36}},
    ["Тёмная"]    = {Background = {32, 34, 40},    Main = {44, 47, 56},    Accent = {88, 101, 242}, Outline = {62, 66, 78},    Font = {235, 237, 242}},
    ["Чёрная"]    = {Background = {18, 18, 21},    Main = {27, 27, 32},    Accent = {0, 170, 160},  Outline = {44, 44, 50},    Font = {230, 230, 235}},
    ["Синяя"]     = {Background = {24, 32, 50},    Main = {33, 45, 70},    Accent = {70, 130, 240}, Outline = {52, 64, 92},    Font = {228, 238, 252}},
    ["Красная"]   = {Background = {40, 20, 22},    Main = {54, 26, 30},    Accent = {220, 60, 60},  Outline = {74, 38, 42},    Font = {245, 230, 232}},
    ["Оранжевая"] = {Background = {42, 30, 20},    Main = {56, 40, 26},    Accent = {240, 130, 40}, Outline = {78, 56, 38},    Font = {250, 238, 226}},
    ["Зелёная"]   = {Background = {20, 34, 24},    Main = {28, 46, 32},    Accent = {60, 180, 90},  Outline = {40, 62, 46},    Font = {228, 244, 232}},
    ["Розовая"]   = {Background = {38, 24, 32},    Main = {50, 32, 42},    Accent = {230, 90, 160}, Outline = {70, 46, 60},    Font = {246, 232, 240}},
    ["Жёлтая"]    = {Background = {40, 36, 18},    Main = {54, 48, 24},    Accent = {230, 200, 50}, Outline = {76, 68, 34},    Font = {248, 244, 224}},
}

VUI.Current = "Серая"
pcall(function()
    if getgenv().BABFT_V2_THEME and VUI.Themes[getgenv().BABFT_V2_THEME] then
        VUI.Current = getgenv().BABFT_V2_THEME
    end
end)

local function themeColor(role)
    local t = VUI.Themes[VUI.Current]
    local c = t and t[role] or {255, 0, 255}
    return Color3.fromRGB(c[1], c[2], c[3])
end

local function reg(obj, prop, role)
    table.insert(VUI.Registry, {o = obj, p = prop, r = role})
    pcall(function() obj[prop] = themeColor(role) end)
    return obj
end

local function applyTheme(name)
    if not VUI.Themes[name] then return end
    VUI.Current = name
    for _, e in ipairs(VUI.Registry) do
        pcall(function() e.o[e.p] = themeColor(e.r) end)
    end
    for _, fn in ipairs(VUI.Repaint) do
        pcall(fn)
    end
    getgenv().BABFT_V2_THEME = name
end

local function new(class, props, parent)
    local o = Instance.new(class)
    if props then
        for k, v in pairs(props) do
            pcall(function() o[k] = v end)
        end
    end
    if parent then
        pcall(function() o.Parent = parent end)
    end
    return o
end

local function bindDrag(inputObj, onMove)
    inputObj.InputBegan:Connect(function(inp)
        if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
            onMove(inp)
            local moveConn
            moveConn = UIS.InputChanged:Connect(function(i2)
                if i2.UserInputType == Enum.UserInputType.MouseMovement or i2.UserInputType == Enum.UserInputType.Touch then
                    onMove(i2)
                end
            end)
            local endConn
            endConn = UIS.InputEnded:Connect(function(i2)
                if i2.UserInputType == Enum.UserInputType.MouseButton1 or i2.UserInputType == Enum.UserInputType.Touch then
                    moveConn:Disconnect()
                    endConn:Disconnect()
                end
            end)
        end
    end)
end

function VUI.createWindow(cfg)
    local win = {}
    local sx = cfg.Width or 560
    local sy = cfg.Height or 400
    local minimized = false

    local gui = new("ScreenGui", {Name = "BABFT_PRO_GUI", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 999})
    local okGui = pcall(function() gui.Parent = game:GetService("CoreGui") end)
    if not okGui then
        pcall(function() gui.Parent = player:WaitForChild("PlayerGui", 10) end)
    end
    VUI.Gui = gui

    local root = new("Frame", {Name = "Root", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 0), Size = UDim2.fromOffset(sx, sy), BorderSizePixel = 0, Active = true}, gui)
    reg(root, "BackgroundColor3", "Background")
    new("UICorner", {CornerRadius = UDim.new(0, 10)}, root)
    local rootStroke = new("UIStroke", {Thickness = 1}, root)
    reg(rootStroke, "Color", "Outline")

    local bar = new("Frame", {Size = UDim2.new(1, 0, 0, 38), BackgroundTransparency = 1, Active = true}, root)
    local title = new("TextLabel", {BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -110, 1, 0), Text = cfg.Title or "BABFT PRO", TextXAlignment = Enum.TextXAlignment.Left, Font = Enum.Font.GothamBold, TextSize = 16}, bar)
    reg(title, "TextColor3", "Font")

    local miniBtn = new("TextButton", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -70, 0.5, 0), Size = UDim2.fromOffset(26, 26), Text = "-", Font = Enum.Font.GothamBold, TextSize = 16, BorderSizePixel = 0, BackgroundTransparency = 0.35}, bar)
    reg(miniBtn, "BackgroundColor3", "Main")
    reg(miniBtn, "TextColor3", "Font")
    new("UICorner", {CornerRadius = UDim.new(0, 6)}, miniBtn)

    local closeBtn = new("TextButton", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -36, 0.5, 0), Size = UDim2.fromOffset(26, 26), Text = "X", Font = Enum.Font.GothamBold, TextSize = 14, BorderSizePixel = 0, BackgroundTransparency = 0.35}, bar)
    reg(closeBtn, "BackgroundColor3", "Main")
    reg(closeBtn, "TextColor3", "Font")
    new("UICorner", {CornerRadius = UDim.new(0, 6)}, closeBtn)

    local side = new("Frame", {Position = UDim2.fromOffset(0, 38), Size = UDim2.new(0, 138, 1, -66), BorderSizePixel = 0}, root)
    reg(side, "BackgroundColor3", "Main")
    new("UIListLayout", {Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder}, side)
    new("UIPadding", {PaddingTop = UDim.new(0, 8), PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6)}, side)

    local content = new("Frame", {Position = UDim2.fromOffset(138, 38), Size = UDim2.new(1, -138, 1, -66), BackgroundTransparency = 1, ClipsDescendants = true}, root)

    local statusBar = new("Frame", {AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 28), BorderSizePixel = 0}, root)
    reg(statusBar, "BackgroundColor3", "Main")
    local statusLbl = new("TextLabel", {BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -20, 1, 0), Text = "", TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Font = Enum.Font.Gotham, TextSize = 12}, statusBar)
    reg(statusLbl, "TextColor3", "Font")

    local pages = {}
    local tabMarks = {}

    function win:SetStatus(text)
        pcall(function() statusLbl.Text = tostring(text) end)
    end

    function win:Toggle()
        root.Visible = not root.Visible
    end

    function win:Hide()
        root.Visible = false
    end

    local function setMin(v)
        minimized = v
        side.Visible = not v
        content.Visible = not v
        statusBar.Visible = not v
        if v then
            root.Size = UDim2.fromOffset(sx, 38)
        else
            root.Size = UDim2.fromOffset(sx, sy)
        end
    end

    miniBtn.MouseButton1Click:Connect(function() setMin(not minimized) end)
    closeBtn.MouseButton1Click:Connect(function() root.Visible = false end)

    bindDrag(bar, function(inp)
        local d = inp.Delta
        root.Position = UDim2.new(root.Position.X.Scale, root.Position.X.Offset + d.X, root.Position.Y.Scale, root.Position.Y.Offset + d.Y)
    end)

    local bubble = new("TextButton", {Size = UDim2.fromOffset(44, 44), Position = UDim2.new(0, 14, 1, -64), Text = "B", Font = Enum.Font.GothamBlack, TextSize = 22, BorderSizePixel = 0}, gui)
    reg(bubble, "BackgroundColor3", "Accent")
    reg(bubble, "TextColor3", "Background")
    new("UICorner", {CornerRadius = UDim.new(1, 0)}, bubble)
    local dragDist = 0
    bindDrag(bubble, function(inp)
        dragDist = dragDist + math.abs(inp.Delta.X) + math.abs(inp.Delta.Y)
        bubble.Position = UDim2.new(bubble.Position.X.Scale, bubble.Position.X.Offset + inp.Delta.X, bubble.Position.Y.Scale, bubble.Position.Y.Offset + inp.Delta.Y)
    end)
    bubble.InputEnded:Connect(function(inp)
        if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
            if dragDist < 6 then
                root.Visible = not root.Visible
            end
            dragDist = 0
        end
    end)

    UIS.InputBegan:Connect(function(inp, gp)
        if gp then return end
        if inp.KeyCode == Enum.KeyCode.RightShift then
            root.Visible = not root.Visible
        end
    end)

    local noteHolder = new("Frame", {AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 10), Size = UDim2.fromOffset(270, 420), BackgroundTransparency = 1}, gui)
    new("UIListLayout", {Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Right}, noteHolder)
    local noteOrder = 0

    function VUI:Notify(text, dur)
        local t = new("Frame", {Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BorderSizePixel = 0}, noteHolder)
        reg(t, "BackgroundColor3", "Main")
        new("UICorner", {CornerRadius = UDim.new(0, 8)}, t)
        local st = new("UIStroke", {Thickness = 1}, t)
        reg(st, "Color", "Outline")
        new("UIPadding", {PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8)}, t)
        local lbl = new("TextLabel", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, Text = tostring(text), TextXAlignment = Enum.TextXAlignment.Left, Font = Enum.Font.Gotham, TextSize = 12}, t)
        reg(lbl, "TextColor3", "Font")
        noteOrder = noteOrder + 1
        t.LayoutOrder = noteOrder
        task.delay(dur or 3, function() pcall(function() t:Destroy() end) end)
    end

    function win:AddTab(name)
        local page = new("ScrollingFrame", {Visible = false, BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 1, -16), CanvasSize = UDim2.new(0, 0, 0, 0), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y, ScrollBarThickness = 3, ScrollBarImageTransparency = 0.2}, content)
        reg(page, "ScrollBarImageColor3", "Outline")
        new("UIListLayout", {Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder}, page)

        local idx = #pages + 1
        local btn = new("TextButton", {Size = UDim2.new(1, 0, 0, 32), Text = "", BackgroundTransparency = 1, LayoutOrder = idx}, side)
        local btnText = new("TextLabel", {BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -24, 1, 0), Text = name, TextXAlignment = Enum.TextXAlignment.Left, Font = Enum.Font.Gotham, TextSize = 14, TextTruncate = Enum.TextTruncate.AtEnd}, btn)
        reg(btnText, "TextColor3", "Font")
        local mark = new("Frame", {Size = UDim2.fromOffset(3, 18), Position = UDim2.new(0, 0, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), BorderSizePixel = 0, BackgroundTransparency = 1}, btn)
        reg(mark, "BackgroundColor3", "Accent")
        new("UICorner", {CornerRadius = UDim.new(1, 0)}, mark)

        local function selectTab()
            for i, p in ipairs(pages) do
                p.Visible = (i == idx)
            end
            for i, m in ipairs(tabMarks) do
                m.BackgroundTransparency = (i == idx) and 0 or 1
            end
        end
        btn.MouseButton1Click:Connect(selectTab)
        table.insert(pages, page)
        table.insert(tabMarks, mark)
        if idx == 1 then
            selectTab()
        end

        local tab = {}

        local function baseRow(h)
            local f = new("Frame", {Size = UDim2.new(1, 0, 0, h), BorderSizePixel = 0}, page)
            reg(f, "BackgroundColor3", "Main")
            new("UICorner", {CornerRadius = UDim.new(0, 6)}, f)
            return f
        end

        function tab:AddSection(titleText)
            local row = new("Frame", {Size = UDim2.new(1, 0, 0, 24), BackgroundTransparency = 1}, page)
            local lbl = new("TextLabel", {BackgroundTransparency = 1, Size = UDim2.new(1, -4, 1, -4), Text = string.upper(titleText), TextXAlignment = Enum.TextXAlignment.Left, Font = Enum.Font.GothamBold, TextSize = 12}, row)
            reg(lbl, "TextColor3", "Accent")
            local line = new("Frame", {AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 1), BorderSizePixel = 0}, row)
            reg(line, "BackgroundColor3", "Outline")
        end

        function tab:AddLabel(text)
            local row = new("Frame", {Size = UDim2.new(1, 0, 0, 18), BackgroundTransparency = 1}, page)
            local lbl = new("TextLabel", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 0), Text = text, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Font = Enum.Font.Gotham, TextSize = 12}, row)
            reg(lbl, "TextColor3", "Font")
            return {Set = function(v) pcall(function() lbl.Text = tostring(v) end) end}
        end

        function tab:AddParagraph(text)
            local lbl = new("TextLabel", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, Text = text, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Font = Enum.Font.Gotham, TextSize = 12}, page)
            reg(lbl, "TextColor3", "Font")
            return {Set = function(v) pcall(function() lbl.Text = tostring(v) end) end}
        end

        function tab:AddButton(text, cb)
            local row = baseRow(30)
            local btn2 = new("TextButton", {Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Text = text, Font = Enum.Font.Gotham, TextSize = 13}, row)
            reg(btn2, "TextColor3", "Font")
            btn2.MouseButton1Click:Connect(function() pcall(cb) end)
            return btn2
        end

        function tab:AddToggle(text, default, cb)
            local row = baseRow(30)
            local lbl = new("TextLabel", {BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -70, 1, 0), Text = text, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Font = Enum.Font.Gotham, TextSize = 13}, row)
            reg(lbl, "TextColor3", "Font")
            local track = new("Frame", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(42, 22), BorderSizePixel = 0}, row)
            reg(track, "BackgroundColor3", "Background")
            new("UICorner", {CornerRadius = UDim.new(1, 0)}, track)
            local knob = new("Frame", {Size = UDim2.fromOffset(18, 18), BorderSizePixel = 0}, track)
            reg(knob, "BackgroundColor3", "Font")
            new("UICorner", {CornerRadius = UDim.new(1, 0)}, knob)
            local state = default and true or false
            local function render()
                if state then
                    knob.Position = UDim2.new(1, -20, 0, 2)
                    track.BackgroundColor3 = themeColor("Accent")
                else
                    knob.Position = UDim2.fromOffset(2, 2)
                    track.BackgroundColor3 = themeColor("Background")
                end
            end
            table.insert(VUI.Repaint, render)
            render()
            local function flip()
                state = not state
                render()
                pcall(cb, state)
            end
            row.InputBegan:Connect(function(inp)
                if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
                    flip()
                end
            end)
            return {
                Set = function(v)
                    state = v and true or false
                    render()
                end,
                Get = function() return state end,
            }
        end

        function tab:AddSlider(cfg)
            local row = baseRow(46)
            local lbl = new("TextLabel", {BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -90, 0, 20), Text = cfg.Text, TextXAlignment = Enum.TextXAlignment.Left, Font = Enum.Font.Gotham, TextSize = 12}, row)
            reg(lbl, "TextColor3", "Font")
            local valLbl = new("TextLabel", {BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 0), Size = UDim2.fromOffset(80, 20), Text = "", TextXAlignment = Enum.TextXAlignment.Right, Font = Enum.Font.GothamBold, TextSize = 12}, row)
            reg(valLbl, "TextColor3", "Accent")
            local track = new("Frame", {Position = UDim2.fromOffset(10, 30), Size = UDim2.new(1, -20, 0, 6), BorderSizePixel = 0}, row)
            reg(track, "BackgroundColor3", "Background")
            new("UICorner", {CornerRadius = UDim.new(1, 0)}, track)
            local fill = new("Frame", {Size = UDim2.new(0, 0, 1, 0), BorderSizePixel = 0}, track)
            reg(fill, "BackgroundColor3", "Accent")
            new("UICorner", {CornerRadius = UDim.new(1, 0)}, fill)
            local dot = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.fromOffset(12, 12), BorderSizePixel = 0}, track)
            reg(dot, "BackgroundColor3", "Font")
            new("UICorner", {CornerRadius = UDim.new(1, 0)}, dot)

            local minV = cfg.Min or 0
            local maxV = cfg.Max or 100
            local dec = cfg.Decimals or 0
            local value = cfg.Default or minV

            local function fmt(v)
                local m = 10 ^ dec
                return tostring(math.floor(v * m + 0.5) / m)
            end
            local function render()
                local a = (value - minV) / math.max(maxV - minV, 0.0001)
                a = math.clamp(a, 0, 1)
                fill.Size = UDim2.new(a, 0, 1, 0)
                dot.Position = UDim2.new(a, 0, 0.5, 0)
                valLbl.Text = fmt(value) .. (cfg.Suffix or "")
            end
            table.insert(VUI.Repaint, render)
            render()
            bindDrag(track, function(inp)
                local rel = (inp.Position.X - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1)
                rel = math.clamp(rel, 0, 1)
                value = minV + (maxV - minV) * rel
                render()
                pcall(cfg.Callback, tonumber(fmt(value)))
            end)
            return {Set = function(v) value = v; render() end, Get = function() return value end}
        end

        function tab:AddDropdown(cfg)
            local holder = new("Frame", {Size = UDim2.new(1, 0, 0, 52), BackgroundTransparency = 1}, page)
            local lbl = new("TextLabel", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18), Text = cfg.Text, TextXAlignment = Enum.TextXAlignment.Left, Font = Enum.Font.Gotham, TextSize = 12}, holder)
            reg(lbl, "TextColor3", "Font")
            local btn2 = new("TextButton", {Position = UDim2.fromOffset(0, 20), Size = UDim2.new(1, 0, 0, 30), BorderSizePixel = 0, Text = "", Font = Enum.Font.Gotham, TextSize = 13}, holder)
            reg(btn2, "BackgroundColor3", "Main")
            new("UICorner", {CornerRadius = UDim.new(0, 6)}, btn2)
            local btnText = new("TextLabel", {BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -40, 1, 0), Text = "...", TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Font = Enum.Font.Gotham, TextSize = 13}, btn2)
            reg(btnText, "TextColor3", "Font")
            local arrow = new("TextLabel", {BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(20, 20), Text = "v", Font = Enum.Font.GothamBold, TextSize = 12}, btn2)
            reg(arrow, "TextColor3", "Accent")

            local list = new("ScrollingFrame", {Visible = false, Position = UDim2.fromOffset(0, 52), Size = UDim2.new(1, 0, 0, 120), BorderSizePixel = 0, CanvasSize = UDim2.new(0, 0, 0, 0), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 3}, holder)
            reg(list, "BackgroundColor3", "Background")
            reg(list, "ScrollBarImageColor3", "Outline")
            new("UICorner", {CornerRadius = UDim.new(0, 6)}, list)
            new("UIPadding", {PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4)}, list)

            local values = cfg.Values or {}
            local selected = cfg.Default
            local open = false
            local dd = {}

            local function refresh()
                btnText.Text = tostring(selected or cfg.Text or "...")
                for _, c in ipairs(list:GetChildren()) do
                    if c:IsA("TextButton") then c:Destroy() end
                end
                for i, vname in ipairs(values) do
                    local opt = new("TextButton", {Size = UDim2.new(1, 0, 0, 24), Text = tostring(vname), BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left, Font = Enum.Font.Gotham, TextSize = 12}, list)
                    if vname == selected then
                        reg(opt, "TextColor3", "Accent")
                    else
                        reg(opt, "TextColor3", "Font")
                    end
                    opt.MouseButton1Click:Connect(function()
                        selected = vname
                        open = false
                        refresh()
                        pcall(cfg.Callback, selected)
                    end)
                end
                list.Visible = open
                local h = 0
                if open then
                    h = math.min(#values * 26 + 8, 130)
                end
                list.Size = UDim2.new(1, 0, 0, h)
                if open then
                    holder.Size = UDim2.new(1, 0, 0, h + 52)
                else
                    holder.Size = UDim2.new(1, 0, 0, 52)
                end
            end
            table.insert(VUI.Repaint, refresh)
            btn2.MouseButton1Click:Connect(function()
                open = not open
                refresh()
            end)

            function dd:SetValues(vals)
                values = vals or {}
                if selected and not table.find(values, selected) then
                    selected = values[1]
                end
                refresh()
            end
            function dd:Set(v)
                selected = v
                refresh()
            end
            function dd:Get() return selected end
            refresh()
            return dd
        end

        return tab
    end

    return win
end

-- ==================== Окно и обёртки ====================
local Window = VUI.createWindow({
    Title = "BABFT PRO",
    Width = 560,
    Height = 400,
})

local notify = function(text, dur) end
local setStatus = function(text) end
local lastStatus = "Готов к работе"

notify = function(text, dur)
    if State.quiet then return end
    pcall(function() VUI:Notify(text, dur or 3) end)
end

setStatus = function(text)
    lastStatus = tostring(text)
    pcall(function() Window:SetStatus(lastStatus) end)
end

-- ==================== Инструменты постройки ====================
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
    local deadline = os.clock() + 0.4
    while os.clock() < deadline do
        local p2 = model:FindFirstChild("PPart")
        if p2 and p2.Color == color then return true end
        task.wait(0.04)
    end
    return false
end

local MECH_NAMES = { Hinge = true, Spring = true, Motor = true, Servo = true, ["Motor Servo"] = true, Piston = true, Rod = true, Winch = true, Propeller = true, Turbine = true, Wheel = true, Turret = true }
local JOINT_CLASSES = { Snap = true, Weld = true, WeldConstraint = true, Motor6D = true }
local CONSTRAINT_CLASSES = { HingeConstraint = true, SpringConstraint = true, RodConstraint = true, PrismaticConstraint = true, BallSocketConstraint = true, CylindricalConstraint = true }

local function hasConstraints(model)
    local found = false
    pcall(function()
        for _, d in ipairs(model:GetDescendants()) do
            if CONSTRAINT_CLASSES[d.ClassName] then
                found = true
                break
            end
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
                if other and other:IsA("BasePart") and other:IsDescendantOf(target) then
                    found = true
                    break
                end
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
        if isEvent then r:FireServer({ { mech, target } }) else r:InvokeServer({ { mech, target } }) end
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

-- ==================== Персонаж и моды ====================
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

-- ==================== Фарм золота ====================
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

local function getStagePart(i)
    local ok, part = pcall(function()
        return workspace.BoatStages.NormalStages["CaveStage" .. i].DarknessPart
    end)
    if ok and part and part:IsA("BasePart") then
        return part
    end
    return nil
end

local function cleanupPlatforms()
    for _, v in ipairs(workspace:GetChildren()) do
        if v.Name == "BABFTFarmPlat" then
            pcall(function() v:Destroy() end)
        end
    end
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
                pcall(function()
                    h.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
                end)
                pcall(function()
                    h.CFrame = CFrame.new(basePos.X, basePos.Y + 5, basePos.Z)
                end)
                local temp = nil
                pcall(function()
                    temp = Instance.new("Part")
                    temp.Name = "BABFTFarmPlat"
                    temp.Size = Vector3.new(10, 1, 10)
                    temp.Anchored = true
                    temp.CanCollide = true
                    temp.Transparency = 1
                    temp.CFrame = CFrame.new(basePos.X, basePos.Y, basePos.Z)
                    temp.Parent = workspace
                end)
                setStatus("Фарм: зона " .. i .. "/10")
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
                            temp.CFrame = CFrame.new(h2.Position - Vector3.new(0, 4.5, 0))
                        end)
                    end
                    task.wait(0.05)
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
            setStatus("Фарм: заморозка сундука...")
            local chestTrig = getChestTrigger()
            local tChest = os.clock()
            while State.farm and not State.unloaded and Lighting.ClockTime == 14 and os.clock() - tChest < 25 do
                local c = player.Character
                local h = c and c:FindFirstChild("HumanoidRootPart")
                if not h then break end
                pcall(function()
                    h.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
                end)
                if chestTrig then
                    pcall(function()
                        h.CFrame = chestTrig.CFrame
                    end)
                    pcall(function()
                        firetouchinterest(h, chestTrig, 0)
                        task.wait(0.05)
                        firetouchinterest(h, chestTrig, 1)
                    end)
                else
                    pcall(function()
                        h.CFrame = CFrame.new(targetPos)
                    end)
                end
                claimGold()
                task.wait(0.3)
            end
            for i = 1, 3 do
                claimGold()
                task.wait(0.4)
            end
            setStatus("Сундук забран!")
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

-- ==================== Телепорты ====================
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

-- ==================== Коды и бонусы ====================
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
            local ok = pcall(function()
                if remote:IsA("RemoteEvent") then
                    remote:FireServer(c.code)
                else
                    remote:InvokeServer(c.code)
                end
            end)
            if ok then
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
    setStatus("Перезахожу на сервер...")
    task.wait(0.3)
    if #Players:GetPlayers() <= 1 then
        player:Kick("Перезахожу...")
        task.wait(1)
        game:GetService("TeleportService"):Teleport(game.PlaceId, player)
    else
        game:GetService("TeleportService"):TeleportToPlaceInstance(game.PlaceId, game.JobId, player)
    end
end

-- ==================== Вкладка Фарм ====================
local TabFarm = Window:AddTab("Фарм")
local TabCopy = Window:AddTab("Копия")
local TabPlayer = Window:AddTab("Игрок")
local TabSettings = Window:AddTab("Настройки")

local startGold = getRealGold()

TabFarm:AddSection("Фарм золота")

TabFarm:AddToggle("Авто фарм (телепорт как у Arbix)", false, function(v)
    State.farm = v
    if v then
        task.spawn(farmLoop)
    end
end)

TabFarm:AddDropdown({
    Text = "Режим фарма",
    Values = {"Телепорт", "Полёт"},
    Default = "Телепорт",
    Callback = function(v)
        State.tpMode = (v == "Телепорт")
    end,
})

TabFarm:AddSlider({
    Text = "Задержка ТП на зоне",
    Min = 0.5,
    Max = 3,
    Decimals = 1,
    Default = 2.0,
    Suffix = " сек",
    Callback = function(v)
        State.tpDelay = v
    end,
})

TabFarm:AddSlider({
    Text = "Скорость полёта",
    Min = 150,
    Max = 1500,
    Decimals = 0,
    Default = 500,
    Suffix = " ст/с",
    Callback = function(v)
        State.flySpeed = v
    end,
})

TabFarm:AddToggle("Год мод", false, function(v)
    State.god = v
    if v then
        applyGod()
        notify("Год мод включён", 2)
    end
end)

TabFarm:AddToggle("Авто перезаход при цели по золоту", false, function(v)
    State.autoLeave = v
end)

TabFarm:AddSlider({
    Text = "Цель золота",
    Min = 1000,
    Max = 50000,
    Decimals = 0,
    Default = 5000,
    Suffix = " золота",
    Callback = function(v)
        State.goldTarget = v
    end,
})

TabFarm:AddSection("Статистика")

local goldLabel = TabFarm:AddLabel("Золото: ...")
local runsLabel = TabFarm:AddLabel("Прогонов: 0")

TabFarm:AddSection("Бонусы")

TabFarm:AddButton("Получить фейерверк", getFirework)
TabFarm:AddButton("Активировать все коды (7)", redeemAllCodes)
TabFarm:AddButton("Убрать воду (нет урона)", removeWater)

-- ==================== Вкладка Копия ====================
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

TabCopy:AddSection("Игроки на сервере (цвет = команда)")

local plrHolder = new("Frame", {Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1}, TabCopy.Page)
new("UIListLayout", {Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder}, plrHolder)

local function refreshPlayerList()
    for _, c in ipairs(plrHolder:GetChildren()) do
        if c:IsA("Frame") or c:IsA("TextLabel") then
            c:Destroy()
        end
    end
    local n = 0
    for _, pl in ipairs(Players:GetPlayers()) do
        if pl ~= player then
            n = n + 1
            local row = new("Frame", {Size = UDim2.new(1, 0, 0, 34), BorderSizePixel = 0}, plrHolder)
            reg(row, "BackgroundColor3", "Main")
            new("UICorner", {CornerRadius = UDim.new(0, 6)}, row)
            local dot = new("Frame", {Position = UDim2.fromOffset(10, 11), Size = UDim2.fromOffset(12, 12), BorderSizePixel = 0}, row)
            pcall(function()
                dot.BackgroundColor3 = pl.TeamColor.Color
            end)
            new("UICorner", {CornerRadius = UDim.new(1, 0)}, dot)
            local nameLbl = new("TextLabel", {BackgroundTransparency = 1, Position = UDim2.fromOffset(30, 0), Size = UDim2.new(1, -150, 1, 0), Text = pl.Name .. "  •  " .. teamLabel(pl) .. "  •  " .. countBlocks(pl.Name) .. " блк", TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Font = Enum.Font.Gotham, TextSize = 12}, row)
            reg(nameLbl, "TextColor3", "Font")
            local btn = new("TextButton", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.fromOffset(88, 24), Text = "Копировать", Font = Enum.Font.GothamBold, TextSize = 11, BorderSizePixel = 0}, row)
            reg(btn, "BackgroundColor3", "Accent")
            reg(btn, "TextColor3", "Background")
            new("UICorner", {CornerRadius = UDim.new(0, 6)}, btn)
            btn.MouseButton1Click:Connect(function()
                State.target = pl.Name
                setStatus("Цель: " .. pl.Name)
                task.spawn(copyPlayerBuild, pl.Name)
            end)
        end
    end
    if n == 0 then
        local empty = new("TextLabel", {Size = UDim2.new(1, 0, 0, 22), BackgroundTransparency = 1, Text = "на сервере нет других игроков", Font = Enum.Font.Gotham, TextSize = 12}, plrHolder)
        reg(empty, "TextColor3", "Font")
    end
end

TabCopy:AddButton("Обновить список игроков", function()
    refreshPlayerList()
    notify("Список обновлён", 2)
end)

TabCopy:AddButton("Скопировать ЛУЧШУЮ постройку", function()
    task.spawn(copyBestBuild)
end)

TabCopy:AddButton("Остановить стройку", function()
    State.building = false
    setStatus("Стройка остановлена")
end)

TabCopy:AddSection("Настройки копирования")

TabCopy:AddToggle("Ставить без анкера (для лодки)", false, function(v)
    State.unanchor = v
end)

TabCopy:AddToggle("Копировать механизмы (гаечный ключ)", true, function(v)
    State.copyMech = v
end)

TabCopy:AddToggle("Копировать отвёрткой свойства", true, function(v)
    State.copyProps = v
end)

TabCopy:AddButton("Дебаг механизмов (в консоль)", function()
    if State.target == "" then
        notify("Сначала нажми Копировать у игрока в списке!", 3)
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
end)

TabCopy:AddSection("Быстрые постройки")

TabCopy:AddDropdown({
    Text = "Материал блоков",
    Values = {"Wood", "Plastic", "Metal", "Glass", "Truss"},
    Default = "Wood",
    Callback = function(v)
        buildMat = v
    end,
})

TabCopy:AddButton("Плот 5x5", function()
    task.spawn(buildPreset, "Плот 5x5")
end)
TabCopy:AddButton("Круг", function()
    task.spawn(buildPreset, "Круг")
end)
TabCopy:AddButton("Стена", function()
    task.spawn(buildPreset, "Стена")
end)
TabCopy:AddButton("Башня 3x3", function()
    task.spawn(buildPreset, "Башня 3x3")
end)
TabCopy:AddButton("Дорожка 3x10", function()
    task.spawn(buildPreset, "Дорожка 3x10")
end)

TabCopy:AddToggle("Автостройка плота перед прогоном", false, function(v)
    State.autoBuild = v
end)

-- ==================== Вкладка Игрок ====================
TabPlayer:AddSection("Передвижение")

TabPlayer:AddSlider({
    Text = "Скорость",
    Min = 4,
    Max = 150,
    Decimals = 0,
    Default = 16,
    Suffix = "",
    Callback = function(v)
        State.speed = v
        applyStats()
    end,
})

TabPlayer:AddSlider({
    Text = "Сила прыжка",
    Min = 0,
    Max = 300,
    Decimals = 0,
    Default = 50,
    Suffix = "",
    Callback = function(v)
        State.jump = v
        applyStats()
    end,
})

TabPlayer:AddToggle("Ноклип (сквозь стены)", false, function(v)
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
end)

TabPlayer:AddToggle("Бесконечный прыжок", false, function(v)
    State.infjump = v
end)

TabPlayer:AddSection("Телепорты")

local tpNames = {
    "Чёрная зона", "Синяя зона", "Зелёная зона", "Красная зона",
    "Белая зона", "Жёлтая зона", "Розовая зона", "Сундук (конец)", "Спавн",
}
local tpSelected = "Спавн"

TabPlayer:AddDropdown({
    Text = "Куда",
    Values = tpNames,
    Default = "Спавн",
    Callback = function(v)
        tpSelected = v
    end,
})

TabPlayer:AddButton("Телепортироваться", function()
    tpToName(tpSelected)
end)

TabPlayer:AddButton("Телепорт в свою зону", tpToZone)

TabPlayer:AddSection("Сервер")

TabPlayer:AddButton("Перезайти на сервер", rejoinServer)

TabPlayer:AddButton("Выгрузить скрипт", function()
    State.farm = false
    State.building = false
    State.unloaded = true
    if VUI.Gui then
        pcall(function() VUI.Gui:Destroy() end)
    end
end)

-- ==================== Вкладка Настройки ====================
TabSettings:AddSection("Стиль панели")

TabSettings:AddDropdown({
    Text = "Тема (меняется сразу)",
    Values = {"Серая", "Белая", "Тёмная", "Чёрная", "Синяя", "Красная", "Оранжевая", "Зелёная", "Розовая", "Жёлтая"},
    Default = VUI.Current,
    Callback = function(v)
        applyTheme(v)
        notify("Тема: " .. tostring(v), 2)
    end,
})

TabSettings:AddButton("Сбросить тему на серую", function()
    applyTheme("Серая")
    notify("Тема сброшена", 2)
end)

TabSettings:AddSection("Настройки скрипта")

TabSettings:AddSlider({
    Text = "Задержка стройки",
    Min = 2,
    Max = 500,
    Decimals = 0,
    Default = 80,
    Suffix = " мс",
    Callback = function(v)
        State.buildDelay = v / 1000
    end,
})

TabSettings:AddToggle("Выключить уведомления", false, function(v)
    State.quiet = v
end)

TabSettings:AddParagraph("Скрыть/показать панель: RightShift или кнопка B слева внизу. Список игроков обновляется сам каждые 10 секунд.")

-- ==================== Фоновые циклы ====================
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
            goldLabel:Set("Золото: " .. tostring(getRealGold()) .. " (+" .. tostring(getRealGold() - startGold) .. ")")
            runsLabel:Set("Прогонов: " .. tostring(State.runs))
        end)
        if State.autoLeave and getRealGold() >= State.goldTarget then
            notify("Цель золота достигнута, перезахожу...", 3)
            task.wait(1)
            rejoinServer()
        end
        task.wait(0.5)
    end
end)

task.spawn(function()
    while not State.unloaded do
        task.wait(10)
        pcall(refreshPlayerList)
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

Players.PlayerAdded:Connect(function()
    task.wait(2)
    pcall(refreshPlayerList)
end)
Players.PlayerRemoving:Connect(function()
    task.wait(1)
    pcall(refreshPlayerList)
end)

markSeen()
refreshPlayerList()
setStatus("Готово! Авто фарм — вкладка Фарм. Копия построек — вкладка Копия.")
notify("BABFT PRO v11.0 загружен. Своя панель, без ключа", 4)
warn("[BABFT PRO v11.0] загрузка завершена успешно")