--[[ KIEN 94 - Bone Farm v3 (Blox Fruits - Sea 3)
     - Bring Mob MOI: keo quai TU TU ve cho minh (khong teleport 1 phat) -> danh duoc nhieu quai cung luc
     - Fast Attack: moi quai 1 muc tieu dung dinh dang + luon Activate() them de dam bao co damage
     - Thuyen: quet NPC ban thuyen GAN NHAT -> mua -> lai toi dao Bone -> gan toi noi thi tu nhay khoi thuyen
       -> bay len nhan NV -> farm
     - Menu moi: "KIEN 94", vien chay mau, tab ben trai, cong tac, thanh truot (RightShift de an/hien) ]]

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
    Bone = false, Quest = true, Haki = true, Fast = true, Bring = true,
    Boat = true, Lag = false, RandomBone = false,
    Weapon = "Melee",
    TweenSpeed = 200, BoatSpeed = 320,
    BringSpeed = 80,     -- stud/giay: toc do keo quai ve phia minh
    AttackRate = 25,     -- so lan danh / giay
}
local alive = true
local conns = {}
local function keep(c) conns[#conns + 1] = c return c end

-- ====== DU LIEU ======
local QUEST_NPC = CFrame.new(-9516.99316, 172.017181, 6078.46533)
local MOB_SPOT  = CFrame.new(-9495.68066, 453.58624, 5977.34863)
local DEALER_FALLBACK = Vector3.new(-16927.45, 9.08, 433.86)
local MOBS = { ["Reborn Skeleton"] = true, ["Living Zombie"] = true,
               ["Demonic Soul"] = true, ["Posessed Mummy"] = true }
local QUESTS = { {"HauntedQuest2", 2}, {"HauntedQuest2", 1}, {"HauntedQuest1", 1}, {"HauntedQuest1", 2} }
local questIdx = 1
local HOVER = 18
local FAR_DIST = 1800      -- xa hon muc nay thi di bang thuyen
local BOAT_STOP = 420      -- cach NPC bay nhieu nay thi nhay khoi thuyen
local BRING_RANGE = 350    -- quai trong ban kinh nay se bi keo ve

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

-- forward declarations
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
-- quet tat ca NPC ban thuyen, chon cai GAN NHAT
local dealerScanned = false
local function dealerPartOf(m)
    return m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
end
local function isDealer(m)
    if not m:IsA("Model") then return false end
    local n = string.lower(m.Name)
    return string.find(n, "boat", 1, true) ~= nil and string.find(n, "dealer", 1, true) ~= nil
end

local function findDealer()
    local _, _, r = getChar()
    local from = r and r.Position or DEALER_FALLBACK
    local bestPos, bestD, bestName
    local function consider(m)
        if isDealer(m) then
            local p = dealerPartOf(m)
            if p then
                local d = (p.Position - from).Magnitude
                if not bestD or d < bestD then bestPos, bestD, bestName = p.Position, d, m.Name end
            end
        end
    end
    local function scan(folder)
        if not folder then return end
        for _, m in ipairs(folder:GetChildren()) do consider(m) end
    end
    scan(Workspace:FindFirstChild("NPCs"))
    scan(RS:FindFirstChild("NPCs"))
    if not bestPos and not dealerScanned then
        dealerScanned = true
        for _, m in ipairs(Workspace:GetDescendants()) do consider(m) end
    end
    if bestPos then return bestPos + Vector3.new(0, 3, 0), bestName end
    return DEALER_FALLBACK, "NPC du phong"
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

-- nhay khoi thuyen
local function leaveBoat()
    local _, h = getChar()
    if not h then return end
    for _ = 1, 6 do
        pcall(function()
            h.Sit = false
            h:ChangeState(Enum.HumanoidStateType.Jumping)
            h.Jump = true
        end)
        task.wait(0.15)
        if not h.SeatPart then break end
    end
    local sp = h.SeatPart
    if sp then
        local w = sp:FindFirstChild("SeatWeld")
        if w then pcall(function() w:Destroy() end) end
    end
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
        setStatus("Quet NPC ban thuyen gan nhat...")
        local pos, name = findDealer()
        setStatus("Di toi " .. tostring(name) .. "...")
        if not flyTo(CFrame.new(pos), CFG.TweenSpeed, run) then return false end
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
    setStatus("Dang lai thuyen toi dao Bone...")
    local ok = sail(boat, QUEST_NPC.Position, BOAT_STOP, run)
    if ok then setStatus("Gan toi dao - nhay khoi thuyen...") end
    leaveBoat()
    task.wait(0.2)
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

-- ====== BRING MOB (keo tu tu) ======
-- bringAnchor = diem tap trung quai (ngay duoi cho minh dung). Moi frame, moi con quai
-- trong ban kinh BRING_RANGE duoc di chuyen 1 doan nho (BringSpeed stud/giay) ve phia diem do.
local bringAnchor = nil
local farmAnchor = nil
local function clearBring() bringAnchor = nil end

local lastSim = 0
local function boostSim()
    if os.clock() - lastSim < 2 then return end
    lastSim = os.clock()
    if sethiddenproperty then
        pcall(sethiddenproperty, LP, "SimulationRadius", 1e9)
        pcall(sethiddenproperty, LP, "MaximumSimulationRadius", 1e9)
    end
end

keep(RunService.Heartbeat:Connect(function(dt)
    if not (alive and CFG.Bone and CFG.Bring and bringAnchor) then return end
    local folder = Workspace:FindFirstChild("Enemies")
    if not folder then return end
    local step = math.max(CFG.BringSpeed, 1) * dt
    for _, e in ipairs(folder:GetChildren()) do
        if MOBS[e.Name] then
            local h, r = e:FindFirstChildOfClass("Humanoid"), e:FindFirstChild("HumanoidRootPart")
            if h and r and h.Health > 0 then
                local diff = bringAnchor - r.Position
                local d = diff.Magnitude
                if d <= BRING_RANGE then
                    r.CanCollide = false
                    if d > 3 then
                        r.CFrame = CFrame.new(r.Position + diff.Unit * math.min(d, step)) * r.CFrame.Rotation
                    end
                    r.AssemblyLinearVelocity = Vector3.zero
                end
            end
        end
    end
end))

-- ====== FAST ATTACK ======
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

local attacking = false
local function fastAttackOnce()
    if attacking then return end
    local c, h, r = getChar()
    if not c or not Net then return end
    local tool = c:FindFirstChildOfClass("Tool")
    if not tool then return end
    local wt = tool:GetAttribute("WeaponType")
    if wt ~= "Melee" and wt ~= "Sword" then return end
    local folder = Workspace:FindFirstChild("Enemies")
    if not folder then return end

    -- moi quai 1 muc tieu {quai, HumanoidRootPart}
    local targets, count, head = {}, 0, nil
    for _, e in ipairs(folder:GetChildren()) do
        local eh, er = e:FindFirstChildOfClass("Humanoid"), e:FindFirstChild("HumanoidRootPart")
        if eh and er and eh.Health > 0 and (er.Position - r.Position).Magnitude <= 60 then
            targets[#targets + 1] = { e, er }
            head = head or e:FindFirstChild("Head") or er
            count += 1
            if count >= 8 then break end
        end
    end
    if #targets == 0 then return end

    local seedRF = Net:FindFirstChild("seed")
    local RA, RH = Net:FindFirstChild("RE/RegisterAttack"), Net:FindFirstChild("RE/RegisterHit")
    if not (seedRF and RA and RH) then return end

    attacking = true
    pcall(function()
        local seed = seedRF:InvokeServer()
        RA:FireServer()
        RH:FireServer(head, targets, {})
        if idRemote and idValue and type(seed) == "number" and bit32 and cloneref then
            local k = math.floor((Workspace:GetServerTimeNow() / 10) % 10) + 1
            local name = string.gsub("RE/RegisterHit", ".", function(ch)
                return string.char(bit32.bxor(string.byte(ch), k))
            end)
            local code = bit32.bxor(idValue + 909090, seed * 2)
            cloneref(idRemote):FireServer(name, code, head, targets)
        end
    end)
    attacking = false
end

-- ====== VONG LAP AUTO FARM BONE ======
local function huntLoop()
    setStatus("Dang farm Bone...")
    local t0 = os.clock()
    while alive and CFG.Bone and os.clock() - t0 < 25 do
        local _, _, root = getChar()
        if not root or not farmAnchor then break end
        local mob = nearestMob(farmAnchor)
        local mr = mob and mob:FindFirstChild("HumanoidRootPart")
        if not mr or (mr.Position - farmAnchor).Magnitude > BRING_RANGE then break end

        -- Bring bat: dung yen tren diem tap trung, quai tu tu bi keo ve.
        -- Bring tat: bay len tren dau con quai gan nhat nhu binh thuong.
        local focus = mr.Position
        if CFG.Bring then focus = farmAnchor; bringAnchor = farmAnchor else bringAnchor = nil end
        boostSim()
        hoverTo(CFrame.new(focus + Vector3.new(0, HOVER, 0)))

        if CFG.Haki then autoHaki() end
        local tool = equip()
        -- luon Activate() them de dam bao co damage ke ca khi remote Fast Attack loi
        if tool then pcall(function() tool:Activate() end) end
        task.wait()
    end
end

local function farmStep()
    local _, _, r = getChar()
    if not r then setStatus("Cho hoi sinh...") return end
    if not isSea3() then setStatus("Hay qua Sea 3 (Third Sea)") return end

    -- o xa -> mua thuyen va lai toi Haunted Castle
    if (r.Position - QUEST_NPC.Position).Magnitude > FAR_DIST then
        farmAnchor = nil; bringAnchor = nil
        if not travelToCastle(farmRun) then task.wait(1) end
        return
    end

    if CFG.Haki then autoHaki() end
    if needQuest() then takeQuest() end   -- xong la di farm luon

    local _, _, r2 = getChar()
    if not r2 then return end
    local mob = nearestMob(farmAnchor or r2.Position)
    if not mob then
        farmAnchor = nil; bringAnchor = nil
        if (r2.Position - MOB_SPOT.Position).Magnitude > 15 then
            setStatus("Dang di toi khu quai...")
            flyTo(MOB_SPOT)
        else
            setStatus("Cho quai hoi sinh...")
            task.wait(0.5)
        end
        return
    end
    local mr = mob:FindFirstChild("HumanoidRootPart")
    if mr and (not farmAnchor or (mr.Position - farmAnchor).Magnitude > BRING_RANGE) then
        farmAnchor = mr.Position
    end
    huntLoop()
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

-- ====== UI : KIEN 94 ======
local ACCENT  = Color3.fromRGB(255, 45, 85)
local ACCENT2 = Color3.fromRGB(150, 70, 255)
local BG      = Color3.fromRGB(12, 10, 18)
local PANEL   = Color3.fromRGB(19, 15, 29)
local ROW     = Color3.fromRGB(27, 22, 40)
local ROWHOV  = Color3.fromRGB(37, 30, 54)
local OFF     = Color3.fromRGB(62, 56, 82)
local LINE    = Color3.fromRGB(52, 42, 76)
local TXT     = Color3.fromRGB(240, 240, 245)
local SUB     = Color3.fromRGB(150, 145, 168)
local WHITE   = Color3.new(1, 1, 1)
local GRAD    = ColorSequence.new(ACCENT, ACCENT2)
local GRAD_LOOP = ColorSequence.new({
    ColorSequenceKeypoint.new(0, ACCENT),
    ColorSequenceKeypoint.new(0.5, ACCENT2),
    ColorSequenceKeypoint.new(1, ACCENT),
})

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
        Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromOffset(520, 340),
        BackgroundColor3 = WHITE, BorderSizePixel = 0, ClipsDescendants = true }, g)
    corner(main, 14)
    make("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(22, 15, 34), Color3.fromRGB(10, 9, 16)),
        Rotation = 90 }, main)
    local stroke = make("UIStroke", { Color = WHITE, Thickness = 2, Transparency = 0.05,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, main)
    local strokeGrad = make("UIGradient", { Color = GRAD_LOOP }, stroke)
    keep(RunService.RenderStepped:Connect(function()
        strokeGrad.Rotation = (os.clock() * 90) % 360
    end))

    local uiScale = make("UIScale", { Scale = 1 }, main)
    local baseScale = 1
    pcall(function()
        local vp = Workspace.CurrentCamera.ViewportSize
        baseScale = math.clamp(math.min(vp.X / 560, vp.Y / 390), 0.55, 1)
    end)
    uiScale.Scale = baseScale * 0.85
    tween(uiScale, 0.25, { Scale = baseScale })

    -- ===== thanh tieu de =====
    local bar = make("Frame", { Size = UDim2.new(1, 0, 0, 46), BackgroundColor3 = WHITE,
        BorderSizePixel = 0, Active = true }, main)
    make("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(112, 16, 50), Color3.fromRGB(46, 16, 80)) }, bar)

    local logo = make("Frame", { Position = UDim2.fromOffset(12, 9), Size = UDim2.fromOffset(28, 28),
        BackgroundColor3 = WHITE, BorderSizePixel = 0 }, bar)
    corner(logo, 8)
    make("UIGradient", { Color = GRAD, Rotation = 45 }, logo)
    make("TextLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = "K",
        TextColor3 = WHITE, Font = Enum.Font.GothamBlack, TextSize = 18 }, logo)

    local title = make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(50, 5),
        Size = UDim2.new(1, -170, 0, 22), Text = "KIÊN 94", TextColor3 = WHITE,
        Font = Enum.Font.GothamBlack, TextSize = 20, TextXAlignment = Enum.TextXAlignment.Left }, bar)
    make("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 175, 195)) }, title)
    make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(50, 26),
        Size = UDim2.new(1, -170, 0, 14), Text = "Bone Farm  |  Blox Fruits - Sea 3",
        TextColor3 = Color3.fromRGB(255, 175, 190), Font = Enum.Font.GothamMedium, TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left }, bar)

    local function barBtn(txt, xOff, col)
        local b = make("TextButton", { Size = UDim2.fromOffset(28, 26), Position = UDim2.new(1, xOff, 0.5, -13),
            BackgroundColor3 = col, Text = txt, TextColor3 = TXT, Font = Enum.Font.GothamBold,
            TextSize = 16, AutoButtonColor = true }, bar)
        corner(b, 7)
        return b
    end
    local btnMin   = barBtn("-", -68, Color3.fromRGB(70, 40, 96))
    local btnClose = barBtn("X", -36, Color3.fromRGB(160, 22, 50))

    -- ===== thanh ben + noi dung + chan trang =====
    local side = make("Frame", { Position = UDim2.fromOffset(0, 46), Size = UDim2.new(0, 112, 1, -74),
        BackgroundColor3 = PANEL, BorderSizePixel = 0 }, main)
    make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, side)
    make("UIPadding", { PaddingTop = UDim.new(0, 10), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, side)
    local content = make("Frame", { Position = UDim2.fromOffset(112, 46), Size = UDim2.new(1, -112, 1, -74),
        BackgroundTransparency = 1 }, main)
    local foot = make("Frame", { Position = UDim2.new(0, 0, 1, -28), Size = UDim2.new(1, 0, 0, 28),
        BackgroundColor3 = PANEL, BorderSizePixel = 0 }, main)
    make("Frame", { Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = LINE, BorderSizePixel = 0 }, foot)
    statusLabel = make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 0),
        Size = UDim2.new(1, -150, 1, 0), Text = "San sang", TextColor3 = SUB, Font = Enum.Font.Gotham,
        TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, foot)
    bonesLabel = make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.new(1, -140, 0, 0),
        Size = UDim2.new(0, 128, 1, 0), Text = "Bones: --", TextColor3 = Color3.fromRGB(255, 200, 90),
        Font = Enum.Font.GothamBold, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Right }, foot)

    -- ===== tab =====
    local pages, tabBtns, tabInds = {}, {}, {}
    local selectTab
    local function newPage(name)
        local p = make("ScrollingFrame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
            BorderSizePixel = 0, ScrollBarThickness = 3, ScrollBarImageColor3 = ACCENT,
            CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Visible = false }, content)
        make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, p)
        make("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingLeft = UDim.new(0, 10),
            PaddingRight = UDim.new(0, 12), PaddingBottom = UDim.new(0, 8) }, p)
        pages[name] = p
        local b = make("TextButton", { Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = ROW,
            BackgroundTransparency = 1, Text = name, TextColor3 = SUB, Font = Enum.Font.GothamSemibold,
            TextSize = 13, AutoButtonColor = false, LayoutOrder = nextOrder() }, side)
        corner(b, 8)
        make("UIPadding", { PaddingLeft = UDim.new(0, 8) }, b)
        local ind = make("Frame", { Position = UDim2.new(0, -8, 0.2, 0), Size = UDim2.new(0, 3, 0.6, 0),
            BackgroundColor3 = ACCENT, BackgroundTransparency = 1, BorderSizePixel = 0 }, b)
        corner(ind, 2)
        tabBtns[name] = b
        tabInds[name] = ind
        b.MouseButton1Click:Connect(function() selectTab(name) end)
        return p
    end
    selectTab = function(name)
        for n, p in pairs(pages) do p.Visible = (n == name) end
        for n, b in pairs(tabBtns) do
            local on = (n == name)
            tween(b, 0.15, { BackgroundTransparency = on and 0 or 1, TextColor3 = on and TXT or SUB })
            tween(tabInds[n], 0.15, { BackgroundTransparency = on and 0 or 1 })
        end
    end

    -- ===== thanh phan =====
    local function rowFrame(page, h)
        local r = make("Frame", { Size = UDim2.new(1, 0, 0, h), BackgroundColor3 = ROW, BorderSizePixel = 0,
            LayoutOrder = nextOrder() }, page)
        corner(r, 9)
        make("UIStroke", { Color = LINE, Thickness = 1, Transparency = 0.45,
            ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, r)
        r.MouseEnter:Connect(function() tween(r, 0.12, { BackgroundColor3 = ROWHOV }) end)
        r.MouseLeave:Connect(function() tween(r, 0.12, { BackgroundColor3 = ROW }) end)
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
        local row = rowFrame(page, 46)
        make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 6),
            Size = UDim2.new(1, -80, 0, 18), Text = text, TextColor3 = TXT, Font = Enum.Font.GothamSemibold,
            TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left }, row)
        make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 25),
            Size = UDim2.new(1, -80, 0, 16), Text = desc, TextColor3 = SUB, Font = Enum.Font.Gotham,
            TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, row)
        local pill = make("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0),
            Size = UDim2.fromOffset(44, 24), BackgroundColor3 = OFF, BorderSizePixel = 0 }, row)
        corner(pill, 12)
        local knob = make("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 3, 0.5, 0),
            Size = UDim2.fromOffset(18, 18), BackgroundColor3 = WHITE, BorderSizePixel = 0 }, pill)
        corner(knob, 9)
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
        local row = rowFrame(page, 42)
        make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 0),
            Size = UDim2.new(1, -120, 1, 0), Text = text, TextColor3 = TXT, Font = Enum.Font.GothamSemibold,
            TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left }, row)
        local btn = make("TextButton", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0),
            Size = UDim2.fromOffset(92, 28), BackgroundColor3 = Color3.fromRGB(100, 24, 52), Text = CFG[key],
            TextColor3 = TXT, Font = Enum.Font.GothamBold, TextSize = 12, AutoButtonColor = true }, row)
        corner(btn, 8)
        btn.MouseButton1Click:Connect(function()
            local idx = table.find(options, CFG[key]) or 0
            CFG[key] = options[idx % #options + 1]
            btn.Text = CFG[key]
        end)
    end
    local function addSlider(page, text, key, min, max)
        local row = rowFrame(page, 54)
        make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 6),
            Size = UDim2.new(1, -90, 0, 18), Text = text, TextColor3 = TXT, Font = Enum.Font.GothamSemibold,
            TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left }, row)
        local valLbl = make("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0),
            Position = UDim2.new(1, -12, 0, 6), Size = UDim2.fromOffset(70, 18), Text = "",
            TextColor3 = ACCENT, Font = Enum.Font.GothamBold, TextSize = 13,
            TextXAlignment = Enum.TextXAlignment.Right }, row)
        local track = make("Frame", { Position = UDim2.new(0, 12, 0, 38), Size = UDim2.new(1, -24, 0, 6),
            BackgroundColor3 = OFF, BorderSizePixel = 0 }, row)
        corner(track, 3)
        local fill = make("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = WHITE,
            BorderSizePixel = 0 }, track)
        corner(fill, 3)
        make("UIGradient", { Color = GRAD }, fill)
        local knob = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 0, 0.5, 0),
            Size = UDim2.fromOffset(14, 14), BackgroundColor3 = WHITE, BorderSizePixel = 0 }, track)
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
        local b = make("TextButton", { Size = UDim2.new(1, 0, 0, 38), BackgroundColor3 = WHITE,
            Text = text, TextColor3 = TXT, Font = Enum.Font.GothamBold, TextSize = 13, AutoButtonColor = true,
            LayoutOrder = nextOrder() }, page)
        corner(b, 9)
        make("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(150, 24, 60), Color3.fromRGB(86, 34, 140)) }, b)
        b.MouseButton1Click:Connect(function() pcall(cb) end)
    end

    -- ===== trang Farm =====
    local pFarm = newPage("Farm")
    header(pFarm, "Auto Farm")
    addToggle(pFarm, "Auto Farm Bone", "Haunted Castle - danh quai lay Bone", "Bone", function(v)
        if not v then clearBring(); farmAnchor = nil; setStatus("Da tat farm") end
    end)
    addToggle(pFarm, "Auto Quest", "Tu nhan nhiem vu (khong bi lap)", "Quest")
    addToggle(pFarm, "Auto Haki", "Tu bat Buso Haki", "Haki")
    header(pFarm, "Chien dau")
    addToggle(pFarm, "Fast Attack", "Danh nhanh nhieu quai (Melee / Sword)", "Fast")
    addToggle(pFarm, "Bring Mob", "Keo quai tu tu ve cho minh de danh gop", "Bring", function(v)
        if not v then clearBring() end
    end)
    addSlider(pFarm, "Toc do danh (lan/giay)", "AttackRate", 5, 60)
    addSlider(pFarm, "Toc do keo quai (stud/giay)", "BringSpeed", 20, 250)
    addChoice(pFarm, "Vu khi", "Weapon", { "Melee", "Sword" })

    -- ===== trang Di chuyen =====
    local pMove = newPage("Di chuyen")
    header(pMove, "Thuyen")
    addToggle(pMove, "Lai thuyen", "Mua thuyen o NPC gan nhat, lai toi dao", "Boat")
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
    note(pMisc, "RightShift: an / hien menu.  Anti AFK luon bat.  KIEN 94", 34)

    selectTab("Farm")

    -- ===== thu nho / dong =====
    local floatBtn = make("TextButton", { Name = "Float", Size = UDim2.fromOffset(48, 48),
        Position = UDim2.new(0, 16, 0.5, -24), BackgroundColor3 = WHITE, Text = "K94", TextColor3 = WHITE,
        Font = Enum.Font.GothamBlack, TextSize = 15, Visible = false, AutoButtonColor = true }, g)
    corner(floatBtn, 24)
    make("UIGradient", { Color = GRAD, Rotation = 45 }, floatBtn)
    make("UIStroke", { Color = WHITE, Thickness = 1.5, Transparency = 0.5 }, floatBtn)
    local function setOpen(v)
        main.Visible = v
        floatBtn.Visible = not v
        if v then
            uiScale.Scale = baseScale * 0.85
            tween(uiScale, 0.2, { Scale = baseScale })
        end
    end
    btnMin.MouseButton1Click:Connect(function() setOpen(false) end)
    floatBtn.MouseButton1Click:Connect(function() setOpen(true) end)
    btnClose.MouseButton1Click:Connect(function() if stopAll then stopAll() end end)
    keep(UIS.InputBegan:Connect(function(i, gp)
        if not gp and i.KeyCode == Enum.KeyCode.RightShift then setOpen(not main.Visible) end
    end))

    -- ===== keo menu (chuot + cam ung) =====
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

-- fast attack: toc do theo thanh truot "Toc do danh"
task.spawn(function()
    while alive do
        if CFG.Fast and CFG.Bone then pcall(fastAttackOnce) end
        task.wait(1 / math.max(CFG.AttackRate, 1))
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
    bringAnchor = nil
    farmAnchor = nil
    for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
    if lagConn then pcall(function() lagConn:Disconnect() end) end
    pcall(function() gui:Destroy() end)
    genv.BoneMiniStop = nil
end
genv.BoneMiniStop = stopAll

setStatus("San sang - bat Auto Farm Bone")
