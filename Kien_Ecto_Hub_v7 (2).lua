--[[
    KIÊN HUB v7 - Auto Farm Vật Chất Kì Dị (Ectoplasm)
    Chưa test trong game. Tên NPC / remote có thể cần chỉnh khi game update.
]]

-------------------------------------------------- CẤU HÌNH
local GHOST_ID = "rbxassetid://113293358609922"   -- ảnh con ma
local LOGO_ID  = "rbxassetid://110412156058917"   -- logo Kiên

-- Âm thanh: script tự thử lần lượt, cái nào tải được thì dùng cái đó.
-- (muốn dùng âm thanh riêng thì dán vào SCARE_SOUND, ví dụ "rbxassetid://123456")
local SCARE_SOUND = ""
local SCARE_IDS = {                                -- tiếng hù lúc ma phóng ra
    "rbxassetid://6754147732", "rbxassetid://8819324666", "rbxassetid://6150329916",
    "rbxassetid://5870066590", "rbxassetid://150829983",  "rbxassetid://194068083",
    "rbxassetid://9117143977", "rbxassetid://1835337424",
}
local AMBIENT_IDS = {                              -- tiếng rùng rợn lúc ma bắt đầu hiện
    "rbxassetid://2893921424", "rbxassetid://7524653769", "rbxassetid://5201293422",
    "rbxassetid://1835337424", "rbxassetid://143382469",
}
if SCARE_SOUND ~= "" then table.insert(SCARE_IDS, 1, SCARE_SOUND) end

local FLY_SPEED  = 150     -- tốc độ bay của nhân vật
local BOAT_SPEED = 350     -- tốc độ thuyền
local BOAT_LIST  = {"PirateBrigade", "PirateSloop", "PirateBasic", "MarineBrigade", "MarineSloop", "MarineBasic", "BeastHunter"}
local ECTO_MOBS  = {"Ship Deckhand", "Ship Engineer", "Ship Steward", "Ship Officer"}

-- Tàu Ma đậu cạnh Graveyard (phía tây Kingdom of Rose). Toạ độ Graveyard lấy từ trí nhớ, chưa kiểm chứng.
local GRAVEYARD_WP  = Vector3.new(-5497, 0, -795)
-- Điểm vào BÊN TRONG Tàu Ma (khu vực riêng, rất xa bản đồ biển, KHÔNG phải chỗ để lái thuyền tới)
local SHIP_ENTRANCE = Vector3.new(923.21252441406, 126.9760055542, 32852.83203125)

-------------------------------------------------- SERVICES
local Players    = game:GetService("Players")
local RS         = game:GetService("ReplicatedStorage")
local TS         = game:GetService("TweenService")
local UIS        = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local VU         = game:GetService("VirtualUser")
local VIM        = game:GetService("VirtualInputManager")
local Content    = game:GetService("ContentProvider")
local lp = Players.LocalPlayer
if not game:IsLoaded() then game.Loaded:Wait() end
if not lp.Character then pcall(function() lp.CharacterAdded:Wait() end) end

local function notify(text)
    pcall(function()
        game:GetService("StarterGui"):SetCore("SendNotification", {Title = "Kiên Hub", Text = tostring(text):sub(1, 200), Duration = 6})
    end)
end
print("[KienHub] script đã chạy, đang tải giao diện...")
notify("Script đã chạy, đang tải...")

local function mk(class, props, parent)
    local o = Instance.new(class)
    for k, v in pairs(props) do o[k] = v end
    if parent then o.Parent = parent end
    return o
end

-- thử lần lượt PlayerGui -> gethui -> CoreGui; nơi nào gắn được (không bị chặn quyền) thì dùng
local function newGui(name, order)
    local gui = mk("ScreenGui", {
        Name = name, IgnoreGuiInset = true, ResetOnSpawn = false,
        DisplayOrder = order or 10, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    })
    local candidates = {
        function() return lp:WaitForChild("PlayerGui", 10) end,
        function() return gethui and gethui() end,
        function() return game:GetService("CoreGui") end,
    }
    for _, get in ipairs(candidates) do
        local ok, p = pcall(get)
        if ok and p then
            local ok2 = pcall(function() gui.Parent = p end)
            if ok2 and gui.Parent == p then return gui end
        end
    end
    warn("[KienHub] không gắn được giao diện vào đâu cả")
    return gui
end

local function tween(obj, t, props, style, dir)
    local tw = TS:Create(obj, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
    tw:Play()
    return tw
end

local PURPLE = Color3.fromRGB(170, 60, 255)
local CYAN   = Color3.fromRGB(60, 200, 255)
local function rainbow()
    return ColorSequence.new({
        ColorSequenceKeypoint.new(0, PURPLE), ColorSequenceKeypoint.new(0.5, CYAN), ColorSequenceKeypoint.new(1, PURPLE),
    })
end

-------------------------------------------------- TRẠNG THÁI
local State = {farm = false, weapon = "Melee", attacking = false, token = 0, useBoat = true, boatFails = 0}
local statusLabel
local function setStatus(t)
    if statusLabel then statusLabel.Text = "Trạng thái: " .. t end
end

-- chống AFK
lp.Idled:Connect(function()
    if State.antiAfk == false then return end
    pcall(function()
        VU:CaptureController()
        VU:ClickButton2(Vector2.new())
    end)
end)

-------------------------------------------------- ÂM THANH (tự chọn cái tải được)
-- Âm thanh đặt trong SoundService để chắc chắn nghe được; thử tất cả ID cùng lúc, lấy cái tải được đầu tiên
local SoundService = game:GetService("SoundService")
local function loadFirstSound(ids, volume)
    local list = {}
    for i, id in ipairs(ids) do
        list[i] = mk("Sound", {SoundId = id, Volume = volume, Name = "KienSnd" .. i}, SoundService)
    end
    task.spawn(function() pcall(function() Content:PreloadAsync(list) end) end)
    local found
    local t0 = tick()
    while not found and tick() - t0 < 2.5 do
        for _, s in ipairs(list) do
            if s.IsLoaded and s.TimeLength > 0 then found = s break end
        end
        if not found then task.wait(0.05) end
    end
    for _, s in ipairs(list) do if s ~= found then s:Destroy() end end
    return found
end
local function play(s) if s then pcall(function() s.TimePosition = 0 s:Play() end) end end

-------------------------------------------------- INTRO
local function playIntro(done)
    local gui = newGui("KienIntro", 1000000)
    local W = Color3.new(1, 1, 1)

    -- nền / flash toàn màn hình
    local flash = mk("Frame", {
        Size = UDim2.fromScale(1, 1), BackgroundColor3 = W, BackgroundTransparency = 1,
        BorderSizePixel = 0, ZIndex = 1,
    }, gui)

    -- vignette 4 cạnh
    local vig = {}
    local function edge(pos, anchor, size, rot)
        local f = mk("Frame", {
            AnchorPoint = anchor, Position = pos, Size = size, BackgroundColor3 = Color3.new(0, 0, 0),
            BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 2,
        }, gui)
        mk("UIGradient", {
            Rotation = rot,
            Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1)}),
        }, f)
        table.insert(vig, f)
    end
    edge(UDim2.fromScale(0.5, 0), Vector2.new(0.5, 0), UDim2.fromScale(1, 0.35), 90)
    edge(UDim2.fromScale(0.5, 1), Vector2.new(0.5, 1), UDim2.fromScale(1, 0.35), 270)
    edge(UDim2.fromScale(0, 0.5), Vector2.new(0, 0.5), UDim2.fromScale(0.3, 1), 0)
    edge(UDim2.fromScale(1, 0.5), Vector2.new(1, 0.5), UDim2.fromScale(0.3, 1), 180)

    local function mkGhost(z, tint)
        return mk("ImageLabel", {
            AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromScale(0.3, 0.5), BackgroundTransparency = 1, Image = GHOST_ID,
            ScaleType = Enum.ScaleType.Fit, ImageTransparency = 1, ImageColor3 = tint or W, ZIndex = z,
        }, gui)
    end
    local ghostR = mkGhost(4, Color3.fromRGB(255, 40, 40))   -- lớp lệch màu đỏ
    local ghostC = mkGhost(4, Color3.fromRGB(40, 220, 255))  -- lớp lệch màu xanh
    local ghost  = mkGhost(5)

    -- thanh nhiễu glitch
    local bars = {}
    for i = 1, 5 do
        bars[i] = mk("Frame", {
            Size = UDim2.fromScale(1, 0.02), BackgroundColor3 = W, BackgroundTransparency = 1,
            BorderSizePixel = 0, ZIndex = 6,
        }, gui)
    end

    -- logo + vòng sáng + thanh load (tạo sẵn, ẩn)
    local ring = mk("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.38),
        Size = UDim2.fromOffset(270, 270), BackgroundTransparency = 1, Visible = false, ZIndex = 7,
    }, gui)
    mk("UICorner", {CornerRadius = UDim.new(1, 0)}, ring)
    local ringStroke = mk("UIStroke", {Thickness = 4, Color = W}, ring)
    local ringGrad = mk("UIGradient", {Color = rainbow()}, ringStroke)

    local logo = mk("ImageLabel", {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.38),
        Size = UDim2.fromOffset(220, 220), BackgroundTransparency = 1, Image = LOGO_ID,
        Visible = false, ZIndex = 8,
    }, gui)

    local barBg = mk("Frame", {
        AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.38, 165),
        Size = UDim2.fromOffset(380, 14), BackgroundColor3 = Color3.fromRGB(35, 35, 45),
        BorderSizePixel = 0, Visible = false, ZIndex = 8,
    }, gui)
    mk("UICorner", {CornerRadius = UDim.new(1, 0)}, barBg)
    local barStroke = mk("UIStroke", {Thickness = 1.5, Color = PURPLE}, barBg)
    local fill = mk("Frame", {
        Size = UDim2.fromScale(0, 1), BackgroundColor3 = W, BorderSizePixel = 0, ZIndex = 9,
    }, barBg)
    mk("UICorner", {CornerRadius = UDim.new(1, 0)}, fill)
    local fillGrad = mk("UIGradient", {Color = rainbow(), Offset = Vector2.new(-1, 0)}, fill)

    local pct = mk("TextLabel", {
        AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.38, 188),
        Size = UDim2.fromOffset(200, 26), BackgroundTransparency = 1, Font = Enum.Font.GothamBold,
        TextSize = 20, TextColor3 = W, Text = "0%", Visible = false, ZIndex = 8,
    }, gui)
    local title = mk("TextLabel", {
        AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.38, 222),
        Size = UDim2.fromOffset(400, 30), BackgroundTransparency = 1, Font = Enum.Font.GothamBlack,
        TextSize = 26, TextColor3 = W, Text = "", Visible = false, ZIndex = 8,
    }, gui)
    mk("UIGradient", {Color = rainbow()}, title)

    -- tải âm thanh ở luồng riêng
    local amb, sting
    local loaded = false
    task.spawn(function()
        pcall(function() Content:PreloadAsync({ghost, logo}) end)
        amb = loadFirstSound(AMBIENT_IDS, 4)
        sting = loadFirstSound(SCARE_IDS, 10)
        loaded = true
    end)

    -- 1) màn hình sáng lên
    tween(flash, 0.5, {BackgroundTransparency = 0}).Completed:Wait()
    task.wait(0.1)
    -- 2) tối dần, vignette hiện
    tween(flash, 0.5, {BackgroundColor3 = Color3.new(0, 0, 0)})
    for _, v in ipairs(vig) do tween(v, 0.8, {BackgroundTransparency = 0}) end
    task.wait(0.5)
    local t0 = tick()
    while not loaded and tick() - t0 < 3.5 do task.wait() end
    task.wait(0.1)

    -- 3) ma xuất hiện từ từ + tiếng rùng rợn
    play(amb or sting)
    local T = 1.3   -- ma hiện nhanh hơn (trước là 3.8)
    t0 = tick()
    while true do
        local a = (tick() - t0) / T
        if a >= 1 then break end
        local fl = (math.random() < 0.12) and 0.35 or 0
        ghost.ImageTransparency = math.clamp(1 - 0.7 * a + fl, 0, 1)
        ghost.Size = UDim2.fromScale(0.3 + 0.1 * a, 0.5 + 0.15 * a)
        ghost.Position = UDim2.fromScale(0.5 + math.sin(tick() * 2) * 0.004, 0.5 + math.cos(tick() * 1.7) * 0.004)
        RunService.Heartbeat:Wait()
    end

    -- 4) hù bất ngờ: flash đỏ, phóng to, lệch màu, rung, nhiễu
    flash.BackgroundColor3 = Color3.fromRGB(255, 0, 0)
    flash.BackgroundTransparency = 0.15
    tween(flash, 0.45, {BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0})
    play(sting or amb)
    ghost.ImageTransparency = 0
    ghostR.ImageTransparency, ghostC.ImageTransparency = 0.45, 0.45
    for _, g in ipairs({ghost, ghostR, ghostC}) do
        tween(g, 0.25, {Size = UDim2.fromScale(1.25, 1.6)}, Enum.EasingStyle.Back)
    end
    t0 = tick()
    while tick() - t0 < 0.85 do
        local function jit(n) return math.random(-n, n) / 1000 end
        ghost.Position  = UDim2.fromScale(0.5 + jit(18), 0.5 + jit(18))
        ghostR.Position = UDim2.fromScale(0.5 + jit(18) - 0.015, 0.5 + jit(18))
        ghostC.Position = UDim2.fromScale(0.5 + jit(18) + 0.015, 0.5 + jit(18))
        for _, b in ipairs(bars) do
            if math.random() < 0.5 then
                b.Position = UDim2.fromScale(0, math.random())
                b.Size = UDim2.fromScale(1, math.random(5, 40) / 1000)
                b.BackgroundColor3 = (math.random() < 0.5) and Color3.new(0, 0, 0) or Color3.fromRGB(255, 30, 30)
                b.BackgroundTransparency = math.random(30, 80) / 100
            else
                b.BackgroundTransparency = 1
            end
        end
        task.wait(0.04)
    end
    for _, b in ipairs(bars) do b.BackgroundTransparency = 1 end
    for _, g in ipairs({ghost, ghostR, ghostC}) do tween(g, 0.4, {ImageTransparency = 1}) end

    -- 5) logo hiện LIỀN + thanh load %
    logo.Visible, ring.Visible, barBg.Visible, pct.Visible, title.Visible = true, true, true, true, true
    ghost:Destroy() ghostR:Destroy() ghostC:Destroy()

    local spin = RunService.RenderStepped:Connect(function()
        ringGrad.Rotation = (ringGrad.Rotation + 5) % 360
    end)
    TS:Create(logo, TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
        {Size = UDim2.fromOffset(238, 238)}):Play()
    TS:Create(fillGrad, TweenInfo.new(1.2, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1),
        {Offset = Vector2.new(1, 0)}):Play()

    local name = "KIÊN HUB"
    task.spawn(function()
        for i = 1, #name do
            title.Text = name:sub(1, i)
            task.wait(0.12)
        end
    end)

    for i = 0, 100 do
        fill.Size = UDim2.fromScale(i / 100, 1)
        pct.Text = i .. "%"
        task.wait(math.random() < 0.08 and 0.08 or 0.02)
    end
    task.wait(0.35)

    -- 6) flash trắng rồi mờ dần, vào menu
    flash.BackgroundColor3 = W
    tween(flash, 0.2, {BackgroundTransparency = 0.3})
    task.wait(0.2)
    tween(flash, 0.7, {BackgroundTransparency = 1})
    tween(logo, 0.6, {ImageTransparency = 1})
    tween(ringStroke, 0.6, {Transparency = 1})
    tween(barBg, 0.6, {BackgroundTransparency = 1})
    tween(barStroke, 0.6, {Transparency = 1})
    tween(fill, 0.6, {BackgroundTransparency = 1})
    tween(pct, 0.6, {TextTransparency = 1})
    tween(title, 0.6, {TextTransparency = 1})
    for _, v in ipairs(vig) do tween(v, 0.6, {BackgroundTransparency = 1}) end
    task.wait(0.75)
    spin:Disconnect()
    gui:Destroy()
    done()
end

-------------------------------------------------- HÀM HỖ TRỢ GAME
local function hrp() local c = lp.Character return c and c:FindFirstChild("HumanoidRootPart") end
local function hum() local c = lp.Character return c and c:FindFirstChildOfClass("Humanoid") end

local _remotes = RS:WaitForChild("Remotes", 15)
local CommF = _remotes and _remotes:WaitForChild("CommF_", 15)
if not CommF then
    warn("[KienHub] không thấy CommF_ (có thể sai game / chưa load xong)")
    CommF = {InvokeServer = function() end}
end

-- CÀI ĐẶT (chỉnh được trong menu)
local S = {
    flySpeed = FLY_SPEED, boatSpeed = BOAT_SPEED,
    fastAttack = true, attackRate = 0.036,
    skillsOn = false, skills = {Z = true, X = true, C = false, V = false, F = false}, skillDelay = 0.4,
    bring = true, bringCount = 6, bringRange = 300, hover = 10,
    haki = true, attackRange = 60, noclip = true,
}

-- noclip nhân vật khi farm
RunService.Stepped:Connect(function()
    if State.farm and S.noclip and lp.Character then
        for _, p in ipairs(lp.Character:GetDescendants()) do
            if p:IsA("BasePart") then p.CanCollide = false end
        end
    end
end)

-- giữ nhân vật đứng yên giữa không trung
local hold
local function holdOn()
    local r = hrp()
    if not r then return end
    if hold and hold.Parent == r then return end
    hold = mk("BodyVelocity", {Velocity = Vector3.zero, MaxForce = Vector3.new(1e9, 1e9, 1e9)}, r)
end
local function holdOff()
    if hold then hold:Destroy() hold = nil end
end

-- bay mượt từng khung hình
local function flyTo(cf, speed)
    local r = hrp()
    if not r then return end
    holdOn()
    speed = speed or S.flySpeed
    local dest = cf.Position
    while State.farm do
        local dt = RunService.Heartbeat:Wait()
        r = hrp()
        if not r then return end
        local diff = dest - r.Position
        if diff.Magnitude < 1 then break end
        local stepLen = math.min(speed * dt, diff.Magnitude)
        local rot = r.CFrame - r.CFrame.Position
        r.CFrame = CFrame.new(r.Position + diff.Unit * stepLen) * rot
        r.AssemblyLinearVelocity = Vector3.zero
    end
end

local function inInterior()
    local r = hrp()
    return r and r.Position.Z > 30000
end

local function shipMobs()
    local list = {}
    local folder = workspace:FindFirstChild("Enemies")
    if not folder then return list end
    for _, e in ipairs(folder:GetChildren()) do
        local h = e:FindFirstChildOfClass("Humanoid")
        if h and h.Health > 0 and table.find(ECTO_MOBS, e.Name) and e:FindFirstChild("HumanoidRootPart") then
            table.insert(list, e)
        end
    end
    return list
end

-------------------------------------------------- THUYỀN
local function myBoat()
    local h = hum()
    if h and h.SeatPart then
        local m = h.SeatPart:FindFirstAncestorOfClass("Model")
        if m and m.Parent == workspace:FindFirstChild("Boats") then return m end
    end
    local boats = workspace:FindFirstChild("Boats")
    if not boats then return end
    for _, b in ipairs(boats:GetChildren()) do
        local o = b:FindFirstChild("Owner")
        if o and (o.Value == lp or tostring(o.Value) == lp.Name) then return b end
    end
end

-- quét NPC bán thuyền GẦN NHẤT
local function nearestBoatDealer()
    local r = hrp()
    local npcs = workspace:FindFirstChild("NPCs")
    if not (r and npcs) then return end
    local best, bd = nil, math.huge
    for _, n in ipairs(npcs:GetChildren()) do
        local nm = n.Name:lower()
        if nm:find("boat") and (nm:find("dealer") or nm:find("seller")) then
            local ok, pos = pcall(function() return n:GetPivot().Position end)
            if ok and Vector3.new(pos.X, 0, pos.Z).Magnitude > 50 then -- bỏ NPC chưa load (ở gốc toạ độ)
                local d = (pos - r.Position).Magnitude
                if d < bd then best, bd = n, d end
            end
        end
    end
    return best, bd
end

local function fmt(v) return string.format("%d,%d,%d", math.floor(v.X), math.floor(v.Y), math.floor(v.Z)) end

local function excluded(d)
    local c = lp.Character
    if c and d:IsDescendantOf(c) then return true end
    for _, nm in ipairs({"Enemies", "Characters", "Boats", "NPCs"}) do
        local f = workspace:FindFirstChild(nm)
        if f and d:IsDescendantOf(f) then return true end
    end
    return false
end

-- quét TOÀN BẢN ĐỒ tìm Tàu Ma (tên chứa haunted / ghost / cursed, nếu không có thì tên chứa "ship")
-- trả về: vị trí, tên, khoảng cách
local function findShip()
    local r = hrp()
    local from = r and r.Position or Vector3.zero
    local A, Ad, An = nil, math.huge, nil
    local B, Bd, Bn = nil, math.huge, nil
    local list, n = {}, 0
    for _, d in ipairs(workspace:GetDescendants()) do
        n += 1
        if n % 3000 == 0 then task.wait() end
        if d:IsA("Model") then
            local nm = d.Name:lower()
            local k1 = nm:find("haunted", 1, true) or nm:find("ghost", 1, true) or nm:find("cursed", 1, true)
            local k2 = nm:find("ship", 1, true)
            if (k1 or k2) and not excluded(d) then
                local ok, pos = pcall(function() return d:GetPivot().Position end)
                if ok and math.abs(pos.Z) < 20000 and math.abs(pos.X) < 20000 then
                    table.insert(list, d.Name .. " @ " .. fmt(pos))
                    local dist = (pos - from).Magnitude
                    if k1 and dist < Ad then A, Ad, An = pos, dist, d.Name end
                    if k2 and dist < Bd then B, Bd, Bn = pos, dist, d.Name end
                end
            end
        end
    end
    if #list > 0 then print("[KienHub] ứng viên Tàu Ma:\n" .. table.concat(list, "\n")) end
    if A then return A, An, Ad end
    return B, Bn, Bd
end

-- tìm cổng / cửa gần Tàu Ma
local function findDoor(shipPos)
    local best, bd = nil, math.huge
    local n = 0
    for _, d in ipairs(workspace:GetDescendants()) do
        n += 1
        if n % 3000 == 0 then task.wait() end
        if d:IsA("BasePart") then
            local nm = d.Name:lower()
            if nm:find("door", 1, true) or nm:find("entrance", 1, true) or nm:find("portal", 1, true) or nm:find("gate", 1, true) then
                local dist = (d.Position - shipPos).Magnitude
                if dist < 400 and dist < bd and not excluded(d) then best, bd = d, dist end
            end
        end
    end
    return best
end

local function getOnBoat()
    local boat = myBoat()
    if boat then return boat end

    setStatus("Quét NPC bán thuyền gần nhất...")
    local dealer, dist = nearestBoatDealer()
    if not dealer then
        setStatus("Không quét thấy NPC bán thuyền gần đây")
        task.wait(1.5)
        return
    end

    setStatus(string.format("Bay tới %s (%d studs)...", dealer.Name, dist))
    flyTo(dealer:GetPivot() * CFrame.new(0, 3, 4), S.flySpeed)
    if not State.farm then return end
    holdOff()
    task.wait(0.5)

    for _, name in ipairs(BOAT_LIST) do
        if not State.farm then return end
        setStatus("Mua thuyền: " .. name)
        pcall(function() CommF:InvokeServer("BuyBoat", name) end)
        for _ = 1, 6 do
            boat = myBoat()
            if boat then return boat end
            task.wait(0.4)
        end
    end

    setStatus("Mua thuyền thất bại - hãy tự mua 1 thuyền, script sẽ tự dùng")
    for _ = 1, 15 do
        if not State.farm then return end
        boat = myBoat()
        if boat then return boat end
        task.wait(1)
    end
end

-- điều khiển thuyền bằng lực vật lý (client sở hữu nên server nhận vị trí, không bị kéo ngược)
local function makeDriver(boat, seat)
    local d = {mode = "physics", vel = Vector3.zero}
    local restore, collide = {}, {}

    local bv = mk("BodyVelocity", {MaxForce = Vector3.new(1e10, 1e10, 1e10), Velocity = Vector3.zero}, seat)
    local bg = mk("BodyGyro", {MaxTorque = Vector3.new(1e10, 1e10, 1e10), P = 20000, D = 1000, CFrame = seat.CFrame}, seat)

    for _, o in ipairs(boat:GetDescendants()) do
        if o:IsA("BasePart") then
            collide[o] = o.CanCollide
            o.CanCollide = false -- thuyền đi xuyên tường
        elseif o ~= bv and o ~= bg then
            if o:IsA("BodyVelocity") or o:IsA("BodyPosition") then
                table.insert(restore, {o, "MaxForce", o.MaxForce})
                o.MaxForce = Vector3.zero
            elseif o:IsA("BodyGyro") then
                table.insert(restore, {o, "MaxTorque", o.MaxTorque})
                o.MaxTorque = Vector3.zero
            elseif o:IsA("BodyForce") then
                table.insert(restore, {o, "Force", o.Force})
                o.Force = Vector3.zero
            elseif o:IsA("LinearVelocity") or o:IsA("VectorForce") or o:IsA("AlignPosition") or o:IsA("AlignOrientation") then
                table.insert(restore, {o, "Enabled", o.Enabled})
                o.Enabled = false
            end
        end
    end

    function d.step(targetVel, faceCF, dt)
        d.vel = d.vel:Lerp(targetVel, 1 - math.exp(-6 * dt))
        bv.Velocity = d.vel
        pcall(function() seat.AssemblyLinearVelocity = d.vel end)
        if faceCF then bg.CFrame = faceCF end
        if d.mode == "cframe" then
            -- KHÔNG anchor (anchor làm server không thấy thuyền di chuyển -> bị kéo ngược)
            boat:PivotTo(boat:GetPivot() + d.vel * dt)
        end
        -- đã ra lệnh chạy mà thuyền không nhúc nhích -> chuyển sang dịch chuyển trực tiếp
        if d.mode == "physics" and targetVel.Magnitude > 50 then
            local now = tick()
            if not d.t0 then
                d.t0, d.p0 = now, seat.Position
            elseif now - d.t0 > 2 then
                if (seat.Position - d.p0).Magnitude < 5 then d.mode = "cframe" end
                d.t0 = nil
            end
        end
    end

    function d.cleanup()
        bv:Destroy()
        bg:Destroy()
        for p, c in pairs(collide) do pcall(function() p.CanCollide = c end) end
        for _, r in ipairs(restore) do pcall(function() r[1][r[2]] = r[3] end) end
    end
    return d
end

-- quét tàu -> mua/lấy thuyền -> lái (xuyên tường, giữ độ cao biển) tới Tàu Ma
-- trả về: ok, vị trí cập bến, vị trí tàu
local function runBoat()
    setStatus("Quét tìm Tàu Ma...")
    local shipPos, shipName, shipDist
    if State.shipPos then
        shipPos, shipName = State.shipPos, State.shipName
        local rr = hrp()
        shipDist = rr and (shipPos - rr.Position).Magnitude or 0
    else
        shipPos, shipName, shipDist = findShip()
        if shipPos then State.shipPos, State.shipName = shipPos, shipName end
    end
    if shipPos then
        setStatus(string.format("Thấy %s cách %d studs", shipName, math.floor(shipDist)))
    else
        setStatus("Không thấy Tàu Ma trong bản đồ - đi theo toạ độ Graveyard")
    end
    task.wait(0.8)

    local boat = getOnBoat()
    if not boat or not State.farm then return false end
    local seat = boat:FindFirstChildWhichIsA("VehicleSeat", true)
    if not seat then return false end
    pcall(function() seat.MaxSpeed = S.boatSpeed end)

    holdOff()
    setStatus("Lên thuyền...")
    local r = hrp()
    if r then r.CFrame = seat.CFrame * CFrame.new(0, 2, 0) end
    task.wait(0.7)

    local driver = makeDriver(boat, seat)
    local baseY = seat.Position.Y
    local lastSit = 0

    local function keepSeated()
        local h = hum()
        if h and h.SeatPart ~= seat and tick() - lastSit > 1 then
            lastSit = tick()
            local rr = hrp()
            if rr then rr.CFrame = seat.CFrame * CFrame.new(0, 2, 0) end
        end
    end

    local function sailTo(target, stop, label)
        setStatus(label)
        while State.farm do
            local dt = RunService.Heartbeat:Wait()
            keepSeated()
            local p = seat.Position
            local flat = Vector3.new(target.X - p.X, 0, target.Z - p.Z)
            if flat.Magnitude < stop then return true end
            local vy = math.clamp((baseY - p.Y) * 4, -80, 80) -- giữ nguyên độ cao mặt biển
            driver.step(flat.Unit * S.boatSpeed + Vector3.new(0, vy, 0),
                CFrame.lookAt(p, Vector3.new(target.X, p.Y, target.Z)), dt)
        end
        return false
    end

    local function brake(sec)
        local t0 = tick()
        while tick() - t0 < sec and State.farm do
            local dt = RunService.Heartbeat:Wait()
            keepSeated()
            driver.step(Vector3.zero, nil, dt)
        end
    end

    local ok, err = pcall(function()
        if shipPos then
            if not sailTo(shipPos, 100, "Lái thuyền tới " .. tostring(shipName) .. " (tốc độ " .. S.boatSpeed .. ")...") then return end
        else
            if not sailTo(GRAVEYARD_WP, 150, "Lái thuyền tới Graveyard...") then return end
            brake(0.8)
            setStatus("Quét lại Tàu Ma...")
            local scanning = true
            task.spawn(function()
                shipPos, shipName = findShip()
                scanning = false
            end)
            while scanning and State.farm do
                local dt = RunService.Heartbeat:Wait()
                keepSeated()
                driver.step(Vector3.zero, nil, dt)
            end
            if shipPos and State.farm then
                sailTo(shipPos, 100, "Lái thuyền tới " .. tostring(shipName) .. "...")
            end
        end
        brake(1.2) -- dừng hẳn để server cập nhật đúng vị trí trước khi nhảy
    end)
    if not ok then warn("[KienHub] boat:", err) end

    local arrive = seat.Position
    driver.cleanup()
    return State.farm and ok, arrive, shipPos
end

-- nhảy khỏi thuyền, bay lên, tìm cửa Tàu Ma rồi chui vào
local function enterShip(shipPos)
    local h = hum()
    if h and h.Sit then
        h.Sit = false
        h.Jump = true
        task.wait(0.4)
    end
    holdOn()

    local function tryEntrance(n)
        for _ = 1, n do
            if not State.farm then return false end
            pcall(function() CommF:InvokeServer("requestEntrance", SHIP_ENTRANCE) end)
            for _ = 1, 6 do
                task.wait(0.4)
                if inInterior() then return true end
            end
        end
        return false
    end

    if shipPos then
        setStatus("Nhảy khỏi thuyền, bay lên...")
        local r = hrp()
        if r then flyTo(r.CFrame * CFrame.new(0, 45, 0)) end
        if inInterior() then return true end

        local door = findDoor(shipPos)
        if door and State.farm then
            setStatus("Bay vào cửa: " .. door.Name)
            flyTo(door.CFrame * CFrame.new(0, 3, 0))
            task.wait(0.5)
            if inInterior() then return true end
            local r2 = hrp()
            if r2 then r2.CFrame = door.CFrame end -- đứng đè lên cửa để kích hoạt
            task.wait(0.8)
            if inInterior() then return true end
        end

        if State.farm then
            flyTo(CFrame.new(shipPos + Vector3.new(0, 60, 0)))
            setStatus("Chui vào Tàu Ma...")
            if tryEntrance(2) then return true end
        end
    end

    setStatus("Chui vào Tàu Ma...")
    if tryEntrance(3) then return true end
    setStatus("Chưa vào được tàu - thử lại...")
    State.shipPos = nil -- quét lại tàu lần sau
    return false
end

-------------------------------------------------- VŨ KHÍ + ĐÁNH
local function wantedWeapon()
    return S.skillsOn and "Blox Fruit" or State.weapon
end

local function equipWeapon()
    local c, h = lp.Character, hum()
    if not (c and h) then return end
    local want = wantedWeapon()
    local cur = c:FindFirstChildOfClass("Tool")
    if cur and cur.ToolTip == want then return end
    for _, t in ipairs(lp.Backpack:GetChildren()) do
        if t:IsA("Tool") and t.ToolTip == want then
            h:EquipTool(t)
            return
        end
    end
end

-- FAST ATTACK (lấy từ bản lớn): RegisterAttack + RegisterHit + remote xác thực (validator)
local _modules = RS:WaitForChild("Modules", 15)
local NetMod = _modules and _modules:WaitForChild("Net", 15)
if not NetMod then warn("[KienHub] không thấy Modules.Net - Fast Attack sẽ không hoạt động") end
local RegisterAttack = NetMod and NetMod:FindFirstChild("RE/RegisterAttack")
local RegisterHit
do
    local ok, mod = false, nil
    if NetMod then ok, mod = pcall(require, NetMod) end
    if ok and type(mod) == "table" and mod.RemoteEvent then
        local ok2, re = pcall(function() return mod:RemoteEvent("RegisterHit", true) end)
        if ok2 and typeof(re) == "Instance" then RegisterHit = re end
    end
    RegisterHit = RegisterHit or (NetMod and NetMod:FindFirstChild("RE/RegisterHit"))
end

local ValidatorRemote, ValidatorId
local function scanValidator(container)
    if not container then return end
    for _, x in ipairs(container:GetChildren()) do
        if x:IsA("RemoteEvent") and x:GetAttribute("Id") then
            ValidatorRemote, ValidatorId = x, x:GetAttribute("Id")
        end
    end
    container.ChildAdded:Connect(function(x)
        if x:IsA("RemoteEvent") and x:GetAttribute("Id") then
            ValidatorRemote, ValidatorId = x, x:GetAttribute("Id")
        end
    end)
end
for _, nm in ipairs({"Util", "Common", "Remotes", "Assets", "FX"}) do
    pcall(scanValidator, RS:FindFirstChild(nm))
end

local function sendValidator(gather)
    if not ValidatorRemote or #gather < 1 then return end
    local head = gather[1][1] and gather[1][1]:FindFirstChild("Head")
    if not head then return end
    local ok, seed = pcall(function() return NetMod.seed:InvokeServer() end)
    local n = math.floor(workspace:GetServerTimeNow() / 10 % 10) + 1
    pcall(function()
        ValidatorRemote:FireServer(
            ("RE/RegisterHit"):gsub(".", function(s) return string.char(bit32.bxor(s:byte(), n)) end),
            bit32.bxor(ValidatorId + 909090, (ok and seed or 0) * 2),
            head,
            gather
        )
    end)
end

local function fastHit()
    local c = lp.Character
    if not (c and c:FindFirstChildOfClass("Tool")) then return end
    local folder = workspace:FindFirstChild("Enemies")
    local r = hrp()
    if not (folder and r and RegisterAttack and RegisterHit) then return end
    local parts = {}
    for _, e in ipairs(folder:GetChildren()) do
        local h = e:FindFirstChildOfClass("Humanoid")
        local er = e:FindFirstChild("HumanoidRootPart")
        if h and er and h.Health > 0 and (er.Position - r.Position).Magnitude <= S.attackRange then
            local part = e:FindFirstChild("Head") or e.PrimaryPart or er
            parts[#parts + 1] = {e, part}
        end
    end
    if #parts < 1 then return end
    pcall(function() RegisterAttack:FireServer(S.attackRate) end)
    pcall(function() RegisterHit:FireServer(parts[1][2], parts, {}) end)
    sendValidator(parts)
end

-- luồng đánh nhanh
task.spawn(function()
    while true do
        if State.farm and State.attacking and S.fastAttack then
            pcall(fastHit)
            task.wait(S.attackRate)
        else
            task.wait(0.2)
        end
    end
end)

-- luồng click thường (đánh bình thường song song)
task.spawn(function()
    while true do
        if State.farm and State.attacking then
            local tool = lp.Character and lp.Character:FindFirstChildOfClass("Tool")
            if tool and not S.skillsOn then pcall(function() tool:Activate() end) end
            task.wait(0.25)
        else
            task.wait(0.3)
        end
    end
end)

-- luồng đánh bằng chiêu Trái Quỷ (Z X C V F)
local function pressKey(name)
    local kc = Enum.KeyCode[name]
    if not kc then return end
    pcall(function()
        VIM:SendKeyEvent(true, kc, false, game)
        task.wait(0.05)
        VIM:SendKeyEvent(false, kc, false, game)
    end)
end
task.spawn(function()
    while true do
        if State.farm and State.attacking and S.skillsOn then
            equipWeapon()
            local c = workspace.CurrentCamera.ViewportSize / 2
            pcall(function() VIM:SendMouseMoveEvent(c.X, c.Y, game) end)
            for _, key in ipairs({"Z", "X", "C", "V", "F"}) do
                if not (State.farm and State.attacking and S.skillsOn) then break end
                if S.skills[key] then
                    pressKey(key)
                    task.wait(S.skillDelay)
                end
            end
            task.wait(0.1)
        else
            task.wait(0.3)
        end
    end
end)

-------------------------------------------------- GOM QUÁI + ĐÁNH
local function clearBring()
    local folder = workspace:FindFirstChild("Enemies")
    if not folder then return end
    for _, e in ipairs(folder:GetChildren()) do
        local r = e:FindFirstChild("HumanoidRootPart")
        if r then
            for _, n in ipairs({"KienBP", "KienBG"}) do
                local m = r:FindFirstChild(n)
                if m then m:Destroy() end
            end
        end
    end
end

-- gom tối đa S.bringCount con về điểm G (mỗi con có BodyPosition riêng, xếp vòng tròn nhỏ)
local function bringMobs(live, G)
    table.sort(live, function(a, b)
        return (a.HumanoidRootPart.Position - G).Magnitude < (b.HumanoidRootPart.Position - G).Magnitude
    end)
    local n = math.min(S.bringCount, #live)
    for i, m in ipairs(live) do
        local mr = m:FindFirstChild("HumanoidRootPart")
        local mh = m:FindFirstChildOfClass("Humanoid")
        if mr and mh then
            local bp, bg = mr:FindFirstChild("KienBP"), mr:FindFirstChild("KienBG")
            if i <= n and (mr.Position - G).Magnitude <= S.bringRange + 100 then
                if not bp then
                    bp = mk("BodyPosition", {Name = "KienBP", MaxForce = Vector3.new(1e7, 1e7, 1e7), P = 500000, D = 5000}, mr)
                    bg = mk("BodyGyro", {Name = "KienBG", MaxTorque = Vector3.new(1e6, 1e6, 1e6), P = 10000, D = 1000}, mr)
                end
                local ang = (i / n) * math.pi * 2
                local off = (n > 1) and Vector3.new(math.cos(ang) * 2.5, 0, math.sin(ang) * 2.5) or Vector3.zero
                bp.Position = G + off
                bg.CFrame = CFrame.new(G)
                mr.CanCollide = false
                mr.AssemblyLinearVelocity = Vector3.zero
                mh.WalkSpeed = 0
            else
                if bp then bp:Destroy() end
                if bg then bg:Destroy() end
            end
        end
    end
end

local function combat(mobs)
    local r = hrp()
    if not r then return end

    pcall(function() sethiddenproperty(lp, "SimulationRadius", math.huge) end)
    pcall(function() lp.MaximumSimulationRadius = math.huge end)

    if S.haki then
        pcall(function()
            if lp.Character and not lp.Character:FindFirstChild("HasBuso") then
                CommF:InvokeServer("Buso")
            end
        end)
    end

    local lead, bd = nil, math.huge
    for _, m in ipairs(mobs) do
        local d = (m.HumanoidRootPart.Position - r.Position).Magnitude
        if d < bd then lead, bd = m, d end
    end
    local G = lead.HumanoidRootPart.Position -- điểm gom = chỗ con quái gần nhất đang đứng
    local top = G + Vector3.new(0, S.hover, 0)
    if (r.Position - top).Magnitude > 40 then
        State.attacking = false
        setStatus("Bay tới quái...")
        flyTo(CFrame.new(top), S.flySpeed)
    end

    holdOn()
    State.attacking = true
    local t0 = tick()
    while State.farm and tick() - t0 < 3 do
        local live = shipMobs()
        if #live == 0 then break end
        setStatus(string.format("Đánh %d quái (gom %d)", #live, S.bring and math.min(S.bringCount, #live) or 0))
        equipWeapon()

        local rr = hrp()
        if not rr then break end
        local P = G + Vector3.new(0, S.hover, 0) -- đứng trên đầu quái, quái ở dưới không với tới
        rr.CFrame = CFrame.lookAt(P, Vector3.new(G.X + 0.01, P.Y, G.Z))
        rr.AssemblyLinearVelocity = Vector3.zero

        if S.bring then bringMobs(live, G) end

        local cam = workspace.CurrentCamera
        cam.CFrame = CFrame.lookAt(cam.CFrame.Position, G)
        RunService.Heartbeat:Wait()
    end
    clearBring()
end

-------------------------------------------------- VÒNG LẶP FARM
local function step()
    if game.PlaceId == 2753915549 or game.PlaceId == 7449423635 then
        setStatus("Cần ở Sea 2 để farm vật chất kì dị")
        task.wait(2)
        return
    end

    local mobs = shipMobs()
    if #mobs > 0 then
        combat(mobs)
        return
    end

    State.attacking = false
    if inInterior() then
        setStatus("Chờ quái hồi sinh...")
        task.wait(1)
        return
    end

    holdOff()
    if State.useBoat then
        local ok, arrive, shipPos = runBoat()
        if not State.farm then return end
        local entered = false
        if ok then entered = enterShip(shipPos) end
        if not entered then
            State.boatFails += 1
            local r = hrp()
            if ok and arrive and r and (r.Position - arrive).Magnitude > 300 then
                setStatus("Bị kéo ngược về chỗ cũ - thử lại...")
            end
            if State.boatFails >= 2 then
                State.useBoat = false
                setStatus("Thuyền lỗi 2 lần - chuyển sang vào tàu trực tiếp")
                task.wait(1.5)
            end
        end
    else
        enterShip(State.shipPos)
    end
end

local function farmLoop(token)
    while State.farm and State.token == token do
        local ok, err = pcall(step)
        if not ok then warn("[KienHub]", err) task.wait(1) end
        task.wait(0.05)
    end
    State.attacking = false
    clearBring()
    holdOff()
    setStatus("Đang tắt")
end

-------------------------------------------------- MENU (3 tab)
local function buildMenu()
    local gui = newGui("KienMenu", 100)
    local WHITE = Color3.new(1, 1, 1)
    local ROW = Color3.fromRGB(32, 32, 44)
    local GREEN = Color3.fromRGB(50, 205, 100)
    local OFF = Color3.fromRGB(70, 70, 82)

    -- nút logo bật/tắt menu (kéo được)
    local btn = mk("ImageButton", {
        Size = UDim2.fromOffset(60, 60), Position = UDim2.new(0, 20, 0.5, -30),
        BackgroundColor3 = Color3.fromRGB(20, 20, 28), Image = LOGO_ID, ZIndex = 20,
    }, gui)
    mk("UICorner", {CornerRadius = UDim.new(1, 0)}, btn)
    mk("UIStroke", {Thickness = 3, Color = PURPLE}, btn)

    local main = mk("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(520, 360), BackgroundColor3 = Color3.fromRGB(16, 16, 24),
        BorderSizePixel = 0, ClipsDescendants = true,
    }, gui)
    mk("UICorner", {CornerRadius = UDim.new(0, 16)}, main)
    local mStroke = mk("UIStroke", {Thickness = 2, Color = WHITE}, main)
    local mGrad = mk("UIGradient", {Color = rainbow()}, mStroke)
    local mScale = mk("UIScale", {Scale = 0.6}, main)
    mk("UIGradient", {Color = ColorSequence.new(Color3.fromRGB(26, 20, 40), Color3.fromRGB(12, 12, 20)), Rotation = 90}, main)

    mk("ImageLabel", {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52),
        Size = UDim2.fromOffset(270, 270), BackgroundTransparency = 1, Image = LOGO_ID,
        ImageTransparency = 0.88, ZIndex = 1,
    }, main)

    -- thanh tiêu đề (kéo menu ở đây)
    local titleBar = mk("Frame", {Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1, ZIndex = 3}, main)
    local titleLbl = mk("TextLabel", {
        Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Font = Enum.Font.GothamBlack,
        TextSize = 21, TextColor3 = WHITE, Text = "KIÊN HUB  •  Vật Chất Kì Dị", ZIndex = 3,
    }, titleBar)
    mk("UIGradient", {Color = rainbow()}, titleLbl)

    if State.menuConn then State.menuConn:Disconnect() end
    State.menuConn = RunService.RenderStepped:Connect(function(dt)
        mGrad.Rotation = (mGrad.Rotation + 90 * dt) % 360
    end)

    -- thanh tab
    local tabBar = mk("Frame", {Position = UDim2.new(0, 14, 0, 46), Size = UDim2.new(1, -28, 0, 34), BackgroundTransparency = 1, ZIndex = 3}, main)
    local holder = mk("Frame", {Position = UDim2.new(0, 14, 0, 88), Size = UDim2.new(1, -28, 1, -88 - 36), BackgroundTransparency = 1, ZIndex = 3}, main)

    local pages, tabBtns = {}, {}
    local function selectTab(i)
        for k, p in ipairs(pages) do p.Visible = (k == i) end
        for k, t in ipairs(tabBtns) do
            tween(t, 0.2, {BackgroundColor3 = (k == i) and PURPLE or ROW})
        end
    end
    local function newPage(name)
        local idx = #pages + 1
        local tb = mk("TextButton", {
            Size = UDim2.new(1 / 3, -6, 1, 0), Position = UDim2.new((idx - 1) / 3, (idx == 1) and 0 or 4, 0, 0),
            BackgroundColor3 = ROW, AutoButtonColor = false, Font = Enum.Font.GothamBold, TextSize = 14,
            TextColor3 = WHITE, Text = name, ZIndex = 4,
        }, tabBar)
        mk("UICorner", {CornerRadius = UDim.new(0, 9)}, tb)
        tabBtns[idx] = tb
        local sf = mk("ScrollingFrame", {
            Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3,
            CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Visible = false, ZIndex = 3,
        }, holder)
        mk("UIListLayout", {Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder}, sf)
        mk("UIPadding", {PaddingRight = UDim.new(0, 8), PaddingBottom = UDim.new(0, 6)}, sf)
        pages[idx] = sf
        tb.MouseButton1Click:Connect(function() selectTab(idx) end)
        return sf
    end

    ---------------- các thành phần giao diện ----------------
    local function addLabel(page, text, h)
        return mk("TextLabel", {
            Size = UDim2.new(1, 0, 0, h or 34), BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextSize = 13,
            TextColor3 = Color3.fromRGB(170, 170, 190), TextXAlignment = Enum.TextXAlignment.Left,
            TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true, Text = text, ZIndex = 3,
        }, page)
    end

    local function addToggle(page, text, init, cb)
        local on = init
        local row = mk("TextButton", {
            Size = UDim2.new(1, 0, 0, 40), BackgroundColor3 = ROW, AutoButtonColor = false, Font = Enum.Font.GothamBold,
            TextSize = 14, TextColor3 = WHITE, TextXAlignment = Enum.TextXAlignment.Left, Text = "   " .. text, ZIndex = 3,
        }, page)
        mk("UICorner", {CornerRadius = UDim.new(0, 10)}, row)
        local rs = mk("UIStroke", {Thickness = 1.5, Color = Color3.fromRGB(60, 60, 80)}, row)
        local sw = mk("Frame", {Size = UDim2.fromOffset(46, 24), Position = UDim2.new(1, -58, 0.5, -12), BackgroundColor3 = OFF, ZIndex = 4}, row)
        mk("UICorner", {CornerRadius = UDim.new(1, 0)}, sw)
        local knob = mk("Frame", {Size = UDim2.fromOffset(20, 20), Position = UDim2.fromOffset(2, 2), BackgroundColor3 = WHITE, ZIndex = 5}, sw)
        mk("UICorner", {CornerRadius = UDim.new(1, 0)}, knob)
        local function render()
            tween(sw, 0.15, {BackgroundColor3 = on and GREEN or OFF})
            tween(knob, 0.15, {Position = on and UDim2.fromOffset(24, 2) or UDim2.fromOffset(2, 2)})
            rs.Color = on and GREEN or Color3.fromRGB(60, 60, 80)
        end
        render()
        row.MouseButton1Click:Connect(function()
            on = not on
            render()
            cb(on)
        end)
        return function(v) on = v render() end
    end

    local function addChoice(page, title, opts, get, set)
        mk("TextLabel", {
            Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1, Font = Enum.Font.GothamMedium, TextSize = 14,
            TextColor3 = Color3.fromRGB(205, 205, 220), TextXAlignment = Enum.TextXAlignment.Left, Text = title, ZIndex = 3,
        }, page)
        local box = mk("Frame", {Size = UDim2.new(1, 0, 0, 38), BackgroundTransparency = 1, ZIndex = 3}, page)
        local list = {}
        local function refresh()
            for _, o in ipairs(list) do
                tween(o.b, 0.2, {BackgroundColor3 = (get() == o.val) and PURPLE or ROW})
            end
        end
        for i, o in ipairs(opts) do
            local b = mk("TextButton", {
                Size = UDim2.new(1 / #opts, -6, 1, 0), Position = UDim2.new((i - 1) / #opts, (i == 1) and 0 or 4, 0, 0),
                AutoButtonColor = false, Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = WHITE,
                Text = o[1], BackgroundColor3 = ROW, ZIndex = 3,
            }, box)
            mk("UICorner", {CornerRadius = UDim.new(0, 10)}, b)
            list[#list + 1] = {b = b, val = o[2]}
            b.MouseButton1Click:Connect(function() set(o[2]) refresh() end)
        end
        refresh()
    end

    local function addKeys(page, title, keys, tbl)
        mk("TextLabel", {
            Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1, Font = Enum.Font.GothamMedium, TextSize = 14,
            TextColor3 = Color3.fromRGB(205, 205, 220), TextXAlignment = Enum.TextXAlignment.Left, Text = title, ZIndex = 3,
        }, page)
        local box = mk("Frame", {Size = UDim2.new(1, 0, 0, 38), BackgroundTransparency = 1, ZIndex = 3}, page)
        for i, k in ipairs(keys) do
            local b = mk("TextButton", {
                Size = UDim2.new(1 / #keys, -6, 1, 0), Position = UDim2.new((i - 1) / #keys, (i == 1) and 0 or 4, 0, 0),
                AutoButtonColor = false, Font = Enum.Font.GothamBlack, TextSize = 16, TextColor3 = WHITE,
                Text = k, BackgroundColor3 = tbl[k] and PURPLE or ROW, ZIndex = 3,
            }, box)
            mk("UICorner", {CornerRadius = UDim.new(0, 10)}, b)
            b.MouseButton1Click:Connect(function()
                tbl[k] = not tbl[k]
                tween(b, 0.15, {BackgroundColor3 = tbl[k] and PURPLE or ROW})
            end)
        end
    end

    local function addSlider(page, text, min, max, init, step, cb)
        local f = mk("Frame", {Size = UDim2.new(1, 0, 0, 54), BackgroundColor3 = ROW, ZIndex = 3}, page)
        mk("UICorner", {CornerRadius = UDim.new(0, 10)}, f)
        local lbl = mk("TextLabel", {
            Position = UDim2.new(0, 14, 0, 6), Size = UDim2.new(1, -28, 0, 20), BackgroundTransparency = 1,
            Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = WHITE, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4,
        }, f)
        local bar = mk("Frame", {Position = UDim2.new(0, 14, 0, 36), Size = UDim2.new(1, -28, 0, 8), BackgroundColor3 = OFF, ZIndex = 4}, f)
        mk("UICorner", {CornerRadius = UDim.new(1, 0)}, bar)
        local fill = mk("Frame", {Size = UDim2.fromScale(0, 1), BackgroundColor3 = PURPLE, BorderSizePixel = 0, ZIndex = 5}, bar)
        mk("UICorner", {CornerRadius = UDim.new(1, 0)}, fill)
        local knob = mk("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(18, 18), Position = UDim2.fromScale(0, 0.5),
            BackgroundColor3 = WHITE, ZIndex = 6,
        }, bar)
        mk("UICorner", {CornerRadius = UDim.new(1, 0)}, knob)
        local hit = mk("TextButton", {
            Position = UDim2.new(0, 8, 0, 26), Size = UDim2.new(1, -16, 0, 28), BackgroundTransparency = 1, Text = "", ZIndex = 7,
        }, f)

        local val = init
        local function render()
            local a = (val - min) / (max - min)
            fill.Size = UDim2.fromScale(a, 1)
            knob.Position = UDim2.fromScale(a, 0.5)
            lbl.Text = text .. ": " .. string.format("%g", val)
        end
        local function setFromX(x)
            local a = math.clamp((x - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1)
            local v = min + (max - min) * a
            v = math.clamp(math.floor(v / step + 0.5) * step, min, max)
            if v ~= val then
                val = v
                render()
                cb(v)
            end
        end
        render()

        local dragging = false
        hit.InputBegan:Connect(function(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
                dragging = true
                setFromX(i.Position.X)
            end
        end)
        UIS.InputChanged:Connect(function(i)
            if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
                setFromX(i.Position.X)
            end
        end)
        UIS.InputEnded:Connect(function(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
                dragging = false
            end
        end)
    end

    ---------------- TAB 1: FARM ----------------
    local pFarm = newPage("Farm")
    addToggle(pFarm, "Auto Farm Vật Chất Kì Dị", State.farm, function(on)
        State.farm = on
        if on then
            State.token += 1
            State.useBoat = true
            State.boatFails = 0
            State.shipPos = nil
            task.spawn(farmLoop, State.token)
        else
            State.attacking = false
            clearBring()
            holdOff()
            setStatus("Đang tắt")
        end
    end)
    addToggle(pFarm, "Dùng thuyền (tắt = vào tàu trực tiếp)", State.useBoat, function(on)
        State.useBoat = on
        State.boatFails = 0
    end)
    addLabel(pFarm,
        "Quy trình: quét NPC bán thuyền gần nhất → mua thuyền → lái (xuyên tường) tới Tàu Ma → nhảy khỏi thuyền, bay lên cửa → chui vào → gom quái → đánh.",
        60)

    ---------------- TAB 2: CHIẾN ĐẤU ----------------
    local pFight = newPage("Chiến đấu")
    addChoice(pFight, "Vũ khí đánh thường:", {{"Võ", "Melee"}, {"Kiếm", "Sword"}, {"Trái", "Blox Fruit"}},
        function() return State.weapon end, function(v) State.weapon = v end)
    addToggle(pFight, "Fast Attack (đánh nhanh)", S.fastAttack, function(on) S.fastAttack = on end)
    addToggle(pFight, "Đánh bằng chiêu Trái Quỷ", S.skillsOn, function(on) S.skillsOn = on end)
    addKeys(pFight, "Chiêu dùng (bấm để bật/tắt):", {"Z", "X", "C", "V", "F"}, S.skills)
    addSlider(pFight, "Nghỉ giữa các chiêu (giây)", 0.1, 2, S.skillDelay, 0.05, function(v) S.skillDelay = v end)
    addToggle(pFight, "Bật Haki vũ trang", S.haki, function(on) S.haki = on end)
    addToggle(pFight, "Gom quái", S.bring, function(on)
        S.bring = on
        if not on then clearBring() end
    end)
    addSlider(pFight, "Số quái gom", 1, 12, S.bringCount, 1, function(v) S.bringCount = v end)
    addSlider(pFight, "Tầm gom quái (studs)", 100, 500, S.bringRange, 25, function(v) S.bringRange = v end)
    addSlider(pFight, "Độ cao trên đầu quái", 4, 30, S.hover, 1, function(v) S.hover = v end)

    ---------------- TAB 3: CÀI ĐẶT ----------------
    local pSet = newPage("Cài đặt")
    addSlider(pSet, "Tốc độ bay", 50, 300, S.flySpeed, 10, function(v) S.flySpeed = v end)
    addSlider(pSet, "Tốc độ thuyền", 100, 500, S.boatSpeed, 10, function(v) S.boatSpeed = v end)
    addSlider(pSet, "Tốc độ Fast Attack (giây/lần)", 0.02, 0.2, S.attackRate, 0.01, function(v) S.attackRate = v end)
    addSlider(pSet, "Tầm đánh nhanh (studs)", 20, 100, S.attackRange, 5, function(v) S.attackRange = v end)
    addSlider(pSet, "Nghỉ giữa các chiêu Trái (giây)", 0.1, 2, S.skillDelay, 0.05, function(v) S.skillDelay = v end)
    addToggle(pSet, "Xuyên tường (noclip) khi farm", S.noclip, function(on) S.noclip = on end)
    addToggle(pSet, "Chống AFK", State.antiAfk ~= false, function(on) State.antiAfk = on end)
    addLabel(pSet, "Chưa test trong game. Nếu game update, tên NPC / remote có thể cần chỉnh lại.", 40)

    selectTab(1)

    -- thanh trạng thái
    statusLabel = mk("TextLabel", {
        Position = UDim2.new(0, 20, 1, -30), Size = UDim2.new(1, -40, 0, 22), BackgroundTransparency = 1,
        Font = Enum.Font.GothamMedium, TextSize = 13, TextColor3 = Color3.fromRGB(150, 255, 170),
        TextXAlignment = Enum.TextXAlignment.Left, Text = "Trạng thái: Đang tắt", ZIndex = 3,
    }, main)

    -- mở / đóng menu
    local opened = true
    local function setOpen(v)
        opened = v
        if v then
            main.Visible = true
            tween(mScale, 0.35, {Scale = 1}, Enum.EasingStyle.Back)
        else
            tween(mScale, 0.2, {Scale = 0.6}).Completed:Wait()
            if not opened then main.Visible = false end
        end
    end
    tween(mScale, 0.5, {Scale = 1}, Enum.EasingStyle.Back)

    -- kéo menu bằng thanh tiêu đề
    do
        local dragging, ds, sp
        titleBar.InputBegan:Connect(function(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
                dragging, ds, sp = true, i.Position, main.Position
            end
        end)
        UIS.InputChanged:Connect(function(i)
            if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
                local d = i.Position - ds
                main.Position = UDim2.new(sp.X.Scale, sp.X.Offset + d.X, sp.Y.Scale, sp.Y.Offset + d.Y)
            end
        end)
        UIS.InputEnded:Connect(function(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
                dragging = false
            end
        end)
    end

    -- bấm logo = bật/tắt menu, kéo = di chuyển nút
    local dragging, dragStart, startPos, moved
    btn.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging, moved = true, false
            dragStart, startPos = i.Position, btn.Position
        end
    end)
    UIS.InputChanged:Connect(function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            local d = i.Position - dragStart
            if d.Magnitude > 14 then moved = true end
            btn.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
        end
    end)
    UIS.InputEnded:Connect(function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then
            dragging = false
            if not moved then task.spawn(setOpen, not opened) end
        end
    end)
end

-------------------------------------------------- CHẠY
local function killGui(name)
    for _, get in ipairs({
        function() return lp:FindFirstChild("PlayerGui") end,
        function() return gethui and gethui() end,
        function() return game:GetService("CoreGui") end,
    }) do
        pcall(function()
            local c = get()
            for _ = 1, 10 do
                local g = c and c:FindFirstChild(name)
                if not g then break end
                g:Destroy()
            end
        end)
    end
end

-- chạy lại script: tắt bản cũ trước
do
    local env = (getgenv and getgenv()) or _G
    if env.KienHubStop then pcall(env.KienHubStop) end
    env.KienHubStop = function()
        State.farm = false
        State.attacking = false
        if State.menuConn then State.menuConn:Disconnect() end
        killGui("KienIntro") killGui("KienMenu") killGui("KienReopen")
    end
end
killGui("KienIntro") killGui("KienMenu") killGui("KienReopen")

local function safeBuild()
    killGui("KienMenu")
    local ok, err = pcall(buildMenu)
    if not ok then
        warn("[KienHub] LỖI MENU: " .. tostring(err))
        notify("Lỗi menu: " .. tostring(err))
    else
        notify("Menu đã sẵn sàng - bấm nút logo để mở/đóng")
    end
end

-- nút nhỏ luôn nằm trên cùng màn hình: bấm để dựng lại menu nếu nó không hiện
do
    local ok, err = pcall(function()
        local g = newGui("KienReopen", 999)
        local b = mk("TextButton", {
            AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.fromOffset(120, 30),
            BackgroundColor3 = Color3.fromRGB(20, 20, 28), TextColor3 = Color3.new(1, 1, 1),
            Font = Enum.Font.GothamBold, TextSize = 14, Text = "↻ Mở lại menu Kiên", ZIndex = 50,
        }, g)
        mk("UICorner", {CornerRadius = UDim.new(0, 10)}, b)
        mk("UIStroke", {Thickness = 2, Color = PURPLE}, b)
        b.MouseButton1Click:Connect(safeBuild)
    end)
    if not ok then warn("[KienHub] không tạo được nút mở lại: " .. tostring(err)) end
end

local okIntro, errIntro = pcall(playIntro, safeBuild)
if not okIntro then
    warn("[KienHub] LỖI INTRO: " .. tostring(errIntro))
    notify("Lỗi intro: " .. tostring(errIntro))
    killGui("KienIntro")
    safeBuild()
end
