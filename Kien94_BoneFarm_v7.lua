--[[ KIÊN 94 · GOLD EDITION v7 — Bone + Katakuri Farm (Blox Fruits · Sea 3)
  Thay đổi so với v6:
   - GOM QUÁI THÔNG MINH: quái gom không được (bị server kéo ngược) -> bay tới đánh 1 cái -> rồi gom lại
   - SỬA LỖI ĐAM: quái đã gom về nhưng đánh KHÔNG MẤT MÁU (lệch vị trí với server) -> tự phát hiện,
     trả về vị trí thật, đánh trực tiếp tới khi mất máu rồi mới gom lại
   - Auto Quest chạy vòng lặp liên tục (có đồng hồ kill + đọc GUI nhiều nguồn, không bao giờ kẹt "đang làm NV")
   - Hành trình thuyền / bay có kiểm tra điểm đến, tự thử lại, luôn có đường bay dự phòng
   - Fast Attack nhanh hơn (nhiều luồng song song) + tuỳ chỉnh tốc độ / tầm / số mục tiêu
   - Auto Skill: bật/tắt từng phím Z X C V, độ trễ, tầm, số quái tối thiểu, chỉ đánh boss
   - NÉ SKILL TRƯỚC: bắt đúng lúc quái / boss bắt đầu tung skill (và đoán nhịp boss) -> bay lên cao trước khi dính đòn
   - Menu vàng đen gọn nhẹ, mượt, kéo thả được. Đã bỏ RADAR.
   - RightShift: ẩn / hiện menu ]]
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

-- ====== CÀI ĐẶT (có lưu file) ======
K.SAVE_FILE = "Kien94_BoneFarm_v7.json"
local CFG = {
    -- chế độ
    Bone = false, Cake = false, LastMode = "Bone", AutoStart = false,
    -- farm
    Quest = true, Haki = true, Boat = true, Safe = true, SafeHP = 30, Hover = 18,
    -- gom quái
    Bring = true, SmartBring = true, GhostFix = true, GhostTime = 1.6, BringSpeed = 140,
    -- fast attack (spam đánh)
    Fast = true, AttackRate = 45, AttackRange = 65, AttackMax = 12, AttackThreads = 3, Weapon = "Melee",
    -- auto skill (spam skill)
    AutoSkill = false, SkillZ = true, SkillX = true, SkillC = true, SkillV = true,
    SkillDelay = 0.35, SkillRange = 50, SkillMinMobs = 1, SkillBossOnly = false,
    -- né skill
    Dodge = true, DodgeMobs = true, DodgePredict = true, DodgeLead = 0.6, DodgeHeight = 140, DodgeRange = 300,
    -- katakuri
    CakeRepeat = true, CakeBoss = "Cake Prince",
    -- di chuyển
    TweenSpeed = 200, BoatSpeed = 320,
    -- khác
    AutoStats = false, StatPoint = "Melee", RandomBone = false,
    Lag = false, NoRender = false, Rejoin = true, Notify = true, HUD = true, Lang = "vi",
}
K.TRANSIENT = { Bone = true, Cake = true }

pcall(function()
    if isfile and readfile and isfile(K.SAVE_FILE) then
        local data = HttpService:JSONDecode(readfile(K.SAVE_FILE))
        for k, v in pairs(data) do
            if CFG[k] ~= nil and type(v) == type(CFG[k]) and not K.TRANSIENT[k] then CFG[k] = v end
        end
    end
end)
if CFG.Weapon ~= "Melee" and CFG.Weapon ~= "Sword" then CFG.Weapon = "Melee" end
if CFG.CakeBoss ~= "Cake Prince" and CFG.CakeBoss ~= "Dough King" then CFG.CakeBoss = "Cake Prince" end
if CFG.LastMode ~= "Bone" and CFG.LastMode ~= "Cake" then CFG.LastMode = "Bone" end
if CFG.Lang ~= "vi" and CFG.Lang ~= "en" then CFG.Lang = "vi" end
do
    local okStat = { Melee = true, Defense = true, Sword = true, Gun = true, ["Demon Fruit"] = true }
    if not okStat[CFG.StatPoint] then CFG.StatPoint = "Melee" end
end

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

local STAT = { kills = 0, quests = 0, rolls = 0, bonesNow = nil, bonesGain = 0, farmSecs = 0,
               milestone = 0, last = os.clock(),
               cakeKills = 0, bossKills = 0, cakeSecs = 0, dodges = 0, ghosts = 0, fixed = 0 }
local function touchProgress() STAT.last = os.clock() end

-- ====== MÀU (VÀNG / ĐEN) + HÀM UI CƠ BẢN ======
local BG      = Color3.fromRGB(9, 9, 11)
local PANEL   = Color3.fromRGB(15, 15, 18)
local SIDE    = Color3.fromRGB(11, 11, 13)
local ROW     = Color3.fromRGB(21, 21, 25)
local ROWHOV  = Color3.fromRGB(30, 29, 26)
local OFF     = Color3.fromRGB(52, 52, 58)
local LINE    = Color3.fromRGB(58, 50, 30)
local GOLD    = Color3.fromRGB(214, 174, 72)
local GOLDHI  = Color3.fromRGB(250, 224, 140)
local GOLDDIM = Color3.fromRGB(118, 90, 28)
local TXT     = Color3.fromRGB(240, 236, 226)
local SUB     = Color3.fromRGB(143, 136, 120)
local GREEN   = Color3.fromRGB(80, 214, 130)
local AMBER   = Color3.fromRGB(255, 180, 60)
local REDC    = Color3.fromRGB(240, 72, 72)
local BLACK   = Color3.fromRGB(8, 8, 8)
local GOLDGRAD = ColorSequence.new({
    ColorSequenceKeypoint.new(0, GOLDDIM),
    ColorSequenceKeypoint.new(0.5, GOLDHI),
    ColorSequenceKeypoint.new(1, GOLDDIM),
})
local BTNGRAD = ColorSequence.new({
    ColorSequenceKeypoint.new(0, GOLDHI),
    ColorSequenceKeypoint.new(1, GOLD),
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

-- chữ đổi theo ngôn ngữ
local langBinds = {}
local function bind(obj, vi, en, prop)
    prop = prop or "Text"
    langBinds[#langBinds + 1] = { obj, vi, en, prop }
    obj[prop] = (CFG.Lang == "en") and en or vi
end
local langExtra = {}
local function applyLang()
    for _, b in ipairs(langBinds) do
        local o = b[1]
        if o and o.Parent then o[b[4]] = (CFG.Lang == "en") and b[3] or b[2] end
    end
    for _, f in ipairs(langExtra) do pcall(f) end
end

-- ====== GUI GỐC ======
local g
do
    local parent
    pcall(function() parent = (gethui and gethui()) or game:GetService("CoreGui") end)
    pcall(function()
        local o = parent and parent:FindFirstChild("Kien94GoldGui")
        if o then o:Destroy() end
    end)
    g = make("ScreenGui", { Name = "Kien94GoldGui", ResetOnSpawn = false, DisplayOrder = 999,
        IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
    pcall(function() if syn and syn.protect_gui then syn.protect_gui(g) end end)
    local okParent = false
    if parent then okParent = pcall(function() g.Parent = parent end) end
    if not okParent or not g.Parent then g.Parent = LP:WaitForChild("PlayerGui") end
end

-- ====== THÔNG BÁO TRƯỢT (toast, gọn) ======
local notifHolder = make("Frame", { Name = "Notifs", AnchorPoint = Vector2.new(1, 1),
    Position = UDim2.new(1, -12, 1, -12), Size = UDim2.new(0, 250, 1, -80),
    BackgroundTransparency = 1, ZIndex = 200 }, g)
make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder,
    VerticalAlignment = Enum.VerticalAlignment.Bottom,
    HorizontalAlignment = Enum.HorizontalAlignment.Right }, notifHolder)

local KINDS = { info = GOLDHI, success = GREEN, warn = AMBER, error = REDC }
local notifSeq, lastNotif = 0, {}
local function notify(title, msg, kind, dur)
    if not alive or not CFG.Notify then return end
    kind = KINDS[kind] and kind or "info"
    dur = dur or 3.5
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
        while #kids >= 4 do
            local old = table.remove(kids, 1)
            old:Destroy()
        end
        local slot = make("Frame", { Size = UDim2.new(1, 0, 0, 48), BackgroundTransparency = 1,
            LayoutOrder = order }, notifHolder)
        local card = make("Frame", { Position = UDim2.new(1.3, 0, 0, 0), Size = UDim2.fromScale(1, 1),
            BackgroundColor3 = PANEL, BorderSizePixel = 0 }, slot)
        corner(card, 7)
        stroke(card, col, 1, 0.55)
        make("Frame", { Position = UDim2.fromOffset(0, 7), Size = UDim2.new(0, 3, 1, -14),
            BackgroundColor3 = col, BorderSizePixel = 0 }, card)
        make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 5),
            Size = UDim2.new(1, -18, 0, 15), Text = tostring(title), TextColor3 = col,
            Font = Enum.Font.GothamBold, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd }, card)
        make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 20),
            Size = UDim2.new(1, -18, 0, 24), Text = tostring(msg), TextColor3 = TXT,
            Font = Enum.Font.Gotham, TextSize = 11, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top,
            TextXAlignment = Enum.TextXAlignment.Left }, card)
        tween(card, 0.25, { Position = UDim2.new(0, 0, 0, 0) }, Enum.EasingStyle.Quad)
        task.wait(dur)
        if card.Parent then
            tween(card, 0.2, { Position = UDim2.new(1.3, 0, 0, 0) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
            task.wait(0.22)
        end
        slot:Destroy()
    end)
end

-- ====== HUD TRẠNG THÁI (thanh nhỏ trên cùng) ======
local hudFrame = make("Frame", { Name = "HUD", AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.new(0, 280, 0, 24),
    BackgroundColor3 = BG, BackgroundTransparency = 0.12, BorderSizePixel = 0,
    Visible = CFG.HUD }, g)
corner(hudFrame, 12)
do
    local st = stroke(hudFrame, Color3.new(1, 1, 1), 1, 0.35)
    make("UIGradient", { Color = GOLDGRAD }, st)
end
local hudDot = make("Frame", { Position = UDim2.fromOffset(10, 9), Size = UDim2.fromOffset(6, 6),
    BackgroundColor3 = GOLD, BorderSizePixel = 0 }, hudFrame)
corner(hudDot, 3)
local hudTop = make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(24, 0),
    Size = UDim2.new(1, -32, 1, 0), Text = "KIÊN 94", TextColor3 = TXT, Font = Enum.Font.GothamMedium,
    TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, hudFrame)

local footStatus
local lastStatus = ""
local function setStatus(t)
    if t == lastStatus then return end
    lastStatus = t
    hudTop.Text = t
    if footStatus then footStatus.Text = t end
end

-- ====== DỮ LIỆU ======
K.QUEST_NPC = CFrame.new(-9516.99316, 172.017181, 6078.46533)
K.MOB_SPOT = CFrame.new(-9495.68066, 453.58624, 5977.34863)
K.DEALER_FALLBACK = Vector3.new(-16927.45, 9.08, 433.86)
local MOBS = { ["Reborn Skeleton"] = true, ["Living Zombie"] = true,
               ["Demonic Soul"] = true, ["Posessed Mummy"] = true }
local QUESTS = { {"HauntedQuest2", 2}, {"HauntedQuest2", 1}, {"HauntedQuest1", 1}, {"HauntedQuest1", 2} }
local questIdx = 1
K.FAR_DIST = 1800
K.BOAT_STOP = 420
K.BRING_RANGE = 350
local CAKE_MOBS = { ["Cookie Crafter"] = true, ["Cake Guard"] = true,
                    ["Baking Staff"] = true, ["Head Baker"] = true }
local CAKE_BOSSES = { ["Cake Prince"] = true, ["Dough King"] = true }
K.CAKE_NEED = 500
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

local CommF
pcall(function()
    CommF = RS:WaitForChild("Remotes", 10):WaitForChild("CommF_", 10)
end)
local function invoke(...)
    if not CommF then return false end
    local args = table.pack(...)
    return pcall(function() return CommF:InvokeServer(table.unpack(args, 1, args.n)) end)
end

local stopAll, travelBoatNow, travelFlyNow, travelCakeNow
local refreshStats
local syncs, hooks = {}, {}

local function setCfg(key, v)
    if CFG[key] == v then return end
    CFG[key] = v
    if syncs[key] then pcall(syncs[key], true) end
    if hooks[key] then pcall(hooks[key], v) end
    saveCfg()
end

-- ====== NÉ SKILL (trạng thái) ======
local Dodge = { untilT = 0 }
local function dodgeActive() return CFG.Dodge and os.clock() < Dodge.untilT end
local function triggerDodge(secs)
    if not CFG.Dodge then return end
    local now = os.clock()
    if now >= Dodge.untilT then
        STAT.dodges += 1
        setStatus(L("Né skill - bay cao tránh đòn!", "Dodging - flying high!"))
    end
    if now + secs > Dodge.untilT then Dodge.untilT = now + secs end
end

-- ====== DI CHUYỂN ======
local runMode = "Bone"
local function farmRun() return alive and CFG[runMode] == true end

local function flyTo(cf, speed, run)
    speed = speed or CFG.TweenSpeed
    run = run or farmRun
    local c, h, r = getChar()
    if not r then return false end
    local t0 = os.clock()
    local limit = (r.Position - cf.Position).Magnitude / math.max(speed, 1) + 6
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

-- bay tới đích, thử lại tối đa `tries` lần cho tới khi thực sự tới nơi
local function flyFull(cf, run, tries)
    run = run or farmRun
    for _ = 1, tries or 3 do
        if not run() then return false end
        if flyTo(cf, CFG.TweenSpeed, run) then return true end
    end
    return false
end

-- đứng trên quái; đang né skill thì dịch thẳng lên cao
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
    if not (CFG.Bone or CFG.Cake or travelBusy) then return end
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
    local limit = startFlat.Magnitude / math.max(CFG.BoatSpeed, 1) + 25
    local chkT, chkPos, stalls = os.clock(), seat.Position, 0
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
        -- chống kẹt: 2 giây mà gần như không nhúc nhích -> báo lỗi để thử lại
        if os.clock() - chkT >= 2 then
            if (p - chkPos).Magnitude < CFG.BoatSpeed * 0.4 then
                stalls += 1
                if stalls >= 3 then return false end
            else
                stalls = 0
            end
            chkT, chkPos = os.clock(), p
        end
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
        if not flyFull(CFrame.new(pos), run, 3) then return false end
        setStatus(L("Đang mua thuyền...", "Buying a boat..."))
        for _ = 1, 3 do
            invoke("BuyBoat", "PirateBrigade")
            for _ = 1, 16 do
                if not run() then return false end
                task.wait(0.25)
                boat = myBoat(800)
                if boat then break end
            end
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
    setStatus(L("Dừng thuyền - nhảy xuống!", "Stopped - jumping off!"))
    leaveBoat(boat)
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

-- HÀNH TRÌNH: chỉ trả về true khi THỰC SỰ đã tới gần đích (đã kiểm tra khoảng cách).
-- Thuyền lỗi -> thử lại tối đa 3 lần -> bay thẳng (luôn dùng được) -> kiểm tra lại.
local boatFails, boatBlockedUntil = 0, 0
local function travelTo(dest, label, run)
    local function dist()
        local _, _, r = getChar()
        return r and (r.Position - dest).Magnitude or math.huge
    end
    if dist() <= K.FAR_DIST then return true end
    for attempt = 1, 3 do
        if not run() then return false end
        if not (CFG.Boat and os.clock() >= boatBlockedUntil) then break end
        boatTrip(run, dest, label)
        if dist() <= K.FAR_DIST then
            boatFails = 0
            touchProgress()
            return true
        end
        if not run() then return false end
        boatFails += 1
        if boatFails >= 3 then
            boatFails = 0
            boatBlockedUntil = os.clock() + 120
            notify(L("Thuyền", "Boat"), L("Thuyền lỗi 3 lần - bay thẳng trong 2 phút",
                "Boat failed 3 times - flying directly for 2 minutes"), "warn")
            break
        end
        setStatus(L("Thuyền chưa tới nơi - thử lại lần ", "Boat didn't arrive - retry #") .. (attempt + 1))
        task.wait(0.5)
    end
    if not run() then return false end
    setStatus(L("Bay thẳng tới ", "Flying directly to ") .. label .. "...")
    flyFull(CFrame.new(dest + Vector3.new(0, 4, 3)), run, 3)
    local ok = dist() <= K.FAR_DIST
    if ok then touchProgress() end
    return ok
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


-- ====== NHIỆM VỤ (vòng lặp liên tục: nhận -> farm -> hết NV -> nhận tiếp) ======
-- trả về: "none" | "done" | "active", kèm số đã làm / số cần (nếu đọc được)
local function parseCount(txt)
    local x, y = string.match(txt or "", "(%d+)%s*/%s*(%d+)")
    if x and y then return tonumber(x), tonumber(y) end
end
local function questState()
    local ok, st, a, b = pcall(function()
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
            local x, y = parseCount(txt)
            if x then
                if x >= y then return "done", x, y end
                return "active", x, y
            end
            return "active"
        end
        local tq = pg:FindFirstChild("TrackedQuestFrame")
        if tq and tq.Enabled and tq:FindFirstChild("Frame") and tq.Frame.Visible then
            for _, d in ipairs(tq:GetDescendants()) do
                if d:IsA("TextLabel") then
                    local x, y = parseCount(d.Text)
                    if x then
                        if x >= y then return "done", x, y end
                        return "active", x, y
                    end
                end
            end
            return "active"
        end
        return "none"
    end)
    if ok and st then return st, a, b end
    return "none"
end

local Q = { state = "none", lostAt = nil, guiWorks = false, retake = false,
            startKills = 0, req = nil, count = nil, progT = os.clock() }
local QA = { untilT = 0, untilKills = 0 }   -- chế độ "giả định": khi GUI không đọc được
local lastQuestTry, questFails = 0, 0
K.COOLDOWNS = { 1.5, 3, 5, 10, 20, 30 }
local function questCooldown() return K.COOLDOWNS[math.min(questFails + 1, #K.COOLDOWNS)] end

local function assumedActive()
    return (not Q.guiWorks) and os.clock() < QA.untilT and STAT.kills < QA.untilKills
end

local function completeQuest(newState, forced)
    Q.state = newState
    Q.lostAt = nil
    Q.retake = forced == true
    STAT.quests += 1
    touchProgress()
    lastQuestTry = 0
    questFails = 0
    notify(L("Hoàn thành nhiệm vụ", "Quest complete"),
        L("NV #", "Quest #") .. STAT.quests .. L(" xong - nhận NV tiếp...", " done - taking the next one..."), "success")
end

local function updateQuest()
    local st, a, b = questState()
    local now = os.clock()
    if b then Q.req = b end
    if a and a ~= Q.count then Q.count = a; Q.progT = now end
    if st == "active" then
        Q.guiWorks = true
        Q.lostAt = nil
        if Q.retake then return Q.state end
        if Q.state ~= "active" then
            Q.state = "active"
            Q.startKills = STAT.kills
            Q.progT = now
            Q.count = a
        end
        -- ĐỒNG HỒ KILL: đã hạ đủ số quái mà GUI vẫn báo "đang làm" -> ép nhận lại (không bao giờ kẹt)
        if STAT.kills - Q.startKills >= (Q.req or 35) + 4 and now - Q.progT > 6 then
            completeQuest("done", true)
        end
    elseif Q.state == "active" then
        Q.lostAt = Q.lostAt or now
        if now - Q.lostAt >= 0.6 then completeQuest(st) end
    elseif not Q.retake then
        Q.state = st
    end
    return Q.state
end

local function needQuest()
    if not CFG.Quest then return false end
    if not Q.retake and (Q.state == "active" or assumedActive()) then return false end
    return (os.clock() - lastQuestTry) > questCooldown()
end

-- bay tới NPC (nếu chưa gần), nhận NV, rồi quay lại farm NGAY
local function takeQuestAt(npcPos, qname, qid)
    lastQuestTry = os.clock()
    setStatus(L("Đang nhận nhiệm vụ...", "Taking quest..."))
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
    task.wait(0.2)
    if not Q.retake and questState() == "active" then
        Q.state = "active"; Q.guiWorks = true; questFails = 0
        return true
    end
    local ok = invoke("StartQuest", qname, qid)
    Q.retake = false
    for _ = 1, 10 do
        task.wait(0.2)
        if questState() == "active" then
            Q.state = "active"; Q.guiWorks = true; Q.lostAt = nil
            Q.startKills = STAT.kills; Q.progT = os.clock(); Q.count = nil
            questFails = 0
            touchProgress()
            notify(L("Nhiệm vụ", "Quest"), L("Đã nhận ", "Accepted ") .. qname .. " (" .. qid .. ")", "info")
            return true
        end
    end
    if ok and not Q.guiWorks then
        -- GUI không xác nhận được nhưng remote đã chạy -> cứ đi farm, hết hạn sẽ nhận lại
        QA.untilT = os.clock() + 150
        QA.untilKills = STAT.kills + 30
        questFails = 0
        touchProgress()
        notify(L("Nhiệm vụ", "Quest"), L("Đã gửi nhận ", "Sent accept for ") .. qname .. L(" - đi farm", " - going to farm"), "info")
        return true
    end
    questFails += 1
    if questFails == 3 then
        notify(L("Nhiệm vụ", "Quest"), L("Chưa nhận được NV - thử NV khác (cần đủ level)",
            "Cannot take quest - trying another (level needed)"), "warn")
    end
    return false
end

local function takeBoneQuest()
    local q = QUESTS[questIdx]
    local ok = takeQuestAt(K.QUEST_NPC.Position, q[1], q[2])
    if not ok then questIdx = questIdx % #QUESTS + 1 end
    return ok
end

local function resetQuestState()
    Q.state = "none"; Q.lostAt = nil; Q.retake = false
    QA.untilT = 0; QA.untilKills = 0
    lastQuestTry = 0; questFails = 0
end

-- ====== QUÁI: THÔNG TIN + GOM THÔNG MINH + SỬA LỖI ĐAM ======
-- state: "pull" (gom bình thường) | "direct" (gom không được / lỗi đam -> bay tới đánh 1 cái rồi gom lại)
--        "stay" (lỗi lặp lại -> đánh tại chỗ, không gom nữa) | "skip" (không đánh được -> bỏ qua một lúc)
local MobInfo = setmetatable({}, { __mode = "k" })
local function mobInfo(e)
    local i = MobInfo[e]
    if i then return i end
    local r = e:FindFirstChild("HumanoidRootPart")
    local h = e:FindFirstChildOfClass("Humanoid")
    i = { origin = r and r.Position, hp = h and h.Health or 0, hpFlag = 0, state = "pull", tries = 0,
          snap = 0, noDmg = 0, pulled = false, setPos = nil, skipUntil = 0, directAt = 0, lastTargeted = 0 }
    MobInfo[e] = i
    if h and (MOBS[e.Name] or CAKE_MOBS[e.Name]) then
        h.Died:Connect(function()
            local _, _, pr = getChar()
            local er = e:FindFirstChild("HumanoidRootPart")
            if (CFG.Bone or CFG.Cake) and pr and er and (er.Position - pr.Position).Magnitude < 220 then
                STAT.kills += 1
                if CAKE_MOBS[e.Name] then STAT.cakeKills += 1 end
                touchProgress()
            end
        end)
    end
    return i
end

local function nearestMob(pos, set)
    set = set or MOBS
    local best, bd
    local folder = Workspace:FindFirstChild("Enemies")
    if not folder then return end
    local now = os.clock()
    for _, e in ipairs(folder:GetChildren()) do
        if set[e.Name] then
            local h, r = e:FindFirstChildOfClass("Humanoid"), e:FindFirstChild("HumanoidRootPart")
            if h and r and h.Health > 0 then
                local i = mobInfo(e)
                if i.state == "skip" and now >= i.skipUntil then i.state = "pull"; i.tries = 0 end
                if i.state ~= "skip" then
                    local d = (r.Position - pos).Magnitude
                    if not bd or d < bd then best, bd = e, d end
                end
            end
        end
    end
    return best
end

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

-- đưa quái về vị trí thật (nơi nó đứng trước khi bị gom) rồi chuyển sang chế độ "đánh trực tiếp"
local function sendDirect(e, i, r, why)
    i.tries += 1
    i.noDmg, i.snap, i.setPos = 0, 0, nil
    i.reason = why
    i.directAt = os.clock()
    i.state = (i.tries >= 3) and "stay" or "direct"
    local h = e:FindFirstChildOfClass("Humanoid")
    i.hpFlag = h and h.Health or 0
    if r and i.origin then
        pcall(function() r.CFrame = CFrame.new(i.origin) * r.CFrame.Rotation end)
    end
    STAT.ghosts += 1
    if STAT.ghosts <= 3 or STAT.ghosts % 25 == 0 then
        notify(L("Gom quái", "Bring"),
            (why == "ghost" and L("Quái lỗi đam (không mất máu) - đánh trực tiếp rồi gom lại",
                "Damage-bug mob (no HP loss) - hitting directly, then re-pulling")
            or L("Quái không gom được - đánh 1 cái rồi gom lại", "Mob can't be pulled - hitting once, then re-pulling")),
            "info", 3)
    end
end

-- gom quái về điểm farm (mỗi khung hình)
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
                local i = mobInfo(e)
                local pullable = (i.state == "pull") or not CFG.SmartBring
                local diff = bringAnchor - r.Position
                local d = diff.Magnitude
                if pullable and d <= K.BRING_RANGE then
                    -- quái bị server kéo ngược lại sau khi mình dịch chuyển -> gom không được
                    if i.setPos and d > 3 and CFG.SmartBring then
                        if (r.Position - i.setPos).Magnitude > 8 then
                            i.snap += 1
                        elseif i.snap > 0 then
                            i.snap -= 1
                        end
                    end
                    if CFG.SmartBring and i.snap >= 20 then
                        sendDirect(e, i, r, "snap")
                    else
                        r.CanCollide = false
                        if d > 3 then
                            local np = r.Position + diff.Unit * math.min(d, step)
                            r.CFrame = CFrame.new(np) * r.CFrame.Rotation
                            i.setPos = np
                            i.pulled = true
                        else
                            i.setPos = nil
                        end
                        r.AssemblyLinearVelocity = Vector3.zero
                    end
                end
            end
        end
    end
end))

-- theo dõi máu quái: phát hiện LỖI ĐAM + xác nhận đã đánh trúng quái "đánh trực tiếp"
local function trackMobs(dt, root)
    local folder = Workspace:FindFirstChild("Enemies")
    if not folder then return end
    local set = CFG.Cake and CAKE_MOBS or MOBS
    local now = os.clock()
    local canHit = not dodgeActive()
    for _, e in ipairs(folder:GetChildren()) do
        if set[e.Name] then
            local h, r = e:FindFirstChildOfClass("Humanoid"), e:FindFirstChild("HumanoidRootPart")
            if h and r and h.Health > 0 then
                local i = mobInfo(e)
                if not i.pulled then i.origin = r.Position end
                if h.Health < i.hp - 0.5 then
                    -- mất máu thật -> server nhận đòn
                    i.hp = h.Health
                    i.noDmg = 0
                    if i.state == "direct" and h.Health < i.hpFlag - 0.5 then
                        i.state = "pull"       -- đã đánh trúng 1 cái -> gom lại
                        i.pulled = false
                        i.snap = 0
                        STAT.fixed += 1
                    end
                else
                    if h.Health > i.hp then i.hp = h.Health end
                    if CFG.GhostFix and i.state == "pull" and i.pulled and canHit then
                        local dist = (r.Position - root.Position).Magnitude
                        local targeted = (not CFG.Fast) or (now - i.lastTargeted < 0.4)
                        if dist <= CFG.AttackRange - 8 and targeted then
                            i.noDmg += dt
                            if i.noDmg >= CFG.GhostTime then sendDirect(e, i, r, "ghost") end
                        end
                    end
                end
                if i.state == "direct" and now - i.directAt > 6 then
                    i.state = "skip"           -- 6 giây vẫn không mất máu -> bỏ qua một lúc
                    i.skipUntil = now + 25
                end
            end
        end
    end
end

-- quái cần "đánh trực tiếp" gần nhất (nếu có)
local function directTarget(set, pos)
    local folder = Workspace:FindFirstChild("Enemies")
    if not folder then return end
    local best, bd
    for _, e in ipairs(folder:GetChildren()) do
        if set[e.Name] then
            local i = MobInfo[e]
            if i and (i.state == "direct" or i.state == "stay") then
                local h, r = e:FindFirstChildOfClass("Humanoid"), e:FindFirstChild("HumanoidRootPart")
                if h and r and h.Health > 0 then
                    local d = (r.Position - pos).Magnitude
                    if not bd or d < bd then best, bd = e, d end
                end
            end
        end
    end
    return best
end

-- ====== FAST ATTACK (spam đánh, nhiều luồng song song) ======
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

local inflight = 0
local function fastAttackOnce()
    if inflight >= math.max(CFG.AttackThreads, 1) then return end
    local c, h, r = getChar()
    if not c or not Net then return end
    local tool = c:FindFirstChildOfClass("Tool")
    if not tool then return end
    local wt = tool:GetAttribute("WeaponType")
    if wt ~= "Melee" and wt ~= "Sword" then return end
    local folder = Workspace:FindFirstChild("Enemies")
    if not folder then return end

    local rng, cap, now = CFG.AttackRange, CFG.AttackMax, os.clock()
    local targets, head = {}, nil
    for _, e in ipairs(folder:GetChildren()) do
        local eh, er = e:FindFirstChildOfClass("Humanoid"), e:FindFirstChild("HumanoidRootPart")
        if eh and er and eh.Health > 0 and (er.Position - r.Position).Magnitude <= rng then
            targets[#targets + 1] = { e, er }
            head = head or e:FindFirstChild("Head") or er
            local i = MobInfo[e]
            if i then i.lastTargeted = now end
            if #targets >= cap then break end
        end
    end
    if #targets == 0 then return end

    local seedRF = Net:FindFirstChild("seed")
    local RA, RH = Net:FindFirstChild("RE/RegisterAttack"), Net:FindFirstChild("RE/RegisterHit")
    if not (seedRF and RA and RH) then return end

    inflight += 1
    task.spawn(function()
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
        inflight -= 1
    end)
end

-- ====== NÉ SKILL: bắt đúng lúc quái / boss BẮT ĐẦU tung skill ======
local function isSkillTrack(tr, boss)
    local p = tr.Priority
    return (not tr.Looped) and p ~= Enum.AnimationPriority.Idle and p ~= Enum.AnimationPriority.Movement
        and p ~= Enum.AnimationPriority.Core and tr.Length >= (boss and 0.4 or 1.2)
end

local function skillRemain(e, boss)
    local h = e:FindFirstChildOfClass("Humanoid")
    local an = h and h:FindFirstChildOfClass("Animator")
    if not an then return 0 end
    local best = 0
    for _, tr in ipairs(an:GetPlayingAnimationTracks()) do
        if isSkillTrack(tr, boss) then
            local remain = (tr.Length - tr.TimePosition) / math.max(math.abs(tr.Speed), 0.1)
            if remain > best then best = remain end
        end
    end
    return best
end

local DodgeConn = setmetatable({}, { __mode = "k" })
local bossCast = setmetatable({}, { __mode = "k" })   -- boss -> các thời điểm tung skill gần nhất
local bossPred = setmetatable({}, { __mode = "k" })   -- boss -> lần đoán gần nhất (tránh kích lặp)

local function hookEnemy(e)
    if DodgeConn[e] then return end
    local h = e:FindFirstChildOfClass("Humanoid")
    local an = h and h:FindFirstChildOfClass("Animator")
    if not an then return end
    local boss = CAKE_BOSSES[e.Name] ~= nil
    DodgeConn[e] = an.AnimationPlayed:Connect(function(tr)
        if not (alive and CFG.Dodge and (CFG.Bone or CFG.Cake)) then return end
        if not (boss or CFG.DodgeMobs) then return end
        if not isSkillTrack(tr, boss) then return end
        local er = e:FindFirstChild("HumanoidRootPart")
        local _, _, pr = getChar()
        if not (er and pr) or (er.Position - pr.Position).Magnitude > CFG.DodgeRange then return end
        -- bay lên NGAY khi skill vừa bắt đầu (trước khi đòn trúng), giữ tới hết skill + thời gian dự phòng
        local dur = tr.Length / math.max(math.abs(tr.Speed), 0.1)
        triggerDodge(math.min(dur, 4) + CFG.DodgeLead)
        if boss then
            local t = bossCast[e] or {}
            bossCast[e] = t
            t[#t + 1] = os.clock()
            if #t > 4 then table.remove(t, 1) end
        end
    end)
end

task.spawn(function()
    local lastHP, lastT = nil, 0
    while alive do
        task.wait(0.08)
        if CFG.Dodge and (CFG.Bone or CFG.Cake) then
            pcall(function()
                local _, hum, root = getChar()
                if not root then return end
                local now = os.clock()
                local folder = Workspace:FindFirstChild("Enemies")
                if folder then
                    local checked = 0
                    for _, e in ipairs(folder:GetChildren()) do
                        local boss = CAKE_BOSSES[e.Name] ~= nil
                        if boss or CFG.DodgeMobs then
                            local er = e:FindFirstChild("HumanoidRootPart")
                            if er and (er.Position - root.Position).Magnitude <= CFG.DodgeRange then
                                hookEnemy(e)
                                if boss then
                                    -- dự phòng: skill đang chạy mà chưa bắt được sự kiện
                                    local remain = skillRemain(e, true)
                                    if remain > 0 then triggerDodge(math.min(remain, 4) + CFG.DodgeLead) end
                                    -- ĐOÁN NHỊP: boss hay tung skill theo chu kỳ đều -> bay lên trước khi skill tới
                                    local t = bossCast[e]
                                    if CFG.DodgePredict and t and #t >= 3 then
                                        local mn, mx, sum = 1e9, 0, 0
                                        for k = 2, #t do
                                            local iv = t[k] - t[k - 1]
                                            mn = math.min(mn, iv); mx = math.max(mx, iv); sum += iv
                                        end
                                        local avg = sum / (#t - 1)
                                        if avg >= 2 and avg <= 25 and (mx - mn) <= 1.5 then
                                            local nextT = t[#t] + avg
                                            if now >= nextT - CFG.DodgeLead and now <= nextT + 0.4
                                                and bossPred[e] ~= nextT then
                                                bossPred[e] = nextT
                                                triggerDodge(CFG.DodgeLead + 1.4)
                                            end
                                        end
                                    end
                                end
                                checked += 1
                                if checked >= 14 then break end
                            end
                        end
                    end
                end
                -- mất máu đột ngột -> né thêm
                local hp = hum.Health
                if lastHP and now - lastT < 0.6 and (lastHP - hp) >= hum.MaxHealth * 0.12 then
                    triggerDodge(3)
                end
                if not lastHP or now - lastT >= 0.4 then lastHP, lastT = hp, now end
            end)
        end
    end
end)

-- ====== AN TOÀN: máu thấp -> bay lên cao hồi máu ======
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

-- ====== VÒNG LẶP ĐÁNH QUÁI ======
local function huntLoop(set, label, shouldBreak)
    setStatus(label)
    local t0 = os.clock()
    local lastT = os.clock()
    while farmRun() and os.clock() - t0 < 25 do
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
        if not mr or (mr.Position - farmAnchor).Magnitude > K.BRING_RANGE then break end

        local now = os.clock()
        local dt = math.min(now - lastT, 0.2)
        lastT = now
        boostSim()
        trackMobs(dt, root)

        -- quái gom không được / lỗi đam -> bay tới đánh trực tiếp trước, rồi gom lại
        local direct = (CFG.SmartBring or CFG.GhostFix) and directTarget(set, root.Position) or nil
        local focus
        if direct then
            bringAnchor = nil
            focus = direct.HumanoidRootPart.Position
            setStatus(L("Quái gom lỗi - đánh trực tiếp rồi gom lại...", "Bad pull - hitting directly, then re-pulling..."))
        else
            if CFG.Bring then focus = farmAnchor; bringAnchor = farmAnchor
            else focus = mr.Position; bringAnchor = nil end
            setStatus(label)
        end
        hoverTo(CFrame.new(focus + Vector3.new(0, CFG.Hover, 0)))

        if CFG.Haki then autoHaki() end
        local tool = equip()
        if tool and not dodgeActive() then pcall(function() tool:Activate() end) end
        task.wait()
    end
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
        takeBoneQuest()
        touchProgress()
    end

    local _, _, r2 = getChar()
    if not r2 then return end

    if os.clock() - STAT.last > 120 then
        touchProgress()
        farmAnchor = nil; bringAnchor = nil
        notify(L("Chống kẹt", "Anti-stuck"), L("Lâu không hạ quái - đặt lại vị trí", "No kills for a while - resetting position"), "warn")
        flyTo(K.MOB_SPOT)
        return
    end

    local mob = nearestMob(farmAnchor or r2.Position, MOBS)
    if not mob then
        farmAnchor = nil; bringAnchor = nil
        if (r2.Position - K.MOB_SPOT.Position).Magnitude > 15 then
            setStatus(L("Đang đi tới khu quái...", "Heading to the mob area..."))
            flyTo(K.MOB_SPOT)
        else
            setStatus(L("Chờ quái hồi sinh...", "Waiting for mobs to respawn..."))
            task.wait(0.4)
        end
        return
    end
    local mr = mob:FindFirstChild("HumanoidRootPart")
    if mr and (not farmAnchor or (mr.Position - farmAnchor).Magnitude > K.BRING_RANGE) then
        farmAnchor = mr.Position
    end

    local lastChk = 0
    huntLoop(MOBS, L("Đang farm Bone...", "Farming Bone..."), function()
        -- hết NV (hoặc GUI báo done) -> thoát ra nhận NV tiếp, rồi quay lại farm
        if CFG.Quest and os.clock() - lastChk > 0.3 then
            lastChk = os.clock()
            updateQuest()
            if needQuest() then return true end
        end
        return false
    end)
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

    local _, _, r2 = getChar()
    if not r2 then return end
    local mob = nearestMob(farmAnchor or r2.Position, set)
    if not mob then
        farmAnchor = nil; bringAnchor = nil
        local spot = nearestPoint(cakeSpots(set ~= CAKE_MOBS and next(set) or nil), r2.Position)
        if spot and (r2.Position - spot).Magnitude > 25 then
            setStatus(L("Đang bay tới khu quái Cake Land...", "Flying to the Cake Land mobs..."))
            flyTo(CFrame.new(spot + Vector3.new(0, CFG.Hover + 4, 0)), CFG.TweenSpeed, farmRun)
        else
            setStatus(L("Chờ quái hồi sinh...", "Waiting for mobs to respawn..."))
            task.wait(0.5)
        end
        return
    end
    local mr = mob:FindFirstChild("HumanoidRootPart")
    if mr and (not farmAnchor or (mr.Position - farmAnchor).Magnitude > K.BRING_RANGE) then
        farmAnchor = mr.Position
    end

    local lastBossChk, lastQChk = 0, 0
    huntLoop(set, L("Đang farm quái Cake Land...", "Farming Cake Land mobs..."), function()
        local now = os.clock()
        if now - Cake.lastCheck > 8 then return true end
        if now - lastBossChk > 0.5 then
            lastBossChk = now
            if findCakeBoss() then return true end
        end
        if CFG.Quest and now - lastQChk > 0.4 then
            lastQChk = now
            updateQuest()
            if needQuest() then return true end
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

-- ====== HOOK KHI ĐỔI CÀI ĐẶT ======
local switching = false
local farmBtnRefresh
local function otherOff(key)
    if CFG[key] then
        switching = true
        setCfg(key, false)
        switching = false
        task.spawn(invoke, "AbandonQuest")   -- bỏ NV của chế độ cũ
    end
end

hooks.Bone = function(v)
    if v then
        otherOff("Cake")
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
        otherOff("Bone")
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
hooks.Bring = function(v) if not v then clearBring() end end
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
    if not v then Dodge.untilT = 0 end
    notify(L("Né skill", "Dodge"), v and L("Đã bật - quái/boss tung skill sẽ bay lên cao né", "On - flying high when mobs/bosses cast skills")
        or L("Đã tắt né skill", "Dodge off"), v and "success" or "warn")
end
hooks.AutoSkill = function(v)
    notify("Auto Skill", v and L("Đã bật spam skill", "Skill spam on") or L("Đã tắt", "Off"), "info")
end
hooks.Fast = function(v)
    notify("Fast Attack", v and L("Đã bật", "Enabled") or L("Đã tắt", "Disabled"), v and "success" or "warn")
end
hooks.SmartBring = function(v)
    notify(L("Gom quái thông minh", "Smart bring"), v and L("Đã bật", "Enabled") or L("Đã tắt", "Disabled"), "info")
end
hooks.GhostFix = function(v)
    notify(L("Sửa lỗi đam", "Damage-bug fix"), v and L("Đã bật", "Enabled") or L("Đã tắt", "Disabled"), "info")
end
hooks.HUD = function(v) hudFrame.Visible = v end
hooks.Lang = function()
    applyLang()
    notify("KIÊN 94", L("Đã chuyển sang Tiếng Việt", "Switched to English"), "info", 2.5)
end

-- ====== UI : KIÊN 94 · GOLD (gọn, nhẹ, mượt) ======
local openMain
do
local orderCounter = 0
local function nextOrder() orderCounter += 1 return orderCounter end

local Main, Orb, uiScale, baseScale
local shown = false
local infoFns = {}
local dragFn, dragPage = nil, nil
local winDrag = nil
local langBtn
local heroList = {}

local function setShown(v)
    shown = v
    if not Main then return end
    if v then
        Orb.Visible = false
        Main.Visible = true
        uiScale.Scale = baseScale * 0.94
        tween(uiScale, 0.14, { Scale = baseScale })
    else
        Main.Visible = false
        Orb.Visible = true
    end
end

local function label(parent, props)
    local t = { BackgroundTransparency = 1, Font = Enum.Font.GothamMedium, TextSize = 12, TextColor3 = TXT,
        TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }
    for k, v in pairs(props) do t[k] = v end
    return make("TextLabel", t, parent)
end

local function newPage(parent)
    local p = make("ScrollingFrame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0,
        ScrollBarThickness = 3, ScrollBarImageColor3 = GOLDDIM, CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y, Visible = false, ScrollingDirection = Enum.ScrollingDirection.Y }, parent)
    make("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }, p)
    make("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), PaddingLeft = UDim.new(0, 8),
        PaddingRight = UDim.new(0, 10) }, p)
    return p
end

local function rowBase(page, h)
    local f = make("Frame", { Size = UDim2.new(1, 0, 0, h), BackgroundColor3 = ROW, BorderSizePixel = 0,
        LayoutOrder = nextOrder() }, page)
    corner(f, 6)
    return f
end

local function section(page, vi, en)
    local f = make("Frame", { Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1, LayoutOrder = nextOrder() }, page)
    local t = label(f, { Size = UDim2.new(1, 0, 0, 16), Position = UDim2.fromOffset(2, 2), Font = Enum.Font.GothamBold,
        TextSize = 11, TextColor3 = GOLD })
    bind(t, vi, en)
    local ln = make("Frame", { Position = UDim2.new(0, 0, 1, -2), Size = UDim2.new(1, 0, 0, 1),
        BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0 }, f)
    make("UIGradient", { Color = GOLDGRAD }, ln)
end

local function toggle(page, key, vi, en)
    local row = rowBase(page, 28)
    local lbl = label(row, { Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -60, 1, 0) })
    bind(lbl, vi, en)
    local sw = make("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0),
        Size = UDim2.fromOffset(34, 16), BackgroundColor3 = OFF, BorderSizePixel = 0 }, row)
    corner(sw, 8)
    local knob = make("Frame", { Size = UDim2.fromOffset(12, 12), Position = UDim2.fromOffset(2, 2),
        BackgroundColor3 = TXT, BorderSizePixel = 0 }, sw)
    corner(knob, 6)
    local function sync(anim)
        local on = CFG[key] == true
        local c1 = on and GOLD or OFF
        local p2 = on and UDim2.fromOffset(20, 2) or UDim2.fromOffset(2, 2)
        local c2 = on and BLACK or TXT
        if anim then
            tween(sw, 0.1, { BackgroundColor3 = c1 })
            tween(knob, 0.1, { Position = p2, BackgroundColor3 = c2 })
        else
            sw.BackgroundColor3 = c1; knob.Position = p2; knob.BackgroundColor3 = c2
        end
    end
    sync(false)
    syncs[key] = sync
    local btn = make("TextButton", { BackgroundTransparency = 1, Text = "", Size = UDim2.fromScale(1, 1) }, row)
    btn.MouseButton1Click:Connect(function() setCfg(key, not CFG[key]) end)
    btn.MouseEnter:Connect(function() row.BackgroundColor3 = ROWHOV end)
    btn.MouseLeave:Connect(function() row.BackgroundColor3 = ROW end)
    return row
end

local function slider(page, key, vi, en, mn, mx, step, fmt)
    local row = rowBase(page, 38)
    local lbl = label(row, { Position = UDim2.fromOffset(10, 3), Size = UDim2.new(1, -90, 0, 16) })
    bind(lbl, vi, en)
    local val = label(row, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 3),
        Size = UDim2.fromOffset(76, 16), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = GOLDHI,
        Font = Enum.Font.GothamBold })
    local track = make("Frame", { Position = UDim2.new(0, 10, 0, 27), Size = UDim2.new(1, -20, 0, 4),
        BackgroundColor3 = OFF, BorderSizePixel = 0 }, row)
    corner(track, 2)
    local fill = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = GOLD, BorderSizePixel = 0 }, track)
    corner(fill, 2)
    local knob = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 0, 0.5, 0),
        Size = UDim2.fromOffset(12, 12), BackgroundColor3 = GOLDHI, BorderSizePixel = 0 }, track)
    corner(knob, 6)
    local function show()
        local v = CFG[key]
        local a = math.clamp((v - mn) / (mx - mn), 0, 1)
        fill.Size = UDim2.fromScale(a, 1)
        knob.Position = UDim2.new(a, 0, 0.5, 0)
        local okf, txt = pcall(string.format, fmt or "%d", v)
        val.Text = okf and txt or tostring(v)
    end
    show()
    syncs[key] = show
    local function setFromX(x)
        local a = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
        local v = mn + a * (mx - mn)
        v = math.floor(v / step + 0.5) * step
        v = math.clamp(tonumber(string.format("%.3f", v)), mn, mx)
        setCfg(key, v)
    end
    local hit = make("TextButton", { BackgroundTransparency = 1, Text = "", Position = UDim2.new(0, 0, 0, 16),
        Size = UDim2.new(1, 0, 0, 22) }, row)
    hit.InputBegan:Connect(function(i)
        if isPress(i) then
            dragFn = setFromX; dragPage = page
            page.ScrollingEnabled = false
            setFromX(i.Position.X)
        end
    end)
    return row
end

-- chọn 1 trong nhiều: opts = { {giá trị, nhãn}, ... }
local function seg(page, key, vi, en, opts)
    local row = rowBase(page, 30)
    local lbl = label(row, { Position = UDim2.fromOffset(10, 0), Size = UDim2.new(0.38, 0, 1, 0) })
    bind(lbl, vi, en)
    local holder = make("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0),
        Size = UDim2.new(0.62, -8, 0, 22), BackgroundTransparency = 1 }, row)
    make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4),
        HorizontalAlignment = Enum.HorizontalAlignment.Right, VerticalAlignment = Enum.VerticalAlignment.Center }, holder)
    local btns = {}
    for _, o in ipairs(opts) do
        local b = make("TextButton", { Size = UDim2.new(0, math.max(44, #o[2] * 6 + 16), 1, 0), BackgroundColor3 = OFF,
            BorderSizePixel = 0, Text = o[2], Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = SUB,
            AutoButtonColor = false }, holder)
        corner(b, 5)
        b.MouseButton1Click:Connect(function() setCfg(key, o[1]) end)
        btns[o[1]] = b
    end
    local function sync()
        for v, b in pairs(btns) do
            local on = CFG[key] == v
            b.BackgroundColor3 = on and GOLD or OFF
            b.TextColor3 = on and BLACK or SUB
        end
    end
    sync()
    syncs[key] = sync
end

-- hàng nút bật/tắt nhỏ (vd: Z X C V)
local function chips(page, vi, en, list)
    local row = rowBase(page, 30)
    local lbl = label(row, { Position = UDim2.fromOffset(10, 0), Size = UDim2.new(0.5, 0, 1, 0) })
    bind(lbl, vi, en)
    local holder = make("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0),
        Size = UDim2.new(0.5, -8, 0, 22), BackgroundTransparency = 1 }, row)
    make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4),
        HorizontalAlignment = Enum.HorizontalAlignment.Right, VerticalAlignment = Enum.VerticalAlignment.Center }, holder)
    for _, o in ipairs(list) do
        local key = o[1]
        local b = make("TextButton", { Size = UDim2.fromOffset(30, 22), BackgroundColor3 = OFF, BorderSizePixel = 0,
            Text = o[2], Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = SUB, AutoButtonColor = false }, holder)
        corner(b, 5)
        local function sync()
            local on = CFG[key] == true
            b.BackgroundColor3 = on and GOLD or OFF
            b.TextColor3 = on and BLACK or SUB
        end
        sync()
        syncs[key] = sync
        b.MouseButton1Click:Connect(function() setCfg(key, not CFG[key]) end)
    end
end

local function button(page, vi, en, fn)
    local row = rowBase(page, 30)
    local st = stroke(row, GOLDDIM, 1, 0.2)
    local b = make("TextButton", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Font = Enum.Font.GothamBold,
        TextSize = 12, TextColor3 = GOLDHI, Text = "", AutoButtonColor = false }, row)
    bind(b, vi, en)
    b.MouseButton1Click:Connect(function() pcall(fn) end)
    b.MouseEnter:Connect(function() row.BackgroundColor3 = ROWHOV; st.Color = GOLD end)
    b.MouseLeave:Connect(function() row.BackgroundColor3 = ROW; st.Color = GOLDDIM end)
end

-- nút lớn bật/tắt chế độ farm
local function hero(page, key, viOff, enOff, viOn, enOn)
    local row = make("Frame", { Size = UDim2.new(1, 0, 0, 38), BackgroundColor3 = GOLD, BorderSizePixel = 0,
        LayoutOrder = nextOrder() }, page)
    corner(row, 8)
    local gr = make("UIGradient", { Color = BTNGRAD, Rotation = 90 }, row)
    local st = stroke(row, REDC, 1.2, 1)
    local b = make("TextButton", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Font = Enum.Font.GothamBold,
        TextSize = 13, TextColor3 = BLACK, Text = "", AutoButtonColor = false }, row)
    local function refresh()
        local on = CFG[key] == true
        if on then
            row.BackgroundColor3 = ROW; gr.Enabled = false; st.Transparency = 0.1
            b.TextColor3 = REDC; b.Text = L(viOn, enOn)
        else
            row.BackgroundColor3 = GOLD; gr.Enabled = true; st.Transparency = 1
            b.TextColor3 = BLACK; b.Text = L(viOff, enOff)
        end
    end
    b.MouseButton1Click:Connect(function() setCfg(key, not CFG[key]) end)
    langExtra[#langExtra + 1] = refresh
    heroList[#heroList + 1] = refresh
    syncs[key] = refresh
    refresh()
    return refresh
end

local function info(page, vi, en, getter)
    local row = rowBase(page, 24)
    local lbl = label(row, { Position = UDim2.fromOffset(10, 0), Size = UDim2.new(0.55, 0, 1, 0), TextColor3 = SUB, TextSize = 11 })
    bind(lbl, vi, en)
    local val = label(row, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 0),
        Size = UDim2.new(0.45, -10, 1, 0), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = GOLDHI,
        Font = Enum.Font.GothamBold, TextSize = 11 })
    infoFns[#infoFns + 1] = function() val.Text = tostring(getter()) end
    val.Text = tostring(getter())
end

local function statCards(page, items)
    local row = make("Frame", { Size = UDim2.new(1, 0, 0, 46), BackgroundTransparency = 1, LayoutOrder = nextOrder() }, page)
    make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 5) }, row)
    for _, it in ipairs(items) do
        local card = make("Frame", { Size = UDim2.new(1 / #items, -4, 1, 0), BackgroundColor3 = ROW, BorderSizePixel = 0 }, row)
        corner(card, 6)
        stroke(card, LINE, 1, 0.3)
        local v = label(card, { Position = UDim2.fromOffset(0, 5), Size = UDim2.new(1, 0, 0, 20), Font = Enum.Font.GothamBold,
            TextSize = 15, TextColor3 = GOLDHI, TextXAlignment = Enum.TextXAlignment.Center })
        local l = label(card, { Position = UDim2.fromOffset(0, 26), Size = UDim2.new(1, 0, 0, 14), TextSize = 10,
            TextColor3 = SUB, TextXAlignment = Enum.TextXAlignment.Center })
        bind(l, it[1], it[2])
        infoFns[#infoFns + 1] = function() v.Text = tostring(it[3]()) end
        v.Text = tostring(it[3]())
    end
end

local function buildUI()
    local vp = (Workspace.CurrentCamera and Workspace.CurrentCamera.ViewportSize) or Vector2.new(1280, 720)
    baseScale = math.clamp(math.min(vp.X / 560, vp.Y / 370), 0.55, 1)

    Main = make("Frame", { Name = "Main", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(470, 322), BackgroundColor3 = BG, BorderSizePixel = 0, ClipsDescendants = true,
        Visible = false }, g)
    corner(Main, 10)
    uiScale = make("UIScale", { Scale = baseScale }, Main)
    do
        local st = stroke(Main, Color3.new(1, 1, 1), 1.5, 0)
        make("UIGradient", { Color = GOLDGRAD, Rotation = 35 }, st)
    end

    -- thanh tiêu đề
    local top = make("Frame", { Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = PANEL, BorderSizePixel = 0 }, Main)
    local topLine = make("Frame", { Position = UDim2.new(0, 0, 1, -1), Size = UDim2.new(1, 0, 0, 1),
        BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0 }, top)
    make("UIGradient", { Color = GOLDGRAD }, topLine)
    local title = label(top, { Position = UDim2.fromOffset(12, 0), Size = UDim2.fromOffset(86, 34), Text = "KIÊN 94",
        Font = Enum.Font.GothamBlack, TextSize = 15, TextColor3 = Color3.new(1, 1, 1) })
    make("UIGradient", { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, GOLDHI),
        ColorSequenceKeypoint.new(1, GOLD) }) }, title)
    label(top, { Position = UDim2.fromOffset(92, 0), Size = UDim2.fromOffset(200, 34), Text = "GOLD EDITION · v7",
        Font = Enum.Font.Gotham, TextSize = 10, TextColor3 = SUB })

    local function topBtn(text, w, xr, col)
        local b = make("TextButton", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -xr, 0.5, 0),
            Size = UDim2.fromOffset(w, 22), BackgroundColor3 = ROW, BorderSizePixel = 0, Text = text,
            Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = col or GOLD, AutoButtonColor = false }, top)
        corner(b, 5)
        b.MouseEnter:Connect(function() b.BackgroundColor3 = ROWHOV end)
        b.MouseLeave:Connect(function() b.BackgroundColor3 = ROW end)
        return b
    end
    local closeBtn = topBtn("X", 26, 8, REDC)
    local minBtn = topBtn("-", 26, 38)
    langBtn = topBtn(CFG.Lang == "en" and "EN" or "VI", 34, 68)
    langBtn.MouseButton1Click:Connect(function() setCfg("Lang", CFG.Lang == "vi" and "en" or "vi") end)
    minBtn.MouseButton1Click:Connect(function() setShown(false) end)
    local closeArmed = false
    closeBtn.MouseButton1Click:Connect(function()
        if closeArmed then
            if stopAll then stopAll() end
            return
        end
        closeArmed = true
        closeBtn.Text = "?"
        notify("KIÊN 94", L("Bấm X lần nữa để tắt hẳn script", "Press X again to fully stop the script"), "warn", 2.5)
        task.delay(2.5, function() closeArmed = false; if closeBtn.Parent then closeBtn.Text = "X" end end)
    end)

    -- kéo thả cửa sổ
    top.InputBegan:Connect(function(i)
        if isPress(i) then
            winDrag = { start = i.Position, pos = Main.Position }
        end
    end)

    -- thanh bên (tab) + thân trang + chân trang
    local side = make("Frame", { Position = UDim2.fromOffset(0, 34), Size = UDim2.new(0, 92, 1, -56),
        BackgroundColor3 = SIDE, BorderSizePixel = 0 }, Main)
    make("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }, side)
    make("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }, side)
    make("Frame", { Position = UDim2.new(1, -1, 0, 0), Size = UDim2.new(0, 1, 1, 0), BackgroundColor3 = LINE,
        BorderSizePixel = 0 }, side)
    local body = make("Frame", { Position = UDim2.fromOffset(92, 34), Size = UDim2.new(1, -92, 1, -56),
        BackgroundTransparency = 1 }, Main)
    local foot = make("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1),
        Size = UDim2.new(1, 0, 0, 22), BackgroundColor3 = PANEL, BorderSizePixel = 0 }, Main)
    local footLine = make("Frame", { Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = Color3.new(1, 1, 1),
        BorderSizePixel = 0 }, foot)
    make("UIGradient", { Color = GOLDGRAD }, footLine)
    footStatus = label(foot, { Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -110, 1, 0), TextSize = 11,
        TextColor3 = SUB, Text = lastStatus })
    local footMode = label(foot, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 0),
        Size = UDim2.fromOffset(96, 22), TextXAlignment = Enum.TextXAlignment.Right, TextSize = 11,
        Font = Enum.Font.GothamBold, TextColor3 = SUB })

    local tabs, tabOrder = {}, {}
    local UI_select
    local function addTab(id, vi, en)
        local page = newPage(body)
        local b = make("TextButton", { Size = UDim2.new(1, 0, 0, 28), BackgroundColor3 = ROWHOV, BackgroundTransparency = 1,
            BorderSizePixel = 0, Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = SUB, Text = "",
            TextXAlignment = Enum.TextXAlignment.Left, AutoButtonColor = false, LayoutOrder = nextOrder() }, side)
        corner(b, 6)
        make("UIPadding", { PaddingLeft = UDim.new(0, 12) }, b)
        bind(b, vi, en)
        local bar = make("Frame", { Position = UDim2.fromOffset(-8, 6), Size = UDim2.fromOffset(2, 16),
            BackgroundColor3 = GOLD, BorderSizePixel = 0, Visible = false }, b)
        tabs[id] = { page = page, btn = b, bar = bar }
        tabOrder[#tabOrder + 1] = id
        b.MouseButton1Click:Connect(function() UI_select(id) end)
        return page
    end
    UI_select = function(id)
        for tid, t in pairs(tabs) do
            local on = tid == id
            t.page.Visible = on
            t.bar.Visible = on
            t.btn.BackgroundTransparency = on and 0 or 1
            t.btn.TextColor3 = on and GOLDHI or SUB
        end
    end

    ------------------------------------------------------------------ FARM
    local pFarm = addTab("farm", "Farm", "Farm")
    hero(pFarm, "Bone", "BẮT ĐẦU FARM BONE", "START BONE FARM", "DỪNG FARM BONE", "STOP BONE FARM")
    statCards(pFarm, {
        { "Quái", "Kills", function() return STAT.kills end },
        { "Nhiệm vụ", "Quests", function() return STAT.quests end },
        { "Bone +", "Bone +", function() return STAT.bonesGain end },
        { "Thời gian", "Time", function() return fmtTime(STAT.farmSecs) end },
    })
    section(pFarm, "NHIỆM VỤ & HÀNH TRÌNH", "QUEST & TRAVEL")
    toggle(pFarm, "Quest", "Tự động nhận nhiệm vụ (liên tục)", "Auto quest (continuous)")
    toggle(pFarm, "Boat", "Đi thuyền tới Haunted Castle", "Sail to Haunted Castle")
    toggle(pFarm, "Haki", "Tự bật Haki", "Auto Haki")
    section(pFarm, "AN TOÀN", "SAFETY")
    toggle(pFarm, "Safe", "Máu thấp -> bay lên hồi máu", "Low HP -> fly up and heal")
    slider(pFarm, "SafeHP", "Ngưỡng máu an toàn", "Safe HP threshold", 10, 70, 5, "%d%%")
    slider(pFarm, "Hover", "Độ cao đứng trên quái", "Hover height", 8, 40, 1, "%d")
    toggle(pFarm, "AutoStart", "Tự bật farm khi vào game", "Auto-start on join")

    ------------------------------------------------------------------ COMBAT
    local pCombat = addTab("combat", "Chiến đấu", "Combat")
    section(pCombat, "GOM QUÁI", "MOB BRING")
    toggle(pCombat, "Bring", "Gom quái về một điểm", "Bring mobs together")
    toggle(pCombat, "SmartBring", "Gom không được -> đánh 1 cái rồi gom", "Can't pull -> hit once, then pull")
    toggle(pCombat, "GhostFix", "Sửa lỗi đam (quái không mất máu)", "Fix damage bug (no HP loss)")
    slider(pCombat, "GhostTime", "Nghi lỗi đam sau", "Flag as bugged after", 0.8, 4, 0.1, "%.1f s")
    slider(pCombat, "BringSpeed", "Tốc độ gom quái", "Bring speed", 40, 400, 10, "%d")
    info(pCombat, "Quái lỗi đã phát hiện", "Bugged mobs detected", function() return STAT.ghosts end)
    info(pCombat, "Đã sửa (đánh trúng rồi gom lại)", "Fixed (hit, then re-pulled)", function() return STAT.fixed end)

    section(pCombat, "FAST ATTACK (SPAM ĐÁNH)", "FAST ATTACK (HIT SPAM)")
    toggle(pCombat, "Fast", "Bật Fast Attack", "Enable Fast Attack")
    slider(pCombat, "AttackRate", "Tốc độ đánh (lần/giây)", "Attack rate (per sec)", 10, 90, 1, "%d")
    slider(pCombat, "AttackThreads", "Số luồng song song", "Parallel threads", 1, 6, 1, "%d")
    slider(pCombat, "AttackRange", "Tầm đánh", "Attack range", 30, 90, 1, "%d")
    slider(pCombat, "AttackMax", "Số quái tối đa mỗi đòn", "Max targets per hit", 3, 20, 1, "%d")
    seg(pCombat, "Weapon", "Vũ khí", "Weapon", { { "Melee", "Melee" }, { "Sword", "Sword" } })

    section(pCombat, "AUTO SKILL (SPAM SKILL)", "AUTO SKILL (SKILL SPAM)")
    toggle(pCombat, "AutoSkill", "Bật Auto Skill", "Enable Auto Skill")
    chips(pCombat, "Phím skill", "Skill keys", { { "SkillZ", "Z" }, { "SkillX", "X" }, { "SkillC", "C" }, { "SkillV", "V" } })
    slider(pCombat, "SkillDelay", "Độ trễ giữa các skill", "Delay between skills", 0.1, 1.5, 0.05, "%.2f s")
    slider(pCombat, "SkillRange", "Chỉ xài khi quái trong tầm", "Only when mobs within", 20, 90, 1, "%d")
    slider(pCombat, "SkillMinMobs", "Số quái tối thiểu", "Minimum mobs", 1, 10, 1, "%d")
    toggle(pCombat, "SkillBossOnly", "Chỉ xài skill khi có boss", "Only use skills near a boss")

    ------------------------------------------------------------------ DODGE
    local pDodge = addTab("dodge", "Né skill", "Dodge")
    section(pDodge, "NÉ SKILL", "SKILL DODGE")
    toggle(pDodge, "Dodge", "BẬT / TẮT NÉ SKILL", "DODGE ON / OFF")
    toggle(pDodge, "DodgeMobs", "Né cả quái thường", "Dodge normal mobs too")
    toggle(pDodge, "DodgePredict", "Đoán nhịp skill boss (né trước)", "Predict boss skill rhythm (pre-dodge)")
    slider(pDodge, "DodgeLead", "Né sớm / giữ thêm", "Lead / hold extra", 0, 1.5, 0.05, "%.2f s")
    slider(pDodge, "DodgeHeight", "Độ cao khi né", "Dodge height", 60, 260, 5, "%d")
    slider(pDodge, "DodgeRange", "Phạm vi theo dõi quái", "Monster watch range", 100, 500, 10, "%d")
    info(pDodge, "Số lần đã né", "Dodges so far", function() return STAT.dodges end)
    info(pDodge, "Trạng thái", "State", function()
        if not CFG.Dodge then return L("Tắt", "Off") end
        return dodgeActive() and L("Đang né!", "Dodging!") or L("Sẵn sàng", "Ready")
    end)

    ------------------------------------------------------------------ CAKE
    local pCake = addTab("cake", "Katakuri", "Katakuri")
    hero(pCake, "Cake", "BẮT ĐẦU FARM KATAKURI", "START KATAKURI FARM", "DỪNG FARM KATAKURI", "STOP KATAKURI FARM")
    seg(pCake, "CakeBoss", "Boss", "Boss", { { "Cake Prince", "Cake Prince" }, { "Dough King", "Dough King" } })
    toggle(pCake, "CakeRepeat", "Lặp lại sau khi hạ boss", "Repeat after boss dies")
    info(pCake, "Tiến độ diệt quái", "Mob progress", function()
        local n, est = cakeDone()
        return tostring(n) .. "/" .. K.CAKE_NEED .. (est and " ~" or "")
    end)
    info(pCake, "Boss đã hạ", "Bosses defeated", function() return STAT.bossKills end)
    button(pCake, "Kiểm tra drip_mama", "Check drip_mama", function()
        task.spawn(function()
            local ready = cakeCheck()
            notify("drip_mama", (Cake.text and tostring(Cake.text) or L("Không có phản hồi", "No response"))
                .. (ready and L(" (sẵn sàng)", " (ready)") or ""), "info", 5)
        end)
    end)

    ------------------------------------------------------------------ TRAVEL
    local pTravel = addTab("travel", "Di chuyển", "Travel")
    section(pTravel, "ĐI NGAY", "GO NOW")
    button(pTravel, "Tới Haunted Castle (thuyền)", "Go to Haunted Castle (boat)", function() travelBoatNow() end)
    button(pTravel, "Bay tới khu quái", "Fly to the mob area", function() travelFlyNow() end)
    button(pTravel, "Tới Cake Land (drip_mama)", "Go to Cake Land (drip_mama)", function() travelCakeNow() end)
    section(pTravel, "TỐC ĐỘ", "SPEED")
    slider(pTravel, "TweenSpeed", "Tốc độ bay", "Flying speed", 100, 400, 10, "%d")
    slider(pTravel, "BoatSpeed", "Tốc độ thuyền", "Boat speed", 150, 500, 10, "%d")

    ------------------------------------------------------------------ MISC
    local pMisc = addTab("misc", "Khác", "Misc")
    section(pMisc, "CHỈ SỐ & BONE", "STATS & BONES")
    toggle(pMisc, "AutoStats", "Tự cộng điểm chỉ số", "Auto stat points")
    seg(pMisc, "StatPoint", "Cộng vào", "Put into", { { "Melee", "Melee" }, { "Defense", "Def" }, { "Sword", "Sword" } })
    toggle(pMisc, "RandomBone", "Tự quay Bone (Random)", "Auto Bone roll")
    info(pMisc, "Bone hiện có", "Bones now", function() return STAT.bonesNow or "?" end)
    section(pMisc, "HIỆU NĂNG & HỆ THỐNG", "PERFORMANCE & SYSTEM")
    toggle(pMisc, "Lag", "Giảm lag", "Reduce lag")
    toggle(pMisc, "NoRender", "Tắt render 3D (tiết kiệm GPU)", "Disable 3D rendering")
    toggle(pMisc, "Rejoin", "Tự vào lại server khi mất kết nối", "Auto rejoin on disconnect")
    toggle(pMisc, "Notify", "Hiện thông báo", "Show notifications")
    toggle(pMisc, "HUD", "Hiện thanh trạng thái", "Show status bar")
    button(pMisc, "Đặt lại thống kê", "Reset statistics", function()
        STAT.kills, STAT.quests, STAT.rolls, STAT.bonesGain, STAT.farmSecs, STAT.milestone = 0, 0, 0, 0, 0, 0
        STAT.ghosts, STAT.fixed, STAT.dodges = 0, 0, 0
        notify("KIÊN 94", L("Đã đặt lại thống kê", "Statistics reset"), "info", 2)
    end)

    farmBtnRefresh = function() for _, f in ipairs(heroList) do f() end end
    UI_select("farm")

    -- nút tròn nhỏ khi ẩn menu
    Orb = make("TextButton", { Name = "Orb", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 12, 0.5, 0),
        Size = UDim2.fromOffset(38, 38), BackgroundColor3 = GOLD, BorderSizePixel = 0, Text = "K",
        Font = Enum.Font.GothamBlack, TextSize = 18, TextColor3 = BLACK, AutoButtonColor = false, Visible = false }, g)
    corner(Orb, 19)
    make("UIGradient", { Color = BTNGRAD, Rotation = 90 }, Orb)
    stroke(Orb, GOLDHI, 1, 0.3)
    Orb.MouseButton1Click:Connect(function() setShown(true) end)

    -- đổi ngôn ngữ: cập nhật nút VI/EN
    langExtra[#langExtra + 1] = function() if langBtn then langBtn.Text = CFG.Lang == "en" and "EN" or "VI" end end

    -- cập nhật số liệu (nhẹ, 2 lần/giây)
    refreshStats = function()
        for _, f in ipairs(infoFns) do pcall(f) end
        local mode = CFG.Bone and "BONE" or (CFG.Cake and "KATAKURI" or nil)
        if mode then
            footMode.Text = "ON  " .. mode
            footMode.TextColor3 = GREEN
            hudDot.BackgroundColor3 = GREEN
        else
            footMode.Text = L("NGHỈ", "IDLE")
            footMode.TextColor3 = SUB
            hudDot.BackgroundColor3 = GOLD
        end
    end

    -- ẩn / hiện bằng RightShift; xử lý kéo thả (cửa sổ + thanh trượt)
    keep(UIS.InputBegan:Connect(function(i)
        if i.KeyCode == Enum.KeyCode.RightShift then setShown(not shown) end
    end))
    keep(UIS.InputChanged:Connect(function(i)
        local t = i.UserInputType
        if t ~= Enum.UserInputType.MouseMovement and t ~= Enum.UserInputType.Touch then return end
        if dragFn then
            dragFn(i.Position.X)
        elseif winDrag then
            local d = i.Position - winDrag.start
            local p = winDrag.pos
            Main.Position = UDim2.new(p.X.Scale, p.X.Offset + d.X, p.Y.Scale, p.Y.Offset + d.Y)
        end
    end))
    keep(UIS.InputEnded:Connect(function(i)
        if isPress(i) then
            winDrag = nil
            if dragFn then
                dragFn = nil
                if dragPage then dragPage.ScrollingEnabled = true; dragPage = nil end
            end
        end
    end))
end

buildUI()
openMain = function() setShown(true) end
end
-- ====== NUT DI CHUYEN THU CONG ======
local travelToken = 0
local function runTravel(name, fn)
    if CFG.Bone or CFG.Cake then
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

-- ====== CÁC VÒNG LẶP NỀN ======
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
                setStatus(L("Lỗi: ", "Error: ") .. tostring(err))
                notify(L("Lỗi ", "Error ") .. label, tostring(err), "error")
                task.wait(0.5)
            end
        end
    end
end)

-- Fast Attack: nhịp theo AttackRate, nhiều đòn mỗi nhịp khi tốc độ cao
task.spawn(function()
    while alive do
        if CFG.Fast and (CFG.Bone or CFG.Cake) then
            local burst = math.max(1, math.ceil(CFG.AttackRate / 60))
            for _ = 1, burst do pcall(fastAttackOnce) end
            task.wait(burst / math.max(CFG.AttackRate, 1))
        else
            task.wait(0.2)
        end
    end
end)

-- Auto Skill: spam Z X C V theo từng phím đã bật
task.spawn(function()
    local keyList = { { "SkillZ", Enum.KeyCode.Z }, { "SkillX", Enum.KeyCode.X },
                      { "SkillC", Enum.KeyCode.C }, { "SkillV", Enum.KeyCode.V } }
    local warned = false
    while alive do
        task.wait(0.15)
        if CFG.AutoSkill and (CFG.Bone or CFG.Cake) then
            if not VIM then
                if not warned then
                    warned = true
                    notify("Auto Skill", L("Executor không hỗ trợ VirtualInputManager", "Executor lacks VirtualInputManager"), "error", 6)
                end
            else
                pcall(function()
                    local c, _, r = getChar()
                    if not c then return end
                    equip()
                    if not c:FindFirstChildOfClass("Tool") then return end
                    local folder = Workspace:FindFirstChild("Enemies")
                    if not folder then return end
                    local count, bossNear = 0, false
                    for _, e in ipairs(folder:GetChildren()) do
                        local er, eh = e:FindFirstChild("HumanoidRootPart"), e:FindFirstChildOfClass("Humanoid")
                        if er and eh and eh.Health > 0 and (er.Position - r.Position).Magnitude <= CFG.SkillRange then
                            count += 1
                            if CAKE_BOSSES[e.Name] then bossNear = true end
                        end
                    end
                    if count < CFG.SkillMinMobs then return end
                    if CFG.SkillBossOnly and not bossNear then return end
                    for _, k in ipairs(keyList) do
                        if not (alive and CFG.AutoSkill) or dodgeActive() then break end
                        if CFG[k[1]] then
                            pcall(function() VIM:SendKeyEvent(true, k[2], false, game) end)
                            task.wait(0.05)
                            pcall(function() VIM:SendKeyEvent(false, k[2], false, game) end)
                            task.wait(math.max(CFG.SkillDelay, 0.05))
                        end
                    end
                end)
            end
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

-- thời gian farm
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

-- theo dõi NV nền liên tục (kể cả lúc đang di chuyển) -> luôn biết khi nào cần nhận NV tiếp
task.spawn(function()
    while alive do
        task.wait(0.25)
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

setStatus(L("Sẵn sàng - bật Auto Farm Bone hoặc Katakuri", "Ready - enable Auto Farm Bone or Katakuri"))
if refreshStats then pcall(refreshStats) end

-- ====== MỞ MENU + THÔNG BÁO CHÀO ======
openMain()
notify("KIÊN 94", L("Script đã sẵn sàng! RightShift để ẩn / hiện menu", "Script ready! RightShift hides / shows the menu"), "success", 5)
if not isSea3() then
    task.delay(0.6, function()
        notify(L("Cảnh báo", "Warning"), L("Bạn chưa ở Sea 3 - hãy qua Third Sea để farm", "You're not in Sea 3 - go to the Third Sea to farm"), "warn", 6)
    end)
end
if not Net then
    task.delay(1.2, function()
        notify("Fast Attack", L("Không thấy Net - Fast Attack không chạy, dùng Activate() dự phòng", "Net not found - Fast Attack off, using Activate() fallback"), "warn", 6)
    end)
end
if CFG.NoRender then hooks.NoRender(true) end
if CFG.AutoStart then
    task.delay(1.5, function()
        if alive then
            notify("Auto Start", L("Tự động bật farm sau 3 giây...", "Auto-starting farm in 3 seconds..."), "info", 3)
            task.wait(3)
            if alive then setCfg(CFG.LastMode == "Cake" and "Cake" or "Bone", true) end
        end
    end)
end
