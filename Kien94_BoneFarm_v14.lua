--[[ KIÊN 94 - v14: Katakuri/Cake Land cung bay toi tung bai (quai chi spawn khi lai gan)
   KIÊN 94 - v13: tab + tim kiem, dinh vi bai quai, bay toi tung bai, nhan NV lap vo tan
   KIÊN 94 - v12: menu nho gon + tim kiem, farm NV lap vo tan, di het cac bai quai, gom quai het lag, thong so co dinh, bo cho doi ]]
--[[ KIÊN 94 - v11: them Auto V3/V4, che do dung tren troi danh, tat hieu ung danh
   KIÊN 94 - v10: farm dung loai quai cua NV, tu nhan NV lai, doi bai ngay, menu nho gon
   KIÊN 94 - Bone + Katakuri + Aura Farm v9 (menu moi gon hon, farm Aura, di vong nhieu bai quai)
   KIÊN 94 - Bone + Katakuri Farm v8 (v7 + sua loi NV + farm di chuyen quanh bai)
   KIÊN 94 - Bone + Katakuri Farm v7  (Blox Fruits - Sea 3)
  Moi so voi v6:
   - GOM QUAI moi: keo cuc nhanh (toi 1500 = tuc thi), tu giu quai dung yen, xep thanh cum nho duoi chan
   - BO RADAR (trang Radar + vong quet), script nhe hon
   - NHAN NV TU XA bang remote (khong can bay toi NPC) -> het NV la nhan NV tiep ngay, khong doi
   - FAST ATTACK nhanh hon (danh song song nhieu luot), toc do toi 120 lan/giay
   - NUT AUTO CLICK (nut noi tren man hinh + cong tac trong menu): bat la fast attack ngay, KHONG can bat farm
   - Menu moi: vien chuyen mau xoay, anh sang troi, tia lua bay, chu anh kim, hieu ung chuyen trang, ripple nut bam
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
local VIM
pcall(function() VIM = game:GetService("VirtualInputManager") end)

if not game:IsLoaded() then game.Loaded:Wait() end
local LP = Players.LocalPlayer
while not LP do task.wait() LP = Players.LocalPlayer end

local K = {}
local alive = true
local conns = {}
local function keep(c) conns[#conns + 1] = c return c end

-- ====== CAI DAT (co luu file) ======
K.SAVE_FILE = "Kien94_BoneFarm_v14.json"
K.OLD_SAVE  = "Kien94_BoneFarm_v13.json"
local CFG = {
    Bone = false, Quest = true, Haki = true, Fast = true, Bring = true,
    Boat = true, Lag = false, RandomBone = false,
    Safe = true, Rejoin = true, Notify = true, NoRender = false, AutoStart = false,
    Cake = false, CakeRepeat = true, CakeBoss = "Cake Prince", LastMode = "Bone",
    Weapon = "Melee",
    Lang = "vi", HUD = true,
    Dodge = true, DodgeMobs = false, DodgeHeight = 140,
    AutoSkill = false, AutoStats = false, StatPoint = "Melee",
    TweenSpeed = 200, BoatSpeed = 320,
    BringSpeed = 450, BringRange = 300, AttackRate = 40, Hover = 18, SafeHP = 30,
    AutoClick = false, Ver = 0,
    Aura = false, AuraRange = 250, Roam = true,
    Spots = {}, Learned = {}, AutoV3 = false, AutoV4 = false, Sky = false, SkyHeight = 45, NoFX = false,
}
K.TRANSIENT = { Bone = true, Cake = true, Aura = true, AutoClick = true }

pcall(function()
    local file
    if isfile and readfile then
        if isfile(K.SAVE_FILE) then file = K.SAVE_FILE
        elseif isfile(K.OLD_SAVE) then file = K.OLD_SAVE end
    end
    if file then
        local data = HttpService:JSONDecode(readfile(file))
        for k, v in pairs(data) do
            if CFG[k] ~= nil and type(v) == type(CFG[k]) and not K.TRANSIENT[k] then CFG[k] = v end
        end
    end
end)
if (CFG.Ver or 0) < 7 then   -- v7: toc do gom quai / danh moi
    CFG.Ver = 7
    CFG.BringSpeed = 450
    CFG.AttackRate = 40
end
if (CFG.Ver or 0) < 10 then   -- v10: nhanh hon
    CFG.Ver = 10
    CFG.TweenSpeed = 300
    CFG.BringSpeed = 800
end
CFG.AttackRate = 120   -- v10: luon danh nhanh nhat (da bo thanh chinh)
CFG.Roam = true        -- v10: luon di sang bai khac khi het quai
-- v12: cac thong so CO DINH (khong con thanh chinh, khong lo chinh sai)
CFG.TweenSpeed = 350; CFG.BoatSpeed = 320; CFG.BringSpeed = 1500; CFG.BringRange = 180
CFG.Hover = 18; CFG.SkyHeight = 45; CFG.SafeHP = 30; CFG.DodgeHeight = 140; CFG.AuraRange = 250
CFG.AttackRate = 80
if CFG.Weapon ~= "Melee" and CFG.Weapon ~= "Sword" then CFG.Weapon = "Melee" end
if CFG.CakeBoss ~= "Cake Prince" and CFG.CakeBoss ~= "Dough King" then CFG.CakeBoss = "Cake Prince" end
if CFG.LastMode ~= "Bone" and CFG.LastMode ~= "Cake" then CFG.LastMode = "Bone" end
if CFG.Lang ~= "vi" and CFG.Lang ~= "en" then CFG.Lang = "vi" end
do
    local okStat = { Melee = true, Defense = true, Sword = true, Gun = true, ["Demon Fruit"] = true }
    if not okStat[CFG.StatPoint] then CFG.StatPoint = "Melee" end
end

-- chon chuoi theo ngon ngu: L("Tieng Viet co dau", "English")
local function L(vi, en)
    if CFG.Lang == "en" then return en end
    return vi
end

local saveQueued = false
local function saveCfg()
    if saveQueued or not writefile then return end
    saveQueued = true
    task.delay(1, function()
        saveQueued = false
        pcall(function()
            local out = {}
            for k, v in pairs(CFG) do if not K.TRANSIENT[k] then out[k] = v end end
            writefile(K.SAVE_FILE, HttpService:JSONEncode(out))
        end)
    end)
end

-- thong ke
local STAT = { kills = 0, quests = 0, rolls = 0, bonesNow = nil, bonesGain = 0, farmSecs = 0,
               milestone = 0, last = os.clock(),
               cakeKills = 0, bossKills = 0, cakeSecs = 0, dodges = 0 }
local function touchProgress() STAT.last = os.clock() end
local function farming() return CFG.Bone or CFG.Cake or CFG.Aura end

-- ====== MAU SAC (den / do) + HAM UI CO BAN ======
local BG      = Color3.fromRGB(10, 10, 12)
local PANEL   = Color3.fromRGB(15, 15, 18)
local SIDE    = Color3.fromRGB(12, 12, 14)
local ROW     = Color3.fromRGB(22, 22, 26)
local ROWHOV  = Color3.fromRGB(30, 30, 35)
local OFF     = Color3.fromRGB(52, 52, 60)
local LINE    = Color3.fromRGB(42, 42, 48)
local RED     = Color3.fromRGB(225, 29, 46)
local REDHI   = Color3.fromRGB(255, 78, 92)
local REDDIM  = Color3.fromRGB(120, 16, 28)
local TXT     = Color3.fromRGB(236, 236, 240)
local SUB     = Color3.fromRGB(135, 135, 146)
local GREEN   = Color3.fromRGB(60, 210, 120)
local AMBER   = Color3.fromRGB(255, 180, 60)
local WHITE   = Color3.new(1, 1, 1)
local SWEEP   = ColorSequence.new({
    ColorSequenceKeypoint.new(0, PANEL),
    ColorSequenceKeypoint.new(0.5, RED),
    ColorSequenceKeypoint.new(1, PANEL),
})
local BARGRAD = ColorSequence.new({
    ColorSequenceKeypoint.new(0, RED),
    ColorSequenceKeypoint.new(0.5, REDHI),
    ColorSequenceKeypoint.new(1, RED),
})

local function make(class, props, parent)
    local o = Instance.new(class)
    for k, v in pairs(props) do o[k] = v end
    if parent then o.Parent = parent end
    return o
end
local function corner(o, r) return make("UICorner", { CornerRadius = UDim.new(0, r) }, o) end
local function stroke(o, col, th, tr)
    return make("UIStroke", { Color = col, Thickness = th or 1, Transparency = tr or 0,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, o)
end
local function tween(o, t, props, style, dir)
    local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad,
        dir or Enum.EasingDirection.Out), props)
    tw:Play()
    return tw
end
local function isPress(i)
    return i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch
end
local function fmtTime(s)
    s = math.floor(s)
    return string.format("%02d:%02d:%02d", math.floor(s / 3600), math.floor((s % 3600) / 60), s % 60)
end
local function fadeOut(root, t)
    local list = root:GetDescendants()
    list[#list + 1] = root
    for _, o in ipairs(list) do
        local p
        if o:IsA("GuiObject") then
            p = {}
            if o.BackgroundTransparency < 1 then p.BackgroundTransparency = 1 end
            if o:IsA("TextLabel") or o:IsA("TextButton") then p.TextTransparency = 1 end
        elseif o:IsA("UIStroke") then
            p = { Transparency = 1 }
        end
        if p and next(p) then tween(o, t, p) end
    end
end

-- danh sach chu co the doi ngon ngu
local langBinds = {}
local function bind(obj, vi, en, prop)
    prop = prop or "Text"
    langBinds[#langBinds + 1] = { obj, vi, en, prop }
    obj[prop] = (CFG.Lang == "en") and en or vi
end
local farmBtnRefresh
local function applyLang()
    for _, b in ipairs(langBinds) do
        local o = b[1]
        if o and o.Parent then o[b[4]] = (CFG.Lang == "en") and b[3] or b[2] end
    end
    if farmBtnRefresh then pcall(farmBtnRefresh) end
end

-- ====== GUI GOC ======
local g
do
    local parent
    pcall(function() parent = (gethui and gethui()) or game:GetService("CoreGui") end)
    pcall(function()
        local o = parent and parent:FindFirstChild("BoneMiniGui")
        if o then o:Destroy() end
    end)
    g = make("ScreenGui", { Name = "BoneMiniGui", ResetOnSpawn = false, DisplayOrder = 999,
        IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
    pcall(function() if syn and syn.protect_gui then syn.protect_gui(g) end end)
    local okParent = false
    if parent then okParent = pcall(function() g.Parent = parent end) end
    if not okParent or not g.Parent then g.Parent = LP:WaitForChild("PlayerGui") end
end

-- ====== THONG BAO TRUOT (toast) goc duoi phai ======
local notifHolder = make("Frame", { Name = "Notifs", AnchorPoint = Vector2.new(1, 1),
    Position = UDim2.new(1, -14, 1, -14), Size = UDim2.new(0, 290, 1, -90),
    BackgroundTransparency = 1, ZIndex = 200 }, g)
make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder,
    VerticalAlignment = Enum.VerticalAlignment.Bottom,
    HorizontalAlignment = Enum.HorizontalAlignment.Right }, notifHolder)

local KINDS = {
    info    = Color3.fromRGB(225, 225, 232),
    success = GREEN,
    warn    = AMBER,
    error   = Color3.fromRGB(255, 60, 70),
}
local notifSeq, lastNotif = 0, {}
local function notify(title, msg, kind, dur)
    if not alive or not CFG.Notify then return end
    kind = KINDS[kind] and kind or "info"
    dur = dur or 4
    local key = tostring(title) .. "|" .. tostring(msg)
    if lastNotif[key] and os.clock() - lastNotif[key] < 2 then return end
    lastNotif[key] = os.clock()
    local col = KINDS[kind]
    notifSeq += 1
    local order = notifSeq
    task.spawn(function()
        local kids = {}
        for _, c in ipairs(notifHolder:GetChildren()) do
            if c:IsA("Frame") then kids[#kids + 1] = c end
        end
        table.sort(kids, function(a, b) return a.LayoutOrder < b.LayoutOrder end)
        while #kids >= 5 do
            local old = table.remove(kids, 1)
            old:Destroy()
        end
        local slot = make("Frame", { Size = UDim2.new(1, 0, 0, 60), BackgroundTransparency = 1,
            LayoutOrder = order }, notifHolder)
        local card = make("Frame", { Position = UDim2.new(1.4, 0, 0, 0), Size = UDim2.fromScale(1, 1),
            BackgroundColor3 = PANEL, BorderSizePixel = 0 }, slot)
        corner(card, 7)
        stroke(card, LINE, 1, 0.1)
        make("Frame", { Position = UDim2.fromOffset(0, 8), Size = UDim2.new(0, 3, 1, -16),
            BackgroundColor3 = col, BorderSizePixel = 0 }, card)
        make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 7),
            Size = UDim2.new(1, -24, 0, 16), Text = tostring(title), TextColor3 = col,
            Font = Enum.Font.GothamBold, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd }, card)
        make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 24),
            Size = UDim2.new(1, -24, 0, 28), Text = tostring(msg), TextColor3 = TXT,
            Font = Enum.Font.Gotham, TextSize = 12, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top,
            TextXAlignment = Enum.TextXAlignment.Left }, card)
        local bar = make("Frame", { Position = UDim2.new(0, 0, 1, -2), Size = UDim2.new(1, 0, 0, 2),
            BackgroundColor3 = col, BorderSizePixel = 0 }, card)
        tween(card, 0.4, { Position = UDim2.new(0, 0, 0, 0) }, Enum.EasingStyle.Back)
        tween(bar, dur, { Size = UDim2.new(0, 0, 0, 2) }, Enum.EasingStyle.Linear)
        task.wait(dur)
        if card.Parent then
            tween(card, 0.3, { Position = UDim2.new(1.4, 0, 0, 0) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
            task.wait(0.32)
        end
        slot:Destroy()
    end)
end

-- ====== HUD TREN MAN HINH (trang thai luon hien) ======
local hudFrame = make("Frame", { Name = "HUD", AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.new(0.5, 0, 0, -60), Size = UDim2.fromOffset(380, 48),
    BackgroundColor3 = BG, BackgroundTransparency = 0.12, BorderSizePixel = 0, ZIndex = 150,
    Visible = CFG.HUD }, g)
corner(hudFrame, 8)
local hudStroke = stroke(hudFrame, RED, 1.2, 0.25)
local hudDot = make("Frame", { Position = UDim2.fromOffset(12, 20), Size = UDim2.fromOffset(8, 8),
    BackgroundColor3 = OFF, BorderSizePixel = 0 }, hudFrame)
corner(hudDot, 4)
local hudTop = make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(28, 6),
    Size = UDim2.new(1, -38, 0, 20), Text = "KIÊN 94", TextColor3 = TXT, Font = Enum.Font.GothamBold,
    TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, hudFrame)
local hudSub = make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(28, 26),
    Size = UDim2.new(1, -38, 0, 16), Text = "", TextColor3 = SUB, Font = Enum.Font.Gotham,
    TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, hudFrame)
local hudAccent = make("Frame", { Position = UDim2.new(0, 0, 1, -2), Size = UDim2.new(1, 0, 0, 2),
    BackgroundColor3 = WHITE, BorderSizePixel = 0 }, hudFrame)
local hudSweep = make("UIGradient", { Color = SWEEP }, hudAccent)
task.defer(function()
    if hudFrame.Parent then
        tween(hudFrame, 0.6, { Position = UDim2.new(0.5, 0, 0, 8) }, Enum.EasingStyle.Back)
    end
end)

-- (v9: bo man hinh khoi dong cho nhanh)
local Loader = { step = function() end, finish = function() end }
Loader.step(8, L("Khởi tạo dịch vụ...", "Initializing services..."))

-- ====== DU LIEU ======
K.QUEST_NPC = CFrame.new(-9516.99316, 172.017181, 6078.46533)
K.MOB_SPOT = CFrame.new(-9495.68066, 453.58624, 5977.34863)
K.DEALER_FALLBACK = Vector3.new(-16927.45, 9.08, 433.86)
local MOBS = { ["Reborn Skeleton"] = true, ["Living Zombie"] = true,
               ["Demonic Soul"] = true, ["Posessed Mummy"] = true }
local ANY_MOBS = setmetatable({}, { __index = function() return true end })   -- Aura: bat ky quai nao
local QUESTS = { {"HauntedQuest2", 2}, {"HauntedQuest2", 1}, {"HauntedQuest1", 1}, {"HauntedQuest1", 2} }
local questIdx = 1
K.QUEST_MOB = { HauntedQuest1 = { [1] = "Reborn Skeleton", [2] = "Living Zombie" },
                HauntedQuest2 = { [1] = "Demonic Soul", [2] = "Posessed Mummy" } }
K.pickQuestByLevel = function()
    local lv
    pcall(function() lv = LP.Data.Level.Value end)
    if type(lv) ~= "number" then return end
    if lv >= 2050 then questIdx = 1
    elseif lv >= 2025 then questIdx = 2
    elseif lv >= 2000 then questIdx = 4
    elseif lv >= 1975 then questIdx = 3 end
end
K.FAR_DIST = 1800
K.BOAT_STOP = 420
K.BRING_RANGE = 180   -- v12: khoang cach gom CO DINH (khong con thanh chinh)
local CAKE_MOBS = { ["Cookie Crafter"] = true, ["Cake Guard"] = true,
                    ["Baking Staff"] = true, ["Head Baker"] = true }
local CAKE_BOSSES = { ["Cake Prince"] = true, ["Dough King"] = true }
K.CAKE_NEED = 500
-- nhiem vu Cake Land theo level (can du level moi nhan duoc)
K.CAKE_QUESTS = {
    { minLv = 2200, mob = "Cookie Crafter", quest = { "CakeQuest1", 1 }, npc = Vector3.new(-2022.30, 37, -12030.98) },
    { minLv = 2225, mob = "Cake Guard",     quest = { "CakeQuest1", 2 }, npc = Vector3.new(-2022.30, 37, -12030.98) },
    { minLv = 2250, mob = "Baking Staff",   quest = { "CakeQuest2", 1 }, npc = Vector3.new(-1927.92, 38, -12842.54) },
    { minLv = 2275, mob = "Head Baker",     quest = { "CakeQuest2", 2 }, npc = Vector3.new(-1927.92, 38, -12842.54) },
}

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

local dashStatus, footStatus
local function setStatus(t)
    if hudTop then hudTop.Text = t end
    if dashStatus then dashStatus.Text = t end
    if footStatus then footStatus.Text = t end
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
Loader.step(28, CommF and L("Đã kết nối Remotes", "Remotes connected")
    or L("Không thấy Remotes (tiếp tục)...", "Remotes not found (continuing)..."), 0.15)

local stopAll, travelBoatNow, travelFlyNow, travelCakeNow, travelFieldNow, travelScanNow
local refreshStats
local syncs, hooks = {}, {}

local function setCfg(key, v)
    if CFG[key] == v then return end
    CFG[key] = v
    if syncs[key] then pcall(syncs[key], true) end
    if hooks[key] then pcall(hooks[key], v) end
    saveCfg()
end

-- ====== NE SKILL (trang thai) ======
local Dodge = { untilT = 0 }
local function dodgeActive() return CFG.Dodge and os.clock() < Dodge.untilT end
local function triggerDodge(secs)
    if not CFG.Dodge then return end
    local now = os.clock()
    if now >= Dodge.untilT then
        STAT.dodges += 1
        setStatus(L("Né skill - đang bay cao tránh đòn!", "Dodging - flying high to avoid the hit!"))
    end
    if now + secs > Dodge.untilT then Dodge.untilT = now + secs end
end

-- ====== DI CHUYEN ======
local runMode = "Bone"
local function farmRun() return alive and CFG[runMode] == true end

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

-- dung tren quai; dang ne skill thi dich thang len cao
local function hoverTo(cf)
    local _, _, r = getChar()
    if not r then return end
    if dodgeActive() then
        r.CFrame = cf + Vector3.new(0, CFG.DodgeHeight, 0)
        r.AssemblyLinearVelocity = Vector3.zero
        return
    end
    if (r.Position - cf.Position).Magnitude <= 60 then
        r.CFrame = cf
        r.AssemblyLinearVelocity = Vector3.zero
    else
        flyTo(cf)
    end
end

local travelBusy = false
keep(RunService.Stepped:Connect(function()
    if not (farming() or travelBusy) then return end
    local c = LP.Character
    if not c then return end
    for _, p in ipairs(c:GetChildren()) do
        if p:IsA("BasePart") then p.CanCollide = false end
    end
end))

-- ====== THUYEN ======
local dealerScanned = false
local sailing = false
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
    local from = r and r.Position or K.DEALER_FALLBACK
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
    return K.DEALER_FALLBACK, L("NPC dự phòng", "fallback NPC")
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

local function allowSeat(h, seat)
    pcall(function() h:SetStateEnabled(Enum.HumanoidStateType.Seated, true) end)
    if seat then pcall(function() seat.Disabled = false end) end
end

local function boardBoat(boat, run)
    local seat = boat:FindFirstChild("VehicleSeat")
    if not seat then return false end
    for _ = 1, 8 do
        if not run() then return false end
        local _, h, r = getChar()
        if not r then return false end
        allowSeat(h, seat)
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

-- NHAY KHOI THUYEN: khoa ghe + tat trang thai Seated de khong bi ngoi lai, roi bat len cao
local function leaveBoat(boat)
    local _, h, r = getChar()
    if not h then return end
    local seat = h.SeatPart
    local bseat = (boat and boat:FindFirstChild("VehicleSeat")) or seat
    if bseat then pcall(function() bseat.Disabled = true end) end
    pcall(function() h:SetStateEnabled(Enum.HumanoidStateType.Seated, false) end)
    for _ = 1, 10 do
        pcall(function()
            h.Sit = false
            h:ChangeState(Enum.HumanoidStateType.Jumping)
            h.Jump = true
        end)
        local sp = h.SeatPart
        if sp then
            local w = sp:FindFirstChild("SeatWeld")
            if w then pcall(function() w:Destroy() end) end
        end
        task.wait(0.1)
        if not h.SeatPart then break end
    end
    local _, _, r2 = getChar()
    if r2 then
        r2.CFrame = r2.CFrame + Vector3.new(0, 40, 0)
        r2.AssemblyLinearVelocity = Vector3.zero
    end
    if bseat then
        task.delay(8, function() pcall(function() bseat.Disabled = false end) end)
    end
end

-- dang ngoi tren ghe ma khong phai luc lai thuyen -> nhay xuong ngay
local function ensureStanding()
    if sailing then return end
    local _, h = getChar()
    if h and h.SeatPart then
        setStatus(L("Đang nhảy khỏi thuyền...", "Jumping off the boat..."))
        leaveBoat()
    end
end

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

local function boatTripInner(run, dest, label)
    dest = dest or K.QUEST_NPC.Position
    label = label or "Haunted Castle"
    setStatus(L("Tìm thuyền của bạn...", "Looking for your boat..."))
    local boat = myBoat(2500)
    if not boat then
        setStatus(L("Quét NPC bán thuyền gần nhất...", "Scanning nearest boat dealer..."))
        local pos, name = findDealer()
        setStatus(L("Đi tới ", "Going to ") .. tostring(name) .. "...")
        if not flyTo(CFrame.new(pos), CFG.TweenSpeed, run) then return false end
        setStatus(L("Đang mua thuyền...", "Buying a boat..."))
        invoke("BuyBoat", "PirateBrigade")
        for _ = 1, 32 do
            if not run() then return false end
            task.wait(0.25)
            boat = myBoat(800)
            if boat then break end
        end
        if not boat then
            notify(L("Thuyền", "Boat"), L("Không mua được thuyền", "Could not buy a boat"), "error")
            return false
        end
        notify(L("Thuyền", "Boat"), L("Đã mua thuyền Pirate Brigade", "Bought a Pirate Brigade"), "success")
    end
    setStatus(L("Đang lên thuyền...", "Boarding the boat..."))
    if not boardBoat(boat, run) then return false end
    setStatus(L("Đang lái thuyền tới ", "Sailing to ") .. label .. "...")
    notify(L("Thuyền", "Boat"), L("Đang lái tới ", "Sailing to ") .. label .. "...", "info")
    local ok = sail(boat, dest, K.BOAT_STOP, run)
    -- toi noi la nhay xuong luon (ke ca khi lai loi)
    setStatus(L("Tới nơi - nhảy khỏi thuyền!", "Arrived - jumping off the boat!"))
    leaveBoat(boat)
    if ok then notify(L("Thuyền", "Boat"), L("Đã tới gần ", "Arrived near ") .. label, "success") end
    task.wait(0.2)
    return ok
end

local function boatTrip(run, dest, label)
    sailing = true
    local ok, res = pcall(boatTripInner, run, dest, label)
    sailing = false
    if not ok then
        notify(L("Lỗi thuyền", "Boat error"), tostring(res), "error")
        return false
    end
    return res
end

local boatFails, boatBlockedUntil = 0, 0
local function travelTo(dest, label, run)
    local _, _, r = getChar()
    if not r then return false end
    if (r.Position - dest).Magnitude <= K.FAR_DIST then return true end
    if CFG.Boat and os.clock() >= boatBlockedUntil then
        local ok = boatTrip(run, dest, label)
        if ok then boatFails = 0 touchProgress() return true end
        if not run() then return false end
        boatFails += 1
        if boatFails >= 2 then
            boatFails = 0
            boatBlockedUntil = os.clock() + 120
            notify(L("Thuyền", "Boat"), L("Thuyền lỗi 2 lần - bay thẳng trong 2 phút",
                "Boat failed twice - flying directly for 2 minutes"), "warn")
        end
    end
    if not run() then return false end
    setStatus(L("Không dùng được thuyền, bay thẳng tới ", "Boat unavailable, flying to ") .. label .. "...")
    flyTo(CFrame.new(dest + Vector3.new(0, 4, 3)), CFG.TweenSpeed, run)
    return false
end
local function travelToCastle(run)
    return travelTo(K.QUEST_NPC.Position, "Haunted Castle", run)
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

-- ====== NHIEM VU (vong lap vo tan: nhan -> farm -> het NV -> nhan tiep) ======
-- "none" | "done" | "active"
local Q = { state = "none", lostAt = nil, guiWorks = false }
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
            Q.text = txt
            if a and b then
                local na = tonumber(a)
                if Q.a ~= na then Q.progAt = os.clock() end
                Q.a, Q.b = na, tonumber(b)
            else
                Q.a, Q.b = nil, nil
            end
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

local QA = { untilT = 0, untilKills = 0 }   -- che do "gia dinh": khi GUI khong doc duoc
local lastQuestTry, questFails = 0, 0
local remoteBad = 0
K.COOLDOWNS = { 1, 2, 3, 5, 8, 10 }
local function questCooldown() return K.COOLDOWNS[math.min(questFails + 1, #K.COOLDOWNS)] end

-- NV da nhan nhung GUI khong doc duoc -> coi nhu dang lam den khi du ~35 quai hoac 4 phut
local function assumedActive()
    return (not Q.guiWorks) and os.clock() < QA.untilT and STAT.kills < QA.untilKills
end

local function updateQuest()
    local st = questState()
    if st == "active" then
        if Q.state ~= "active" then Q.progAt = os.clock() end
        Q.state = "active"
        Q.guiWorks = true
        Q.lostAt = nil
    elseif Q.state == "active" then
        local now = os.clock()
        Q.lostAt = Q.lostAt or now
        if st == "done" or now - Q.lostAt >= 0.1 then
            Q.state = st
            Q.lostAt = nil
            STAT.quests += 1
            touchProgress()
            lastQuestTry = 0
            questFails = 0
            notify(L("Hoàn thành nhiệm vụ", "Quest complete"),
                L("NV #", "Quest #") .. STAT.quests .. L(" xong - nhận NV tiếp...", " done - taking the next one..."), "success")
        end
    else
        Q.state = st
    end
    return Q.state
end

-- v13: vong lap NV vo tan: het NV -> nhan lai ngay (tu xa, khong duoc thi bay toi NPC) -> farm tiep
K.QUEST_KILLS_MAX = 12
K.remoteFailAt = -100
local function needQuest()
    if not CFG.Quest then return false end
    if Q.state == "done" then Q.doneAt = Q.doneAt or os.clock() else Q.doneAt = nil end
    if Q.state == "active" then
        Q.killsAt = Q.killsAt or STAT.kills
        -- du so quai ma GUI van "active" (GUI ket / doc sai) -> ep nhan lai
        if STAT.kills - Q.killsAt >= math.max((Q.b or 8) + 3, 8) and (os.clock() - lastQuestTry) > 8 then
            Q.state = "none"; Q.killsAt = nil
            questFails = 0; remoteBad = 0
        else
            return false
        end
    elseif assumedActive() then
        return false
    end
    return (os.clock() - lastQuestTry) > questCooldown()
end

-- cho GUI bao NV dang active (toi da maxWait giay)
local function waitQuest(maxWait)
    local t0 = os.clock()
    while true do
        if questState() == "active" then return true end
        if os.clock() - t0 >= maxWait then return false end
        task.wait()
    end
end

local function questTaken(qname, qid)
    Q.state = "active"; Q.guiWorks = true; Q.lostAt = nil
    Q.killsAt = STAT.kills; Q.progAt = os.clock(); Q.doneAt = nil
    questFails = 0; remoteBad = 0
    lastQuestTry = os.clock()
    touchProgress()
    notify(L("Nhiệm vụ", "Quest"), L("Đã nhận ", "Accepted ") .. qname .. " (" .. qid .. ")", "info", 2.5)
end

-- NV cu da xong nhung GUI van hien (n/n) -> huy NV cu truoc khi nhan NV moi
local function clearDoneQuest()
    if Q.state == "done" and Q.doneAt and os.clock() - Q.doneAt > 1.5 then
        invoke("AbandonQuest")
        Q.doneAt = os.clock()
        task.wait(0.1)
    end
end

-- thu nhan tu xa (nhanh, khong can bay); neu server khong cho thi nho 8s de khoi thu lai lien tuc
local function tryRemoteQuest(qname, qid)
    if not CommF then return false end
    if os.clock() - K.remoteFailAt < 8 then return false end
    clearDoneQuest()
    invoke("StartQuest", qname, qid)
    if waitQuest(0.5) then questTaken(qname, qid) return true end
    K.remoteFailAt = os.clock()
    return false
end

-- true = phai roi vong danh de di nhan NV; nhan tu xa duoc thi o lai danh luon
local function questBreak(qname, qid)
    if not needQuest() then return false end
    if tryRemoteQuest(qname, qid) then return false end
    return true
end

-- nhan NV: thu tu xa -> khong duoc thi bay toi NPC, nhan, roi quay lai farm NGAY
local function takeQuestAt(npcPos, qname, qid)
    lastQuestTry = os.clock()
    if tryRemoteQuest(qname, qid) then return true end
    setStatus(L("Về chỗ NPC nhận nhiệm vụ...", "Going back to the quest NPC..."))
    local _, _, r = getChar()
    if not r then return false end
    if (r.Position - npcPos).Magnitude > 25 then
        flyTo(CFrame.new(npcPos + Vector3.new(0, 4, 3)))
    end
    local _, _, r2 = getChar()
    if not r2 or (r2.Position - npcPos).Magnitude > 45 then
        questFails += 1
        return false
    end
    clearDoneQuest()
    for _ = 1, 2 do
        invoke("StartQuest", qname, qid)
        if waitQuest(0.6) then questTaken(qname, qid) return true end
        if Q.state == "done" then invoke("AbandonQuest"); task.wait(0.1) end
    end
    if not Q.guiWorks then
        -- GUI khong xac nhan duoc, nhung remote da chay -> cu di farm, nho ngan de nhan lai som
        QA.untilT = os.clock() + 70
        QA.untilKills = STAT.kills + 10
        questFails = 0
        lastQuestTry = os.clock()
        touchProgress()
        notify(L("Nhiệm vụ", "Quest"), L("Đã gửi nhận ", "Sent accept for ") .. qname .. L(" - đi farm", " - going to farm"), "info", 2.5)
        return true
    end
    questFails += 1
    notify(L("Nhiệm vụ", "Quest"), L("Chưa nhận được NV (", "Quest not accepted (") .. tostring(Q.state) .. ") " .. qname .. " " .. qid, "warn")
    if questFails == 3 then
        notify(L("Nhiệm vụ", "Quest"), L("Thử NV khác (cần đủ level)", "Trying another quest (level needed)"), "warn")
    end
    return false
end

local function takeBoneQuest()
    local q = QUESTS[questIdx]
    local ok = takeQuestAt(K.QUEST_NPC.Position, q[1], q[2])
    if not ok and questFails >= 3 then questIdx = questIdx % #QUESTS + 1; remoteBad = 0; questFails = 0 end
    return ok
end

local function resetQuestState()
    Q.state = "none"; Q.lostAt = nil
    QA.untilT = 0; QA.untilKills = 0
    lastQuestTry = 0; questFails = 0; remoteBad = 0
    K.pickQuestByLevel()
end

-- NV nao -> quai nao (NV chi tinh khi ha DUNG loai quai cua NV)
K.setCache = {}
K.mobSetOf = function(name)
    local st = K.setCache[name]
    if not st then st = { [name] = true }; K.setCache[name] = st end
    return st
end
-- tra ve (tap quai can danh, ten quai)
local function questTarget()
    if Q.state == "active" and Q.text and (os.clock() - (Q.progAt or os.clock())) < 45 then
        for name in pairs(MOBS) do
            if string.find(Q.text, name, 1, true) then return K.mobSetOf(name), name end
        end
    end
    if Q.state == "active" and (os.clock() - (Q.progAt or os.clock())) >= 45 then
        return MOBS, nil   -- NV khong tien trien 45s -> danh tat ca loai quai
    end
    local q = QUESTS[questIdx]
    local mn = q and K.QUEST_MOB[q[1]] and K.QUEST_MOB[q[1]][q[2]]
    if mn and MOBS[mn] then return K.mobSetOf(mn), mn end
    return MOBS, nil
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

-- dem quai da ha (tien do Cake Land + thong ke)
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
                if farming() and r and er and (er.Position - r.Position).Magnitude < 150 then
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

-- ====== BRING MOB (GOM QUAI) ======
-- Moi khung hinh: keo moi quai trong tam ve diem tu (bringAnchor), giu no dung yen,
-- xep thanh cum nho de Fast Attack danh trung het.
local bringAnchor = nil
local farmAnchor = nil
local function clearBring() bringAnchor = nil end
local function bringRange() return K.BRING_RANGE end

local lastSim = 0
local function boostSim()
    if os.clock() - lastSim < 2 then return end
    lastSim = os.clock()
    if sethiddenproperty then
        pcall(sethiddenproperty, LP, "SimulationRadius", 1e9)
        pcall(sethiddenproperty, LP, "MaximumSimulationRadius", 1e9)
    end
end

do
local mobSlot = setmetatable({}, { __mode = "k" })   -- vi tri rieng cua tung quai trong cum
local mobHeld = setmetatable({}, { __mode = "k" })   -- quai da bi giu dung yen
local slotN = 0

-- v12: dich quai TUC THI (khong keo dan) + ghi ca Stepped lan Heartbeat -> quai het giat/lag
local function bringStep()
    if not (alive and farming() and CFG.Bring and bringAnchor) then return end
    local folder = Workspace:FindFirstChild("Enemies")
    if not folder then return end
    local set = CFG.Cake and CAKE_MOBS or (CFG.Aura and ANY_MOBS or MOBS)
    local range = bringRange()
    for _, e in ipairs(folder:GetChildren()) do
        if set[e.Name] then
            local h, r = e:FindFirstChildOfClass("Humanoid"), e:FindFirstChild("HumanoidRootPart")
            if h and r and h.Health > 0 and (r.Position - bringAnchor).Magnitude <= range then
                local s = mobSlot[e]
                if not s then slotN += 1; s = slotN % 12; mobSlot[e] = s end
                if not mobHeld[e] then
                    mobHeld[e] = true
                    pcall(function()
                        h.WalkSpeed = 0; h.JumpPower = 0; h.AutoRotate = false
                        local an = h:FindFirstChildOfClass("Animator")
                        if an then
                            for _, tr in ipairs(an:GetPlayingAnimationTracks()) do tr:Stop(0) end
                        end
                    end)
                end
                local a, rad = s * 2.399, 0.5 + (s % 4) * 0.8
                local target = bringAnchor + Vector3.new(math.cos(a) * rad, 0, math.sin(a) * rad)
                if (r.Position - target).Magnitude > 0.4 then
                    r.CFrame = CFrame.new(target) * r.CFrame.Rotation
                end
                r.CanCollide = false
                r.AssemblyLinearVelocity = Vector3.zero
                r.AssemblyAngularVelocity = Vector3.zero
            end
        end
    end
end
keep(RunService.Stepped:Connect(bringStep))
keep(RunService.Heartbeat:Connect(bringStep))
end

-- ====== FAST ATTACK ======
local Net = RS:FindFirstChild("Modules") and RS.Modules:FindFirstChild("Net")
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
Loader.step(46, Net and L("Đã tìm thấy hệ thống Fast Attack", "Fast Attack system found")
    or L("Không thấy Net (dùng Activate dự phòng)", "Net not found (using Activate fallback)"), 0.15)

local attacking = 0   -- so luot danh dang chay song song (toi da 3)
local function fastAttackOnce()
    if attacking >= 3 then return end
    local c, h, r = getChar()
    if not c or not Net then return end
    local tool = c:FindFirstChildOfClass("Tool")
    if not tool then return end
    local wt = tool:GetAttribute("WeaponType")
    if wt ~= "Melee" and wt ~= "Sword" then return end
    local folder = Workspace:FindFirstChild("Enemies")
    if not folder then return end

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

    attacking += 1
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
    attacking -= 1
end

-- ====== NE SKILL: phat hien boss / quai dang tung skill ======
-- doc cac animation dang chay; tra ve thoi gian con lai cua skill (giay) hoac 0
local function skillRemain(e, minLen)
    local h = e:FindFirstChildOfClass("Humanoid")
    local an = h and h:FindFirstChildOfClass("Animator")
    if not an then return 0 end
    local best = 0
    for _, tr in ipairs(an:GetPlayingAnimationTracks()) do
        local p = tr.Priority
        if not tr.Looped and p ~= Enum.AnimationPriority.Idle and p ~= Enum.AnimationPriority.Movement
            and p ~= Enum.AnimationPriority.Core and tr.Length >= minLen then
            local remain = tr.Length - tr.TimePosition
            if remain > best then best = remain end
        end
    end
    return best
end

task.spawn(function()
    local lastHP, lastT = nil, 0
    while alive do
        task.wait(0.1)
        if CFG.Dodge and farming() then
            pcall(function()
                local _, hum, root = getChar()
                if not root then return end
                local folder = Workspace:FindFirstChild("Enemies")
                if folder then
                    local checked = 0
                    for _, e in ipairs(folder:GetChildren()) do
                        local boss = CAKE_BOSSES[e.Name]
                        if boss or CFG.DodgeMobs then
                            local er = e:FindFirstChild("HumanoidRootPart")
                            if er and (er.Position - root.Position).Magnitude <= 260 then
                                local remain = skillRemain(e, boss and 0.4 or 1.5)
                                if remain > 0 then triggerDodge(math.min(remain, 3.5) + 0.7) end
                                checked += 1
                                if checked >= 12 then break end
                            end
                        end
                    end
                end
                -- mat mau dot ngot -> ne them
                local hp = hum.Health
                local now = os.clock()
                if lastHP and now - lastT < 0.6 and (lastHP - hp) >= hum.MaxHealth * 0.12 then
                    triggerDodge(3)
                end
                if not lastHP or now - lastT >= 0.4 then lastHP, lastT = hp, now end
            end)
        end
    end
end)

-- ====== AN TOAN: mau thap -> bay len cao hoi mau ======
local function retreat()
    bringAnchor = nil
    local _, _, r = getChar()
    if not r then return end
    notify(L("An toàn", "Safety"), L("Máu thấp - bay lên cao để hồi máu", "Low HP - flying up to recover"), "warn")
    setStatus(L("Máu thấp - đang trú ẩn...", "Low HP - retreating..."))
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
    setStatus(L("Đã hồi máu - tiếp tục farm", "Recovered - back to farming"))
end

-- ====== VONG LAP DANH QUAI ======
local function huntLoop(set, label, shouldBreak)
    setStatus(label)
    local t0 = os.clock()
    while farmRun() and os.clock() - t0 < 14 do
        local _, hum, root = getChar()
        if not root or not farmAnchor then break end
        ensureStanding()

        if CFG.Safe and hum.MaxHealth > 0 and (hum.Health / hum.MaxHealth * 100) <= CFG.SafeHP then
            retreat()
            break
        end

        if shouldBreak and shouldBreak() then break end

        local mob = nearestMob(farmAnchor, set)
        local mr = mob and mob:FindFirstChild("HumanoidRootPart")
        if not mr or (mr.Position - farmAnchor).Magnitude > bringRange() then break end

        local focus = mr.Position
        if CFG.Bring then focus = farmAnchor; bringAnchor = farmAnchor else bringAnchor = nil end
        boostSim()
        hoverTo(CFrame.new(focus + Vector3.new(0, CFG.Sky and CFG.SkyHeight or CFG.Hover, 0)))

        if CFG.Haki then autoHaki() end
        local tool = equip()
        if tool and not dodgeActive() then pcall(function() tool:Activate() end) end
        task.wait()
    end
end

-- ====== PATROL: di qua nhieu bai quai (nhanh, khong cho) ======
K.PATROL_OFFSETS = {
    Vector3.new(0, 0, 0), Vector3.new(160, 0, 0), Vector3.new(110, 0, 110), Vector3.new(0, 0, 160),
    Vector3.new(-110, 0, 110), Vector3.new(-160, 0, 0), Vector3.new(-110, 0, -110),
    Vector3.new(0, 0, -160), Vector3.new(110, 0, -110),
}
K.visited = {}
K.spawnCache = {}
local function countMobs(pos, rad, set)
    set = set or MOBS
    local n = 0
    local folder = Workspace:FindFirstChild("Enemies")
    if not folder then return 0 end
    for _, e in ipairs(folder:GetChildren()) do
        if set[e.Name] then
            local h, r = e:FindFirstChildOfClass("Humanoid"), e:FindFirstChild("HumanoidRootPart")
            if h and r and h.Health > 0 and (r.Position - pos).Magnitude <= rad then n += 1 end
        end
    end
    return n
end
-- cum quai dong nhat, uu tien gan
local function pickAnchor(myPos, set, maxDist)
    set = set or MOBS
    local folder = Workspace:FindFirstChild("Enemies")
    if not folder then return nil end
    local list = {}
    for _, e in ipairs(folder:GetChildren()) do
        if set[e.Name] then
            local h, r = e:FindFirstChildOfClass("Humanoid"), e:FindFirstChild("HumanoidRootPart")
            if h and r and h.Health > 0 and (not maxDist or (r.Position - myPos).Magnitude <= maxDist) then
                list[#list + 1] = r.Position
            end
        end
    end
    if #list == 0 then return nil end
    local best, bestScore
    for _, p in ipairs(list) do
        local near = 0
        for _, q2 in ipairs(list) do if (q2 - p).Magnitude <= 70 then near += 1 end end
        local score = near * 10 - (p - myPos).Magnitude * 0.02
        if not bestScore or score > bestScore then best, bestScore = p, score end
    end
    return best
end

-- diem hoi sinh quai (_WorldOrigin.EnemySpawns, ten diem bat dau bang ten quai)
local function getSpawns(set)
    local c = K.spawnCache[set]
    if c and os.clock() - c.t < 30 then return c.list end
    local out = {}
    pcall(function()
        local wo = Workspace:FindFirstChild("_WorldOrigin")
        local f = wo and wo:FindFirstChild("EnemySpawns")
        if not f then return end
        for _, v in ipairs(f:GetChildren()) do
            local pos
            if v:IsA("BasePart") then pos = v.Position
            elseif v:IsA("Model") then pos = v:GetPivot().Position end
            if pos then
                local match = (set == ANY_MOBS)
                if not match then
                    for name in pairs(set) do
                        if string.find(v.Name, name, 1, true) then match = true break end
                    end
                end
                if match then
                    local merged = false
                    for _, o in ipairs(out) do if (o - pos).Magnitude < 120 then merged = true break end end
                    if not merged then out[#out + 1] = pos end
                end
            end
        end
    end)
    K.spawnCache[set] = { t = os.clock(), list = out }
    return out
end
-- chon diem lau chua ghe nhat, uu tien gan; diem dang dung len thi bo qua
local function nextPatrolPoint(set, from)
    local spawns = getSpawns(set)
    if #spawns == 0 then return nil end
    local now = os.clock()
    local best, bs
    for _, p in ipairs(spawns) do
        local key = math.floor(p.X / 10) .. "," .. math.floor(p.Z / 10)
        local age = math.min(now - (K.visited[key] or -1e4), 60)
        local d = (p - from).Magnitude
        local score = age - d * 0.02
        if d < 50 then score -= 1000 end
        if not bs or score > bs then best, bs = p, score end
    end
    if best then K.visited[math.floor(best.X / 10) .. "," .. math.floor(best.Z / 10)] = now end
    return best
end
local function patrol(set, label)
    local _, _, r = getChar()
    if not r then return end
    farmAnchor = nil; bringAnchor = nil
    setStatus(label)
    local p = nextPatrolPoint(set, r.Position)
    if p then
        if (p - r.Position).Magnitude > 50 then
            flyTo(CFrame.new(p + Vector3.new(0, CFG.Hover + 4, 0)))
            K.arriveUntil = 0
        else
            task.wait(0.1)
        end
    else
        K.patrolIdx = (K.patrolIdx or 0) % #K.PATROL_OFFSETS + 1
        local base = (set == ANY_MOBS) and CFrame.new(r.Position) or K.MOB_SPOT
        flyTo(base * CFrame.new(K.PATROL_OFFSETS[K.patrolIdx]))
        K.arriveUntil = 0
    end
end

-- ====== v14: BAI QUAI (dinh vi) + di qua TAT CA bai (Haunted Castle + Cake Land) ======
-- Quai o xa khong duoc game tai/spawn (chi spawn khi minh lai gan) nen KHONG the dem quai tu xa de bo qua bai:
-- phai BAY TOI tung bai, doi quai hien ra roi gom + danh.
K.fields = {}        -- { pos=Vector3, region="bone"|"cake", src="custom"|"learn"|"spawn"|"seed", name=ten quai hoac nil }
K.fieldsVer = 0
K.tour = { bone = { idx = 0, last = 0 }, cake = { idx = 0, last = 0 } }
K.CAKE_CENTER = Vector3.new(-1906, 37, -12485)
K.CAKE_SEEDS = { Vector3.new(-2321.2, 37, -12216.8), Vector3.new(-1418.1, 37, -12255.7), Vector3.new(-1980.4, 37, -12983.8) }
K.SWEEP = { bone = {}, cake = {} }
for region, rads in pairs({ bone = { 200, 450 }, cake = { 250, 500 } }) do
    for _, rad in ipairs(rads) do
        for i = 0, 7 do
            local a = i * math.pi / 4 + ((rad == 450 or rad == 500) and math.pi / 8 or 0)
            local list = K.SWEEP[region]
            list[#list + 1] = Vector3.new(math.cos(a) * rad, 30, math.sin(a) * rad)
        end
    end
end
CFG.Spots = type(CFG.Spots) == "table" and CFG.Spots or {}
CFG.Learned = type(CFG.Learned) == "table" and CFG.Learned or {}

local function flat(v) return Vector3.new(v.X, 0, v.Z) end
local function regionOf(pos)
    if (pos - K.QUEST_NPC.Position).Magnitude < 1500 then return "bone" end
    if (pos - K.CAKE_CENTER).Magnitude < 1500 then return "cake" end
end
local function centerOf(region)
    return region == "cake" and K.CAKE_CENTER or K.QUEST_NPC.Position
end
local function findField(pos, region)
    for _, f in ipairs(K.fields) do
        if f.region == region and (flat(f.pos) - flat(pos)).Magnitude < 90 then return f end
    end
end
local function addField(pos, src, name)
    local region = regionOf(pos)
    if not region then return nil, false end
    local f = findField(pos, region)
    if f then
        if name and f.name and f.name ~= name then f.name = nil; K.fieldsVer += 1 end   -- bai lan nhieu loai quai
        return f, false
    end
    f = { pos = pos, region = region, src = src, name = name }
    K.fields[#K.fields + 1] = f
    K.fieldsVer += 1
    return f, true
end

pcall(function()
    for _, p in ipairs(K.CAKE_SEEDS) do addField(p, "seed") end
    for _, s in ipairs(CFG.Spots) do addField(Vector3.new(s.x, s.y, s.z), "custom") end
    for _, s in ipairs(CFG.Learned) do addField(Vector3.new(s.x, s.y, s.z), "learn", s.n) end
end)

-- tu hoc bai: quai xuat hien o dau thi nho vi tri do (ca Haunted Castle lan Cake Land)
local function learnMob(e)
    if not (MOBS[e.Name] or CAKE_MOBS[e.Name]) then return end
    task.spawn(function()
        task.wait(0.1)
        local er = e:FindFirstChild("HumanoidRootPart")
        if not er or not e.Parent then return end
        local p = er.Position
        if bringAnchor and (flat(p) - flat(bringAnchor)).Magnitude < 15 then return end   -- quai dang bi gom
        local _, isNew = addField(p, "learn", e.Name)
        if isNew and #CFG.Learned < 40 then
            CFG.Learned[#CFG.Learned + 1] = { x = p.X, y = p.Y, z = p.Z, n = e.Name }
            saveCfg()
        end
    end)
end
task.spawn(function()
    local folder = Workspace:WaitForChild("Enemies", 15)
    if not folder then return end
    for _, e in ipairs(folder:GetChildren()) do learnMob(e) end
    keep(folder.ChildAdded:Connect(learnMob))
end)

-- doc diem hoi sinh quai neu game cho phep (ten diem bat dau bang ten quai)
local function scanSpawns()
    if os.clock() - (K.spawnScanT or -100) < 30 then return end
    K.spawnScanT = os.clock()
    pcall(function()
        local wo = Workspace:FindFirstChild("_WorldOrigin")
        local sf = wo and wo:FindFirstChild("EnemySpawns")
        if not sf then return end
        for _, v in ipairs(sf:GetChildren()) do
            local pos
            if v:IsA("BasePart") then pos = v.Position
            elseif v:IsA("Model") then pos = v:GetPivot().Position end
            local region = pos and regionOf(pos)
            if region then
                local names = (region == "cake") and CAKE_MOBS or MOBS
                for name in pairs(names) do
                    if string.sub(v.Name, 1, #name) == name or string.find(v.Name, name, 1, true) then
                        addField(pos, "spawn", name) break
                    end
                end
            end
        end
    end)
end

local function sortRing(list, center)
    table.sort(list, function(a, b)
        return math.atan2(a.pos.Z - center.Z, a.pos.X - center.X) < math.atan2(b.pos.Z - center.Z, b.pos.X - center.X)
    end)
    return list
end

-- danh sach bai can di (theo loai quai). It bai thi them cac diem quet quanh khu do de tim bai.
local function fieldsFor(set, region)
    scanSpawns()
    local out = {}
    for _, f in ipairs(K.fields) do
        if f.region == region and (not f.name or set[f.name]) then out[#out + 1] = f end
    end
    local center = centerOf(region)
    if #out < (region == "cake" and 6 or 4) then
        for _, o in ipairs(K.SWEEP[region]) do out[#out + 1] = { pos = center + o, region = region, src = "sweep" } end
    end
    return sortRing(out, center)
end

K.sortedFields = function()
    local bone, cake = {}, {}
    for _, f in ipairs(K.fields) do
        if f.region == "cake" then cake[#cake + 1] = f else bone[#bone + 1] = f end
    end
    sortRing(bone, centerOf("bone")); sortRing(cake, centerOf("cake"))
    for _, f in ipairs(cake) do bone[#bone + 1] = f end
    return bone
end

-- them bai tai cho dang dung (do xuong mat dat), luu vao file
K.addHere = function()
    local _, _, r = getChar()
    if not r then return end
    local pos = r.Position
    pcall(function()
        local ex = { LP.Character }
        local en = Workspace:FindFirstChild("Enemies")
        if en then ex[#ex + 1] = en end
        local rp = RaycastParams.new()
        rp.FilterType = Enum.RaycastFilterType.Exclude
        rp.FilterDescendantsInstances = ex
        local hit = Workspace:Raycast(r.Position, Vector3.new(0, -600, 0), rp)
        if hit then pos = hit.Position + Vector3.new(0, 3, 0) end
    end)
    local region = regionOf(pos)
    if not region then
        notify(L("Bãi quái", "Mob field"), L("Hãy đứng ở Haunted Castle hoặc Cake Land", "Stand in Haunted Castle or Cake Land"), "warn")
        return
    end
    local f = findField(pos, region)
    if f then f.pos = pos; f.src = "custom"; f.name = nil
    else K.fields[#K.fields + 1] = { pos = pos, region = region, src = "custom" } end
    local done = false
    for _, s in ipairs(CFG.Spots) do
        if (Vector3.new(s.x, 0, s.z) - flat(pos)).Magnitude < 90 then
            s.x, s.y, s.z = pos.X, pos.Y, pos.Z; done = true break
        end
    end
    if not done then CFG.Spots[#CFG.Spots + 1] = { x = pos.X, y = pos.Y, z = pos.Z } end
    K.fieldsVer += 1
    saveCfg()
    notify(L("Bãi quái", "Mob field"), string.format(L("Đã lưu bãi tại %d, %d, %d", "Saved field at %d, %d, %d"), pos.X, pos.Y, pos.Z), "success")
end

K.removeField = function(f)
    for i, x in ipairs(K.fields) do if x == f then table.remove(K.fields, i) break end end
    for i = #CFG.Spots, 1, -1 do
        local s = CFG.Spots[i]
        if (Vector3.new(s.x, 0, s.z) - flat(f.pos)).Magnitude < 8 then table.remove(CFG.Spots, i) end
    end
    K.fieldsVer += 1
    saveCfg()
end

K.clearFields = function()
    K.fields = {}; CFG.Spots = {}; CFG.Learned = {}
    for _, p in ipairs(K.CAKE_SEEDS) do addField(p, "seed") end
    K.fieldsVer += 1
    saveCfg()
    notify(L("Bãi quái", "Mob field"), L("Đã xóa hết bãi đã lưu / đã học", "Cleared saved / learned fields"), "warn")
end

-- Di tiep sang BAI KE: bay toi -> doi quai spawn -> gom + danh. Dung chung cho Bone va Katakuri.
-- abortWait(): tra ve true de bo cho (vd het NV / boss xuat hien). shouldBreak: nhu huntLoop.
local function visitNextField(region, set, label, shouldBreak, abortWait)
    local _, _, r = getChar()
    if not r then return end
    local fields = fieldsFor(set, region)
    local T = K.tour[region]
    if os.clock() - T.last > 20 then          -- moi bat dau / vua nghi lau: bat dau tu bai gan nhat
        local bi, bd = 1, nil
        for i, f in ipairs(fields) do
            local d = (f.pos - r.Position).Magnitude
            if not bd or d < bd then bi, bd = i, d end
        end
        T.idx = bi - 1
    end
    T.last = os.clock()
    T.idx = T.idx % #fields + 1
    local f = fields[T.idx]
    K.curField = f
    local tag = tostring(T.idx) .. "/" .. #fields

    local hv = CFG.Sky and CFG.SkyHeight or CFG.Hover
    local dest = CFrame.new(f.pos + Vector3.new(0, hv, 0))
    farmAnchor = nil; bringAnchor = nil
    setStatus(L("Bay tới bãi ", "Flying to field ") .. tag .. " - " .. label)
    if (r.Position - dest.Position).Magnitude > 12 then flyTo(dest) end
    if not farmRun() then return end

    -- dung o day cho quai spawn len (quai chi spawn khi minh lai gan), toi da ~1.5 giay
    local t0 = os.clock()
    local found = false
    while farmRun() and os.clock() - t0 < 1.5 do
        if countMobs(f.pos, bringRange(), set) > 0 then found = true break end
        if abortWait and abortWait() then return end
        local _, _, rr = getChar()
        if not rr then return end
        rr.CFrame = dest
        rr.AssemblyLinearVelocity = Vector3.zero
        task.wait(0.05)
    end
    if not found then return end
    farmAnchor = f.pos
    huntLoop(set, L("Đang farm: ", "Farming: ") .. label .. " (" .. L("bãi ", "field ") .. tag .. ")", shouldBreak)
end

local function farmStep()
    local _, _, r = getChar()
    if not r then setStatus(L("Chờ hồi sinh...", "Waiting for respawn...")) return end
    if not isSea3() then setStatus(L("Hãy qua Sea 3 (Third Sea)", "Please go to Sea 3 (Third Sea)")) return end

    ensureStanding()
    if (r.Position - K.QUEST_NPC.Position).Magnitude > K.FAR_DIST then
        farmAnchor = nil; bringAnchor = nil
        if not travelToCastle(farmRun) then task.wait(1) end
        touchProgress()
        return
    end

    if CFG.Haki then autoHaki() end
    updateQuest()
    if needQuest() then
        takeBoneQuest()          -- het NV: nhan NV moi (bay toi NPC neu can) roi farm tiep luon
        touchProgress()
    end

    local _, _, r2 = getChar()
    if not r2 then return end

    if os.clock() - STAT.last > 120 then
        touchProgress()
        farmAnchor = nil; bringAnchor = nil
        K.tour.bone.last = 0
        notify(L("Chống kẹt", "Anti-stuck"), L("Lâu không hạ quái - đặt lại vị trí", "No kills for a while - resetting position"), "warn")
        flyTo(CFrame.new(K.QUEST_NPC.Position + Vector3.new(0, 60, 0)))
        return
    end

    local set, tname = questTarget()
    local lastChk = 0
    visitNextField("bone", set, tostring(tname or "Bone"), function()
        if CFG.Quest and os.clock() - lastChk > 0.2 then
            lastChk = os.clock()
            updateQuest()
            local q = QUESTS[questIdx]
            if questBreak(q[1], q[2]) then return true end      -- het NV -> nhan lai ngay
            local _, nm = questTarget()
            if nm ~= tname then return true end                   -- doi loai quai theo NV moi
        end
        return false
    end, function() return CFG.Quest and needQuest() end)
end

-- ====== FARM QUAI AURA: tu toi va danh moi quai trong pham vi ======
local function auraStep()
    local _, _, r = getChar()
    if not r then setStatus(L("Chờ hồi sinh...", "Waiting for respawn...")) return end
    ensureStanding()
    if CFG.Haki then autoHaki() end
    local range = math.max(CFG.AuraRange or 250, 50)
    local anchorPos = pickAnchor(r.Position, ANY_MOBS, range)
    if not anchorPos then
        if os.clock() < (K.arriveUntil or 0) then task.wait(0.05) return end
        patrol(ANY_MOBS, L("Aura: đang sang bãi khác...", "Aura: moving to the next field..."))
        return
    end
    if not farmAnchor or (anchorPos - farmAnchor).Magnitude > 25 then farmAnchor = anchorPos end
    huntLoop(ANY_MOBS, L("Aura: đang đánh quái...", "Aura: killing mobs..."), nil)
end

-- ====== KATAKURI: CAKE PRINCE / DOUGH KING ======
K.CAKE_NPC_FALLBACK = Vector3.new(-2151.82, 149.32, -12404.91)
K.CAKE_SPOTS = {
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

local function cakeDone()
    if Cake.left then return math.clamp(K.CAKE_NEED - Cake.left, 0, K.CAKE_NEED), false end
    return math.min(STAT.cakeKills, K.CAKE_NEED), true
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
    return K.CAKE_NPC_FALLBACK
end

local function isCakeSpawn(name)
    if CAKE_MOBS[name] then return true end
    for n in pairs(CAKE_MOBS) do
        if string.sub(name, 1, #n) == n then return true end
    end
    return false
end

-- diem quai Cake Land; neu biet ten quai thi uu tien diem cua quai do
local function cakeSpots(mobName)
    local all, only = {}, {}
    pcall(function()
        local wo = Workspace:FindFirstChild("_WorldOrigin")
        local sp = wo and wo:FindFirstChild("EnemySpawns")
        if not sp then return end
        for _, s in ipairs(sp:GetChildren()) do
            if s:IsA("BasePart") and isCakeSpawn(s.Name) then
                all[#all + 1] = s.Position
                if mobName and string.sub(s.Name, 1, #mobName) == mobName then only[#only + 1] = s.Position end
            end
        end
    end)
    if #only > 0 then return only end
    if #all > 0 then return all end
    local list = {}
    for _, p in ipairs(K.CAKE_SPOTS) do list[#list + 1] = p end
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

local function myLevel()
    local lv
    pcall(function() lv = LP.Data.Level.Value end)
    if type(lv) == "number" then return lv end
end
local function cakeQuestEntry()
    local lv = myLevel()
    local pick = K.CAKE_QUESTS[1]
    if lv then
        for _, q in ipairs(K.CAKE_QUESTS) do if lv >= q.minLv then pick = q end end
    end
    return pick
end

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

local function cakeSummon()
    local chalice = hasChalice()
    if CFG.CakeBoss == "Dough King" and not chalice then
        notify("Dough King", L("Chưa có Sweet Chalice - không gọi được Dough King", "No Sweet Chalice - can't summon Dough King"), "error", 7)
        setStatus(L("Thiếu Sweet Chalice", "Missing Sweet Chalice"))
        setCfg("Cake", false)
        return false
    end
    if CFG.CakeBoss == "Cake Prince" and chalice then
        notify("Cake Prince", L("Đang cầm Sweet Chalice - sẽ ra Dough King thay vì Cake Prince",
            "Holding Sweet Chalice - Dough King will spawn instead of Cake Prince"), "warn", 7)
    end

    setStatus(L("Bay tới drip_mama...", "Flying to drip_mama..."))
    local pos = cakeNpcPos()
    if not flyTo(CFrame.new(pos + Vector3.new(0, 3, 4)), CFG.TweenSpeed, farmRun) then return false end
    task.wait(0.3)

    setStatus(L("Đang mở cổng Dimensional Shift...", "Opening the Dimensional Shift portal..."))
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
                notify("Katakuri", L("Đã mở cổng - chờ boss xuất hiện...", "Portal open - waiting for the boss..."), "success")
                return true
            end
        end
    end
    return false
end

local function cakeFight(boss)
    local name = boss.Name
    setStatus(L("Đang đánh ", "Fighting ") .. name .. "...")
    notify("Katakuri", L("Đang đánh ", "Fighting ") .. name, "info")
    local lastHP, maxHP = 1, 1
    local killed = false
    local t0 = os.clock()
    while farmRun() do
        local _, hum, root = getChar()
        if not root then break end
        ensureStanding()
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
            if tool and not dodgeActive() then pcall(function() tool:Activate() end) end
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
        notify("Katakuri", L("Đã hạ ", "Defeated ") .. name .. L("! (tổng ", "! (total ") .. STAT.bossKills .. ")", "success", 6)
        if not CFG.CakeRepeat then
            setCfg("Cake", false)
        elseif CFG.CakeBoss == "Dough King" and not hasChalice() then
            notify("Dough King", L("Hết Sweet Chalice - dừng farm", "Out of Sweet Chalice - stopping"), "warn", 6)
            setCfg("Cake", false)
        end
    end
end

local function cakeStep()
    local _, _, r = getChar()
    if not r then setStatus(L("Chờ hồi sinh...", "Waiting for respawn...")) return end
    if not isSea3() then setStatus(L("Hãy qua Sea 3 (Third Sea)", "Please go to Sea 3 (Third Sea)")) return end
    if CFG.Haki then autoHaki() end
    ensureStanding()

    local boss = findCakeBoss()
    if boss then
        farmAnchor = nil; bringAnchor = nil
        cakeFight(boss)
        return
    end

    if Cake.spawnedAt > 0 then
        if os.clock() - Cake.spawnedAt < 25 then
            setStatus(L("Chờ boss xuất hiện...", "Waiting for the boss..."))
            task.wait(0.3)
            return
        end
        Cake.spawnedAt = 0
        Cake.lastCheck = 0
        notify("Katakuri", L("Không thấy boss - quay lại farm quái", "Boss not found - back to mobs"), "warn")
    end

    local npc = cakeNpcPos()
    if (r.Position - npc).Magnitude > K.FAR_DIST then
        farmAnchor = nil; bringAnchor = nil
        if os.clock() - Cake.lastBossKill < 15 then
            setStatus(L("Chờ game đưa về Cake Land...", "Waiting to return to Cake Land..."))
            task.wait(0.5)
            return
        end
        if not travelTo(npc, "Cake Land", farmRun) then task.wait(1) end
        touchProgress()
        return
    end

    if os.clock() - Cake.lastCheck > 8 then
        local ready = cakeCheck()
        if not ready and Cake.left == nil and STAT.cakeKills >= K.CAKE_NEED then ready = true end
        if ready then
            local ok = cakeSummon()
            if not ok and farmRun() then
                Cake.summonFails += 1
                Cake.lastCheck = os.clock() + 20
                if Cake.summonFails == 3 then
                    notify("Katakuri", L("Gọi cổng chưa được - kiểm tra nút 'Kiểm tra drip_mama'",
                        "Can't open the portal - use the 'Check drip_mama' button"), "warn", 7)
                end
            end
            return
        end
    end

    -- NHIEM VU CAKE LAND: tu nhan, het NV thi nhan tiep (vong lap)
    local qEntry = CFG.Quest and cakeQuestEntry() or nil
    if qEntry then
        updateQuest()
        if needQuest() then
            takeQuestAt(qEntry.npc, qEntry.quest[1], qEntry.quest[2])
            touchProgress()
            return
        end
    end
    local set = CAKE_MOBS
    if qEntry and (Q.state == "active" or assumedActive()) then set = { [qEntry.mob] = true } end

    if os.clock() - STAT.last > 90 then
        touchProgress()
        farmAnchor = nil; bringAnchor = nil
        notify(L("Chống kẹt", "Anti-stuck"), L("Lâu không hạ quái - đổi khu quái khác", "No kills for a while - switching area"), "warn")
        local list = cakeSpots(qEntry and qEntry.mob or nil)
        local p = list[math.random(1, #list)]
        flyTo(CFrame.new(p + Vector3.new(0, CFG.Hover + 4, 0)), CFG.TweenSpeed, farmRun)
        return
    end

    local lastBossChk, lastQChk = 0, 0
    visitNextField("cake", set, L("quái Cake Land", "Cake Land mobs"), function()
        local now = os.clock()
        if now - Cake.lastCheck > 8 then return true end
        if now - lastBossChk > 0.5 then
            lastBossChk = now
            if findCakeBoss() then return true end
        end
        if CFG.Quest and qEntry and now - lastQChk > 0.25 then
            lastQChk = now
            updateQuest()
            if questBreak(qEntry.quest[1], qEntry.quest[2]) then return true end
        end
        return false
    end, function()
        return (os.clock() - Cake.lastCheck > 8) or (findCakeBoss() ~= nil)
            or (CFG.Quest and qEntry ~= nil and needQuest())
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
                    notify(L("Mất kết nối", "Disconnected"), L("Đang vào lại server...", "Rejoining the server..."), "error")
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
local switching = false
local function otherOff(key)
    if CFG[key] then
        switching = true
        setCfg(key, false)
        switching = false
        task.spawn(invoke, "AbandonQuest")   -- bo NV cua che do cu
    end
end
local langRefresh, acRefresh

local function auraOff()
    if CFG.Aura then switching = true; setCfg("Aura", false); switching = false end
end
hooks.Bone = function(v)
    if v then
        otherOff("Cake"); auraOff()
        CFG.LastMode = "Bone"; saveCfg()
        resetQuestState()
        touchProgress()
        setStatus(L("Bắt đầu farm...", "Starting farm..."))
        notify("Auto Farm Bone", L("Đã bắt đầu farm", "Farming started"), "success")
    else
        clearBring(); farmAnchor = nil
        pcall(function() local _, hh = getChar() if hh then allowSeat(hh) end end)
        if not switching then
            setStatus(L("Đã tắt farm", "Farm stopped"))
            notify("Auto Farm Bone", L("Đã dừng farm", "Farming stopped"), "warn")
        end
    end
    if farmBtnRefresh then farmBtnRefresh() end
end
hooks.Cake = function(v)
    if v then
        otherOff("Bone"); auraOff()
        CFG.LastMode = "Cake"; saveCfg()
        cakeReset()
        resetQuestState()
        touchProgress()
        setStatus(L("Bắt đầu farm Katakuri...", "Starting Katakuri farm..."))
        notify("Auto Farm Katakuri", L("Đã bắt đầu farm (", "Farming started (") .. tostring(CFG.CakeBoss) .. ")", "success")
        if CFG.CakeBoss == "Dough King" then
            task.spawn(function()
                if CFG.Cake and not hasChalice() then
                    notify("Dough King", L("Chưa thấy Sweet Chalice - vẫn farm quái nhưng sẽ dừng khi cần gọi boss",
                        "No Sweet Chalice found - will farm mobs but stop when it's time to summon"), "warn", 7)
                end
            end)
        end
    else
        clearBring(); farmAnchor = nil
        pcall(function() local _, hh = getChar() if hh then allowSeat(hh) end end)
        Cake.spawnedAt = 0
        if not switching then
            setStatus(L("Đã tắt farm Katakuri", "Katakuri farm stopped"))
            notify("Auto Farm Katakuri", L("Đã dừng farm", "Farming stopped"), "warn")
        end
    end
    if farmBtnRefresh then farmBtnRefresh() end
end
hooks.Aura = function(v)
    if v then
        otherOff("Bone"); otherOff("Cake")
        resetQuestState(); touchProgress()
        setStatus(L("Bắt đầu farm Aura...", "Starting Aura farm..."))
        notify("Aura", L("Đã bật farm quái Aura", "Mob Aura farm on"), "success")
    else
        clearBring(); farmAnchor = nil
        pcall(function() local _, hh = getChar() if hh then allowSeat(hh) end end)
        if not switching then
            setStatus(L("Đã tắt farm Aura", "Aura farm stopped"))
            notify("Aura", L("Đã dừng", "Stopped"), "warn")
        end
    end
end
K.FXCLASS = { ParticleEmitter = true, Trail = true, Beam = true, Fire = true, Smoke = true, Sparkles = true }
hooks.NoFX = function(v)
    if K.fxConn then pcall(function() K.fxConn:Disconnect() end); K.fxConn = nil end
    if v then
        K.fxConn = Workspace.DescendantAdded:Connect(function(o)
            if K.FXCLASS[o.ClassName] then pcall(function() o.Enabled = false end) end
        end)
        task.spawn(function()
            local n = 0
            for _, o in ipairs(Workspace:GetDescendants()) do
                if K.FXCLASS[o.ClassName] then pcall(function() o.Enabled = false end) end
                n += 1
                if n % 400 == 0 then task.wait() end
            end
        end)
    end
    notify(L("Hiệu ứng đánh", "Attack FX"), v and L("Đã tắt hiệu ứng (tắt công tắc không bật lại hiệu ứng cũ)", "Effects off (turning off won't restore old ones)")
        or L("Đã tắt chế độ", "Mode off"), "info")
end
hooks.Sky = function(v)
    notify(L("Đứng trên trời", "Sky mode"), v and L("Đã bật - đứng cao đánh quái", "On - attacking from high above") or L("Đã tắt", "Off"), "info")
end
hooks.Bring = function(v) if not v then clearBring() end end
hooks.AutoClick = function(v)
    if acRefresh then pcall(acRefresh, true) end
    notify("Auto Click", v and L("Đã bật - tự đánh nhanh, không cần bật farm", "On - fast attacking, no farm needed")
        or L("Đã tắt", "Off"), v and "success" or "warn")
end
hooks.NoRender = function(v)
    pcall(function() RunService:Set3dRenderingEnabled(not v) end)
    notify(L("Render 3D", "3D rendering"), v and L("Đã tắt render 3D (tiết kiệm GPU)", "3D rendering off (saves GPU)")
        or L("Đã bật lại render 3D", "3D rendering back on"), "info")
end
hooks.Rejoin = function(v) notify("Auto Rejoin", v and L("Đã bật", "Enabled") or L("Đã tắt", "Disabled"), "info") end
hooks.Safe = function(v)
    notify(L("An toàn", "Safety"), v and L("Đã bật - máu thấp sẽ bay lên cao", "On - low HP sends you high up") or L("Đã tắt", "Off"), "info")
end
hooks.Dodge = function(v)
    notify(L("Né skill", "Dodge"), v and L("Đã bật - boss tung skill sẽ bay lên cao né", "On - flying high when bosses cast skills")
        or L("Đã tắt", "Off"), "info")
end
hooks.HUD = function(v) hudFrame.Visible = v end
hooks.Lang = function()
    applyLang()
    if langRefresh then langRefresh() end
    notify("KIÊN 94", L("Đã chuyển sang Tiếng Việt", "Switched to English"), "info", 2.5)
end

local notSea3 = not isSea3()
Loader.step(62, notSea3 and L("Cảnh báo: chưa ở Sea 3", "Warning: not in Sea 3") or L("Đã xác nhận Sea 3", "Sea 3 confirmed"), 0.15)
Loader.step(72, L("Tải cài đặt...", "Loading settings..."), 0.1)

-- ====== UI v13: nho gon, chia tab, o tim kiem, tab dinh vi bai quai ======
local openMain, closeMain

-- bo dau tieng Viet de tim kiem go "ne skill", "gom quai"... cung ra
local VNMAP = {}
do
    local groups = {
        a = "àáạảãâầấậẩẫăằắặẳẵÀÁẠẢÃÂẦẤẬẨẪĂẰẮẶẲẴ",
        e = "èéẹẻẽêềếệểễÈÉẸẺẼÊỀẾỆỂỄ",
        i = "ìíịỉĩÌÍỊỈĨ",
        o = "òóọỏõôồốộổỗơờớợởỡÒÓỌỎÕÔỒỐỘỔỖƠỜỚỢỞỠ",
        u = "ùúụủũưừứựửữÙÚỤỦŨƯỪỨỰỬỮ",
        y = "ỳýỵỷỹỲÝỴỶỸ",
        d = "đĐ",
    }
    for base, chars in pairs(groups) do
        for _, cp in utf8.codes(chars) do VNMAP[utf8.char(cp)] = base end
    end
end
local function norm(s)
    s = string.gsub(tostring(s or ""), utf8.charpattern, function(c) return VNMAP[c] end)
    return string.lower(s)
end

local function buildUI()
    local main, floatBtn, menuOpen
    local FPS = 60
    local orderCounter = 0
    local function nextOrder() orderCounter += 1 return orderCounter end
    local cycleSyncs = {}
    local items = {}
    local curTab = 1

    local W, H = 244, 340
    main = make("Frame", { Name = "Main", AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0.5, 0, 0.5, 0), Size = UDim2.fromOffset(W, H),
        BackgroundColor3 = BG, BorderSizePixel = 0, ClipsDescendants = true, Visible = false }, g)
    corner(main, 8)
    stroke(main, RED, 1, 0.35)
    local uiScale = make("UIScale", { Scale = 1 }, main)
    pcall(function()
        local vp = Workspace.CurrentCamera.ViewportSize
        uiScale.Scale = math.clamp(math.min(vp.X / (W + 20), vp.Y / (H + 20)), 0.55, 1)
    end)

    -- tieu de (keo de di chuyen)
    local title = make("Frame", { Size = UDim2.new(1, 0, 0, 24), BackgroundColor3 = PANEL, BorderSizePixel = 0 }, main)
    make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 0), Size = UDim2.new(1, -36, 1, 0),
        Text = "KIÊN 94", TextColor3 = TXT, Font = Enum.Font.GothamBold, TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left }, title)
    local closeBtn = make("TextButton", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -4, 0.5, 0),
        Size = UDim2.fromOffset(20, 18), BackgroundColor3 = ROW, Text = "X", TextColor3 = SUB,
        Font = Enum.Font.GothamBold, TextSize = 10 }, title)
    corner(closeBtn, 4)
    local dragging, dragStart, startPos = false, nil, nil
    title.InputBegan:Connect(function(i)
        if isPress(i) then dragging = true; dragStart = i.Position; startPos = main.Position end
    end)
    keep(UIS.InputChanged:Connect(function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            local d = i.Position - dragStart
            main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
        end
    end))
    keep(UIS.InputEnded:Connect(function(i) if isPress(i) then dragging = false end end))

    -- o tim kiem
    local searchBox = make("TextBox", { Position = UDim2.fromOffset(6, 28), Size = UDim2.new(1, -12, 0, 22),
        BackgroundColor3 = ROW, Text = "", PlaceholderText = "", PlaceholderColor3 = SUB, TextColor3 = TXT,
        Font = Enum.Font.Gotham, TextSize = 11, ClearTextOnFocus = false,
        TextXAlignment = Enum.TextXAlignment.Left }, main)
    corner(searchBox, 5)
    make("UIPadding", { PaddingLeft = UDim.new(0, 7), PaddingRight = UDim.new(0, 7) }, searchBox)
    local function setPlaceholder() searchBox.PlaceholderText = L("🔍 Tìm chức năng...", "🔍 Search features...") end
    setPlaceholder()

    -- thanh tab
    local tabBar = make("Frame", { Position = UDim2.fromOffset(6, 54), Size = UDim2.new(1, -12, 0, 20),
        BackgroundTransparency = 1 }, main)
    local TABS = { { "Farm", "Farm" }, { "Đánh", "Combat" }, { "Bãi quái", "Fields" }, { "Cài đặt", "Settings" } }
    local tabBtns = {}

    -- trang thai + dong chan doan
    footStatus = make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 77),
        Size = UDim2.new(1, -16, 0, 12), Text = "", TextColor3 = TXT, Font = Enum.Font.GothamMedium,
        TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, main)
    local dbgLbl = make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 89),
        Size = UDim2.new(1, -16, 0, 11), Text = "", TextColor3 = SUB, Font = Enum.Font.Gotham,
        TextSize = 9, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, main)

    local list = make("ScrollingFrame", { Position = UDim2.fromOffset(6, 104), Size = UDim2.new(1, -12, 1, -110),
        BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 2, ScrollBarImageColor3 = RED,
        AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new() }, main)
    make("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, list)
    make("UIPadding", { PaddingRight = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4) }, list)

    -- loc: dang tim kiem -> hien moi chuc nang khop o MOI tab; khong thi hien theo tab dang chon
    local function applyFilter()
        local q = norm(searchBox.Text)
        q = string.gsub(q, "^%s+", ""); q = string.gsub(q, "%s+$", "")
        for _, it in ipairs(items) do
            if q ~= "" then
                it.f.Visible = (not it.section) and (string.find(it.t, q, 1, true) ~= nil)
            else
                it.f.Visible = (it.tab == curTab)
            end
        end
    end
    local function selectTab(i)
        curTab = i
        for k, b in ipairs(tabBtns) do
            b.BackgroundColor3 = (k == i) and RED or ROW
            b.TextColor3 = (k == i) and WHITE or SUB
        end
        list.CanvasPosition = Vector2.new(0, 0)
        applyFilter()
    end
    for i, t in ipairs(TABS) do
        local n = #TABS
        local b = make("TextButton", { Position = UDim2.new((i - 1) / n, (i == 1) and 0 or 1, 0, 0),
            Size = UDim2.new(1 / n, (i == 1 or i == n) and -1 or -2, 1, 0), BackgroundColor3 = ROW,
            Text = "", TextColor3 = SUB, Font = Enum.Font.GothamBold, TextSize = 10, AutoButtonColor = false }, tabBar)
        corner(b, 5)
        bind(b, t[1], t[2])
        tabBtns[i] = b
        b.Activated:Connect(function() selectTab(i) end)
    end
    searchBox:GetPropertyChangedSignal("Text"):Connect(applyFilter)

    local function reg(frame, vi, en, extra, section)
        items[#items + 1] = { f = frame, tab = curTab, section = section, t = norm(vi .. " " .. en .. " " .. (extra or "")) }
    end
    local function newRow(vi, en, extra)
        local r = make("Frame", { Size = UDim2.new(1, 0, 0, 24), BackgroundColor3 = ROW, BorderSizePixel = 0,
            LayoutOrder = nextOrder() }, list)
        corner(r, 5)
        reg(r, vi, en, extra)
        return r
    end
    local function rowLabel(r, vi, en, w)
        local l = make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(7, 0),
            Size = UDim2.new(1, w or -42, 1, 0), Text = "", TextColor3 = TXT, Font = Enum.Font.Gotham,
            TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, r)
        bind(l, vi, en)
        return l
    end
    local function addSection(vi, en)
        local l = make("TextLabel", { Size = UDim2.new(1, 0, 0, 14), BackgroundTransparency = 1, Text = "",
            TextColor3 = REDHI, Font = Enum.Font.GothamBold, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Left,
            LayoutOrder = nextOrder() }, list)
        bind(l, vi, en)
        reg(l, vi, en, nil, true)
    end
    local function addToggle(vi, en, key)
        local r = newRow(vi, en)
        rowLabel(r, vi, en, -42)
        local sw = make("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0),
            Size = UDim2.fromOffset(26, 14), BackgroundColor3 = OFF, BorderSizePixel = 0 }, r)
        corner(sw, 7)
        local knob = make("Frame", { Size = UDim2.fromOffset(10, 10), Position = UDim2.fromOffset(2, 2),
            BackgroundColor3 = WHITE, BorderSizePixel = 0 }, sw)
        corner(knob, 5)
        local function sync()
            local on = CFG[key] == true
            tween(sw, 0.12, { BackgroundColor3 = on and RED or OFF })
            tween(knob, 0.12, { Position = on and UDim2.fromOffset(14, 2) or UDim2.fromOffset(2, 2) })
        end
        syncs[key] = sync
        sync()
        local btn = make("TextButton", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = "" }, r)
        btn.Activated:Connect(function() setCfg(key, not CFG[key]) end)
    end
    -- nut bam doi gia tri (xoay vong): opts = { {gia tri, "vi", "en"}, ... }
    local function addCycle(vi, en, key, opts)
        local extra = ""
        for _, o in ipairs(opts) do extra = extra .. " " .. o[2] .. " " .. o[3] end
        local r = newRow(vi, en, extra)
        rowLabel(r, vi, en, -92)
        local b = make("TextButton", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -4, 0.5, 0),
            Size = UDim2.fromOffset(80, 18), BackgroundColor3 = RED, Text = "", TextColor3 = WHITE,
            Font = Enum.Font.GothamMedium, TextSize = 10, AutoButtonColor = true }, r)
        corner(b, 4)
        local function sync()
            for _, o in ipairs(opts) do
                if CFG[key] == o[1] then b.Text = L(o[2], o[3]) return end
            end
            b.Text = tostring(CFG[key])
        end
        syncs[key] = sync
        cycleSyncs[#cycleSyncs + 1] = sync
        sync()
        b.Activated:Connect(function()
            local idx = 0
            for i, o in ipairs(opts) do if CFG[key] == o[1] then idx = i end end
            setCfg(key, opts[idx % #opts + 1][1])
        end)
    end
    local function addButton(vi, en, fn)
        local b = make("TextButton", { Size = UDim2.new(1, 0, 0, 24), BackgroundColor3 = ROWHOV, Text = "",
            TextColor3 = TXT, Font = Enum.Font.Gotham, TextSize = 11, AutoButtonColor = true,
            LayoutOrder = nextOrder() }, list)
        corner(b, 5)
        bind(b, vi, en)
        reg(b, vi, en)
        b.Activated:Connect(function() pcall(fn) end)
    end
    langRefresh = function()
        for _, f in ipairs(cycleSyncs) do pcall(f) end
        setPlaceholder()
    end

    -- ===== TAB 1: FARM =====
    curTab = 1
    addSection("CHẾ ĐỘ FARM (1 chế độ)", "FARM MODE (one at a time)")
    addToggle("Auto Farm Bone", "Auto Farm Bone", "Bone")
    addToggle("Auto Farm Katakuri", "Auto Farm Katakuri", "Cake")
    addToggle("Farm Quái Aura", "Mob Aura Farm", "Aura")
    addSection("BONE", "BONE")
    addToggle("Tự nhận nhiệm vụ (lặp mãi)", "Auto quest (endless)", "Quest")
    addButton("Ép nhận lại nhiệm vụ ngay", "Force re-take quest now", function()
        Q.state = "none"; Q.killsAt = nil; QA.untilT = 0; QA.untilKills = 0
        lastQuestTry = 0; questFails = 0; remoteBad = 0; K.remoteFailAt = -100
        notify(L("Nhiệm vụ", "Quest"), farming() and L("Sẽ nhận lại ngay", "Will re-take right away")
            or L("Hãy bật Auto Farm", "Turn Auto Farm on"), "info")
    end)
    addToggle("Tự đi thuyền tới Haunted Castle", "Auto sail to castle", "Boat")
    addToggle("Auto Random Bone (≥50)", "Auto Random Bone (50+)", "RandomBone")
    addSection("KATAKURI", "KATAKURI")
    addCycle("Boss", "Boss", "CakeBoss", { { "Cake Prince", "Cake Prince", "Cake Prince" }, { "Dough King", "Dough King", "Dough King" } })
    addToggle("Lặp lại sau khi hạ boss", "Repeat after boss", "CakeRepeat")

    -- ===== TAB 2: DANH =====
    curTab = 2
    addSection("ĐÁNH", "ATTACK")
    addCycle("Vũ khí", "Weapon", "Weapon", { { "Melee", "Võ", "Melee" }, { "Sword", "Kiếm", "Sword" } })
    addToggle("Fast Attack", "Fast Attack", "Fast")
    addToggle("Auto Click (không cần farm)", "Auto Click (no farm)", "AutoClick")
    addToggle("Auto Haki", "Auto Haki", "Haki")
    addToggle("Auto Skill Z X C V", "Auto Skill Z X C V", "AutoSkill")
    addToggle("Auto V3 (phím T)", "Auto V3 (key T)", "AutoV3")
    addToggle("Auto V4 (phím Y)", "Auto V4 (key Y)", "AutoV4")
    addSection("GOM QUÁI / VỊ TRÍ ĐỨNG", "BRING / POSITION")
    addToggle("Gom quái", "Bring mobs", "Bring")
    addToggle("Đứng trên trời đánh", "Attack from the sky", "Sky")
    addToggle("Tắt hiệu ứng đánh", "Hide attack effects", "NoFX")
    addSection("AN TOÀN", "SAFETY")
    addToggle("Hồi máu khi máu thấp", "Retreat on low HP", "Safe")
    addToggle("Né skill boss", "Dodge boss skills", "Dodge")
    addToggle("Né cả quái thường", "Dodge normal mobs", "DodgeMobs")
    addSection("CHỈ SỐ", "STATS")
    addToggle("Tự cộng điểm", "Auto stats", "AutoStats")
    addCycle("Cộng vào", "Add to", "StatPoint", {
        { "Melee", "Melee", "Melee" }, { "Defense", "Defense", "Defense" }, { "Sword", "Kiếm", "Sword" },
        { "Gun", "Súng", "Gun" }, { "Demon Fruit", "Trái", "Fruit" } })

    -- ===== TAB 3: BAI QUAI (dinh vi) =====
    curTab = 3
    addSection("ĐỊNH VỊ BÃI FARM", "FARM FIELD LOCATOR")
    addButton("Quét quanh lâu đài (tự học bãi)", "Scan around castle (learn fields)", function() if travelScanNow then travelScanNow() end end)
    addButton("Lưu bãi tại vị trí đang đứng", "Save field at my position", function() K.addHere() end)
    addButton("Xóa hết bãi đã lưu / đã học", "Clear saved / learned fields", function() K.clearFields() end)
    addButton("Bay tới khu quái Bone", "Fly to Bone area", function() if travelFlyNow then travelFlyNow() end end)
    addSection("DANH SÁCH BÃI (bấm để bay tới)", "FIELD LIST (tap to fly there)")
    local dynTab = curTab
    local function rebuildFields()
        for i = #items, 1, -1 do
            if items[i].dyn then items[i].f:Destroy(); table.remove(items, i) end
        end
        local fl = K.sortedFields()
        if #fl == 0 then
            local l = make("TextLabel", { Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1,
                Text = L("Chưa có bãi nào. Bật farm hoặc bấm 'Quét quanh lâu đài' để tự học.",
                         "No fields yet. Start farming or press 'Scan around castle'."),
                TextColor3 = SUB, Font = Enum.Font.Gotham, TextSize = 10, TextWrapped = true,
                TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 100000 }, list)
            items[#items + 1] = { f = l, tab = dynTab, dyn = true, t = "bai quai vi tri danh sach" }
        end
        for i, f in ipairs(fl) do
            local row = make("Frame", { Size = UDim2.new(1, 0, 0, 24), BackgroundColor3 = ROW, BorderSizePixel = 0,
                LayoutOrder = 100000 + i }, list)
            corner(row, 5)
            local cur = (K.curField == f) and farming()
            local tag = (f.src == "custom") and "★" or "•"
            local btn = make("TextButton", { BackgroundTransparency = 1, Size = UDim2.new(1, (f.src == "custom") and -26 or 0, 1, 0),
                Position = UDim2.fromOffset(0, 0), Text = string.format("%s%s %d: %d, %d, %d  %s", cur and "▶" or "", tag, i,
                    math.floor(f.pos.X), math.floor(f.pos.Y), math.floor(f.pos.Z), f.name or ""),
                TextColor3 = cur and REDHI or TXT, Font = Enum.Font.Gotham, TextSize = 10,
                TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, row)
            make("UIPadding", { PaddingLeft = UDim.new(0, 7) }, btn)
            btn.Activated:Connect(function() if travelFieldNow then travelFieldNow(f) end end)
            if f.src == "custom" then
                local x = make("TextButton", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -4, 0.5, 0),
                    Size = UDim2.fromOffset(18, 16), BackgroundColor3 = ROWHOV, Text = "X", TextColor3 = SUB,
                    Font = Enum.Font.GothamBold, TextSize = 9 }, row)
                corner(x, 4)
                x.Activated:Connect(function() K.removeField(f) end)
            end
            items[#items + 1] = { f = row, tab = dynTab, dyn = true, t = "bai quai vi tri danh sach " .. norm(f.name or "") }
        end
        applyFilter()
    end

    -- ===== TAB 4: CAI DAT =====
    curTab = 4
    addSection("DI CHUYỂN (tắt farm trước)", "TRAVEL (farm off)")
    addButton("Đi thuyền tới Haunted Castle", "Sail to Haunted Castle", function() if travelBoatNow then travelBoatNow() end end)
    addButton("Đi tới Cake Land", "Go to Cake Land", function() if travelCakeNow then travelCakeNow() end end)
    addSection("CÀI ĐẶT", "SETTINGS")
    addCycle("Ngôn ngữ", "Language", "Lang", { { "vi", "Tiếng Việt", "Tiếng Việt" }, { "en", "English", "English" } })
    addToggle("Thông báo", "Notifications", "Notify")
    addToggle("Thanh trạng thái trên", "Top status bar", "HUD")
    addToggle("Tự vào lại khi mất kết nối", "Auto rejoin", "Rejoin")
    addToggle("Tự bật farm khi vào game", "Auto start", "AutoStart")
    addToggle("Giảm lag", "Reduce lag", "Lag")
    addToggle("Tắt render 3D", "Disable 3D render", "NoRender")
    addButton("Dừng và tắt script", "Stop and unload", function() if stopAll then stopAll() end end)

    selectTab(1)
    task.spawn(function()
        local shownVer, shownCur = -1, nil
        while alive do
            task.wait(0.5)
            local cur = farming() and K.curField or nil
            if K.fieldsVer ~= shownVer or (curTab == 3 and cur ~= shownCur) then
                shownVer, shownCur = K.fieldsVer, cur
                pcall(rebuildFields)
            end
        end
    end)

    local function setOpen(v)
        menuOpen = v
        main.Visible = v
    end
    openMain = function() setOpen(true) end
    closeMain = function() setOpen(false) end
    closeBtn.Activated:Connect(closeMain)
    keep(UIS.InputBegan:Connect(function(i, gp)
        if not gp and i.KeyCode == Enum.KeyCode.RightShift then setOpen(not menuOpen) end
    end))

    floatBtn = make("TextButton", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0),
        Size = UDim2.fromOffset(30, 30), BackgroundColor3 = BG, Text = "K94", TextColor3 = WHITE,
        Font = Enum.Font.GothamBold, TextSize = 10, AutoButtonColor = true, ZIndex = 120 }, g)
    corner(floatBtn, 15)
    local floatStroke = stroke(floatBtn, RED, 2, 0)
    floatBtn.Activated:Connect(function() setOpen(not menuOpen) end)

    -- thong ke + chan doan
    refreshStats = function()
        local mode
        if CFG.Bone then mode = "BONE" elseif CFG.Cake then mode = "KATAKURI"
        elseif CFG.Aura then mode = "AURA" elseif CFG.AutoClick then mode = "AUTO CLICK"
        else mode = L("NGHỈ", "IDLE") end
        pcall(function()
            local txt = string.format("%s | %s %d | NV %d | Bones +%d | %s", mode, L("Quái", "Kills"),
                STAT.kills, STAT.quests, STAT.bonesGain, fmtTime(STAT.farmSecs + STAT.cakeSecs))
            if CFG.Bone then
                local set, tname = questTarget()
                local _, _, r = getChar()
                local alivesN = r and countMobs(r.Position, 1e6, set) or 0
                txt = string.format("NV:%s %s/%s | %s | %s:%d | %s:%d", tostring(Q.state), tostring(Q.a or "-"),
                    tostring(Q.b or "-"), tostring(tname or "all"), L("quái", "mobs"), alivesN, L("bãi", "fields"), #K.fields)
            end
            dbgLbl.Text = txt
        end)
    end

    keep(RunService.RenderStepped:Connect(function(dt)
        FPS = FPS * 0.92 + (1 / math.max(dt, 1e-3)) * 0.08
        local on = farming()
        floatStroke.Color = on and RED or OFF
        hudDot.BackgroundColor3 = on and RED or OFF
    end))

    task.spawn(function()
        while alive do
            task.wait(0.5)
            pcall(function()
                local mode = CFG.Bone and "BONE" or (CFG.Cake and "KATAKURI" or (CFG.Aura and "AURA"
                    or (CFG.AutoClick and "AUTO CLICK" or L("NGHỈ", "IDLE"))))
                hudSub.Text = string.format("%s  |  FPS %d  |  %s", mode, math.floor(FPS + 0.5),
                    fmtTime(STAT.farmSecs + STAT.cakeSecs))
            end)
        end
    end)
end

buildUI()

-- ====== NUT DI CHUYEN THU CONG ======
local travelToken = 0
local function runTravel(name, fn)
    if farming() then
        notify(L("Di chuyển", "Travel"), L("Hãy tắt Auto Farm trước", "Turn Auto Farm off first"), "warn")
        return
    end
    if travelBusy then
        travelBusy = false   -- bam lan nua = huy
        notify(L("Di chuyển", "Travel"), L("Đã huỷ di chuyển", "Travel cancelled"), "info")
        return
    end
    travelBusy = true
    travelToken += 1
    local tok = travelToken
    local function run() return alive and travelBusy and travelToken == tok end
    task.spawn(function()
        local ok, err = pcall(fn, run)
        if not ok then
            setStatus(L("Lỗi: ", "Error: ") .. tostring(err))
            notify(L("Lỗi di chuyển", "Travel error"), tostring(err), "error")
        end
        if travelToken == tok then travelBusy = false end
    end)
end

travelBoatNow = function()
    runTravel("boat", function(run)
        if travelToCastle(run) then
            flyTo(K.QUEST_NPC + Vector3.new(0, 4, 3), CFG.TweenSpeed, run)
            setStatus(L("Đã tới Haunted Castle", "Arrived at Haunted Castle"))
            notify(L("Di chuyển", "Travel"), L("Đã tới Haunted Castle", "Arrived at Haunted Castle"), "success")
        end
    end)
end
travelFlyNow = function()
    runTravel("fly", function(run)
        setStatus(L("Đang bay tới khu quái...", "Flying to the mob area..."))
        if flyTo(K.MOB_SPOT, CFG.TweenSpeed, run) then
            setStatus(L("Đã tới khu quái", "Arrived at the mob area"))
            notify(L("Di chuyển", "Travel"), L("Đã tới khu quái", "Arrived at the mob area"), "success")
        end
    end)
end
travelCakeNow = function()
    runTravel("cake", function(run)
        local pos = cakeNpcPos()
        setStatus(L("Đang đi tới Cake Land...", "Heading to Cake Land..."))
        travelTo(pos, "Cake Land", run)
        if run() then
            if flyTo(CFrame.new(pos + Vector3.new(0, 3, 4)), CFG.TweenSpeed, run) then
                setStatus(L("Đã tới drip_mama", "Arrived at drip_mama"))
                notify(L("Di chuyển", "Travel"), L("Đã tới drip_mama (Cake Land)", "Arrived at drip_mama (Cake Land)"), "success")
            end
        end
    end)
end

-- ====== DI TOI BAI / QUET BAI (thu cong) ======
travelFieldNow = function(f)
    runTravel("field", function(run)
        setStatus(L("Đang bay tới bãi quái...", "Flying to the mob field..."))
        travelTo(f.pos, f.region == "cake" and "Cake Land" or "Haunted Castle", run)
        if run() and flyTo(CFrame.new(f.pos + Vector3.new(0, CFG.Hover, 0)), CFG.TweenSpeed, run) then
            setStatus(L("Đã tới bãi quái", "Arrived at the mob field"))
            notify(L("Di chuyển", "Travel"), L("Đã tới bãi quái", "Arrived at the mob field"), "success")
        end
    end)
end
-- quet quanh khu dang dung (Cake Land neu o gan do, khong thi Haunted Castle) de tu hoc bai
travelScanNow = function()
    runTravel("scan", function(run)
        local _, _, r = getChar()
        local region = (r and (r.Position - K.CAKE_CENTER).Magnitude < 1500) and "cake" or "bone"
        local center = (region == "cake") and K.CAKE_CENTER or K.QUEST_NPC.Position
        travelTo(center, region == "cake" and "Cake Land" or "Haunted Castle", run)
        local before = #K.fields
        local pts = K.SWEEP[region]
        for i, o in ipairs(pts) do
            if not run() then return end
            setStatus(string.format(L("Quét bãi %d/%d...", "Scanning %d/%d..."), i, #pts))
            flyTo(CFrame.new(center + o), CFG.TweenSpeed, run)
            local t0 = os.clock()
            while run() and os.clock() - t0 < 1.0 do task.wait(0.05) end
        end
        setStatus(L("Quét xong", "Scan done"))
        notify(L("Bãi quái", "Mob field"), L("Quét xong, học thêm ", "Scan done, learned ") .. (#K.fields - before) .. L(" bãi", " fields"), "success")
    end)
end
-- ====== CAC VONG LAP NEN ======
task.spawn(function()
    while alive do
        task.wait(0.1)
        local step, label
        if CFG.Bone then
            runMode = "Bone"; step = farmStep; label = "farm Bone"
        elseif CFG.Cake then
            runMode = "Cake"; step = cakeStep; label = "farm Katakuri"
        elseif CFG.Aura then
            runMode = "Aura"; step = auraStep; label = "farm Aura"
        end
        if step then
            local ok, err = pcall(step)
            if not ok then
                setStatus(L("Lỗi: ", "Error: ") .. tostring(err))
                notify(L("Lỗi ", "Error ") .. label, tostring(err), "error")
                task.wait(0.5)
            end
        end
    end
end)

-- fast attack (danh song song nhieu luot; Auto Click danh duoc ca khi khong farm)
task.spawn(function()
    while alive do
        if (CFG.Fast and farming()) or CFG.AutoClick then
            task.spawn(function() pcall(fastAttackOnce) end)
        end
        task.wait(1 / math.max(CFG.AttackRate, 1))
    end
end)

-- Auto Click: tu cam vu khi + bam danh khi KHONG farm (khi farm thi vong farm da tu danh)
task.spawn(function()
    while alive do
        task.wait(0.1)
        if CFG.AutoClick and not farming() then
            pcall(function()
                local c = getChar()
                if not c then return end
                if CFG.Haki then autoHaki() end
                local tool = equip()
                if tool and tool.Parent == c then tool:Activate() end
            end)
        end
    end
end)

-- Auto Skill: Z X C V khi dang farm va co quai o gan
task.spawn(function()
    local keys = { Enum.KeyCode.Z, Enum.KeyCode.X, Enum.KeyCode.C, Enum.KeyCode.V }
    while alive do
        task.wait(1)
        if CFG.AutoSkill and farming() and VIM then
            pcall(function()
                local c, _, r = getChar()
                if not c or not c:FindFirstChildOfClass("Tool") then return end
                local folder = Workspace:FindFirstChild("Enemies")
                local near = false
                if folder then
                    for _, e in ipairs(folder:GetChildren()) do
                        local er = e:FindFirstChild("HumanoidRootPart")
                        local eh = e:FindFirstChildOfClass("Humanoid")
                        if er and eh and eh.Health > 0 and (er.Position - r.Position).Magnitude <= 45 then near = true break end
                    end
                end
                if not near then return end
                for _, k in ipairs(keys) do
                    if not (alive and CFG.AutoSkill) or dodgeActive() then break end
                    VIM:SendKeyEvent(true, k, false, game)
                    task.wait(0.06)
                    VIM:SendKeyEvent(false, k, false, game)
                    task.wait(0.35)
                end
            end)
        end
    end
end)

-- Auto V3 / V4 (phim T = ky nang toc V3, phim Y = thuc tinh V4 khi day nang luong)
task.spawn(function()
    local lastV3, lastV4 = 0, 0
    local function tap(k)
        VIM:SendKeyEvent(true, k, false, game)
        task.wait(0.05)
        VIM:SendKeyEvent(false, k, false, game)
    end
    while alive do
        task.wait(0.5)
        if (CFG.AutoV3 or CFG.AutoV4) and farming() and VIM and not dodgeActive() then
            pcall(function()
                local c = getChar()
                if not c then return end
                local now = os.clock()
                if CFG.AutoV4 and now - lastV4 > 6 then
                    local en, tr = c:FindFirstChild("RaceEnergy"), c:FindFirstChild("RaceTransformed")
                    local full = en and type(en.Value) == "number" and en.Value >= 1
                    local on = tr and tr.Value == true
                    if full and not on then lastV4 = now; tap(Enum.KeyCode.Y) end
                end
                if CFG.AutoV3 and now - lastV3 > 20 then
                    lastV3 = now
                    tap(Enum.KeyCode.T)
                end
            end)
        end
    end
end)

-- Auto Stats
task.spawn(function()
    while alive do
        task.wait(3)
        if CFG.AutoStats then
            pcall(function()
                local pts
                pcall(function() pts = LP.Data.Points.Value end)
                if type(pts) == "number" and pts > 0 then invoke("AddPoint", CFG.StatPoint, pts) end
            end)
        end
    end
end)

task.spawn(function()
    while alive do
        task.wait(1)
        if CFG.Lag then applyLag() elseif lagDone then removeLag() end
    end
end)

-- thoi gian farm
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

-- theo doi NV nen (ke ca luc dang di chuyen)
task.spawn(function()
    while alive do
        task.wait(0.3)
        if CFG.Bone or CFG.Cake then pcall(updateQuest) end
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
                notify("Bone", L("Đã kiếm được +", "Earned +") .. STAT.bonesGain .. " Bones", "success")
            end
        end
        STAT.bonesNow = res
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
    CFG.Bone = false
    CFG.Cake = false
    CFG.Aura = false
    CFG.AutoClick = false
    if K.fxConn then pcall(function() K.fxConn:Disconnect() end) end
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

setStatus(L("Sẵn sàng - bật Auto Farm Bone, Katakuri hoặc Aura", "Ready - enable Bone, Katakuri or Aura farm"))
Loader.step(94, L("Khởi động các tiến trình...", "Starting background tasks..."), 0.1)
Loader.finish()

-- ====== MO MENU + THONG BAO CHAO ======
if openMain then openMain() end
notify("KIÊN 94", L("Script đã sẵn sàng! RightShift để ẩn / hiện menu", "Script ready! RightShift hides / shows the menu"), "success", 5)
if notSea3 then
    task.delay(0.6, function()
        notify(L("Cảnh báo", "Warning"), L("Bạn chưa ở Sea 3 - hãy qua Third Sea để farm", "You're not in Sea 3 - go to the Third Sea to farm"), "warn", 6)
    end)
end
if not Net then
    task.delay(1.2, function()
        notify("Fast Attack", L("Không thấy Net - đang dùng Activate() dự phòng", "Net not found - using Activate() fallback"), "warn", 6)
    end)
end
if CFG.NoRender then hooks.NoRender(true) end
if CFG.NoFX then hooks.NoFX(true) end
if CFG.AutoStart then
    task.delay(1.5, function()
        if alive then
            notify("Auto Start", L("Tự động bật farm sau 3 giây...", "Auto-starting farm in 3 seconds..."), "info", 3)
            task.wait(3)
            if alive then setCfg(CFG.LastMode == "Cake" and "Cake" or "Bone", true) end
        end
    end)
end
