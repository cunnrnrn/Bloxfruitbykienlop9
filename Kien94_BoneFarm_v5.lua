--[[ KIEN 94 - Bone + Katakuri Farm v5 (Blox Fruits - Sea 3)
  Thay doi so voi v4:
   - MOI: Auto Farm KATAKURI (Cake Prince / Dough King) tai Cake Land
       farm quai Cake Land -> du 500 quai -> bay toi drip_mama goi cong -> bay (tween) toi boss -> danh
       chon boss muc tieu, lap lai sau khi ha boss, thanh tien do quai, nut kiem tra drip_mama
   - Menu moi: the che do Bone / Katakuri tren Tong quan, tab co icon, thanh trang thai che do,
       trang Bone / Katakuri / Chien dau rieng, thong ke them Boss va Quai Cake
   - Bone va Katakuri khong chay cung luc (bat cai nay se tu tat cai kia)
   - Auto Start nho che do farm gan nhat
   - RightShift: an / hien menu ]]
local genv = (getgenv and getgenv()) or _G
if genv.BoneMiniStop then pcall(genv.BoneMiniStop) end

local Players         = game:GetService("Players")
local RS              = game:GetService("ReplicatedStorage")
local TweenService    = game:GetService("TweenService")
local UIS             = game:GetService("UserInputService")
local RunService      = game:GetService("RunService")
local Lighting        = game:GetService("Lighting")
local VirtualUser     = game:GetService("VirtualUser")
local Workspace       = game:GetService("Workspace")
local HttpService     = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")

if not game:IsLoaded() then game.Loaded:Wait() end
local LP = Players.LocalPlayer
while not LP do task.wait() LP = Players.LocalPlayer end

local alive = true
local conns = {}
local function keep(c) conns[#conns + 1] = c return c end

-- ====== CAI DAT (co luu file) ======
local SAVE_FILE = "Kien94_BoneFarm_v5.json"
local CFG = {
    Bone = false, Quest = true, Haki = true, Fast = true, Bring = true,
    Boat = true, Lag = false, RandomBone = false,
    Safe = true, Rejoin = true, Notify = true, NoRender = false, AutoStart = false,
    Cake = false, CakeRepeat = true, CakeBoss = "Cake Prince", LastMode = "Bone",
    Weapon = "Melee",
    TweenSpeed = 200, BoatSpeed = 320,
    BringSpeed = 80,     -- stud/giay: toc do keo quai ve phia minh
    AttackRate = 25,     -- so lan danh / giay
    Hover = 18,          -- do cao dung tren quai
    SafeHP = 30,         -- % mau de bay len cao tru an
}
local TRANSIENT = { Bone = true, Cake = true }   -- khong luu cac muc nay

pcall(function()
    if isfile and readfile and isfile(SAVE_FILE) then
        local data = HttpService:JSONDecode(readfile(SAVE_FILE))
        for k, v in pairs(data) do
            if CFG[k] ~= nil and type(v) == type(CFG[k]) and not TRANSIENT[k] then CFG[k] = v end
        end
    end
end)
if CFG.Weapon ~= "Melee" and CFG.Weapon ~= "Sword" then CFG.Weapon = "Melee" end
if CFG.CakeBoss ~= "Cake Prince" and CFG.CakeBoss ~= "Dough King" then CFG.CakeBoss = "Cake Prince" end
if CFG.LastMode ~= "Bone" and CFG.LastMode ~= "Cake" then CFG.LastMode = "Bone" end

local saveQueued = false
local function saveCfg()
    if saveQueued or not writefile then return end
    saveQueued = true
    task.delay(1, function()
        saveQueued = false
        pcall(function()
            local out = {}
            for k, v in pairs(CFG) do if not TRANSIENT[k] then out[k] = v end end
            writefile(SAVE_FILE, HttpService:JSONEncode(out))
        end)
    end)
end

-- thong ke
local STAT = { kills = 0, quests = 0, rolls = 0, bonesNow = nil, bonesGain = 0, farmSecs = 0,
               milestone = 0, last = os.clock(),
               cakeKills = 0, bossKills = 0, cakeSecs = 0 }
local function touchProgress() STAT.last = os.clock() end

-- ====== MAU SAC + HAM UI CO BAN ======
local ACCENT  = Color3.fromRGB(255, 45, 85)
local ACCENT2 = Color3.fromRGB(150, 70, 255)
local PANEL   = Color3.fromRGB(19, 15, 29)
local ROW     = Color3.fromRGB(27, 22, 40)
local ROWHOV  = Color3.fromRGB(37, 30, 54)
local OFF     = Color3.fromRGB(62, 56, 82)
local LINE    = Color3.fromRGB(52, 42, 76)
local TXT     = Color3.fromRGB(240, 240, 245)
local SUB     = Color3.fromRGB(150, 145, 168)
local GOLD    = Color3.fromRGB(255, 200, 90)
local GREEN   = Color3.fromRGB(70, 220, 140)
local CYAN    = Color3.fromRGB(90, 200, 255)
local WHITE   = Color3.new(1, 1, 1)
local GRAD    = ColorSequence.new(ACCENT, ACCENT2)
local GRAD_LOOP = ColorSequence.new({
    ColorSequenceKeypoint.new(0, ACCENT),
    ColorSequenceKeypoint.new(0.5, ACCENT2),
    ColorSequenceKeypoint.new(1, ACCENT),
})
local GRAD_GREEN = ColorSequence.new(Color3.fromRGB(30, 170, 110), Color3.fromRGB(20, 120, 160))

local function make(class, props, parent)
    local o = Instance.new(class)
    for k, v in pairs(props) do o[k] = v end
    if parent then o.Parent = parent end
    return o
end
local function corner(o, r) return make("UICorner", { CornerRadius = UDim.new(0, r) }, o) end
local function tween(o, t, props, style, dir)
    local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad,
        dir or Enum.EasingDirection.Out), props)
    tw:Play()
    return tw
end
local function isPress(i)
    return i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch
end
-- lam mo dan moi thanh phan ben trong 1 frame (khong can CanvasGroup)
local function fadeOut(root, t)
    local list = root:GetDescendants()
    list[#list + 1] = root
    for _, o in ipairs(list) do
        local p
        if o:IsA("GuiObject") then
            p = {}
            if o.BackgroundTransparency < 1 then p.BackgroundTransparency = 1 end
            if o:IsA("TextLabel") or o:IsA("TextButton") then p.TextTransparency = 1 end
            if o:IsA("ImageLabel") or o:IsA("ImageButton") then p.ImageTransparency = 1 end
        elseif o:IsA("UIStroke") then
            p = { Transparency = 1 }
        end
        if p and next(p) then tween(o, t, p) end
    end
end

-- ====== GUI GOC ======
local g
do
    local parent
    pcall(function() parent = (gethui and gethui()) or game:GetService("CoreGui") end)
    pcall(function() local o = parent and parent:FindFirstChild("BoneMiniGui") if o then o:Destroy() end end)
    g = make("ScreenGui", { Name = "BoneMiniGui", ResetOnSpawn = false, DisplayOrder = 999,
        IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
    pcall(function() if syn and syn.protect_gui then syn.protect_gui(g) end end)
    local okParent = false
    if parent then okParent = pcall(function() g.Parent = parent end) end
    if not okParent or not g.Parent then g.Parent = LP:WaitForChild("PlayerGui") end
end

-- ====== THONG BAO (toast) ======
local notifHolder = make("Frame", { Name = "Notifs", AnchorPoint = Vector2.new(1, 0),
    Position = UDim2.new(1, -14, 0, 14), Size = UDim2.new(0, 280, 1, -28),
    BackgroundTransparency = 1, ZIndex = 200 }, g)
make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder,
    HorizontalAlignment = Enum.HorizontalAlignment.Right }, notifHolder)

local KINDS = {
    info    = { Color3.fromRGB(90, 160, 255), "i" },
    success = { Color3.fromRGB(70, 220, 140), "+" },
    warn    = { Color3.fromRGB(255, 190, 70), "!" },
    error   = { Color3.fromRGB(255, 80, 90),  "x" },
}
local notifSeq, lastNotif = 0, {}
local function notify(title, msg, kind, dur)
    if not alive or not CFG.Notify then return end
    kind = KINDS[kind] and kind or "info"
    dur = dur or 4
    local key = tostring(title) .. "|" .. tostring(msg)
    if lastNotif[key] and os.clock() - lastNotif[key] < 2 then return end
    lastNotif[key] = os.clock()
    local col, ico = KINDS[kind][1], KINDS[kind][2]
    task.spawn(function()
        local kids = {}
        for _, c in ipairs(notifHolder:GetChildren()) do
            if c:IsA("Frame") then kids[#kids + 1] = c end
        end
        table.sort(kids, function(a, b) return a.LayoutOrder < b.LayoutOrder end)
        if #kids >= 5 then kids[1]:Destroy() end

        notifSeq += 1
        local slot = make("Frame", { Size = UDim2.new(1, 0, 0, 62), BackgroundTransparency = 1,
            LayoutOrder = notifSeq }, notifHolder)
        local card = make("Frame", { Position = UDim2.new(1.4, 0, 0, 0), Size = UDim2.fromScale(1, 1),
            BackgroundColor3 = Color3.fromRGB(20, 16, 30), BorderSizePixel = 0, ClipsDescendants = true }, slot)
        corner(card, 10)
        make("UIStroke", { Color = col, Thickness = 1.4, Transparency = 0.35,
            ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, card)
        make("Frame", { Size = UDim2.new(0, 4, 1, 0), BackgroundColor3 = col, BorderSizePixel = 0 }, card)
        local ic = make("Frame", { Position = UDim2.fromOffset(16, 14), Size = UDim2.fromOffset(28, 28),
            BackgroundColor3 = col, BackgroundTransparency = 0.8, BorderSizePixel = 0 }, card)
        corner(ic, 14)
        make("TextLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = ico,
            TextColor3 = col, Font = Enum.Font.GothamBlack, TextSize = 16 }, ic)
        make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(54, 8),
            Size = UDim2.new(1, -62, 0, 16), Text = tostring(title), TextColor3 = TXT,
            Font = Enum.Font.GothamBold, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd }, card)
        make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(54, 25),
            Size = UDim2.new(1, -62, 0, 30), Text = tostring(msg), TextColor3 = SUB,
            Font = Enum.Font.Gotham, TextSize = 12, TextWrapped = true, TextTruncate = Enum.TextTruncate.AtEnd,
            TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top }, card)
        local timer = make("Frame", { Position = UDim2.new(0, 0, 1, -3), Size = UDim2.new(1, 0, 0, 3),
            BackgroundColor3 = col, BorderSizePixel = 0 }, card)

        tween(card, 0.45, { Position = UDim2.new(0, 0, 0, 0) }, Enum.EasingStyle.Back)
        TweenService:Create(timer, TweenInfo.new(dur, Enum.EasingStyle.Linear),
            { Size = UDim2.new(0, 0, 0, 3) }):Play()
        task.wait(dur)
        if slot.Parent then
            tween(card, 0.3, { Position = UDim2.new(1.4, 0, 0, 0) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
            task.wait(0.32)
            if slot.Parent then slot:Destroy() end
        end
    end)
end

-- ====== LOADING (thanh % that) ======
local Loader = { target = 0, shown = 0, dead = false }
do
    local overlay = make("Frame", { Name = "Loader", Size = UDim2.fromScale(1, 1),
        BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, BorderSizePixel = 0,
        ZIndex = 100, Active = true }, g)
    tween(overlay, 0.4, { BackgroundTransparency = 0.35 })
    local card = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(420, 210), BackgroundColor3 = WHITE, BorderSizePixel = 0 }, overlay)
    corner(card, 16)
    make("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(28, 18, 42), Color3.fromRGB(11, 9, 18)),
        Rotation = 90 }, card)
    local cstroke = make("UIStroke", { Color = WHITE, Thickness = 2,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, card)
    local cgrad = make("UIGradient", { Color = GRAD_LOOP }, cstroke)
    local cscale = make("UIScale", { Scale = 0.75 }, card)
    local vp = Vector2.new(800, 600)
    pcall(function() vp = Workspace.CurrentCamera.ViewportSize end)
    local fit = math.clamp(math.min(vp.X / 480, vp.Y / 260), 0.6, 1)
    tween(cscale, 0.5, { Scale = fit }, Enum.EasingStyle.Back)

    local logo = make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 24),
        Size = UDim2.new(1, 0, 0, 52), Text = "KIÊN 94", TextColor3 = WHITE,
        Font = Enum.Font.GothamBlack, TextSize = 44 }, card)
    local lgrad = make("UIGradient", { Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
        ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 150, 185)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 255, 255)) }) }, logo)
    local lscale = make("UIScale", { Scale = 1 }, logo)
    make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 78),
        Size = UDim2.new(1, 0, 0, 18), Text = "BONE + KATAKURI FARM  |  BLOX FRUITS - SEA 3  |  v5",
        TextColor3 = SUB, Font = Enum.Font.GothamMedium, TextSize = 12 }, card)

    local stLbl = make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(28, 120),
        Size = UDim2.new(1, -120, 0, 18), Text = "Dang khoi dong...", TextColor3 = TXT,
        Font = Enum.Font.GothamMedium, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd }, card)
    local pctLbl = make("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, -28, 0, 116), Size = UDim2.fromOffset(80, 22), Text = "0%",
        TextColor3 = ACCENT, Font = Enum.Font.GothamBlack, TextSize = 20,
        TextXAlignment = Enum.TextXAlignment.Right }, card)
    local track = make("Frame", { Position = UDim2.fromOffset(28, 148), Size = UDim2.new(1, -56, 0, 12),
        BackgroundColor3 = OFF, BorderSizePixel = 0 }, card)
    corner(track, 6)
    local fill = make("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = WHITE, BorderSizePixel = 0 }, track)
    corner(fill, 6)
    local fgrad = make("UIGradient", { Color = GRAD_LOOP }, fill)
    local tips = {
        "Meo: RightShift de an / hien menu",
        "Meo: bat An toan de tu bay len cao khi mau thap",
        "Meo: bat Auto Start + Auto Rejoin de treo may qua dem",
        "Meo: giam toc do bay neu bi giat nguoc",
        "Meo: Katakuri tu farm 500 quai roi bay toi drip_mama goi boss",
    }
    make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 172),
        Size = UDim2.new(1, 0, 0, 16), Text = tips[math.random(1, #tips)], TextColor3 = SUB,
        Font = Enum.Font.Gotham, TextSize = 11 }, card)

    local conn = RunService.RenderStepped:Connect(function(dt)
        if Loader.dead then return end
        local t = os.clock()
        Loader.shown += (Loader.target - Loader.shown) * math.min(1, dt * 5)
        if Loader.target - Loader.shown < 0.2 then Loader.shown = Loader.target end
        fill.Size = UDim2.new(math.clamp(Loader.shown / 100, 0, 1), 0, 1, 0)
        pctLbl.Text = string.format("%d%%", math.floor(Loader.shown + 0.5))
        cgrad.Rotation = (t * 90) % 360
        fgrad.Offset = Vector2.new(((t * 0.7) % 2) - 1, 0)
        lgrad.Offset = Vector2.new(math.sin(t * 1.6) * 0.8, 0)
        lscale.Scale = 1 + 0.03 * math.sin(t * 3)
    end)
    keep(conn)

    -- cho thanh chay toi moc, roi tiep tuc
    function Loader.step(p, text, hold)
        if text then stLbl.Text = text end
        Loader.target = math.max(Loader.target, p)
        local t0 = os.clock()
        while Loader.shown < Loader.target - 2 and os.clock() - t0 < 1 do task.wait() end
        if hold then task.wait(hold) end
    end
    function Loader.finish()
        Loader.step(100, "San sang!", 0.4)
        Loader.dead = true
        pcall(function() conn:Disconnect() end)
        tween(cscale, 0.4, { Scale = fit * 1.1 })
        fadeOut(card, 0.4)
        tween(overlay, 0.4, { BackgroundTransparency = 1 })
        task.wait(0.45)
        overlay:Destroy()
    end
end
Loader.step(8, "Khoi tao dich vu...")

-- ====== DU LIEU ======
local QUEST_NPC = CFrame.new(-9516.99316, 172.017181, 6078.46533)
local MOB_SPOT  = CFrame.new(-9495.68066, 453.58624, 5977.34863)
local DEALER_FALLBACK = Vector3.new(-16927.45, 9.08, 433.86)
local MOBS = { ["Reborn Skeleton"] = true, ["Living Zombie"] = true,
               ["Demonic Soul"] = true, ["Posessed Mummy"] = true }
local QUESTS = { {"HauntedQuest2", 2}, {"HauntedQuest2", 1}, {"HauntedQuest1", 1}, {"HauntedQuest1", 2} }
local questIdx = 1
local FAR_DIST = 1800      -- xa hon muc nay thi di bang thuyen
local BOAT_STOP = 420      -- cach NPC bay nhieu nay thi nhay khoi thuyen
local BRING_RANGE = 350    -- quai trong ban kinh nay se bi keo ve
local CAKE_MOBS = { ["Cookie Crafter"] = true, ["Cake Guard"] = true,
                    ["Baking Staff"] = true, ["Head Baker"] = true }
local CAKE_BOSSES = { ["Cake Prince"] = true, ["Dough King"] = true }
local CAKE_NEED = 500      -- so quai can ha o Cake Land de mo cong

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

local statusLabel, bonesLabel, fpsLabel, dashStatus
local function setStatus(t)
    if statusLabel then statusLabel.Text = t end
    if dashStatus then dashStatus.Text = t end
end

local CommF
pcall(function()
    CommF = RS:WaitForChild("Remotes", 10):WaitForChild("CommF_", 10)
end)
local function invoke(...)
    if not CommF then return false end
    local args = table.pack(...)
    return pcall(function() return CommF:InvokeServer(table.unpack(args, 1, args.n)) end)
end
Loader.step(28, CommF and "Da ket noi Remotes" or "Khong thay Remotes (tiep tuc)...", 0.15)

-- forward declarations
local stopAll, travelBoatNow, travelFlyNow, travelCakeNow
local farmBtnRefresh
local refreshStats
local syncs, hooks = {}, {}

local function setCfg(key, v)
    if CFG[key] == v then return end
    CFG[key] = v
    if syncs[key] then pcall(syncs[key], true) end
    if hooks[key] then pcall(hooks[key], v) end
    saveCfg()
end

-- ====== DI CHUYEN (nguoi) ======
local runMode = "Bone"   -- che do dang chay (vong lap nen dat gia tri nay truoc moi buoc)
local function farmRun() return alive and CFG[runMode] == true end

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
    if not (CFG.Bone or CFG.Cake or travelBusy) then return end
    local c = LP.Character
    if not c then return end
    for _, p in ipairs(c:GetChildren()) do
        if p:IsA("BasePart") then p.CanCollide = false end
    end
end))

-- ====== THUYEN ======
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

local function boatTrip(run, dest, label)
    dest = dest or QUEST_NPC.Position
    label = label or "dao Bone"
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
        if not boat then
            notify("Thuyen", "Khong mua duoc thuyen", "error")
            return false
        end
        notify("Thuyen", "Da mua thuyen Pirate Brigade", "success")
    end
    setStatus("Dang len thuyen...")
    if not boardBoat(boat, run) then return false end
    setStatus("Dang lai thuyen toi " .. label .. "...")
    notify("Thuyen", "Dang lai toi " .. label .. "...", "info")
    local ok = sail(boat, dest, BOAT_STOP, run)
    if ok then
        setStatus("Gan toi " .. label .. " - nhay khoi thuyen...")
        notify("Thuyen", "Da toi gan " .. label, "success")
    end
    leaveBoat()
    task.wait(0.2)
    return ok
end

local boatFails, boatBlockedUntil = 0, 0
-- tra ve true neu da o gan diem den (dest). Dung chung cho Haunted Castle va Cake Land.
local function travelTo(dest, label, run)
    local _, _, r = getChar()
    if not r then return false end
    if (r.Position - dest).Magnitude <= FAR_DIST then return true end
    if CFG.Boat and os.clock() >= boatBlockedUntil then
        local ok = boatTrip(run, dest, label)
        if ok then boatFails = 0 touchProgress() return true end
        if not run() then return false end
        boatFails += 1
        if boatFails >= 2 then
            boatFails = 0
            boatBlockedUntil = os.clock() + 120
            notify("Thuyen", "Thuyen loi 2 lan - bay thang trong 2 phut", "warn")
        end
    end
    if not run() then return false end
    setStatus("Khong dung duoc thuyen, bay thang toi " .. label .. "...")
    flyTo(CFrame.new(dest + Vector3.new(0, 4, 3)), CFG.TweenSpeed, run)
    return false
end
local function travelToCastle(run)
    return travelTo(QUEST_NPC.Position, "Haunted Castle", run)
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

-- ====== NHIEM VU (da fix) ======
-- Tra ve: "none" (khong co NV) | "done" (NV da du so quai) | "active" (dang lam)
-- Uu tien o Main.Quest (cach chuan). TrackedQuestFrame chi dung khi khong co Main.Quest.
local function questState()
    local ok, st = pcall(function()
        local pg = LP:FindFirstChild("PlayerGui")
        if not pg then return "none" end
        local main = pg:FindFirstChild("Main")
        local q = main and main:FindFirstChild("Quest")
        if q then
            if not q.Visible then return "none" end
            local cont = q:FindFirstChild("Container")
            local qt = cont and cont:FindFirstChild("QuestTitle")
            local ti = qt and qt:FindFirstChild("Title")
            local txt = ti and ti.Text or ""
            if txt == "" or txt == "QUEST" then return "none" end
            local a, b = string.match(txt, "%((%d+)%s*/%s*(%d+)%)")
            if a and b and tonumber(a) >= tonumber(b) then return "done" end
            return "active"
        end
        local tq = pg:FindFirstChild("TrackedQuestFrame")
        if tq and tq.Enabled and tq:FindFirstChild("Frame") and tq.Frame.Visible then return "active" end
        return "none"
    end)
    if ok and st then return st end
    return "none"
end

local Q = { state = "none", lostAt = nil }
local lastQuestTry, questFails = 0, 0
local COOLDOWNS = { 2, 4, 8, 15, 30, 60, 120 }
local function questCooldown() return COOLDOWNS[math.min(questFails + 1, #COOLDOWNS)] end

-- cap nhat trang thai NV + phat hien "vua hoan thanh" (chong nhay GUI 0.8s)
local function updateQuest()
    local st = questState()
    if st == "active" then
        Q.state = "active"
        Q.lostAt = nil
    elseif Q.state == "active" then
        local now = os.clock()
        Q.lostAt = Q.lostAt or now
        if now - Q.lostAt >= 0.8 then
            Q.state = st
            Q.lostAt = nil
            STAT.quests += 1
            touchProgress()
            lastQuestTry = 0
            questFails = 0
            notify("Hoan thanh nhiem vu", "NV #" .. STAT.quests .. " xong - dang nhan NV tiep...", "success")
        end
    else
        Q.state = st
    end
    return Q.state
end

local function needQuest()
    return CFG.Quest and Q.state ~= "active" and (os.clock() - lastQuestTry) > questCooldown()
end

local function takeQuest()
    lastQuestTry = os.clock()
    setStatus("Dang nhan nhiem vu...")
    flyTo(QUEST_NPC + Vector3.new(0, 4, 3))
    local _, _, r = getChar()
    if not r or (r.Position - QUEST_NPC.Position).Magnitude > 30 then
        questFails += 1
        return
    end
    task.wait(0.3)
    if questState() == "active" then Q.state = "active"; questFails = 0 return end
    local q = QUESTS[questIdx]
    invoke("StartQuest", q[1], q[2])
    for _ = 1, 12 do
        task.wait(0.25)
        if questState() == "active" then
            Q.state = "active"
            Q.lostAt = nil
            questFails = 0
            touchProgress()
            notify("Nhiem vu", "Da nhan " .. q[1] .. " (" .. q[2] .. ")", "info")
            return
        end
    end
    questFails += 1
    questIdx = questIdx % #QUESTS + 1
    if questFails == 3 then
        notify("Nhiem vu", "Chua nhan duoc NV - thu NV khac (can du level)", "warn")
    end
end

-- ====== QUAI ======
local function nearestMob(pos, set)
    set = set or MOBS
    local best, bd
    local folder = Workspace:FindFirstChild("Enemies")
    if not folder then return end
    for _, e in ipairs(folder:GetChildren()) do
        if set[e.Name] then
            local h, r = e:FindFirstChildOfClass("Humanoid"), e:FindFirstChild("HumanoidRootPart")
            if h and r and h.Health > 0 then
                local d = (r.Position - pos).Magnitude
                if not bd or d < bd then best, bd = e, d end
            end
        end
    end
    return best
end

-- dem quai ha (chi de thong ke)
do
    local hooked = setmetatable({}, { __mode = "k" })
    local function hookMob(e)
        if hooked[e] or not (MOBS[e.Name] or CAKE_MOBS[e.Name]) then return end
        hooked[e] = true
        task.spawn(function()
            local h = e:WaitForChild("Humanoid", 5)
            if not h then return end
            h.Died:Connect(function()
                local _, _, r = getChar()
                local er = e:FindFirstChild("HumanoidRootPart")
                if (CFG.Bone or CFG.Cake) and r and er and (er.Position - r.Position).Magnitude < 150 then
                    STAT.kills += 1
                    if CAKE_MOBS[e.Name] then STAT.cakeKills += 1 end
                    touchProgress()
                end
            end)
        end)
    end
    pcall(function()
        local folder = Workspace:WaitForChild("Enemies", 10)
        if folder then
            for _, e in ipairs(folder:GetChildren()) do hookMob(e) end
            keep(folder.ChildAdded:Connect(hookMob))
        end
    end)
end

-- ====== BRING MOB (keo tu tu) ======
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
    if not (alive and (CFG.Bone or CFG.Cake) and CFG.Bring and bringAnchor) then return end
    local folder = Workspace:FindFirstChild("Enemies")
    if not folder then return end
    local set = CFG.Cake and CAKE_MOBS or MOBS
    local step = math.max(CFG.BringSpeed, 1) * dt
    for _, e in ipairs(folder:GetChildren()) do
        if set[e.Name] then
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
Loader.step(46, Net and "Da tim he thong Fast Attack" or "Khong thay Net (dung Activate du phong)", 0.15)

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

-- ====== AN TOAN: mau thap -> bay len cao hoi mau ======
local function retreat()
    bringAnchor = nil
    local _, _, r = getChar()
    if not r then return end
    notify("An toan", "Mau thap - bay len cao de hoi mau", "warn")
    setStatus("Mau thap - dang tru an...")
    local safe = CFrame.new(r.Position + Vector3.new(0, 260, 0))
    flyTo(safe, math.max(CFG.TweenSpeed, 250))
    local t0 = os.clock()
    while farmRun() and os.clock() - t0 < 60 do
        local _, hh, rr = getChar()
        if not rr then return end
        if hh.Health / math.max(hh.MaxHealth, 1) >= 0.8 then break end
        rr.CFrame = safe
        rr.AssemblyLinearVelocity = Vector3.zero
        task.wait(0.1)
    end
    farmAnchor = nil
    touchProgress()
    setStatus("Da hoi mau - tiep tuc farm")
end

-- ====== VONG LAP DANH QUAI (dung chung cho Bone va Katakuri) ======
-- set: bang ten quai can danh | label: trang thai hien thi | shouldBreak: ham tra ve true de thoat som
local function huntLoop(set, label, shouldBreak)
    setStatus(label)
    local t0 = os.clock()
    while farmRun() and os.clock() - t0 < 25 do
        local _, hum, root = getChar()
        if not root or not farmAnchor then break end

        -- an toan
        if CFG.Safe and hum.MaxHealth > 0 and (hum.Health / hum.MaxHealth * 100) <= CFG.SafeHP then
            retreat()
            break
        end

        if shouldBreak and shouldBreak() then break end

        local mob = nearestMob(farmAnchor, set)
        local mr = mob and mob:FindFirstChild("HumanoidRootPart")
        if not mr or (mr.Position - farmAnchor).Magnitude > BRING_RANGE then break end

        -- Bring bat: dung yen tren diem tap trung, quai tu tu bi keo ve.
        -- Bring tat: bay len tren dau con quai gan nhat nhu binh thuong.
        local focus = mr.Position
        if CFG.Bring then focus = farmAnchor; bringAnchor = farmAnchor else bringAnchor = nil end
        boostSim()
        hoverTo(CFrame.new(focus + Vector3.new(0, CFG.Hover, 0)))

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
        touchProgress()
        return
    end

    if CFG.Haki then autoHaki() end
    updateQuest()
    if needQuest() then takeQuest() touchProgress() end   -- xong la di farm luon

    local _, _, r2 = getChar()
    if not r2 then return end

    -- chong ket: lau khong co tien trinh -> dat lai vi tri
    if os.clock() - STAT.last > 120 then
        touchProgress()
        farmAnchor = nil; bringAnchor = nil
        notify("Chong ket", "Lau khong ha quai - dat lai vi tri", "warn")
        flyTo(MOB_SPOT)
        return
    end

    local mob = nearestMob(farmAnchor or r2.Position, MOBS)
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

    local lastChk = 0
    huntLoop(MOBS, "Dang farm Bone...", function()
        -- NV xong -> thoat ra de nhan NV tiep ngay (kiem tra moi 0.4s)
        if CFG.Quest and os.clock() - lastChk > 0.4 then
            lastChk = os.clock()
            if updateQuest() ~= "active" and (os.clock() - lastQuestTry) > questCooldown() then return true end
        end
        return false
    end)
end

-- ====== KATAKURI: CAKE PRINCE / DOUGH KING ======
-- Luong: farm quai Cake Land -> du 500 quai -> bay toi drip_mama -> goi cong -> bay toi boss -> danh
local CAKE_NPC_FALLBACK = Vector3.new(-2151.82, 149.32, -12404.91)   -- drip_mama (du phong)
local CAKE_SPOTS = {   -- diem quai du phong (khi khong doc duoc EnemySpawns)
    Vector3.new(-2321.2, 37, -12216.8),
    Vector3.new(-1418.1, 37, -12255.7),
    Vector3.new(-1980.4, 37, -12983.8),
}
local Cake = { left = nil, text = nil, lastCheck = 0, spawnedAt = 0, lastBossKill = 0,
               summonFails = 0, npcPos = nil }

local function cakeReset()
    Cake.left = nil
    Cake.text = nil
    Cake.lastCheck = 0
    Cake.spawnedAt = 0
    Cake.summonFails = 0
end

-- so quai Cake Land da ha: uu tien so that tu drip_mama, khong doc duoc thi dem theo script
local function cakeDone()
    if Cake.left then return math.clamp(CAKE_NEED - Cake.left, 0, CAKE_NEED), false end
    return math.min(STAT.cakeKills, CAKE_NEED), true
end

local function hasChalice()
    local function scan(container)
        if not container then return false end
        for _, t in ipairs(container:GetChildren()) do
            if t:IsA("Tool") and string.find(string.lower(t.Name), "sweet chalice", 1, true) then
                return true
            end
        end
        return false
    end
    if scan(LP.Character) or scan(LP:FindFirstChild("Backpack")) then return true end
    local ok, inv = invoke("getInventory")
    if ok and type(inv) == "table" then
        for _, it in pairs(inv) do
            if type(it) == "table" and it.Name == "Sweet Chalice" then return true end
        end
    end
    return false
end

local function findCakeBoss()
    local folder = Workspace:FindFirstChild("Enemies")
    if not folder then return end
    for _, e in ipairs(folder:GetChildren()) do
        if CAKE_BOSSES[e.Name] then
            local h = e:FindFirstChildOfClass("Humanoid")
            if h and h.Health > 0 and e:FindFirstChild("HumanoidRootPart") then return e end
        end
    end
end

local function cakeNpcPos()
    if Cake.npcPos then return Cake.npcPos end
    local folder = Workspace:FindFirstChild("NPCs")
    if folder then
        for _, m in ipairs(folder:GetChildren()) do
            if string.find(string.lower(m.Name), "drip", 1, true) then
                local p = dealerPartOf(m)
                if p then
                    Cake.npcPos = p.Position
                    return Cake.npcPos
                end
            end
        end
    end
    return CAKE_NPC_FALLBACK
end

local function isCakeSpawn(name)
    if CAKE_MOBS[name] then return true end
    for n in pairs(CAKE_MOBS) do
        if string.sub(name, 1, #n) == n then return true end
    end
    return false
end

-- danh sach diem quai Cake Land (uu tien EnemySpawns cua game)
local function cakeSpots()
    local list = {}
    pcall(function()
        local wo = Workspace:FindFirstChild("_WorldOrigin")
        local sp = wo and wo:FindFirstChild("EnemySpawns")
        if not sp then return end
        for _, s in ipairs(sp:GetChildren()) do
            if s:IsA("BasePart") and isCakeSpawn(s.Name) then list[#list + 1] = s.Position end
        end
    end)
    if #list == 0 then
        for _, p in ipairs(CAKE_SPOTS) do list[#list + 1] = p end
    end
    return list
end

local function nearestPoint(list, from)
    local best, bd
    for _, p in ipairs(list) do
        local d = (p - from).Magnitude
        if not bd or d < bd then best, bd = p, d end
    end
    return best
end

-- hoi drip_mama con bao nhieu quai. Tra ve true neu da du quai de mo cong.
local function cakeCheck()
    Cake.lastCheck = os.clock()
    local ok, res = invoke("CakePrinceSpawner", true)
    if not ok or type(res) ~= "string" or res == "" then
        Cake.text = nil
        return false
    end
    Cake.text = res
    local low = string.lower(res)
    local ready = (string.find(low, "defeated enough", 1, true) or string.find(low, "portal now", 1, true)
        or string.find(low, "do you want", 1, true))
        and not string.find(low, "not defeated", 1, true) and not string.find(low, "haven't", 1, true)
    if ready then
        Cake.left = 0
        return true
    end
    local a, b = string.match(res, "(%d+)%s*/%s*(%d+)")
    if a and b then
        Cake.left = math.max(tonumber(b) - tonumber(a), 0)
    else
        local n = tonumber(string.match(res, "(%d+)"))
        if n then Cake.left = n end
    end
    return Cake.left == 0
end

-- bay toi drip_mama va goi cong. Tra ve true neu boss xuat hien / da bi dua vao Dimensional Shift.
local function cakeSummon()
    local chalice = hasChalice()
    if CFG.CakeBoss == "Dough King" and not chalice then
        notify("Dough King", "Chua co Sweet Chalice - khong goi duoc Dough King", "error", 7)
        setStatus("Thieu Sweet Chalice")
        setCfg("Cake", false)
        return false
    end
    if CFG.CakeBoss == "Cake Prince" and chalice then
        notify("Cake Prince", "Dang cam Sweet Chalice - se ra Dough King thay vi Cake Prince", "warn", 7)
    end

    setStatus("Bay toi drip_mama...")
    local pos = cakeNpcPos()
    if not flyTo(CFrame.new(pos + Vector3.new(0, 3, 4)), CFG.TweenSpeed, farmRun) then return false end
    task.wait(0.3)

    setStatus("Dang mo cong Dimensional Shift...")
    touchProgress()
    for _ = 1, 4 do
        if not farmRun() then return false end
        invoke("CakePrinceSpawner")
        for _ = 1, 8 do
            task.wait(0.25)
            local _, _, r = getChar()
            if findCakeBoss() or (r and (r.Position - pos).Magnitude > 600) then
                Cake.spawnedAt = os.clock()
                Cake.summonFails = 0
                Cake.left = nil
                STAT.cakeKills = 0
                touchProgress()
                notify("Katakuri", "Da mo cong - cho boss xuat hien...", "success")
                return true
            end
        end
    end
    return false
end

-- bay tung buoc toi boss (tween) va danh den khi chet
local function cakeFight(boss)
    local name = boss.Name
    setStatus("Dang danh " .. name .. "...")
    notify("Katakuri", "Dang danh " .. name, "info")
    local lastHP, maxHP = 1, 1
    local killed = false
    local t0 = os.clock()
    while farmRun() do
        local _, hum, root = getChar()
        if not root then break end
        local bh = boss:FindFirstChildOfClass("Humanoid")
        local br = boss:FindFirstChild("HumanoidRootPart")
        if not boss.Parent or not bh or not br then
            killed = lastHP <= maxHP * 0.05
            break
        end
        lastHP, maxHP = bh.Health, math.max(bh.MaxHealth, 1)
        if bh.Health <= 0 then killed = true break end

        if CFG.Safe and hum.MaxHealth > 0 and (hum.Health / hum.MaxHealth * 100) <= CFG.SafeHP then
            retreat()
        else
            bringAnchor = nil
            hoverTo(CFrame.new(br.Position + Vector3.new(0, CFG.Hover + 6, 0)))
            if CFG.Haki then autoHaki() end
            local tool = equip()
            if tool then pcall(function() tool:Activate() end) end
        end
        touchProgress()
        if os.clock() - t0 > 900 then break end
        task.wait()
    end

    if killed then
        STAT.bossKills += 1
        Cake.lastBossKill = os.clock()
        Cake.spawnedAt = 0
        Cake.left = nil
        Cake.text = nil
        Cake.lastCheck = 0
        STAT.cakeKills = 0
        touchProgress()
        notify("Katakuri", "Da ha " .. name .. "! (tong " .. STAT.bossKills .. ")", "success", 6)
        if not CFG.CakeRepeat then
            setCfg("Cake", false)
        elseif CFG.CakeBoss == "Dough King" and not hasChalice() then
            notify("Dough King", "Het Sweet Chalice - dung farm", "warn", 6)
            setCfg("Cake", false)
        end
    end
end

local function cakeStep()
    local _, _, r = getChar()
    if not r then setStatus("Cho hoi sinh...") return end
    if not isSea3() then setStatus("Hay qua Sea 3 (Third Sea)") return end
    if CFG.Haki then autoHaki() end

    -- co boss -> bay toi danh
    local boss = findCakeBoss()
    if boss then
        farmAnchor = nil; bringAnchor = nil
        cakeFight(boss)
        return
    end

    -- vua mo cong: cho boss xuat hien (dang o xa Cake Land la binh thuong)
    if Cake.spawnedAt > 0 then
        if os.clock() - Cake.spawnedAt < 25 then
            setStatus("Cho boss xuat hien...")
            task.wait(0.3)
            return
        end
        Cake.spawnedAt = 0
        Cake.lastCheck = 0
        notify("Katakuri", "Khong thay boss - quay lai farm quai", "warn")
    end

    -- o xa Cake Land -> mua thuyen / bay toi
    local npc = cakeNpcPos()
    if (r.Position - npc).Magnitude > FAR_DIST then
        farmAnchor = nil; bringAnchor = nil
        if os.clock() - Cake.lastBossKill < 15 then
            setStatus("Cho game dua ve Cake Land...")
            task.wait(0.5)
            return
        end
        if not travelTo(npc, "Cake Land", farmRun) then task.wait(1) end
        touchProgress()
        return
    end

    -- hoi drip_mama con bao nhieu quai -> du thi goi boss
    if os.clock() - Cake.lastCheck > 8 then
        local ready = cakeCheck()
        if not ready and Cake.left == nil and STAT.cakeKills >= CAKE_NEED then ready = true end
        if ready then
            local ok = cakeSummon()
            if not ok and farmRun() then
                Cake.summonFails += 1
                Cake.lastCheck = os.clock() + 20   -- thu lai sau ~28 giay
                if Cake.summonFails == 3 then
                    notify("Katakuri", "Goi cong chua duoc - kiem tra nut 'Kiem tra drip_mama'", "warn", 7)
                end
            end
            return
        end
    end

    -- chong ket: lau khong ha quai -> doi sang khu quai khac
    if os.clock() - STAT.last > 90 then
        touchProgress()
        farmAnchor = nil; bringAnchor = nil
        notify("Chong ket", "Lau khong ha quai - doi khu quai khac", "warn")
        local list = cakeSpots()
        local p = list[math.random(1, #list)]
        flyTo(CFrame.new(p + Vector3.new(0, CFG.Hover + 4, 0)), CFG.TweenSpeed, farmRun)
        return
    end

    -- farm quai Cake Land
    local _, _, r2 = getChar()
    if not r2 then return end
    local mob = nearestMob(farmAnchor or r2.Position, CAKE_MOBS)
    if not mob then
        farmAnchor = nil; bringAnchor = nil
        local spot = nearestPoint(cakeSpots(), r2.Position)
        if spot and (r2.Position - spot).Magnitude > 25 then
            setStatus("Dang bay toi khu quai Cake Land...")
            flyTo(CFrame.new(spot + Vector3.new(0, CFG.Hover + 4, 0)), CFG.TweenSpeed, farmRun)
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

    local lastBossChk = 0
    huntLoop(CAKE_MOBS, "Dang farm quai Cake Land...", function()
        local now = os.clock()
        if now - Cake.lastCheck > 8 then return true end
        if now - lastBossChk > 0.5 then
            lastBossChk = now
            if findCakeBoss() then return true end
        end
        return false
    end)
end

-- ====== ANTI AFK ======
keep(LP.Idled:Connect(function()
    pcall(function() VirtualUser:CaptureController(); VirtualUser:ClickButton2(Vector2.new()) end)
end))

-- ====== AUTO REJOIN ======
task.spawn(function()
    pcall(function()
        local CoreGui = game:GetService("CoreGui")
        local pg = CoreGui:WaitForChild("RobloxPromptGui", 8)
        local ov = pg and pg:WaitForChild("promptOverlay", 8)
        if ov then
            keep(ov.ChildAdded:Connect(function(c)
                if CFG.Rejoin and c.Name == "ErrorPrompt" then
                    notify("Mat ket noi", "Dang vao lai server...", "error")
                    task.wait(2)
                    pcall(function() TeleportService:Teleport(game.PlaceId, LP) end)
                end
            end))
        end
    end)
end)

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

-- ====== HOOK KHI DOI CAI DAT ======
-- Bone va Katakuri khong chay cung luc: bat cai nay thi cai kia tu tat
local switching = false
local function otherOff(key)
    if CFG[key] then
        switching = true
        setCfg(key, false)
        switching = false
    end
end

hooks.Bone = function(v)
    if v then
        otherOff("Cake")
        CFG.LastMode = "Bone"; saveCfg()
        touchProgress()
        setStatus("Bat dau farm...")
        notify("Auto Farm Bone", "Da bat dau farm", "success")
    else
        clearBring(); farmAnchor = nil
        if not switching then
            setStatus("Da tat farm")
            notify("Auto Farm Bone", "Da dung farm", "warn")
        end
    end
    if farmBtnRefresh then farmBtnRefresh() end
end
hooks.Cake = function(v)
    if v then
        otherOff("Bone")
        CFG.LastMode = "Cake"; saveCfg()
        cakeReset()
        touchProgress()
        setStatus("Bat dau farm Katakuri...")
        notify("Auto Farm Katakuri", "Da bat dau farm (" .. tostring(CFG.CakeBoss) .. ")", "success")
        if CFG.CakeBoss == "Dough King" then
            task.spawn(function()
                if CFG.Cake and not hasChalice() then
                    notify("Dough King", "Chua thay Sweet Chalice - van farm quai nhung se dung khi can goi boss", "warn", 7)
                end
            end)
        end
    else
        clearBring(); farmAnchor = nil
        Cake.spawnedAt = 0
        if not switching then
            setStatus("Da tat farm Katakuri")
            notify("Auto Farm Katakuri", "Da dung farm", "warn")
        end
    end
    if farmBtnRefresh then farmBtnRefresh() end
end
hooks.Bring = function(v) if not v then clearBring() end end
hooks.NoRender = function(v)
    pcall(function() RunService:Set3dRenderingEnabled(not v) end)
    notify("Render 3D", v and "Da tat render 3D (tiet kiem GPU)" or "Da bat lai render 3D", "info")
end
hooks.Rejoin = function(v) notify("Auto Rejoin", v and "Da bat" or "Da tat", "info") end
hooks.Safe = function(v) notify("An toan", v and "Da bat - mau thap se bay len cao" or "Da tat", "info") end

local notSea3 = not isSea3()
Loader.step(62, notSea3 and "Canh bao: chua o Sea 3" or "Da xac nhan Sea 3", 0.15)
Loader.step(72, "Tai cai dat...", 0.1)

-- ====== UI : KIEN 94 ======
local orderCounter = 0
local function nextOrder() orderCounter += 1 return orderCounter end

local function fmtTime(s)
    s = math.floor(s)
    return string.format("%02d:%02d:%02d", math.floor(s / 3600), math.floor((s % 3600) / 60), s % 60)
end

local gui, main, uiScale, baseScale, floatBtn, menuOpen
local openMain, closeMain

local function buildUI()
    main = make("Frame", { Name = "Main", AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.48), Size = UDim2.fromOffset(620, 430),
        BackgroundColor3 = WHITE, BorderSizePixel = 0, ClipsDescendants = true, Visible = false }, g)
    corner(main, 14)
    make("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(22, 15, 34), Color3.fromRGB(10, 9, 16)),
        Rotation = 90 }, main)
    local stroke = make("UIStroke", { Color = WHITE, Thickness = 2, Transparency = 0.05,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, main)
    local strokeGrad = make("UIGradient", { Color = GRAD_LOOP }, stroke)

    uiScale = make("UIScale", { Scale = 1 }, main)
    baseScale = 1
    pcall(function()
        local vp = Workspace.CurrentCamera.ViewportSize
        baseScale = math.clamp(math.min(vp.X / 660, vp.Y / 470), 0.55, 1)
    end)
    uiScale.Scale = baseScale

    -- ===== thanh tieu de =====
    local TITLE_GRAD = ColorSequence.new(Color3.fromRGB(112, 16, 50), Color3.fromRGB(46, 16, 80))
    local bar = make("Frame", { Size = UDim2.new(1, 0, 0, 48), BackgroundColor3 = WHITE,
        BorderSizePixel = 0, Active = true }, main)
    corner(bar, 14)
    make("UIGradient", { Color = TITLE_GRAD }, bar)
    local barFill = make("Frame", { Position = UDim2.fromOffset(0, 30), Size = UDim2.new(1, 0, 0, 18),
        BackgroundColor3 = WHITE, BorderSizePixel = 0 }, bar)
    make("UIGradient", { Color = TITLE_GRAD }, barFill)

    local logo = make("Frame", { Position = UDim2.fromOffset(12, 10), Size = UDim2.fromOffset(28, 28),
        BackgroundColor3 = WHITE, BorderSizePixel = 0 }, bar)
    corner(logo, 8)
    local logoGrad = make("UIGradient", { Color = GRAD, Rotation = 45 }, logo)
    local logoScale = make("UIScale", { Scale = 1 }, logo)
    make("TextLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = "K",
        TextColor3 = WHITE, Font = Enum.Font.GothamBlack, TextSize = 18 }, logo)

    local title = make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(50, 6),
        Size = UDim2.new(1, -170, 0, 22), Text = "KIÊN 94", TextColor3 = WHITE,
        Font = Enum.Font.GothamBlack, TextSize = 20, TextXAlignment = Enum.TextXAlignment.Left }, bar)
    local titleGrad = make("UIGradient", { Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
        ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 150, 185)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 255, 255)) }) }, title)
    make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(50, 28),
        Size = UDim2.new(1, -170, 0, 14), Text = "Bone + Katakuri Farm v5  |  Blox Fruits - Sea 3",
        TextColor3 = Color3.fromRGB(255, 175, 190), Font = Enum.Font.GothamMedium, TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left }, bar)

    local function barBtn(txt, xOff, col)
        local b = make("TextButton", { Size = UDim2.fromOffset(28, 26), Position = UDim2.new(1, xOff, 0.5, -13),
            BackgroundColor3 = col, Text = txt, TextColor3 = TXT, Font = Enum.Font.GothamBold,
            TextSize = 16, AutoButtonColor = false }, bar)
        corner(b, 7)
        local sc = make("UIScale", { Scale = 1 }, b)
        b.MouseEnter:Connect(function() tween(sc, 0.12, { Scale = 1.1 }) end)
        b.MouseLeave:Connect(function() tween(sc, 0.12, { Scale = 1 }) end)
        return b
    end
    local btnMin   = barBtn("-", -68, Color3.fromRGB(70, 40, 96))
    local btnClose = barBtn("X", -36, Color3.fromRGB(160, 22, 50))

    -- the trang thai che do (goc tren) - cham xanh nhap nhay khi dang farm
    local pillBox = make("Frame", { Position = UDim2.new(1, -196, 0.5, -11), Size = UDim2.fromOffset(116, 22),
        BackgroundColor3 = Color3.fromRGB(20, 14, 32), BorderSizePixel = 0 }, bar)
    corner(pillBox, 11)
    make("UIStroke", { Color = LINE, Thickness = 1, Transparency = 0.2,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, pillBox)
    local pillDot = make("Frame", { Position = UDim2.fromOffset(9, 7), Size = UDim2.fromOffset(8, 8),
        BackgroundColor3 = OFF, BorderSizePixel = 0 }, pillBox)
    corner(pillDot, 4)
    local pillTxt = make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(24, 0),
        Size = UDim2.new(1, -30, 1, 0), Text = "NGHI", TextColor3 = SUB, Font = Enum.Font.GothamBold,
        TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left }, pillBox)

    -- ===== thanh ben + noi dung + chan trang =====
    local side = make("Frame", { Position = UDim2.fromOffset(0, 48), Size = UDim2.new(0, 140, 1, -76),
        BackgroundColor3 = PANEL, BorderSizePixel = 0 }, main)
    make("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0),
        Size = UDim2.new(0, 1, 1, 0), BackgroundColor3 = LINE, BorderSizePixel = 0 }, side)
    make("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1),
        Position = UDim2.new(0, 0, 1, -6), Size = UDim2.new(1, 0, 0, 14), Text = "KIEN 94  -  v5",
        TextColor3 = SUB, Font = Enum.Font.GothamMedium, TextSize = 10 }, side)
    local tabHL = make("Frame", { Position = UDim2.fromOffset(8, 10), Size = UDim2.new(1, -16, 0, 38),
        BackgroundColor3 = WHITE, BorderSizePixel = 0 }, side)
    corner(tabHL, 10)
    make("UIGradient", { Color = GRAD, Rotation = 20 }, tabHL)

    local content = make("Frame", { Position = UDim2.fromOffset(140, 48), Size = UDim2.new(1, -140, 1, -76),
        BackgroundTransparency = 1, ClipsDescendants = true }, main)

    local foot = make("Frame", { Position = UDim2.new(0, 0, 1, -28), Size = UDim2.new(1, 0, 0, 28),
        BackgroundColor3 = PANEL, BorderSizePixel = 0 }, main)
    corner(foot, 14)
    make("Frame", { Size = UDim2.new(1, 0, 0, 16), BackgroundColor3 = PANEL, BorderSizePixel = 0 }, foot)
    make("Frame", { Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = LINE, BorderSizePixel = 0 }, foot)
    statusLabel = make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 0),
        Size = UDim2.new(1, -230, 1, 0), Text = "San sang", TextColor3 = SUB, Font = Enum.Font.Gotham,
        TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, foot)
    fpsLabel = make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.new(1, -222, 0, 0),
        Size = UDim2.new(0, 70, 1, 0), Text = "FPS --", TextColor3 = CYAN, Font = Enum.Font.GothamBold,
        TextSize = 12, TextXAlignment = Enum.TextXAlignment.Right }, foot)
    bonesLabel = make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.new(1, -144, 0, 0),
        Size = UDim2.new(0, 132, 1, 0), Text = "Bones: --", TextColor3 = GOLD,
        Font = Enum.Font.GothamBold, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Right }, foot)

    -- ===== tab =====
    local pages, tabBtns, tabIdx, chips = {}, {}, {}, {}
    local tabCount, currentTab = 0, nil
    local selectTab
    local function newPage(name, glyph)
        tabCount += 1
        tabIdx[name] = tabCount
        local p = make("ScrollingFrame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
            BorderSizePixel = 0, ScrollBarThickness = 3, ScrollBarImageColor3 = ACCENT,
            CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Visible = false }, content)
        make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, p)
        make("UIPadding", { PaddingTop = UDim.new(0, 10), PaddingLeft = UDim.new(0, 10),
            PaddingRight = UDim.new(0, 12), PaddingBottom = UDim.new(0, 10) }, p)
        pages[name] = p
        local y = 10 + (tabCount - 1) * 42
        local b = make("TextButton", { Position = UDim2.fromOffset(8, y),
            Size = UDim2.new(1, -16, 0, 38), BackgroundTransparency = 1, Text = name, TextColor3 = SUB,
            Font = Enum.Font.GothamSemibold, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
            AutoButtonColor = false, ZIndex = 2 }, side)
        make("UIPadding", { PaddingLeft = UDim.new(0, 38) }, b)
        tabBtns[name] = b
        local chip = make("Frame", { Position = UDim2.fromOffset(16, y + 8), Size = UDim2.fromOffset(22, 22),
            BackgroundColor3 = ROWHOV, BorderSizePixel = 0, ZIndex = 3 }, side)
        corner(chip, 7)
        local chipLbl = make("TextLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
            Text = glyph or "?", TextColor3 = SUB, Font = Enum.Font.GothamBlack, TextSize = 12, ZIndex = 4 }, chip)
        chips[name] = { frame = chip, lbl = chipLbl }
        b.MouseEnter:Connect(function() if currentTab ~= name then tween(b, 0.12, { TextColor3 = TXT }) end end)
        b.MouseLeave:Connect(function() if currentTab ~= name then tween(b, 0.12, { TextColor3 = SUB }) end end)
        b.MouseButton1Click:Connect(function() selectTab(name) end)
        return p
    end
    selectTab = function(name, instant)
        if currentTab == name then return end
        currentTab = name
        for n, p in pairs(pages) do
            if n == name then
                p.Visible = true
                if instant then
                    p.Position = UDim2.new()
                else
                    p.Position = UDim2.fromOffset(22, 0)
                    tween(p, 0.25, { Position = UDim2.new() })
                end
            else
                p.Visible = false
            end
        end
        for n, b in pairs(tabBtns) do
            tween(b, 0.15, { TextColor3 = (n == name) and WHITE or SUB })
        end
        for n, ch in pairs(chips) do
            local on = (n == name)
            tween(ch.frame, 0.15, { BackgroundColor3 = on and WHITE or ROWHOV, BackgroundTransparency = on and 0.8 or 0 })
            tween(ch.lbl, 0.15, { TextColor3 = on and WHITE or SUB })
        end
        local y = 10 + (tabIdx[name] - 1) * 42
        if instant then
            tabHL.Position = UDim2.fromOffset(8, y)
        else
            tween(tabHL, 0.28, { Position = UDim2.fromOffset(8, y) }, Enum.EasingStyle.Back)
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
    local function addToggle(page, text, desc, key)
        local row = rowFrame(page, 46)
        local accentBar = make("Frame", { Size = UDim2.new(0, 3, 0.6, 0), Position = UDim2.new(0, 0, 0.2, 0),
            BackgroundColor3 = ACCENT, BackgroundTransparency = 1, BorderSizePixel = 0 }, row)
        corner(accentBar, 2)
        make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 6),
            Size = UDim2.new(1, -80, 0, 18), Text = text, TextColor3 = TXT, Font = Enum.Font.GothamSemibold,
            TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left }, row)
        make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 25),
            Size = UDim2.new(1, -80, 0, 16), Text = desc, TextColor3 = SUB, Font = Enum.Font.Gotham,
            TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, row)
        local pill = make("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0),
            Size = UDim2.fromOffset(44, 24), BackgroundColor3 = OFF, BorderSizePixel = 0 }, row)
        corner(pill, 12)
        local pstroke = make("UIStroke", { Color = ACCENT, Thickness = 1.5, Transparency = 1 }, pill)
        local knob = make("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 3, 0.5, 0),
            Size = UDim2.fromOffset(18, 18), BackgroundColor3 = WHITE, BorderSizePixel = 0 }, pill)
        corner(knob, 9)
        local hit = make("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "",
            ZIndex = 5 }, row)
        local function refresh(anim)
            local on = CFG[key] and true or false
            local pc = on and ACCENT or OFF
            local kp = on and UDim2.new(0, 23, 0.5, 0) or UDim2.new(0, 3, 0.5, 0)
            local st = on and 0.35 or 1
            local ab = on and 0 or 1
            if anim then
                tween(pill, 0.18, { BackgroundColor3 = pc })
                tween(knob, 0.22, { Position = kp }, Enum.EasingStyle.Back)
                tween(pstroke, 0.18, { Transparency = st })
                tween(accentBar, 0.18, { BackgroundTransparency = ab })
            else
                pill.BackgroundColor3 = pc; knob.Position = kp
                pstroke.Transparency = st; accentBar.BackgroundTransparency = ab
            end
        end
        refresh(false)
        syncs[key] = refresh
        hit.MouseButton1Click:Connect(function() setCfg(key, not CFG[key]) end)
    end
    local function addChoice(page, text, key, options)
        local row = rowFrame(page, 42)
        make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 0),
            Size = UDim2.new(1, -150, 1, 0), Text = text, TextColor3 = TXT, Font = Enum.Font.GothamSemibold,
            TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left }, row)
        local btn = make("TextButton", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0),
            Size = UDim2.fromOffset(122, 28), BackgroundColor3 = Color3.fromRGB(100, 24, 52), Text = CFG[key],
            TextColor3 = TXT, Font = Enum.Font.GothamBold, TextSize = 12, AutoButtonColor = true }, row)
        corner(btn, 8)
        syncs[key] = function() btn.Text = CFG[key] end
        btn.MouseButton1Click:Connect(function()
            local idx = table.find(options, CFG[key]) or 0
            setCfg(key, options[idx % #options + 1])
        end)
    end
    local function addSlider(page, text, key, min, max, suffix)
        suffix = suffix or ""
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
            valLbl.Text = tostring(CFG[key]) .. suffix
        end
        local function setFromX(x)
            local a = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
            setCfg(key, math.floor(min + (max - min) * a + 0.5))
        end
        refresh()
        syncs[key] = refresh
        local dragging = false
        local hit = make("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "",
            ZIndex = 5 }, row)
        hit.InputBegan:Connect(function(i)
            if isPress(i) then
                dragging = true; setFromX(i.Position.X)
                tween(knob, 0.1, { Size = UDim2.fromOffset(18, 18) })
            end
        end)
        keep(UIS.InputChanged:Connect(function(i)
            if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement
                or i.UserInputType == Enum.UserInputType.Touch) then
                setFromX(i.Position.X)
            end
        end))
        keep(UIS.InputEnded:Connect(function(i)
            if isPress(i) and dragging then
                dragging = false
                tween(knob, 0.1, { Size = UDim2.fromOffset(14, 14) })
            end
        end))
    end
    local function addButton(page, text, cb, grad)
        local b = make("TextButton", { Size = UDim2.new(1, 0, 0, 38), BackgroundColor3 = WHITE,
            Text = text, TextColor3 = TXT, Font = Enum.Font.GothamBold, TextSize = 13, AutoButtonColor = false,
            LayoutOrder = nextOrder() }, page)
        corner(b, 9)
        make("UIGradient", { Color = grad or ColorSequence.new(Color3.fromRGB(150, 24, 60),
            Color3.fromRGB(86, 34, 140)) }, b)
        local sc = make("UIScale", { Scale = 1 }, b)
        b.MouseEnter:Connect(function() tween(sc, 0.12, { Scale = 1.015 }) end)
        b.MouseLeave:Connect(function() tween(sc, 0.12, { Scale = 1 }) end)
        b.MouseButton1Down:Connect(function() tween(sc, 0.08, { Scale = 0.97 }) end)
        b.MouseButton1Up:Connect(function() tween(sc, 0.1, { Scale = 1.015 }) end)
        b.MouseButton1Click:Connect(function() pcall(cb) end)
        return b
    end
    local statN = 0
    local function statCard(parent, label, color)
        statN += 1
        local c = make("Frame", { BackgroundColor3 = ROW, BorderSizePixel = 0, LayoutOrder = statN }, parent)
        corner(c, 9)
        make("UIStroke", { Color = LINE, Thickness = 1, Transparency = 0.45,
            ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, c)
        make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 6),
            Size = UDim2.new(1, -20, 0, 14), Text = label, TextColor3 = SUB, Font = Enum.Font.GothamBold,
            TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left }, c)
        local v = make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 22),
            Size = UDim2.new(1, -20, 0, 26), Text = "--", TextColor3 = color, Font = Enum.Font.GothamBlack,
            TextSize = 18, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left }, c)
        make("UITextSizeConstraint", { MaxTextSize = 18, MinTextSize = 9 }, v)
        return v
    end

    -- the che do (Bone / Katakuri) tren trang Tong quan
    local modeCards = {}
    local function modeCard(parent, key, order, title, sub, accentCol)
        local c = make("Frame", { BackgroundColor3 = ROW, BorderSizePixel = 0, LayoutOrder = order }, parent)
        corner(c, 11)
        local cs = make("UIStroke", { Color = LINE, Thickness = 1.2, Transparency = 0.3,
            ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, c)
        local top = make("Frame", { Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -24, 0, 3),
            BackgroundColor3 = WHITE, BorderSizePixel = 0 }, c)
        corner(top, 2)
        make("UIGradient", { Color = ColorSequence.new(accentCol, ACCENT2) }, top)
        make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 11),
            Size = UDim2.new(1, -96, 0, 18), Text = title, TextColor3 = TXT, Font = Enum.Font.GothamBlack,
            TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, c)
        make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 30),
            Size = UDim2.new(1, -24, 0, 14), Text = sub, TextColor3 = SUB, Font = Enum.Font.Gotham,
            TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, c)
        local live = make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 47),
            Size = UDim2.new(1, -24, 0, 16), Text = "--", TextColor3 = accentCol, Font = Enum.Font.GothamBold,
            TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, c)
        local badge = make("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 11),
            Size = UDim2.fromOffset(72, 18), BackgroundColor3 = OFF, BorderSizePixel = 0 }, c)
        corner(badge, 9)
        local badgeTxt = make("TextLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
            Text = "NGHI", TextColor3 = SUB, Font = Enum.Font.GothamBold, TextSize = 10 }, badge)
        local btn = make("TextButton", { Position = UDim2.new(0, 10, 1, -38), Size = UDim2.new(1, -20, 0, 28),
            BackgroundColor3 = WHITE, Text = "BAT DAU", TextColor3 = WHITE, Font = Enum.Font.GothamBlack,
            TextSize = 13, AutoButtonColor = false }, c)
        corner(btn, 8)
        local grad = make("UIGradient", { Color = GRAD }, btn)
        local sc = make("UIScale", { Scale = 1 }, btn)
        btn.MouseEnter:Connect(function() tween(sc, 0.12, { Scale = 1.02 }) end)
        btn.MouseLeave:Connect(function() tween(sc, 0.12, { Scale = 1 }) end)
        btn.MouseButton1Down:Connect(function() tween(sc, 0.08, { Scale = 0.97 }) end)
        btn.MouseButton1Up:Connect(function() tween(sc, 0.1, { Scale = 1.02 }) end)
        btn.MouseButton1Click:Connect(function() setCfg(key, not CFG[key]) end)
        modeCards[key] = { btn = btn, grad = grad, badge = badge, badgeTxt = badgeTxt, stroke = cs, live = live }
        return c
    end

    farmBtnRefresh = function()
        for key, m in pairs(modeCards) do
            local on = CFG[key] and true or false
            m.btn.Text = on and "DUNG FARM" or "BAT DAU"
            m.grad.Color = on and GRAD_GREEN or GRAD
            m.badgeTxt.Text = on and "DANG CHAY" or "NGHI"
            m.badgeTxt.TextColor3 = on and Color3.fromRGB(8, 30, 20) or SUB
            tween(m.badge, 0.2, { BackgroundColor3 = on and GREEN or OFF })
            tween(m.stroke, 0.2, { Color = on and GREEN or LINE })
        end
        if pillTxt then
            local on = CFG.Bone or CFG.Cake
            pillTxt.Text = CFG.Bone and "BONE" or (CFG.Cake and "KATAKURI" or "NGHI")
            pillTxt.TextColor3 = on and GREEN or SUB
            tween(pillDot, 0.2, { BackgroundColor3 = on and GREEN or OFF })
        end
    end

    local cakeFill, cakeCount, cakeHint

    -- ===== trang Tong quan =====
    local pHome = newPage("Tong quan", "T")
    header(pHome, "Che do farm")
    local cardGrid = make("Frame", { Size = UDim2.new(1, 0, 0, 106), BackgroundTransparency = 1,
        LayoutOrder = nextOrder() }, pHome)
    make("UIGridLayout", { CellSize = UDim2.new(0.5, -4, 1, 0), CellPadding = UDim2.fromOffset(8, 0),
        SortOrder = Enum.SortOrder.LayoutOrder }, cardGrid)
    modeCard(cardGrid, "Bone", 1, "AUTO FARM BONE", "Haunted Castle - lay Bone", GOLD)
    modeCard(cardGrid, "Cake", 2, "AUTO FARM KATAKURI", "Cake Land - Cake Prince / Dough King", CYAN)
    farmBtnRefresh()

    header(pHome, "Thong ke phien nay")
    local grid = make("Frame", { Size = UDim2.new(1, 0, 0, 114), BackgroundTransparency = 1,
        LayoutOrder = nextOrder() }, pHome)
    make("UIGridLayout", { CellSize = UDim2.new(0.25, -6, 0, 54), CellPadding = UDim2.fromOffset(8, 6),
        SortOrder = Enum.SortOrder.LayoutOrder }, grid)
    local cBones = statCard(grid, "BONES", GOLD)
    local cGain  = statCard(grid, "KIEM DUOC", GREEN)
    local cRate  = statCard(grid, "BONES / GIO", CYAN)
    local cQuest = statCard(grid, "NV XONG", ACCENT2)
    local cKill  = statCard(grid, "QUAI DA HA", ACCENT)
    local cBoss  = statCard(grid, "BOSS DA HA", GOLD)
    local cCake  = statCard(grid, "QUAI CAKE", CYAN)
    local cTime  = statCard(grid, "THOI GIAN", WHITE)

    header(pHome, "Trang thai")
    local stRow = rowFrame(pHome, 44)
    dashStatus = make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 0),
        Size = UDim2.new(1, -24, 1, 0), Text = "San sang", TextColor3 = TXT, Font = Enum.Font.GothamMedium,
        TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true }, stRow)

    refreshStats = function()
        cBones.Text = STAT.bonesNow and tostring(STAT.bonesNow) or "--"
        cGain.Text = "+" .. tostring(STAT.bonesGain)
        if STAT.farmSecs >= 30 then
            cRate.Text = tostring(math.floor(STAT.bonesGain / STAT.farmSecs * 3600))
        else
            cRate.Text = "--"
        end
        cQuest.Text = tostring(STAT.quests)
        cKill.Text = tostring(STAT.kills)
        cBoss.Text = tostring(STAT.bossKills)
        local done, est = cakeDone()
        local doneTxt = (est and "~" or "") .. tostring(done)
        cCake.Text = doneTxt .. "/" .. tostring(CAKE_NEED)
        cTime.Text = fmtTime(STAT.farmSecs + STAT.cakeSecs)

        modeCards.Bone.live.Text = string.format("Bones +%d  |  NV xong %d", STAT.bonesGain, STAT.quests)
        modeCards.Cake.live.Text = string.format("Quai %s/%d  |  Boss %d", doneTxt, CAKE_NEED, STAT.bossKills)

        if cakeFill then
            tween(cakeFill, 0.4, { Size = UDim2.new(math.clamp(done / CAKE_NEED, 0, 1), 0, 1, 0) })
            cakeCount.Text = doneTxt .. " / " .. tostring(CAKE_NEED)
            if Cake.left == 0 then
                cakeHint.Text = "Du quai - san sang goi " .. tostring(CFG.CakeBoss)
            elseif Cake.left then
                cakeHint.Text = "Con " .. tostring(Cake.left) .. " quai nua de mo cong"
            else
                cakeHint.Text = "Dang dem theo quai script ha (bam 'Kiem tra drip_mama' de lay so that)"
            end
        end
    end

    -- ===== trang Bone =====
    local pBone = newPage("Bone", "B")
    header(pBone, "Auto Farm Bone")
    addToggle(pBone, "Auto Farm Bone", "Haunted Castle - danh quai lay Bone", "Bone")
    addToggle(pBone, "Auto Quest", "Xong NV tu nhan NV tiep de farm", "Quest")
    addToggle(pBone, "Auto Random Bone", "Tu doi Bone lay trai / do (khi du 50 Bone)", "RandomBone")
    header(pBone, "Thong tin")
    note(pBone, "Quai: Reborn Skeleton, Living Zombie, Demonic Soul, Posessed Mummy (Haunted Castle, Sea 3).\nNeu dang o xa dao, script tu mua thuyen va lai toi.", 48)

    -- ===== trang Katakuri =====
    local pCake = newPage("Katakuri", "K")
    header(pCake, "Cake Prince / Dough King")
    local prog = rowFrame(pCake, 72)
    make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 8),
        Size = UDim2.new(1, -120, 0, 18), Text = "Quai Cake Land da ha", TextColor3 = TXT,
        Font = Enum.Font.GothamSemibold, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left }, prog)
    cakeCount = make("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, -12, 0, 8), Size = UDim2.fromOffset(100, 18), Text = "--", TextColor3 = CYAN,
        Font = Enum.Font.GothamBlack, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Right }, prog)
    local ptrack = make("Frame", { Position = UDim2.new(0, 12, 0, 34), Size = UDim2.new(1, -24, 0, 8),
        BackgroundColor3 = OFF, BorderSizePixel = 0 }, prog)
    corner(ptrack, 4)
    cakeFill = make("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = WHITE, BorderSizePixel = 0 }, ptrack)
    corner(cakeFill, 4)
    make("UIGradient", { Color = ColorSequence.new(CYAN, ACCENT2) }, cakeFill)
    cakeHint = make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 48),
        Size = UDim2.new(1, -24, 0, 18), Text = "--", TextColor3 = SUB, Font = Enum.Font.Gotham,
        TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, prog)

    addToggle(pCake, "Auto Farm Katakuri", "Farm 500 quai -> goi boss -> bay toi danh", "Cake")
    addChoice(pCake, "Boss muc tieu", "CakeBoss", { "Cake Prince", "Dough King" })
    addToggle(pCake, "Lap lai", "Ha boss xong tu farm vong moi (tat = dung lai)", "CakeRepeat")
    header(pCake, "Cong cu")
    addButton(pCake, "Kiem tra drip_mama (con bao nhieu quai)", function()
        task.spawn(function()
            local ready = cakeCheck()
            local txt = Cake.text and tostring(Cake.text) or "Khong doc duoc - hay den gan drip_mama roi thu lai"
            if #txt > 70 then txt = string.sub(txt, 1, 70) .. "..." end
            notify("drip_mama", txt, ready and "success" or "info", 6)
        end)
    end, ColorSequence.new(Color3.fromRGB(30, 130, 190), Color3.fromRGB(86, 60, 170)))
    addButton(pCake, "Bay toi drip_mama (Cake Land)", function() if travelCakeNow then travelCakeNow() end end)
    note(pCake, "Dough King can Sweet Chalice trong tui do. Cake Prince thi KHONG duoc cam Sweet Chalice (se ra Dough King). Bat Katakuri se tu tat Bone va nguoc lai.", 62)

    -- ===== trang Chien dau =====
    local pCombat = newPage("Chien dau", "C")
    header(pCombat, "Vu khi")
    addChoice(pCombat, "Vu khi", "Weapon", { "Melee", "Sword" })
    addToggle(pCombat, "Auto Haki", "Tu bat Buso Haki", "Haki")
    header(pCombat, "Danh quai")
    addToggle(pCombat, "Fast Attack", "Danh nhanh nhieu quai (Melee / Sword)", "Fast")
    addToggle(pCombat, "Bring Mob", "Keo quai tu tu ve cho minh de danh gop", "Bring")
    addSlider(pCombat, "Toc do danh (lan/giay)", "AttackRate", 5, 60)
    addSlider(pCombat, "Toc do keo quai (stud/giay)", "BringSpeed", 20, 250)
    addSlider(pCombat, "Do cao khi farm", "Hover", 8, 40, " st")

    -- ===== trang Di chuyen =====
    local pMove = newPage("Di chuyen", "D")
    header(pMove, "Thuyen")
    addToggle(pMove, "Lai thuyen", "Mua thuyen o NPC gan nhat, lai toi dao", "Boat")
    addSlider(pMove, "Toc do thuyen", "BoatSpeed", 100, 350)
    header(pMove, "Nhan vat")
    addSlider(pMove, "Toc do bay", "TweenSpeed", 50, 350)
    addButton(pMove, "Lai thuyen toi Haunted Castle ngay", function() if travelBoatNow then travelBoatNow() end end)
    addButton(pMove, "Bay toi khu quai (Haunted Castle)", function() if travelFlyNow then travelFlyNow() end end)
    addButton(pMove, "Di toi Cake Land (drip_mama)", function() if travelCakeNow then travelCakeNow() end end,
        ColorSequence.new(Color3.fromRGB(30, 130, 190), Color3.fromRGB(86, 60, 170)))
    note(pMove, "Neu bi giat nguoc thi giam toc do xuong (thuyen ~300, nguoi ~200). Phai tat Auto Farm truoc khi dung cac nut tren.", 48)

    -- ===== trang He thong =====
    local pSafe = newPage("He thong", "H")
    header(pSafe, "Bao ve nhan vat")
    addToggle(pSafe, "An toan (mau thap)", "Mau thap -> bay len cao hoi mau", "Safe")
    addSlider(pSafe, "Nguong mau tru an", "SafeHP", 10, 70, "%")
    header(pSafe, "Treo may")
    addToggle(pSafe, "Auto Rejoin", "Bi kick / mat ket noi -> vao lai server", "Rejoin")
    addToggle(pSafe, "Auto Start", "Tu bat lai che do farm gan nhat khi script chay xong", "AutoStart")
    addToggle(pSafe, "Tat render 3D", "Man hinh den, tiet kiem GPU khi treo", "NoRender")
    addToggle(pSafe, "Giam Lag", "Tat hieu ung, do hoa nhe", "Lag")
    note(pSafe, "Auto Rejoin chi vao lai server. De script tu chay lai, hay dat file nay vao thu muc autoexec cua executor, roi bat Auto Start.", 48)

    -- ===== trang Cai dat =====
    local pSet = newPage("Cai dat", "S")
    header(pSet, "Giao dien")
    addToggle(pSet, "Thong bao", "Hien thong bao truot goc tren ben phai", "Notify")
    addButton(pSet, "Thu thong bao", function()
        local was = CFG.Notify
        CFG.Notify = true
        notify("Thong tin", "Day la thong bao thu nghiem", "info", 3)
        task.delay(0.25, function() notify("Thanh cong", "Moi thu hoat dong tot", "success", 3) end)
        task.delay(0.5, function() notify("Canh bao", "Vi du canh bao", "warn", 3) end)
        task.delay(0.75, function() notify("Loi", "Vi du thong bao loi", "error", 3) end)
        task.delay(4, function() CFG.Notify = was end)
    end)
    header(pSet, "Du lieu")
    addButton(pSet, "Dat lai thong ke", function()
        STAT.kills, STAT.quests, STAT.rolls, STAT.bonesGain, STAT.farmSecs, STAT.milestone = 0, 0, 0, 0, 0, 0
        STAT.cakeKills, STAT.bossKills, STAT.cakeSecs = 0, 0, 0
        notify("Thong ke", "Da dat lai thong ke", "info")
    end)
    addButton(pSet, "Tat script", function() if stopAll then stopAll() end end,
        ColorSequence.new(Color3.fromRGB(190, 30, 50), Color3.fromRGB(110, 20, 60)))
    note(pSet, "RightShift: an / hien menu.  Anti AFK luon bat.  Cai dat duoc luu tu dong (neu executor ho tro writefile).  KIEN 94", 48)

    selectTab("Tong quan", true)

    -- ===== thu nho / dong =====
    floatBtn = make("TextButton", { Name = "Float", Size = UDim2.fromOffset(48, 48),
        Position = UDim2.new(0, 16, 0.5, -24), BackgroundColor3 = WHITE, Text = "K94", TextColor3 = WHITE,
        Font = Enum.Font.GothamBlack, TextSize = 15, Visible = false, AutoButtonColor = false, ZIndex = 2 }, g)
    corner(floatBtn, 24)
    local floatGrad = make("UIGradient", { Color = GRAD, Rotation = 45 }, floatBtn)
    local fstroke = make("UIStroke", { Color = WHITE, Thickness = 2, Transparency = 0.2 }, floatBtn)
    local fsGrad = make("UIGradient", { Color = GRAD_LOOP }, fstroke)
    local floatScale = make("UIScale", { Scale = 1 }, floatBtn)

    menuOpen = false
    openMain = function()
        menuOpen = true
        floatBtn.Visible = false
        main.Visible = true
        uiScale.Scale = baseScale * 0.75
        tween(uiScale, 0.4, { Scale = baseScale }, Enum.EasingStyle.Back)
    end
    closeMain = function()
        menuOpen = false
        tween(uiScale, 0.2, { Scale = baseScale * 0.8 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
        task.delay(0.2, function()
            if not menuOpen and main and main.Parent then
                main.Visible = false
                floatBtn.Visible = true
                floatScale.Scale = 0.5
                tween(floatScale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
            end
        end)
    end
    btnMin.MouseButton1Click:Connect(function() closeMain() end)
    floatBtn.MouseButton1Click:Connect(function() openMain() end)
    btnClose.MouseButton1Click:Connect(function() if stopAll then stopAll() end end)
    keep(UIS.InputBegan:Connect(function(i, gp)
        if not gp and i.KeyCode == Enum.KeyCode.RightShift then
            if menuOpen then closeMain() else openMain() end
        end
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

    -- ===== hieu ung nen (1 vong lap duy nhat) =====
    local fpsN, fpsT = 0, os.clock()
    keep(RunService.RenderStepped:Connect(function()
        local t = os.clock()
        strokeGrad.Rotation = (t * 90) % 360
        fsGrad.Rotation = (t * 120) % 360
        logoGrad.Rotation = 45 + (t * 60) % 360
        titleGrad.Offset = Vector2.new(math.sin(t * 1.6) * 0.8, 0)
        logoScale.Scale = 1 + 0.05 * math.sin(t * 3)
        local running = CFG.Bone or CFG.Cake
        pillDot.BackgroundTransparency = running and (0.1 + 0.4 * (0.5 + 0.5 * math.sin(t * 5))) or 0
        fpsN += 1
        if t - fpsT >= 1 then
            if fpsLabel then fpsLabel.Text = "FPS " .. fpsN end
            fpsN = 0; fpsT = t
        end
    end))
end

Loader.step(82, "Dung giao dien...", 0.1)
local okUI, errUI = pcall(buildUI)
if not okUI then
    warn("[KIEN 94] Loi dung giao dien: " .. tostring(errUI))
    notify("Loi giao dien", tostring(errUI), "error", 8)
end

-- ====== NUT DI CHUYEN THU CONG ======
local function runTravel(label, fn)
    if CFG.Bone or CFG.Cake then
        setStatus("Hay tat Auto Farm truoc")
        notify("Di chuyen", "Hay tat Auto Farm truoc", "warn")
        return
    end
    if travelBusy then return end
    if not isSea3() then
        setStatus("Hay qua Sea 3 (Third Sea)")
        notify("Di chuyen", "Hay qua Sea 3 (Third Sea)", "warn")
        return
    end
    travelBusy = true
    task.spawn(function()
        local run = function() return alive and travelBusy end
        local ok, err = pcall(fn, run)
        if not ok then
            setStatus("Loi: " .. tostring(err))
            notify("Loi di chuyen", tostring(err), "error")
        end
        travelBusy = false
    end)
end
travelBoatNow = function()
    runTravel("thuyen", function(run)
        if travelToCastle(run) then
            flyTo(QUEST_NPC + Vector3.new(0, 4, 3), CFG.TweenSpeed, run)
            setStatus("Da toi Haunted Castle")
            notify("Di chuyen", "Da toi Haunted Castle", "success")
        end
    end)
end
travelFlyNow = function()
    runTravel("bay", function(run)
        setStatus("Dang bay toi khu quai...")
        if flyTo(MOB_SPOT, CFG.TweenSpeed, run) then
            setStatus("Da toi khu quai")
            notify("Di chuyen", "Da toi khu quai", "success")
        end
    end)
end

travelCakeNow = function()
    runTravel("cake", function(run)
        local pos = cakeNpcPos()
        setStatus("Dang di toi Cake Land...")
        travelTo(pos, "Cake Land", run)
        if run() then
            if flyTo(CFrame.new(pos + Vector3.new(0, 3, 4)), CFG.TweenSpeed, run) then
                setStatus("Da toi drip_mama")
                notify("Di chuyen", "Da toi drip_mama (Cake Land)", "success")
            end
        end
    end)
end

-- ====== CAC VONG LAP NEN ======
-- 1 vong lap duy nhat: Bone hoac Katakuri (runMode cho flyTo / retreat biet dang chay che do nao)
task.spawn(function()
    while alive do
        task.wait(0.1)
        local step, label
        if CFG.Bone then
            runMode = "Bone"; step = farmStep; label = "farm Bone"
        elseif CFG.Cake then
            runMode = "Cake"; step = cakeStep; label = "farm Katakuri"
        end
        if step then
            local ok, err = pcall(step)
            if not ok then
                setStatus("Loi: " .. tostring(err))
                notify("Loi " .. label, tostring(err), "error")
                task.wait(0.5)
            end
        end
    end
end)

-- fast attack: toc do theo thanh truot "Toc do danh"
task.spawn(function()
    while alive do
        if CFG.Fast and (CFG.Bone or CFG.Cake) then pcall(fastAttackOnce) end
        task.wait(1 / math.max(CFG.AttackRate, 1))
    end
end)

task.spawn(function()
    while alive do
        task.wait(1)
        if CFG.Lag then applyLag() elseif lagDone then removeLag() end
    end
end)

-- thoi gian farm + cap nhat thong ke
task.spawn(function()
    while alive do
        task.wait(1)
        if CFG.Bone then STAT.farmSecs += 1 end
        if CFG.Cake then STAT.cakeSecs += 1 end
    end
end)
task.spawn(function()
    while alive do
        task.wait(0.5)
        if refreshStats then pcall(refreshStats) end
    end
end)

-- theo doi trang thai NV nen (cap nhat Q.state + dem NV xong, ke ca luc dang di chuyen)
task.spawn(function()
    while alive do
        task.wait(0.3)
        if CFG.Bone then pcall(updateQuest) end
    end
end)

-- Bones
local function refreshBones()
    local ok, res = invoke("Bones", "Check")
    if ok and type(res) == "number" then
        if STAT.bonesNow and res > STAT.bonesNow then
            STAT.bonesGain += res - STAT.bonesNow
            local m = math.floor(STAT.bonesGain / 100)
            if m > STAT.milestone then
                STAT.milestone = m
                notify("Bone", "Da kiem duoc +" .. STAT.bonesGain .. " Bones", "success")
            end
        end
        STAT.bonesNow = res
        if bonesLabel then bonesLabel.Text = "Bones: " .. tostring(res) end
    end
end

task.spawn(function()
    while alive do
        pcall(refreshBones)
        for _ = 1, 10 do
            if not alive then return end
            task.wait(0.5)
        end
    end
end)

task.spawn(function()
    while alive do
        task.wait(1.5)
        if CFG.RandomBone and (STAT.bonesNow or 0) >= 50 then
            pcall(refreshBones)
            invoke("Bones", "Buy", 1, 1)
            STAT.rolls += 1
            pcall(refreshBones)
        end
    end
end)

stopAll = function()
    alive = false
    for k, v in pairs(CFG) do
        if type(v) == "boolean" and not TRANSIENT[k] then
            -- giu nguyen cai dat da luu; chi tat farm
        end
    end
    CFG.Bone = false
    CFG.Cake = false
    travelBusy = false
    bringAnchor = nil
    farmAnchor = nil
    pcall(function() RunService:Set3dRenderingEnabled(true) end)
    for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
    if lagConn then pcall(function() lagConn:Disconnect() end) end
    pcall(function() g:Destroy() end)
    genv.BoneMiniStop = nil
end
genv.BoneMiniStop = stopAll

setStatus("San sang - bat Auto Farm Bone")
Loader.step(94, "Khoi dong cac tien trinh...", 0.1)
Loader.finish()

-- ====== MO MENU + THONG BAO CHAO ======
if openMain then openMain() end
notify("KIEN 94", "Script da san sang! RightShift de an / hien menu", "success", 5)
if notSea3 then
    task.delay(0.6, function() notify("Canh bao", "Ban chua o Sea 3 - hay qua Third Sea de farm Bone", "warn", 6) end)
end
if not Net then
    task.delay(1.2, function() notify("Fast Attack", "Khong thay Net - dang dung Activate() du phong", "warn", 6) end)
end
if CFG.NoRender then hooks.NoRender(true) end
if CFG.AutoStart then
    task.delay(1.5, function()
        if alive then
            notify("Auto Start", "Tu dong bat farm sau 3 giay...", "info", 3)
            task.wait(3)
            if alive then setCfg(CFG.LastMode == "Cake" and "Cake" or "Bone", true) end
        end
    end)
end
