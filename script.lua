-- ============================================================
--  BABFT PRO — Universal Script (полностью с нуля)
--  Build A Boat For Treasure (PlaceId 537413528)
--  Авто фарм: механика Arbix (taze292 + Stefanuk12, один в один)
--  Своя панель VUI (не Obsidian), 10 тем, копирование построек
-- ============================================================

if game.PlaceId ~= 537413528 then
    warn("[BABFT PRO] Этот скрипт только для Build A Boat For Treasure!")
    return
end

pcall(function() if getgenv().BABFT_PRO_UNLOAD then getgenv().BABFT_PRO_UNLOAD() end end)
getgenv().BABFT_PRO_LOADED = true

-- ==================== Сервисы ====================
local Players      = game:GetService("Players")
local RunService   = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInput    = game:GetService("UserInputService")
local Lighting     = game:GetService("Lighting")
local TeleportSvc  = game:GetService("TeleportService")
local VirtualUser  = game:GetService("VirtualUser")

local player = Players.LocalPlayer

local fireTouch = nil
if typeof(firetouchinterest) == "function" then
    fireTouch = firetouchinterest
end

-- ==================== Состояние ====================
local State = {
    unloaded    = false,
    farm        = false,
    farming     = false,
    building    = false,
    runs        = 0,
    startGold   = 0,
    farmStart   = 0,
    tpDelay     = 2.0,
    autoBuild   = false,
    autoRejoin  = false,
    goldTarget  = 60000,
    god         = false,
    noclip      = false,
    infJump     = false,
    speed       = 16,
    jump        = 50,
    copyProps   = true,
    copyMech    = true,
    unanchor    = false,
    buildDelay  = 0.25,
    seen        = {},
    conns       = {},
}

local MAX_BLOCKS = 500

local CHEST_POS = Vector3.new(-55.7633247, -359.302094, 9496.33789)

local playerData = player:WaitForChild("Data", 15)
if not playerData then
    warn("[BABFT PRO] player.Data не найден за 15с, продолжаю без него")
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

-- ==================== Помощники ====================
local function claimGold()
    pcall(function() workspace.ClaimRiverResultsGold:FireServer() end)
end

local function getRealGold()
    if playerData and playerData:FindFirstChild("Gold") then
        return playerData.Gold.Value
    end
    local g = player:FindFirstChild("Gold", true)
    if g then return g.Value end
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

local function trackConn(c)
    table.insert(State.conns, c)
    return c
end

-- ==================== VUI: своя панель ====================
local VUI = {}

local THEMES = {
    ["Серая"] = {
        Background = Color3.fromRGB(24, 26, 31),  Main = Color3.fromRGB(34, 37, 44),
        Accent = Color3.fromRGB(125, 134, 150),   Outline = Color3.fromRGB(52, 56, 66),
        Font = Color3.fromRGB(235, 238, 245),     FontDim = Color3.fromRGB(150, 156, 168),
    },
    ["Тёмная"] = {
        Background = Color3.fromRGB(18, 18, 20),  Main = Color3.fromRGB(28, 28, 32),
        Accent = Color3.fromRGB(229, 57, 53),     Outline = Color3.fromRGB(46, 46, 52),
        Font = Color3.fromRGB(240, 240, 240),     FontDim = Color3.fromRGB(140, 140, 148),
    },
    ["Белая"] = {
        Background = Color3.fromRGB(236, 238, 242), Main = Color3.fromRGB(248, 249, 252),
        Accent = Color3.fromRGB(70, 90, 220),       Outline = Color3.fromRGB(205, 208, 216),
        Font = Color3.fromRGB(30, 32, 40),          FontDim = Color3.fromRGB(110, 115, 125),
    },
    ["Чёрная"] = {
        Background = Color3.fromRGB(10, 10, 12),  Main = Color3.fromRGB(18, 18, 20),
        Accent = Color3.fromRGB(200, 200, 205),   Outline = Color3.fromRGB(38, 38, 44),
        Font = Color3.fromRGB(230, 230, 235),     FontDim = Color3.fromRGB(130, 130, 138),
    },
    ["Красная"] = {
        Background = Color3.fromRGB(26, 16, 18),  Main = Color3.fromRGB(38, 24, 27),
        Accent = Color3.fromRGB(235, 60, 60),     Outline = Color3.fromRGB(60, 36, 40),
        Font = Color3.fromRGB(245, 235, 235),     FontDim = Color3.fromRGB(160, 130, 132),
    },
    ["Оранжевая"] = {
        Background = Color3.fromRGB(28, 22, 14),  Main = Color3.fromRGB(40, 32, 20),
        Accent = Color3.fromRGB(255, 140, 0),     Outline = Color3.fromRGB(64, 50, 30),
        Font = Color3.fromRGB(248, 240, 228),     FontDim = Color3.fromRGB(165, 145, 115),
    },
    ["Жёлтая"] = {
        Background = Color3.fromRGB(28, 26, 14),  Main = Color3.fromRGB(40, 38, 20),
        Accent = Color3.fromRGB(245, 200, 0),     Outline = Color3.fromRGB(64, 60, 30),
        Font = Color3.fromRGB(248, 244, 228),     FontDim = Color3.fromRGB(165, 158, 115),
    },
    ["Зелёная"] = {
        Background = Color3.fromRGB(14, 26, 18),  Main = Color3.fromRGB(20, 38, 26),
        Accent = Color3.fromRGB(60, 200, 110),    Outline = Color3.fromRGB(32, 58, 40),
        Font = Color3.fromRGB(232, 245, 236),     FontDim = Color3.fromRGB(125, 160, 135),
    },
    ["Синяя"] = {
        Background = Color3.fromRGB(14, 20, 30),  Main = Color3.fromRGB(20, 30, 44),
        Accent = Color3.fromRGB(60, 130, 246),    Outline = Color3.fromRGB(34, 48, 68),
        Font = Color3.fromRGB(232, 238, 248),     FontDim = Color3.fromRGB(130, 148, 172),
    },
    ["Розовая"] = {
        Background = Color3.fromRGB(28, 16, 24),  Main = Color3.fromRGB(40, 24, 34),
        Accent = Color3.fromRGB(240, 90, 160),    Outline = Color3.fromRGB(62, 40, 52),
        Font = Color3.fromRGB(248, 234, 242),     FontDim = Color3.fromRGB(168, 132, 152),
    },
    ["Фиолетовая"] = {
        Background = Color3.fromRGB(20, 14, 28),  Main = Color3.fromRGB(30, 22, 40),
        Accent = Color3.fromRGB(170, 90, 240),    Outline = Color3.fromRGB(48, 36, 64),
        Font = Color3.fromRGB(240, 232, 250),     FontDim = Color3.fromRGB(150, 132, 172),
    },
}

local curTheme = "Серая"
local themeReg = {}
local repainters = {}

local function themeColor(role)
    local t = THEMES[curTheme] or THEMES["Серая"]
    return t[role] or t.Font
end

local function reg(obj, prop, role)
    table.insert(themeReg, { o = obj, p = prop, r = role })
    pcall(function() obj[prop] = themeColor(role) end)
end

local function onRepaint(fn)
    table.insert(repainters, fn)
end

local function applyTheme(name)
    if not THEMES[name] then return end
    curTheme = name
    for _, e in ipairs(themeReg) do
        pcall(function() e.o[e.p] = themeColor(e.r) end)
    end
    for _, fn in ipairs(repainters) do
        pcall(fn)
    end
end

local function new(class, props, parent)
    local obj = Instance.new(class)
    for k, v in pairs(props) do
        pcall(function() obj[k] = v end)
    end
    if parent then
        pcall(function() obj.Parent = parent end)
    end
    return obj
end

local function corner(obj, r)
    return new("UICorner", { CornerRadius = UDim.new(0, r or 8) }, obj)
end

local function stroke(obj, role, thick)
    local s = new("UIStroke", {
        Color = themeColor(role or "Outline"),
        Thickness = thick or 1,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    }, obj)
    reg(s, "Color", role or "Outline")
    return s
end

local function bindDrag(inputObj, onMove)
    local dragging = false
    trackConn(inputObj.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging = true
        end
    end))
    trackConn(inputObj.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end))
    trackConn(UserInput.InputChanged:Connect(function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            onMove(i)
        end
    end))
end

function VUI.createWindow(cfg)
    cfg = cfg or {}
    local guiParent = nil
    pcall(function()
        if gethui then
            guiParent = gethui()
        end
    end)
    if not guiParent then
        pcall(function() guiParent = game:GetService("CoreGui") end)
    end
    if not guiParent then
        guiParent = player:WaitForChild("PlayerGui")
    end

    local gui = new("ScreenGui", {
        Name = "BABFT_PRO_GUI",
        ResetOnSpawn = false,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
        IgnoreGuiInset = true,
    }, guiParent)

    local win = new("Frame", {
        Name = "Window",
        Size = UDim2.fromOffset(cfg.width or 640, cfg.height or 430),
        Position = UDim2.new(0.5, -(cfg.width or 640) / 2, 0.5, -(cfg.height or 430) / 2),
        BackgroundColor3 = themeColor("Background"),
        Active = true,
    }, gui)
    reg(win, "BackgroundColor3", "Background")
    corner(win, 10)
    stroke(win, "Outline", 1)

    local topBar = new("Frame", {
        Size = UDim2.new(1, 0, 0, 38),
        BackgroundColor3 = themeColor("Main"),
    }, win)
    reg(topBar, "BackgroundColor3", "Main")
    corner(topBar, 10)

    local title = new("TextLabel", {
        Size = UDim2.new(0, 240, 1, 0),
        Position = UDim2.fromOffset(12, 0),
        BackgroundTransparency = 1,
        Text = cfg.title or "BABFT PRO",
        TextColor3 = themeColor("Font"),
        TextSize = 16,
        Font = Enum.Font.GothamBold,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, topBar)
    reg(title, "TextColor3", "Font")

    local statusTop = new("TextLabel", {
        Size = UDim2.new(1, -290, 1, 0),
        Position = UDim2.new(0, 250, 0, 0),
        BackgroundTransparency = 1,
        Text = "",
        TextColor3 = themeColor("FontDim"),
        TextSize = 12,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Right,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, topBar)
    reg(statusTop, "TextColor3", "FontDim")

    local btnClose = new("TextButton", {
        Size = UDim2.fromOffset(28, 28),
        Position = UDim2.new(1, -34, 0, 5),
        BackgroundColor3 = themeColor("Background"),
        Text = "X",
        TextColor3 = themeColor("Font"),
        TextSize = 14,
        Font = Enum.Font.GothamBold,
    }, topBar)
    reg(btnClose, "BackgroundColor3", "Background")
    reg(btnClose, "TextColor3", "Font")
    corner(btnClose, 6)

    local btnMin = new("TextButton", {
        Size = UDim2.fromOffset(28, 28),
        Position = UDim2.new(1, -68, 0, 5),
        BackgroundColor3 = themeColor("Background"),
        Text = "-",
        TextColor3 = themeColor("Font"),
        TextSize = 16,
        Font = Enum.Font.GothamBold,
    }, topBar)
    reg(btnMin, "BackgroundColor3", "Background")
    reg(btnMin, "TextColor3", "Font")
    corner(btnMin, 6)

    local sideBar = new("Frame", {
        Size = UDim2.new(0, 150, 1, -62),
        Position = UDim2.fromOffset(0, 38),
        BackgroundTransparency = 1,
    }, win)

    new("UIListLayout", {
        Padding = UDim.new(0, 4),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, sideBar)

    local statusBar = new("Frame", {
        Size = UDim2.new(1, 0, 0, 24),
        Position = UDim2.new(0, 0, 1, -24),
        BackgroundColor3 = themeColor("Main"),
    }, win)
    reg(statusBar, "BackgroundColor3", "Main")
    corner(statusBar, 10)

    local statusLabel = new("TextLabel", {
        Size = UDim2.new(1, -20, 1, 0),
        Position = UDim2.fromOffset(10, 0),
        BackgroundTransparency = 1,
        Text = "Готов к работе",
        TextColor3 = themeColor("FontDim"),
        TextSize = 12,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, statusBar)
    reg(statusLabel, "TextColor3", "FontDim")

    local contentHolder = new("Frame", {
        Size = UDim2.new(1, -162, 1, -74),
        Position = UDim2.fromOffset(154, 42),
        BackgroundTransparency = 1,
    }, win)

    local minimized = false
    local function setMin(v)
        minimized = v
        sideBar.Visible = not v
        contentHolder.Visible = not v
        statusBar.Visible = not v
        local h = v and 46 or (cfg.height or 430)
        TweenService:Create(win, TweenInfo.new(0.2), { Size = UDim2.fromOffset(cfg.width or 640, h) }):Play()
        btnMin.Text = v and "+" or "-"
    end

    btnMin.MouseButton1Click:Connect(function() setMin(not minimized) end)
    btnClose.MouseButton1Click:Connect(function() setMin(true) end)

    local tabs = {}
    local function selectTab(name)
        for n, t in pairs(tabs) do
            t.page.Visible = (n == name)
            t.btn.BackgroundTransparency = (n == name) and 0 or 1
        end
    end

    local winObj = {}

    function winObj:AddTab(name)
        local btn = new("TextButton", {
            Size = UDim2.new(1, 0, 0, 34),
            BackgroundTransparency = 1,
            BackgroundColor3 = themeColor("Main"),
            Text = name,
            TextColor3 = themeColor("Font"),
            TextSize = 13,
            Font = Enum.Font.GothamMedium,
        }, sideBar)
        reg(btn, "BackgroundColor3", "Main")
        reg(btn, "TextColor3", "Font")
        corner(btn, 8)

        local page = new("ScrollingFrame", {
            Size = UDim2.new(1, 0, 1, 0),
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            ScrollBarThickness = 4,
            ScrollBarImageColor3 = themeColor("Accent"),
            CanvasSize = UDim2.new(0, 0, 0, 0),
            AutomaticCanvasSize = Enum.AutomaticSize.Y,
            Visible = false,
        }, contentHolder)
        reg(page, "ScrollBarImageColor3", "Accent")

        new("UIListLayout", {
            Padding = UDim.new(0, 4),
            SortOrder = Enum.SortOrder.LayoutOrder,
        }, page)
        new("UIPadding", {
            PaddingTop = UDim.new(0, 2), PaddingBottom = UDim.new(0, 8),
            PaddingLeft = UDim.new(0, 2), PaddingRight = UDim.new(0, 6),
        }, page)

        local order = 0
        for _ in pairs(tabs) do order = order + 1 end
        order = order + 1
        btn.LayoutOrder = order

        tabs[name] = { btn = btn, page = page }
        btn.MouseButton1Click:Connect(function() selectTab(name) end)
        if order == 1 then selectTab(name) end

        local tabObj = { Page = page, Btn = btn }
        local layoutIndex = 0

        local function nextOrder()
            layoutIndex = layoutIndex + 1
            return layoutIndex
        end

        local function baseRow(h)
            local row = new("Frame", {
                Size = UDim2.new(1, 0, 0, h),
                BackgroundColor3 = themeColor("Main"),
            }, page)
            reg(row, "BackgroundColor3", "Main")
            corner(row, 8)
            row.LayoutOrder = nextOrder()
            return row
        end

        function tabObj:AddSection(text)
            local row = new("Frame", {
                Size = UDim2.new(1, 0, 0, 26),
                BackgroundTransparency = 1,
            }, page)
            row.LayoutOrder = nextOrder()
            local lbl = new("TextLabel", {
                Size = UDim2.new(1, -8, 0, 16),
                Position = UDim2.fromOffset(4, 2),
                BackgroundTransparency = 1,
                Text = text,
                TextColor3 = themeColor("Accent"),
                TextSize = 14,
                Font = Enum.Font.GothamBold,
                TextXAlignment = Enum.TextXAlignment.Left,
            }, row)
            reg(lbl, "TextColor3", "Accent")
            local line = new("Frame", {
                Size = UDim2.new(1, -8, 0, 2),
                Position = UDim2.new(0, 4, 1, -4),
                BackgroundColor3 = themeColor("Outline"),
            }, row)
            reg(line, "BackgroundColor3", "Outline")
        end

        function tabObj:AddLabel(text)
            local row = new("Frame", {
                Size = UDim2.new(1, 0, 0, 24),
                BackgroundTransparency = 1,
            }, page)
            row.LayoutOrder = nextOrder()
            local lbl = new("TextLabel", {
                Size = UDim2.new(1, -12, 1, 0),
                Position = UDim2.fromOffset(8, 0),
                BackgroundTransparency = 1,
                Text = text,
                TextColor3 = themeColor("Font"),
                TextSize = 13,
                Font = Enum.Font.Gotham,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd,
            }, row)
            reg(lbl, "TextColor3", "Font")
            return {
                Set = function(_, t) lbl.Text = t end,
                Label = lbl,
            }
        end

        function tabObj:AddParagraph(text)
            local row = new("Frame", {
                Size = UDim2.new(1, 0, 0, 20),
                AutomaticSize = Enum.AutomaticSize.Y,
                BackgroundTransparency = 1,
            }, page)
            row.LayoutOrder = nextOrder()
            local lbl = new("TextLabel", {
                Size = UDim2.new(1, -12, 0, 20),
                Position = UDim2.fromOffset(8, 0),
                BackgroundTransparency = 1,
                Text = text,
                TextColor3 = themeColor("FontDim"),
                TextSize = 12,
                Font = Enum.Font.Gotham,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextYAlignment = Enum.TextYAlignment.Top,
                TextWrapped = true,
                AutomaticSize = Enum.AutomaticSize.Y,
            }, row)
            reg(lbl, "TextColor3", "FontDim")
        end

        function tabObj:AddButton(text, cb)
            local btn2 = new("TextButton", {
                Size = UDim2.new(1, 0, 0, 32),
                BackgroundColor3 = themeColor("Main"),
                Text = text,
                TextColor3 = themeColor("Font"),
                TextSize = 13,
                Font = Enum.Font.GothamMedium,
            }, page)
            reg(btn2, "BackgroundColor3", "Main")
            reg(btn2, "TextColor3", "Font")
            corner(btn2, 8)
            stroke(btn2, "Outline", 1)
            btn2.LayoutOrder = nextOrder()
            btn2.MouseButton1Click:Connect(function()
                pcall(cb)
            end)
            return btn2
        end

        function tabObj:AddToggle(text, default, cb)
            local state = default and true or false
            local row = baseRow(32)
            local lbl = new("TextLabel", {
                Size = UDim2.new(1, -60, 1, 0),
                Position = UDim2.fromOffset(10, 0),
                BackgroundTransparency = 1,
                Text = text,
                TextColor3 = themeColor("Font"),
                TextSize = 13,
                Font = Enum.Font.Gotham,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd,
            }, row)
            reg(lbl, "TextColor3", "Font")

            local pill = new("TextButton", {
                Size = UDim2.fromOffset(38, 20),
                Position = UDim2.new(1, -48, 0.5, -10),
                BackgroundColor3 = themeColor("Outline"),
                Text = "",
            }, row)
            reg(pill, "BackgroundColor3", "Outline")
            corner(pill, 10)

            local knob = new("Frame", {
                Size = UDim2.fromOffset(14, 14),
                Position = UDim2.new(0, 3, 0.5, -7),
                BackgroundColor3 = themeColor("Font"),
            }, pill)
            reg(knob, "BackgroundColor3", "Font")
            corner(knob, 7)

            local function render()
                if state then
                    pill.BackgroundColor3 = themeColor("Accent")
                    knob.Position = UDim2.new(1, -17, 0.5, -7)
                else
                    pill.BackgroundColor3 = themeColor("Outline")
                    knob.Position = UDim2.new(0, 3, 0.5, -7)
                end
            end
            onRepaint(render)

            local function flip()
                state = not state
                render()
                pcall(cb, state)
            end
            row.InputBegan:Connect(function(i)
                if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
                    flip()
                end
            end)
            pill.MouseButton1Click:Connect(flip)

            render()
            return {
                Get = function() return state end,
                Set = function(_, v)
                    state = v and true or false
                    render()
                end,
            }
        end

        function tabObj:AddSlider(cfg2)
            local row = baseRow(44)
            local min = cfg2.min or 0
            local max = cfg2.max or 100
            local stepv = cfg2.step or 1
            local val = cfg2.default or min

            local lbl = new("TextLabel", {
                Size = UDim2.new(1, -90, 0, 18),
                Position = UDim2.fromOffset(10, 4),
                BackgroundTransparency = 1,
                Text = cfg2.text or "",
                TextColor3 = themeColor("Font"),
                TextSize = 13,
                Font = Enum.Font.Gotham,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd,
            }, row)
            reg(lbl, "TextColor3", "Font")

            local valLbl = new("TextLabel", {
                Size = UDim2.fromOffset(70, 18),
                Position = UDim2.new(1, -78, 0, 4),
                BackgroundTransparency = 1,
                Text = tostring(val),
                TextColor3 = themeColor("Accent"),
                TextSize = 13,
                Font = Enum.Font.GothamBold,
                TextXAlignment = Enum.TextXAlignment.Right,
            }, row)
            reg(valLbl, "TextColor3", "Accent")

            local bar = new("Frame", {
                Size = UDim2.new(1, -20, 0, 6),
                Position = UDim2.new(0, 10, 1, -12),
                BackgroundColor3 = themeColor("Outline"),
            }, row)
            reg(bar, "BackgroundColor3", "Outline")
            corner(bar, 3)

            local fill = new("Frame", {
                Size = UDim2.new(0, 0, 1, 0),
                BackgroundColor3 = themeColor("Accent"),
            }, bar)
            reg(fill, "BackgroundColor3", "Accent")
            corner(fill, 3)

            local function fmt(v)
                if stepv >= 1 then return tostring(math.floor(v + 0.5)) end
                return string.format("%.1f", v)
            end

            local function render()
                local frac = (val - min) / (max - min)
                frac = math.max(0, math.min(1, frac))
                fill.Size = UDim2.new(frac, 0, 1, 0)
                valLbl.Text = fmt(val)
            end

            local function setFromFrac(frac)
                frac = math.max(0, math.min(1, frac))
                local v = min + (max - min) * frac
                v = math.floor(v / stepv + 0.5) * stepv
                v = math.max(min, math.min(max, v))
                if v ~= val then
                    val = v
                    render()
                    pcall(cfg2.cb, val)
                end
            end

            bindDrag(bar, function(i)
                local abs, size = bar.AbsolutePosition.X, bar.AbsoluteSize.X
                if size > 0 then
                    setFromFrac((i.Position.X - abs) / size)
                end
            end)
            onRepaint(render)

            render()
            return { Get = function() return val end }
        end

        function tabObj:AddDropdown(cfg2)
            local options = cfg2.options or {}
            local cur = cfg2.default or options[1]
            local open = false

            local row = baseRow(32)
            local lbl = new("TextLabel", {
                Size = UDim2.new(1, -150, 1, 0),
                Position = UDim2.fromOffset(10, 0),
                BackgroundTransparency = 1,
                Text = cfg2.text or "",
                TextColor3 = themeColor("Font"),
                TextSize = 13,
                Font = Enum.Font.Gotham,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd,
            }, row)
            reg(lbl, "TextColor3", "Font")

            local head = new("TextButton", {
                Size = UDim2.fromOffset(120, 24),
                Position = UDim2.new(1, -128, 0.5, -12),
                BackgroundColor3 = themeColor("Background"),
                Text = tostring(cur),
                TextColor3 = themeColor("Font"),
                TextSize = 12,
                Font = Enum.Font.Gotham,
                TextTruncate = Enum.TextTruncate.AtEnd,
            }, row)
            reg(head, "BackgroundColor3", "Background")
            reg(head, "TextColor3", "Font")
            corner(head, 6)
            stroke(head, "Outline", 1)

            local list = new("Frame", {
                Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                BackgroundColor3 = themeColor("Main"),
                Visible = false,
            }, page)
            reg(list, "BackgroundColor3", "Main")
            corner(list, 8)
            stroke(list, "Outline", 1)
            list.LayoutOrder = nextOrder()

            new("UIListLayout", { Padding = UDim.new(0, 2) }, list)
            new("UIPadding", {
                PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4),
                PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4),
            }, list)

            local function rebuild()
                for _, ch in ipairs(list:GetChildren()) do
                    if ch:IsA("TextButton") then ch:Destroy() end
                end
                for _, opt in ipairs(options) do
                    local ob = new("TextButton", {
                        Size = UDim2.new(1, 0, 0, 26),
                        BackgroundColor3 = themeColor("Background"),
                        Text = tostring(opt),
                        TextColor3 = (opt == cur) and themeColor("Accent") or themeColor("Font"),
                        TextSize = 12,
                        Font = Enum.Font.Gotham,
                    }, list)
                    reg(ob, "BackgroundColor3", "Background")
                    corner(ob, 6)
                    ob.MouseButton1Click:Connect(function()
                        cur = opt
                        head.Text = tostring(cur)
                        list.Visible = false
                        open = false
                        pcall(cfg2.cb, cur)
                    end)
                end
            end
            onRepaint(rebuild)
            rebuild()

            head.MouseButton1Click:Connect(function()
                open = not open
                list.Visible = open
            end)

            return {
                Get = function() return cur end,
                Set = function(_, v)
                    cur = v
                    head.Text = tostring(v)
                    rebuild()
                end,
            }
        end

        return tabObj
    end

    function winObj:SetStatus(text)
        statusLabel.Text = text
        statusTop.Text = text
    end

    function winObj:GetGui()
        return gui
    end

    function winObj:Destroy()
        pcall(function() gui:Destroy() end)
    end

    bindDrag(topBar, function(i)
        local delta = i.Delta
        pcall(function()
            win.Position = UDim2.new(
                0, win.Position.X.Offset + delta.X,
                0, win.Position.Y.Offset + delta.Y
            )
        end)
    end)

    trackConn(UserInput.InputBegan:Connect(function(i, gp)
        if gp then return end
        if i.KeyCode == Enum.KeyCode.RightShift then
            setMin(not minimized)
        end
    end))

    return winObj
end

-- ==================== Окно ====================
local Window = VUI.createWindow({
    title = "BABFT PRO",
    width = 640,
    height = 430,
})

local setStatus = function(text)
    pcall(function() Window:SetStatus(text) end)
end

local notifGui = Window:GetGui()
local function notify(text, dur)
    dur = dur or 4
    task.spawn(function()
        local fr = new("Frame", {
            Size = UDim2.fromOffset(240, 60),
            Position = UDim2.new(1, 260, 0, 10),
            BackgroundColor3 = themeColor("Main"),
        }, notifGui)
        reg(fr, "BackgroundColor3", "Main")
        corner(fr, 8)
        stroke(fr, "Accent", 1)
        local lbl = new("TextLabel", {
            Size = UDim2.new(1, -16, 1, 0),
            Position = UDim2.fromOffset(8, 0),
            BackgroundTransparency = 1,
            Text = text,
            TextColor3 = themeColor("Font"),
            TextSize = 12,
            Font = Enum.Font.Gotham,
            TextWrapped = true,
            TextXAlignment = Enum.TextXAlignment.Left,
        }, fr)
        reg(lbl, "TextColor3", "Font")
        TweenService:Create(fr, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
            Position = UDim2.new(1, -250, 0, 10),
        }):Play()
        task.wait(dur)
        TweenService:Create(fr, TweenInfo.new(0.25), { Position = UDim2.new(1, 260, 0, 10) }):Play()
        task.wait(0.3)
        pcall(function() fr:Destroy() end)
    end)
end

-- ==================== Инструменты построения ====================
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
    setStatus("Постройка: " .. placed .. " блоков (" .. kind .. ")")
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
        setStatus("Достраиваю " .. #missing .. " блоков (" .. pass .. "/2)")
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
            setStatus("Соединяю механизмы гаечным ключом...")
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

local function debugMechanics()
    warn("=== [BABFT PRO] ДЕБАГ МЕХАНИЗМОВ ===")
    local f = ownBlocksFolder()
    if not f then
        warn("[BABFT PRO] нет папки Blocks/" .. player.Name)
        return
    end
    local total, mech = 0, 0
    for _, m in ipairs(f:GetChildren()) do
        if m:IsA("Model") then
            total = total + 1
            if isMechBlock(m) then
                mech = mech + 1
                warn("[BABFT PRO] механизм: " .. m.Name)
            end
        end
    end
    warn("[BABFT PRO] блоков: " .. total .. ", механизмов: " .. mech)
    local tool = findWrenchTool()
    if tool then
        warn("[BABFT PRO] ключ: " .. tool.Name .. " (в character)")
        for _, ch in ipairs(tool:GetChildren()) do
            warn("[BABFT PRO]   ключ содержит: " .. ch.Name .. " [" .. ch.ClassName .. "]")
        end
    else
        warn("[BABFT PRO] гаечный ключ НЕ найден (Backpack + character)")
    end
    local pt = getPropertiesTool()
    if pt then
        for _, ch in ipairs(pt:GetChildren()) do
            warn("[BABFT PRO] отвёртка содержит: " .. ch.Name .. " [" .. ch.ClassName .. "]")
        end
    else
        warn("[BABFT PRO] PropertiesTool не найден")
    end
    warn("=== [BABFT PRO] КОНЕЦ ДЕБАГА ===")
    notify("Дебаг выведен в консоль F9", 4)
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

trackConn(player.Idled:Connect(function()
    pcall(function()
        VirtualUser:CaptureController()
        VirtualUser:ClickButton2(Vector2.new())
    end)
end))

trackConn(player.CharacterAdded:Connect(function()
    task.wait(1)
    applyGod()
    applyStats()
    if State.farm then
        claimGold()
    end
end))

trackConn(RunService.Stepped:Connect(function()
    if State.god then
        applyGod()
    end
    if State.noclip then
        local char = player.Character
        if char then
            for _, p in ipairs(char:GetDescendants()) do
                if p:IsA("BasePart") and p.CanCollide then
                    p.CanCollide = false
                end
            end
        end
    end
end))

trackConn(UserInput.JumpRequest:Connect(function()
    if State.infJump then
        local char = player.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum and hum.Health > 0 then
            pcall(function() hum:ChangeState(Enum.HumanoidStateType.Jumping) end)
        end
    end
end))

-- ==================== ФАРМ (механика Arbix) ====================
-- Зоны: taze292 — статичные платформы на DarknessPart, TP: платформа + 5
-- Сундук: Stefanuk12 — repeat CFrame = Trigger.CFrame until ClockTime ~= 14

local function getStagePart(i)
    local ok, part = pcall(function()
        return workspace.BoatStages.NormalStages["CaveStage" .. i].DarknessPart
    end)
    if ok and part and part:IsA("BasePart") then
        return part
    end
    return nil
end

local function getChestTrigger()
    local ok, trig = pcall(function()
        return workspace.BoatStages.NormalStages.TheEnd.GoldenChest.Trigger
    end)
    if ok and trig then return trig end
    local any = nil
    pcall(function() any = workspace:FindFirstChild("Trigger", true) end)
    if any then return any end
    local chest = nil
    pcall(function() chest = workspace:FindFirstChild("GoldenChest", true) end)
    if chest then
        return chest:FindFirstChild("Trigger") or chest:FindFirstChild("Collider") or chest
    end
    return nil
end

local farmPlats = {}

local function cleanupPlatforms()
    for i = 1, 10 do
        local p = farmPlats[i]
        if p then
            pcall(function() p:Destroy() end)
            farmPlats[i] = nil
        end
    end
    for _, v in ipairs(workspace:GetChildren()) do
        if v.Name == "BABFT_PRO_Plat" then
            pcall(function() v:Destroy() end)
        end
    end
end

local function ensurePlatforms()
    local made = 0
    for i = 1, 10 do
        if not farmPlats[i] or farmPlats[i].Parent == nil then
            local part = getStagePart(i)
            if part then
                local fp = Instance.new("Part")
                fp.Name = "BABFT_PRO_Plat"
                fp.CFrame = CFrame.new(part.Position)
                fp.Size = Vector3.new(10, 1, 10)
                fp.Anchored = true
                fp.CanCollide = true
                fp.Transparency = 1
                fp.Parent = workspace
                farmPlats[i] = fp
            end
        end
        if farmPlats[i] then made = made + 1 end
    end
    return made
end

local function resetCharacter()
    local c = player.Character
    local hum = c and c:FindFirstChildOfClass("Humanoid")
    if hum and hum.Health > 0 then
        pcall(function() hum.Health = 0 end)
    end
end

-- Забор сундука: один в один с рабочими фармами (Stefanuk12 / taze292).
-- TP на Trigger КАЖДЫЙ кадр, пока ClockTime == 14 (прогон активен).
-- Без claimGold внутри цикла, без обнуления скорости, без лимита 25 секунд.
local function takeChest()
    local t0 = os.clock()
    local touched = false
    while State.farm and not State.unloaded and os.clock() - t0 < 90 do
        local c = player.Character
        local h = c and c:FindFirstChild("HumanoidRootPart")
        if not h then break end
        local trig = getChestTrigger()
        if trig then
            pcall(function() h.CFrame = trig.CFrame end)
            if fireTouch then
                pcall(function()
                    fireTouch(h, trig, 0)
                    task.wait()
                    fireTouch(h, trig, 1)
                end)
            else
                task.wait()
            end
            touched = true
        else
            pcall(function() h.CFrame = CFrame.new(CHEST_POS) end)
            task.wait(0.1)
        end
        if Lighting.ClockTime ~= 14 then
            break
        end
    end
    for _ = 1, 3 do
        claimGold()
        task.wait(0.3)
    end
    return touched
end

local function farmCycle()
    if not waitAlive(30) then return false end
    if not State.farm or State.unloaded then return false end

    if State.autoBuild and not State.building then
        setStatus("Автостройка плота...")
        local z = zoneOf(player)
        local c = player.Character
        local h = c and c:FindFirstChild("HumanoidRootPart")
        if z and h then
            pcall(function() h.CFrame = z.CFrame + Vector3.new(0, 15, 0) end)
        end
        task.wait(1)
        buildPreset("Плот 5x5")
        if not State.farm or State.unloaded then return false end
    end

    local nPlats = ensurePlatforms()
    if nPlats == 0 then
        setStatus("Не нашёл зоны (DarknessPart)!")
        notify("Не нашёл зоны: DarknessPart", 4)
        task.wait(3)
        return false
    end

    setStatus("Жду старт прогона...")
    local t0 = os.clock()
    while State.farm and not State.unloaded and Lighting.ClockTime ~= 14 and os.clock() - t0 < 120 do
        task.wait(0.5)
    end
    if not State.farm or State.unloaded then return false end

    for i = 1, 10 do
        if not State.farm or State.unloaded then return false end
        local c = player.Character
        local h = c and c:FindFirstChild("HumanoidRootPart")
        local hum = c and c:FindFirstChildOfClass("Humanoid")
        if not h or (hum and hum.Health <= 0) then
            return false
        end
        local fp = farmPlats[i]
        if fp and fp.Parent then
            pcall(function()
                h.CFrame = fp.CFrame * CFrame.new(0, 5, 0)
            end)
            setStatus("Фарм: зона " .. i .. "/10")
            local tEnd = os.clock() + math.max(State.tpDelay, 0.3)
            while os.clock() < tEnd do
                if not State.farm or State.unloaded then return false end
                task.wait(0.05)
            end
            claimGold()
        end
    end

    setStatus("Фарм: забираю сундук...")
    takeChest()
    setStatus("Сундук забран!")

    if Lighting.ClockTime == 14 then
        task.wait(1)
        resetCharacter()
    end

    task.wait(2)
    local tR = os.clock()
    while os.clock() - tR < 20 do
        if State.unloaded or not State.farm then break end
        local c = player.Character
        local hum = c and c:FindFirstChildOfClass("Humanoid")
        if hum and hum.Health > 0 and c:FindFirstChild("HumanoidRootPart") then
            local z = zoneOf(player)
            if z and (c.HumanoidRootPart.Position - z.Position).Magnitude < 400 then
                break
            end
        end
        task.wait(0.5)
    end
    return true
end

local function farmLoop()
    if State.farming then return end
    State.farming = true
    State.startGold = getRealGold()
    State.runs = 0
    State.farmStart = os.clock()
    while State.farm and not State.unloaded do
        setStatus("Фарм: новый прогон...")
        local ok, res = pcall(farmCycle)
        if not ok then
            setStatus("Ошибка фарма: " .. tostring(res))
            task.wait(2)
        end
        if State.farm and not State.unloaded then
            State.runs = State.runs + 1
            notify("Прогон " .. State.runs .. " готов", 3)
            if State.autoRejoin and getRealGold() >= State.goldTarget then
                notify("Цель по золоту достигнута! Перезахожу...", 5)
                setStatus("Перезахожу на сервер...")
                task.wait(1)
                pcall(function()
                    TeleportSvc:TeleportToPlaceInstance(game.PlaceId, game.JobId, player)
                end)
                task.wait(3)
                player:Kick("BABFT PRO: перезахожу на сервер")
            end
            waitAlive(30)
            task.wait(1)
        end
    end
    cleanupPlatforms()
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

local function tpMyZone()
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
        local sp = workspace:FindFirstChild("SpawnLocation", true)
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

-- ==================== Бонусы ====================
local function codeSend(remote, code)
    if remote:IsA("RemoteEvent") then
        remote:FireServer(code)
    else
        remote:InvokeServer(code)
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
        for _ = 1, 3 do
            local ok = pcall(function() codeSend(remote, "chillthrill709 was here") end)
            if ok then
                sent = true
                break
            end
            task.wait(0.5)
        end
        if sent then
            setStatus("Фейерверк: код отправлен")
            notify("Код на фейерверк отправлен! Проверь инвентарь блоков (Firework)", 6)
        else
            setStatus("Фейерверк: ошибка")
            notify("Не получилось отправить код, попробуй ещё раз", 3)
        end
    end)
end

local BABFT_CODES = {
    { code = "hi", reward = "5 золота" },
    { code = "=D", reward = "5 золота" },
    { code = "=P", reward = "5 золота" },
    { code = "chillthrill709 was here", reward = "Фейерверк" },
    { code = "Squid Army", reward = "22 льда + 22 золота" },
    { code = "Be a big f00t print", reward = "Блоки" },
    { code = "Reindeer", reward = "Блок" },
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
            local ok = pcall(function() codeSend(remote, c.code) end)
            if ok then sent = sent + 1 end
            task.wait(0.8)
        end
        setStatus("Коды: отправлено " .. sent .. "/" .. #BABFT_CODES)
        notify("Коды отправлены: " .. sent .. " из " .. #BABFT_CODES, 6)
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
        TeleportSvc:Teleport(game.PlaceId, player)
    else
        TeleportSvc:TeleportToPlaceInstance(game.PlaceId, game.JobId, player)
    end
end

-- ==================== Вкладки ====================
local TabFarm     = Window:AddTab("Фарм")
local TabCopy     = Window:AddTab("Копирование")
local TabTeleport = Window:AddTab("Телепорты")
local TabPlayer   = Window:AddTab("Игрок")
local TabSettings = Window:AddTab("Настройки")

-- ---------- Фарм ----------
TabFarm:AddSection("Авто фарм (механика Arbix)")
TabFarm:AddParagraph("Телепорт по 10 зонам (DarknessPart) + сундук в конце без подхода к нему. Запусти фарм во время стройки — он сам дождётся старта прогона.")

TabFarm:AddToggle("Авто фарм (телепорт)", false, function(v)
    State.farm = v
    if v then
        if not State.farming then
            task.spawn(farmLoop)
        end
        notify("Авто фарм включён", 3)
    else
        cleanupPlatforms()
        setStatus("Фарм выключен")
    end
end)

TabFarm:AddSlider({
    text = "Задержка на зону (сек)",
    min = 0.5, max = 4, step = 0.1, default = 2.0,
    cb = function(v)
        State.tpDelay = v
    end,
})

TabFarm:AddToggle("Автостройка плота перед прогоном", false, function(v)
    State.autoBuild = v
end)

TabFarm:AddSection("Авто перезахход по золоту")
TabFarm:AddToggle("Перезахход при цели по золоту", false, function(v)
    State.autoRejoin = v
end)

TabFarm:AddSlider({
    text = "Цель по золоту",
    min = 1000, max = 500000, step = 1000, default = 60000,
    cb = function(v)
        State.goldTarget = v
    end,
})

TabFarm:AddSection("Статистика")
local goldLabel = TabFarm:AddLabel("Золото: ...")
local runsLabel = TabFarm:AddLabel("Прогонов: 0")
local hourLabel = TabFarm:AddLabel("Золото/час: ...")

TabFarm:AddSection("Бонусы")
TabFarm:AddButton("Получить фейерверк", getFirework)
TabFarm:AddButton("Активировать все коды (7)", redeemAllCodes)
TabFarm:AddButton("Убрать воду (нет урона)", removeWater)

-- ---------- Копирование ----------
local TEAM_RU = {
    ["BlackTeam"] = "Чёрные", ["Really blueTeam"] = "Синие", ["CamoTeam"] = "Зелёные",
    ["Really redTeam"] = "Красные", ["WhiteTeam"] = "Белые", ["New YellerTeam"] = "Жёлтые",
    ["MagentaTeam"] = "Розовые",
}

local function teamLabel(pl)
    if pl.Team then return pl.Team.Name end
    return TEAM_RU[tostring(pl.TeamColor)] or tostring(pl.TeamColor)
end

TabCopy:AddSection("Игроки на сервере (цвет = команда)")
TabCopy:AddParagraph("Нажми «Копировать» у нужного игрока — постройка скопируется блок-в-блок: позиция, размер, краска, отвёртка (свойства) и гаечный ключ (механизмы).")

local plrHolder = new("Frame", {
    Size = UDim2.new(1, 0, 0, 0),
    AutomaticSize = Enum.AutomaticSize.Y,
    BackgroundTransparency = 1,
}, TabCopy.Page)
plrHolder.LayoutOrder = 100
new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, plrHolder)

local function refreshPlayerList()
    for _, ch in ipairs(plrHolder:GetChildren()) do
        if ch:IsA("Frame") then ch:Destroy() end
    end
    for _, pl in ipairs(Players:GetPlayers()) do
        if pl ~= player then
            local row = new("Frame", {
                Size = UDim2.new(1, 0, 0, 34),
                BackgroundColor3 = themeColor("Main"),
            }, plrHolder)
            corner(row, 8)
            stroke(row, "Outline", 1)

            local dot = new("Frame", {
                Size = UDim2.fromOffset(12, 12),
                Position = UDim2.new(0, 10, 0.5, -6),
                BackgroundColor3 = pl.TeamColor.Color,
            }, row)
            corner(dot, 6)

            local nameLbl = new("TextLabel", {
                Size = UDim2.new(1, -190, 1, 0),
                Position = UDim2.fromOffset(30, 0),
                BackgroundTransparency = 1,
                Text = pl.DisplayName .. " (@" .. pl.Name .. ") — " .. teamLabel(pl),
                TextColor3 = themeColor("Font"),
                TextSize = 12,
                Font = Enum.Font.Gotham,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd,
            }, row)
            reg(nameLbl, "TextColor3", "Font")

            local cntLbl = new("TextLabel", {
                Size = UDim2.fromOffset(60, 34),
                Position = UDim2.new(1, -160, 0, 0),
                BackgroundTransparency = 1,
                Text = countBlocks(pl.Name) .. " бл.",
                TextColor3 = themeColor("FontDim"),
                TextSize = 12,
                Font = Enum.Font.Gotham,
                TextXAlignment = Enum.TextXAlignment.Right,
            }, row)
            reg(cntLbl, "TextColor3", "FontDim")

            local btn = new("TextButton", {
                Size = UDim2.fromOffset(90, 24),
                Position = UDim2.new(1, -98, 0.5, -12),
                BackgroundColor3 = themeColor("Accent"),
                Text = "Копировать",
                TextColor3 = Color3.fromRGB(255, 255, 255),
                TextSize = 11,
                Font = Enum.Font.GothamBold,
            }, row)
            corner(btn, 6)
            btn.MouseButton1Click:Connect(function()
                task.spawn(function() copyPlayerBuild(pl.Name) end)
            end)
        end
    end
end

TabCopy:AddButton("Обновить список игроков", function()
    refreshPlayerList()
    notify("Список обновлён", 2)
end)

TabCopy:AddButton("Скопировать ЛУЧШУЮ постройку", copyBestBuild)
TabCopy:AddButton("Остановить стройку", function()
    State.building = false
    setStatus("Стройка остановлена")
end)

TabCopy:AddSection("Настройки копирования")
TabCopy:AddToggle("Копировать свойства (отвёртка)", true, function(v)
    State.copyProps = v
end)
TabCopy:AddToggle("Соединять механизмы (гаечный ключ)", true, function(v)
    State.copyMech = v
end)
TabCopy:AddToggle("Ставить блоки без анкера", false, function(v)
    State.unanchor = v
end)
TabCopy:AddSlider({
    text = "Задержка между блоками (сек)",
    min = 0.05, max = 1, step = 0.05, default = 0.25,
    cb = function(v)
        State.buildDelay = v
    end,
})
TabCopy:AddSection("Диагностика")
TabCopy:AddButton("Дебаг механизмов (консоль F9)", debugMechanics)

-- ---------- Телепорты ----------
TabTeleport:AddSection("Места")
TabTeleport:AddButton("Телепорт в свою зону", tpMyZone)
TabTeleport:AddButton("Телепорт к сундуку (конец)", function()
    tpToName("Сундук (конец)")
end)
TabTeleport:AddButton("Телепорт на спавн", function()
    tpToName("Спавн")
end)

TabTeleport:AddSection("Зоны команд")
local zoneNames = { "Чёрная зона", "Синяя зона", "Зелёная зона", "Красная зона", "Белая зона", "Жёлтая зона", "Розовая зона" }
TabTeleport:AddDropdown({
    text = "Зона команды",
    options = zoneNames,
    default = zoneNames[1],
    cb = function(v)
        tpToName(v)
    end,
})

-- ---------- Игрок ----------
TabPlayer:AddSection("Персонаж")
TabPlayer:AddToggle("Год мод (бессмертие)", false, function(v)
    State.god = v
    if v then applyGod() end
end)
TabPlayer:AddToggle("Ноклип (сквозь стены)", false, function(v)
    State.noclip = v
end)
TabPlayer:AddToggle("Бесконечный прыжок", false, function(v)
    State.infJump = v
end)
TabPlayer:AddSlider({
    text = "Скорость",
    min = 16, max = 200, step = 1, default = 16,
    cb = function(v)
        State.speed = v
        applyStats()
    end,
})
TabPlayer:AddSlider({
    text = "Сила прыжка",
    min = 50, max = 300, step = 1, default = 50,
    cb = function(v)
        State.jump = v
        applyStats()
    end,
})

-- ---------- Настройки ----------
TabSettings:AddSection("Внешний вид")
TabSettings:AddParagraph("Панель двигается за верхнюю полоску. Кнопка «-» сворачивает окно, RightShift тоже прячет/показывает панель.")

local themeNames = {}
for name in pairs(THEMES) do
    table.insert(themeNames, name)
end
table.sort(themeNames)

TabSettings:AddDropdown({
    text = "Тема панели",
    options = themeNames,
    default = curTheme,
    cb = function(v)
        applyTheme(v)
        notify("Тема: " .. v, 2)
    end,
})

TabSettings:AddSection("Сервер")
TabSettings:AddButton("Перезайти на сервер", rejoinServer)
TabSettings:AddButton("Выгрузить скрипт", function()
    State.unloaded = true
    State.farm = false
    State.building = false
    cleanupPlatforms()
    for _, c in ipairs(State.conns) do
        pcall(function() c:Disconnect() end)
    end
    State.conns = {}
    pcall(function() Window:Destroy() end)
    getgenv().BABFT_PRO_LOADED = nil
    warn("[BABFT PRO] выгружен")
end)

-- ==================== Фоновые циклы ====================
task.spawn(function()
    while not State.unloaded do
        pcall(function()
            goldLabel:Set("Золото: " .. getRealGold())
            runsLabel:Set("Прогонов: " .. State.runs)
            local dt = os.clock() - State.farmStart
            if State.farm and dt > 10 then
                local earned = getRealGold() - State.startGold
                hourLabel:Set("Золото/час: " .. math.floor(earned / (dt / 3600)))
            else
                hourLabel:Set("Золото/час: -")
            end
        end)
        task.wait(1)
    end
end)

task.spawn(function()
    while not State.unloaded do
        pcall(refreshPlayerList)
        task.wait(10)
    end
end)

markSeen()
refreshPlayerList()
applyTheme("Серая")
notify("BABFT PRO загружен! RightShift — скрыть панель", 6)
setStatus("Готов к работе")
warn("[BABFT PRO] загружен " .. os.date("%H:%M:%S"))