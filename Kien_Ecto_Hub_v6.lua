--[[
    KIÊN HUB v6 - Auto Farm Vật Chất Kì Dị (Ectoplasm)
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

local function mk(class, props, parent)
    local o = Instance.new(class)
    for k, v in pairs(props) do o[k] = v end
    o.Parent = parent
    return o
end

local function getParent()
    local ok, p = pcall(function() return (gethui and gethui()) or game:GetService("CoreGui") end)
    if ok and p then return p end
    return lp:WaitForChild("PlayerGui")
end

local function newGui(name, order)
    return mk("ScreenGui", {
        Name = name, IgnoreGuiInset = true, ResetOnSpawn = false,
        DisplayOrder = order or 10, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    }, getParent())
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
    pcall(function()
        VU:CaptureController()
        VU:ClickButton2(Vector2.new())
    end)
end)

-------------------------------------------------- ÂM THANH (tự chọn cái tải được)
local function loadFirstSound(parent, ids, volume)
    for _, id in ipairs(ids) do
        local s = mk("Sound", {SoundId = id, Volume = volume}, parent)
        pcall(function() Content:PreloadAsync({s}) end)
        local t0 = tick()
        while not s.IsLoaded and tick() - t0 < 2 do task.wait() end
        if s.IsLoaded and s.TimeLength > 0 then return s end
        s:Destroy()
    end
end
local function play(s) if s then pcall(function() s:Play() end) end end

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
        amb = loadFirstSound(gui, AMBIENT_IDS, 4)
        sting = loadFirstSound(gui, SCARE_IDS, 10)
        loaded = true
    end)

    -- 1) màn hình sáng lên
    tween(flash, 1.1, {BackgroundTransparency = 0}).Completed:Wait()
    task.wait(0.25)
    -- 2) tối dần, vignette hiện
    tween(flash, 1.0, {BackgroundColor3 = Color3.new(0, 0, 0)})
    for _, v in ipairs(vig) do tween(v, 1.6, {BackgroundTransparency = 0}) end
    task.wait(1.2)
    local t0 = tick()
    while not loaded and tick() - t0 < 6 do task.wait() end
    task.wait(0.3)

    -- 3) ma xuất hiện từ từ + tiếng rùng rợn
    play(amb or sting)
    local T = 3.8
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
    while tick() - t0 < 1.1 do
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
        task.wait(math.random() < 0.08 and 0.12 or 0.03)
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

local CommF = RS:WaitForChild("Remotes"):WaitForChild("CommF_")

-- noclip nhân vật khi farm
RunService.Stepped:Connect(function()
    if State.farm and lp.Character then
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
    speed = speed or FLY_SPEED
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
    flyTo(dealer:GetPivot() * CFrame.new(0, 3, 4), FLY_SPEED)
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
    local shipPos, shipName, shipDist = findShip()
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
    pcall(function() seat.MaxSpeed = BOAT_SPEED end)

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
            driver.step(flat.Unit * BOAT_SPEED + Vector3.new(0, vy, 0),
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
            if not sailTo(shipPos, 100, "Lái thuyền tới " .. tostring(shipName) .. " (tốc độ " .. BOAT_SPEED .. ")...") then return end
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

-- nhảy khỏi thuyền, bay lên cổng rồi vào Tàu Ma
local function enterShip(shipPos)
    local h = hum()
    if h and h.Sit then
        h.Sit = false
        h.Jump = true
        task.wait(0.4)
    end
    holdOn()

    if shipPos then
        setStatus("Nhảy lên, bay tìm cổng Tàu Ma...")
        local r = hrp()
        if r then flyTo(r.CFrame * CFrame.new(0, 40, 0), FLY_SPEED) end
        local door = findDoor(shipPos)
        if door and State.farm then
            setStatus("Bay vào cổng: " .. door.Name)
            flyTo(door.CFrame, FLY_SPEED)
            task.wait(0.8)
            if inInterior() then return true end
        end
    end

    setStatus("Vào Tàu Ma...")
    for _ = 1, 3 do
        if not State.farm then return false end
        pcall(function() CommF:InvokeServer("requestEntrance", SHIP_ENTRANCE) end)
        for _ = 1, 12 do
            task.wait(0.5)
            if inInterior() then return true end
        end
    end
    setStatus("Chưa vào được tàu - thử lại...")
    return false
end

-------------------------------------------------- VŨ KHÍ + ĐÁNH
local function equipWeapon()
    local c, h = lp.Character, hum()
    if not (c and h) then return end
    local cur = c:FindFirstChildOfClass("Tool")
    if cur and cur.ToolTip == State.weapon then return end
    for _, t in ipairs(lp.Backpack:GetChildren()) do
        if t:IsA("Tool") and t.ToolTip == State.weapon then
            h:EquipTool(t)
            return
        end
    end
end

-- ĐÁNH BẰNG REMOTE (fast attack): báo server đã đánh trúng tất cả quái trong tầm
local RegisterAttack, RegisterHit
local function findRemotes()
    local m = RS:FindFirstChild("Modules")
    local net = m and m:FindFirstChild("Net")
    if not net then return end
    RegisterAttack = net:FindFirstChild("RE/RegisterAttack")
    RegisterHit = net:FindFirstChild("RE/RegisterHit")
end

local function remoteAttack()
    if not (RegisterAttack and RegisterHit) then findRemotes() end
    if not (RegisterAttack and RegisterHit) then return end
    local r = hrp()
    local folder = workspace:FindFirstChild("Enemies")
    if not (r and folder) then return end
    local hits, head = {}, nil
    for _, e in ipairs(folder:GetChildren()) do
        local h = e:FindFirstChildOfClass("Humanoid")
        local er = e:FindFirstChild("HumanoidRootPart")
        if h and er and h.Health > 0 and (er.Position - r.Position).Magnitude <= 80 then
            local part = e:FindFirstChild("Head") or er
            table.insert(hits, {e, part})
            head = head or part
        end
    end
    if #hits == 0 then return end
    pcall(function() RegisterAttack:FireServer(0) end)
    pcall(function() RegisterHit:FireServer(head, hits) end)
    pcall(function() RegisterHit:FireServer(head, hits, {}, "") end)
end

-- click chuột thật làm dự phòng (đưa chuột ảo vào giữa màn hình, camera đang nhìn vào quái)
local function click()
    local c = workspace.CurrentCamera.ViewportSize / 2
    pcall(function()
        VIM:SendMouseMoveEvent(c.X, c.Y, game)
        VIM:SendMouseButtonEvent(c.X, c.Y, 0, true, game, 1)
        VIM:SendMouseButtonEvent(c.X, c.Y, 0, false, game, 1)
    end)
    pcall(function()
        VU:CaptureController()
        VU:ClickButton1(Vector2.new(c.X, c.Y))
    end)
    local tool = lp.Character and lp.Character:FindFirstChildOfClass("Tool")
    if tool then pcall(function() tool:Activate() end) end
end

task.spawn(function()
    local lastClick = 0
    while true do
        if State.farm and State.attacking then
            remoteAttack()
            if tick() - lastClick > 0.1 then
                lastClick = tick()
                click()
            end
            task.wait(0.03)
        else
            task.wait(0.2)
        end
    end
end)

-------------------------------------------------- GOM QUÁI + ĐÁNH
local function combat(mobs)
    local r = hrp()
    if not r then return end

    pcall(function() sethiddenproperty(lp, "SimulationRadius", math.huge) end)
    pcall(function() lp.MaximumSimulationRadius = math.huge end)

    -- bật Haki vũ trang nếu chưa có
    pcall(function()
        if lp.Character and not lp.Character:FindFirstChild("HasBuso") then
            CommF:InvokeServer("Buso")
        end
    end)

    local lead, bd = nil, math.huge
    for _, m in ipairs(mobs) do
        local d = (m.HumanoidRootPart.Position - r.Position).Magnitude
        if d < bd then lead, bd = m, d end
    end
    local P = lead.HumanoidRootPart.Position + Vector3.new(0, 10, 0)
    if bd > 40 then
        State.attacking = false
        setStatus("Bay tới quái...")
        flyTo(CFrame.new(P), FLY_SPEED)
    end

    holdOn()
    P = (hrp() and hrp().Position) or P
    local G = P + Vector3.new(0, 0, -5) -- điểm gom quái ngay trước mặt

    State.attacking = true
    local t0 = tick()
    while State.farm and tick() - t0 < 3 do
        local live = shipMobs()
        if #live == 0 then break end
        setStatus("Gom " .. #live .. " quái & đánh")
        equipWeapon()

        local rr = hrp()
        if not rr then break end
        -- đứng THẲNG, nhìn về phía quái
        rr.CFrame = CFrame.lookAt(P, Vector3.new(G.X, P.Y, G.Z))
        rr.AssemblyLinearVelocity = Vector3.zero

        for _, m in ipairs(live) do
            local mr = m:FindFirstChild("HumanoidRootPart")
            local mh = m:FindFirstChildOfClass("Humanoid")
            if mr and mh then
                mr.CFrame = CFrame.new(G)
                mr.AssemblyLinearVelocity = Vector3.zero
                mr.CanCollide = false
                mh.WalkSpeed = 0
            end
        end

        local cam = workspace.CurrentCamera
        cam.CFrame = CFrame.lookAt(cam.CFrame.Position, G)
        RunService.Heartbeat:Wait()
    end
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
                setStatus("Thuyền lỗi 2 lần - chuyển sang dịch chuyển thẳng vào tàu")
                task.wait(1.5)
            end
        end
    else
        enterShip()
    end
end

local function farmLoop(token)
    while State.farm and State.token == token do
        local ok, err = pcall(step)
        if not ok then warn("[KienHub]", err) task.wait(1) end
        task.wait(0.05)
    end
    State.attacking = false
    holdOff()
    setStatus("Đang tắt")
end

-------------------------------------------------- MENU
local function buildMenu()
    local gui = newGui("KienMenu", 100)

    -- nút logo bật/tắt menu (kéo được, viền sáng xoay)
    local btn = mk("ImageButton", {
        Size = UDim2.fromOffset(60, 60), Position = UDim2.new(0, 20, 0.5, -30),
        BackgroundColor3 = Color3.fromRGB(20, 20, 28), Image = LOGO_ID, ZIndex = 5,
    }, gui)
    mk("UICorner", {CornerRadius = UDim.new(1, 0)}, btn)
    mk("UIStroke", {Thickness = 3, Color = PURPLE}, btn)

    local main = mk("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(470, 300), BackgroundColor3 = Color3.fromRGB(16, 16, 24),
        BorderSizePixel = 0, ClipsDescendants = true,
    }, gui)
    mk("UICorner", {CornerRadius = UDim.new(0, 16)}, main)
    local mStroke = mk("UIStroke", {Thickness = 2, Color = Color3.new(1, 1, 1)}, main)
    local mGrad = mk("UIGradient", {Color = rainbow()}, mStroke)
    local mScale = mk("UIScale", {Scale = 0.6}, main)
    mk("UIGradient", {
        Color = ColorSequence.new(Color3.fromRGB(26, 20, 40), Color3.fromRGB(12, 12, 20)), Rotation = 90,
    }, main)

    -- logo nền
    mk("ImageLabel", {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52),
        Size = UDim2.fromOffset(270, 270), BackgroundTransparency = 1, Image = LOGO_ID,
        ImageTransparency = 0.86, ZIndex = 1,
    }, main)

    -- hạt bay nền
    local parts = {}
    for i = 1, 12 do
        local s = math.random(3, 7)
        parts[i] = {
            f = mk("Frame", {
                Size = UDim2.fromOffset(s, s), BackgroundColor3 = (i % 2 == 0) and PURPLE or CYAN,
                BackgroundTransparency = math.random(55, 85) / 100, BorderSizePixel = 0, ZIndex = 1,
                Position = UDim2.fromOffset(math.random(0, 460), math.random(0, 290)),
            }, main),
            sp = math.random(12, 40),
        }
        mk("UICorner", {CornerRadius = UDim.new(1, 0)}, parts[i].f)
    end

    local titleLbl = mk("TextLabel", {
        Size = UDim2.new(1, 0, 0, 46), BackgroundTransparency = 1, Font = Enum.Font.GothamBlack,
        TextSize = 22, TextColor3 = Color3.new(1, 1, 1), Text = "KIÊN HUB  •  Vật Chất Kì Dị", ZIndex = 3,
    }, main)
    mk("UIGradient", {Color = rainbow()}, titleLbl)

    -- hiệu ứng chạy liên tục: viền xoay + hạt bay
    RunService.RenderStepped:Connect(function(dt)
        mGrad.Rotation = (mGrad.Rotation + 90 * dt) % 360
        if main.Visible then
            for _, p in ipairs(parts) do
                local pos = p.f.Position
                local y = pos.Y.Offset - p.sp * dt
                if y < -10 then y = 300 end
                p.f.Position = UDim2.fromOffset(pos.X.Offset, y)
            end
        end
    end)

    -- toggle farm
    local row = mk("TextButton", {
        Size = UDim2.new(1, -40, 0, 42), Position = UDim2.new(0, 20, 0, 56),
        BackgroundColor3 = Color3.fromRGB(32, 32, 44), AutoButtonColor = false, Font = Enum.Font.GothamBold,
        TextSize = 15, TextColor3 = Color3.new(1, 1, 1), TextXAlignment = Enum.TextXAlignment.Left,
        Text = "   Auto Farm Vật Chất Kì Dị", ZIndex = 3,
    }, main)
    mk("UICorner", {CornerRadius = UDim.new(0, 10)}, row)
    local rowStroke = mk("UIStroke", {Thickness = 1.5, Color = Color3.fromRGB(60, 60, 80)}, row)
    local sw = mk("Frame", {
        Size = UDim2.fromOffset(46, 24), Position = UDim2.new(1, -58, 0.5, -12),
        BackgroundColor3 = Color3.fromRGB(70, 70, 82), ZIndex = 4,
    }, row)
    mk("UICorner", {CornerRadius = UDim.new(1, 0)}, sw)
    local knob = mk("Frame", {
        Size = UDim2.fromOffset(20, 20), Position = UDim2.fromOffset(2, 2),
        BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 5,
    }, sw)
    mk("UICorner", {CornerRadius = UDim.new(1, 0)}, knob)

    local GREEN = Color3.fromRGB(50, 205, 100)
    local function renderSwitch()
        local on = State.farm
        sw.BackgroundColor3 = on and GREEN or Color3.fromRGB(70, 70, 82)
        knob.Position = on and UDim2.fromOffset(24, 2) or UDim2.fromOffset(2, 2)
        rowStroke.Color = on and GREEN or Color3.fromRGB(60, 60, 80)
    end
    row.MouseButton1Click:Connect(function()
        State.farm = not State.farm
        renderSwitch()
        if State.farm then
            State.token += 1
            State.useBoat = true
            State.boatFails = 0
            task.spawn(farmLoop, State.token)
        else
            State.attacking = false
            holdOff()
            setStatus("Đang tắt")
        end
    end)

    -- chọn vũ khí
    mk("TextLabel", {
        Position = UDim2.new(0, 20, 0, 112), Size = UDim2.new(1, -40, 0, 20), BackgroundTransparency = 1,
        Font = Enum.Font.GothamMedium, TextSize = 14, TextColor3 = Color3.fromRGB(205, 205, 220),
        TextXAlignment = Enum.TextXAlignment.Left, Text = "Chọn vũ khí (Fast Attack đánh thường):", ZIndex = 3,
    }, main)

    local opts = {{"Võ (Melee)", "Melee"}, {"Kiếm", "Sword"}, {"Trái", "Blox Fruit"}}
    local btns = {}
    local function refresh()
        for _, o in ipairs(btns) do
            local sel = (State.weapon == o.val)
            tween(o.b, 0.2, {BackgroundColor3 = sel and PURPLE or Color3.fromRGB(32, 32, 44)})
        end
    end
    for i, o in ipairs(opts) do
        local b = mk("TextButton", {
            Size = UDim2.new(1 / 3, -10, 0, 38), Position = UDim2.new((i - 1) / 3, (i == 1) and 20 or 8, 0, 138),
            AutoButtonColor = false, Font = Enum.Font.GothamBold, TextSize = 14,
            TextColor3 = Color3.new(1, 1, 1), Text = o[1], BackgroundColor3 = Color3.fromRGB(32, 32, 44), ZIndex = 3,
        }, main)
        mk("UICorner", {CornerRadius = UDim.new(0, 10)}, b)
        table.insert(btns, {b = b, val = o[2]})
        b.MouseButton1Click:Connect(function()
            State.weapon = o[2]
            refresh()
        end)
    end
    refresh()

    mk("TextLabel", {
        Position = UDim2.new(0, 20, 0, 192), Size = UDim2.new(1, -40, 0, 36), BackgroundTransparency = 1,
        Font = Enum.Font.Gotham, TextSize = 13, TextColor3 = Color3.fromRGB(170, 170, 190),
        TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, ZIndex = 3,
        Text = "Tự quét NPC bán thuyền gần nhất → mua thuyền → lái (xuyên tường) → nhảy vào Tàu Ma → gom quái.\n"
            .. "Bay: " .. FLY_SPEED .. "  |  Thuyền: " .. BOAT_SPEED,
    }, main)

    statusLabel = mk("TextLabel", {
        Position = UDim2.new(0, 20, 1, -34), Size = UDim2.new(1, -40, 0, 22), BackgroundTransparency = 1,
        Font = Enum.Font.GothamMedium, TextSize = 13, TextColor3 = Color3.fromRGB(150, 255, 170),
        TextXAlignment = Enum.TextXAlignment.Left, Text = "Trạng thái: Đang tắt", ZIndex = 3,
    }, main)

    -- mở / đóng menu có hiệu ứng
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

    -- bấm logo = bật/tắt menu, kéo = di chuyển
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
playIntro(buildMenu)
