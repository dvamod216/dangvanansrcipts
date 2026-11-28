-- BSS VIET HOA - SCRIPT TONG HOP (dvamod216)
-- Ho tro: Tu dong dao, Tu ve to & chuyen mat khi day tui, Tu dat Sprinkler,
--          Tu dung vat pham, Claim Hive, Quan ly nhieu bai hoa & Nhat token.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer
local Events = ReplicatedStorage:WaitForChild("Events")

-- Chong chay trung lap neu nap lai script
if _G.BSS_DVAMOD_V2_RUNNING then
    warn("[BSS-VN] Script v2 dang hoat dong!")
    return
end
_G.BSS_DVAMOD_V2_RUNNING = true

-- Danh sach Remote da quet trong ReplicatedStorage.Events
local Remotes = {
    PlayerHiveCommand = Events:FindFirstChild("PlayerHiveCommand"),
    ToolCollect = Events:FindFirstChild("ToolCollect"),
    PlayerSprinklerCommand = Events:FindFirstChild("PlayerSprinklerCommand"),
    ItemUseCommand = Events:FindFirstChild("ItemUseCommand"),
    ClaimHive = Events:FindFirstChild("ClaimHive"),
    CollectibleEvent = Events:FindFirstChild("CollectibleEvent"),
}

-- Cau hinh chinh
local Config = {
    TuDongDao = true,
    TuDongVeToKhiDay = true,
    TuDongDatSprinkler = true,
    TuDongDungItem = false,
    TuDongNhatToken = true,
    TuDongClaimHive = true,

    NguongDayTui = 98,          -- % Pollen / Capacity de ve to
    NguongXaToi = 3,            -- % con lai de coi la chuyen xong mat
    DelayDao = 0.16,            -- Nhip vung dung cu (giay)
    CooldownSprinkler = 12,     -- Giay giua moi lan dat sprinkler
    CooldownItem = 15,          -- Giay giua moi lan dung item
    BanKinhToken = 48,          -- Khoang cach toi da (studs) de nham token

    TenItem = "Coconut",        -- Ten vat pham muon tu dong dung qua ItemUseCommand
    BaiDangChon = nil,          -- { ten = "...", cf = CFrame }
    DanhSachBai = {},           -- Luu nhieu bai hoa: { { ten = "Bai 1", cf = CFrame }, ... }
}

local State = {
    DangVeTo = false,
    LanDatSprinklerGanNhat = 0,
    LanDungItemGanNhat = 0,
    TrangThaiHienTai = "San sang",
    DemBaiTuLuu = 0,
}

-- ==================== TIEN ICH & DU LIEU GAME ====================

local function LayHRP()
    local char = LocalPlayer.Character
    return char and char:FindFirstChild("HumanoidRootPart")
end

local function LayThongTinTui()
    local coreStats = LocalPlayer:FindFirstChild("CoreStats")
    if not coreStats then
        return 0, 1, 0
    end
    local pollenObj = coreStats:FindFirstChild("Pollen")
    local capObj = coreStats:FindFirstChild("Capacity")
    local pollen = pollenObj and tonumber(pollenObj.Value) or 0
    local cap = (capObj and tonumber(capObj.Value) and tonumber(capObj.Value) > 0) and tonumber(capObj.Value) or 1
    local pct = (pollen / cap) * 100
    return pollen, cap, pct
end

local function LayTenToHienTai()
    local hiveObj = LocalPlayer:FindFirstChild("Honeycomb")
    if hiveObj and hiveObj.Value then
        if typeof(hiveObj.Value) == "Instance" then
            return hiveObj.Value.Name
        end
        return tostring(hiveObj.Value)
    end
    return "Chua co"
end

local function LayCFrameTo()
    local honeycombs = workspace:FindFirstChild("Honeycombs")
    local targetHive = nil

    if honeycombs then
        local myHiveObj = LocalPlayer:FindFirstChild("Honeycomb")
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
    end

    local playerSpawn = LocalPlayer:FindFirstChild("SpawnPos")
    if playerSpawn and playerSpawn:IsA("CFrameValue") then
        return playerSpawn.Value + Vector3.new(0, 3.5, 0)
    end
    return nil
end

local function DichChuyen(cf)
    local hrp = LayHRP()
    if hrp and cf then
        hrp.CFrame = cf
        return true
    end
    return false
end

-- ==================== CAC CHUC NANG TU DONG ====================

local function ThuClaimHiveNeuCan()
    if not Config.TuDongClaimHive then return end
    local hiveObj = LocalPlayer:FindFirstChild("Honeycomb")
    if hiveObj and hiveObj.Value then return end

    local honeycombs = workspace:FindFirstChild("Honeycombs")
    if not honeycombs or not Remotes.ClaimHive then return end

    for _, h in ipairs(honeycombs:GetChildren()) do
        local owner = h:FindFirstChild("Owner")
        if owner and owner:IsA("ObjectValue") and owner.Value == nil then
            local hiveId = h:FindFirstChild("HiveID")
            pcall(function()
                Remotes.ClaimHive:FireServer(hiveId and hiveId.Value or h.Name)
            end)
            task.wait(0.3)
            break
        end
    end
end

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

local function TuDatSprinkler()
    if not Config.TuDongDatSprinkler or State.DangVeTo then return end
    if not Remotes.PlayerSprinklerCommand then return end

    local now = os.clock()
    if now - State.LanDatSprinklerGanNhat < Config.CooldownSprinkler then return end

    local hrp = LayHRP()
    if not hrp then return end

    State.LanDatSprinklerGanNhat = now
    pcall(function()
        Remotes.PlayerSprinklerCommand:FireServer("Create", hrp.Position)
    end)
end

local function TuDungVatPham()
    if not Config.TuDongDungItem or State.DangVeTo then return end
    if not Remotes.ItemUseCommand then return end
    if typeof(Config.TenItem) ~= "string" or Config.TenItem == "" then return end

    local now = os.clock()
    if now - State.LanDungItemGanNhat < Config.CooldownItem then return end

    State.LanDungItemGanNhat = now
    pcall(function()
        Remotes.ItemUseCommand:FireServer({ Name = Config.TenItem })
    end)
end

local function NhatTokenGan()
    if not Config.TuDongNhatToken or State.DangVeTo then return end
    local hrp = LayHRP()
    if not hrp then return end

    local collectibles = workspace:FindFirstChild("Collectibles")
    if not collectibles then return end

    local ganNhat = nil
    local kcNhoNhat = Config.BanKinhToken

    for _, tok in ipairs(collectibles:GetChildren()) do
        local part = tok:IsA("BasePart") and tok or tok:FindFirstChildWhichIsA("BasePart")
        if part and part.Transparency < 0.95 then
            local dist = (part.Position - hrp.Position).Magnitude
            if dist <= kcNhoNhat then
                kcNhoNhat = dist
                ganNhat = part
            end
        end
    end

    if ganNhat then
        hrp.CFrame = CFrame.new(ganNhat.Position + Vector3.new(0, 2.2, 0), ganNhat.Position + Vector3.new(0, 2.2, 0) + hrp.CFrame.LookVector)
    end
end

local function QuayVeBaiDaChon()
    if Config.BaiDangChon and Config.BaiDangChon.cf then
        State.TrangThaiHienTai = "Ve bai: " .. tostring(Config.BaiDangChon.ten)
        DichChuyen(Config.BaiDangChon.cf)
        task.wait(0.25)
        TuDatSprinkler()
    end
end

local function VeToVaChuyenMat()
    if State.DangVeTo then return end
    State.DangVeTo = true
    State.TrangThaiHienTai = "Dang ve to chuyen mat..."

    -- Neu chua luu bai nao thi luu tam vi tri hien tai de quay lai
    local hrp = LayHRP()
    if not Config.BaiDangChon and hrp then
        Config.BaiDangChon = {
            ten = "Bai tam",
            cf = hrp.CFrame,
        }
    end

    local hiveCF = LayCFrameTo()
    if hiveCF then
        DichChuyen(hiveCF)
        task.wait(0.45)

        if Remotes.PlayerHiveCommand and Remotes.PlayerHiveCommand:IsA("RemoteEvent") then
            pcall(function()
                Remotes.PlayerHiveCommand:FireServer("ToggleHoneyMaking")
            end)
        end
    end

    local elapsed = 0
    while Config.TuDongVeToKhiDay and elapsed < 150 do
        local _, _, pct = LayThongTinTui()
        State.TrangThaiHienTai = string.format("Chuyen mat (Tui %.1f%%)", pct)
        if pct <= Config.NguongXaToi then
            break
        end
        task.wait(0.5)
        elapsed += 0.5
    end

    task.wait(0.35)
    State.DangVeTo = false

    if Config.TuDongDao and Config.BaiDangChon then
        QuayVeBaiDaChon()
    end
    State.TrangThaiHienTai = "Dang hoat dong"
end

-- ==================== QUAN LY DANH SACH BAI HOA ====================

local function ThemBaiHoaHienTai()
    local hrp = LayHRP()
    if not hrp then return nil end

    State.DemBaiTuLuu += 1
    local bai = {
        ten = "Bai #" .. tostring(State.DemBaiTuLuu),
        cf = hrp.CFrame,
    }
    table.insert(Config.DanhSachBai, bai)
    Config.BaiDangChon = bai
    return bai
end

local function ChuyenSangBaiKeTiep()
    if #Config.DanhSachBai == 0 then
        local moi = ThemBaiHoaHienTai()
        return moi
    end

    local idxHienTai = 1
    for i, b in ipairs(Config.DanhSachBai) do
        if b == Config.BaiDangChon then
            idxHienTai = i
            break
        end
    end

    local nextIdx = (idxHienTai % #Config.DanhSachBai) + 1
    Config.BaiDangChon = Config.DanhSachBai[nextIdx]
    QuayVeBaiDaChon()
    return Config.BaiDangChon
end

-- ==================== GIAO DIEN TIENG VIET ====================

local function TaoGiaoDien()
    local parentGui = (type(gethui) == "function" and gethui()) or LocalPlayer:WaitForChild("PlayerGui")
    local old = parentGui:FindFirstChild("BSS_VN_FullUI")
    if old then old:Destroy() end

    local sg = Instance.new("ScreenGui")
    sg.Name = "BSS_VN_FullUI"
    sg.ResetOnSpawn = false
    sg.Parent = parentGui

    local nutMo = Instance.new("TextButton")
    nutMo.Name = "NutMoMenu"
    nutMo.Size = UDim2.new(0, 112, 0, 34)
    nutMo.Position = UDim2.new(0, 10, 0.5, -17)
    nutMo.BackgroundColor3 = Color3.fromRGB(26, 30, 40)
    nutMo.TextColor3 = Color3.fromRGB(255, 215, 75)
    nutMo.Text = "BSS VN [Menu]"
    nutMo.Font = Enum.Font.GothamBold
    nutMo.TextSize = 12
    nutMo.Parent = sg
    Instance.new("UICorner", nutMo).CornerRadius = UDim.new(0, 8)

    local khung = Instance.new("Frame")
    khung.Name = "KhungChinh"
    khung.Size = UDim2.new(0, 290, 0, 375)
    khung.Position = UDim2.new(0, 130, 0.5, -187)
    khung.BackgroundColor3 = Color3.fromRGB(18, 21, 28)
    khung.BorderSizePixel = 0
    khung.Parent = sg
    Instance.new("UICorner", khung).CornerRadius = UDim.new(0, 10)

    local tieuDe = Instance.new("TextLabel")
    tieuDe.Size = UDim2.new(1, -16, 0, 28)
    tieuDe.Position = UDim2.new(0, 8, 0, 4)
    tieuDe.BackgroundTransparency = 1
    tieuDe.Text = "BSS VIET HOA - TONG HOP"
    tieuDe.TextColor3 = Color3.fromRGB(255, 215, 75)
    tieuDe.Font = Enum.Font.GothamBold
    tieuDe.TextSize = 13
    tieuDe.Parent = khung

    local trangThaiLbl = Instance.new("TextLabel")
    trangThaiLbl.Size = UDim2.new(1, -16, 0, 42)
    trangThaiLbl.Position = UDim2.new(0, 8, 0, 34)
    trangThaiLbl.BackgroundColor3 = Color3.fromRGB(28, 33, 44)
    trangThaiLbl.TextColor3 = Color3.fromRGB(225, 235, 248)
    trangThaiLbl.TextWrapped = true
    trangThaiLbl.Text = "Dang khoi tao..."
    trangThaiLbl.Font = Enum.Font.Gotham
    trangThaiLbl.TextSize = 11
    trangThaiLbl.Parent = khung
    Instance.new("UICorner", trangThaiLbl).CornerRadius = UDim.new(0, 6)

    local cuon = Instance.new("ScrollingFrame")
    cuon.Size = UDim2.new(1, -16, 1, -86)
    cuon.Position = UDim2.new(0, 8, 0, 82)
    cuon.BackgroundTransparency = 1
    cuon.ScrollBarThickness = 4
    cuon.CanvasSize = UDim2.new(0, 0, 0, 430)
    cuon.Parent = khung

    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 6)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = cuon

    local orderCounter = 0
    local function nextOrder()
        orderCounter += 1
        return orderCounter
    end

    local function themToggle(nhan, getter, setter)
        local btn = Instance.new("TextButton")
        btn.LayoutOrder = nextOrder()
        btn.Size = UDim2.new(1, -6, 0, 32)
        btn.Font = Enum.Font.GothamBold
        btn.TextSize = 11
        btn.Parent = cuon
        Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)

        local function capNhat()
            local bat = getter()
            btn.Text = nhan .. ": " .. (bat and "BAT" or "TAT")
            btn.BackgroundColor3 = bat and Color3.fromRGB(36, 118, 64) or Color3.fromRGB(84, 38, 42)
            btn.TextColor3 = Color3.fromRGB(255, 255, 255)
        end
        capNhat()

        btn.MouseButton1Click:Connect(function()
            setter(not getter())
            capNhat()
        end)
    end

    themToggle("Tu Dong Dao Phan",
        function() return Config.TuDongDao end,
        function(v) Config.TuDongDao = v end)

    themToggle("Ve To Khi Day (" .. Config.NguongDayTui .. "%)",
        function() return Config.TuDongVeToKhiDay end,
        function(v) Config.TuDongVeToKhiDay = v end)

    themToggle("Tu Dong Dat Sprinkler",
        function() return Config.TuDongDatSprinkler end,
        function(v) Config.TuDongDatSprinkler = v end)

    themToggle("Tu Dong Dung Item",
        function() return Config.TuDongDungItem end,
        function(v) Config.TuDongDungItem = v end)

    themToggle("Tu Dong Nhat Token",
        function() return Config.TuDongNhatToken end,
        function(v) Config.TuDongNhatToken = v end)

    themToggle("Tu Dong Claim Hive",
        function() return Config.TuDongClaimHive end,
        function(v) Config.TuDongClaimHive = v end)

    -- O nhap ten item muon tu dung
    local oItem = Instance.new("TextBox")
    oItem.LayoutOrder = nextOrder()
    oItem.Size = UDim2.new(1, -6, 0, 30)
    oItem.BackgroundColor3 = Color3.fromRGB(32, 37, 48)
    oItem.TextColor3 = Color3.fromRGB(255, 240, 170)
    oItem.PlaceholderText = "Ten Item (vd: Coconut, Tropical Drink)..."
    oItem.Text = Config.TenItem
    oItem.Font = Enum.Font.Gotham
    oItem.TextSize = 11
    oItem.ClearTextOnFocus = false
    oItem.Parent = cuon
    Instance.new("UICorner", oItem).CornerRadius = UDim.new(0, 6)
    oItem.FocusLost:Connect(function()
        if oItem.Text ~= "" then
            Config.TenItem = oItem.Text
        end
    end)

    -- Hang nut thao tac nhanh: Ve To Ngay + Them Bai Hoa
    local hang1 = Instance.new("Frame")
    hang1.LayoutOrder = nextOrder()
    hang1.Size = UDim2.new(1, -6, 0, 34)
    hang1.BackgroundTransparency = 1
    hang1.Parent = cuon

    local veNgayBtn = Instance.new("TextButton")
    veNgayBtn.Size = UDim2.new(0.49, -2, 1, 0)
    veNgayBtn.Position = UDim2.new(0, 0, 0, 0)
    veNgayBtn.BackgroundColor3 = Color3.fromRGB(45, 86, 148)
    veNgayBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    veNgayBtn.Text = "Ve To Ngay"
    veNgayBtn.Font = Enum.Font.GothamBold
    veNgayBtn.TextSize = 11
    veNgayBtn.Parent = hang1
    Instance.new("UICorner", veNgayBtn).CornerRadius = UDim.new(0, 6)

    local themBaiBtn = Instance.new("TextButton")
    themBaiBtn.Size = UDim2.new(0.49, -2, 1, 0)
    themBaiBtn.Position = UDim2.new(0.51, 2, 0, 0)
    themBaiBtn.BackgroundColor3 = Color3.fromRGB(115, 82, 30)
    themBaiBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    themBaiBtn.Text = "+ Them Bai Hoa"
    themBaiBtn.Font = Enum.Font.GothamBold
    themBaiBtn.TextSize = 11
    themBaiBtn.Parent = hang1
    Instance.new("UICorner", themBaiBtn).CornerRadius = UDim.new(0, 6)

    -- Hang nut doi bai + ve bai da chon
    local hang2 = Instance.new("Frame")
    hang2.LayoutOrder = nextOrder()
    hang2.Size = UDim2.new(1, -6, 0, 34)
    hang2.BackgroundTransparency = 1
    hang2.Parent = cuon

    local doiBaiBtn = Instance.new("TextButton")
    doiBaiBtn.Size = UDim2.new(0.49, -2, 1, 0)
    doiBaiBtn.Position = UDim2.new(0, 0, 0, 0)
    doiBaiBtn.BackgroundColor3 = Color3.fromRGB(78, 56, 125)
    doiBaiBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    doiBaiBtn.Text = "Doi Bai Ke Tiep"
    doiBaiBtn.Font = Enum.Font.GothamBold
    doiBaiBtn.TextSize = 11
    doiBaiBtn.Parent = hang2
    Instance.new("UICorner", doiBaiBtn).CornerRadius = UDim.new(0, 6)

    local veBaiBtn = Instance.new("TextButton")
    veBaiBtn.Size = UDim2.new(0.49, -2, 1, 0)
    veBaiBtn.Position = UDim2.new(0.51, 2, 0, 0)
    veBaiBtn.BackgroundColor3 = Color3.fromRGB(48, 102, 96)
    veBaiBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    veBaiBtn.Text = "Ve Bai Dang Chon"
    veBaiBtn.Font = Enum.Font.GothamBold
    veBaiBtn.TextSize = 11
    veBaiBtn.Parent = hang2
    Instance.new("UICorner", veBaiBtn).CornerRadius = UDim.new(0, 6)

    veNgayBtn.MouseButton1Click:Connect(function()
        task.spawn(VeToVaChuyenMat)
    end)

    themBaiBtn.MouseButton1Click:Connect(function()
        local b = ThemBaiHoaHienTai()
        if b then
            State.TrangThaiHienTai = "Da luu: " .. b.ten .. " (" .. tostring(#Config.DanhSachBai) .. " bai)"
        end
    end)

    doiBaiBtn.MouseButton1Click:Connect(function()
        local b = ChuyenSangBaiKeTiep()
        if b then
            State.TrangThaiHienTai = "Bai chon: " .. b.ten
        end
    end)

    veBaiBtn.MouseButton1Click:Connect(function()
        QuayVeBaiDaChon()
    end)

    nutMo.MouseButton1Click:Connect(function()
        khung.Visible = not khung.Visible
    end)

    -- Keo tha khung tren ca cam ung (iPhone) va chuot
    local dragging, dragInput, dragStart, startPos
    khung.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = khung.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                end
            end)
        end
    end)
    khung.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            dragInput = input
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if input == dragInput and dragging then
            local delta = input.Position - dragStart
            khung.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end)

    -- Cap nhat dong trang thai theo thoi gian thuc
    task.spawn(function()
        while task.wait(0.35) do
            local pollen, cap, pct = LayThongTinTui()
            local tenTo = LayTenToHienTai()
            local tenBai = (Config.BaiDangChon and Config.BaiDangChon.ten) or "Chua luu"
            trangThaiLbl.Text = string.format(
                "Tui: %d/%d (%.1f%%) | To: %s\nBai: %s (%d bai) | %s",
                pollen, cap, pct, tenTo, tenBai, #Config.DanhSachBai, State.TrangThaiHienTai
            )
        end
    end)
end

TaoGiaoDien()

-- ==================== VONG LAP CHINH ====================

task.spawn(function()
    while task.wait(Config.DelayDao) do
        ThuClaimHiveNeuCan()

        if Config.TuDongVeToKhiDay and not State.DangVeTo then
            local _, _, pct = LayThongTinTui()
            if pct >= Config.NguongDayTui then
                VeToVaChuyenMat()
                continue
            end
        end

        if not State.DangVeTo then
            if Config.TuDongDao then
                DaoPhan()
            end
            TuDatSprinkler()
            TuDungVatPham()
            NhatTokenGan()
        end
    end
end)

print("[BSS-VN] Da khoi chay script tong hop thanh cong.")
