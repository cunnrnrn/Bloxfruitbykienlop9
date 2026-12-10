--[[
    KIÊN HUB v7 - Auto Farm Vật Chất Kì Dị (Ectoplasm)
    v9: menu hiện ngay, không còn bị kẹt ở bước tải Net/require; có log từng bước [KienHub] bước N để dò lỗi.
    v8: sửa camera cắm đất, chọn NPC bán thuyền gần nhất, gom quái + bỏ quái ảo, tương thích Solara.
    Chạy bằng link:  loadstring(game:HttpGet("LINK_RAW_CUA_BAN"))()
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
local BOAT_LIST  = {"PirateBrigade", "PirateSloop", "PirateBasic", "MarineBrigade", "MarineSloop", "MarineBasic", "Beast Hunter"}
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
-- service nào executor chặn thì để nil, không làm sập script
local function svc(name)
    local ok, v = pcall(function() return game:GetService(name) end)
    return ok and v or nil
end
local VU         = svc("VirtualUser")
local VIM        = svc("VirtualInputManager")
local Content    = svc("ContentProvider")
local lp = Players.LocalPlayer
if not game:IsLoaded() then game.Loaded:Wait() end

-- TƯƠNG THÍCH EXECUTOR (Solara / Wave / Xeno...): hàm nào thiếu thì bỏ qua, không làm sập script
local Caps = {canBring = true}
do
    local name = "?"
    pcall(function() if identifyexecutor then name = tostring((identifyexecutor())) end end)
    local miss = {}
    local env = (getgenv and getgenv()) or _G
    for _, fn in ipairs({"sethiddenproperty", "firetouchinterest", "fireproximityprompt", "fireclickdetector", "keypress", "gethui"}) do
        if env[fn] == nil then miss[#miss + 1] = fn end
    end
    print("[KienHub] executor: " .. name .. (#miss > 0 and (" | thiếu: " .. table.concat(miss, ", ")) or ""))

    -- gom quái cần ít nhất 1 trong các hàm này; không có thì tắt gom, đánh theo cụm quái (chỉ dùng chức năng gốc của Roblox)
    local function has(n)
        local ok, v = pcall(function() return env[n] or _G[n] end)
        return ok and v ~= nil and v ~= false
    end
    Caps.canBring = has("sethiddenproperty") or has("setsimulationradius")
        or has("requestnetworkownership") or has("setnetworkownership")
    if not Caps.canBring then
        print("[KienHub] executor thiếu hàm điều khiển quái -> tắt gom quái, chuyển sang đánh cụm")
    end
end
if not lp.Character then pcall(function() lp.CharacterAdded:Wait() end) end

local function notify(text)
    pcall(function()
        game:GetService("StarterGui"):SetCore("SendNotification", {Title = "Kiên Hub", Text = tostring(text):sub(1, 200), Duration = 6})
    end)
end
print("[KienHub] script đã chạy, đang tải giao diện...")
local function dbg(msg) print("[KienHub] " .. tostring(msg)) end
dbg("bước 1: khởi tạo xong")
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

local PURPLE = Color3.fromRGB(225, 35, 45)
local CYAN   = Color3.fromRGB(255, 110, 80)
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
pcall(function()
    lp.Idled:Connect(function()
        if State.antiAfk == false then return end
        pcall(function()
            VU:CaptureController()
            VU:ClickButton2(Vector2.new())
        end)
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

dbg("bước 2: tìm Remotes/CommF_")
local _remotes = RS:WaitForChild("Remotes", 5)
local CommF = _remotes and _remotes:WaitForChild("CommF_", 5)
if not CommF then
    warn("[KienHub] không thấy CommF_ (có thể sai game / chưa load xong)")
    CommF = {InvokeServer = function() end}
end

-- CÀI ĐẶT (chỉnh được trong menu)
local S = {
    flySpeed = FLY_SPEED, boatSpeed = BOAT_SPEED,
    fastAttack = true, attackRate = 0.036,
    skillsOn = false, skills = {Z = true, X = true, C = false, V = false, F = false}, skillDelay = 0.4,
    bring = true, bringCount = 6, bringRange = 300, hover = 6,
    haki = true, attackRange = 70, noclip = true, skillHold = 0.4, keyMode = "vim",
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

-- quái ảo: quái nhìn thấy được nhưng đánh không mất máu -> cho vào danh sách đen một lúc rồi đi đánh con khác
-- thả quái ra: xoá lực kéo + trả lại va chạm cũ (để quái không rơi xuyên sàn)
local function unbring(e)
    local r = e:FindFirstChild("HumanoidRootPart")
    if r then
        for _, n in ipairs({"KienBP", "KienBG"}) do
            local m = r:FindFirstChild(n)
            if m then m:Destroy() end
        end
    end
    for _, p in ipairs(e:GetDescendants()) do
        if p:IsA("BasePart") then
            local cc = p:GetAttribute("KienCC")
            if cc ~= nil then
                p.CanCollide = cc
                p:SetAttribute("KienCC", nil)
            end
        end
    end
end

State.ghost = {}
local function isGhost(e)
    local t = State.ghost[e]
    if t and tick() < t then return true end
    if t then State.ghost[e] = nil end
    return false
end
local function markGhost(e, sec)
    State.ghost[e] = tick() + (sec or 25)
    unbring(e)
end

local function shipMobs()
    local list = {}
    local folder = workspace:FindFirstChild("Enemies")
    if not folder then return list end
    for _, e in ipairs(folder:GetChildren()) do
        local h = e:FindFirstChildOfClass("Humanoid")
        local er = e:FindFirstChild("HumanoidRootPart")
        if h and er and h.Health > 0 and table.find(ECTO_MOBS, e.Name) and not isGhost(e)
            and Vector3.new(er.Position.X, 0, er.Position.Z).Magnitude > 50 then -- bỏ quái chưa load (nằm ở gốc toạ độ)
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

-- NPC bán thuyền: quét Workspace.NPCs + ReplicatedStorage.NPCs, rồi cả bản đồ; không có thì dùng toạ độ có sẵn (lấy từ bản lớn)
local DEALER_FALLBACK = Vector3.new(-13.488054275512695, 10.311711311340332, 2927.692)
local function isDealerName(n)
    n = n:lower()
    return n:find("boat", 1, true) and (n:find("dealer", 1, true) or n:find("seller", 1, true) or n:find("shop", 1, true))
end
local function isDealerModel(m)
    if isDealerName(m.Name) then return true end
    local h = m:FindFirstChildOfClass("Humanoid")
    return h ~= nil and h.DisplayName ~= "" and isDealerName(h.DisplayName) and true or false
end

-- danh sách NPC bán thuyền, GẦN NHẤT đứng đầu (tính theo khoảng cách ngang, bỏ NPC chưa load / nằm trong tàu)
local function listBoatDealers()
    local r = hrp()
    if not r then return {} end
    local list, seen = {}, {}
    local function consider(model)
        local ok, pos = pcall(function() return model:GetPivot().Position end)
        if not ok then return end
        if Vector3.new(pos.X, 0, pos.Z).Magnitude < 50 or pos.Z > 30000 then return end
        local key = math.floor(pos.X / 25) .. "," .. math.floor(pos.Z / 25)
        if seen[key] then return end
        seen[key] = true
        local dx, dz = pos.X - r.Position.X, pos.Z - r.Position.Z
        list[#list + 1] = {name = model.Name, pos = pos, dist = math.sqrt(dx * dx + dz * dz)}
    end
    for _, folder in ipairs({workspace:FindFirstChild("NPCs"), RS:FindFirstChild("NPCs")}) do
        if folder then
            for _, d in ipairs(folder:GetDescendants()) do
                if d:IsA("Model") and isDealerModel(d) then consider(d) end
            end
        end
    end
    if #list == 0 then
        local cnt = 0
        for _, d in ipairs(workspace:GetDescendants()) do
            cnt += 1
            if cnt % 4000 == 0 then task.wait() end
            if d:IsA("Model") and isDealerModel(d) then consider(d) end
        end
    end
    table.sort(list, function(x, y) return x.dist < y.dist end)
    return list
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

-- tìm các ứng viên "cửa" quanh Tàu Ma: part tên door/entrance/portal/gate..., part có TouchInterest, ProximityPrompt, ClickDetector
local DOOR_KEYS = {"door", "entrance", "portal", "gate", "enter", "teleport", "hatch"}
local function findDoors(shipPos)
    local list, cnt = {}, 0
    for _, d in ipairs(workspace:GetDescendants()) do
        cnt += 1
        if cnt % 3000 == 0 then task.wait() end
        if d:IsA("BasePart") and not excluded(d) then
            local dist = (d.Position - shipPos).Magnitude
            if dist < 700 then
                local nm = d.Name:lower()
                local hit = d:FindFirstChild("TouchInterest") ~= nil
                    or d:FindFirstChildWhichIsA("ProximityPrompt") ~= nil
                    or d:FindFirstChildWhichIsA("ClickDetector") ~= nil
                if not hit then
                    for _, k in ipairs(DOOR_KEYS) do
                        if nm:find(k, 1, true) then hit = true break end
                    end
                end
                if hit then list[#list + 1] = {part = d, dist = dist} end
            end
        end
    end
    table.sort(list, function(a, b) return a.dist < b.dist end)
    local out, lines = {}, {}
    for i = 1, math.min(#list, 10) do
        out[i] = list[i].part
        lines[i] = list[i].part:GetFullName() .. " @ " .. fmt(list[i].part.Position)
    end
    if #lines > 0 then print("[KienHub] ứng viên cửa:\n" .. table.concat(lines, "\n")) end
    return out
end

local function getOnBoat()
    local boat = myBoat()
    if boat then return boat end

    setStatus("Quét NPC bán thuyền...")
    local dealers = listBoatDealers()
    for i, dl in ipairs(dealers) do
        print(string.format("[KienHub] NPC bán thuyền #%d: %s @ %s (cách %d studs)", i, dl.name, fmt(dl.pos), math.floor(dl.dist)))
    end
    -- CHỈ dùng NPC gần nhất, không chạy sang NPC xa
    local dl = dealers[1]
    if not dl then
        local r = hrp()
        dl = {name = "chỗ bán thuyền (không quét thấy NPC)", pos = DEALER_FALLBACK, dist = r and (DEALER_FALLBACK - r.Position).Magnitude or 0}
    end

    setStatus(string.format("Bay tới %s gần nhất (%d studs)...", dl.name, math.floor(dl.dist)))
    local r = hrp()
    if r and (r.Position - dl.pos).Magnitude > 20 then
        flyTo(CFrame.new(dl.pos + Vector3.new(0, 3, 4)), S.flySpeed)
    end
    if not State.farm then return end
    holdOff()
    task.wait(0.8)

    for pass = 1, 3 do
        for _, name in ipairs(BOAT_LIST) do
            if not State.farm then return end
            setStatus(string.format("Mua thuyền: %s (lần %d)", name, pass))
            pcall(function() CommF:InvokeServer("BuyBoat", name) end)
            for _ = 1, 8 do
                boat = myBoat()
                if boat then return boat end
                task.wait(0.4)
            end
        end
    end

    setStatus("Mua thuyền thất bại tại NPC gần nhất - hãy tự mua 1 thuyền, script sẽ tự dùng")
    for _ = 1, 20 do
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

-- nhảy khỏi thuyền, tìm cửa Tàu Ma rồi chui vào (thử nhiều cách: gọi vào thẳng, chạm cửa, ProximityPrompt, ClickDetector)
local function enterShip(shipPos)
    local h = hum()
    if h and h.Sit then
        h.Sit = false
        h.Jump = true
        task.wait(0.4)
    end
    holdOn()

    local function waitInside(sec)
        local t0 = tick()
        while tick() - t0 < sec do
            if inInterior() then return true end
            task.wait(0.2)
        end
        return false
    end
    local function tryEntrance()
        if not State.farm then return false end
        pcall(function() CommF:InvokeServer("requestEntrance", SHIP_ENTRANCE) end)
        return waitInside(1.6)
    end
    local function touch(part)
        local r = hrp()
        if not r then return end
        pcall(function() r.CFrame = part.CFrame end)
        if firetouchinterest then
            pcall(function()
                firetouchinterest(r, part, 0)
                task.wait(0.05)
                firetouchinterest(r, part, 1)
            end)
        end
        local pp = part:FindFirstChildWhichIsA("ProximityPrompt", true)
        if pp and fireproximityprompt then pcall(fireproximityprompt, pp) end
        local cd = part:FindFirstChildWhichIsA("ClickDetector", true)
        if cd and fireclickdetector then pcall(fireclickdetector, cd) end
    end

    if inInterior() then return true end
    setStatus("Gọi vào Tàu Ma...")
    if tryEntrance() then return true end

    -- đi thẳng tới cửa (không bay lên cánh buồm)
    if shipPos then
        setStatus("Tìm cửa Tàu Ma...")
        local doors = findDoors(shipPos)
        for i, door in ipairs(doors) do
            if not State.farm then return false end
            setStatus(string.format("Đi tới cửa %d/%d: %s", i, #doors, door.Name))
            flyTo(door.CFrame * CFrame.new(0, 3, 0))
            touch(door)
            if waitInside(1.2) or tryEntrance() then return true end
        end
    end

    setStatus("Gọi vào Tàu Ma trực tiếp...")
    for _ = 1, 2 do
        if tryEntrance() then return true end
    end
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
local NetMod, RegisterAttack, RegisterHit
task.spawn(function()
    local _modules = RS:WaitForChild("Modules", 8)
    NetMod = _modules and _modules:WaitForChild("Net", 8)
    if not NetMod then warn("[KienHub] không thấy Modules.Net - Fast Attack sẽ không hoạt động") return end
    RegisterAttack = NetMod:FindFirstChild("RE/RegisterAttack")
    -- require có thể treo vô hạn trên một số executor -> chạy ở luồng con, chờ tối đa 3s
    local finished = false
    task.spawn(function()
        local ok, mod = pcall(require, NetMod)
        if ok and type(mod) == "table" and mod.RemoteEvent then
            local ok2, re = pcall(function() return mod:RemoteEvent("RegisterHit", true) end)
            if ok2 and typeof(re) == "Instance" then RegisterHit = re end
        end
        finished = true
    end)
    local t0 = tick()
    while not finished and tick() - t0 < 3 do task.wait(0.1) end
    if not finished then warn("[KienHub] require(Net) bị treo -> dùng RE/RegisterHit trực tiếp") end
    RegisterHit = RegisterHit or NetMod:FindFirstChild("RE/RegisterHit")
    dbg("Net: RegisterAttack=" .. tostring(RegisterAttack ~= nil) .. " RegisterHit=" .. tostring(RegisterHit ~= nil))
end)
dbg("bước 3: Net module đang tải ở luồng riêng")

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
            if tool and not S.skillsOn then
                pcall(function() tool:Activate() end)
                if not (RegisterAttack and RegisterHit) and VIM then -- không có Fast Attack -> click chuột ảo giữa màn hình
                    pcall(function()
                        local c = workspace.CurrentCamera.ViewportSize / 2
                        VIM:SendMouseButtonEvent(c.X, c.Y, 0, true, game, 0)
                        VIM:SendMouseButtonEvent(c.X, c.Y, 0, false, game, 0)
                    end)
                end
            end
            task.wait(0.25)
        else
            task.wait(0.3)
        end
    end
end)

-- luồng đánh bằng chiêu Trái Quỷ (Z X C V F)
local VKEY = {Z = 0x5A, X = 0x58, C = 0x43, V = 0x56, F = 0x46}
local function pressKey(name)
    local kc = Enum.KeyCode[name]
    local viaVim = S.keyMode ~= "press" or not (keypress and keyrelease)
    if viaVim and not pcall(function() VIM:SendKeyEvent(true, kc, false, game) end) then
        viaVim = false -- executor chặn VIM -> thử keypress
    end
    if viaVim then
        task.wait(S.skillHold)
        pcall(function() VIM:SendKeyEvent(false, kc, false, game) end)
    elseif keypress and keyrelease then
        pcall(keypress, VKEY[name])
        task.wait(S.skillHold)
        pcall(keyrelease, VKEY[name])
    end
end
local function aimCenter()
    local c = workspace.CurrentCamera.ViewportSize / 2
    if not pcall(function() VIM:SendMouseMoveEvent(c.X, c.Y, game) end) and mousemoveabs then
        pcall(mousemoveabs, c.X, c.Y)
    end
end
-- camera chỉ nhắm vào quái trong lúc bấm chiêu; xong là thả ra, camera tự do như bình thường
pcall(function() RunService:UnbindFromRenderStep("KienAim") end)
RunService:BindToRenderStep("KienAim", Enum.RenderPriority.Camera.Value + 1, function()
    if State.aimOn and State.aimPos and State.farm then
        local cam = workspace.CurrentCamera
        if cam then cam.CFrame = CFrame.lookAt(cam.CFrame.Position, State.aimPos) end
    end
end)
task.spawn(function()
    while true do
        if State.farm and State.attacking and S.skillsOn then
            equipWeapon()
            local tool = lp.Character and lp.Character:FindFirstChildOfClass("Tool")
            if tool and tool.ToolTip == "Blox Fruit" then
                aimCenter()
                State.aimOn = true
                for _, key in ipairs({"Z", "X", "C", "V", "F"}) do
                    if not (State.farm and State.attacking and S.skillsOn) then break end
                    if S.skills[key] then
                        pressKey(key)
                        task.wait(S.skillDelay)
                    end
                end
                State.aimOn = false
                task.wait(0.1)
            else
                task.wait(0.4) -- chờ trái được cầm lên tay
            end
        else
            task.wait(0.3)
        end
    end
end)

-------------------------------------------------- GOM QUÁI + ĐÁNH
local function clearBring()
    local folder = workspace:FindFirstChild("Enemies")
    if not folder then return end
    for _, e in ipairs(folder:GetChildren()) do unbring(e) end
end

-- GOM QUÁI theo kiểu của bản BloxFruits_clean (BringMob): xin quyền điều khiển quái -> BodyPosition kéo về điểm gom
-- (xếp lưới 3 con/hàng, cách nhau 5 studs) -> không dịch chuyển giật; con nào không ăn sát thương thì thả ra
local NetworkOwnership = (syn and syn.set_network_ownership) or setnetworkownership or function(...) end
local RequestOwnership = (syn and syn.request_network_ownership) or requestnetworkownership or function(...) end

State.noBring = {}
local function bringMobs(live, G)
    table.sort(live, function(a, b)
        return (a.HumanoidRootPart.Position - G).Magnitude < (b.HumanoidRootPart.Position - G).Magnitude
    end)
    local pr = hrp()
    local n = math.min(S.bringCount, #live)
    local owned = 0
    for i, m in ipairs(live) do
        local mr = m:FindFirstChild("HumanoidRootPart")
        local mh = m:FindFirstChildOfClass("Humanoid")
        if mr and mh then
            local bp = mr:FindFirstChild("KienBP")
            local skip = State.noBring[m] and tick() < State.noBring[m]
            local inRange = (mr.Position - G).Magnitude <= S.bringRange
                and (not pr or (mr.Position - pr.Position).Magnitude <= S.bringRange + 150)
            if i <= n and not skip and inRange then
                owned += 1
                local offset = Vector3.new(((i - 1) % 3 - 1) * 5, 0, math.floor((i - 1) / 3 - 1) * 5)
                local target = G + offset
                if not bp then
                    pcall(function()
                        RequestOwnership(mr)
                        NetworkOwnership(mr, lp)
                    end)
                    for _, p in ipairs(m:GetDescendants()) do
                        if p:IsA("BasePart") then
                            if p:GetAttribute("KienCC") == nil then p:SetAttribute("KienCC", p.CanCollide) end
                            p.CanCollide = false -- xuyên tường
                        end
                    end
                    bp = mk("BodyPosition", {Name = "KienBP", MaxForce = Vector3.new(1e7, 1e7, 1e7), P = 500000, D = 5000}, mr)
                    mk("BodyGyro", {Name = "KienBG", MaxTorque = Vector3.new(1e6, 1e6, 1e6), P = 10000, D = 1000, CFrame = CFrame.new(target)}, mr)
                end
                bp.Position = target
                mr.AssemblyLinearVelocity = Vector3.zero
                mr.AssemblyAngularVelocity = Vector3.zero
            elseif bp and (not inRange or i > n or skip) then
                unbring(m)
            end
        end
    end
    pcall(function() sethiddenproperty(lp, "SimulationRadius", math.huge) end)
    return owned
end

-- tâm cụm quái quanh con dẫn đầu (quái trong 45 studs): đứng ngay tâm cụm thì cả đám nằm trong tầm đánh,
-- không cần kéo quái (server luôn công nhận vì quái đứng đúng vị trí thật)
local function clusterCenter(list, lead)
    local lp0 = lead.HumanoidRootPart.Position
    local sum, n = Vector3.zero, 0
    for _, m in ipairs(list) do
        local r = m:FindFirstChild("HumanoidRootPart")
        if r and (r.Position - lp0).Magnitude <= 45 then
            sum += r.Position
            n += 1
        end
    end
    if n == 0 then return lp0 end
    return sum / n
end

local function combat(mobs)
    local r = hrp()
    if not r then return end

    pcall(function() sethiddenproperty(lp, "SimulationRadius", math.huge) end)
    pcall(function() lp.MaximumSimulationRadius = math.huge end)
    if setsimulationradius then pcall(setsimulationradius, math.huge, math.huge) end

    if S.haki then
        pcall(function()
            if lp.Character and not lp.Character:FindFirstChild("HasBuso") then
                CommF:InvokeServer("Buso")
            end
        end)
    end

    -- con dẫn đầu = con quái thật gần nhân vật nhất
    local lead, bd = nil, math.huge
    for _, m in ipairs(mobs) do
        local d = (m.HumanoidRootPart.Position - r.Position).Magnitude
        if d < bd then lead, bd = m, d end
    end
    if not lead then return end
    local leadHum = lead:FindFirstChildOfClass("Humanoid")
    if not leadHum then return end

    local G = clusterCenter(mobs, lead) -- điểm gom = tâm cụm quái
    local top = G + Vector3.new(0, S.hover, 0)
    if (r.Position - top).Magnitude > 40 then
        State.attacking = false
        setStatus("Bay tới quái...")
        flyTo(CFrame.new(top), S.flySpeed)
    end

    holdOn()
    State.attacking = true
    local t0 = tick()
    local hp0 = leadHum.Health
    local checked = false
    local wantGather = S.bring and Caps.canBring
    local gatherT0, gatherHp = nil, {}
    while State.farm and tick() - t0 < 4 do
        local live = shipMobs()
        if #live == 0 then break end
        equipWeapon()
        pcall(function() sethiddenproperty(lp, "SimulationRadius", math.huge) end)
        if setsimulationradius then pcall(setsimulationradius, math.huge, math.huge) end

        local rr = hrp()
        if not rr then break end
        local lr = lead:FindFirstChild("HumanoidRootPart")
        if not (lr and leadHum.Health > 0) then break end

        -- BƯỚC 1: đánh con dẫn đầu cho cả đám nổi giận; BƯỚC 2: kéo cả đám về một điểm rồi đánh chùm
        local aggro = leadHum.Health < hp0 - 1 or tick() - t0 > 0.8
        local gathering = wantGather and aggro
        local base = gathering and G or clusterCenter(live, lead)
        local P = base + Vector3.new(0, S.hover, 0)
        rr.CFrame = CFrame.lookAt(P, Vector3.new(base.X + 0.01, P.Y, base.Z))
        rr.AssemblyLinearVelocity = Vector3.zero
        State.aimPos = base

        local inR = 0
        for _, m in ipairs(live) do
            if (m.HumanoidRootPart.Position - rr.Position).Magnitude <= S.attackRange then inR += 1 end
        end

        if gathering then
            local owned = bringMobs(live, G)
            setStatus(string.format("Gom %d/%d quái | %d quái trong tầm đánh", owned, math.min(S.bringCount, #live), inR))
            if not gatherT0 then
                gatherT0, gatherHp = tick(), {}
                for _, m in ipairs(live) do
                    local mh = m:FindFirstChildOfClass("Humanoid")
                    local mr = m:FindFirstChild("HumanoidRootPart")
                    if mh and mr and m ~= lead and mr:FindFirstChild("KienBP") then gatherHp[m] = mh.Health end
                end
            end
            -- mỗi 2s kiểm tra từng con bị gom: con nào không mất máu thì thả ra cho nó tự chạy tới (không ép gom 30s)
            if tick() - gatherT0 > 2 then
                for m, hp in pairs(gatherHp) do
                    local mh = m:FindFirstChildOfClass("Humanoid")
                    if mh and m:IsDescendantOf(workspace) and mh.Health > 0 and mh.Health >= hp - 1 then
                        State.noBring[m] = tick() + 10
                        unbring(m)
                    end
                end
                gatherT0 = nil
            end
        elseif wantGather then
            setStatus(string.format("Đánh cụm quái | %d quái trong tầm đánh", inR))
        else
            setStatus(string.format("%s | %d quái trong tầm đánh", Caps.canBring and "Đánh tại chỗ" or "Đánh cụm (executor không gom được quái)", inR))
        end

        -- sau 2.5s con dẫn đầu vẫn không mất máu => quái ảo: bỏ, đi đánh con khác (không kẹt nữa)
        if not checked and tick() - t0 > 2.5 then
            checked = true
            if leadHum.Health > 0 and leadHum.Health >= hp0 - 1 then
                markGhost(lead, 60)
                pcall(function() -- ẩn quái ảo ngay (không Destroy để khỏi làm script hiệu ứng của game báo lỗi)
                    for _, p in ipairs(lead:GetDescendants()) do
                        if p:IsA("BasePart") then p.Transparency = 1 p.CanCollide = false end
                    end
                end)
                setStatus("Quái ảo (đánh không mất máu) - đã ẩn, tìm con khác")
                break
            else
                State.bringFail = 0
            end
        end
        RunService.Heartbeat:Wait()
    end
    State.aimPos = nil
end

-------------------------------------------------- VÒNG LẶP FARM
-- các điểm quái trong Tàu Ma (Deckhand / Engineer / Steward / Officer), lấy từ bản lớn
local FARM_SPOTS = {
    Vector3.new(1212.01, 150.79, 33059.25), Vector3.new(919.48, 43.54, 32779.97),
    Vector3.new(919.44, 129.56, 33436.04), Vector3.new(1036.02, 181.44, 33315.73),
}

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
        State.spot = ((State.spot or 0) % #FARM_SPOTS) + 1
        setStatus("Đi tìm quái trong tàu (điểm " .. State.spot .. ")...")
        holdOn()
        flyTo(CFrame.new(FARM_SPOTS[State.spot]), S.flySpeed)
        task.wait(0.8)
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
            State.shipPos = nil
            task.wait(1)
        end
    else
        enterShip(State.shipPos)
    end
end

local function resetCamera()
    pcall(function()
        local cam = workspace.CurrentCamera
        State.aimOn, State.aimPos = false, nil
        cam.CameraType = Enum.CameraType.Custom
        local h = hum()
        if h then cam.CameraSubject = h end
    end)
end

local function farmLoop(token)
    resetCamera()
    if not Caps.canBring then notify("Executor thiếu hàm điều khiển quái: tắt gom, đánh theo cụm quái") end
    if not (RegisterAttack and RegisterHit) then notify("Không tìm thấy Fast Attack: dùng đánh thường (click)") end
    while State.farm and State.token == token do
        local ok, err = pcall(step)
        if not ok then warn("[KienHub]", err) task.wait(1) end
        task.wait(0.05)
    end
    State.attacking = false
    clearBring()
    holdOff()
    resetCamera()
    setStatus("Đang tắt")
end

-------------------------------------------------- MENU (giao diện tối giản, sidebar + 3 tab)
local function buildMenu()
    local gui = newGui("KienMenu", 100)

    local BG     = Color3.fromRGB(10, 8, 9)
    local SIDE   = Color3.fromRGB(18, 10, 12)
    local CARD   = Color3.fromRGB(26, 14, 17)
    local LINE   = Color3.fromRGB(78, 26, 32)
    local TEXT   = Color3.fromRGB(242, 232, 232)
    local SUB    = Color3.fromRGB(165, 132, 135)
    local ACCENT = Color3.fromRGB(225, 35, 45)
    local OFFC   = Color3.fromRGB(66, 42, 46)
    local WHITE  = Color3.new(1, 1, 1)

    -- nút vuông bo góc: bật/tắt menu (kéo được)
    local btn = mk("ImageButton", {
        Size = UDim2.fromOffset(46, 46), Position = UDim2.new(0, 16, 0.5, -23),
        BackgroundColor3 = SIDE, Image = LOGO_ID, ZIndex = 20, AutoButtonColor = false,
    }, gui)
    mk("UICorner", {CornerRadius = UDim.new(0, 12)}, btn)
    mk("UIStroke", {Thickness = 1.5, Color = ACCENT}, btn)

    local main = mk("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(580, 340), BackgroundColor3 = BG, BorderSizePixel = 0, ClipsDescendants = true,
    }, gui)
    mk("UICorner", {CornerRadius = UDim.new(0, 10)}, main)
    mk("UIStroke", {Thickness = 1, Color = LINE}, main)
    local mScale = mk("UIScale", {Scale = 0.9}, main)

    -- nền menu = hình logo
    mk("ImageLabel", {
        Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = LOGO_ID,
        ScaleType = Enum.ScaleType.Crop, ImageTransparency = 0.78, ZIndex = 1,
    }, main)

    -- thanh trên
    local titleBar = mk("Frame", {Size = UDim2.new(1, 0, 0, 40), BackgroundColor3 = SIDE, BackgroundTransparency = 0.15, BorderSizePixel = 0, ZIndex = 2}, main)
    local dot = mk("Frame", {Position = UDim2.new(0, 14, 0.5, -4), Size = UDim2.fromOffset(8, 8), BackgroundColor3 = ACCENT, BorderSizePixel = 0, ZIndex = 3}, titleBar)
    mk("UICorner", {CornerRadius = UDim.new(1, 0)}, dot)
    mk("TextLabel", {
        Position = UDim2.new(0, 30, 0, 0), Size = UDim2.new(0, 300, 1, 0), BackgroundTransparency = 1,
        Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = TEXT, TextXAlignment = Enum.TextXAlignment.Left,
        Text = "Kiên Hub  <font color=\"rgb(135,135,152)\">/ Vật Chất Kì Dị</font>", RichText = true, ZIndex = 3,
    }, titleBar)
    local closeBtn = mk("TextButton", {
        AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(26, 26),
        BackgroundColor3 = CARD, AutoButtonColor = false, Font = Enum.Font.GothamBold, TextSize = 13,
        TextColor3 = SUB, Text = "✕", ZIndex = 3,
    }, titleBar)
    mk("UICorner", {CornerRadius = UDim.new(0, 7)}, closeBtn)
    mk("Frame", {Position = UDim2.new(0, 0, 1, -1), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = LINE, BorderSizePixel = 0, ZIndex = 3}, titleBar)

    -- thanh bên (tab)
    local side = mk("Frame", {Position = UDim2.new(0, 0, 0, 40), Size = UDim2.new(0, 128, 1, -40), BackgroundColor3 = SIDE, BackgroundTransparency = 0.2, BorderSizePixel = 0, ZIndex = 2}, main)
    mk("Frame", {Position = UDim2.new(1, -1, 0, 0), Size = UDim2.new(0, 1, 1, 0), BackgroundColor3 = LINE, BorderSizePixel = 0, ZIndex = 3}, side)

    local holder = mk("Frame", {Position = UDim2.new(0, 138, 0, 50), Size = UDim2.new(1, -150, 1, -50 - 32), BackgroundTransparency = 1, ZIndex = 3}, main)

    local pages, tabBtns = {}, {}
    local function selectTab(i)
        for k, p in ipairs(pages) do p.Visible = (k == i) end
        for k, t in ipairs(tabBtns) do
            local sel = (k == i)
            tween(t.b, 0.15, {BackgroundTransparency = sel and 0 or 1, TextColor3 = sel and TEXT or SUB})
            t.bar.Visible = sel
        end
    end
    local function newPage(name)
        local idx = #pages + 1
        local tb = mk("TextButton", {
            Position = UDim2.new(0, 8, 0, 12 + (idx - 1) * 38), Size = UDim2.new(1, -16, 0, 32),
            BackgroundColor3 = CARD, BackgroundTransparency = 1, AutoButtonColor = false, Font = Enum.Font.GothamMedium,
            TextSize = 13, TextColor3 = SUB, TextXAlignment = Enum.TextXAlignment.Left, Text = "   " .. name, ZIndex = 4,
        }, side)
        mk("UICorner", {CornerRadius = UDim.new(0, 7)}, tb)
        local bar = mk("Frame", {Position = UDim2.new(0, 0, 0.5, -8), Size = UDim2.fromOffset(3, 16), BackgroundColor3 = ACCENT, BorderSizePixel = 0, Visible = false, ZIndex = 5}, tb)
        mk("UICorner", {CornerRadius = UDim.new(1, 0)}, bar)
        tabBtns[idx] = {b = tb, bar = bar}
        local sf = mk("ScrollingFrame", {
            Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 2,
            ScrollBarImageColor3 = ACCENT, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
            Visible = false, ZIndex = 3,
        }, holder)
        mk("UIListLayout", {Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder}, sf)
        mk("UIPadding", {PaddingRight = UDim.new(0, 8), PaddingBottom = UDim.new(0, 6)}, sf)
        pages[idx] = sf
        tb.MouseButton1Click:Connect(function() selectTab(idx) end)
        return sf
    end

    ---------------- thành phần ----------------
    local function addSection(page, text)
        mk("TextLabel", {
            Size = UDim2.new(1, 0, 0, 18), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 11,
            TextColor3 = SUB, TextXAlignment = Enum.TextXAlignment.Left, Text = string.upper(text), ZIndex = 3,
        }, page)
    end

    local function addLabel(page, text, h)
        return mk("TextLabel", {
            Size = UDim2.new(1, 0, 0, h or 34), BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextSize = 12,
            TextColor3 = SUB, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
            TextWrapped = true, Text = text, ZIndex = 3,
        }, page)
    end

    local function card(page, h)
        local f = mk("Frame", {Size = UDim2.new(1, 0, 0, h), BackgroundColor3 = CARD, BackgroundTransparency = 0.22, BorderSizePixel = 0, ZIndex = 3}, page)
        mk("UICorner", {CornerRadius = UDim.new(0, 8)}, f)
        mk("UIStroke", {Thickness = 1, Color = LINE}, f)
        return f
    end

    local function addToggle(page, text, init, cb)
        local on = init
        local row = card(page, 36)
        local b = mk("TextButton", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 4}, row)
        mk("TextLabel", {
            Position = UDim2.new(0, 12, 0, 0), Size = UDim2.new(1, -70, 1, 0), BackgroundTransparency = 1,
            Font = Enum.Font.GothamMedium, TextSize = 13, TextColor3 = TEXT, TextXAlignment = Enum.TextXAlignment.Left,
            Text = text, ZIndex = 4,
        }, row)
        local sw = mk("Frame", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(34, 18), BackgroundColor3 = OFFC, ZIndex = 4}, row)
        mk("UICorner", {CornerRadius = UDim.new(1, 0)}, sw)
        local knob = mk("Frame", {Size = UDim2.fromOffset(14, 14), Position = UDim2.fromOffset(2, 2), BackgroundColor3 = WHITE, ZIndex = 5}, sw)
        mk("UICorner", {CornerRadius = UDim.new(1, 0)}, knob)
        local function render()
            tween(sw, 0.15, {BackgroundColor3 = on and ACCENT or OFFC})
            tween(knob, 0.15, {Position = on and UDim2.fromOffset(18, 2) or UDim2.fromOffset(2, 2)})
        end
        render()
        b.MouseButton1Click:Connect(function()
            on = not on
            render()
            cb(on)
        end)
    end

    local function segmented(page, title, opts, isSel, onPick, multi)
        mk("TextLabel", {
            Size = UDim2.new(1, 0, 0, 16), BackgroundTransparency = 1, Font = Enum.Font.GothamMedium, TextSize = 12,
            TextColor3 = SUB, TextXAlignment = Enum.TextXAlignment.Left, Text = title, ZIndex = 3,
        }, page)
        local box = mk("Frame", {Size = UDim2.new(1, 0, 0, 32), BackgroundTransparency = 1, ZIndex = 3}, page)
        local list = {}
        local function refresh()
            for _, o in ipairs(list) do
                local sel = isSel(o.val)
                tween(o.b, 0.15, {BackgroundColor3 = sel and ACCENT or CARD, TextColor3 = sel and WHITE or SUB})
            end
        end
        for i, o in ipairs(opts) do
            local b = mk("TextButton", {
                Size = UDim2.new(1 / #opts, -6, 1, 0), Position = UDim2.new((i - 1) / #opts, (i == 1) and 0 or 3, 0, 0),
                AutoButtonColor = false, Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = SUB,
                Text = o[1], BackgroundColor3 = CARD, ZIndex = 3,
            }, box)
            mk("UICorner", {CornerRadius = UDim.new(0, 7)}, b)
            mk("UIStroke", {Thickness = 1, Color = LINE}, b)
            list[#list + 1] = {b = b, val = o[2]}
            b.MouseButton1Click:Connect(function() onPick(o[2]) refresh() end)
        end
        refresh()
        return refresh
    end

    local function addChoice(page, title, opts, get, set)
        return segmented(page, title, opts, function(v) return get() == v end, set)
    end
    local function addKeys(page, title, keys, tbl)
        local opts = {}
        for _, k in ipairs(keys) do opts[#opts + 1] = {k, k} end
        segmented(page, title, opts, function(v) return tbl[v] end, function(v) tbl[v] = not tbl[v] end)
    end

    local function addSlider(page, text, min, max, init, step, cb)
        local f = card(page, 46)
        local lbl = mk("TextLabel", {
            Position = UDim2.new(0, 12, 0, 5), Size = UDim2.new(1, -24, 0, 18), BackgroundTransparency = 1,
            Font = Enum.Font.GothamMedium, TextSize = 13, TextColor3 = TEXT, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4,
        }, f)
        local val = init
        local valLbl = mk("TextLabel", {
            Position = UDim2.new(0, 12, 0, 5), Size = UDim2.new(1, -24, 0, 18), BackgroundTransparency = 1,
            Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = ACCENT, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 4,
        }, f)
        lbl.Text = text
        local bar = mk("Frame", {Position = UDim2.new(0, 12, 0, 32), Size = UDim2.new(1, -24, 0, 4), BackgroundColor3 = OFFC, BorderSizePixel = 0, ZIndex = 4}, f)
        mk("UICorner", {CornerRadius = UDim.new(1, 0)}, bar)
        local fill = mk("Frame", {Size = UDim2.fromScale(0, 1), BackgroundColor3 = ACCENT, BorderSizePixel = 0, ZIndex = 5}, bar)
        mk("UICorner", {CornerRadius = UDim.new(1, 0)}, fill)
        local knob = mk("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(12, 12), Position = UDim2.fromScale(0, 0.5), BackgroundColor3 = WHITE, ZIndex = 6}, bar)
        mk("UICorner", {CornerRadius = UDim.new(1, 0)}, knob)
        local hit = mk("TextButton", {Position = UDim2.new(0, 6, 0, 24), Size = UDim2.new(1, -12, 0, 22), BackgroundTransparency = 1, Text = "", ZIndex = 7}, f)

        local function render()
            local a = (val - min) / (max - min)
            fill.Size = UDim2.fromScale(a, 1)
            knob.Position = UDim2.fromScale(a, 0.5)
            valLbl.Text = string.format("%g", val)
        end
        local function setFromX(x)
            local a = math.clamp((x - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1)
            local v = math.clamp(math.floor((min + (max - min) * a) / step + 0.5) * step, min, max)
            if v ~= val then val = v render() cb(v) end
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
            if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then dragging = false end
        end)
    end

    ---------------- TAB 1: FARM ----------------
    local pFarm = newPage("Farm")
    addSection(pFarm, "Vật chất kì dị")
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
            State.aimOn, State.aimPos = false, nil
            setStatus("Đang tắt")
        end
    end)
    addLabel(pFarm, "Mua thuyền ở NPC gần nhất → lái tới Tàu Ma → đi thẳng tới cửa → gom quái → đánh.", 48)

    ---------------- TAB 2: CHIẾN ĐẤU ----------------
    local pFight = newPage("Chiến đấu")
    addSection(pFight, "Vũ khí")
    addChoice(pFight, "Vũ khí đánh thường", {{"Võ", "Melee"}, {"Kiếm", "Sword"}, {"Trái", "Blox Fruit"}},
        function() return State.weapon end, function(v) State.weapon = v end)
    addToggle(pFight, "Fast Attack", S.fastAttack, function(on) S.fastAttack = on end)
    local refreshPreset = segmented(pFight, "Tốc độ đánh", {{"Chậm", 0.15}, {"Vừa", 0.08}, {"Nhanh", 0.036}, {"Siêu nhanh", 0.015}},
        function(v) return math.abs(S.attackRate - v) < 0.0005 end, function(v) S.attackRate = v end)
    addToggle(pFight, "Haki vũ trang", S.haki, function(on) S.haki = on end)
    addSection(pFight, "Trái Quỷ")
    addToggle(pFight, "Đánh bằng chiêu Trái Quỷ", S.skillsOn, function(on) S.skillsOn = on end)
    addKeys(pFight, "Chiêu dùng", {"Z", "X", "C", "V", "F"}, S.skills)
    addSlider(pFight, "Giữ phím mỗi chiêu (giây)", 0, 3, S.skillHold, 0.1, function(v) S.skillHold = v end)
    addSlider(pFight, "Nghỉ giữa các chiêu (giây)", 0.1, 2, S.skillDelay, 0.05, function(v) S.skillDelay = v end)
    addSection(pFight, "Gom quái")
    addToggle(pFight, "Gom quái", S.bring, function(on)
        S.bring = on
        State.bringBroken, State.bringFail = false, 0
        if not on then clearBring() end
    end)
    addSlider(pFight, "Số quái gom", 1, 12, S.bringCount, 1, function(v) S.bringCount = v end)
    addSlider(pFight, "Độ cao trên đầu quái", 4, 30, S.hover, 1, function(v) S.hover = v end)

    ---------------- TAB 3: CÀI ĐẶT ----------------
    local pSet = newPage("Cài đặt")
    addSection(pSet, "Tốc độ")
    addSlider(pSet, "Tốc độ bay", 50, 300, S.flySpeed, 10, function(v) S.flySpeed = v end)
    addSlider(pSet, "Tốc độ thuyền", 100, 500, S.boatSpeed, 10, function(v) S.boatSpeed = v end)
    addSlider(pSet, "Fast Attack (giây/lần, nhỏ = nhanh)", 0.01, 0.2, S.attackRate, 0.005, function(v) S.attackRate = v refreshPreset() end)
    addSection(pSet, "Phạm vi")
    addSlider(pSet, "Tầm đánh nhanh (studs)", 20, 100, S.attackRange, 5, function(v) S.attackRange = v end)
    addSlider(pSet, "Tầm gom quái (studs)", 100, 500, S.bringRange, 25, function(v) S.bringRange = v end)
    addSection(pSet, "Khác")
    addChoice(pSet, "Cách bấm phím chiêu (đổi nếu chiêu không ra)", {{"VIM", "vim"}, {"Keypress (PC)", "press"}},
        function() return S.keyMode end, function(v) S.keyMode = v end)
    addToggle(pSet, "Xuyên tường khi farm", S.noclip, function(on) S.noclip = on end)
    addToggle(pSet, "Chống AFK", State.antiAfk ~= false, function(on) State.antiAfk = on end)

    selectTab(1)

    -- thanh trạng thái
    mk("Frame", {Position = UDim2.new(0, 129, 1, -30), Size = UDim2.new(1, -129, 0, 1), BackgroundColor3 = LINE, BorderSizePixel = 0, ZIndex = 3}, main)
    statusLabel = mk("TextLabel", {
        Position = UDim2.new(0, 142, 1, -28), Size = UDim2.new(1, -156, 0, 26), BackgroundTransparency = 1,
        Font = Enum.Font.Gotham, TextSize = 12, TextColor3 = SUB, TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd, Text = "Trạng thái: Đang tắt", ZIndex = 3,
    }, main)

    -- mở / đóng
    local opened = true
    local function setOpen(v)
        opened = v
        if v then
            main.Visible = true
            tween(mScale, 0.2, {Scale = 1})
        else
            tween(mScale, 0.15, {Scale = 0.9}).Completed:Wait()
            if not opened then main.Visible = false end
        end
    end
    tween(mScale, 0.25, {Scale = 1})
    closeBtn.MouseButton1Click:Connect(function() task.spawn(setOpen, false) end)

    -- kéo menu bằng thanh trên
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
            if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then dragging = false end
        end)
    end

    -- bấm nút vuông = bật/tắt menu, kéo = di chuyển nút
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
        State.aimOn = false
        pcall(function() RunService:UnbindFromRenderStep("KienAim") end)
        if State.menuConn then State.menuConn:Disconnect() end
        killGui("KienIntro") killGui("KienMenu") killGui("KienReopen")
    end
end
killGui("KienIntro") killGui("KienMenu") killGui("KienReopen")

local menuShown = false
local function safeBuild()
    killGui("KienMenu")
    dbg("bước 5: dựng menu...")
    local ok, err = pcall(buildMenu)
    if not ok then
        warn("[KienHub] LỖI MENU: " .. tostring(err))
        notify("Lỗi menu: " .. tostring(err))
    else
        menuShown = true
        dbg("bước 6: menu đã dựng xong")
        notify("Menu đã sẵn sàng - bấm nút logo để mở/đóng")
    end
end

-- thanh kéo ẩn ở mép phải phía trên: kéo sang trái (hoặc chạm) để dựng lại / bật menu
do
    local ok, err = pcall(function()
        local g = newGui("KienReopen", 999)
        local tab = mk("TextButton", {
            AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 70), Size = UDim2.fromOffset(12, 64),
            BackgroundColor3 = Color3.fromRGB(225, 35, 45), BackgroundTransparency = 0.55, Text = "", AutoButtonColor = false, ZIndex = 50,
        }, g)
        mk("UICorner", {CornerRadius = UDim.new(0, 6)}, tab)
        local startX, dragging, fired
        tab.InputBegan:Connect(function(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
                dragging, fired, startX = true, false, i.Position.X
                tween(tab, 0.15, {BackgroundTransparency = 0.1, Size = UDim2.fromOffset(20, 64)})
            end
        end)
        UIS.InputChanged:Connect(function(i)
            if dragging and not fired and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
                if startX - i.Position.X > 40 then
                    fired = true
                    safeBuild()
                end
            end
        end)
        UIS.InputEnded:Connect(function(i)
            if dragging and (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then
                dragging = false
                tween(tab, 0.2, {BackgroundTransparency = 0.55, Size = UDim2.fromOffset(12, 64)})
                if not fired then safeBuild() end -- chạm nhẹ cũng mở lại
            end
        end)
    end)
    if not ok then warn("[KienHub] không tạo được thanh mở lại: " .. tostring(err)) end
end

dbg("bước 4: bắt đầu intro")
-- intro chạy ở luồng riêng, KHÔNG chặn script; nếu intro lỗi/treo thì menu vẫn hiện
task.spawn(function()
    local okIntro, errIntro = pcall(playIntro, function()
        if not menuShown then safeBuild() end
    end)
    if not okIntro then
        warn("[KienHub] LỖI INTRO: " .. tostring(errIntro))
        killGui("KienIntro")
        if not menuShown then safeBuild() end
    end
end)
-- chốt chặn: sau 20 giây mà menu chưa hiện thì bỏ intro, hiện menu luôn
task.delay(20, function()
    if not menuShown then
        warn("[KienHub] intro quá lâu -> bỏ intro, mở menu luôn")
        killGui("KienIntro")
        safeBuild()
    end
end)
