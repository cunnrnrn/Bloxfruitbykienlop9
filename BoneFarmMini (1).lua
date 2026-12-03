--[[ Bone Farm Mini v2 - Blox Fruits (Sea 3)
     - Auto Farm Bone + Auto Quest (da sua loi cu nhan quest hoai)
     - Mua thuyen -> ngoi len thuyen -> lai thuyen toi Haunted Castle (khong bi anti-cheat giat nguoc)
     - Fast Attack, Auto Haki, Bring Mob, chon vu khi, Auto Random Bone, Giam Lag, Anti AFK
     - Menu moi: tab ben trai, cong tac truot, thanh toc do, nut thu nho (RightShift de an/hien) ]]

local genv = (getgenv and getgenv()) or _G
if genv.BoneMiniStop then pcall(genv.BoneMiniStop) end

local Players       = game:GetService("Players")
local RS            = game:GetService("ReplicatedStorage")
local TweenService  = game:GetService("TweenService")
local UIS           = game:GetService("UserInputService")
local RunService    = game:GetService("RunService")
local Lighting      = game:GetService("Lighting")
local VirtualUser   = game:GetService("VirtualUser")
local Workspace     = game:GetService("Workspace")

if not game:IsLoaded() then game.Loaded:Wait() end
local LP = Players.LocalPlayer
while not LP do task.wait() LP = Players.LocalPlayer end

local CFG = {
    Bone = false, Quest = true, Haki = true, Fast = false, Bring = true,
    Boat = true, Lag = false, RandomBone = false,
    Weapon = "Melee", TweenSpeed = 200, BoatSpeed = 320,
}
local alive = true
local conns = {}
local function keep(c) conns[#conns + 1] = c return c end

-- ====== DU LIEU (lay tu HiruHub) ======
local QUEST_NPC = CFrame.new(-9516.99316, 172.017181, 6078.46533)
local MOB_SPOT  = CFrame.new(-9495.68066, 453.58624, 5977.34863)
local DEALER_FALLBACK = Vector3.new(-16927.45, 9.08, 433.86)
local MOBS = { ["Reborn Skeleton"] = true, ["Living Zombie"] = true,
               ["Demonic Soul"] = true, ["Posessed Mummy"] = true }
local QUESTS = { {"HauntedQuest2", 2}, {"HauntedQuest2", 1}, {"HauntedQuest1", 1}, {"HauntedQuest1", 2} }
local questIdx = 1
local HOVER = 18
local FAR_DIST = 1800     -- xa hon muc nay thi di bang thuyen
local BOAT_STOP = 450     -- dung thuyen cach NPC bay nhieu nay roi bay bo vao
local BRING_TAG = "BoneBring"

local function isSea3()
    return game.PlaceId == 7449423635 or game.PlaceId == 100117331123089
end

local function getChar()
    local c = LP.Character
    if not c then return end
    local h = c:FindFirstChildOfClass("Humanoid")
    local r = c:FindFirstChild("HumanoidRootPart")
    if h and r and h.Health > 0 then return c, h, r end
end

local statusLabel, bonesLabel
local function setStatus(t) if statusLabel then statusLabel.Text = t end end

local CommF
pcall(function()
    CommF = RS:WaitForChild("Remotes", 10):WaitForChild("CommF_", 10)
end)
local function invoke(...)
    if not CommF then return false end
    local args = table.pack(...)
    return pcall(function() return CommF:InvokeServer(table.unpack(args, 1, args.n)) end)
end

-- forward declarations (gan gia tri o phia duoi)
local stopAll, travelNow
local gui

-- ====== DI CHUYEN (nguoi) ======
local function farmRun() return alive and CFG.Bone end

-- bay tung buoc moi frame, khong tween 1 phat -> it bi anti-cheat giat
local function flyTo(cf, speed, run)
    speed = speed or CFG.TweenSpeed
    run = run or farmRun
    local c, h, r = getChar()
    if not r then return false end
    local t0 = os.clock()
    local limit = (r.Position - cf.Position).Magnitude / math.max(speed, 1) + 4
    while run() do
        c, h, r = getChar()
        if not r then return false end
        local diff = cf.Position - r.Position
        local d = diff.Magnitude
        if d <= 4 then
            r.CFrame = cf
            r.AssemblyLinearVelocity = Vector3.zero
            return true
        end
        if os.clock() - t0 > limit then return false end
        local dt = RunService.Heartbeat:Wait()
        local step = math.min(d, math.max(speed, 1) * dt)
        r.CFrame = CFrame.new(r.Position + diff.Unit * step) * r.CFrame.Rotation
        r.AssemblyLinearVelocity = Vector3.zero
    end
    return false
end

local function hoverTo(cf)
    local _, _, r = getChar()
    if not r then return end
    if (r.Position - cf.Position).Magnitude <= 60 then
        r.CFrame = cf
        r.AssemblyLinearVelocity = Vector3.zero
    else
        flyTo(cf)
    end
end

-- noclip khi dang farm / di chuyen
local travelBusy = false
keep(RunService.Stepped:Connect(function()
    if not (CFG.Bone or travelBusy) then return end
    local c = LP.Character
    if not c then return end
    for _, p in ipairs(c:GetChildren()) do
        if p:IsA("BasePart") then p.CanCollide = false end
    end
end))

-- ====== THUYEN ======
local function dealerPos()
    local npcs = Workspace:FindFirstChild("NPCs")
    local d = npcs and npcs:FindFirstChild("Luxury Boat Dealer")
    local p = d and (d:FindFirstChild("HumanoidRootPart") or d.PrimaryPart)
    if p then return p.Position + Vector3.new(0, 2, 0) end
    return DEALER_FALLBACK
end

local function myBoat(maxDist)
    local folder = Workspace:FindFirstChild("Boats")
    if not folder then return end
    local _, h, r = getChar()
    if not r then return end
    local best, bd
    for _, b in ipairs(folder:GetChildren()) do
        local seat = (b.Name == "PirateBrigade") and b:FindFirstChild("VehicleSeat")
        if seat then
            local mine = true
            local owner = b:FindFirstChild("Owner")
            if owner and owner:IsA("ValueBase") then
                local v = owner.Value
                mine = (v == LP) or (tostring(v) == LP.Name)
            end
            local occ = seat.Occupant
            if occ and occ ~= h then mine = false end
            if mine then
                local d = (seat.Position - r.Position).Magnitude
                if d <= (maxDist or 3000) and (not bd or d < bd) then best, bd = b, d end
            end
        end
    end
    return best
end

local function boardBoat(boat, run)
    local seat = boat:FindFirstChild("VehicleSeat")
    if not seat then return false end
    for _ = 1, 8 do
        if not run() then return false end
        local _, h, r = getChar()
        if not r then return false end
        if h.SeatPart == seat then return true end
        if (r.Position - seat.Position).Magnitude > 60 then
            flyTo(seat.CFrame * CFrame.new(0, 3, 0), CFG.TweenSpeed, run)
        else
            r.CFrame = seat.CFrame * CFrame.new(0, 2, 0)
        end
        pcall(function() seat:Sit(h) end)
        task.wait(0.35)
    end
    local _, h2 = getChar()
    return h2 ~= nil and h2.SeatPart == seat
end

-- lai thuyen: di chuyen chiec thuyen (minh dang ngoi tren ghe) -> khong bi giat nguoc
local function sail(boat, targetPos, stopDist, run)
    local seat = boat:FindFirstChild("VehicleSeat")
    if not seat then return false end
    local y = seat.Position.Y
    local t0 = os.clock()
    local startFlat = Vector3.new(targetPos.X - seat.Position.X, 0, targetPos.Z - seat.Position.Z)
    local limit = startFlat.Magnitude / math.max(CFG.BoatSpeed, 1) + 20
    while run() do
        if not boat.Parent then return false end
        local _, h, r = getChar()
        if not r then return false end
        if h.SeatPart ~= seat then
            if not boardBoat(boat, run) then return false end
        end
        local p = seat.Position
        local flat = Vector3.new(targetPos.X - p.X, 0, targetPos.Z - p.Z)
        local d = flat.Magnitude
        if d <= stopDist then return true end
        if os.clock() - t0 > limit then return false end
        local dt = RunService.Heartbeat:Wait()
        local step = math.min(d - stopDist, math.max(CFG.BoatSpeed, 1) * dt)
        local np = Vector3.new(p.X, y, p.Z) + flat.Unit * step
        seat.CFrame = CFrame.new(np) * seat.CFrame.Rotation
        seat.AssemblyLinearVelocity = Vector3.zero
        seat.AssemblyAngularVelocity = Vector3.zero
    end
    return false
end

local function boatTrip(run)
    setStatus("Tim thuyen cua ban...")
    local boat = myBoat(2500)
    if not boat then
        setStatus("Di toi NPC ban thuyen...")
        if not flyTo(CFrame.new(dealerPos()), CFG.TweenSpeed, run) then return false end
        setStatus("Dang mua thuyen...")
        invoke("BuyBoat", "PirateBrigade")
        for _ = 1, 32 do
            if not run() then return false end
            task.wait(0.25)
            boat = myBoat(800)
            if boat then break end
        end
        if not boat then return false end
    end
    setStatus("Dang len thuyen...")
    if not boardBoat(boat, run) then return false end
    setStatus("Dang lai thuyen toi Haunted Castle...")
    local ok = sail(boat, QUEST_NPC.Position, BOAT_STOP, run)
    local _, h = getChar()
    if h then pcall(function() h.Sit = false; h.Jump = true end) end
    task.wait(0.3)
    return ok
end

local boatFails, boatBlockedUntil = 0, 0
-- tra ve true neu da o gan Haunted Castle
local function travelToCastle(run)
    local _, _, r = getChar()
    if not r then return false end
    if (r.Position - QUEST_NPC.Position).Magnitude <= FAR_DIST then return true end
    if CFG.Boat and os.clock() >= boatBlockedUntil then
        local ok = boatTrip(run)
        if ok then boatFails = 0 return true end
        if not run() then return false end
        boatFails += 1
        if boatFails >= 2 then boatFails = 0; boatBlockedUntil = os.clock() + 120 end
    end
    if not run() then return false end
    setStatus("Khong dung duoc thuyen, bay thang toi dao...")
    flyTo(QUEST_NPC + Vector3.new(0, 4, 3), CFG.TweenSpeed, run)
    return false
end

-- ====== VU KHI ======
local function isWeapon(t)
    if not t:IsA("Tool") then return false end
    local wt = t:GetAttribute("WeaponType")
    return wt == CFG.Weapon or t.ToolTip == CFG.Weapon
end
local function equip()
    local c, h = getChar()
    if not c then return end
    local cur = c:FindFirstChildOfClass("Tool")
    if cur and isWeapon(cur) then return cur end
    local bp = LP:FindFirstChild("Backpack")
    if not bp then return end
    for _, t in ipairs(bp:GetChildren()) do
        if isWeapon(t) then pcall(function() h:EquipTool(t) end) return t end
    end
end

local lastHaki = 0
local function autoHaki()
    if os.clock() - lastHaki < 3 then return end
    local c = LP.Character
    if c and not c:FindFirstChild("HasBuso") then
        lastHaki = os.clock()
        task.spawn(invoke, "Buso")
    end
end

-- ====== NHIEM VU ======
local function hasQuest()
    local ok, res = pcall(function()
        local pg = LP:FindFirstChild("PlayerGui")
        if not pg then return false end
        local tq = pg:FindFirstChild("TrackedQuestFrame")
        if tq and tq.Enabled and tq:FindFirstChild("Frame") and tq.Frame.Visible then return true end
        local q = pg:FindFirstChild("Main") and pg.Main:FindFirstChild("Quest")
        if q and q.Visible then
            local ti = q:FindFirstChild("Container") and q.Container:FindFirstChild("QuestTitle")
            ti = ti and ti:FindFirstChild("Title")
            return ti ~= nil and ti.Text ~= "" and ti.Text ~= "QUEST"
        end
        return false
    end)
    return ok and res
end

-- SUA LOI: truoc day nhan xong khong nhan ra quest -> nhan lai hoai, khong chiu farm.
-- Gio: chi nhan toi da 1 lan moi "cooldown", nhan xong la di farm ngay.
local lastQuestTry, questFails = 0, 0
local function questCooldown() return questFails >= 2 and 300 or 25 end
local function needQuest()
    return CFG.Quest and not hasQuest() and (os.clock() - lastQuestTry) > questCooldown()
end
local function takeQuest()
    lastQuestTry = os.clock()
    setStatus("Dang nhan nhiem vu...")
    flyTo(QUEST_NPC + Vector3.new(0, 4, 3))
    local _, _, r = getChar()
    if not r or (r.Position - QUEST_NPC.Position).Magnitude > 30 then return end
    task.wait(0.4)
    if hasQuest() then questFails = 0 return end
    local q = QUESTS[questIdx]
    invoke("StartQuest", q[1], q[2])
    for _ = 1, 12 do
        task.wait(0.25)
        if hasQuest() then questFails = 0 return end
    end
    questFails += 1
    questIdx = questIdx % #QUESTS + 1
end

-- ====== QUAI ======
local function nearestMob(pos)
    local best, bd
    local folder = Workspace:FindFirstChild("Enemies")
    if not folder then return end
    for _, e in ipairs(folder:GetChildren()) do
        if MOBS[e.Name] then
            local h, r = e:FindFirstChildOfClass("Humanoid"), e:FindFirstChild("HumanoidRootPart")
            if h and r and h.Health > 0 then
                local d = (r.Position - pos).Magnitude
                if not bd or d < bd then best, bd = e, d end
            end
        end
    end
    return best
end

local function clearBring()
    local folder = Workspace:FindFirstChild("Enemies")
    if not folder then return end
    for _, e in ipairs(folder:GetChildren()) do
        local r = e:FindFirstChild("HumanoidRootPart")
        local bp = r and r:FindFirstChild(BRING_TAG)
        if bp then pcall(function() bp:Destroy() end) end
    end
end

local function bringMobs(target)
    local tr = target:FindFirstChild("HumanoidRootPart")
    local folder = Workspace:FindFirstChild("Enemies")
    if not tr or not folder then return end
    if sethiddenproperty then pcall(function() sethiddenproperty(LP, "SimulationRadius", math.huge) end) end
    for _, e in ipairs(folder:GetChildren()) do
        if e ~= target and MOBS[e.Name] then
            local h, r = e:FindFirstChildOfClass("Humanoid"), e:FindFirstChild("HumanoidRootPart")
            if h and r and h.Health > 0 and (r.Position - tr.Position).Magnitude <= 350 then
                pcall(function()
                    local bp = r:FindFirstChild(BRING_TAG)
                    if not bp then
                        bp = Instance.new("BodyPosition")
                        bp.Name = BRING_TAG
                        bp.MaxForce = Vector3.new(1e9, 1e9, 1e9)
                        bp.P = 30000; bp.D = 1000
                        bp.Parent = r
                    end
                    bp.Position = tr.Position
                    r.CanCollide = false
                end)
            end
        end
    end
end

-- ====== FAST ATTACK (cach tu HiruHub) ======
local Modules = RS:FindFirstChild("Modules")
local Net = Modules and Modules:FindFirstChild("Net")
local idRemote, idValue
local function scanId()
    for _, n in ipairs({ "Util", "Common", "Remotes", "Assets", "FX" }) do
        local f = RS:FindFirstChild(n)
        if f then
            for _, v in ipairs(f:GetChildren()) do
                if v:IsA("RemoteEvent") and v:GetAttribute("Id") then idRemote, idValue = v, v:GetAttribute("Id") end
            end
            keep(f.ChildAdded:Connect(function(v)
                if v:IsA("RemoteEvent") and v:GetAttribute("Id") then idRemote, idValue = v, v:GetAttribute("Id") end
            end))
        end
    end
end
pcall(scanId)

local function fastAttackOnce()
    local c, h, r = getChar()
    if not c or not Net then return end
    local tool = c:FindFirstChildOfClass("Tool")
    if not tool then return end
    local wt = tool:GetAttribute("WeaponType")
    if wt ~= "Melee" and wt ~= "Sword" then return end
    local folder = Workspace:FindFirstChild("Enemies")
    if not folder then return end
    local targets, count = {}, 0
    for _, e in ipairs(folder:GetChildren()) do
        local eh, er = e:FindFirstChildOfClass("Humanoid"), e:FindFirstChild("HumanoidRootPart")
        if eh and er and eh.Health > 0 and (er.Position - r.Position).Magnitude <= 60 then
            for _, p in ipairs(e:GetChildren()) do
                if p:IsA("BasePart") then targets[#targets + 1] = { e, p } end
            end
            count += 1
            if count >= 5 then break end
        end
    end
    if #targets == 0 then return end
    local seedRF = Net:FindFirstChild("seed")
    local RA, RH = Net:FindFirstChild("RE/RegisterAttack"), Net:FindFirstChild("RE/RegisterHit")
    if not (seedRF and RA and RH) then return end
    local seed = seedRF:InvokeServer()
    RA:FireServer()
    local head = targets[1][1]:FindFirstChild("Head") or targets[1][2]
    RH:FireServer(head, targets, {})
    if idRemote and idValue and type(seed) == "number" and bit32 and cloneref then
        local k = math.floor((Workspace:GetServerTimeNow() / 10) % 10) + 1
        local name = string.gsub("RE/RegisterHit", ".", function(ch)
            return string.char(bit32.bxor(string.byte(ch), k))
        end)
        local code = bit32.bxor(idValue + 909090, seed * 2)
        cloneref(idRemote):FireServer(name, code, head, targets)
    end
end

-- ====== VONG LAP AUTO FARM BONE ======
local lastBring = 0
local function attackMob(mob)
    setStatus("Dang farm: " .. mob.Name)
    local t0 = os.clock()
    while alive and CFG.Bone and os.clock() - t0 < 40 do
        local _, _, root = getChar()
        local mh = mob:FindFirstChildOfClass("Humanoid")
        local mr = mob:FindFirstChild("HumanoidRootPart")
        if not root or not mob.Parent or not mh or not mr or mh.Health <= 0 then break end
        hoverTo(CFrame.new(mr.Position + Vector3.new(0, HOVER, 0)))
        if CFG.Haki then autoHaki() end
        local tool = equip()
        if CFG.Bring and os.clock() - lastBring > 0.25 then
            lastBring = os.clock()
            bringMobs(mob)
        end
        if not CFG.Fast and tool then pcall(function() tool:Activate() end) end
        task.wait()
    end
end

local function farmStep()
    local _, _, r = getChar()
    if not r then setStatus("Cho hoi sinh...") return end
    if not isSea3() then setStatus("Hay qua Sea 3 (Third Sea)") return end

    -- o xa -> mua thuyen va lai toi Haunted Castle
    if (r.Position - QUEST_NPC.Position).Magnitude > FAR_DIST then
        if not travelToCastle(farmRun) then task.wait(1) end
        return
    end

    if CFG.Haki then autoHaki() end
    if needQuest() then takeQuest() end   -- xong la di farm luon, khong dung lai

    local _, _, r2 = getChar()
    if not r2 then return end
    local mob = nearestMob(r2.Position)
    if not mob then
        if (r2.Position - MOB_SPOT.Position).Magnitude > 15 then
            setStatus("Dang di toi khu quai...")
            flyTo(MOB_SPOT)
        else
            setStatus("Cho quai hoi sinh...")
            task.wait(0.5)
        end
        return
    end
    attackMob(mob)
end

-- ====== ANTI AFK ======
keep(LP.Idled:Connect(function()
    pcall(function() VirtualUser:CaptureController(); VirtualUser:ClickButton2(Vector2.new()) end)
end))

-- ====== GIAM LAG ======
local function lite(o)
    pcall(function()
        if o:IsA("ParticleEmitter") or o:IsA("Trail") or o:IsA("Beam") or o:IsA("Smoke")
            or o:IsA("Fire") or o:IsA("Sparkles") then
            o.Enabled = false
        elseif o:IsA("PostEffect") then
            o.Enabled = false
        end
    end)
end
local lagDone, lagConn = false, nil
local function applyLag()
    if lagDone then return end
    lagDone = true
    pcall(function() settings().Rendering.QualityLevel = Enum.QualityLevel.Level01 end)
    pcall(function()
        Lighting.GlobalShadows = false; Lighting.FogEnd = 9e9; Lighting.Brightness = 2
        for _, v in ipairs(Lighting:GetChildren()) do lite(v) end
        local t = Workspace:FindFirstChildOfClass("Terrain")
        if t then t.WaterWaveSize = 0; t.WaterWaveSpeed = 0; t.WaterReflectance = 0; t.WaterTransparency = 1 end
    end)
    task.spawn(function()
        local n = 0
        for _, o in ipairs(Workspace:GetDescendants()) do
            if not alive then return end
            if o:IsA("BasePart") then
                if not (LP.Character and o:IsDescendantOf(LP.Character)) then
                    pcall(function() o.CastShadow = false; o.Material = Enum.Material.SmoothPlastic end)
                end
            else lite(o) end
            n += 1
            if n % 250 == 0 then task.wait() end
        end
    end)
    lagConn = Workspace.DescendantAdded:Connect(lite)
end
local function removeLag()
    if lagConn then lagConn:Disconnect(); lagConn = nil end
    lagDone = false
end

-- ====== UI ======
local ACCENT = Color3.fromRGB(255, 40, 70)
local BG     = Color3.fromRGB(14, 12, 20)
local PANEL  = Color3.fromRGB(22, 18, 31)
local ROW    = Color3.fromRGB(31, 26, 43)
local OFF    = Color3.fromRGB(70, 64, 86)
local TXT    = Color3.fromRGB(240, 240, 245)
local SUB    = Color3.fromRGB(150, 145, 168)

local orderCounter = 0
local function nextOrder() orderCounter += 1 return orderCounter end

local function make(class, props, parent)
    local o = Instance.new(class)
    for k, v in pairs(props) do o[k] = v end
    if parent then o.Parent = parent end
    return o
end
local function corner(o, r) return make("UICorner", { CornerRadius = UDim.new(0, r) }, o) end
local function tween(o, t, props)
    TweenService:Create(o, TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props):Play()
end
local function isPress(i)
    return i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch
end

local function buildUI()
    local parent
    pcall(function() parent = (gethui and gethui()) or game:GetService("CoreGui") end)
    pcall(function() local o = parent and parent:FindFirstChild("BoneMiniGui") if o then o:Destroy() end end)

    local g = make("ScreenGui", { Name = "BoneMiniGui", ResetOnSpawn = false, DisplayOrder = 999,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
    local okParent = false
    if parent then okParent = pcall(function() g.Parent = parent end) end
    if not okParent or not g.Parent then g.Parent = LP:WaitForChild("PlayerGui") end

    local main = make("Frame", { Name = "Main", AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromOffset(470, 320),
        BackgroundColor3 = BG, BorderSizePixel = 0, ClipsDescendants = true }, g)
    corner(main, 12)
    make("UIStroke", { Color = ACCENT, Thickness = 1.5, Transparency = 0.15 }, main)

    local uiScale = make("UIScale", { Scale = 1 }, main)
    pcall(function()
        local vp = Workspace.CurrentCamera.ViewportSize
        uiScale.Scale = math.clamp(math.min(vp.X / 520, vp.Y / 370), 0.55, 1)
    end)

    -- thanh tieu de
    local bar = make("Frame", { Size = UDim2.new(1, 0, 0, 38), BackgroundColor3 = Color3.fromRGB(60, 10, 28),
        BorderSizePixel = 0, Active = true }, main)
    make("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(125, 15, 42), Color3.fromRGB(34, 12, 50)) }, bar)
    make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 0),
        Size = UDim2.new(1, -110, 1, 0), RichText = true, TextXAlignment = Enum.TextXAlignment.Left,
        Text = 'BONE FARM  <font color="rgb(255,150,165)" size="11">Blox Fruits | Sea 3</font>',
        TextColor3 = TXT, Font = Enum.Font.GothamBold, TextSize = 15 }, bar)
    local function barBtn(txt, xOff, col)
        local b = make("TextButton", { Size = UDim2.fromOffset(28, 24), Position = UDim2.new(1, xOff, 0.5, -12),
            BackgroundColor3 = col, Text = txt, TextColor3 = TXT, Font = Enum.Font.GothamBold,
            TextSize = 16, AutoButtonColor = true }, bar)
        corner(b, 6)
        return b
    end
    local btnMin   = barBtn("-", -68, Color3.fromRGB(70, 40, 92))
    local btnClose = barBtn("X", -36, Color3.fromRGB(150, 20, 45))

    -- thanh ben + noi dung + chan trang
    local side = make("Frame", { Position = UDim2.fromOffset(0, 38), Size = UDim2.new(0, 104, 1, -66),
        BackgroundColor3 = PANEL, BorderSizePixel = 0 }, main)
    make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, side)
    make("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, side)
    local content = make("Frame", { Position = UDim2.fromOffset(104, 38), Size = UDim2.new(1, -104, 1, -66),
        BackgroundTransparency = 1 }, main)
    local foot = make("Frame", { Position = UDim2.new(0, 0, 1, -28), Size = UDim2.new(1, 0, 0, 28),
        BackgroundColor3 = PANEL, BorderSizePixel = 0 }, main)
    statusLabel = make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 0),
        Size = UDim2.new(1, -150, 1, 0), Text = "San sang", TextColor3 = SUB, Font = Enum.Font.Gotham,
        TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, foot)
    bonesLabel = make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.new(1, -140, 0, 0),
        Size = UDim2.new(0, 128, 1, 0), Text = "Bones: --", TextColor3 = Color3.fromRGB(255, 200, 90),
        Font = Enum.Font.GothamBold, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Right }, foot)

    -- tab
    local pages, tabBtns = {}, {}
    local selectTab
    local function newPage(name)
        local p = make("ScrollingFrame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
            BorderSizePixel = 0, ScrollBarThickness = 3, ScrollBarImageColor3 = ACCENT,
            CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Visible = false }, content)
        make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, p)
        make("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingLeft = UDim.new(0, 10),
            PaddingRight = UDim.new(0, 12), PaddingBottom = UDim.new(0, 8) }, p)
        pages[name] = p
        local b = make("TextButton", { Size = UDim2.new(1, 0, 0, 32), BackgroundColor3 = ACCENT,
            BackgroundTransparency = 1, Text = name, TextColor3 = SUB, Font = Enum.Font.GothamSemibold,
            TextSize = 13, AutoButtonColor = false, LayoutOrder = nextOrder() }, side)
        corner(b, 8)
        tabBtns[name] = b
        b.MouseButton1Click:Connect(function() selectTab(name) end)
        return p
    end
    selectTab = function(name)
        for n, p in pairs(pages) do p.Visible = (n == name) end
        for n, b in pairs(tabBtns) do
            local on = (n == name)
            tween(b, 0.15, { BackgroundTransparency = on and 0.15 or 1, TextColor3 = on and TXT or SUB })
        end
    end

    -- thanh phan
    local function rowFrame(page, h)
        local r = make("Frame", { Size = UDim2.new(1, 0, 0, h), BackgroundColor3 = ROW, BorderSizePixel = 0,
            LayoutOrder = nextOrder() }, page)
        corner(r, 8)
        return r
    end
    local function header(page, text)
        make("TextLabel", { Size = UDim2.new(1, 0, 0, 18), BackgroundTransparency = 1, Text = string.upper(text),
            TextColor3 = ACCENT, Font = Enum.Font.GothamBold, TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = nextOrder() }, page)
    end
    local function note(page, text, h)
        make("TextLabel", { Size = UDim2.new(1, 0, 0, h), BackgroundTransparency = 1, Text = text,
            TextColor3 = SUB, Font = Enum.Font.Gotham, TextSize = 12, TextWrapped = true,
            TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
            LayoutOrder = nextOrder() }, page)
    end
    local function addToggle(page, text, desc, key, onChange)
        local row = rowFrame(page, 44)
        make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 5),
            Size = UDim2.new(1, -80, 0, 18), Text = text, TextColor3 = TXT, Font = Enum.Font.GothamSemibold,
            TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left }, row)
        make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 23),
            Size = UDim2.new(1, -80, 0, 16), Text = desc, TextColor3 = SUB, Font = Enum.Font.Gotham,
            TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, row)
        local pill = make("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0),
            Size = UDim2.fromOffset(42, 22), BackgroundColor3 = OFF, BorderSizePixel = 0 }, row)
        corner(pill, 11)
        local knob = make("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 3, 0.5, 0),
            Size = UDim2.fromOffset(16, 16), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0 }, pill)
        corner(knob, 8)
        local hit = make("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "",
            ZIndex = 5 }, row)
        local function refresh(anim)
            local on = CFG[key] and true or false
            local pc = on and ACCENT or OFF
            local kp = on and UDim2.new(0, 23, 0.5, 0) or UDim2.new(0, 3, 0.5, 0)
            if anim then
                tween(pill, 0.15, { BackgroundColor3 = pc })
                tween(knob, 0.15, { Position = kp })
            else
                pill.BackgroundColor3 = pc; knob.Position = kp
            end
        end
        refresh(false)
        hit.MouseButton1Click:Connect(function()
            CFG[key] = not CFG[key]
            refresh(true)
            if onChange then pcall(onChange, CFG[key]) end
        end)
    end
    local function addChoice(page, text, key, options)
        local row = rowFrame(page, 40)
        make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 0),
            Size = UDim2.new(1, -120, 1, 0), Text = text, TextColor3 = TXT, Font = Enum.Font.GothamSemibold,
            TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left }, row)
        local btn = make("TextButton", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0),
            Size = UDim2.fromOffset(92, 26), BackgroundColor3 = Color3.fromRGB(95, 22, 45), Text = CFG[key],
            TextColor3 = TXT, Font = Enum.Font.GothamBold, TextSize = 12, AutoButtonColor = true }, row)
        corner(btn, 7)
        btn.MouseButton1Click:Connect(function()
            local idx = table.find(options, CFG[key]) or 0
            CFG[key] = options[idx % #options + 1]
            btn.Text = CFG[key]
        end)
    end
    local function addSlider(page, text, key, min, max)
        local row = rowFrame(page, 52)
        make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 6),
            Size = UDim2.new(1, -90, 0, 18), Text = text, TextColor3 = TXT, Font = Enum.Font.GothamSemibold,
            TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left }, row)
        local valLbl = make("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0),
            Position = UDim2.new(1, -12, 0, 6), Size = UDim2.fromOffset(70, 18), Text = "",
            TextColor3 = ACCENT, Font = Enum.Font.GothamBold, TextSize = 13,
            TextXAlignment = Enum.TextXAlignment.Right }, row)
        local track = make("Frame", { Position = UDim2.new(0, 12, 0, 36), Size = UDim2.new(1, -24, 0, 6),
            BackgroundColor3 = OFF, BorderSizePixel = 0 }, row)
        corner(track, 3)
        local fill = make("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = ACCENT,
            BorderSizePixel = 0 }, track)
        corner(fill, 3)
        local knob = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 0, 0.5, 0),
            Size = UDim2.fromOffset(14, 14), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0 }, track)
        corner(knob, 7)
        local function refresh()
            local a = math.clamp((CFG[key] - min) / (max - min), 0, 1)
            fill.Size = UDim2.new(a, 0, 1, 0)
            knob.Position = UDim2.new(a, 0, 0.5, 0)
            valLbl.Text = tostring(CFG[key])
        end
        local function setFromX(x)
            local a = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
            CFG[key] = math.floor(min + (max - min) * a + 0.5)
            refresh()
        end
        refresh()
        local dragging = false
        local hit = make("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "",
            ZIndex = 5 }, row)
        hit.InputBegan:Connect(function(i)
            if isPress(i) then dragging = true; setFromX(i.Position.X) end
        end)
        keep(UIS.InputChanged:Connect(function(i)
            if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement
                or i.UserInputType == Enum.UserInputType.Touch) then
                setFromX(i.Position.X)
            end
        end))
        keep(UIS.InputEnded:Connect(function(i)
            if isPress(i) then dragging = false end
        end))
    end
    local function addButton(page, text, cb)
        local b = make("TextButton", { Size = UDim2.new(1, 0, 0, 36), BackgroundColor3 = Color3.fromRGB(125, 20, 48),
            Text = text, TextColor3 = TXT, Font = Enum.Font.GothamBold, TextSize = 13, AutoButtonColor = true,
            LayoutOrder = nextOrder() }, page)
        corner(b, 8)
        b.MouseButton1Click:Connect(function() pcall(cb) end)
    end

    -- ===== trang Farm =====
    local pFarm = newPage("Farm")
    header(pFarm, "Auto Farm")
    addToggle(pFarm, "Auto Farm Bone", "Haunted Castle - danh quai lay Bone", "Bone", function(v)
        if not v then clearBring(); setStatus("Da tat farm") end
    end)
    addToggle(pFarm, "Auto Quest", "Tu nhan nhiem vu (khong bi lap)", "Quest")
    addToggle(pFarm, "Auto Haki", "Tu bat Buso Haki", "Haki")
    header(pFarm, "Chien dau")
    addToggle(pFarm, "Fast Attack", "Danh nhanh (Melee / Sword)", "Fast")
    addToggle(pFarm, "Bring Mob", "Keo quai lai gan de danh gop", "Bring", function(v)
        if not v then clearBring() end
    end)
    addChoice(pFarm, "Vu khi", "Weapon", { "Melee", "Sword" })

    -- ===== trang Di chuyen =====
    local pMove = newPage("Di chuyen")
    header(pMove, "Thuyen")
    addToggle(pMove, "Lai thuyen", "Mua thuyen, ngoi len lai di - khong bi giat", "Boat")
    addSlider(pMove, "Toc do thuyen", "BoatSpeed", 100, 350)
    header(pMove, "Nhan vat")
    addSlider(pMove, "Toc do bay", "TweenSpeed", 50, 350)
    addButton(pMove, "Lai thuyen toi Haunted Castle ngay", function() if travelNow then travelNow() end end)
    note(pMove, "Neu bi giat nguoc thi giam toc do xuong (thuyen ~300, nguoi ~200).", 34)

    -- ===== trang Khac =====
    local pMisc = newPage("Khac")
    header(pMisc, "Tien ich")
    addToggle(pMisc, "Auto Random Bone", "Tu doi Bone lay trai / do", "RandomBone")
    addToggle(pMisc, "Giam Lag", "Tat hieu ung, do hoa nhe", "Lag")
    addButton(pMisc, "Tat script", function() if stopAll then stopAll() end end)
    note(pMisc, "Phim RightShift: an / hien menu.  Anti AFK luon bat.", 34)

    selectTab("Farm")

    -- thu nho / dong
    local floatBtn = make("TextButton", { Name = "Float", Size = UDim2.fromOffset(44, 44),
        Position = UDim2.new(0, 16, 0.5, -22), BackgroundColor3 = ACCENT, Text = "B", TextColor3 = Color3.new(1, 1, 1),
        Font = Enum.Font.GothamBold, TextSize = 20, Visible = false, AutoButtonColor = true }, g)
    corner(floatBtn, 22)
    local function setOpen(v) main.Visible = v; floatBtn.Visible = not v end
    btnMin.MouseButton1Click:Connect(function() setOpen(false) end)
    floatBtn.MouseButton1Click:Connect(function() setOpen(true) end)
    btnClose.MouseButton1Click:Connect(function() if stopAll then stopAll() end end)
    keep(UIS.InputBegan:Connect(function(i, gp)
        if not gp and i.KeyCode == Enum.KeyCode.RightShift then setOpen(not main.Visible) end
    end))

    -- keo menu (chuot + cam ung)
    local dragging, dragStart, startPos
    bar.InputBegan:Connect(function(i)
        if isPress(i) then
            dragging = true; dragStart = i.Position; startPos = main.Position
            i.Changed:Connect(function()
                if i.UserInputState == Enum.UserInputState.End then dragging = false end
            end)
        end
    end)
    keep(UIS.InputChanged:Connect(function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement
            or i.UserInputType == Enum.UserInputType.Touch) then
            local d = i.Position - dragStart
            local s = math.max(uiScale.Scale, 0.1)
            main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X / s,
                startPos.Y.Scale, startPos.Y.Offset + d.Y / s)
        end
    end))
    return g
end

gui = buildUI()

-- ====== NUT "LAI THUYEN NGAY" ======
travelNow = function()
    if CFG.Bone then setStatus("Hay tat Auto Farm Bone truoc") return end
    if travelBusy then return end
    if not isSea3() then setStatus("Hay qua Sea 3 (Third Sea)") return end
    travelBusy = true
    task.spawn(function()
        local run = function() return alive and travelBusy end
        local ok, err = pcall(function()
            if travelToCastle(run) then
                flyTo(QUEST_NPC + Vector3.new(0, 4, 3), CFG.TweenSpeed, run)
                setStatus("Da toi Haunted Castle")
            end
        end)
        if not ok then setStatus("Loi: " .. tostring(err)) end
        travelBusy = false
    end)
end

-- ====== CAC VONG LAP NEN ======
task.spawn(function()
    while alive do
        task.wait(0.1)
        if CFG.Bone then
            local ok, err = pcall(farmStep)
            if not ok then setStatus("Loi: " .. tostring(err)) task.wait(0.5) end
        end
    end
end)

task.spawn(function()
    while alive do
        task.wait(0.08)
        if CFG.Fast and CFG.Bone then pcall(fastAttackOnce) end
    end
end)

task.spawn(function()
    while alive do
        task.wait(1)
        if CFG.Lag then applyLag() elseif lagDone then removeLag() end
    end
end)

task.spawn(function()
    while alive do
        task.wait(1.5)
        if CFG.RandomBone then invoke("Bones", "Buy", 1, 1) end
    end
end)

task.spawn(function()
    while alive do
        local ok, res = invoke("Bones", "Check")
        if ok and bonesLabel and type(res) == "number" then bonesLabel.Text = "Bones: " .. tostring(res) end
        for _ = 1, 16 do
            if not alive then return end
            task.wait(0.5)
        end
    end
end)

stopAll = function()
    alive = false
    for k, v in pairs(CFG) do
        if type(v) == "boolean" then CFG[k] = false end
    end
    travelBusy = false
    for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
    if lagConn then pcall(function() lagConn:Disconnect() end) end
    pcall(clearBring)
    pcall(function() gui:Destroy() end)
    genv.BoneMiniStop = nil
end
genv.BoneMiniStop = stopAll

setStatus("San sang - bat Auto Farm Bone")
