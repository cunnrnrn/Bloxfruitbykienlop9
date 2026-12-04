--[[ KIÊN 94 - Bone + Katakuri Farm v8 (v7 + sua loi NV + farm di chuyen quanh bai)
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
K.SAVE_FILE = "Kien94_BoneFarm_v8.json"
K.OLD_SAVE  = "Kien94_BoneFarm_v7.json"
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
}
K.TRANSIENT = { Bone = true, Cake = true, AutoClick = true }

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

-- ====== MAN HINH KHOI DONG ======
local Loader = { target = 0, shown = 0, dead = false }
do
    local overlay = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0),
        BackgroundTransparency = 1, ZIndex = 300, Active = true }, g)
    tween(overlay, 0.35, { BackgroundTransparency = 0.3 })
    local card = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(400, 176), BackgroundColor3 = BG, BorderSizePixel = 0 }, overlay)
    corner(card, 8)
    local cst = stroke(card, RED, 1.5, 0)
    local cscale = make("UIScale", { Scale = 0.8 }, card)
    local vp = Vector2.new(800, 600)
    pcall(function() vp = Workspace.CurrentCamera.ViewportSize end)
    local fit = math.clamp(math.min(vp.X / 440, vp.Y / 230), 0.6, 1)
    tween(cscale, 0.45, { Scale = fit }, Enum.EasingStyle.Back)

    make("Frame", { Position = UDim2.fromOffset(0, 0), Size = UDim2.new(0, 4, 1, 0),
        BackgroundColor3 = RED, BorderSizePixel = 0 }, card)
    local logo = make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(28, 20),
        Size = UDim2.new(1, -56, 0, 46), Text = "KIÊN 94", TextColor3 = WHITE,
        Font = Enum.Font.GothamBlack, TextSize = 40, TextXAlignment = Enum.TextXAlignment.Left }, card)
    local lgrad = make("UIGradient", { Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, WHITE),
        ColorSequenceKeypoint.new(0.5, REDHI),
        ColorSequenceKeypoint.new(1, WHITE) }) }, logo)
    make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(28, 68),
        Size = UDim2.new(1, -56, 0, 16), Text = "BONE + KATAKURI FARM   |   BLOX FRUITS - SEA 3   |   v7",
        TextColor3 = SUB, Font = Enum.Font.GothamMedium, TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left }, card)

    local stLbl = make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(28, 104),
        Size = UDim2.new(1, -110, 0, 18), Text = L("Đang khởi động...", "Starting up..."), TextColor3 = TXT,
        Font = Enum.Font.GothamMedium, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd }, card)
    local pctLbl = make("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, -28, 0, 102), Size = UDim2.fromOffset(70, 22), Text = "0%",
        TextColor3 = RED, Font = Enum.Font.GothamBlack, TextSize = 18,
        TextXAlignment = Enum.TextXAlignment.Right }, card)
    local track = make("Frame", { Position = UDim2.fromOffset(28, 132), Size = UDim2.new(1, -56, 0, 6),
        BackgroundColor3 = OFF, BorderSizePixel = 0 }, card)
    corner(track, 3)
    local fill = make("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = WHITE, BorderSizePixel = 0 }, track)
    corner(fill, 3)
    local fgrad = make("UIGradient", { Color = BARGRAD }, fill)
    local tips = {
        L("Mẹo: RightShift để ẩn / hiện menu", "Tip: RightShift hides / shows the menu"),
        L("Mẹo: bật Né skill để boss không đánh trúng bạn", "Tip: enable Dodge so bosses can't hit you"),
        L("Mẹo: Auto Start + Auto Rejoin để treo máy qua đêm", "Tip: Auto Start + Auto Rejoin to AFK overnight"),
        L("Mẹo: giảm tốc độ bay nếu bị giật ngược", "Tip: lower fly speed if you get rubber-banded"),
        L("Mẹo: nút AUTO CLICK bên trái màn hình bật là đánh nhanh luôn, không cần farm", "Tip: the AUTO CLICK button on the left fast-attacks right away, no farm needed"),
    }
    make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(28, 148),
        Size = UDim2.new(1, -56, 0, 16), Text = tips[math.random(1, #tips)], TextColor3 = SUB,
        Font = Enum.Font.Gotham, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left }, card)

    local conn = RunService.RenderStepped:Connect(function(dt)
        if Loader.dead then return end
        local t = os.clock()
        Loader.shown += (Loader.target - Loader.shown) * math.min(1, dt * 5)
        if Loader.target - Loader.shown < 0.2 then Loader.shown = Loader.target end
        fill.Size = UDim2.new(math.clamp(Loader.shown / 100, 0, 1), 0, 1, 0)
        pctLbl.Text = string.format("%d%%", math.floor(Loader.shown + 0.5))
        cst.Transparency = 0.15 + 0.3 * (0.5 + 0.5 * math.sin(t * 4))
        fgrad.Offset = Vector2.new(((t * 0.8) % 2) - 1, 0)
        lgrad.Offset = Vector2.new(math.sin(t * 1.8) * 0.8, 0)
    end)
    keep(conn)

    function Loader.step(p, text, hold)
        if text then stLbl.Text = text end
        Loader.target = math.max(Loader.target, p)
        local t0 = os.clock()
        while Loader.shown < Loader.target - 2 and os.clock() - t0 < 1 do task.wait() end
        if hold then task.wait(hold) end
    end
    function Loader.finish()
        Loader.step(100, L("Sẵn sàng!", "Ready!"), 0.4)
        Loader.dead = true
        pcall(function() conn:Disconnect() end)
        tween(cscale, 0.4, { Scale = fit * 1.08 })
        fadeOut(card, 0.4)
        tween(overlay, 0.4, { BackgroundTransparency = 1 })
        task.wait(0.45)
        overlay:Destroy()
    end
end
Loader.step(8, L("Khởi tạo dịch vụ...", "Initializing services..."))

-- ====== DU LIEU ======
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

local Q = { state = "none", lostAt = nil, guiWorks = false }
local QA = { untilT = 0, untilKills = 0 }   -- che do "gia dinh": khi GUI khong doc duoc
local lastQuestTry, questFails = 0, 0
local remoteBad = 0
K.COOLDOWNS = { 3, 5, 10, 20, 40, 60 }
local function questCooldown() return K.COOLDOWNS[math.min(questFails + 1, #K.COOLDOWNS)] end

-- NV da nhan nhung GUI khong doc duoc -> coi nhu dang lam den khi du ~35 quai hoac 4 phut
local function assumedActive()
    return (not Q.guiWorks) and os.clock() < QA.untilT and STAT.kills < QA.untilKills
end

local function updateQuest()
    local st = questState()
    if st == "active" then
        Q.state = "active"
        Q.guiWorks = true
        Q.lostAt = nil
    elseif Q.state == "active" then
        local now = os.clock()
        Q.lostAt = Q.lostAt or now
        if st == "done" or now - Q.lostAt >= 0.25 then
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

K.QUEST_KILLS_MAX = 12   -- da ha tu ngan nay quai ma van "active" -> coi nhu NV xong, nhan lai
local function needQuest()
    if not CFG.Quest then return false end
    if Q.state == "active" then
        Q.killsAt = Q.killsAt or STAT.kills
        if STAT.kills - Q.killsAt >= K.QUEST_KILLS_MAX and (os.clock() - lastQuestTry) > 15 then
            Q.state = "none"; Q.killsAt = nil      -- NV ket / GUI doc sai -> ep nhan lai
            questFails = 0; remoteBad = 0
        else
            return false
        end
    elseif assumedActive() then
        return false
    end
    return (os.clock() - lastQuestTry) > questCooldown()
end

-- nhan NV TU XA bang remote (khong can bay toi NPC) -> khong mat thoi gian cho
local remoteBadAt = 0
local function quickQuest(qname, qid)
    if remoteBad >= 2 then
        if os.clock() - remoteBadAt > 45 then remoteBad = 0 else return false end   -- thu lai remote sau 45s
    end
    if not CommF then return false end
    local wasDone = (Q.state == "done")
    invoke("StartQuest", qname, qid)
    local t0 = os.clock()
    while os.clock() - t0 < 0.6 do
        if questState() == "active" then
            Q.state = "active"; Q.guiWorks = true; Q.lostAt = nil
            questFails = 0; remoteBad = 0
            lastQuestTry = os.clock()
            Q.killsAt = STAT.kills
            touchProgress()
            notify(L("Nhiệm vụ", "Quest"), L("Đã nhận ", "Accepted ") .. qname .. " (" .. qid .. ")", "info")
            return true
        end
        task.wait(0.05)
    end
    if wasDone then
        -- GUI van hien (n/n) cu chua kip cap nhat: coi nhu da gui nhan, doi quai tiep roi kiem tra lai
        lastQuestTry = os.clock()
        Q.state = "none"; Q.killsAt = STAT.kills
        return true
    end
    remoteBad += 1; remoteBadAt = os.clock()
    return false
end

-- true = phai roi vong danh de di nhan NV; nhan tu xa duoc thi o lai danh luon
local function questBreak(qname, qid)
    if not needQuest() then return false end
    if quickQuest(qname, qid) then return false end
    return true
end

-- bay toi NPC (neu chua gan), nhan NV, roi quay lai farm NGAY (khong dung cho)
local function takeQuestAt(npcPos, qname, qid)
    lastQuestTry = os.clock()
    if quickQuest(qname, qid) then return true end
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
    task.wait(0.25)
    if questState() == "active" then
        Q.state = "active"; Q.guiWorks = true; questFails = 0; Q.killsAt = STAT.kills
        return true
    end
    local ok = invoke("StartQuest", qname, qid)
    for _ = 1, 10 do
        task.wait(0.25)
        if questState() == "active" then
            Q.state = "active"; Q.guiWorks = true; Q.lostAt = nil
            questFails = 0
            Q.killsAt = STAT.kills
            touchProgress()
            notify(L("Nhiệm vụ", "Quest"), L("Đã nhận ", "Accepted ") .. qname .. " (" .. qid .. ")", "info")
            return true
        end
    end
    if ok and not Q.guiWorks then
        -- GUI khong xac nhan duoc, nhung remote da chay -> cu di farm, khong dung lai
        QA.untilT = os.clock() + 240
        QA.untilKills = STAT.kills + 35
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
    if not ok and questFails >= 3 then questIdx = questIdx % #QUESTS + 1; remoteBad = 0; questFails = 0 end
    return ok
end

local function resetQuestState()
    Q.state = "none"; Q.lostAt = nil
    QA.untilT = 0; QA.untilKills = 0
    lastQuestTry = 0; questFails = 0; remoteBad = 0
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

-- ====== BRING MOB (GOM QUAI) ======
-- Moi khung hinh: keo moi quai trong tam ve diem tu (bringAnchor), giu no dung yen,
-- xep thanh cum nho de Fast Attack danh trung het.
local bringAnchor = nil
local farmAnchor = nil
local function clearBring() bringAnchor = nil end
local function bringRange() return math.max(CFG.BringRange or 300, 60) end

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

keep(RunService.Heartbeat:Connect(function(dt)
    if not (alive and (CFG.Bone or CFG.Cake) and CFG.Bring and bringAnchor) then return end
    local folder = Workspace:FindFirstChild("Enemies")
    if not folder then return end
    local set = CFG.Cake and CAKE_MOBS or MOBS
    local speed = math.max(CFG.BringSpeed, 1)
    local step = (speed >= 1500) and math.huge or speed * math.min(dt, 0.1)
    local range = bringRange()
    for _, e in ipairs(folder:GetChildren()) do
        if set[e.Name] then
            local h, r = e:FindFirstChildOfClass("Humanoid"), e:FindFirstChild("HumanoidRootPart")
            if h and r and h.Health > 0 and (r.Position - bringAnchor).Magnitude <= range then
                local s = mobSlot[e]
                if not s then slotN += 1; s = slotN; mobSlot[e] = s end
                if not mobHeld[e] then
                    mobHeld[e] = true
                    pcall(function() h.WalkSpeed = 0; h.JumpPower = 0; h.AutoRotate = false end)
                end
                local a, rad = s * 2.399, 1 + (s % 5) * 0.9
                local target = bringAnchor + Vector3.new(math.cos(a) * rad, 0, math.sin(a) * rad)
                local diff = target - r.Position
                local d = diff.Magnitude
                r.CanCollide = false
                if d > 1 then
                    r.CFrame = CFrame.new(r.Position + diff.Unit * math.min(d, step)) * r.CFrame.Rotation
                end
                r.AssemblyLinearVelocity = Vector3.zero
                r.AssemblyAngularVelocity = Vector3.zero
            end
        end
    end
end))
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
        if CFG.Dodge and (CFG.Bone or CFG.Cake) then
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
        if not mr or (mr.Position - farmAnchor).Magnitude > bringRange() then break end

        local focus = mr.Position
        if CFG.Bring then focus = farmAnchor; bringAnchor = farmAnchor else bringAnchor = nil end
        boostSim()
        hoverTo(CFrame.new(focus + Vector3.new(0, CFG.Hover, 0)))

        if CFG.Haki then autoHaki() end
        local tool = equip()
        if tool and not dodgeActive() then pcall(function() tool:Activate() end) end
        task.wait()
    end
end

-- ====== PATROL: chon cum quai de di den (di vong quanh bai) ======
K.PATROL_TIME = 8
K.PATROL_OFFSETS = {
    Vector3.new(0, 0, 0), Vector3.new(160, 0, 0), Vector3.new(110, 0, 110), Vector3.new(0, 0, 160),
    Vector3.new(-110, 0, 110), Vector3.new(-160, 0, 0), Vector3.new(-110, 0, -110),
    Vector3.new(0, 0, -160), Vector3.new(110, 0, -110),
}
local function countMobs(pos, rad)
    local n = 0
    local folder = Workspace:FindFirstChild("Enemies")
    if not folder then return 0 end
    for _, e in ipairs(folder:GetChildren()) do
        if MOBS[e.Name] then
            local h, r = e:FindFirstChildOfClass("Humanoid"), e:FindFirstChild("HumanoidRootPart")
            if h and r and h.Health > 0 and (r.Position - pos).Magnitude <= rad then n += 1 end
        end
    end
    return n
end
-- chon quai co nhieu quai ben canh nhat; uu tien cum xa diem vua farm (de di vong), roi moi toi cum gan
local function pickAnchor(myPos)
    local folder = Workspace:FindFirstChild("Enemies")
    if not folder then return nil end
    local list = {}
    for _, e in ipairs(folder:GetChildren()) do
        if MOBS[e.Name] then
            local h, r = e:FindFirstChildOfClass("Humanoid"), e:FindFirstChild("HumanoidRootPart")
            if h and r and h.Health > 0 then list[#list + 1] = r.Position end
        end
    end
    if #list == 0 then return nil end
    local avoid = K.lastAnchor
    local best, bestScore
    for _, p in ipairs(list) do
        local near = 0
        for _, q2 in ipairs(list) do if (q2 - p).Magnitude <= 70 then near += 1 end end
        local score = near * 10 - (p - myPos).Magnitude * 0.02
        if avoid and (p - avoid).Magnitude < 90 then score -= 1000 end   -- tru diem cho cum vua farm
        if not bestScore or score > bestScore then best, bestScore = p, score end
    end
    return best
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

    -- ===== DI CHUYEN QUANH BAI (patrol) =====
    local anchorPos = pickAnchor(r2.Position)
    if not anchorPos then
        farmAnchor = nil; bringAnchor = nil
        K.patrolIdx = (K.patrolIdx or 0) % #K.PATROL_OFFSETS + 1
        local wp = K.MOB_SPOT * CFrame.new(K.PATROL_OFFSETS[K.patrolIdx])
        setStatus(L("Đang đi vòng bãi tìm quái...", "Roaming the field for mobs..."))
        flyTo(wp)
        task.wait(0.3)
        return
    end
    if not farmAnchor or (anchorPos - farmAnchor).Magnitude > 25 then
        K.lastAnchor = farmAnchor
        farmAnchor = anchorPos
        K.anchorSince = os.clock()
    end

    local lastChk = 0
    huntLoop(MOBS, L("Đang farm Bone...", "Farming Bone..."), function()
        -- het NV (hoac GUI bao done) -> thoat ra nhan NV tiep, roi quay lai farm
        if CFG.Quest and os.clock() - lastChk > 0.25 then
            lastChk = os.clock()
            updateQuest()
            local q = QUESTS[questIdx]
            if questBreak(q[1], q[2]) then return true end
        end
        -- o 1 diem qua lau / con it quai quanh diem -> chuyen sang cum khac
        if os.clock() - (K.anchorSince or 0) > K.PATROL_TIME and countMobs(farmAnchor, 70) <= 1 then
            K.lastAnchor = farmAnchor
            farmAnchor = nil; bringAnchor = nil
            return true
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
            task.wait(0.2)
        end
        return
    end
    local mr = mob:FindFirstChild("HumanoidRootPart")
    if mr and (not farmAnchor or (mr.Position - farmAnchor).Magnitude > bringRange()) then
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
        if CFG.Quest and qEntry and now - lastQChk > 0.25 then
            lastQChk = now
            updateQuest()
            if questBreak(qEntry.quest[1], qEntry.quest[2]) then return true end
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

-- ====== UI : KIEN 94 (den / do) ======
local orderCounter = 0
local function nextOrder() orderCounter += 1 return orderCounter end

local main, uiScale, baseScale, floatBtn, menuOpen
local openMain, closeMain
local FPS = 60

local function buildUI()
    main = make("Frame", { Name = "Main", AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(640, 424),
        BackgroundColor3 = WHITE, BorderSizePixel = 0, ClipsDescendants = true, Visible = false }, g)
    corner(main, 10)
    make("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(17, 17, 20), Color3.fromRGB(9, 9, 11)),
        Rotation = 90 }, main)
    local mainStroke = stroke(main, RED, 1.5, 0.2)
    local DARKRED = Color3.fromRGB(46, 8, 14)
    local mainGrad = make("UIGradient", { Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, RED), ColorSequenceKeypoint.new(0.3, DARKRED),
        ColorSequenceKeypoint.new(0.5, REDHI), ColorSequenceKeypoint.new(0.7, DARKRED),
        ColorSequenceKeypoint.new(1, RED) }) }, mainStroke)

    uiScale = make("UIScale", { Scale = 1 }, main)
    baseScale = 1
    pcall(function()
        local vp = Workspace.CurrentCamera.ViewportSize
        baseScale = math.clamp(math.min(vp.X / 680, vp.Y / 470), 0.5, 1)
    end)
    uiScale.Scale = baseScale

    -- ===== nen: anh sang troi + tia lua bay len =====
    local function glowBlob(px, py, size, col)
        local box = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(px, py),
            Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, BorderSizePixel = 0 }, main)
        for i = 1, 7 do
            local s = size * (1 - (i - 1) * 0.13)
            local c = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
                Size = UDim2.fromOffset(s, s), BackgroundColor3 = col, BackgroundTransparency = 0.965,
                BorderSizePixel = 0 }, box)
            make("UICorner", { CornerRadius = UDim.new(1, 0) }, c)
        end
        return box
    end
    local glowA = glowBlob(0.8, 0.3, 300, RED)
    local glowB = glowBlob(0.3, 0.9, 260, REDHI)
    local embers = {}
    for i = 1, 14 do
        local sz = math.random(2, 4)
        local f = make("Frame", { Size = UDim2.fromOffset(sz, sz), BackgroundColor3 = REDHI,
            BackgroundTransparency = 0.7, BorderSizePixel = 0 }, main)
        corner(f, 1)
        embers[i] = { f = f, x = math.random(), y = math.random(), spd = 0.02 + math.random() * 0.04,
            ph = math.random() * 6 }
    end
    local titleGrad

    -- ===== thanh tieu de =====
    local BARC = Color3.fromRGB(12, 12, 14)
    local bar = make("Frame", { Size = UDim2.new(1, 0, 0, 44), BackgroundColor3 = BARC,
        BorderSizePixel = 0, Active = true }, main)
    corner(bar, 10)
    make("Frame", { Position = UDim2.fromOffset(0, 30), Size = UDim2.new(1, 0, 0, 14),
        BackgroundColor3 = BARC, BorderSizePixel = 0 }, bar)
    local sweepLine = make("Frame", { Position = UDim2.fromOffset(0, 44), Size = UDim2.new(1, 0, 0, 2),
        BackgroundColor3 = WHITE, BorderSizePixel = 0 }, main)
    local sweepGrad = make("UIGradient", { Color = SWEEP }, sweepLine)

    local logo = make("Frame", { Position = UDim2.fromOffset(12, 9), Size = UDim2.fromOffset(26, 26),
        BackgroundColor3 = RED, BorderSizePixel = 0 }, bar)
    corner(logo, 7)
    make("TextLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = "K",
        TextColor3 = WHITE, Font = Enum.Font.GothamBlack, TextSize = 17 }, logo)
    local titleLbl = make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(48, 5),
        Size = UDim2.fromOffset(150, 20), Text = "KIÊN 94", TextColor3 = WHITE,
        Font = Enum.Font.GothamBlack, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left }, bar)
    titleGrad = make("UIGradient", { Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, WHITE), ColorSequenceKeypoint.new(0.5, REDHI),
        ColorSequenceKeypoint.new(1, WHITE) }) }, titleLbl)
    make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(48, 24),
        Size = UDim2.fromOffset(220, 14), Text = "Bone + Katakuri Farm  v7  |  Sea 3", TextColor3 = SUB,
        Font = Enum.Font.GothamMedium, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left }, bar)

    local function barBtn(txt, xOff, hoverCol)
        local b = make("TextButton", { Size = UDim2.fromOffset(28, 24), Position = UDim2.new(1, xOff, 0.5, -12),
            BackgroundColor3 = Color3.fromRGB(28, 28, 32), Text = txt, TextColor3 = TXT,
            Font = Enum.Font.GothamBold, TextSize = 14, AutoButtonColor = false }, bar)
        corner(b, 6)
        b.MouseEnter:Connect(function() tween(b, 0.12, { BackgroundColor3 = hoverCol }) end)
        b.MouseLeave:Connect(function() tween(b, 0.12, { BackgroundColor3 = Color3.fromRGB(28, 28, 32) }) end)
        return b
    end
    local btnMin   = barBtn("-", -70, Color3.fromRGB(60, 60, 68))
    local btnClose = barBtn("X", -38, RED)

    -- chon ngon ngu: VI | EN
    local langBox = make("Frame", { Position = UDim2.new(1, -142, 0.5, -12), Size = UDim2.fromOffset(62, 24),
        BackgroundColor3 = Color3.fromRGB(20, 20, 24), BorderSizePixel = 0 }, bar)
    corner(langBox, 6)
    stroke(langBox, LINE, 1, 0.2)
    local langBtns = {}
    for i, code in ipairs({ "vi", "en" }) do
        local b = make("TextButton", { Position = UDim2.fromOffset(2 + (i - 1) * 29, 2), Size = UDim2.fromOffset(28, 20),
            BackgroundColor3 = RED, BackgroundTransparency = 1, Text = string.upper(code), TextColor3 = SUB,
            Font = Enum.Font.GothamBold, TextSize = 11, AutoButtonColor = false }, langBox)
        corner(b, 5)
        b.MouseButton1Click:Connect(function() setCfg("Lang", code) end)
        langBtns[code] = b
    end
    langRefresh = function()
        for code, b in pairs(langBtns) do
            local on = CFG.Lang == code
            tween(b, 0.15, { BackgroundTransparency = on and 0 or 1, TextColor3 = on and WHITE or SUB })
        end
    end
    langRefresh()

    -- ===== thanh ben + noi dung + chan trang =====
    local TAB_H = 34
    local side = make("Frame", { Position = UDim2.fromOffset(0, 46), Size = UDim2.new(0, 136, 1, -72),
        BackgroundColor3 = SIDE, BorderSizePixel = 0 }, main)
    make("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 1, 1, 0),
        BackgroundColor3 = LINE, BorderSizePixel = 0 }, side)
    local sideList = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, side)
    make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, sideList)
    make("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, sideList)
    local indicator = make("Frame", { Position = UDim2.fromOffset(0, 12), Size = UDim2.fromOffset(3, 26),
        BackgroundColor3 = RED, BorderSizePixel = 0 }, side)
    corner(indicator, 2)

    local content = make("CanvasGroup", { Position = UDim2.fromOffset(136, 46), Size = UDim2.new(1, -136, 1, -72),
        BackgroundTransparency = 1, BorderSizePixel = 0 }, main)

    local foot = make("Frame", { Position = UDim2.new(0, 0, 1, -26), Size = UDim2.new(1, 0, 0, 26),
        BackgroundColor3 = BARC, BorderSizePixel = 0 }, main)
    make("Frame", { Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = LINE, BorderSizePixel = 0 }, foot)
    footStatus = make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 0),
        Size = UDim2.new(1, -150, 1, 0), Text = "", TextColor3 = SUB, Font = Enum.Font.Gotham, TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, foot)
    local footKey = make("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, -12, 0, 0), Size = UDim2.fromOffset(130, 26), TextColor3 = SUB,
        Font = Enum.Font.GothamMedium, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Right }, foot)
    bind(footKey, "RightShift: ẩn / hiện", "RightShift: hide / show")

    local tabs = {}
    local function selectTab(idx, instant)
        for i, t in ipairs(tabs) do
            local on = (i == idx)
            t.page.Visible = on
            tween(t.lbl, 0.2, { TextColor3 = on and TXT or SUB, Position = UDim2.fromOffset(on and 20 or 14, 0) })
            tween(t.btn, 0.15, { BackgroundTransparency = on and 0 or 1 })
        end
        local y = 8 + (idx - 1) * (TAB_H + 4) + 4
        if instant then
            indicator.Position = UDim2.fromOffset(0, y)
        else
            tween(indicator, 0.28, { Position = UDim2.fromOffset(0, y) }, Enum.EasingStyle.Quart)
            local pg = tabs[idx].page
            pg.Position = UDim2.fromOffset(0, 16)
            content.GroupTransparency = 1
            tween(content, 0.32, { GroupTransparency = 0 })
            tween(pg, 0.32, { Position = UDim2.fromOffset(0, 0) }, Enum.EasingStyle.Quart)
        end
    end
    local function newPage(vi, en)
        local page = make("ScrollingFrame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
            BorderSizePixel = 0, ScrollBarThickness = 3, ScrollBarImageColor3 = RED,
            CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Visible = false }, content)
        make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, page)
        make("UIPadding", { PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10),
            PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 14) }, page)
        local idx = #tabs + 1
        local btn = make("TextButton", { Size = UDim2.new(1, 0, 0, TAB_H), BackgroundColor3 = ROW,
            BackgroundTransparency = 1, Text = "", AutoButtonColor = false, LayoutOrder = idx }, sideList)
        corner(btn, 6)
        local lbl = make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 0),
            Size = UDim2.new(1, -16, 1, 0), TextColor3 = SUB, Font = Enum.Font.GothamBold, TextSize = 12,
            TextXAlignment = Enum.TextXAlignment.Left }, btn)
        bind(lbl, vi, en)
        tabs[idx] = { btn = btn, lbl = lbl, page = page }
        btn.MouseEnter:Connect(function()
            if tabs[idx].page.Visible then return end
            tween(lbl, 0.12, { TextColor3 = TXT })
        end)
        btn.MouseLeave:Connect(function()
            if tabs[idx].page.Visible then return end
            tween(lbl, 0.12, { TextColor3 = SUB })
        end)
        btn.MouseButton1Click:Connect(function() selectTab(idx) end)
        return page
    end

    -- ===== thanh phan giao dien =====
    local function rowFrame(page, h)
        local r = make("Frame", { Size = UDim2.new(1, 0, 0, h or 48), BackgroundColor3 = ROW, BorderSizePixel = 0,
            BackgroundTransparency = 0.08, LayoutOrder = nextOrder() }, page)
        corner(r, 7)
        local s = stroke(r, LINE, 1, 0.2)
        return r, s
    end
    local function header(page, vi, en)
        local f = make("Frame", { Size = UDim2.new(1, 0, 0, 22), BackgroundTransparency = 1,
            LayoutOrder = nextOrder() }, page)
        make("Frame", { Position = UDim2.fromOffset(0, 6), Size = UDim2.fromOffset(3, 12),
            BackgroundColor3 = RED, BorderSizePixel = 0 }, f)
        local t = make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 0),
            Size = UDim2.new(1, -10, 1, 0), TextColor3 = TXT, Font = Enum.Font.GothamBold, TextSize = 12,
            TextXAlignment = Enum.TextXAlignment.Left }, f)
        bind(t, vi, en)
        make("Frame", { Position = UDim2.new(0, 10, 1, -1), Size = UDim2.new(1, -10, 0, 1),
            BackgroundColor3 = LINE, BackgroundTransparency = 0.45, BorderSizePixel = 0 }, f)
    end
    local function note(page, vi, en, h)
        local f = make("Frame", { Size = UDim2.new(1, 0, 0, h or 40), BackgroundTransparency = 1,
            LayoutOrder = nextOrder() }, page)
        local t = make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(2, 0),
            Size = UDim2.new(1, -4, 1, 0), TextColor3 = SUB, Font = Enum.Font.Gotham, TextSize = 11,
            TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
            TextYAlignment = Enum.TextYAlignment.Top }, f)
        bind(t, vi, en)
    end
    local function rowLabels(row, nvi, nen, svi, sen, rightPad)
        local t = make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, svi and 7 or 0),
            Size = UDim2.new(1, -(rightPad or 80), 0, svi and 17 or 46), TextColor3 = TXT, Font = Enum.Font.GothamBold,
            TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, row)
        bind(t, nvi, nen)
        if svi then
            local s = make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 25),
                Size = UDim2.new(1, -(rightPad or 80), 0, 16), TextColor3 = SUB, Font = Enum.Font.Gotham,
                TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, row)
            bind(s, svi, sen)
        end
        return t
    end

    local function addToggle(page, nvi, nen, svi, sen, key)
        local row, rs = rowFrame(page, 48)
        rowLabels(row, nvi, nen, svi, sen, 80)
        local track = make("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0),
            Size = UDim2.fromOffset(40, 20), BackgroundColor3 = OFF, BorderSizePixel = 0 }, row)
        corner(track, 5)
        local knob = make("Frame", { Position = UDim2.fromOffset(3, 3), Size = UDim2.fromOffset(14, 14),
            BackgroundColor3 = WHITE, BorderSizePixel = 0 }, track)
        corner(knob, 4)
        local acc = make("Frame", { Position = UDim2.fromOffset(0, 10), Size = UDim2.new(0, 3, 1, -20),
            BackgroundColor3 = RED, BackgroundTransparency = 1, BorderSizePixel = 0 }, row)
        corner(acc, 2)
        local function refresh(anim)
            local on = CFG[key] and true or false
            local d = anim and 0.22 or 0
            tween(track, d, { BackgroundColor3 = on and RED or OFF })
            tween(knob, d, { Position = on and UDim2.fromOffset(23, 3) or UDim2.fromOffset(3, 3) }, Enum.EasingStyle.Back)
            tween(knob, d, { BackgroundColor3 = on and WHITE or Color3.fromRGB(170, 170, 178) })
            tween(rs, d, { Color = on and REDDIM or LINE })
            tween(acc, d, { BackgroundTransparency = on and 0 or 1 })
        end
        refresh(false)
        syncs[key] = refresh
        local hit = make("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "",
            ZIndex = 5 }, row)
        hit.MouseEnter:Connect(function() tween(row, 0.12, { BackgroundColor3 = ROWHOV }) end)
        hit.MouseLeave:Connect(function() tween(row, 0.12, { BackgroundColor3 = ROW }) end)
        hit.MouseButton1Click:Connect(function() setCfg(key, not CFG[key]) end)
    end

    local function addChoice(page, nvi, nen, key, options)
        local row = rowFrame(page, 46)
        rowLabels(row, nvi, nen, nil, nil, 20)
        local n = #options
        local optW = (n > 3) and 58 or 88
        local box = make("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0),
            Size = UDim2.fromOffset(6 + n * optW + (n - 1) * 2, 28), BackgroundColor3 = Color3.fromRGB(14, 14, 16),
            BorderSizePixel = 0 }, row)
        corner(box, 6)
        stroke(box, LINE, 1, 0.2)
        local btns = {}
        local function refresh(anim)
            local d = anim and 0.16 or 0
            for _, o in ipairs(btns) do
                local on = CFG[key] == o.value
                tween(o.b, d, { BackgroundTransparency = on and 0 or 1, TextColor3 = on and WHITE or SUB })
            end
        end
        for i, o in ipairs(options) do
            local b = make("TextButton", { Position = UDim2.fromOffset(3 + (i - 1) * (optW + 2), 3),
                Size = UDim2.fromOffset(optW, 22), BackgroundColor3 = RED, BackgroundTransparency = 1,
                Text = o[2], TextColor3 = SUB, Font = Enum.Font.GothamBold, TextSize = 11, AutoButtonColor = false }, box)
            corner(b, 5)
            b.MouseButton1Click:Connect(function() setCfg(key, o[1]) end)
            btns[#btns + 1] = { b = b, value = o[1] }
        end
        refresh(false)
        syncs[key] = refresh
    end

    local function addSlider(page, nvi, nen, key, min, max, suffix)
        suffix = suffix or ""
        local row = rowFrame(page, 54)
        rowLabels(row, nvi, nen, nil, nil, 100)
        local val = make("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0),
            Position = UDim2.new(1, -12, 0, 8), Size = UDim2.fromOffset(80, 17), TextColor3 = REDHI,
            Font = Enum.Font.GothamBlack, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Right }, row)
        -- doi vi tri nhan len tren cho thanh truot
        row:FindFirstChildWhichIsA("TextLabel").Position = UDim2.fromOffset(12, 8)
        row:FindFirstChildWhichIsA("TextLabel").Size = UDim2.new(1, -100, 0, 17)
        local track = make("Frame", { Position = UDim2.new(0, 12, 0, 37), Size = UDim2.new(1, -24, 0, 4),
            BackgroundColor3 = OFF, BorderSizePixel = 0 }, row)
        corner(track, 2)
        local fill = make("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = RED, BorderSizePixel = 0 }, track)
        corner(fill, 2)
        local knob = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 0, 0.5, 0),
            Size = UDim2.fromOffset(12, 12), BackgroundColor3 = WHITE, BorderSizePixel = 0 }, track)
        corner(knob, 3)
        stroke(knob, REDHI, 2, 0.55)
        local function refresh()
            local a = math.clamp((CFG[key] - min) / (max - min), 0, 1)
            fill.Size = UDim2.new(a, 0, 1, 0)
            knob.Position = UDim2.new(a, 0, 0.5, 0)
            val.Text = tostring(CFG[key]) .. suffix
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
                dragging = true
                setFromX(i.Position.X)
                tween(knob, 0.1, { Size = UDim2.fromOffset(16, 16) })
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
                tween(knob, 0.1, { Size = UDim2.fromOffset(12, 12) })
            end
        end))
    end

    local function addButton(page, nvi, nen, cb, danger)
        local base = danger and Color3.fromRGB(70, 12, 20) or REDDIM
        local b = make("TextButton", { Size = UDim2.new(1, 0, 0, 36), BackgroundColor3 = base,
            Text = "", AutoButtonColor = false, LayoutOrder = nextOrder(), ClipsDescendants = true }, page)
        corner(b, 7)
        stroke(b, RED, 1, 0.5)
        local t = make("TextLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), TextColor3 = TXT,
            Font = Enum.Font.GothamBold, TextSize = 12 }, b)
        bind(t, nvi, nen)
        local sc = make("UIScale", { Scale = 1 }, b)
        b.MouseEnter:Connect(function() tween(b, 0.14, { BackgroundColor3 = RED }) tween(sc, 0.12, { Scale = 1.012 }) end)
        b.MouseLeave:Connect(function() tween(b, 0.14, { BackgroundColor3 = base }) tween(sc, 0.12, { Scale = 1 }) end)
        b.MouseButton1Down:Connect(function() tween(sc, 0.08, { Scale = 0.97 }) end)
        b.MouseButton1Up:Connect(function() tween(sc, 0.1, { Scale = 1.012 }) end)
        b.MouseButton1Click:Connect(function()
            local rp = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
                Size = UDim2.fromOffset(0, 0), BackgroundColor3 = WHITE, BackgroundTransparency = 0.55,
                BorderSizePixel = 0 }, b)
            make("UICorner", { CornerRadius = UDim.new(1, 0) }, rp)
            tween(rp, 0.5, { Size = UDim2.fromOffset(560, 560), BackgroundTransparency = 1 })
            task.delay(0.55, function() rp:Destroy() end)
            pcall(cb)
        end)
        return b
    end

    local statN = 0
    local function statCard(parent, nvi, nen, color)
        statN += 1
        local c = make("Frame", { BackgroundColor3 = ROW, BorderSizePixel = 0, LayoutOrder = statN }, parent)
        corner(c, 7)
        stroke(c, LINE, 1, 0.3)
        local nm = make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 6),
            Size = UDim2.new(1, -20, 0, 14), TextColor3 = SUB, Font = Enum.Font.GothamBold,
            TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, c)
        bind(nm, nvi, nen)
        local v = make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 22),
            Size = UDim2.new(1, -20, 0, 24), Text = "--", TextColor3 = color, Font = Enum.Font.GothamBlack,
            TextSize = 18, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left }, c)
        make("UITextSizeConstraint", { MaxTextSize = 18, MinTextSize = 9 }, v)
        return v
    end

    -- the che do (Bone / Katakuri)
    local modeCards = {}
    local function modeCard(parent, key, order, title, svi, sen)
        local c = make("Frame", { BackgroundColor3 = ROW, BorderSizePixel = 0, LayoutOrder = order }, parent)
        corner(c, 8)
        local cs = stroke(c, LINE, 1.2, 0.1)
        make("Frame", { Position = UDim2.fromOffset(0, 12), Size = UDim2.fromOffset(3, 24),
            BackgroundColor3 = RED, BorderSizePixel = 0 }, c)
        make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 10),
            Size = UDim2.new(1, -100, 0, 18), Text = title, TextColor3 = TXT, Font = Enum.Font.GothamBlack,
            TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, c)
        local sub = make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 29),
            Size = UDim2.new(1, -24, 0, 14), TextColor3 = SUB, Font = Enum.Font.Gotham,
            TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, c)
        bind(sub, svi, sen)
        local live = make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 48),
            Size = UDim2.new(1, -24, 0, 16), Text = "--", TextColor3 = REDHI, Font = Enum.Font.GothamBold,
            TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, c)
        local badge = make("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 11),
            Size = UDim2.fromOffset(74, 18), BackgroundColor3 = OFF, BorderSizePixel = 0 }, c)
        corner(badge, 5)
        local badgeTxt = make("TextLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
            Text = "", TextColor3 = SUB, Font = Enum.Font.GothamBold, TextSize = 10 }, badge)
        local btn = make("TextButton", { Position = UDim2.new(0, 10, 1, -40), Size = UDim2.new(1, -20, 0, 30),
            BackgroundColor3 = RED, Text = "", TextColor3 = WHITE, AutoButtonColor = false }, c)
        corner(btn, 7)
        local bstroke = stroke(btn, RED, 1, 1)
        local btxt = make("TextLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = "",
            TextColor3 = WHITE, Font = Enum.Font.GothamBlack, TextSize = 12 }, btn)
        local sc = make("UIScale", { Scale = 1 }, btn)
        btn.MouseEnter:Connect(function() tween(sc, 0.12, { Scale = 1.02 }) end)
        btn.MouseLeave:Connect(function() tween(sc, 0.12, { Scale = 1 }) end)
        btn.MouseButton1Down:Connect(function() tween(sc, 0.08, { Scale = 0.97 }) end)
        btn.MouseButton1Up:Connect(function() tween(sc, 0.1, { Scale = 1.02 }) end)
        btn.MouseButton1Click:Connect(function() setCfg(key, not CFG[key]) end)
        modeCards[key] = { btn = btn, btxt = btxt, bstroke = bstroke, badge = badge, badgeTxt = badgeTxt,
            stroke = cs, live = live }
        return c
    end

    local pillDotRef = nil
    farmBtnRefresh = function()
        for key, m in pairs(modeCards) do
            local on = CFG[key] and true or false
            m.btxt.Text = on and L("DỪNG FARM", "STOP FARM") or L("BẮT ĐẦU", "START")
            m.badgeTxt.Text = on and L("ĐANG CHẠY", "RUNNING") or L("NGHỈ", "IDLE")
            m.badgeTxt.TextColor3 = on and WHITE or SUB
            tween(m.btn, 0.2, { BackgroundColor3 = on and Color3.fromRGB(34, 34, 40) or RED })
            tween(m.bstroke, 0.2, { Transparency = on and 0.3 or 1 })
            tween(m.badge, 0.2, { BackgroundColor3 = on and RED or OFF })
            tween(m.stroke, 0.2, { Color = on and RED or LINE })
        end
    end

    local cakeFill, cakeCount, cakeHint

    -- ===== TRANG: TONG QUAN =====
    local pHome = newPage("Tổng quan", "Overview")
    header(pHome, "Chế độ farm", "Farm modes")
    local cardGrid = make("Frame", { Size = UDim2.new(1, 0, 0, 122), BackgroundTransparency = 1,
        LayoutOrder = nextOrder() }, pHome)
    make("UIGridLayout", { CellSize = UDim2.new(0.5, -4, 1, 0), CellPadding = UDim2.fromOffset(8, 0),
        SortOrder = Enum.SortOrder.LayoutOrder }, cardGrid)
    modeCard(cardGrid, "Bone", 1, "AUTO FARM BONE", "Haunted Castle - lấy Bone", "Haunted Castle - get Bones")
    modeCard(cardGrid, "Cake", 2, "AUTO FARM KATAKURI", "Cake Land - Cake Prince / Dough King", "Cake Land - Cake Prince / Dough King")
    farmBtnRefresh()

    header(pHome, "Thống kê phiên này", "Session stats")
    local grid = make("Frame", { Size = UDim2.new(1, 0, 0, 116), BackgroundTransparency = 1,
        LayoutOrder = nextOrder() }, pHome)
    make("UIGridLayout", { CellSize = UDim2.new(0.25, -6, 0, 54), CellPadding = UDim2.fromOffset(8, 8),
        SortOrder = Enum.SortOrder.LayoutOrder }, grid)
    local cBones = statCard(grid, "BONES", "BONES", AMBER)
    local cGain  = statCard(grid, "KIẾM ĐƯỢC", "GAINED", GREEN)
    local cRate  = statCard(grid, "BONES / GIỜ", "BONES / HR", REDHI)
    local cQuest = statCard(grid, "NV XONG", "QUESTS", TXT)
    local cKill  = statCard(grid, "QUÁI ĐÃ HẠ", "KILLS", REDHI)
    local cBoss  = statCard(grid, "BOSS ĐÃ HẠ", "BOSSES", AMBER)
    local cCake  = statCard(grid, "QUÁI CAKE", "CAKE MOBS", TXT)
    local cTime  = statCard(grid, "THỜI GIAN", "TIME", TXT)

    header(pHome, "Trạng thái", "Status")
    local stRow = rowFrame(pHome, 44)
    dashStatus = make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 0),
        Size = UDim2.new(1, -24, 1, 0), Text = L("Sẵn sàng", "Ready"), TextColor3 = TXT, Font = Enum.Font.GothamMedium,
        TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true }, stRow)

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
        cCake.Text = doneTxt .. "/" .. tostring(K.CAKE_NEED)
        cTime.Text = fmtTime(STAT.farmSecs + STAT.cakeSecs)

        modeCards.Bone.live.Text = string.format("Bones +%d  |  %s %d", STAT.bonesGain, L("NV xong", "Quests"), STAT.quests)
        modeCards.Cake.live.Text = string.format("%s %s/%d  |  Boss %d", L("Quái", "Mobs"), doneTxt, K.CAKE_NEED, STAT.bossKills)

        if cakeFill then
            tween(cakeFill, 0.4, { Size = UDim2.new(math.clamp(done / K.CAKE_NEED, 0, 1), 0, 1, 0) })
            cakeCount.Text = doneTxt .. " / " .. tostring(K.CAKE_NEED)
            if Cake.left == 0 then
                cakeHint.Text = L("Đủ quái - sẵn sàng gọi ", "Enough mobs - ready to summon ") .. tostring(CFG.CakeBoss)
            elseif Cake.left then
                cakeHint.Text = L("Còn ", "") .. tostring(Cake.left) .. L(" quái nữa để mở cổng", " mobs left to open the portal")
            else
                cakeHint.Text = L("Đang đếm theo quái script hạ (bấm 'Kiểm tra drip_mama' để lấy số thật)",
                    "Counting kills made by the script (press 'Check drip_mama' for the real number)")
            end
        end
    end

    -- ===== TRANG: BONE =====
    local pBone = newPage("Bone", "Bone")
    header(pBone, "Auto Farm Bone", "Auto Farm Bone")
    addToggle(pBone, "Auto Farm Bone", "Auto Farm Bone", "Haunted Castle - đánh quái lấy Bone", "Haunted Castle - kill mobs for Bones", "Bone")
    addToggle(pBone, "Auto Quest", "Auto Quest", "Nhận NV, hết NV tự nhận tiếp (vòng lặp vô tận)", "Take quest, auto re-take when done (endless loop)", "Quest")
    addToggle(pBone, "Auto Random Bone", "Auto Random Bone", "Tự đổi Bone lấy trái / đồ (khi đủ 50 Bone)", "Auto-roll Bones for fruit / items (at 50 Bones)", "RandomBone")
    header(pBone, "Thông tin", "Info")
    note(pBone, "Quái: Reborn Skeleton, Living Zombie, Demonic Soul, Posessed Mummy (Haunted Castle, Sea 3). Nếu đang ở xa đảo, script tự mua thuyền, lái tới và nhảy khỏi thuyền khi tới nơi.",
        "Mobs: Reborn Skeleton, Living Zombie, Demonic Soul, Posessed Mummy (Haunted Castle, Sea 3). If you're far away, the script buys a boat, sails there and jumps off on arrival.", 54)

    -- ===== TRANG: KATAKURI =====
    local pCake = newPage("Katakuri", "Katakuri")
    header(pCake, "Cake Prince / Dough King", "Cake Prince / Dough King")
    local prog = rowFrame(pCake, 72)
    local pt = make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 8),
        Size = UDim2.new(1, -120, 0, 18), TextColor3 = TXT, Font = Enum.Font.GothamBold, TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left }, prog)
    bind(pt, "Quái Cake Land đã hạ", "Cake Land mobs defeated")
    cakeCount = make("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, -12, 0, 8), Size = UDim2.fromOffset(100, 18), Text = "--", TextColor3 = REDHI,
        Font = Enum.Font.GothamBlack, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Right }, prog)
    local ptrack = make("Frame", { Position = UDim2.new(0, 12, 0, 34), Size = UDim2.new(1, -24, 0, 6),
        BackgroundColor3 = OFF, BorderSizePixel = 0 }, prog)
    corner(ptrack, 3)
    cakeFill = make("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = WHITE, BorderSizePixel = 0 }, ptrack)
    corner(cakeFill, 3)
    make("UIGradient", { Color = BARGRAD }, cakeFill)
    cakeHint = make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 48),
        Size = UDim2.new(1, -24, 0, 18), Text = "--", TextColor3 = SUB, Font = Enum.Font.Gotham,
        TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, prog)

    addToggle(pCake, "Auto Farm Katakuri", "Auto Farm Katakuri", "Farm 500 quái -> gọi boss -> bay tới đánh", "Farm 500 mobs -> summon boss -> fly in and fight", "Cake")
    addToggle(pCake, "Auto Quest Cake Land", "Auto Quest Cake Land", "Nhận NV theo level, hết NV tự nhận tiếp để farm nhanh hơn", "Level-based quest, auto re-take when done for faster farming", "Quest")
    addChoice(pCake, "Boss mục tiêu", "Target boss", "CakeBoss", { { "Cake Prince", "Cake Prince" }, { "Dough King", "Dough King" } })
    addToggle(pCake, "Lặp lại", "Repeat", "Hạ boss xong tự farm vòng mới (tắt = dừng lại)", "Start a new round after the boss dies (off = stop)", "CakeRepeat")
    header(pCake, "Công cụ", "Tools")
    addButton(pCake, "Kiểm tra drip_mama (còn bao nhiêu quái)", "Check drip_mama (mobs remaining)", function()
        task.spawn(function()
            local ready = cakeCheck()
            local txt = Cake.text and tostring(Cake.text) or L("Không đọc được - hãy đến gần drip_mama rồi thử lại", "Couldn't read it - get near drip_mama and retry")
            if #txt > 70 then txt = string.sub(txt, 1, 70) .. "..." end
            notify("drip_mama", txt, ready and "success" or "info", 6)
        end)
    end)
    addButton(pCake, "Bay tới drip_mama (Cake Land)", "Fly to drip_mama (Cake Land)", function() if travelCakeNow then travelCakeNow() end end)
    note(pCake, "Dough King cần Sweet Chalice trong túi đồ. Cake Prince thì KHÔNG được cầm Sweet Chalice (sẽ ra Dough King). Bật Katakuri sẽ tự tắt Bone và ngược lại. Boss tung skill thì nhân vật tự bay lên cao né.",
        "Dough King needs a Sweet Chalice in your inventory. Cake Prince must NOT be summoned while holding one (Dough King spawns instead). Starting Katakuri stops Bone and vice versa. When the boss casts skills you automatically fly up to dodge.", 66)

    -- ===== TRANG: CHIEN DAU =====
    local pCombat = newPage("Chiến đấu", "Combat")
    header(pCombat, "Auto Click", "Auto Click")
    addToggle(pCombat, "Auto Click (đánh nhanh)", "Auto Click (fast attack)", "Bật là đánh nhanh luôn, không cần bật farm", "On = fast attacks right away, no farm needed", "AutoClick")
    header(pCombat, "Vũ khí", "Weapon")
    addChoice(pCombat, "Vũ khí", "Weapon", "Weapon", { { "Melee", "Melee" }, { "Sword", "Sword" } })
    addToggle(pCombat, "Auto Haki", "Auto Haki", "Tự bật Buso Haki", "Auto-enable Buso Haki", "Haki")
    header(pCombat, "Đánh quái", "Attacking")
    addToggle(pCombat, "Fast Attack", "Fast Attack", "Đánh nhanh nhiều quái (Melee / Sword)", "Hit many mobs fast (Melee / Sword)", "Fast")
    addToggle(pCombat, "Bring Mob", "Bring Mob", "Kéo quái từ từ về chỗ mình để đánh gộp", "Slowly pull mobs to you to hit them together", "Bring")
    addToggle(pCombat, "Auto Skill (Z X C V)", "Auto Skill (Z X C V)", "Tự dùng chiêu khi đang farm", "Auto-use moves while farming", "AutoSkill")
    addSlider(pCombat, "Tốc độ đánh (lần/giây)", "Attack speed (hits/sec)", "AttackRate", 5, 120)
    addSlider(pCombat, "Tốc độ gom quái (1500 = tức thì)", "Bring speed (1500 = instant)", "BringSpeed", 100, 1500)
    addSlider(pCombat, "Phạm vi gom quái", "Bring range", "BringRange", 80, 600, " st")
    addSlider(pCombat, "Độ cao khi farm", "Farm height", "Hover", 8, 40, " st")

    -- ===== TRANG: DI CHUYEN =====
    local pMove = newPage("Di chuyển", "Travel")
    header(pMove, "Thuyền", "Boat")
    addToggle(pMove, "Lái thuyền", "Sail by boat", "Mua thuyền ở NPC gần nhất, lái tới đảo, tự nhảy khỏi thuyền", "Buy a boat at the nearest dealer, sail over, auto jump off", "Boat")
    addSlider(pMove, "Tốc độ thuyền", "Boat speed", "BoatSpeed", 100, 350)
    header(pMove, "Nhân vật", "Character")
    addSlider(pMove, "Tốc độ bay", "Fly speed", "TweenSpeed", 50, 350)
    addButton(pMove, "Lái thuyền tới Haunted Castle ngay", "Sail to Haunted Castle now", function() if travelBoatNow then travelBoatNow() end end)
    addButton(pMove, "Bay tới khu quái (Haunted Castle)", "Fly to the mob area (Haunted Castle)", function() if travelFlyNow then travelFlyNow() end end)
    addButton(pMove, "Đi tới Cake Land (drip_mama)", "Go to Cake Land (drip_mama)", function() if travelCakeNow then travelCakeNow() end end)
    addButton(pMove, "Nhảy khỏi thuyền ngay", "Jump off the boat now", function() leaveBoat() end)
    note(pMove, "Nếu bị giật ngược thì giảm tốc độ (thuyền ~300, người ~200). Phải tắt Auto Farm trước khi dùng các nút di chuyển.",
        "If you get rubber-banded, lower the speed (boat ~300, fly ~200). Turn Auto Farm off before using the travel buttons.", 40)

    -- ===== TRANG: AN TOAN =====
    local pSafe = newPage("An toàn", "Safety")
    header(pSafe, "Né skill", "Skill dodge")
    addToggle(pSafe, "Né skill boss", "Dodge boss skills", "Boss spam skill -> bay lên cao né, hết skill thì quay lại đánh", "Boss spams skills -> fly high to dodge, then return to fight", "Dodge")
    addToggle(pSafe, "Né cả quái thường", "Dodge normal mobs too", "Né cả skill dài của quái thường (có thể làm farm chậm)", "Also dodge long mob skills (may slow farming)", "DodgeMobs")
    addSlider(pSafe, "Độ cao né", "Dodge height", "DodgeHeight", 60, 300, " st")
    header(pSafe, "Bảo vệ nhân vật", "Character safety")
    addToggle(pSafe, "An toàn (máu thấp)", "Safety (low HP)", "Máu thấp -> bay lên cao hồi máu", "Low HP -> fly up and recover", "Safe")
    addSlider(pSafe, "Ngưỡng máu trú ẩn", "Retreat HP threshold", "SafeHP", 10, 70, "%")
    header(pSafe, "Treo máy", "AFK")
    addToggle(pSafe, "Auto Rejoin", "Auto Rejoin", "Bị kick / mất kết nối -> vào lại server", "Kicked / disconnected -> rejoin the server", "Rejoin")
    addToggle(pSafe, "Auto Start", "Auto Start", "Tự bật lại chế độ farm gần nhất khi script chạy xong", "Resume the last farm mode when the script loads", "AutoStart")
    addToggle(pSafe, "Tắt render 3D", "Disable 3D rendering", "Màn hình đen, tiết kiệm GPU khi treo", "Black screen, saves GPU while AFK", "NoRender")
    addToggle(pSafe, "Giảm lag", "Reduce lag", "Tắt hiệu ứng, đồ hoạ nhẹ", "Disable effects, lighter graphics", "Lag")
    addButton(pSafe, "Vào lại server ngay", "Rejoin server now", function()
        notify(L("Vào lại", "Rejoin"), L("Đang vào lại server...", "Rejoining..."), "info")
        pcall(function() TeleportService:Teleport(game.PlaceId, LP) end)
    end)
    note(pSafe, "Auto Rejoin chỉ vào lại server. Để script tự chạy lại, hãy đặt file này vào thư mục autoexec của executor rồi bật Auto Start.",
        "Auto Rejoin only rejoins the server. To relaunch the script automatically, put this file in your executor's autoexec folder and enable Auto Start.", 40)

    -- ===== TRANG: CAI DAT =====
    local pSet = newPage("Cài đặt", "Settings")
    header(pSet, "Giao diện", "Interface")
    addChoice(pSet, "Ngôn ngữ", "Language", "Lang", { { "vi", "Tiếng Việt" }, { "en", "English" } })
    addToggle(pSet, "HUD trạng thái", "Status HUD", "Hiện thanh trạng thái trên đầu màn hình", "Show the status bar at the top of the screen", "HUD")
    addToggle(pSet, "Thông báo", "Notifications", "Hiện thông báo trượt ở góc dưới bên phải", "Show sliding notifications at the bottom right", "Notify")
    addButton(pSet, "Thử thông báo", "Test notifications", function()
        local was = CFG.Notify
        CFG.Notify = true
        notify(L("Thông tin", "Info"), L("Đây là thông báo thử nghiệm", "This is a test notification"), "info", 3)
        task.delay(0.25, function() notify(L("Thành công", "Success"), L("Mọi thứ hoạt động tốt", "Everything works"), "success", 3) end)
        task.delay(0.5, function() notify(L("Cảnh báo", "Warning"), L("Ví dụ cảnh báo", "Example warning"), "warn", 3) end)
        task.delay(0.75, function() notify(L("Lỗi", "Error"), L("Ví dụ thông báo lỗi", "Example error"), "error", 3) end)
        task.delay(4, function() CFG.Notify = was end)
    end)
    header(pSet, "Tiện ích", "Utilities")
    addToggle(pSet, "Auto Stats", "Auto Stats", "Tự cộng điểm vào chỉ số đã chọn", "Auto-spend stat points on the chosen stat", "AutoStats")
    addChoice(pSet, "Chỉ số", "Stat", "StatPoint", { { "Melee", "Melee" }, { "Defense", "Defense" }, { "Sword", "Sword" },
        { "Gun", "Gun" }, { "Demon Fruit", "Fruit" } })
    header(pSet, "Dữ liệu", "Data")
    addButton(pSet, "Đặt lại thống kê", "Reset stats", function()
        STAT.kills, STAT.quests, STAT.rolls, STAT.bonesGain, STAT.farmSecs, STAT.milestone = 0, 0, 0, 0, 0, 0
        STAT.cakeKills, STAT.bossKills, STAT.cakeSecs, STAT.dodges = 0, 0, 0, 0
        notify(L("Thống kê", "Stats"), L("Đã đặt lại thống kê", "Stats reset"), "info")
    end)
    addButton(pSet, "Tắt script", "Stop script", function() if stopAll then stopAll() end end, true)
    note(pSet, "RightShift: ẩn / hiện menu. Anti AFK luôn bật. Cài đặt được lưu tự động (nếu executor hỗ trợ writefile).  KIÊN 94",
        "RightShift: hide / show the menu. Anti-AFK is always on. Settings save automatically (if your executor supports writefile).  KIÊN 94", 40)

    selectTab(1, true)

    -- ===== NUT BAT / TAT MENU: hinh vuong bo goc =====
    floatBtn = make("TextButton", { Name = "Float", Size = UDim2.fromOffset(54, 54),
        Position = UDim2.new(0, 16, 0.5, -27), BackgroundColor3 = Color3.fromRGB(14, 14, 16), Text = "",
        AutoButtonColor = false, ZIndex = 160 }, g)
    corner(floatBtn, 14)
    local fstroke = stroke(floatBtn, RED, 2, 0.1)
    local fscale = make("UIScale", { Scale = 0.4 }, floatBtn)
    tween(fscale, 0.5, { Scale = 1 }, Enum.EasingStyle.Back)
    make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 0, 28),
        Text = "K", TextColor3 = RED, Font = Enum.Font.GothamBlack, TextSize = 26 }, floatBtn)
    make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.new(0, 0, 1, -20), Size = UDim2.new(1, 0, 0, 14),
        Text = "KIÊN 94", TextColor3 = SUB, Font = Enum.Font.GothamBold, TextSize = 9 }, floatBtn)
    local floatDot = make("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 6),
        Size = UDim2.fromOffset(8, 8), BackgroundColor3 = OFF, BorderSizePixel = 0 }, floatBtn)
    corner(floatDot, 2)
    floatBtn.MouseEnter:Connect(function() tween(fscale, 0.15, { Scale = 1.08 }) end)
    floatBtn.MouseLeave:Connect(function() tween(fscale, 0.15, { Scale = 1 }) end)

    -- ===== NUT AUTO CLICK (noi): bat la fast attack ngay, khong can farm =====
    local acBtn = make("TextButton", { Name = "AutoClick", Size = UDim2.fromOffset(54, 54),
        Position = UDim2.new(0, 16, 0.5, 40), BackgroundColor3 = Color3.fromRGB(14, 14, 16), Text = "",
        AutoButtonColor = false, ClipsDescendants = true, ZIndex = 160 }, g)
    corner(acBtn, 14)
    local acStroke = stroke(acBtn, OFF, 2, 0.45)
    local acScale = make("UIScale", { Scale = 0.4 }, acBtn)
    tween(acScale, 0.5, { Scale = 1 }, Enum.EasingStyle.Back)
    local acRing = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(14, 14), BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false,
        ZIndex = 161 }, acBtn)
    make("UICorner", { CornerRadius = UDim.new(1, 0) }, acRing)
    local acRingStroke = stroke(acRing, REDHI, 2, 0.5)
    local acTop = make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 7),
        Size = UDim2.new(1, 0, 0, 12), Text = "AUTO", TextColor3 = SUB, Font = Enum.Font.GothamBold,
        TextSize = 10, ZIndex = 162 }, acBtn)
    local acMid = make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 18),
        Size = UDim2.new(1, 0, 0, 18), Text = "CLICK", TextColor3 = TXT, Font = Enum.Font.GothamBlack,
        TextSize = 14, ZIndex = 162 }, acBtn)
    local acState = make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.new(0, 0, 1, -17),
        Size = UDim2.new(1, 0, 0, 12), Text = "OFF", TextColor3 = SUB, Font = Enum.Font.GothamBold,
        TextSize = 10, ZIndex = 162 }, acBtn)
    acRefresh = function(anim)
        local on = CFG.AutoClick and true or false
        local d = anim and 0.2 or 0
        tween(acBtn, d, { BackgroundColor3 = on and Color3.fromRGB(70, 12, 20) or Color3.fromRGB(14, 14, 16) })
        tween(acStroke, d, { Color = on and RED or OFF })
        tween(acTop, d, { TextColor3 = on and REDHI or SUB })
        tween(acMid, d, { TextColor3 = on and WHITE or TXT })
        tween(acState, d, { TextColor3 = on and GREEN or SUB })
        acState.Text = on and "ON" or "OFF"
        acRing.Visible = on
    end
    acRefresh(false)
    acBtn.MouseEnter:Connect(function() tween(acScale, 0.15, { Scale = 1.08 }) end)
    acBtn.MouseLeave:Connect(function() tween(acScale, 0.15, { Scale = 1 }) end)

    local adrag, astart, apos, amoved = false, nil, nil, false
    acBtn.InputBegan:Connect(function(i)
        if isPress(i) then
            adrag = true; amoved = false
            astart = i.Position; apos = acBtn.Position
            tween(acScale, 0.08, { Scale = 0.94 })
        end
    end)
    keep(UIS.InputChanged:Connect(function(i)
        if adrag and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            local dx, dy = i.Position.X - astart.X, i.Position.Y - astart.Y
            if math.abs(dx) + math.abs(dy) > 8 then amoved = true end
            if amoved then
                acBtn.Position = UDim2.new(apos.X.Scale, apos.X.Offset + dx, apos.Y.Scale, apos.Y.Offset + dy)
            end
        end
    end))
    keep(UIS.InputEnded:Connect(function(i)
        if isPress(i) and adrag then
            adrag = false
            tween(acScale, 0.12, { Scale = 1 })
            if not amoved then setCfg("AutoClick", not CFG.AutoClick) end
        end
    end))

    menuOpen = false
    openMain = function()
        menuOpen = true
        main.Visible = true
        uiScale.Scale = baseScale * 0.8
        tween(uiScale, 0.4, { Scale = baseScale }, Enum.EasingStyle.Back)
        mainStroke.Thickness = 3.5
        tween(mainStroke, 0.5, { Thickness = 1.5 })
    end
    closeMain = function()
        menuOpen = false
        tween(uiScale, 0.18, { Scale = baseScale * 0.85 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
        task.delay(0.18, function()
            if not menuOpen and main and main.Parent then main.Visible = false end
        end)
    end
    local function toggleMenu() if menuOpen then closeMain() else openMain() end end
    btnMin.MouseButton1Click:Connect(function() closeMain() end)
    btnClose.MouseButton1Click:Connect(function() if stopAll then stopAll() end end)
    keep(UIS.InputBegan:Connect(function(i, gp)
        if not gp and i.KeyCode == Enum.KeyCode.RightShift then toggleMenu() end
    end))

    -- keo nut (chuot + cam ung); chi tinh la bam khi khong keo
    local fdrag, fstart, fpos, fmoved = false, nil, nil, false
    floatBtn.InputBegan:Connect(function(i)
        if isPress(i) then
            fdrag = true; fmoved = false
            fstart = i.Position; fpos = floatBtn.Position
            tween(fscale, 0.08, { Scale = 0.94 })
        end
    end)
    keep(UIS.InputChanged:Connect(function(i)
        if fdrag and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            local dx, dy = i.Position.X - fstart.X, i.Position.Y - fstart.Y
            if math.abs(dx) + math.abs(dy) > 8 then fmoved = true end
            if fmoved then
                floatBtn.Position = UDim2.new(fpos.X.Scale, fpos.X.Offset + dx, fpos.Y.Scale, fpos.Y.Offset + dy)
            end
        end
    end))
    keep(UIS.InputEnded:Connect(function(i)
        if isPress(i) and fdrag then
            fdrag = false
            tween(fscale, 0.12, { Scale = 1 })
            if not fmoved then toggleMenu() end
        end
    end))

    -- keo menu bang thanh tieu de
    local dragging, dragStart, startPos
    bar.InputBegan:Connect(function(i)
        if isPress(i) then dragging = true; dragStart = i.Position; startPos = main.Position end
    end)
    keep(UIS.InputChanged:Connect(function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            local dx, dy = i.Position.X - dragStart.X, i.Position.Y - dragStart.Y
            main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + dx, startPos.Y.Scale, startPos.Y.Offset + dy)
        end
    end))
    keep(UIS.InputEnded:Connect(function(i) if isPress(i) then dragging = false end end))

    -- ===== HIEU UNG LIEN TUC + HUD =====
    local fpsAcc, fpsN = 0, 0
    keep(RunService.RenderStepped:Connect(function(dt)
        local t = os.clock()
        fpsAcc += dt; fpsN += 1
        if fpsAcc >= 0.5 then FPS = fpsN / fpsAcc; fpsAcc = 0; fpsN = 0 end
        local pulse = 0.5 + 0.5 * math.sin(t * 2.4)
        if main.Visible then
            sweepGrad.Offset = Vector2.new(((t * 0.45) % 2) - 1, 0)
            mainStroke.Transparency = 0.15 + 0.3 * pulse
            mainGrad.Rotation = (t * 60) % 360
            titleGrad.Offset = Vector2.new(math.sin(t * 1.6) * 0.8, 0)
            glowA.Position = UDim2.fromScale(0.8 + 0.06 * math.sin(t * 0.5), 0.3 + 0.08 * math.cos(t * 0.37))
            glowB.Position = UDim2.fromScale(0.3 + 0.07 * math.cos(t * 0.43), 0.9 + 0.05 * math.sin(t * 0.6))
            for _, p in ipairs(embers) do
                p.y -= p.spd * dt
                if p.y < -0.05 then p.y = 1.05; p.x = math.random() end
                p.f.Position = UDim2.fromScale(p.x + 0.01 * math.sin(t + p.ph), p.y)
                p.f.BackgroundTransparency = 0.5 + 0.5 * math.clamp(math.abs(p.y - 0.5) * 2, 0, 1)
            end
        end
        fstroke.Transparency = 0.05 + 0.4 * pulse
        if CFG.AutoClick then
            local k = (t * 1.1) % 1
            local sz = 12 + 52 * k
            acRing.Size = UDim2.fromOffset(sz, sz)
            acRingStroke.Transparency = 0.15 + 0.85 * k
            acStroke.Transparency = 0.05 + 0.35 * pulse
        else
            acStroke.Transparency = 0.45
        end
        hudSweep.Offset = Vector2.new(((t * 0.6) % 2) - 1, 0)
        local on = CFG.Bone or CFG.Cake
        local col = on and RED or OFF
        if on then col = OFF:Lerp(REDHI, 0.35 + 0.65 * pulse) end
        hudDot.BackgroundColor3 = col
        floatDot.BackgroundColor3 = col
        hudStroke.Transparency = on and (0.1 + 0.3 * pulse) or 0.6
    end))

    local function hudTarget()
        if dodgeActive() then return L("NÉ SKILL!", "DODGING!") end
        if CFG.Cake then
            local boss = findCakeBoss()
            local bh = boss and boss:FindFirstChildOfClass("Humanoid")
            if bh then
                return string.format("%s HP %d%%", boss.Name, math.floor(bh.Health / math.max(bh.MaxHealth, 1) * 100 + 0.5))
            end
            local done, est = cakeDone()
            return string.format("%s %s%d/%d", L("Quái", "Mobs"), est and "~" or "", done, K.CAKE_NEED)
        elseif CFG.Bone then
            return string.format("Bones +%d", STAT.bonesGain)
        elseif CFG.AutoClick then
            return "AUTO CLICK"
        end
        return "Bones " .. tostring(STAT.bonesNow or "--")
    end

    task.spawn(function()
        while alive do
            task.wait(0.5)
            pcall(function()
                local mode = CFG.Bone and "BONE" or (CFG.Cake and "KATAKURI" or (CFG.AutoClick and "AUTO CLICK" or L("NGHỈ", "IDLE")))
                hudSub.Text = string.format("%s  |  %s  |  FPS %d  |  %s", mode, hudTarget(),
                    math.floor(FPS + 0.5), fmtTime(STAT.farmSecs + STAT.cakeSecs))
            end)
        end
    end)
end
buildUI()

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

-- ====== CAC VONG LAP NEN ======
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

-- fast attack (danh song song nhieu luot; Auto Click danh duoc ca khi khong farm)
task.spawn(function()
    while alive do
        if (CFG.Fast and (CFG.Bone or CFG.Cake)) or CFG.AutoClick then
            task.spawn(function() pcall(fastAttackOnce) end)
        end
        task.wait(1 / math.max(CFG.AttackRate, 1))
    end
end)

-- Auto Click: tu cam vu khi + bam danh khi KHONG farm (khi farm thi vong farm da tu danh)
task.spawn(function()
    while alive do
        task.wait(0.1)
        if CFG.AutoClick and not (CFG.Bone or CFG.Cake) then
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
        if CFG.AutoSkill and (CFG.Bone or CFG.Cake) and VIM then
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
    CFG.AutoClick = false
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
if CFG.AutoStart then
    task.delay(1.5, function()
        if alive then
            notify("Auto Start", L("Tự động bật farm sau 3 giây...", "Auto-starting farm in 3 seconds..."), "info", 3)
            task.wait(3)
            if alive then setCfg(CFG.LastMode == "Cake" and "Cake" or "Bone", true) end
        end
    end)
end
