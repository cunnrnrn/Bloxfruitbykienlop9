--[[
    KIÊN HUB v4 - Auto Farm Vật Chất Kì Dị (Ectoplasm)
    Chưa test trong game, tên NPC/remote có thể cần chỉnh khi game update.
]]

-------------------------------------------------- CẤU HÌNH
local GHOST_ID    = "rbxassetid://113293358609922"  -- ảnh con ma
local LOGO_ID     = "rbxassetid://110412156058917"  -- logo Kiên
local SCARE_SOUND = "rbxassetid://0"                -- <<< DÁN ID ÂM THANH HÙ VÀO ĐÂY (VD: rbxassetid://123456)
local FLY_SPEED   = 150                             -- tốc độ bay của nhân vật
local BOAT_SPEED  = 350                             -- tốc độ thuyền
local SAIL_HEIGHT = 90                              -- độ cao thuyền khi chạy (tránh va nhà/vật cản)
local BOAT_NAME   = "PirateBrigade"
local ECTO_MOBS   = {"Ship Deckhand", "Ship Engineer", "Ship Steward", "Ship Officer"}
local SHIP_ENTRANCE = Vector3.new(923.21252441406, 126.9760055542, 32852.83203125) -- điểm vào BÊN TRONG Tàu Ma (không phải chỗ tàu đậu trên biển)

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

local function getParent()
    local ok, p = pcall(function() return (gethui and gethui()) or game:GetService("CoreGui") end)
    if ok and p then return p end
    return lp:WaitForChild("PlayerGui")
end

local function newGui(name, order)
    local g = Instance.new("ScreenGui")
    g.Name = name
    g.IgnoreGuiInset = true
    g.ResetOnSpawn = false
    g.DisplayOrder = order or 10
    g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    g.Parent = getParent()
    return g
end

local function tween(obj, t, props, style, dir)
    local tw = TS:Create(obj, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
    tw:Play()
    return tw
end

-------------------------------------------------- TRẠNG THÁI
local State = {farm = false, weapon = "Melee", attacking = false, token = 0, travel = "tp"} -- travel: tp (dịch chuyển) | boat (thuyền)
local statusLabel
local function setStatus(t)
    if statusLabel then statusLabel.Text = "Trạng thái: " .. t end
end

-------------------------------------------------- INTRO
local function playIntro(done)
    local gui = newGui("KienIntro", 1000000)

    local flash = Instance.new("Frame")
    flash.Size = UDim2.fromScale(1, 1)
    flash.BackgroundColor3 = Color3.new(1, 1, 1)
    flash.BackgroundTransparency = 1
    flash.BorderSizePixel = 0
    flash.Parent = gui

    local ghost = Instance.new("ImageLabel")
    ghost.AnchorPoint = Vector2.new(0.5, 0.5)
    ghost.Position = UDim2.fromScale(0.5, 0.5)
    ghost.Size = UDim2.fromScale(0.3, 0.5)
    ghost.BackgroundTransparency = 1
    ghost.Image = GHOST_ID
    ghost.ScaleType = Enum.ScaleType.Fit
    ghost.ImageTransparency = 1
    ghost.ZIndex = 2
    ghost.Parent = gui

    -- logo + thanh load tạo sẵn, ẩn, để hiện ra NGAY không bị trễ
    local logo = Instance.new("ImageLabel")
    logo.AnchorPoint = Vector2.new(0.5, 0.5)
    logo.Position = UDim2.fromScale(0.5, 0.4)
    logo.Size = UDim2.fromOffset(220, 220)
    logo.BackgroundTransparency = 1
    logo.Image = LOGO_ID
    logo.Visible = false
    logo.ZIndex = 3
    logo.Parent = gui

    local barBg = Instance.new("Frame")
    barBg.AnchorPoint = Vector2.new(0.5, 0)
    barBg.Position = UDim2.new(0.5, 0, 0.4, 150)
    barBg.Size = UDim2.fromOffset(360, 14)
    barBg.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
    barBg.BorderSizePixel = 0
    barBg.Visible = false
    barBg.ZIndex = 3
    barBg.Parent = gui
    Instance.new("UICorner", barBg).CornerRadius = UDim.new(1, 0)

    local fill = Instance.new("Frame")
    fill.Size = UDim2.fromScale(0, 1)
    fill.BackgroundColor3 = Color3.fromRGB(170, 60, 255)
    fill.BorderSizePixel = 0
    fill.ZIndex = 4
    fill.Parent = barBg
    Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)

    local pct = Instance.new("TextLabel")
    pct.AnchorPoint = Vector2.new(0.5, 0)
    pct.Position = UDim2.new(0.5, 0, 0.4, 172)
    pct.Size = UDim2.fromOffset(200, 24)
    pct.BackgroundTransparency = 1
    pct.Font = Enum.Font.GothamBold
    pct.TextSize = 18
    pct.TextColor3 = Color3.new(1, 1, 1)
    pct.Text = "0%"
    pct.Visible = false
    pct.ZIndex = 3
    pct.Parent = gui

    local snd = Instance.new("Sound")
    snd.SoundId = SCARE_SOUND
    snd.Volume = 10
    snd.Parent = gui

    -- tải trước ảnh + âm thanh trong lúc màn hình sáng/tối
    local loaded = false
    task.spawn(function()
        pcall(function() Content:PreloadAsync({ghost, logo, snd}) end)
        loaded = true
    end)

    -- 1) màn hình sáng lên
    tween(flash, 1.2, {BackgroundTransparency = 0}).Completed:Wait()
    task.wait(0.3)
    -- 2) tối dần
    tween(flash, 1.0, {BackgroundColor3 = Color3.new(0, 0, 0)}).Completed:Wait()
    local t0 = tick()
    while not loaded and tick() - t0 < 5 do task.wait() end
    task.wait(0.4)

    -- 3) ma xuất hiện + KÊU TIẾNG ngay lúc xuất hiện
    pcall(function() snd:Play() end)
    tween(ghost, 3, {ImageTransparency = 0.3, Size = UDim2.fromScale(0.4, 0.65)}, Enum.EasingStyle.Sine)
    task.wait(3.2)

    -- 4) hù bất ngờ
    ghost.ImageTransparency = 0
    tween(ghost, 0.25, {Size = UDim2.fromScale(1.3, 1.6)}, Enum.EasingStyle.Back)
    t0 = tick()
    while tick() - t0 < 0.9 do
        ghost.Position = UDim2.fromScale(0.5 + math.random(-15, 15) / 1000, 0.5 + math.random(-15, 15) / 1000)
        task.wait()
    end

    -- 5) logo hiện LIỀN cùng lúc ma biến mất, không fade, không trễ
    logo.Visible, barBg.Visible, pct.Visible = true, true, true
    ghost:Destroy()

    for i = 0, 100 do
        fill.Size = UDim2.fromScale(i / 100, 1)
        pct.Text = i .. "%"
        task.wait(0.035)
    end
    task.wait(0.3)

    tween(flash, 0.5, {BackgroundTransparency = 1})
    tween(logo, 0.5, {ImageTransparency = 1})
    tween(barBg, 0.5, {BackgroundTransparency = 1})
    tween(fill, 0.5, {BackgroundTransparency = 1})
    tween(pct, 0.5, {TextTransparency = 1}).Completed:Wait()
    gui:Destroy()
    done()
end

-------------------------------------------------- HÀM HỖ TRỢ GAME
local function hrp() local c = lp.Character return c and c:FindFirstChild("HumanoidRootPart") end
local function hum() local c = lp.Character return c and c:FindFirstChildOfClass("Humanoid") end

local CommF = RS:WaitForChild("Remotes"):WaitForChild("CommF_")

-- noclip khi farm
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
    hold = Instance.new("BodyVelocity")
    hold.Velocity = Vector3.zero
    hold.MaxForce = Vector3.new(1e9, 1e9, 1e9)
    hold.Parent = r
end
local function holdOff()
    if hold then hold:Destroy() hold = nil end
end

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

local function myBoat()
    -- đang ngồi trên thuyền nào thì dùng thuyền đó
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

local function nearestBoatDealer()
    local r = hrp()
    local npcs = workspace:FindFirstChild("NPCs")
    if not (r and npcs) then return end
    local best, bd = nil, math.huge
    for _, n in ipairs(npcs:GetChildren()) do
        local nm = n.Name:lower()
        if nm:find("boat") and (nm:find("dealer") or nm:find("seller")) then
            local ok, pos = pcall(function() return n:GetPivot().Position end)
            -- bỏ qua NPC chưa load (nằm ở gốc toạ độ)
            if ok and Vector3.new(pos.X, 0, pos.Z).Magnitude > 50 then
                local d = (pos - r.Position).Magnitude
                if d < bd then best, bd = n, d end
            end
        end
    end
    return best, bd
end

-- tìm Tàu Ma trên bản đồ biển (không tính khu vực bên trong tàu ở z > 20000)
local function findShipOnMap()
    local n = 0
    for _, d in ipairs(workspace:GetDescendants()) do
        n += 1
        if n % 3000 == 0 then task.wait() end
        if d:IsA("Model") and not d:IsDescendantOf(workspace:FindFirstChild("Enemies") or workspace) then
            local nm = d.Name:lower()
            if nm:find("cursed") or nm:find("haunted") then
                local ok, pos = pcall(function() return d:GetPivot().Position end)
                if ok and math.abs(pos.Z) < 20000 then return pos end
            end
        end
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
local function getOnBoat()
    local boat = myBoat()
    if boat then return boat end

    local dealer, dist = nearestBoatDealer()
    if dealer and dist < 2500 then
        setStatus(string.format("Bay tới %s (%d studs)...", dealer.Name, dist))
        flyTo(dealer:GetPivot() * CFrame.new(0, 3, 4), FLY_SPEED)
        task.wait(0.6)
        setStatus("Đang mua thuyền...")
        pcall(function() CommF:InvokeServer("BuyBoat", BOAT_NAME) end)
        for _ = 1, 10 do
            boat = myBoat()
            if boat then return boat end
            task.wait(0.5)
        end
    end

    setStatus("Chưa có thuyền - hãy tự mua 1 thuyền, script sẽ tự dùng")
    for _ = 1, 10 do
        if not State.farm then return end
        boat = myBoat()
        if boat then return boat end
        task.wait(1)
    end
end

local function makeDriver(boat, seat)
    local d = {mode = "physics", vel = Vector3.zero}
    local restore, anchoredParts = {}, {}

    local bv = Instance.new("BodyVelocity")
    bv.MaxForce = Vector3.new(1e10, 1e10, 1e10)
    bv.Velocity = Vector3.zero
    bv.Parent = seat
    local bg = Instance.new("BodyGyro")
    bg.MaxTorque = Vector3.new(1e10, 1e10, 1e10)
    bg.P = 20000
    bg.D = 1000
    bg.CFrame = seat.CFrame
    bg.Parent = seat

    -- tắt lực cũ của thuyền để không kéo ngược
    for _, o in ipairs(boat:GetDescendants()) do
        if o ~= bv and o ~= bg then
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

    local function switchPivot()
        d.mode = "pivot"
        bv.Velocity = Vector3.zero
        for _, o in ipairs(boat:GetDescendants()) do
            if o:IsA("BasePart") and not o.Anchored then
                o.Anchored = true
                table.insert(anchoredParts, o)
            end
        end
    end

    function d.step(targetVel, faceCF, dt)
        d.vel = d.vel:Lerp(targetVel, 1 - math.exp(-5 * dt)) -- tăng/giảm tốc từ từ cho mượt
        if d.mode == "physics" then
            bv.Velocity = d.vel
            if faceCF then bg.CFrame = faceCF end
            -- thuyền không nhúc nhích dù đã ra lệnh -> chuyển sang dịch chuyển trực tiếp
            if targetVel.Magnitude > 50 then
                local now = tick()
                if not d.t0 then
                    d.t0, d.p0 = now, seat.Position
                elseif now - d.t0 > 2 then
                    if (seat.Position - d.p0).Magnitude < 5 then switchPivot() end
                    d.t0 = nil
                end
            end
        else
            local cur = boat:GetPivot()
            local rot = faceCF and (faceCF - faceCF.Position) or (cur - cur.Position)
            boat:PivotTo(CFrame.new(cur.Position + d.vel * dt) * rot)
        end
    end

    function d.cleanup()
        bv:Destroy()
        bg:Destroy()
        for _, o in ipairs(anchoredParts) do o.Anchored = false end
        for _, r in ipairs(restore) do pcall(function() r[1][r[2]] = r[3] end) end
    end
    return d
end

local function sailToShip(boat, shipPos)
    local seat = boat:FindFirstChildWhichIsA("VehicleSeat", true)
    if not seat then return false end
    pcall(function() seat.MaxSpeed = BOAT_SPEED end)

    holdOff() -- gỡ lực giữ nhân vật, tránh kéo ngược khi đang ngồi thuyền
    setStatus("Lên thuyền...")
    local r = hrp()
    if r then r.CFrame = seat.CFrame * CFrame.new(0, 2, 0) end
    task.wait(0.6)

    local target = shipPos
    local driver = makeDriver(boat, seat)
    local baseY = seat.Position.Y
    local topY = baseY + SAIL_HEIGHT
    local lastSit = 0

    local function keepSeated()
        local h = hum()
        if h and h.SeatPart ~= seat and tick() - lastSit > 1 then
            lastSit = tick()
            local rr = hrp()
            if rr then rr.CFrame = seat.CFrame * CFrame.new(0, 2, 0) end
        end
    end
    local function face()
        local p = seat.Position
        return CFrame.lookAt(p, Vector3.new(target.X, p.Y, target.Z))
    end

    pcall(function()
        -- 1) nâng thuyền lên cao
        setStatus("Nâng thuyền lên cao...")
        local t0 = tick()
        while State.farm and seat.Position.Y < topY - 2 and tick() - t0 < 25 do
            local dt = RunService.Heartbeat:Wait()
            keepSeated()
            driver.step(Vector3.new(0, 90, 0), face(), dt)
        end

        -- 2) chạy tới thuyền ma, giữ độ cao
        setStatus("Lái thuyền tới thuyền ma (tốc độ " .. BOAT_SPEED .. ")...")
        while State.farm do
            local dt = RunService.Heartbeat:Wait()
            keepSeated()
            local p = seat.Position
            local flat = Vector3.new(target.X - p.X, 0, target.Z - p.Z)
            if flat.Magnitude < 250 then break end
            local vy = math.clamp((topY - p.Y) * 3, -60, 60)
            driver.step(flat.Unit * BOAT_SPEED + Vector3.new(0, vy, 0), face(), dt)
        end

        -- 3) hạ thuyền xuống mặt biển trước khi nhảy
        setStatus("Hạ thuyền...")
        local t1 = tick()
        while State.farm and seat.Position.Y > baseY + 3 and tick() - t1 < 10 do
            local dt = RunService.Heartbeat:Wait()
            keepSeated()
            driver.step(Vector3.new(0, -80, 0), face(), dt)
        end
    end)

    driver.cleanup()
    return State.farm
end

local function enterShip()
    local h = hum()
    if h and h.Sit then
        h.Sit = false
        h.Jump = true
        task.wait(0.4)
    end
    holdOn()
    setStatus("Dịch chuyển vào Tàu Ma...")
    for _ = 1, 3 do
        if not State.farm then return false end
        pcall(function() CommF:InvokeServer("requestEntrance", SHIP_ENTRANCE) end)
        for _ = 1, 12 do
            task.wait(0.5)
            if inInterior() then return true end
        end
    end
    setStatus("Không vào được tàu (cần Sea 2 + đủ level) - báo lại cho mình")
    task.wait(2)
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

-- đánh thường bằng click thật giữa màn hình: dùng được cho võ / kiếm / trái có M1
local function click()
    local cam = workspace.CurrentCamera
    local c = cam.ViewportSize / 2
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
    while true do
        if State.farm and State.attacking then
            click()
            task.wait(0.06)
        else
            task.wait(0.2)
        end
    end
end)

-------------------------------------------------- GOM QUÁI + ĐÁNH
local function combat(mobs)
    local r = hrp()
    if not r then return end

    -- tăng bán kính để server giao quyền điều khiển quái cho mình
    pcall(function() sethiddenproperty(lp, "SimulationRadius", math.huge) end)
    pcall(function() lp.MaximumSimulationRadius = math.huge end)

    -- điểm lơ lửng: ngay trên con quái gần nhất
    local lead, bd = nil, math.huge
    for _, m in ipairs(mobs) do
        local d = (m.HumanoidRootPart.Position - r.Position).Magnitude
        if d < bd then lead, bd = m, d end
    end
    local P = lead.HumanoidRootPart.Position + Vector3.new(0, 10, 0)
    if bd > 40 then
        State.attacking = false
        setStatus("Bay tới quái...")
        holdOn()
        flyTo(CFrame.new(P), FLY_SPEED)
    end

    holdOn()
    P = (hrp() and hrp().Position) or P
    local G = P + Vector3.new(0, 0, -5) -- điểm gom quái, ngay trước mặt

    setStatus("Gom " .. #mobs .. " quái & đánh")
    State.attacking = true
    local t0 = tick()
    while State.farm and tick() - t0 < 3 do
        local live = shipMobs()
        if #live == 0 then break end
        equipWeapon()

        local rr = hrp()
        if not rr then break end
        -- đứng THẲNG, nhìn về phía quái, không nằm xuống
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

        -- hướng camera vào quái để trái/skill đánh trúng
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
    if State.travel == "boat" then
        local pos = findShipOnMap()
        if pos then
            local boat = getOnBoat()
            if boat then sailToShip(boat, pos) end
            if not State.farm then return end
        else
            setStatus("Không thấy Tàu Ma trên bản đồ (ở xa bị ẩn) - dùng dịch chuyển")
            task.wait(1.5)
        end
    end
    enterShip()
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

    -- nút logo bật/tắt menu (kéo được)
    local btn = Instance.new("ImageButton")
    btn.Size = UDim2.fromOffset(56, 56)
    btn.Position = UDim2.new(0, 20, 0.5, -28)
    btn.BackgroundColor3 = Color3.fromRGB(20, 20, 25)
    btn.Image = LOGO_ID
    btn.Parent = gui
    Instance.new("UICorner", btn).CornerRadius = UDim.new(1, 0)
    local bs = Instance.new("UIStroke", btn)
    bs.Color = Color3.fromRGB(170, 60, 255)
    bs.Thickness = 2

    local main = Instance.new("Frame")
    main.AnchorPoint = Vector2.new(0.5, 0.5)
    main.Position = UDim2.fromScale(0.5, 0.5)
    main.Size = UDim2.fromOffset(460, 306)
    main.BackgroundColor3 = Color3.fromRGB(18, 18, 24)
    main.BorderSizePixel = 0
    main.ClipsDescendants = true
    main.Parent = gui
    Instance.new("UICorner", main).CornerRadius = UDim.new(0, 14)
    local ms = Instance.new("UIStroke", main)
    ms.Color = Color3.fromRGB(170, 60, 255)
    ms.Thickness = 1.5

    -- logo nền
    local bg = Instance.new("ImageLabel")
    bg.AnchorPoint = Vector2.new(0.5, 0.5)
    bg.Position = UDim2.fromScale(0.5, 0.5)
    bg.Size = UDim2.fromOffset(260, 260)
    bg.BackgroundTransparency = 1
    bg.Image = LOGO_ID
    bg.ImageTransparency = 0.85
    bg.Parent = main

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, 0, 0, 44)
    title.BackgroundTransparency = 1
    title.Font = Enum.Font.GothamBold
    title.TextSize = 20
    title.TextColor3 = Color3.fromRGB(220, 170, 255)
    title.Text = "KIÊN HUB  •  Vật Chất Kì Dị"
    title.Parent = main

    -- toggle farm
    local row = Instance.new("TextButton")
    row.Size = UDim2.new(1, -40, 0, 40)
    row.Position = UDim2.new(0, 20, 0, 54)
    row.BackgroundColor3 = Color3.fromRGB(32, 32, 42)
    row.AutoButtonColor = false
    row.Font = Enum.Font.GothamMedium
    row.TextSize = 15
    row.TextColor3 = Color3.new(1, 1, 1)
    row.TextXAlignment = Enum.TextXAlignment.Left
    row.Text = "   Auto Farm Vật Chất Kì Dị"
    row.Parent = main
    Instance.new("UICorner", row).CornerRadius = UDim.new(0, 8)

    local sw = Instance.new("Frame")
    sw.Size = UDim2.fromOffset(44, 22)
    sw.Position = UDim2.new(1, -56, 0.5, -11)
    sw.BackgroundColor3 = Color3.fromRGB(70, 70, 80)
    sw.Parent = row
    Instance.new("UICorner", sw).CornerRadius = UDim.new(1, 0)
    local knob = Instance.new("Frame")
    knob.Size = UDim2.fromOffset(18, 18)
    knob.Position = UDim2.fromOffset(2, 2)
    knob.BackgroundColor3 = Color3.new(1, 1, 1)
    knob.Parent = sw
    Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

    local function renderSwitch()
        local on = State.farm
        tween(sw, 0.15, {BackgroundColor3 = on and Color3.fromRGB(170, 60, 255) or Color3.fromRGB(70, 70, 80)})
        tween(knob, 0.15, {Position = on and UDim2.fromOffset(24, 2) or UDim2.fromOffset(2, 2)})
    end
    row.MouseButton1Click:Connect(function()
        State.farm = not State.farm
        renderSwitch()
        if State.farm then
            State.token += 1
            task.spawn(farmLoop, State.token)
        else
            State.attacking = false
            holdOff()
            setStatus("Đang tắt")
        end
    end)

    -- chọn vũ khí
    local wLabel = Instance.new("TextLabel")
    wLabel.Position = UDim2.new(0, 20, 0, 106)
    wLabel.Size = UDim2.new(1, -40, 0, 20)
    wLabel.BackgroundTransparency = 1
    wLabel.Font = Enum.Font.GothamMedium
    wLabel.TextSize = 14
    wLabel.TextColor3 = Color3.fromRGB(200, 200, 210)
    wLabel.TextXAlignment = Enum.TextXAlignment.Left
    wLabel.Text = "Chọn vũ khí:"
    wLabel.Parent = main

    local opts = {{"Võ (Melee)", "Melee"}, {"Kiếm", "Sword"}, {"Trái", "Blox Fruit"}}
    local btns = {}
    local function refresh()
        for _, o in ipairs(btns) do
            o.b.BackgroundColor3 = (State.weapon == o.val) and Color3.fromRGB(170, 60, 255) or Color3.fromRGB(32, 32, 42)
        end
    end
    for i, o in ipairs(opts) do
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(1 / 3, -10, 0, 36)
        b.Position = UDim2.new((i - 1) / 3, (i == 1) and 20 or 8, 0, 130)
        b.AutoButtonColor = false
        b.Font = Enum.Font.GothamBold
        b.TextSize = 14
        b.TextColor3 = Color3.new(1, 1, 1)
        b.Text = o[1]
        b.Parent = main
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)
        table.insert(btns, {b = b, val = o[2]})
        b.MouseButton1Click:Connect(function()
            State.weapon = o[2]
            refresh()
        end)
    end
    refresh()

    local mLabel = Instance.new("TextLabel")
    mLabel.Position = UDim2.new(0, 20, 0, 176)
    mLabel.Size = UDim2.new(1, -40, 0, 20)
    mLabel.BackgroundTransparency = 1
    mLabel.Font = Enum.Font.GothamMedium
    mLabel.TextSize = 14
    mLabel.TextColor3 = Color3.fromRGB(200, 200, 210)
    mLabel.TextXAlignment = Enum.TextXAlignment.Left
    mLabel.Text = "Cách vào Tàu Ma:"
    mLabel.Parent = main

    local mopts = {{"Dịch chuyển (ổn định)", "tp"}, {"Lái thuyền (thử nghiệm)", "boat"}}
    local mbtns = {}
    local function mrefresh()
        for _, o in ipairs(mbtns) do
            o.b.BackgroundColor3 = (State.travel == o.val) and Color3.fromRGB(170, 60, 255) or Color3.fromRGB(32, 32, 42)
        end
    end
    for i, o in ipairs(mopts) do
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(0.5, -24, 0, 36)
        b.Position = UDim2.new((i - 1) / 2, (i == 1) and 20 or 4, 0, 200)
        b.AutoButtonColor = false
        b.Font = Enum.Font.GothamBold
        b.TextSize = 13
        b.TextColor3 = Color3.new(1, 1, 1)
        b.Text = o[1]
        b.Parent = main
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)
        table.insert(mbtns, {b = b, val = o[2]})
        b.MouseButton1Click:Connect(function()
            State.travel = o[2]
            mrefresh()
        end)
    end
    mrefresh()

    local speed = Instance.new("TextLabel")
    speed.Position = UDim2.new(0, 20, 0, 246)
    speed.Size = UDim2.new(1, -40, 0, 20)
    speed.BackgroundTransparency = 1
    speed.Font = Enum.Font.Gotham
    speed.TextSize = 14
    speed.TextColor3 = Color3.fromRGB(200, 200, 210)
    speed.TextXAlignment = Enum.TextXAlignment.Left
    speed.Text = "Bay: " .. FLY_SPEED .. "   |   Thuyền: " .. BOAT_SPEED
    speed.Parent = main

    statusLabel = Instance.new("TextLabel")
    statusLabel.Position = UDim2.new(0, 20, 1, -32)
    statusLabel.Size = UDim2.new(1, -40, 0, 22)
    statusLabel.BackgroundTransparency = 1
    statusLabel.Font = Enum.Font.Gotham
    statusLabel.TextSize = 13
    statusLabel.TextColor3 = Color3.fromRGB(150, 255, 170)
    statusLabel.TextXAlignment = Enum.TextXAlignment.Left
    statusLabel.Text = "Trạng thái: Đang tắt"
    statusLabel.Parent = main

    -- bấm logo để bật/tắt menu, kéo để di chuyển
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
            if d.Magnitude > 6 then moved = true end
            btn.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
        end
    end)
    UIS.InputEnded:Connect(function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then
            dragging = false
            if not moved then main.Visible = not main.Visible end
        end
    end)

    main.Size = UDim2.fromOffset(0, 0)
    tween(main, 0.35, {Size = UDim2.fromOffset(460, 306)}, Enum.EasingStyle.Back)
end

-------------------------------------------------- CHẠY
playIntro(buildMenu)
