--[[
    KIÊN HUB - Auto Farm Vật Chất Kì Dị (Ectoplasm)
    Intro hù ma -> Logo + thanh load % -> Menu
    Chưa test trong game, tên remote/NPC có thể cần chỉnh khi game update.
]]

-------------------------------------------------- CẤU HÌNH
local GHOST_ID   = "rbxassetid://113293358609922"   -- ảnh con ma
local LOGO_ID    = "rbxassetid://110412156058917"   -- logo Kiên
local SCARE_SOUND = "rbxassetid://0"                -- <<< DÁN ID ÂM THANH HÙ VÀO ĐÂY (VD: rbxassetid://123456)
local BOAT_SPEED = 500
local BOAT_NAME  = "PirateBrigade"                  -- tên thuyền mua
local ECTO_MOBS  = {"Ship Deckhand", "Ship Engineer", "Ship Steward", "Ship Officer"}
local HAUNTED_ENTRANCE = Vector3.new(923.21252441406, 126.9760055542, 32852.83203125) -- dự phòng

-------------------------------------------------- SERVICES
local Players    = game:GetService("Players")
local RS         = game:GetService("ReplicatedStorage")
local TS         = game:GetService("TweenService")
local UIS        = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local VU         = game:GetService("VirtualUser")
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
local State = {
    farm = false,
    weapon = "Melee",       -- Melee | Sword | Blox Fruit
    bgLogo = true,
    status = "Đang tắt",
}
local statusLabel

local function setStatus(t)
    State.status = t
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

    local snd = Instance.new("Sound")
    snd.SoundId = SCARE_SOUND
    snd.Volume = 10
    snd.Parent = gui

    -- 1) màn hình sáng lên
    tween(flash, 1.2, {BackgroundTransparency = 0}).Completed:Wait()
    task.wait(0.3)
    -- 2) tối dần
    tween(flash, 1.0, {BackgroundColor3 = Color3.new(0, 0, 0)}).Completed:Wait()
    task.wait(0.6)
    -- 3) ma từ từ hiện
    tween(ghost, 3, {ImageTransparency = 0.35, Size = UDim2.fromScale(0.4, 0.65)}, Enum.EasingStyle.Sine)
    task.wait(3.2)
    -- 4) hù bất ngờ
    pcall(function() snd:Play() end)
    ghost.ImageTransparency = 0
    tween(ghost, 0.25, {Size = UDim2.fromScale(1.3, 1.6)}, Enum.EasingStyle.Back)
    local t0 = tick()
    while tick() - t0 < 0.9 do
        ghost.Position = UDim2.fromScale(0.5 + math.random(-15, 15) / 1000, 0.5 + math.random(-15, 15) / 1000)
        task.wait()
    end
    tween(ghost, 0.6, {ImageTransparency = 1}).Completed:Wait()
    ghost:Destroy()

    -- 5) logo + thanh load %
    local logo = Instance.new("ImageLabel")
    logo.AnchorPoint = Vector2.new(0.5, 0.5)
    logo.Position = UDim2.fromScale(0.5, 0.4)
    logo.Size = UDim2.fromOffset(220, 220)
    logo.BackgroundTransparency = 1
    logo.Image = LOGO_ID
    logo.ImageTransparency = 1
    logo.Parent = gui
    tween(logo, 0.8, {ImageTransparency = 0})

    local barBg = Instance.new("Frame")
    barBg.AnchorPoint = Vector2.new(0.5, 0)
    barBg.Position = UDim2.new(0.5, 0, 0.4, 150)
    barBg.Size = UDim2.fromOffset(360, 14)
    barBg.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
    barBg.BorderSizePixel = 0
    barBg.Parent = gui
    Instance.new("UICorner", barBg).CornerRadius = UDim.new(1, 0)

    local fill = Instance.new("Frame")
    fill.Size = UDim2.fromScale(0, 1)
    fill.BackgroundColor3 = Color3.fromRGB(170, 60, 255)
    fill.BorderSizePixel = 0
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
    pct.Parent = gui

    for i = 0, 100 do
        fill.Size = UDim2.fromScale(i / 100, 1)
        pct.Text = i .. "%"
        task.wait(0.035)
    end
    task.wait(0.4)

    tween(flash, 0.6, {BackgroundTransparency = 1})
    tween(logo, 0.6, {ImageTransparency = 1})
    tween(barBg, 0.6, {BackgroundTransparency = 1})
    tween(fill, 0.6, {BackgroundTransparency = 1})
    tween(pct, 0.6, {TextTransparency = 1}).Completed:Wait()
    gui:Destroy()
    done()
end

-------------------------------------------------- HÀM HỖ TRỢ GAME
local function hrp()
    local c = lp.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end

local function hum()
    local c = lp.Character
    return c and c:FindFirstChildOfClass("Humanoid")
end

local CommF = RS:WaitForChild("Remotes"):WaitForChild("CommF_")

-- noclip khi đang farm
RunService.Stepped:Connect(function()
    if State.farm and lp.Character then
        for _, p in ipairs(lp.Character:GetDescendants()) do
            if p:IsA("BasePart") then p.CanCollide = false end
        end
    end
end)

local function flyTo(cf, speed)
    local r = hrp()
    if not r then return end
    local dist = (r.Position - cf.Position).Magnitude
    local tw = TS:Create(r, TweenInfo.new(math.max(dist / speed, 0.05), Enum.EasingStyle.Linear), {CFrame = cf})
    tw:Play()
    while tw.PlaybackState == Enum.PlaybackState.Playing do
        if not State.farm then tw:Cancel() return end
        task.wait()
    end
end

local function myBoat()
    local boats = workspace:FindFirstChild("Boats")
    if not boats then return end
    for _, b in ipairs(boats:GetChildren()) do
        local o = b:FindFirstChild("Owner")
        if o and (o.Value == lp or tostring(o.Value) == lp.Name) then return b end
    end
end

local function nearestBoatDealer()
    local r = hrp()
    local best, bd = nil, math.huge
    local npcs = workspace:FindFirstChild("NPCs")
    if not (npcs and r) then return end
    for _, n in ipairs(npcs:GetChildren()) do
        if n.Name:lower():find("boat") and n.Name:lower():find("dealer") then
            local d = (n:GetPivot().Position - r.Position).Magnitude
            if d < bd then best, bd = n, d end
        end
    end
    return best
end

local function findHauntedShip()
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("Model") then
            local n = d.Name:lower()
            if n:find("haunted") or n:find("ghost") then
                if not d:IsDescendantOf(lp.Character or workspace) then return d end
            end
        end
    end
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

-------------------------------------------------- ĐI TỚI THUYỀN MA
local function getOnBoat()
    local boat = myBoat()
    if boat then return boat end

    setStatus("Bay tới NPC bán thuyền...")
    local dealer = nearestBoatDealer()
    if not dealer then setStatus("Không thấy NPC bán thuyền (cần ở Sea 2)") return end
    flyTo(dealer:GetPivot() * CFrame.new(0, 3, 4), 300)
    task.wait(0.5)

    setStatus("Đang mua thuyền...")
    pcall(function() CommF:InvokeServer("BuyBoat", BOAT_NAME) end)

    for _ = 1, 20 do
        boat = myBoat()
        if boat then break end
        task.wait(0.5)
    end
    return boat
end

local function sailToHaunted(boat)
    local seat = boat:FindFirstChildWhichIsA("VehicleSeat", true)
    if not seat then return false end
    pcall(function() seat.MaxSpeed = BOAT_SPEED end)

    setStatus("Lên thuyền...")
    local r = hrp()
    if r then r.CFrame = seat.CFrame * CFrame.new(0, 2, 0) end
    task.wait(0.6)

    local ship = findHauntedShip()
    local target = ship and ship:GetPivot().Position or HAUNTED_ENTRANCE
    setStatus("Lái thuyền tới thuyền ma (tốc độ " .. BOAT_SPEED .. ")...")

    while State.farm do
        local dt = RunService.Heartbeat:Wait()
        local cur = boat:GetPivot()
        local flat = Vector3.new(target.X, cur.Position.Y, target.Z)
        local dir = flat - cur.Position
        if dir.Magnitude < 120 then break end
        local step = math.min(BOAT_SPEED * dt, dir.Magnitude)
        boat:PivotTo(CFrame.new(cur.Position + dir.Unit * step, flat))
    end
    return State.farm
end

local function enterHaunted()
    -- tìm cổng gần thuyền ma
    setStatus("Vào cổng thuyền ma...")
    local portal
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("BasePart") then
            local n = d.Name:lower()
            if n:find("portal") or n:find("gate") or n:find("entrance") then
                local r = hrp()
                if r and (d.Position - r.Position).Magnitude < 800 then portal = d break end
            end
        end
    end
    if portal then
        flyTo(portal.CFrame, 300)
        task.wait(1)
    else
        pcall(function() CommF:InvokeServer("requestEntrance", HAUNTED_ENTRANCE) end)
        task.wait(1.5)
    end
    -- nhảy xuống thuyền
    local r = hrp()
    if r then r.CFrame = r.CFrame * CFrame.new(0, 30, 0) end
    local h = hum()
    if h then h.Jump = true end
    task.wait(1)
end

-------------------------------------------------- VŨ KHÍ + FAST ATTACK
local function equipWeapon()
    local c = lp.Character
    local h = hum()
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

local Net = RS:FindFirstChild("Modules") and RS.Modules:FindFirstChild("Net")
local RegisterAttack = Net and Net:FindFirstChild("RE/RegisterAttack")
local RegisterHit    = Net and Net:FindFirstChild("RE/RegisterHit")

local function fastAttackOnce()
    local r = hrp()
    local folder = workspace:FindFirstChild("Enemies")
    if not (r and folder) then return end
    local targets, head = {}, nil
    for _, e in ipairs(folder:GetChildren()) do
        local h = e:FindFirstChildOfClass("Humanoid")
        local er = e:FindFirstChild("HumanoidRootPart")
        if h and er and h.Health > 0 and (er.Position - r.Position).Magnitude <= 60 then
            table.insert(targets, {e, er})
            head = head or e:FindFirstChild("Head") or er
        end
    end
    if #targets == 0 then return end

    -- đánh thường (M1): dùng cho cả melee, kiếm và trái có M1
    if RegisterAttack then pcall(function() RegisterAttack:FireServer(0) end) end
    if RegisterHit then pcall(function() RegisterHit:FireServer(head, targets) end) end
    local tool = lp.Character and lp.Character:FindFirstChildOfClass("Tool")
    if tool then pcall(function() tool:Activate() end) end
    pcall(function()
        VU:Button1Down(Vector2.new(1280, 672))
        VU:Button1Up(Vector2.new(1280, 672))
    end)
end

task.spawn(function()
    while true do
        if State.farm then
            pcall(fastAttackOnce)
            task.wait(0.05)
        else
            task.wait(0.3)
        end
    end
end)

-------------------------------------------------- VÒNG LẶP FARM
local function farmLoop()
    while State.farm do
        local ok, err = pcall(function()
            if game.PlaceId == 2753915549 or game.PlaceId == 7449423635 then
                setStatus("Cần ở Sea 2 để farm vật chất kì dị")
                task.wait(2)
                return
            end

            local mobs = shipMobs()
            if #mobs == 0 then
                local boat = getOnBoat()
                if not boat then task.wait(2) return end
                if not sailToHaunted(boat) then return end
                enterHaunted()
                mobs = shipMobs()
                if #mobs == 0 then setStatus("Chưa thấy quái trên thuyền, thử lại...") task.wait(2) return end
            end

            for _, mob in ipairs(mobs) do
                if not State.farm then break end
                local mh = mob:FindFirstChildOfClass("Humanoid")
                local mr = mob:FindFirstChild("HumanoidRootPart")
                while State.farm and mh and mr and mh.Health > 0 and mob.Parent do
                    setStatus("Farm: " .. mob.Name)
                    equipWeapon()
                    local r = hrp()
                    if r then
                        r.CFrame = mr.CFrame * CFrame.new(0, 15, 0) * CFrame.Angles(math.rad(-90), 0, 0)
                        r.AssemblyLinearVelocity = Vector3.zero
                    end
                    task.wait()
                end
            end
        end)
        if not ok then warn("[KienHub]", err) task.wait(1) end
        task.wait(0.1)
    end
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
    main.Size = UDim2.fromOffset(460, 330)
    main.Position = UDim2.fromScale(0.5, 0.5)
    main.AnchorPoint = Vector2.new(0.5, 0.5)
    main.BackgroundColor3 = Color3.fromRGB(18, 18, 24)
    main.BorderSizePixel = 0
    main.ClipsDescendants = true
    main.Parent = gui
    Instance.new("UICorner", main).CornerRadius = UDim.new(0, 14)
    local ms = Instance.new("UIStroke", main)
    ms.Color = Color3.fromRGB(170, 60, 255)
    ms.Thickness = 1.5

    -- background logo
    local bg = Instance.new("ImageLabel")
    bg.AnchorPoint = Vector2.new(0.5, 0.5)
    bg.Position = UDim2.fromScale(0.5, 0.5)
    bg.Size = UDim2.fromOffset(300, 300)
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

    local function makeToggle(text, y, default, cb)
        local row = Instance.new("TextButton")
        row.Size = UDim2.new(1, -40, 0, 40)
        row.Position = UDim2.new(0, 20, 0, y)
        row.BackgroundColor3 = Color3.fromRGB(32, 32, 42)
        row.AutoButtonColor = false
        row.Font = Enum.Font.GothamMedium
        row.TextSize = 15
        row.TextColor3 = Color3.new(1, 1, 1)
        row.TextXAlignment = Enum.TextXAlignment.Left
        row.Text = "   " .. text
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

        local on = default
        local function render()
            tween(sw, 0.15, {BackgroundColor3 = on and Color3.fromRGB(170, 60, 255) or Color3.fromRGB(70, 70, 80)})
            tween(knob, 0.15, {Position = on and UDim2.fromOffset(24, 2) or UDim2.fromOffset(2, 2)})
        end
        render()
        row.MouseButton1Click:Connect(function()
            on = not on
            render()
            cb(on)
        end)
    end

    makeToggle("Auto Farm Vật Chất Kì Dị", 54, false, function(v)
        State.farm = v
        if v then
            task.spawn(farmLoop)
        else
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
    wLabel.Text = "Chọn vũ khí (Fast Attack đánh thường):"
    wLabel.Parent = main

    local opts = {{"Võ (Melee)", "Melee"}, {"Kiếm", "Sword"}, {"Trái", "Blox Fruit"}}
    local btns = {}
    local function refresh()
        for _, o in ipairs(btns) do
            local sel = (State.weapon == o.val)
            o.b.BackgroundColor3 = sel and Color3.fromRGB(170, 60, 255) or Color3.fromRGB(32, 32, 42)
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

    local speed = Instance.new("TextLabel")
    speed.Position = UDim2.new(0, 20, 0, 176)
    speed.Size = UDim2.new(1, -40, 0, 20)
    speed.BackgroundTransparency = 1
    speed.Font = Enum.Font.Gotham
    speed.TextSize = 14
    speed.TextColor3 = Color3.fromRGB(200, 200, 210)
    speed.TextXAlignment = Enum.TextXAlignment.Left
    speed.Text = "Tốc độ thuyền: " .. BOAT_SPEED
    speed.Parent = main

    makeToggle("Hiện logo nền (background)", 206, true, function(v)
        tween(bg, 0.25, {ImageTransparency = v and 0.85 or 1})
    end)

    makeToggle("Hiện nút logo bật/tắt menu", 252, true, function(v)
        btn.Visible = v
    end)

    statusLabel = Instance.new("TextLabel")
    statusLabel.Position = UDim2.new(0, 20, 1, -30)
    statusLabel.Size = UDim2.new(1, -40, 0, 22)
    statusLabel.BackgroundTransparency = 1
    statusLabel.Font = Enum.Font.Gotham
    statusLabel.TextSize = 13
    statusLabel.TextColor3 = Color3.fromRGB(150, 255, 170)
    statusLabel.TextXAlignment = Enum.TextXAlignment.Left
    statusLabel.Text = "Trạng thái: " .. State.status
    statusLabel.Parent = main

    -- bật/tắt menu bằng nút logo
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
    tween(main, 0.35, {Size = UDim2.fromOffset(460, 330)}, Enum.EasingStyle.Back)
end

-------------------------------------------------- CHẠY
playIntro(buildMenu)
