-- dang van an - Pro Horizontal UI + Auto-Discovery Scanner (VI / EN)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local VirtualInputManager = game:GetService("VirtualInputManager")

local LocalPlayer = Players.LocalPlayer

-- ============================================================================
-- 1. CAU HINH & TRANG THAI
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
        SelectedField = "",
        SelectedBoss = "",
        SelectedItems = {},
        SelectedEggs = {},
        BagFullThreshold = 0.95,
        LoopDelay = 0.35,
        MoveSpeed = 65,
    },

    -- Tu dong dien khi quet game; co the ghi de thu cong neu can
    Discovered = {
        Fields = {},       -- { {name = "...", obj = Instance} }
        Bosses = {},       -- { {name = "...", obj = Instance} }
        Remotes = {
            ConvertHoney = nil,
            AcceptQuest = nil,
            CompleteQuest = nil,
            BuyItem = nil,
            BuyEgg = nil,
        },
        AllRemotes = {},
    },
}

-- ============================================================================
-- 2. TU DIEN SONG NGU
-- ============================================================================
local Locale = {
    VI = {
        TabFarm = "Farm & Túi",
        TabBoss = "Boss & Quest",
        TabShop = "Mua Đồ & Trứng",
        TabScan = "Quét Game",
        LangBtn = "VI / EN",
        HideBtn = "Thu gọn",
        ShowBtn = "dang van an",
        AutoFarm = "Tự động farm cày",
        AutoConvert = "Tự động xả túi khi đầy",
        AutoBoss = "Tự động farm Boss",
        AutoQuest = "Tự động nhận, làm & trả quest",
        AutoBuyItems = "Tự động mua đồ đã chọn khi đủ tiền",
        AutoBuyEggs = "Tự động mua trứng ong khi đủ tiền",
        FieldBox = "Bãi farm (để trống = tự chọn bãi đầu tiên):",
        BossBox = "Boss mục tiêu (để trống = tự đánh boss gần nhất):",
        ItemsBox = "Món đồ muốn mua (cách nhau dấu phẩy):",
        EggsBox = "Trứng ong muốn mua (cách nhau dấu phẩy):",
        RescanBtn = "Quét lại đối tượng & Remote trong game",
        StopAllBtn = "Tắt toàn bộ tính năng",
        StatusLabel = "Trạng thái: ",
        Idle = "Sẵn sàng",
        Farming = "Đang farm: ",
        Converting = "Túi đầy -> Đang về xả mật",
        FightingBoss = "Đang đánh Boss: ",
        HandlingQuest = "Đang xử lý nhiệm vụ",
        Buying = "Đang kiểm tra tiền & mua",
        NoFieldFound = "Chưa tìm thấy bãi hoa (bấm Quét lại)",
        NoBossFound = "Chưa thấy Boss xuất hiện",
    },
    EN = {
        TabFarm = "Farm & Bag",
        TabBoss = "Boss & Quest",
        TabShop = "Items & Eggs",
        TabScan = "Game Scanner",
        LangBtn = "EN / VI",
        HideBtn = "Minimize",
        ShowBtn = "dang van an",
        AutoFarm = "Auto Farm Pollen",
        AutoConvert = "Auto Convert When Bag Full",
        AutoBoss = "Auto Farm Boss",
        AutoQuest = "Auto Accept, Farm & Turn In Quests",
        AutoBuyItems = "Auto Buy Selected Items When Affordable",
        AutoBuyEggs = "Auto Buy Selected Bee Eggs When Affordable",
        FieldBox = "Target Field (blank = auto first field):",
        BossBox = "Target Boss (blank = nearest boss):",
        ItemsBox = "Items to buy (comma-separated):",
        EggsBox = "Bee eggs to buy (comma-separated):",
        RescanBtn = "Rescan Game Fields & Remotes",
        StopAllBtn = "Stop All Features",
        StatusLabel = "Status: ",
        Idle = "Ready",
        Farming = "Farming: ",
        Converting = "Bag full -> Converting honey",
        FightingBoss = "Engaging Boss: ",
        HandlingQuest = "Processing quests",
        Buying = "Checking balance & buying",
        NoFieldFound = "No field detected (click Rescan)",
        NoBossFound = "No active boss detected",
    },
}

local function T(k)
    local d = Locale[Config.Language] or Locale.VI
    return d[k] or k
end

-- ============================================================================
-- 3. BO QUET TU DONG & DOC CHI SO TUI / TIEN
-- ============================================================================
local function getPartFromInstance(inst)
    if not inst then return nil end
    if inst:IsA("BasePart") then return inst end
    if inst:IsA("Model") then
        return inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart", true)
    end
    return nil
end

local function scanGameStructure()
    local fields = {}
    local bosses = {}
    local allRemotes = {}
    local seenField = {}
    local seenBoss = {}

    -- Quet cac folder bai hoa / khu vuc farm trong workspace
    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj:IsA("Folder") or obj:IsA("Model") then
            local lname = obj.Name:lower()
            if lname:find("field") or lname:find("flower") or lname:find("zone") or lname:find("pollen") then
                for _, child in ipairs(obj:GetChildren()) do
                    if (child:IsA("BasePart") or child:IsA("Model")) and not seenField[child.Name] then
                        local part = getPartFromInstance(child)
                        if part and part.Size.Magnitude > 12 then
                            seenField[child.Name] = true
                            table.insert(fields, { name = child.Name, obj = child })
                        end
                    end
                end
            end
            if lname:find("monster") or lname:find("boss") or lname:find("enem") or lname:find("mob") then
                for _, child in ipairs(obj:GetChildren()) do
                    if (child:IsA("BasePart") or child:IsA("Model")) and not seenBoss[child.Name] then
                        if getPartFromInstance(child) then
                            seenBoss[child.Name] = true
                            table.insert(bosses, { name = child.Name, obj = child })
                        end
                    end
                end
            end
        end
    end

    -- Fallback: quet truc tiep cac BasePart/Model lon co chu "Field" trong workspace
    if #fields == 0 then
        for _, obj in ipairs(workspace:GetDescendants()) do
            if (obj:IsA("BasePart") or obj:IsA("Model")) and obj.Name:lower():find("field") and not seenField[obj.Name] then
                if getPartFromInstance(obj) then
                    seenField[obj.Name] = true
                    table.insert(fields, { name = obj.Name, obj = obj })
                end
            end
        end
    end

    -- Quet RemoteEvent / RemoteFunction trong ReplicatedStorage
    local remMap = {
        ConvertHoney = nil,
        AcceptQuest = nil,
        CompleteQuest = nil,
        BuyItem = nil,
        BuyEgg = nil,
    }

    for _, obj in ipairs(ReplicatedStorage:GetDescendants()) do
        if obj:IsA("RemoteEvent") or obj:IsA("RemoteFunction") then
            table.insert(allRemotes, obj)
            local ln = obj.Name:lower()
            if not remMap.ConvertHoney and (ln:find("convert") or ln:find("honey") or ln:find("pollen") or ln:find("hive")) then
                remMap.ConvertHoney = obj
            end
            if not remMap.AcceptQuest and ln:find("quest") and (ln:find("accept") or ln:find("start") or ln:find("give") or ln:find("claim")) then
                remMap.AcceptQuest = obj
            end
            if not remMap.CompleteQuest and ln:find("quest") and (ln:find("complete") or ln:find("finish") or ln:find("turn") or ln:find("reward")) then
                remMap.CompleteQuest = obj
            end
            if not remMap.AcceptQuest and not remMap.CompleteQuest and ln:find("quest") then
                remMap.AcceptQuest = obj
                remMap.CompleteQuest = obj
            end
            if not remMap.BuyEgg and (ln:find("egg") or ln:find("hatch")) and (ln:find("buy") or ln:find("purchase") or ln:find("shop") or ln:find("open")) then
                remMap.BuyEgg = obj
            end
            if not remMap.BuyItem and (ln:find("buy") or ln:find("purchase") or ln:find("shop") or ln:find("equip")) then
                remMap.BuyItem = obj
            end
        end
    end

    Config.Discovered.Fields = fields
    Config.Discovered.Bosses = bosses
    Config.Discovered.Remotes = remMap
    Config.Discovered.AllRemotes = allRemotes
end

local function parseDigits(str)
    local clean = tostring(str or ""):gsub("[^%d%.]", "")
    return tonumber(clean)
end

-- Doc suc chua tui tu CoreStats/leaderstats hoac thanh "Bui X/Y" tren man hinh
local function getBagStatus()
    local stats = LocalPlayer:FindFirstChild("CoreStats") or LocalPlayer:FindFirstChild("leaderstats")
    local p = stats and (stats:FindFirstChild("Pollen") or stats:FindFirstChild("Bag"))
    local c = stats and (stats:FindFirstChild("Capacity") or stats:FindFirstChild("MaxBag"))
    if p and c and typeof(p.Value) == "number" and typeof(c.Value) == "number" and c.Value > 0 then
        local r = p.Value / c.Value
        return r, r >= Config.Settings.BagFullThreshold
    end

    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    if pg then
        for _, lbl in ipairs(pg:GetDescendants()) do
            if lbl:IsA("TextLabel") and typeof(lbl.Text) == "string" then
                local a, b = lbl.Text:match("([%d,%.]+)%s*/%s*([%d,%.]+)")
                local curN, maxN = parseDigits(a), parseDigits(b)
                if curN and maxN and maxN >= 100 then
                    local r = curN / maxN
                    return r, r >= Config.Settings.BagFullThreshold
                end
            end
        end
    end
    return 0, false
end

local function getBalance()
    local stats = LocalPlayer:FindFirstChild("CoreStats") or LocalPlayer:FindFirstChild("leaderstats")
    if stats then
        for _, key in ipairs({ "Honey", "Coins", "Money", "Cash" }) do
            local v = stats:FindFirstChild(key)
            if v and typeof(v.Value) == "number" then
                return v.Value
            end
        end
        for _, child in ipairs(stats:GetChildren()) do
            if child:IsA("ValueBase") and typeof(child.Value) == "number" then
                return child.Value
            end
        end
    end
    return nil
end

-- ============================================================================
-- 4. DIEU HUONG & THUC THI NGHIEP VU
-- ============================================================================
local StatusText = T("Idle")
local function setStatus(s) StatusText = s end

local function getHRP()
    local ch = LocalPlayer.Character
    return ch and ch:FindFirstChild("HumanoidRootPart")
end

local function getHumanoid()
    local ch = LocalPlayer.Character
    return ch and ch:FindFirstChildOfClass("Humanoid")
end

local function moveToCFrame(targetCF)
    local hrp = getHRP()
    local hum = getHumanoid()
    if not hrp or not hum or hum.Health <= 0 then return false end
    local dist = (hrp.Position - targetCF.Position).Magnitude
    if dist < 4 then return true end
    local dur = math.clamp(dist / math.max(Config.Settings.MoveSpeed, 16), 0.05, 2.2)
    local tw = TweenService:Create(hrp, TweenInfo.new(dur, Enum.EasingStyle.Linear), {
        CFrame = targetCF + Vector3.new(0, 3, 0),
    })
    tw:Play()
    tw.Completed:Wait()
    return true
end

local function swingTool()
    local ch = LocalPlayer.Character
    local tool = ch and ch:FindFirstChildOfClass("Tool")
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

local function fireSafe(rem, ...)
    if not rem then return false end
    if rem:IsA("RemoteEvent") then
        return pcall(function(...) rem:FireServer(...) end, ...)
    elseif rem:IsA("RemoteFunction") then
        return pcall(function(...) return rem:InvokeServer(...) end, ...)
    end
    return false
end

local function resolveTargetField()
    local wanted = Config.Settings.SelectedField:match("^%s*(.-)%s*$"):lower()
    if #Config.Discovered.Fields == 0 then
        scanGameStructure()
    end
    if wanted ~= "" then
        for _, entry in ipairs(Config.Discovered.Fields) do
            if entry.name:lower():find(wanted, 1, true) then
                return entry
            end
        end
        local direct = workspace:FindFirstChild(Config.Settings.SelectedField, true)
        if direct and getPartFromInstance(direct) then
            return { name = direct.Name, obj = direct }
        end
    end
    return Config.Discovered.Fields[1]
end

local function resolveTargetBoss()
    local wanted = Config.Settings.SelectedBoss:match("^%s*(.-)%s*$"):lower()
    if #Config.Discovered.Bosses == 0 then
        scanGameStructure()
    end
    if wanted ~= "" then
        for _, entry in ipairs(Config.Discovered.Bosses) do
            if entry.name:lower():find(wanted, 1, true) and entry.obj and entry.obj.Parent then
                return entry
            end
        end
    end
    for _, entry in ipairs(Config.Discovered.Bosses) do
        if entry.obj and entry.obj.Parent then
            return entry
        end
    end
    return nil
end

local function stepConvert()
    setStatus(T("Converting"))
    if Config.Discovered.Remotes.ConvertHoney then
        fireSafe(Config.Discovered.Remotes.ConvertHoney)
    end
    local spawn = LocalPlayer.RespawnLocation or workspace:FindFirstChild("Hive", true)
    local part = getPartFromInstance(spawn)
    if part then
        moveToCFrame(part.CFrame)
    end
    task.wait(0.5)
end

local function stepFarm()
    local _, full = getBagStatus()
    if Config.Toggles.AutoConvertOnFull and full then
        stepConvert()
        return
    end
    local target = resolveTargetField()
    if not target then
        setStatus(T("NoFieldFound"))
        return
    end
    setStatus(T("Farming") .. target.name)
    local part = getPartFromInstance(target.obj)
    if part then
        -- Di chuyen ngau nhien nhe quanh tam bai hoa de nhat token/phan hoa
        local offset = Vector3.new(math.random(-10, 10), 0, math.random(-10, 10))
        moveToCFrame(part.CFrame + offset)
    end
    swingTool()
end

local function stepBoss()
    local target = resolveTargetBoss()
    if not target then
        setStatus(T("NoBossFound"))
        return
    end
    setStatus(T("FightingBoss") .. target.name)
    local part = getPartFromInstance(target.obj)
    if part then
        moveToCFrame(part.CFrame * CFrame.new(0, 0, 6))
        swingTool()
    end
end

local function stepQuest()
    setStatus(T("HandlingQuest"))
    if Config.Discovered.Remotes.AcceptQuest then
        fireSafe(Config.Discovered.Remotes.AcceptQuest)
    end
    if not Config.Toggles.AutoFarm then
        stepFarm()
    end
    if Config.Discovered.Remotes.CompleteQuest then
        fireSafe(Config.Discovered.Remotes.CompleteQuest)
    end
end

local function parseCsv(raw)
    local out = {}
    for tok in string.gmatch(tostring(raw or ""), "[^,]+") do
        local s = tok:match("^%s*(.-)%s*$")
        if s ~= "" then table.insert(out, s) end
    end
    return out
end

local function stepBuy(list, rem)
    if #list == 0 or not rem then return end
    local bal = getBalance()
    if bal ~= nil and bal <= 0 then return end
    setStatus(T("Buying"))
    for _, name in ipairs(list) do
        fireSafe(rem, name)
        task.wait(0.2)
    end
end

local loopLock = false
task.spawn(function()
    while true do
        local anyOn = Config.Toggles.AutoFarm or Config.Toggles.AutoBoss or Config.Toggles.AutoQuest
            or Config.Toggles.AutoBuyItems or Config.Toggles.AutoBuyEggs
        if anyOn and not loopLock then
            loopLock = true
            local ok, err = pcall(function()
                if Config.Toggles.AutoFarm then stepFarm() end
                if Config.Toggles.AutoBoss then stepBoss() end
                if Config.Toggles.AutoQuest then stepQuest() end
                if Config.Toggles.AutoBuyItems then stepBuy(Config.Settings.SelectedItems, Config.Discovered.Remotes.BuyItem) end
                if Config.Toggles.AutoBuyEggs then stepBuy(Config.Settings.SelectedEggs, Config.Discovered.Remotes.BuyEgg) end
            end)
            if not ok then setStatus("Err: " .. tostring(err)) end
            loopLock = false
        elseif not anyOn then
            setStatus(T("Idle"))
        end
        task.wait(Config.Settings.LoopDelay)
    end
end)

-- ============================================================================
-- 5. GIAO DIEN NGANG HIEN DAI (SIDEBAR + CONTENT + SWITCH)
-- ============================================================================
local function buildProHorizontalUI()
    local pg = LocalPlayer:WaitForChild("PlayerGui")
    local old = pg:FindFirstChild("DangVanAnProUI")
    if old then old:Destroy() end

    scanGameStructure()

    local gui = Instance.new("ScreenGui")
    gui.Name = "DangVanAnProUI"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.DisplayOrder = 100
    gui.Parent = pg

    -- Nut mo lai dat o ben phai thanh Bui de khong de len icon game ben trai
    local openPill = Instance.new("TextButton")
    openPill.Size = UDim2.fromOffset(118, 28)
    openPill.Position = UDim2.new(0.5, -59, 0, 42)
    openPill.BackgroundColor3 = Color3.fromRGB(20, 24, 34)
    openPill.TextColor3 = Color3.fromRGB(255, 204, 64)
    openPill.Font = Enum.Font.GothamBold
    openPill.TextSize = 12
    openPill.Text = Config.MenuTitle
    openPill.Visible = false
    openPill.Parent = gui
    Instance.new("UICorner", openPill).CornerRadius = UDim.new(1, 0)
    local pillStroke = Instance.new("UIStroke", openPill)
    pillStroke.Color = Color3.fromRGB(255, 204, 64)
    pillStroke.Thickness = 1

    -- Khung ngang can giua, chừa trong goc trai va thanh hotbar duoi cung
    local main = Instance.new("Frame")
    main.Size = UDim2.fromOffset(500, 232)
    main.Position = UDim2.new(0.5, -230, 0, 44)
    main.BackgroundColor3 = Color3.fromRGB(16, 19, 26)
    main.BorderSizePixel = 0
    main.Active = true
    main.Draggable = true
    main.Parent = gui
    Instance.new("UICorner", main).CornerRadius = UDim.new(0, 10)
    local mainStroke = Instance.new("UIStroke", main)
    mainStroke.Color = Color3.fromRGB(48, 56, 74)
    mainStroke.Thickness = 1

    -- Header
    local header = Instance.new("Frame")
    header.Size = UDim2.new(1, 0, 0, 34)
    header.BackgroundColor3 = Color3.fromRGB(23, 27, 37)
    header.BorderSizePixel = 0
    header.Parent = main
    Instance.new("UICorner", header).CornerRadius = UDim.new(0, 10)

    local brand = Instance.new("TextLabel")
    brand.Size = UDim2.fromOffset(135, 34)
    brand.Position = UDim2.fromOffset(12, 0)
    brand.BackgroundTransparency = 1
    brand.TextXAlignment = Enum.TextXAlignment.Left
    brand.Font = Enum.Font.GothamBlack
    brand.TextSize = 14
    brand.TextColor3 = Color3.fromRGB(255, 204, 64)
    brand.Text = Config.MenuTitle
    brand.Parent = header

    local statusLbl = Instance.new("TextLabel")
    statusLbl.Size = UDim2.new(1, -265, 1, 0)
    statusLbl.Position = UDim2.fromOffset(145, 0)
    statusLbl.BackgroundTransparency = 1
    statusLbl.TextXAlignment = Enum.TextXAlignment.Left
    statusLbl.TextTruncate = Enum.TextTruncate.AtEnd
    statusLbl.Font = Enum.Font.Gotham
    statusLbl.TextSize = 11
    statusLbl.TextColor3 = Color3.fromRGB(130, 224, 170)
    statusLbl.Parent = header

    local langBtn = Instance.new("TextButton")
    langBtn.Size = UDim2.fromOffset(54, 22)
    langBtn.Position = UDim2.new(1, -116, 0.5, -11)
    langBtn.BackgroundColor3 = Color3.fromRGB(38, 46, 62)
    langBtn.TextColor3 = Color3.fromRGB(235, 240, 250)
    langBtn.Font = Enum.Font.GothamBold
    langBtn.TextSize = 10
    langBtn.Parent = header
    Instance.new("UICorner", langBtn).CornerRadius = UDim.new(0, 6)

    local hideBtn = Instance.new("TextButton")
    hideBtn.Size = UDim2.fromOffset(52, 22)
    hideBtn.Position = UDim2.new(1, -58, 0.5, -11)
    hideBtn.BackgroundColor3 = Color3.fromRGB(58, 65, 82)
    hideBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    hideBtn.Font = Enum.Font.GothamBold
    hideBtn.TextSize = 10
    hideBtn.Parent = header
    Instance.new("UICorner", hideBtn).CornerRadius = UDim.new(0, 6)

    -- Sidebar trai chua cac thu muc
    local sidebar = Instance.new("Frame")
    sidebar.Size = UDim2.new(0, 126, 1, -42)
    sidebar.Position = UDim2.fromOffset(8, 38)
    sidebar.BackgroundColor3 = Color3.fromRGB(21, 25, 34)
    sidebar.BorderSizePixel = 0
    sidebar.Parent = main
    Instance.new("UICorner", sidebar).CornerRadius = UDim.new(0, 8)

    local sideLayout = Instance.new("UIListLayout")
    sideLayout.Padding = UDim.new(0, 5)
    sideLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
    sideLayout.Parent = sidebar

    local sidePad = Instance.new("UIPadding")
    sidePad.PaddingTop = UDim.new(0, 6)
    sidePad.Parent = sidebar

    -- Vung noi dung ben phai
    local contentArea = Instance.new("Frame")
    contentArea.Size = UDim2.new(1, -148, 1, -42)
    contentArea.Position = UDim2.fromOffset(140, 38)
    contentArea.BackgroundColor3 = Color3.fromRGB(21, 25, 34)
    contentArea.BorderSizePixel = 0
    contentArea.Parent = main
    Instance.new("UICorner", contentArea).CornerRadius = UDim.new(0, 8)

    local pages = {}
    local navButtons = {}
    local activePage = "Farm"
    local refreshers = {}

    local function makePage(id)
        local sf = Instance.new("ScrollingFrame")
        sf.Size = UDim2.new(1, -10, 1, -10)
        sf.Position = UDim2.fromOffset(5, 5)
        sf.BackgroundTransparency = 1
        sf.ScrollBarThickness = 3
        sf.CanvasSize = UDim2.fromOffset(0, 185)
        sf.Visible = (id == activePage)
        sf.Parent = contentArea

        local l = Instance.new("UIListLayout")
        l.Padding = UDim.new(0, 6)
        l.Parent = sf
        pages[id] = sf
        return sf
    end

    local function switchPage(id)
        activePage = id
        for k, p in pairs(pages) do
            p.Visible = (k == id)
        end
        for k, btn in pairs(navButtons) do
            btn.BackgroundColor3 = (k == id) and Color3.fromRGB(46, 134, 96) or Color3.fromRGB(30, 35, 48)
            btn.TextColor3 = (k == id) and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(185, 195, 212)
        end
    end

    local navDefs = {
        { id = "Farm", key = "TabFarm" },
        { id = "Boss", key = "TabBoss" },
        { id = "Shop", key = "TabShop" },
        { id = "Scan", key = "TabScan" },
    }

    for _, def in ipairs(navDefs) do
        makePage(def.id)
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(1, -12, 0, 36)
        b.Font = Enum.Font.GothamBold
        b.TextSize = 11
        b.Parent = sidebar
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
        b.MouseButton1Click:Connect(function() switchPage(def.id) end)
        navButtons[def.id] = b
        table.insert(refreshers, function() b.Text = T(def.key) end)
    end

    -- Control Switch hien dai
    local function addSwitch(page, toggleKey, localeKey)
        local row = Instance.new("TextButton")
        row.Size = UDim2.new(1, -4, 0, 32)
        row.BackgroundColor3 = Color3.fromRGB(28, 33, 45)
        row.Text = ""
        row.Parent = page
        Instance.new("UICorner", row).CornerRadius = UDim.new(0, 6)

        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, -56, 1, 0)
        lbl.Position = UDim2.fromOffset(10, 0)
        lbl.BackgroundTransparency = 1
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.Font = Enum.Font.GothamSemibold
        lbl.TextSize = 11
        lbl.TextColor3 = Color3.fromRGB(238, 242, 250)
        lbl.Parent = row

        local pill = Instance.new("Frame")
        pill.Size = UDim2.fromOffset(36, 18)
        pill.Position = UDim2.new(1, -44, 0.5, -9)
        pill.BorderSizePixel = 0
        pill.Parent = row
        Instance.new("UICorner", pill).CornerRadius = UDim.new(1, 0)

        local knob = Instance.new("Frame")
        knob.Size = UDim2.fromOffset(14, 14)
        knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
        knob.BorderSizePixel = 0
        knob.Parent = pill
        Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

        local function update()
            local on = Config.Toggles[toggleKey]
            lbl.Text = T(localeKey)
            pill.BackgroundColor3 = on and Color3.fromRGB(46, 175, 112) or Color3.fromRGB(64, 72, 90)
            knob.Position = on and UDim2.fromOffset(20, 2) or UDim2.fromOffset(2, 2)
        end

        row.MouseButton1Click:Connect(function()
            Config.Toggles[toggleKey] = not Config.Toggles[toggleKey]
            update()
        end)

        table.insert(refreshers, update)
        update()
    end

    local function addTextBox(page, localeKey, defaultText, onSave)
        local card = Instance.new("Frame")
        card.Size = UDim2.new(1, -4, 0, 44)
        card.BackgroundColor3 = Color3.fromRGB(28, 33, 45)
        card.Parent = page
        Instance.new("UICorner", card).CornerRadius = UDim.new(0, 6)

        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, -12, 0, 16)
        lbl.Position = UDim2.fromOffset(8, 3)
        lbl.BackgroundTransparency = 1
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.Font = Enum.Font.Gotham
        lbl.TextSize = 10
        lbl.TextColor3 = Color3.fromRGB(172, 184, 206)
        lbl.Parent = card

        local box = Instance.new("TextBox")
        box.Size = UDim2.new(1, -14, 0, 20)
        box.Position = UDim2.fromOffset(7, 20)
        box.BackgroundColor3 = Color3.fromRGB(17, 20, 28)
        box.TextColor3 = Color3.fromRGB(255, 255, 255)
        box.PlaceholderColor3 = Color3.fromRGB(110, 120, 140)
        box.Font = Enum.Font.Gotham
        box.TextSize = 11
        box.ClearTextOnFocus = false
        box.Text = defaultText
        box.Parent = card
        Instance.new("UICorner", box).CornerRadius = UDim.new(0, 4)

        box.FocusLost:Connect(function() onSave(box.Text) end)
        table.insert(refreshers, function() lbl.Text = T(localeKey) end)
        lbl.Text = T(localeKey)
    end

    -- Tab 1: Farm & Tui
    addSwitch(pages.Farm, "AutoFarm", "AutoFarm")
    addSwitch(pages.Farm, "AutoConvertOnFull", "AutoConvert")
    addTextBox(pages.Farm, "FieldBox", Config.Settings.SelectedField, function(t) Config.Settings.SelectedField = t end)

    -- Tab 2: Boss & Quest
    addSwitch(pages.Boss, "AutoBoss", "AutoBoss")
    addSwitch(pages.Boss, "AutoQuest", "AutoQuest")
    addTextBox(pages.Boss, "BossBox", Config.Settings.SelectedBoss, function(t) Config.Settings.SelectedBoss = t end)

    -- Tab 3: Mua Do & Trung
    addSwitch(pages.Shop, "AutoBuyItems", "AutoBuyItems")
    addTextBox(pages.Shop, "ItemsBox", "", function(t) Config.Settings.SelectedItems = parseCsv(t) end)
    addSwitch(pages.Shop, "AutoBuyEggs", "AutoBuyEggs")
    addTextBox(pages.Shop, "EggsBox", "", function(t) Config.Settings.SelectedEggs = parseCsv(t) end)

    -- Tab 4: Quet Game & Tat Tat Ca
    local scanInfo = Instance.new("TextLabel")
    scanInfo.Size = UDim2.new(1, -4, 0, 74)
    scanInfo.BackgroundColor3 = Color3.fromRGB(28, 33, 45)
    scanInfo.TextColor3 = Color3.fromRGB(205, 218, 238)
    scanInfo.Font = Enum.Font.Gotham
    scanInfo.TextSize = 10
    scanInfo.TextWrapped = true
    scanInfo.TextXAlignment = Enum.TextXAlignment.Left
    scanInfo.TextYAlignment = Enum.TextYAlignment.Top
    scanInfo.Parent = pages.Scan
    Instance.new("UICorner", scanInfo).CornerRadius = UDim.new(0, 6)
    local infoPad = Instance.new("UIPadding", scanInfo)
    infoPad.PaddingLeft = UDim.new(0, 8)
    infoPad.PaddingTop = UDim.new(0, 6)

    local function updateScanSummary()
        local fCount = #Config.Discovered.Fields
        local bCount = #Config.Discovered.Bosses
        local rCount = #Config.Discovered.AllRemotes
        local firstField = fCount > 0 and Config.Discovered.Fields[1].name or "N/A"
        scanInfo.Text = string.format(
            "Fields: %d (1st: %s) | Bosses: %d | Remotes: %d\nConvert: %s | Quest: %s | Buy: %s | Egg: %s",
            fCount,
            firstField,
            bCount,
            rCount,
            Config.Discovered.Remotes.ConvertHoney and Config.Discovered.Remotes.ConvertHoney.Name or "nil",
            Config.Discovered.Remotes.AcceptQuest and Config.Discovered.Remotes.AcceptQuest.Name or "nil",
            Config.Discovered.Remotes.BuyItem and Config.Discovered.Remotes.BuyItem.Name or "nil",
            Config.Discovered.Remotes.BuyEgg and Config.Discovered.Remotes.BuyEgg.Name or "nil"
        )
    end

    local rescanBtn = Instance.new("TextButton")
    rescanBtn.Size = UDim2.new(1, -4, 0, 30)
    rescanBtn.BackgroundColor3 = Color3.fromRGB(45, 96, 168)
    rescanBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    rescanBtn.Font = Enum.Font.GothamBold
    rescanBtn.TextSize = 11
    rescanBtn.Parent = pages.Scan
    Instance.new("UICorner", rescanBtn).CornerRadius = UDim.new(0, 6)
    rescanBtn.MouseButton1Click:Connect(function()
        scanGameStructure()
        updateScanSummary()
    end)
    table.insert(refreshers, function() rescanBtn.Text = T("RescanBtn") end)

    local stopBtn = Instance.new("TextButton")
    stopBtn.Size = UDim2.new(1, -4, 0, 30)
    stopBtn.BackgroundColor3 = Color3.fromRGB(168, 50, 62)
    stopBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    stopBtn.Font = Enum.Font.GothamBold
    stopBtn.TextSize = 11
    stopBtn.Parent = pages.Scan
    Instance.new("UICorner", stopBtn).CornerRadius = UDim.new(0, 6)
    stopBtn.MouseButton1Click:Connect(function()
        for k in pairs(Config.Toggles) do Config.Toggles[k] = false end
        for _, fn in ipairs(refreshers) do fn() end
    end)
    table.insert(refreshers, function() stopBtn.Text = T("StopAllBtn") end)

    local function refreshAll()
        langBtn.Text = T("LangBtn")
        hideBtn.Text = T("HideBtn")
        openPill.Text = T("ShowBtn")
        updateScanSummary()
        for _, fn in ipairs(refreshers) do fn() end
    end

    hideBtn.MouseButton1Click:Connect(function()
        main.Visible = false
        openPill.Visible = true
    end)
    openPill.MouseButton1Click:Connect(function()
        main.Visible = true
        openPill.Visible = false
    end)
    langBtn.MouseButton1Click:Connect(function()
        Config.Language = (Config.Language == "VI") and "EN" or "VI"
        refreshAll()
    end)

    switchPage(activePage)
    refreshAll()

    RunService.RenderStepped:Connect(function()
        if gui.Parent then
            statusLbl.Text = T("StatusLabel") .. StatusText
        end
    end)
end

buildProHorizontalUI()
