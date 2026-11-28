-- dang van an - Horizontal Tabbed UI (VI / EN)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local VirtualInputManager = game:GetService("VirtualInputManager")

local LocalPlayer = Players.LocalPlayer

local Config = {
    Language = "VI", -- "VI" | "EN"
    MenuTitle = "dang van an",
    Toggles = {
        AutoFarm = false,
        AutoConvertOnFull = true,
        AutoBoss = false,
        AutoQuest = false,
        AutoBuyItems = false,
        AutoBuyEggs = false,
    },
    Settings = {
        SelectedField = "Sunflower Field", -- CHUA XAC NHAN
        SelectedBoss = "King Beetle",      -- CHUA XAC NHAN
        SelectedItems = {},
        SelectedEggs = {},
        BagFullThreshold = 0.95,
        LoopDelay = 0.35,
        MoveSpeed = 65,
    },
    -- CHUA XAC NHAN: Dien remote/path tu script goc hoac RemoteSpy/Explorer
    Remotes = {
        ConvertHoney = nil,
        AcceptQuest = nil,
        CompleteQuest = nil,
        BuyItem = nil,
        BuyEgg = nil,
    },
    Paths = {
        FieldsFolder = nil,
        MonstersFolder = nil,
        NPCsFolder = nil,
    },
}

local Locale = {
    VI = {
        TabFarm = "Farm & Túi",
        TabCombatQuest = "Boss & Quest",
        TabShop = "Mua Đồ & Trứng",
        TabConfig = "Cài Đặt",
        LangBtn = "VI / EN",
        Hide = "Ẩn",
        Show = "dang van an",
        AutoFarm = "Tự động farm cày",
        AutoConvert = "Tự động xả túi khi đầy",
        AutoBoss = "Tự động farm Boss",
        AutoQuest = "Tự động nhận, làm & trả quest",
        AutoBuyItems = "Tự động mua đồ khi đủ tiền",
        AutoBuyEggs = "Tự động mua trứng ong khi đủ tiền",
        FieldLabel = "Tên bãi farm:",
        BossLabel = "Tên boss mục tiêu:",
        ItemsLabel = "Món đồ muốn mua (cách nhau dấu phẩy):",
        EggsLabel = "Trứng ong muốn mua (cách nhau dấu phẩy):",
        Status = "Trạng thái: ",
        Idle = "Đang chờ",
        Farming = "Đang farm: ",
        Converting = "Túi đầy -> Đang chuyển mật",
        FightingBoss = "Đang đánh boss: ",
        HandlingQuest = "Đang làm/trả nhiệm vụ",
        Buying = "Đang kiểm tra tiền & mua",
        StopAll = "Tắt tất cả",
    },
    EN = {
        TabFarm = "Farm & Bag",
        TabCombatQuest = "Boss & Quest",
        TabShop = "Items & Eggs",
        TabConfig = "Settings",
        LangBtn = "EN / VI",
        Hide = "Hide",
        Show = "dang van an",
        AutoFarm = "Auto Farm Pollen",
        AutoConvert = "Auto Convert On Full",
        AutoBoss = "Auto Farm Boss",
        AutoQuest = "Auto Accept, Farm & Turn In",
        AutoBuyItems = "Auto Buy Items When Affordable",
        AutoBuyEggs = "Auto Buy Bee Eggs When Affordable",
        FieldLabel = "Target Field:",
        BossLabel = "Target Boss:",
        ItemsLabel = "Items to buy (comma-separated):",
        EggsLabel = "Bee eggs to buy (comma-separated):",
        Status = "Status: ",
        Idle = "Idle",
        Farming = "Farming: ",
        Converting = "Bag full -> Converting",
        FightingBoss = "Fighting boss: ",
        HandlingQuest = "Handling quest",
        Buying = "Checking balance & buying",
        StopAll = "Stop All",
    },
}

local function T(key)
    local d = Locale[Config.Language] or Locale.VI
    return d[key] or key
end

local function parseNumberText(txt)
    local cleaned = tostring(txt or ""):gsub("[^%d%.]", "")
    return tonumber(cleaned)
end

-- Doc suc chua tui tu stat neu co, hoac doc truc tiep label dang hien "Bui X/Y" tren PlayerGui
local function getBagStatus()
    local stats = LocalPlayer:FindFirstChild("CoreStats") or LocalPlayer:FindFirstChild("leaderstats")
    local pollenVal = stats and (stats:FindFirstChild("Pollen") or stats:FindFirstChild("Bag"))
    local capVal = stats and (stats:FindFirstChild("Capacity") or stats:FindFirstChild("MaxBag"))
    if pollenVal and capVal and typeof(pollenVal.Value) == "number" and typeof(capVal.Value) == "number" and capVal.Value > 0 then
        local ratio = pollenVal.Value / capVal.Value
        return ratio, ratio >= Config.Settings.BagFullThreshold
    end

    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    if pg then
        for _, obj in ipairs(pg:GetDescendants()) do
            if obj:IsA("TextLabel") and typeof(obj.Text) == "string" then
                local curStr, maxStr = obj.Text:match("([%d,%.]+)%s*/%s*([%d,%.]+)")
                local curN = parseNumberText(curStr)
                local maxN = parseNumberText(maxStr)
                if curN and maxN and maxN > 0 and maxN >= 100 then
                    local ratio = curN / maxN
                    return ratio, ratio >= Config.Settings.BagFullThreshold
                end
            end
        end
    end
    return 0, false
end

local function getHRP()
    local c = LocalPlayer.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end

local function getHumanoid()
    local c = LocalPlayer.Character
    return c and c:FindFirstChildOfClass("Humanoid")
end

local function moveToCFrame(cf)
    local hrp = getHRP()
    local hum = getHumanoid()
    if not hrp or not hum or hum.Health <= 0 then
        return false
    end
    local dist = (hrp.Position - cf.Position).Magnitude
    if dist < 4 then
        return true
    end
    local dur = math.clamp(dist / math.max(Config.Settings.MoveSpeed, 16), 0.05, 2.2)
    local tw = TweenService:Create(hrp, TweenInfo.new(dur, Enum.EasingStyle.Linear), { CFrame = cf + Vector3.new(0, 3, 0) })
    tw:Play()
    tw.Completed:Wait()
    return true
end

local function pulseTool()
    local c = LocalPlayer.Character
    local tool = c and c:FindFirstChildOfClass("Tool")
    if tool and typeof(tool.Activate) == "function" then
        pcall(function() tool:Activate() end)
        return
    end
    pcall(function()
        VirtualInputManager:SendMouseButtonEvent(0, 0, 0, true, game, 0)
        task.wait(0.04)
        VirtualInputManager:SendMouseButtonEvent(0, 0, 0, false, game, 0)
    end)
end

local function safeRemote(rem, ...)
    if not rem then return false end
    if rem:IsA("RemoteEvent") then
        return pcall(function(...) rem:FireServer(...) end, ...)
    elseif rem:IsA("RemoteFunction") then
        return pcall(function(...) rem:InvokeServer(...) end, ...)
    end
    return false
end

local StatusText = T("Idle")
local function setStatus(m) StatusText = m end

local function stepConvert()
    setStatus(T("Converting"))
    if Config.Remotes.ConvertHoney then
        safeRemote(Config.Remotes.ConvertHoney)
    end
    local hive = workspace:FindFirstChild("Hive") or LocalPlayer:FindFirstChild("SpawnLocation")
    if hive and hive:IsA("BasePart") then
        moveToCFrame(hive.CFrame)
    end
    task.wait(0.5)
end

local function stepFarm()
    local _, isFull = getBagStatus()
    if Config.Toggles.AutoConvertOnFull and isFull then
        stepConvert()
        return
    end
    setStatus(T("Farming") .. tostring(Config.Settings.SelectedField))
    local folder = Config.Paths.FieldsFolder
    local field = folder and folder:FindFirstChild(Config.Settings.SelectedField)
    if field and field:IsA("BasePart") then
        moveToCFrame(field.CFrame)
    elseif field and field.PrimaryPart then
        moveToCFrame(field.PrimaryPart.CFrame)
    end
    pulseTool()
end

local function stepBoss()
    setStatus(T("FightingBoss") .. tostring(Config.Settings.SelectedBoss))
    local folder = Config.Paths.MonstersFolder
    local boss = folder and folder:FindFirstChild(Config.Settings.SelectedBoss, true)
    if not boss then return end
    local part = boss:IsA("BasePart") and boss or (boss:IsA("Model") and (boss.PrimaryPart or boss:FindFirstChildWhichIsA("BasePart")))
    if part then
        moveToCFrame(part.CFrame * CFrame.new(0, 0, 6))
        pulseTool()
    end
end

local function stepQuest()
    setStatus(T("HandlingQuest"))
    if Config.Remotes.AcceptQuest then safeRemote(Config.Remotes.AcceptQuest) end
    if not Config.Toggles.AutoFarm then stepFarm() end
    if Config.Remotes.CompleteQuest then safeRemote(Config.Remotes.CompleteQuest) end
end

local function parseCsv(raw)
    local res = {}
    for item in string.gmatch(tostring(raw or ""), "[^,]+") do
        local s = item:match("^%s*(.-)%s*$")
        if s ~= "" then table.insert(res, s) end
    end
    return res
end

local function stepBuy(list, rem)
    if #list == 0 or not rem then return end
    setStatus(T("Buying"))
    for _, name in ipairs(list) do
        safeRemote(rem, name)
        task.wait(0.2)
    end
end

local busy = false
task.spawn(function()
    while true do
        local active = Config.Toggles.AutoFarm or Config.Toggles.AutoBoss or Config.Toggles.AutoQuest
            or Config.Toggles.AutoBuyItems or Config.Toggles.AutoBuyEggs
        if active and not busy then
            busy = true
            local ok, err = pcall(function()
                if Config.Toggles.AutoFarm then stepFarm() end
                if Config.Toggles.AutoBoss then stepBoss() end
                if Config.Toggles.AutoQuest then stepQuest() end
                if Config.Toggles.AutoBuyItems then stepBuy(Config.Settings.SelectedItems, Config.Remotes.BuyItem) end
                if Config.Toggles.AutoBuyEggs then stepBuy(Config.Settings.SelectedEggs, Config.Remotes.BuyEgg) end
            end)
            if not ok then setStatus("Err: " .. tostring(err)) end
            busy = false
        elseif not active then
            setStatus(T("Idle"))
        end
        task.wait(Config.Settings.LoopDelay)
    end
end)

local function buildHorizontalTabbedUI()
    local pg = LocalPlayer:WaitForChild("PlayerGui")
    local old = pg:FindFirstChild("DangVanAnHorizontalUI")
    if old then old:Destroy() end

    local gui = Instance.new("ScreenGui")
    gui.Name = "DangVanAnHorizontalUI"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.Parent = pg

    -- Nut mo lai gon tren goc tren trai, khong de len thanh hotbar duoi
    local openBtn = Instance.new("TextButton")
    openBtn.Size = UDim2.fromOffset(112, 28)
    openBtn.Position = UDim2.fromOffset(120, 44)
    openBtn.BackgroundColor3 = Color3.fromRGB(24, 28, 36)
    openBtn.TextColor3 = Color3.fromRGB(255, 208, 72)
    openBtn.Font = Enum.Font.GothamBold
    openBtn.TextSize = 12
    openBtn.Text = Config.MenuTitle
    openBtn.Visible = false
    openBtn.Parent = gui
    Instance.new("UICorner", openBtn).CornerRadius = UDim.new(0, 6)

    -- Khung ngang gon de chừa chỗ cho hotbar duoi cung
    local main = Instance.new("Frame")
    main.Size = UDim2.fromOffset(520, 235)
    main.Position = UDim2.fromOffset(145, 42)
    main.BackgroundColor3 = Color3.fromRGB(18, 21, 28)
    main.BorderSizePixel = 0
    main.Active = true
    main.Draggable = true
    main.Parent = gui
    Instance.new("UICorner", main).CornerRadius = UDim.new(0, 8)

    local topBar = Instance.new("Frame")
    topBar.Size = UDim2.new(1, 0, 0, 32)
    topBar.BackgroundColor3 = Color3.fromRGB(27, 32, 42)
    topBar.BorderSizePixel = 0
    topBar.Parent = main
    Instance.new("UICorner", topBar).CornerRadius = UDim.new(0, 8)

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(0, 140, 1, 0)
    title.Position = UDim2.fromOffset(10, 0)
    title.BackgroundTransparency = 1
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Font = Enum.Font.GothamBold
    title.TextSize = 14
    title.TextColor3 = Color3.fromRGB(255, 208, 72)
    title.Text = Config.MenuTitle
    title.Parent = topBar

    local statusLbl = Instance.new("TextLabel")
    statusLbl.Size = UDim2.new(1, -260, 1, 0)
    statusLbl.Position = UDim2.fromOffset(145, 0)
    statusLbl.BackgroundTransparency = 1
    statusLbl.TextXAlignment = Enum.TextXAlignment.Left
    statusLbl.Font = Enum.Font.Gotham
    statusLbl.TextSize = 11
    statusLbl.TextColor3 = Color3.fromRGB(150, 225, 175)
    statusLbl.Parent = topBar

    local langBtn = Instance.new("TextButton")
    langBtn.Size = UDim2.fromOffset(58, 22)
    langBtn.Position = UDim2.new(1, -106, 0.5, -11)
    langBtn.BackgroundColor3 = Color3.fromRGB(45, 54, 72)
    langBtn.TextColor3 = Color3.fromRGB(240, 245, 255)
    langBtn.Font = Enum.Font.GothamBold
    langBtn.TextSize = 11
    langBtn.Parent = topBar
    Instance.new("UICorner", langBtn).CornerRadius = UDim.new(0, 5)

    local hideBtn = Instance.new("TextButton")
    hideBtn.Size = UDim2.fromOffset(40, 22)
    hideBtn.Position = UDim2.new(1, -44, 0.5, -11)
    hideBtn.BackgroundColor3 = Color3.fromRGB(70, 76, 92)
    hideBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    hideBtn.Font = Enum.Font.GothamBold
    hideBtn.TextSize = 11
    hideBtn.Parent = topBar
    Instance.new("UICorner", hideBtn).CornerRadius = UDim.new(0, 5)

    -- Thanh thu muc ngang (tabs)
    local tabBar = Instance.new("Frame")
    tabBar.Size = UDim2.new(1, -16, 0, 28)
    tabBar.Position = UDim2.fromOffset(8, 36)
    tabBar.BackgroundTransparency = 1
    tabBar.Parent = main

    local tabLayout = Instance.new("UIListLayout")
    tabLayout.FillDirection = Enum.FillDirection.Horizontal
    tabLayout.Padding = UDim.new(0, 6)
    tabLayout.Parent = tabBar

    local pages = {}
    local tabButtons = {}
    local activeTab = "Farm"

    local function createPage(name)
        local p = Instance.new("ScrollingFrame")
        p.Name = name
        p.Size = UDim2.new(1, -16, 1, -72)
        p.Position = UDim2.fromOffset(8, 68)
        p.BackgroundTransparency = 1
        p.ScrollBarThickness = 3
        p.CanvasSize = UDim2.fromOffset(0, 170)
        p.Visible = (name == activeTab)
        p.Parent = main

        local l = Instance.new("UIListLayout")
        l.Padding = UDim.new(0, 6)
        l.Parent = p
        pages[name] = p
        return p
    end

    local function selectTab(name)
        activeTab = name
        for k, p in pairs(pages) do
            p.Visible = (k == name)
        end
        for k, b in pairs(tabButtons) do
            b.BackgroundColor3 = (k == name) and Color3.fromRGB(48, 128, 92) or Color3.fromRGB(32, 37, 48)
        end
    end

    local tabDefs = {
        { id = "Farm", key = "TabFarm" },
        { id = "CombatQuest", key = "TabCombatQuest" },
        { id = "Shop", key = "TabShop" },
        { id = "Config", key = "TabConfig" },
    }

    local refreshers = {}

    for _, td in ipairs(tabDefs) do
        createPage(td.id)
        local tb = Instance.new("TextButton")
        tb.Size = UDim2.fromOffset(121, 26)
        tb.Font = Enum.Font.GothamBold
        tb.TextSize = 11
        tb.TextColor3 = Color3.fromRGB(240, 244, 250)
        tb.Parent = tabBar
        Instance.new("UICorner", tb).CornerRadius = UDim.new(0, 5)
        tb.MouseButton1Click:Connect(function() selectTab(td.id) end)
        tabButtons[td.id] = tb
        table.insert(refreshers, function() tb.Text = T(td.key) end)
    end

    local function addToggle(page, key, lKey)
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(1, -4, 0, 28)
        b.Font = Enum.Font.GothamSemibold
        b.TextSize = 12
        b.TextColor3 = Color3.fromRGB(255, 255, 255)
        b.Parent = page
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 5)
        local function upd()
            local on = Config.Toggles[key]
            b.BackgroundColor3 = on and Color3.fromRGB(44, 132, 84) or Color3.fromRGB(36, 41, 52)
            b.Text = (on and "[ON] " or "[OFF] ") .. T(lKey)
        end
        b.MouseButton1Click:Connect(function()
            Config.Toggles[key] = not Config.Toggles[key]
            upd()
        end)
        table.insert(refreshers, upd)
        upd()
    end

    local function addInput(page, lKey, initVal, cb)
        local row = Instance.new("Frame")
        row.Size = UDim2.new(1, -4, 0, 42)
        row.BackgroundColor3 = Color3.fromRGB(28, 32, 41)
        row.Parent = page
        Instance.new("UICorner", row).CornerRadius = UDim.new(0, 5)

        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, -10, 0, 15)
        lbl.Position = UDim2.fromOffset(6, 2)
        lbl.BackgroundTransparency = 1
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.Font = Enum.Font.Gotham
        lbl.TextSize = 10
        lbl.TextColor3 = Color3.fromRGB(185, 195, 212)
        lbl.Parent = row

        local box = Instance.new("TextBox")
        box.Size = UDim2.new(1, -10, 0, 20)
        box.Position = UDim2.fromOffset(6, 18)
        box.BackgroundColor3 = Color3.fromRGB(18, 21, 27)
        box.TextColor3 = Color3.fromRGB(255, 255, 255)
        box.Font = Enum.Font.Gotham
        box.TextSize = 11
        box.ClearTextOnFocus = false
        box.Text = initVal
        box.Parent = row
        Instance.new("UICorner", box).CornerRadius = UDim.new(0, 4)
        box.FocusLost:Connect(function() cb(box.Text) end)
        table.insert(refreshers, function() lbl.Text = T(lKey) end)
        lbl.Text = T(lKey)
    end

    -- Thu muc 1: Farm & Tui
    addToggle(pages.Farm, "AutoFarm", "AutoFarm")
    addToggle(pages.Farm, "AutoConvertOnFull", "AutoConvert")
    addInput(pages.Farm, "FieldLabel", Config.Settings.SelectedField, function(t) Config.Settings.SelectedField = t end)

    -- Thu muc 2: Boss & Quest
    addToggle(pages.CombatQuest, "AutoBoss", "AutoBoss")
    addToggle(pages.CombatQuest, "AutoQuest", "AutoQuest")
    addInput(pages.CombatQuest, "BossLabel", Config.Settings.SelectedBoss, function(t) Config.Settings.SelectedBoss = t end)

    -- Thu muc 3: Mua Do & Trung
    addToggle(pages.Shop, "AutoBuyItems", "AutoBuyItems")
    addInput(pages.Shop, "ItemsLabel", "", function(t) Config.Settings.SelectedItems = parseCsv(t) end)
    addToggle(pages.Shop, "AutoBuyEggs", "AutoBuyEggs")
    addInput(pages.Shop, "EggsLabel", "", function(t) Config.Settings.SelectedEggs = parseCsv(t) end)

    -- Thu muc 4: Cai Dat & Tat Tat Ca
    local stopBtn = Instance.new("TextButton")
    stopBtn.Size = UDim2.new(1, -4, 0, 30)
    stopBtn.BackgroundColor3 = Color3.fromRGB(155, 48, 56)
    stopBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    stopBtn.Font = Enum.Font.GothamBold
    stopBtn.TextSize = 12
    stopBtn.Parent = pages.Config
    Instance.new("UICorner", stopBtn).CornerRadius = UDim.new(0, 5)
    stopBtn.MouseButton1Click:Connect(function()
        for k in pairs(Config.Toggles) do Config.Toggles[k] = false end
        for _, fn in ipairs(refreshers) do fn() end
    end)
    table.insert(refreshers, function() stopBtn.Text = T("StopAll") end)

    local function refreshUI()
        langBtn.Text = T("LangBtn")
        hideBtn.Text = T("Hide")
        openBtn.Text = T("Show")
        for _, fn in ipairs(refreshers) do fn() end
    end

    hideBtn.MouseButton1Click:Connect(function()
        main.Visible = false
        openBtn.Visible = true
    end)
    openBtn.MouseButton1Click:Connect(function()
        main.Visible = true
        openBtn.Visible = false
    end)
    langBtn.MouseButton1Click:Connect(function()
        Config.Language = (Config.Language == "VI") and "EN" or "VI"
        refreshUI()
    end)

    selectTab(activeTab)
    refreshUI()

    RunService.RenderStepped:Connect(function()
        if gui.Parent then
            statusLbl.Text = T("Status") .. StatusText
        end
    end)
end

buildHorizontalTabbedUI()
