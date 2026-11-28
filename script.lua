-- Script BSS Tieng Viet - Khop Remote & Duong Dan Thuc Te (dvamod216)
if _G.BSS_DVAMOD_REMOTE_LOADED then
    warn("[BSS-VN] Script dang chay roi!")
    return
end
_G.BSS_DVAMOD_REMOTE_LOADED = true

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer
local Events = ReplicatedStorage:WaitForChild("Events")

-- Remote da quet trong ReplicatedStorage.Events
local Remotes = {
    PlayerHiveCommand = Events:FindFirstChild("PlayerHiveCommand"),
    ToolCollect = Events:FindFirstChild("ToolCollect"),
    PlayerSprinklerCommand = Events:FindFirstChild("PlayerSprinklerCommand"),
    ItemUseCommand = Events:FindFirstChild("ItemUseCommand"),
    ClaimHive = Events:FindFirstChild("ClaimHive"),
}

local Config = {
    TuDongDao = true,
    TuDongVeToKhiDay = true,
    NguongDayTui = 98,       -- % Pollen / Capacity de ve to
    NguongXaToi = 3,         -- % con lai de coi la da chuyen xong mat
    DelayDao = 0.16,
    ViTriFarm = nil,         -- Luu CFrame bai hoa hien tai de quay lai sau khi chuyen mat
}

local State = {
    DangVeTo = false,
}

-- Lay Pollen va Capacity tu LocalPlayer.CoreStats
local function LayThongTinTui()
    local coreStats = LocalPlayer:FindFirstChild("CoreStats")
    if not coreStats then
        return 0, 1, 0
    end
    local pollenVal = coreStats:FindFirstChild("Pollen")
    local capVal = coreStats:FindFirstChild("Capacity")
    local pollen = pollenVal and tonumber(pollenVal.Value) or 0
    local cap = (capVal and tonumber(capVal.Value) and tonumber(capVal.Value) > 0) and tonumber(capVal.Value) or 1
    local pct = (pollen / cap) * 100
    return pollen, cap, pct
end

-- Tim CFrame SpawnPos cua to (uu tien LocalPlayer.Honeycomb -> Hive6)
local function LayCFrameTo()
    local honeycombs = workspace:FindFirstChild("Honeycombs")
    if not honeycombs then return nil end

    local myHiveObj = LocalPlayer:FindFirstChild("Honeycomb")
    local targetHive = nil

    if myHiveObj and myHiveObj.Value then
        if typeof(myHiveObj.Value) == "Instance" then
            targetHive = honeycombs:FindFirstChild(myHiveObj.Value.Name) or myHiveObj.Value
        end
    end

    if not targetHive then
        for _, h in ipairs(honeycombs:GetChildren()) do
            local owner = h:FindFirstChild("Owner")
            if owner and owner:IsA("ObjectValue") and owner.Value == LocalPlayer then
                targetHive = h
                break
            end
        end
    end

    if targetHive then
        local spawnPos = targetHive:FindFirstChild("SpawnPos")
        if spawnPos and spawnPos:IsA("CFrameValue") then
            return spawnPos.Value + Vector3.new(0, 3.5, 0)
        end
        local platform = targetHive:FindFirstChild("Platform")
        if platform and platform.Value and platform.Value:IsA("BasePart") then
            return platform.Value.CFrame + Vector3.new(0, 3.5, 0)
        end
    end

    -- Du phong LocalPlayer.SpawnPos neu chua lay duoc Hive
    local playerSpawn = LocalPlayer:FindFirstChild("SpawnPos")
    if playerSpawn and playerSpawn:IsA("CFrameValue") then
        return playerSpawn.Value + Vector3.new(0, 3.5, 0)
    end

    return nil
end

local function DichChuyenDen(cf)
    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if hrp and cf then
        hrp.CFrame = cf
        return true
    end
    return false
end

-- Vung dung cu tren tay + goi ToolCollect neu can
local function DaoPhan()
    local char = LocalPlayer.Character
    if not char then return end

    for _, item in ipairs(char:GetChildren()) do
        if item:IsA("Tool") then
            pcall(function()
                item:Activate()
            end)
            local clickEv = item:FindFirstChild("ClickEvent", true)
            if clickEv and clickEv:IsA("RemoteEvent") then
                pcall(function()
                    clickEv:FireServer()
                end)
            end
        end
    end

    if Remotes.ToolCollect and Remotes.ToolCollect:IsA("RemoteEvent") then
        pcall(function()
            Remotes.ToolCollect:FireServer()
        end)
    end
end

-- Ve to, bat chuyen mat qua PlayerHiveCommand("ToggleHoneyMaking"), doi toi khi gan het roi quay lai
local function VeToVaChuyenMat()
    if State.DangVeTo then return end
    State.DangVeTo = true

    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if hrp then
        Config.ViTriFarm = hrp.CFrame
    end

    local hiveCF = LayCFrameTo()
    if hiveCF then
        DichChuyenDen(hiveCF)
        task.wait(0.45)

        if Remotes.PlayerHiveCommand and Remotes.PlayerHiveCommand:IsA("RemoteEvent") then
            pcall(function()
                Remotes.PlayerHiveCommand:FireServer("ToggleHoneyMaking")
            end)
        end
    end

    -- Cho toi khi tui giam xuong <= NguongXaToi (%)
    local timeout = 0
    while Config.TuDongVeToKhiDay and timeout < 120 do
        local _, _, pct = LayThongTinTui()
        if pct <= Config.NguongXaToi then
            break
        end
        task.wait(0.5)
        timeout += 0.5
    end

    task.wait(0.4)
    if Config.TuDongDao and Config.ViTriFarm then
        DichChuyenDen(Config.ViTriFarm)
    end

    State.DangVeTo = false
end

-- Tao UI Tieng Viet gon nhe
local function TaoGiaoDien()
    local parentGui = (type(gethui) == "function" and gethui()) or LocalPlayer:WaitForChild("PlayerGui")
    local old = parentGui:FindFirstChild("BSS_VN_ControlUI")
    if old then old:Destroy() end

    local sg = Instance.new("ScreenGui")
    sg.Name = "BSS_VN_ControlUI"
    sg.ResetOnSpawn = false
    sg.Parent = parentGui

    local toggleBtn = Instance.new("TextButton")
    toggleBtn.Name = "NutMoMenu"
    toggleBtn.Size = UDim2.new(0, 110, 0, 34)
    toggleBtn.Position = UDim2.new(0, 12, 0.5, -17)
    toggleBtn.BackgroundColor3 = Color3.fromRGB(28, 32, 42)
    toggleBtn.TextColor3 = Color3.fromRGB(255, 220, 90)
    toggleBtn.Text = "BSS VN [Menu]"
    toggleBtn.Font = Enum.Font.GothamBold
    toggleBtn.TextSize = 12
    toggleBtn.Parent = sg
    Instance.new("UICorner", toggleBtn).CornerRadius = UDim.new(0, 8)

    local panel = Instance.new("Frame")
    panel.Name = "BangDieuKhien"
    panel.Size = UDim2.new(0, 250, 0, 235)
    panel.Position = UDim2.new(0, 130, 0.5, -117)
    panel.BackgroundColor3 = Color3.fromRGB(20, 23, 30)
    panel.BorderSizePixel = 0
    panel.Visible = true
    panel.Parent = sg
    Instance.new("UICorner", panel).CornerRadius = UDim.new(0, 10)

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -16, 0, 32)
    title.Position = UDim2.new(0, 8, 0, 4)
    title.BackgroundTransparency = 1
    title.Text = "BSS VIET HOA - DVAMOD216"
    title.TextColor3 = Color3.fromRGB(255, 215, 70)
    title.Font = Enum.Font.GothamBold
    title.TextSize = 13
    title.Parent = panel

    local statusLbl = Instance.new("TextLabel")
    statusLbl.Size = UDim2.new(1, -16, 0, 36)
    statusLbl.Position = UDim2.new(0, 8, 0, 36)
    statusLbl.BackgroundColor3 = Color3.fromRGB(30, 35, 46)
    statusLbl.TextColor3 = Color3.fromRGB(220, 230, 245)
    statusLbl.Text = "Tui: 0/56250 (0%) | To: Hive6"
    statusLbl.Font = Enum.Font.Gotham
    statusLbl.TextSize = 11
    statusLbl.Parent = panel
    Instance.new("UICorner", statusLbl).CornerRadius = UDim.new(0, 6)

    local function taoNutToggle(textPrefix, yPos, getter, setter)
        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(1, -16, 0, 34)
        btn.Position = UDim2.new(0, 8, 0, yPos)
        btn.Font = Enum.Font.GothamBold
        btn.TextSize = 12
        btn.Parent = panel
        Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 7)

        local function refresh()
            local on = getter()
            btn.Text = textPrefix .. ": " .. (on and "BAT" or "TAT")
            btn.BackgroundColor3 = on and Color3.fromRGB(38, 120, 65) or Color3.fromRGB(85, 38, 42)
            btn.TextColor3 = Color3.fromRGB(255, 255, 255)
        end
        refresh()

        btn.MouseButton1Click:Connect(function()
            setter(not getter())
            refresh()
        end)
    end

    taoNutToggle("Tu Dong Dao Phan", 80,
        function() return Config.TuDongDao end,
        function(v) Config.TuDongDao = v end)

    taoNutToggle("Ve To Khi Day Tui (" .. Config.NguongDayTui .. "%)", 122,
        function() return Config.TuDongVeToKhiDay end,
        function(v) Config.TuDongVeToKhiDay = v end)

    local veToNgayBtn = Instance.new("TextButton")
    veToNgayBtn.Size = UDim2.new(0.48, -10, 0, 34)
    veToNgayBtn.Position = UDim2.new(0, 8, 0, 164)
    veToNgayBtn.BackgroundColor3 = Color3.fromRGB(45, 85, 145)
    veToNgayBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    veToNgayBtn.Text = "Ve To Ngay"
    veToNgayBtn.Font = Enum.Font.GothamBold
    veToNgayBtn.TextSize = 11
    veToNgayBtn.Parent = panel
    Instance.new("UICorner", veToNgayBtn).CornerRadius = UDim.new(0, 7)

    local luuBaiBtn = Instance.new("TextButton")
    luuBaiBtn.Size = UDim2.new(0.48, -10, 0, 34)
    luuBaiBtn.Position = UDim2.new(0.52, 2, 0, 164)
    luuBaiBtn.BackgroundColor3 = Color3.fromRGB(110, 80, 30)
    luuBaiBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    luuBaiBtn.Text = "Luu Bai Hoa"
    luuBaiBtn.Font = Enum.Font.GothamBold
    luuBaiBtn.TextSize = 11
    luuBaiBtn.Parent = panel
    Instance.new("UICorner", luuBaiBtn).CornerRadius = UDim.new(0, 7)

    veToNgayBtn.MouseButton1Click:Connect(function()
        task.spawn(VeToVaChuyenMat)
    end)

    luuBaiBtn.MouseButton1Click:Connect(function()
        local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
        if hrp then
            Config.ViTriFarm = hrp.CFrame
            statusLbl.Text = "Da luu vi tri bai hoa hien tai!"
        end
    end)

    toggleBtn.MouseButton1Click:Connect(function()
        panel.Visible = not panel.Visible
    end)

    -- Keo tha bang dieu khien
    local dragging, dragInput, dragStart, startPos
    panel.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = panel.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                end
            end)
        end
    end)
    panel.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            dragInput = input
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if input == dragInput and dragging then
            local delta = input.Position - dragStart
            panel.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end)

    task.spawn(function()
        while task.wait(0.4) do
            local pollen, cap, pct = LayThongTinTui()
            local hiveName = (LocalPlayer:FindFirstChild("Honeycomb") and LocalPlayer.Honeycomb.Value and LocalPlayer.Honeycomb.Value.Name) or "Hive?"
            statusLbl.Text = string.format("Tui: %d/%d (%.1f%%) | To: %s", pollen, cap, pct, tostring(hiveName))
        end
    end)
end

TaoGiaoDien()

-- Vong lap chinh
task.spawn(function()
    while task.wait(Config.DelayDao) do
        if Config.TuDongVeToKhiDay and not State.DangVeTo then
            local _, _, pct = LayThongTinTui()
            if pct >= Config.NguongDayTui then
                VeToVaChuyenMat()
                continue
            end
        end

        if Config.TuDongDao and not State.DangVeTo then
            DaoPhan()
        end
    end
end)
