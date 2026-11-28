-- Script Chi Ve To & Chuyen Mat (Bee Swarm Simulator)
if _G.BSS_CHIVE_TO_LOADED then
    warn("[VE-TO] Script dang chay roi!")
    return
end
_G.BSS_CHIVE_TO_LOADED = true

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LocalPlayer = Players.LocalPlayer
local Events = ReplicatedStorage:WaitForChild("Events")
local PlayerHiveCommand = Events:FindFirstChild("PlayerHiveCommand")

local CaiDat = {
    TuDongVeKhiDay = true,
    NguongDay = 98,      -- % tui day thi ve to
    NguongXong = 2,      -- % con lai thi coi nhu chuyen xong
    DelayCheck = 0.5,
    ViTriCu = nil,
}

local DangVe = false

local function LayHRP()
    local char = LocalPlayer.Character
    return char and char:FindFirstChild("HumanoidRootPart")
end

local function LayPhanTramTui()
    local stats = LocalPlayer:FindFirstChild("CoreStats")
    if not stats then return 0 end
    local pollen = stats:FindFirstChild("Pollen")
    local cap = stats:FindFirstChild("Capacity")
    local p = pollen and tonumber(pollen.Value) or 0
    local c = (cap and tonumber(cap.Value) and tonumber(cap.Value) > 0) and tonumber(cap.Value) or 1
    return (p / c) * 100
end

local function LayViTriTo()
    local honeycombs = workspace:FindFirstChild("Honeycombs")
    local toCuaMinh = nil

    if honeycombs then
        local hiveObj = LocalPlayer:FindFirstChild("Honeycomb")
        if hiveObj and hiveObj.Value then
            if typeof(hiveObj.Value) == "Instance" then
                toCuaMinh = honeycombs:FindFirstChild(hiveObj.Value.Name) or hiveObj.Value
            end
        end

        if not toCuaMinh then
            for _, h in ipairs(honeycombs:GetChildren()) do
                local owner = h:FindFirstChild("Owner")
                if owner and owner:IsA("ObjectValue") and owner.Value == LocalPlayer then
                    toCuaMinh = h
                    break
                end
            end
        end

        if toCuaMinh then
            local spawnPos = toCuaMinh:FindFirstChild("SpawnPos")
            if spawnPos and spawnPos:IsA("CFrameValue") then
                return spawnPos.Value + Vector3.new(0, 3.5, 0)
            end
            local platform = toCuaMinh:FindFirstChild("Platform")
            if platform and platform.Value and platform.Value:IsA("BasePart") then
                return platform.Value.CFrame + Vector3.new(0, 3.5, 0)
            end
        end
    end

    local spawnDuPhong = LocalPlayer:FindFirstChild("SpawnPos")
    if spawnDuPhong and spawnDuPhong:IsA("CFrameValue") then
        return spawnDuPhong.Value + Vector3.new(0, 3.5, 0)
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

local function VeToChuyenMat()
    if DangVe then return end
    DangVe = true

    local hrp = LayHRP()
    if hrp then
        CaiDat.ViTriCu = hrp.CFrame
    end

    local viTriTo = LayViTriTo()
    if viTriTo then
        DichChuyen(viTriTo)
        task.wait(0.45)
        if PlayerHiveCommand and PlayerHiveCommand:IsA("RemoteEvent") then
            pcall(function()
                PlayerHiveCommand:FireServer("ToggleHoneyMaking")
            end)
        end
    end

    while CaiDat.TuDongVeKhiDay do
        if LayPhanTramTui() <= CaiDat.NguongXong then
            break
        end
        task.wait(0.5)
    end

    task.wait(0.35)
    if CaiDat.ViTriCu then
        DichChuyen(CaiDat.ViTriCu)
    end

    DangVe = false
end

-- Nut gon tren man hinh
local parentGui = (type(gethui) == "function" and gethui()) or LocalPlayer:WaitForChild("PlayerGui")
if parentGui:FindFirstChild("VeToGonUI") then
    parentGui.VeToGonUI:Destroy()
end

local sg = Instance.new("ScreenGui")
sg.Name = "VeToGonUI"
sg.ResetOnSpawn = false
sg.Parent = parentGui

local btnVeNgay = Instance.new("TextButton")
btnVeNgay.Size = UDim2.new(0, 110, 0, 34)
btnVeNgay.Position = UDim2.new(0, 12, 0.5, -40)
btnVeNgay.BackgroundColor3 = Color3.fromRGB(40, 90, 155)
btnVeNgay.TextColor3 = Color3.fromRGB(255, 255, 255)
btnVeNgay.Text = "Ve To Ngay"
btnVeNgay.Font = Enum.Font.GothamBold
btnVeNgay.TextSize = 12
btnVeNgay.Parent = sg
Instance.new("UICorner", btnVeNgay).CornerRadius = UDim.new(0, 8)

local btnAuto = Instance.new("TextButton")
btnAuto.Size = UDim2.new(0, 110, 0, 34)
btnAuto.Position = UDim2.new(0, 12, 0.5, 2)
btnAuto.TextColor3 = Color3.fromRGB(255, 255, 255)
btnAuto.Font = Enum.Font.GothamBold
btnAuto.TextSize = 11
btnAuto.Parent = sg
Instance.new("UICorner", btnAuto).CornerRadius = UDim.new(0, 8)

local function capNhatNutAuto()
    btnAuto.Text = "Tu Ve (" .. CaiDat.NguongDay .. "%): " .. (CaiDat.TuDongVeKhiDay and "BAT" or "TAT")
    btnAuto.BackgroundColor3 = CaiDat.TuDongVeKhiDay and Color3.fromRGB(38, 120, 65) or Color3.fromRGB(90, 40, 45)
end
capNhatNutAuto()

btnVeNgay.MouseButton1Click:Connect(function()
    task.spawn(VeToChuyenMat)
end)

btnAuto.MouseButton1Click:Connect(function()
    CaiDat.TuDongVeKhiDay = not CaiDat.TuDongVeKhiDay
    capNhatNutAuto()
end)

-- Vong lap kiem tra tui day
task.spawn(function()
    while task.wait(CaiDat.DelayCheck) do
        if CaiDat.TuDongVeKhiDay and not DangVe then
            if LayPhanTramTui() >= CaiDat.NguongDay then
                VeToChuyenMat()
            end
        end
    end
end)
