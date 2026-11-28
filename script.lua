-- dang van an - Bee Swarm Simulator Script (Luau)
-- Ho tro: TIENG VIET / ENGLISH | Co nut thu gon/mo menu | Guard chong loop treo

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local VirtualInputManager = game:GetService("VirtualInputManager")

local LocalPlayer = Players.LocalPlayer

-- ============================================================================
-- 1. CAU HINH CHINH (CHINH SUA CAC GIA TRI PHU THUOC BAN GAME O DAY)
-- ============================================================================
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
        SelectedField = "Sunflower Field", -- CHUA XAC NHAN: ten field tren build thuc te
        SelectedBoss = "King Beetle",      -- CHUA XAC NHAN: ten boss tren build thuc te
        SelectedItems = {},                -- Danh sach item muon mua khi du tien
        SelectedEggs = {},                 -- Danh sach trung ong muon mua khi du tien
        BagFullThreshold = 0.95,           -- 95% suc chua tui
        LoopDelay = 0.35,
        MoveSpeed = 65,
    },

    -- CHUA XAC NHAN: Gan Remote sau khi bat RemoteSpy va thao tac thu cong 1 lan
    Remotes = {
        ConvertHoney = nil,
        AcceptQuest = nil,
        CompleteQuest = nil,
        BuyItem = nil,
        BuyEgg = nil,
    },

    -- CHUA XAC NHAN: Gan Path trong workspace sau khi soi Explorer / Dex
    Paths = {
        FieldsFolder = nil,
        MonstersFolder = nil,
        NPCsFolder = nil,
    },
}

-- ============================================================================
-- 2. TU DIEN SONG NGU (TIENG VIET / ENGLISH)
-- ============================================================================
local Locale = {
    VI = {
        Title = "dang van an",
        LangBtn = "VI / EN",
        ToggleHide = "Thu gọn",
        ToggleShow = "Mở menu",
        AutoFarm = "Tự động farm cày",
        AutoConvert = "Tự động xả túi khi đầy",
        AutoBoss = "Tự động farm Boss",
        AutoQuest = "Tự động nhận, làm & trả nhiệm vụ",
        AutoBuyItems = "Tự động mua đồ đã chọn khi đủ tiền",
        AutoBuyEggs = "Tự động mua trứng ong khi đủ tiền",
        FieldLabel = "Bãi farm (nhập tên bãi):",
        BossLabel = "Boss mục tiêu (nhập tên boss):",
        ItemsLabel = "Món đồ muốn mua (cách nhau dấu phẩy):",
        EggsLabel = "Trứng ong muốn mua (cách nhau dấu phẩy):",
        StatusPrefix = "Trạng thái: ",
        Idle = "Đang chờ bật tính năng",
        Farming = "Đang farm tại: ",
        Converting = "Túi đầy -> Đang chuyển mật / thu hoạch",
        FightingBoss = "Đang đánh Boss: ",
        HandlingQuest = "Đang xử lý nhiệm vụ",
        Buying = "Đang kiểm tra tiền & tự động mua",
        StopAll = "Tắt tất cả",
    },
    EN = {
        Title = "dang van an",
        LangBtn = "EN / VI",
        ToggleHide = "Minimize",
        ToggleShow = "Open Menu",
        AutoFarm = "Auto Farm Pollen",
        AutoConvert = "Auto Convert When Bag Full",
        AutoBoss = "Auto Farm Boss",
        AutoQuest = "Auto Accept, Farm & Turn In Quests",
        AutoBuyItems = "Auto Buy Selected Items When Affordable",
        AutoBuyEggs = "Auto Buy Selected Bee Eggs When Affordable",
        FieldLabel = "Target Field (enter field name):",
        BossLabel = "Target Boss (enter boss name):",
        ItemsLabel = "Items to buy (comma-separated):",
        EggsLabel = "Bee eggs to buy (comma-separated):",
        StatusPrefix = "Status: ",
        Idle = "Idle",
        Farming = "Farming field: ",
        Converting = "Bag full -> Converting honey",
        FightingBoss = "Engaging boss: ",
        HandlingQuest = "Processing quests",
        Buying = "Checking balance & auto-buying",
        StopAll = "Stop All",
    },
}

local function T(key)
    local dict = Locale[Config.Language] or Locale.VI
    return dict[key] or key
end

-- ============================================================================
-- 3. HAM HO TRO NHAN VAT, TUI DO, TIEN TE VA DIEU HUONG
-- ============================================================================
local function getCharacter()
    return LocalPlayer.Character
end

local function getHRP()
    local char = getCharacter()
    return char and char:FindFirstChild("HumanoidRootPart")
end

local function getHumanoid()
    local char = getCharacter()
    return char and char:FindFirstChildOfClass("Humanoid")
end

-- CHUA XAC NHAN: Xac minh ten stat Pollen / Capacity tren build game dang chay
local function getBagStatus()
    local stats = LocalPlayer:FindFirstChild("CoreStats") or LocalPlayer:FindFirstChild("leaderstats")
    local pollenVal = stats and (stats:FindFirstChild("Pollen") or stats:FindFirstChild("Bag"))
    local capVal = stats and (stats:FindFirstChild("Capacity") or stats:FindFirstChild("MaxBag"))

    if pollenVal and capVal and typeof(pollenVal.Value) == "number" and typeof(capVal.Value) == "number" and capVal.Value > 0 then
        local ratio = pollenVal.Value / capVal.Value
        return ratio, ratio >= Config.Settings.BagFullThreshold
    end

    return 0, false
end

-- CHUA XAC NHAN: Xac minh ten stat tien te tren build game dang chay
local function getCurrencyAmount(currencyName)
    local stats = LocalPlayer:FindFirstChild("CoreStats") or LocalPlayer:FindFirstChild("leaderstats")
    if not stats then
        return nil
    end
    if currencyName and stats:FindFirstChild(currencyName) then
        local v = stats[currencyName]
        if typeof(v.Value) == "number" then
            return v.Value
        end
    end
    for _, child in ipairs(stats:GetChildren()) do
        if child:IsA("ValueBase") and typeof(child.Value) == "number" then
            return child.Value
        end
    end
    return nil
end

local function moveToCFrame(targetCFrame)
    local hrp = getHRP()
    local hum = getHumanoid()
    if not hrp or not hum or hum.Health <= 0 then
        return false
    end

    local dist = (hrp.Position - targetCFrame.Position).Magnitude
    if dist < 4 then
        return true
    end

    local duration = math.clamp(dist / math.max(Config.Settings.MoveSpeed, 16), 0.05, 2.5)
    local tween = TweenService:Create(hrp, TweenInfo.new(duration, Enum.EasingStyle.Linear), {
        CFrame = targetCFrame + Vector3.new(0, 3, 0),
    })
    tween:Play()
    tween.Completed:Wait()
    return true
end

local function pulseToolCollection()
    local char = getCharacter()
    if char then
        local tool = char:FindFirstChildOfClass("Tool")
        if tool and typeof(tool.Activate) == "function" then
            pcall(function()
                tool:Activate()
            end)
            return
        end
    end
    pcall(function()
        VirtualInputManager:SendMouseButtonEvent(0, 0, 0, true, game, 0)
        task.wait(0.04)
        VirtualInputManager:SendMouseButtonEvent(0, 0, 0, false, game, 0)
    end)
end

local function safeFireOrInvoke(remoteObj, ...)
    if not remoteObj then
        return false, "NIL_REMOTE"
    end
    if remoteObj:IsA("RemoteEvent") then
        local ok, err = pcall(function(...)
            remoteObj:FireServer(...)
        end, ...)
        return ok, err
    elseif remoteObj:IsA("RemoteFunction") then
        local ok, res = pcall(function(...)
            return remoteObj:InvokeServer(...)
        end, ...)
        return ok, res
    end
    return false, "INVALID_REMOTE_TYPE"
end

-- ============================================================================
-- 4. CAC BUOC XU LY NGHIEP VU
-- ============================================================================
local StatusText = T("Idle")
local function setStatus(msg)
    StatusText = msg
end

local function stepAutoConvert()
    setStatus(T("Converting"))
    if Config.Remotes.ConvertHoney then
        safeFireOrInvoke(Config.Remotes.ConvertHoney)
    end
    local spawnPos = LocalPlayer:FindFirstChild("SpawnLocation") or workspace:FindFirstChild("Hive")
    if spawnPos and spawnPos:IsA("BasePart") then
        moveToCFrame(spawnPos.CFrame)
    end
    task.wait(0.6)
end

local function stepAutoFarm()
    local _, isFull = getBagStatus()
    if Config.Toggles.AutoConvertOnFull and isFull then
        stepAutoConvert()
        return
    end

    setStatus(T("Farming") .. tostring(Config.Settings.SelectedField))
    local fieldsFolder = Config.Paths.FieldsFolder
    local targetField = fieldsFolder and fieldsFolder:FindFirstChild(Config.Settings.SelectedField)

    if targetField and targetField:IsA("BasePart") then
        moveToCFrame(targetField.CFrame)
    elseif targetField and targetField.PrimaryPart then
        moveToCFrame(targetField.PrimaryPart.CFrame)
    end

    pulseToolCollection()
end

local function stepAutoBoss()
    setStatus(T("FightingBoss") .. tostring(Config.Settings.SelectedBoss))
    local monstersFolder = Config.Paths.MonstersFolder
    local bossObj = monstersFolder and monstersFolder:FindFirstChild(Config.Settings.SelectedBoss, true)
    if not bossObj then
        return
    end

    local bossPart = bossObj:IsA("BasePart") and bossObj or (bossObj:IsA("Model") and (bossObj.PrimaryPart or bossObj:FindFirstChildWhichIsA("BasePart")))
    if bossPart then
        moveToCFrame(bossPart.CFrame * CFrame.new(0, 0, 6))
        pulseToolCollection()
    end
end

local function stepAutoQuest()
    setStatus(T("HandlingQuest"))
    if Config.Remotes.AcceptQuest then
        safeFireOrInvoke(Config.Remotes.AcceptQuest)
    end
    if not Config.Toggles.AutoFarm then
        stepAutoFarm()
    end
    if Config.Remotes.CompleteQuest then
        safeFireOrInvoke(Config.Remotes.CompleteQuest)
    end
end

local function parseCsvList(rawText)
    local out = {}
    for token in string.gmatch(tostring(rawText or ""), "[^,]+") do
        local cleaned = token:match("^%s*(.-)%s*$")
        if cleaned ~= "" then
            table.insert(out, cleaned)
        end
    end
    return out
end

local function stepAutoBuyList(listTable, remoteObj)
    if #listTable == 0 then
        return
    end
    local balance = getCurrencyAmount()
    if not remoteObj or balance == nil or balance <= 0 then
        return
    end

    setStatus(T("Buying"))
    for _, itemName in ipairs(listTable) do
        safeFireOrInvoke(remoteObj, itemName)
        task.wait(0.2)
    end
end

-- ============================================================================
-- 5. VONG LAP DIEU PHOI
-- ============================================================================
local isRunningLoop = false

task.spawn(function()
    while true do
        local anyEnabled = Config.Toggles.AutoFarm
            or Config.Toggles.AutoBoss
            or Config.Toggles.AutoQuest
            or Config.Toggles.AutoBuyItems
            or Config.Toggles.AutoBuyEggs

        if anyEnabled and not isRunningLoop then
            isRunningLoop = true
            local ok, err = pcall(function()
                if Config.Toggles.AutoFarm then
                    stepAutoFarm()
                end
                if Config.Toggles.AutoBoss then
                    stepAutoBoss()
                end
                if Config.Toggles.AutoQuest then
                    stepAutoQuest()
                end
                if Config.Toggles.AutoBuyItems then
                    stepAutoBuyList(Config.Settings.SelectedItems, Config.Remotes.BuyItem)
                end
                if Config.Toggles.AutoBuyEggs then
                    stepAutoBuyList(Config.Settings.SelectedEggs, Config.Remotes.BuyEgg)
                end
            end)
            if not ok then
                setStatus("Error: " .. tostring(err))
            end
            isRunningLoop = false
        elseif not anyEnabled then
            setStatus(T("Idle"))
        end

        task.wait(Config.Settings.LoopDelay)
    end
end)

-- ============================================================================
-- 6. GIAO DIEN MENU "dang van an"
-- ============================================================================
local function buildMenu()
    local playerGui = LocalPlayer:WaitForChild("PlayerGui")
    local existing = playerGui:FindFirstChild("DangVanAnMenu")
    if existing then
        existing:Destroy()
    end

    local gui = Instance.new("ScreenGui")
    gui.Name = "DangVanAnMenu"
    gui.ResetOnSpawn = false
    gui.Parent = playerGui

    local reopenBtn = Instance.new("TextButton")
    reopenBtn.Name = "ReopenButton"
    reopenBtn.Size = UDim2.fromOffset(110, 32)
    reopenBtn.Position = UDim2.fromOffset(30, 42)
    reopenBtn.BackgroundColor3 = Color3.fromRGB(32, 36, 46)
    reopenBtn.TextColor3 = Color3.fromRGB(255, 214, 90)
    reopenBtn.Font = Enum.Font.GothamBold
    reopenBtn.TextSize = 12
    reopenBtn.Visible = false
    reopenBtn.Parent = gui
    Instance.new("UICorner", reopenBtn).CornerRadius = UDim.new(0, 6)

    local frame = Instance.new("Frame")
    frame.Name = "MainFrame"
    frame.Size = UDim2.fromOffset(390, 470)
    frame.Position = UDim2.fromOffset(30, 80)
    frame.BackgroundColor3 = Color3.fromRGB(22, 24, 30)
    frame.BorderSizePixel = 0
    frame.Active = true
    frame.Draggable = true
    frame.Parent = gui
    Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 10)

    local titleLabel = Instance.new("TextLabel")
    titleLabel.Size = UDim2.new(1, -190, 0, 38)
    titleLabel.Position = UDim2.fromOffset(12, 6)
    titleLabel.BackgroundTransparency = 1
    titleLabel.TextXAlignment = Enum.TextXAlignment.Left
    titleLabel.Font = Enum.Font.GothamBold
    titleLabel.TextSize = 18
    titleLabel.TextColor3 = Color3.fromRGB(255, 214, 90)
    titleLabel.Text = Config.MenuTitle
    titleLabel.Parent = frame

    local langBtn = Instance.new("TextButton")
    langBtn.Size = UDim2.fromOffset(78, 28)
    langBtn.Position = UDim2.fromOffset(204, 11)
    langBtn.BackgroundColor3 = Color3.fromRGB(45, 52, 68)
    langBtn.Font = Enum.Font.GothamSemibold
    langBtn.TextSize = 11
    langBtn.TextColor3 = Color3.fromRGB(240, 244, 255)
    langBtn.Parent = frame
    Instance.new("UICorner", langBtn).CornerRadius = UDim.new(0, 6)

    local hideBtn = Instance.new("TextButton")
    hideBtn.Size = UDim2.fromOffset(88, 28)
    hideBtn.Position = UDim2.fromOffset(288, 11)
    hideBtn.BackgroundColor3 = Color3.fromRGB(62, 68, 84)
    hideBtn.Font = Enum.Font.GothamSemibold
    hideBtn.TextSize = 11
    hideBtn.TextColor3 = Color3.fromRGB(240, 244, 255)
    hideBtn.Parent = frame
    Instance.new("UICorner", hideBtn).CornerRadius = UDim.new(0, 6)

    local statusLabel = Instance.new("TextLabel")
    statusLabel.Size = UDim2.new(1, -24, 0, 24)
    statusLabel.Position = UDim2.fromOffset(12, 44)
    statusLabel.BackgroundTransparency = 1
    statusLabel.TextXAlignment = Enum.TextXAlignment.Left
    statusLabel.Font = Enum.Font.Gotham
    statusLabel.TextSize = 12
    statusLabel.TextColor3 = Color3.fromRGB(165, 225, 180)
    statusLabel.Parent = frame

    local listHolder = Instance.new("ScrollingFrame")
    listHolder.Size = UDim2.new(1, -24, 1, -118)
    listHolder.Position = UDim2.fromOffset(12, 72)
    listHolder.BackgroundTransparency = 1
    listHolder.ScrollBarThickness = 4
    listHolder.CanvasSize = UDim2.fromOffset(0, 520)
    listHolder.Parent = frame

    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 7)
    layout.Parent = listHolder

    local toggleUpdaters = {}
    local labelUpdaters = {}

    local function makeToggle(configKey, localeKey)
        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(1, -8, 0, 34)
        btn.Font = Enum.Font.GothamSemibold
        btn.TextSize = 13
        btn.TextColor3 = Color3.fromRGB(245, 245, 245)
        btn.Parent = listHolder
        Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)

        local function refresh()
            local active = Config.Toggles[configKey]
            btn.BackgroundColor3 = active and Color3.fromRGB(46, 138, 87) or Color3.fromRGB(36, 40, 50)
            btn.Text = (active and "[ON] " or "[OFF] ") .. T(localeKey)
        end

        btn.MouseButton1Click:Connect(function()
            Config.Toggles[configKey] = not Config.Toggles[configKey]
            refresh()
        end)

        table.insert(toggleUpdaters, refresh)
        refresh()
    end

    local function makeInput(labelKey, initialText, onChanged)
        local row = Instance.new("Frame")
        row.Size = UDim2.new(1, -8, 0, 48)
        row.BackgroundColor3 = Color3.fromRGB(30, 34, 43)
        row.Parent = listHolder
        Instance.new("UICorner", row).CornerRadius = UDim.new(0, 6)

        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, -12, 0, 18)
        lbl.Position = UDim2.fromOffset(6, 3)
        lbl.BackgroundTransparency = 1
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.Font = Enum.Font.Gotham
        lbl.TextSize = 11
        lbl.TextColor3 = Color3.fromRGB(190, 198, 214)
        lbl.Parent = row

        local box = Instance.new("TextBox")
        box.Size = UDim2.new(1, -12, 0, 22)
        box.Position = UDim2.fromOffset(6, 22)
        box.BackgroundColor3 = Color3.fromRGB(20, 23, 29)
        box.TextColor3 = Color3.fromRGB(255, 255, 255)
        box.Font = Enum.Font.Gotham
        box.TextSize = 12
        box.ClearTextOnFocus = false
        box.Text = initialText
        box.Parent = row
        Instance.new("UICorner", box).CornerRadius = UDim.new(0, 4)

        box.FocusLost:Connect(function()
            onChanged(box.Text)
        end)

        table.insert(labelUpdaters, function()
            lbl.Text = T(labelKey)
        end)
        lbl.Text = T(labelKey)
    end

    makeToggle("AutoFarm", "AutoFarm")
    makeToggle("AutoConvertOnFull", "AutoConvert")
    makeToggle("AutoBoss", "AutoBoss")
    makeToggle("AutoQuest", "AutoQuest")
    makeToggle("AutoBuyItems", "AutoBuyItems")
    makeToggle("AutoBuyEggs", "AutoBuyEggs")

    makeInput("FieldLabel", Config.Settings.SelectedField, function(txt)
        Config.Settings.SelectedField = txt
    end)
    makeInput("BossLabel", Config.Settings.SelectedBoss, function(txt)
        Config.Settings.SelectedBoss = txt
    end)
    makeInput("ItemsLabel", "", function(txt)
        Config.Settings.SelectedItems = parseCsvList(txt)
    end)
    makeInput("EggsLabel", "", function(txt)
        Config.Settings.SelectedEggs = parseCsvList(txt)
    end)

    local stopBtn = Instance.new("TextButton")
    stopBtn.Size = UDim2.new(1, -24, 0, 32)
    stopBtn.Position = UDim2.fromOffset(12, 428)
    stopBtn.BackgroundColor3 = Color3.fromRGB(155, 48, 56)
    stopBtn.Font = Enum.Font.GothamBold
    stopBtn.TextSize = 13
    stopBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    stopBtn.Parent = frame
    Instance.new("UICorner", stopBtn).CornerRadius = UDim.new(0, 6)

    local function refreshAllLanguage()
        langBtn.Text = T("LangBtn")
        hideBtn.Text = T("ToggleHide")
        reopenBtn.Text = T("ToggleShow")
        stopBtn.Text = T("StopAll")
        for _, fn in ipairs(toggleUpdaters) do
            fn()
        end
        for _, fn in ipairs(labelUpdaters) do
            fn()
        end
    end

    hideBtn.MouseButton1Click:Connect(function()
        frame.Visible = false
        reopenBtn.Visible = true
    end)

    reopenBtn.MouseButton1Click:Connect(function()
        frame.Visible = true
        reopenBtn.Visible = false
    end)

    langBtn.MouseButton1Click:Connect(function()
        Config.Language = (Config.Language == "VI") and "EN" or "VI"
        refreshAllLanguage()
    end)

    stopBtn.MouseButton1Click:Connect(function()
        for k in pairs(Config.Toggles) do
            Config.Toggles[k] = false
        end
        refreshAllLanguage()
    end)

    refreshAllLanguage()

    RunService.RenderStepped:Connect(function()
        if gui.Parent then
            statusLabel.Text = T("StatusPrefix") .. StatusText
        end
    end)
end

buildMenu()
