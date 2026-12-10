--[[
    KIÊN HUB v10 - Auto Farm Vật Chất Kì Dị (Ectoplasm)
    v10: giao diện đơn giản (không ảnh, không âm thanh, không intro), menu hiện tức thì, tự bật Fix lag.
    v11: thêm Auto Chest (tab Farm): bay tới chest gần nhất, nhặt, đổi chest khác; chọn loại chest.
    v12: Auto Chest tự dừng khi nhặt được Key Râu Đen (Fist of Darkness) hoặc Chén Thánh (God's Chalice).
    v13: trả lại giao diện cũ (nền đỏ đen, bo góc, logo, nút gạt, thanh kéo). Vẫn không intro / không âm thanh -> menu hiện tức thì.
    v14: thêm tab Mastery (Auto Farm Mastery Trái Quỷ): đánh thường tới ngưỡng % máu rồi spam chiêu Trái Quỷ.
    Chạy bằng link:  loadstring(game:HttpGet("LINK_RAW_CUA_BAN"))()
    Phím tắt: RightShift = ẩn/hiện menu. Nút "K" bên trái màn hình cũng ẩn/hiện menu.
    Chưa test trong game. Tên NPC / remote có thể cần chỉnh khi game update.
]]

local __ok, __err = xpcall(function()

-------------------------------------------------- CẤU HÌNH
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
local lp = Players.LocalPlayer
do local t0 = tick() while not game:IsLoaded() and tick() - t0 < 10 do task.wait(0.1) end end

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
    -- bản Hiru không kiểm tra hàm nào, cứ gắn BodyPosition rồi kéo quái -> luôn cho gom
    Caps.canBring = true
end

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

-- thử lần lượt PlayerGui -> gethui -> CoreGui; nơi nào gắn được thì dùng
local function guiParents()
    return {
        function() return lp:FindFirstChildOfClass("PlayerGui") or lp:WaitForChild("PlayerGui", 5) end,
        function() return gethui and gethui() end,
        function() return game:GetService("CoreGui") end,
    }
end
local function newGui(name, order)
    local gui = mk("ScreenGui", {
        Name = name, IgnoreGuiInset = true, ResetOnSpawn = false,
        DisplayOrder = order or 10, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    })
    for _, get in ipairs(guiParents()) do
        local ok, p = pcall(get)
        if ok and p then
            local ok2 = pcall(function() gui.Parent = p end)
            if ok2 and gui.Parent == p then return gui end
        end
    end
    warn("[KienHub] không gắn được giao diện vào đâu cả")
    return gui
end

-------------------------------------------------- TRẠNG THÁI
local State = {farm = false, weapon = "Melee", attacking = false, token = 0, useBoat = true, boatFails = 0,
    chest = false, chestToken = 0, chestCount = 0, chestSkip = setmetatable({}, {__mode = "k"})}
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

-------------------------------------------------- HÀM HỖ TRỢ GAME
local function hrp() local c = lp.Character return c and c:FindFirstChild("HumanoidRootPart") end
local function hum() local c = lp.Character return c and c:FindFirstChildOfClass("Humanoid") end

dbg("bước 2: tìm Remotes/CommF_ (luồng riêng)")
local CommF = {InvokeServer = function() end}
task.spawn(function()
    local r = RS:WaitForChild("Remotes", 10)
    local c = r and r:WaitForChild("CommF_", 10)
    if c then CommF = c else warn("[KienHub] không thấy CommF_ (có thể sai game / chưa load xong)") end
end)

-- CÀI ĐẶT (chỉnh được trong menu)
local S = {
    flySpeed = FLY_SPEED, boatSpeed = BOAT_SPEED,
    fastAttack = true, attackRate = 0.036,
    skillsOn = false, skills = {Z = true, X = true, C = false, V = false, F = false}, skillDelay = 0.4,
    bring = true, bringCount = 6, bringRange = 350, hover = 6,
    haki = true, attackRange = 70, noclip = true, skillHold = 0.4, keyMode = "vim",
    fixLag = true,
    chestType = "Chest", chestSpeed = 250, chestDelay = 1.5, stopOnRare = true,
    mThreshold = 30, mFruit = true, mKeys = {Z = true, X = true, C = false, V = false, F = false},
    mHover = 15, mRange = 600, mWeapon = "Melee",
    mBring = true, mCount = 10, mGather = 500,
}

-- noclip nhân vật khi farm
RunService.Stepped:Connect(function()
    if (State.farm or State.chest or State.mastery) and S.noclip and lp.Character then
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
local function flyTo(cf, speed, alive)
    local r = hrp()
    if not r then return end
    holdOn()
    speed = speed or S.flySpeed
    local dest = cf.Position
    while (alive and alive() or (not alive and State.farm)) do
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
    -- chỉ lấy thuyền của mình ở GẦN (thuyền cũ bỏ ở xa thì không chạy tới)
    local r = hrp()
    local best, bd = nil, 600
    for _, b in ipairs(boats:GetChildren()) do
        local o = b:FindFirstChild("Owner")
        if r and o and (o.Value == lp or tostring(o.Value) == lp.Name) then
            local d = (b:GetPivot().Position - r.Position).Magnitude
            if d < bd then best, bd = b, d end
        end
    end
    return best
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
    do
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

    -- 1) thử mua ngay tại chỗ đang đứng (đang đứng cạnh NPC thì khỏi bay đi đâu)
    setStatus("Thử mua thuyền tại chỗ...")
    pcall(function() CommF:InvokeServer("BuyBoat", BOAT_LIST[1]) end)
    for _ = 1, 6 do
        task.wait(0.4)
        boat = myBoat()
        if boat then return boat end
    end
    if not State.farm then return end

    setStatus("Quét NPC bán thuyền...")
    local dealers = listBoatDealers()
    for i, dl in ipairs(dealers) do
        print(string.format("[KienHub] NPC bán thuyền #%d: %s @ %s (cách %d studs)", i, dl.name, fmt(dl.pos), math.floor(dl.dist)))
    end
    -- CHỈ dùng NPC gần nhất, không chạy sang NPC xa
    local dl = dealers[1]
    -- 2) chỗ NPC do người dùng tự lưu được ưu tiên
    local env = (getgenv and getgenv()) or _G
    if env.KienDealerPos and env.KienDealerPlace == game.PlaceId then
        local r = hrp()
        dl = {name = "NPC thuyền đã lưu", pos = env.KienDealerPos, dist = r and (env.KienDealerPos - r.Position).Magnitude or 0}
    end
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

-- M1 của MỌI trái (lấy từ Hiru Hub): tool Trái nào cũng có LeftClickRemote; bắn hướng chếch xuống rồi bắn false
local M1_DIR = Vector3.new(0.01, -500, 0.01)
local function fruitM1(tool)
    tool = tool or (lp.Character and lp.Character:FindFirstChildOfClass("Tool"))
    if not (tool and tool.ToolTip == "Blox Fruit") then return false end
    local rem = tool:FindFirstChild("LeftClickRemote")
    if not rem then return false end
    pcall(function()
        rem:FireServer(M1_DIR, 1, true)
        rem:FireServer(false)
    end)
    return true
end
-- bật Auto Farm mà đang cầm Trái (không dùng chiêu) thì tự đánh M1 mỗi Heartbeat như Hiru Hub (mọi loại Trái)
task.spawn(function()
    while true do
        if State.farm and State.attacking and not S.skillsOn then
            pcall(fruitM1)
            RunService.Heartbeat:Wait()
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

-- GOM QUÁI kiểu Hiru Hub (BringEnemy): sethiddenproperty SimulationRadius = math.huge, rồi mỗi quái trong 3000 studs
-- gắn BodyPosition (MaxForce 1e9, P 30000, D 1000) kéo về điểm gom + tắt va chạm HumanoidRootPart.
-- Không phụ thuộc network ownership, không tự thả quái giữa chừng. Va chạm cũ lưu ở attribute KienCC để unbring() trả lại.
State.noBring = {}
local function bringMobs(live, G)
    pcall(function()
        if sethiddenproperty then sethiddenproperty(lp, "SimulationRadius", math.huge) end
    end)
    table.sort(live, function(a, b)
        return (a.HumanoidRootPart.Position - G).Magnitude < (b.HumanoidRootPart.Position - G).Magnitude
    end)
    local n = math.min(S.bringCount, #live)
    local owned = 0
    for i, m in ipairs(live) do
        local mr = m:FindFirstChild("HumanoidRootPart")
        local mh = m:FindFirstChildOfClass("Humanoid")
        if mr and mh and mh.Health > 0 then
            local bp = mr:FindFirstChild("KienBP")
            if i <= n and (mr.Position - G).Magnitude <= S.bringRange then
                pcall(function()
                    if not bp then
                        bp = Instance.new("BodyPosition")
                        bp.Name = "KienBP"
                        bp.Position = G
                        bp.Parent = mr
                    end
                    bp.MaxForce = Vector3.new(1e9, 1e9, 1e9)
                    bp.P, bp.D = 30000, 1000
                    bp.Position = G
                    if mr:GetAttribute("KienCC") == nil then mr:SetAttribute("KienCC", mr.CanCollide) end
                    mr.CanCollide = false
                end)
                owned += 1
            elseif bp then
                unbring(m)
            end
        end
    end
    return owned
end

-- Server chỉ cho client kéo quái mà mình đang giữ quyền vật lý (thường là quái ở sát mình).
-- Solara không ép được quyền này, nên phải bay tới từng con, đánh 1 nhịp cho nó đuổi theo, rồi mới kéo về.
State.claimed = setmetatable({}, {__mode = "k"})
local function claimMobs(list, G, alive, hit, apply)
    local done = {}
    for _, m in ipairs(list) do
        if not alive() then return end
        local mr = m:FindFirstChild("HumanoidRootPart")
        local mh = m:FindFirstChildOfClass("Humanoid")
        if mr and mh and mh.Health > 0 and (mr.Position - G).Magnitude > 15
            and tick() - (State.claimed[m] or 0) > 8 then
            State.claimed[m] = tick()
            setStatus("Đi kéo quái: " .. m.Name)
            flyTo(CFrame.new(mr.Position + Vector3.new(0, S.hover, 0)), math.max(S.flySpeed, 250), alive)
            local t0 = tick()
            while alive() and tick() - t0 < 0.45 and mr.Parent and mh.Health > 0 do
                local r = hrp()
                if not r then return end
                r.CFrame = CFrame.new(mr.Position + Vector3.new(0, S.hover, 0))
                r.AssemblyLinearVelocity = Vector3.zero
                hit(m)
                task.wait(0.1)
            end
            done[#done + 1] = m
        end
        for _, c in ipairs(done) do
            if c.Parent then apply(c, G) end
        end
    end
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
    if S.bring and #mobs > 1 then
        local near = {}
        for _, m in ipairs(mobs) do
            if m.Parent and (m.HumanoidRootPart.Position - G).Magnitude <= S.bringRange then near[#near + 1] = m end
        end
        table.sort(near, function(a, b)
            return (a.HumanoidRootPart.Position - G).Magnitude < (b.HumanoidRootPart.Position - G).Magnitude
        end)
        for i = #near, S.bringCount + 1, -1 do near[i] = nil end
        equipWeapon()
        claimMobs(near, G, function() return State.farm end, function() equipWeapon() end,
            function(m) bringMobs({m}, G) end)
        if not State.farm then return end
    end
    local t0 = tick()
    local hp0 = leadHum.Health
    local checked = false
    local wantGather = S.bring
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
            bringMobs(live, G)
            local there = 0 -- đếm quái THẬT SỰ đã về điểm gom
            for _, m in ipairs(live) do
                local mr = m:FindFirstChild("HumanoidRootPart")
                if mr and (mr.Position - G).Magnitude <= 15 then there += 1 end
            end
            setStatus(string.format("Đã gom %d/%d quái | %d trong tầm đánh", there, math.min(S.bringCount, #live), inR))
            if not gatherT0 then
                gatherT0, gatherHp = tick(), {}
                for _, m in ipairs(live) do
                    local mh = m:FindFirstChildOfClass("Humanoid")
                    local mr = m:FindFirstChild("HumanoidRootPart")
                    if mh and mr and m ~= lead and mr:FindFirstChild("KienBP") then gatherHp[m] = mh.Health end
                end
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

-------------------------------------------------- AUTO FARM MASTERY (Trái Quỷ)
-- 1) chọn con quái gần nhất làm "quái dẫn"; gom mọi quái CÙNG TÊN quanh nó về đúng chỗ quái dẫn (BodyPosition, kiểu Hiru Hub)
-- 2) đứng trên quái dẫn, đánh thường cả cụm (hoặc M1 Trái); quái nào bị đánh 3.5s mà không mất máu = quái ảo -> bỏ ra
-- 3) quái thấp máu nhất <= ngưỡng % -> cầm Trái Quỷ (kiểm tra thật sự đã cầm), khoá camera + chuột vào cụm và spam chiêu
State.mastery, State.mToken = false, 0
State.mCluster, State.mFallbackUntil, State.mNotifyAt = {}, 0, 0
local Mastery = {}
do
    local KEYS = {"Z", "X", "C", "V", "F"}
    local FRUIT_MAX = 8  -- giây: spam chiêu mà cả cụm không mất máu -> đánh thường 6s rồi thử lại
    local HYST = 10      -- đã vào chế độ chiêu thì ở lại cho tới khi máu quái thấp nhất vượt ngưỡng + 10%

    local function charTool()
        local c = lp.Character
        return c and c:FindFirstChildOfClass("Tool")
    end

    -- cầm đúng loại tool, chờ tới khi thật sự nằm trên tay mới trả về true (thử lại tối đa 4 lần)
    local function ensureTool(tip)
        for _ = 1, 4 do
            local c, h = lp.Character, hum()
            if not (c and h) or h.Health <= 0 then return false end
            local cur = c:FindFirstChildOfClass("Tool")
            if cur and cur.ToolTip == tip then return true end
            local found
            local bp = lp:FindFirstChildOfClass("Backpack")
            if bp then
                for _, t in ipairs(bp:GetChildren()) do
                    if t:IsA("Tool") and t.ToolTip == tip then found = t break end
                end
            end
            if not found then return false end
            pcall(function() h:EquipTool(found) end)
            local t0 = tick()
            while tick() - t0 < 0.4 do
                local now = c:FindFirstChildOfClass("Tool")
                if now and now.ToolTip == tip then return true end
                task.wait(0.05)
            end
        end
        return false
    end

    local function anyKey()
        for _, k in ipairs(KEYS) do
            if S.mKeys[k] then return true end
        end
        return false
    end

    local function simRadius()
        pcall(function() sethiddenproperty(lp, "SimulationRadius", math.huge) end)
        pcall(function() lp.MaximumSimulationRadius = math.huge end)
        if setsimulationradius then pcall(setsimulationradius, math.huge, math.huge) end
    end

    -- quái thật: còn sống, đã load (không nằm ở gốc toạ độ), không nằm trong danh sách quái ảo
    local function mobOk(e)
        local h = e:FindFirstChildOfClass("Humanoid")
        local er = e:FindFirstChild("HumanoidRootPart")
        if not (h and er and h.Health > 0 and h.MaxHealth > 0) then return false end
        if isGhost(e) then return false end
        return Vector3.new(er.Position.X, 0, er.Position.Z).Magnitude > 50
    end

    local function pick()
        local r = hrp()
        local folder = workspace:FindFirstChild("Enemies")
        if not (r and folder) then return nil end
        local best, bd = nil, math.huge
        for _, e in ipairs(folder:GetChildren()) do
            if mobOk(e) then
                local d = (e.HumanoidRootPart.Position - r.Position).Magnitude
                if d <= S.mRange and d < bd then best, bd = e, d end
            end
        end
        return best
    end

    -- quái cùng tên trong tầm gom quanh quái dẫn, gần quái dẫn nhất đứng đầu
    local function scan(name, center, limit)
        local folder = workspace:FindFirstChild("Enemies")
        local list = {}
        if not folder then return list end
        for _, e in ipairs(folder:GetChildren()) do
            if e.Name == name and mobOk(e) then
                local d = (e.HumanoidRootPart.Position - center).Magnitude
                if d <= S.mGather then list[#list + 1] = {e = e, d = d} end
            end
        end
        table.sort(list, function(x, y) return x.d < y.d end)
        local out = {}
        for i = 1, math.min(limit, #list) do out[i] = list[i].e end
        return out
    end

    -- GOM QUÁI kiểu Hiru Hub: BodyPosition (MaxForce 1e9, P 30000, D 1000) kéo quái về vị trí quái dẫn, tắt va chạm phần gốc.
    -- Lưu va chạm cũ vào attribute KienCC để unbring()/clearBring() trả lại khi thả quái.
    local function bringOne(m, pos)
        local mr = m:FindFirstChild("HumanoidRootPart")
        if not mr or tick() < (State.noBring[m] or 0) then return end
        local bp = mr:FindFirstChild("KienBP")
        if not bp then
            bp = Instance.new("BodyPosition")
            bp.Name = "KienBP"
            bp.MaxForce = Vector3.new(1e9, 1e9, 1e9)
            bp.P, bp.D = 30000, 1000
            bp.Position = pos
            bp.Parent = mr
        end
        bp.MaxForce = Vector3.new(1e9, 1e9, 1e9)
        bp.P, bp.D = 30000, 1000
        bp.Position = pos
        if mr:GetAttribute("KienCC") == nil then mr:SetAttribute("KienCC", mr.CanCollide) end
        mr.CanCollide = false
    end

    -- đánh thường cả cụm: Trái -> M1 Trái (LeftClickRemote); Võ / Kiếm -> click + Fast Attack
    local function strike(list)
        local tool = charTool()
        if not tool then return end
        if tool.ToolTip == "Blox Fruit" then
            if not fruitM1(tool) then pcall(function() tool:Activate() end) end
            return
        end
        pcall(function() tool:Activate() end)
        if S.fastAttack and RegisterAttack and RegisterHit then
            local parts = {}
            for _, m in ipairs(list) do
                local part = m:FindFirstChild("Head") or m.PrimaryPart or m:FindFirstChild("HumanoidRootPart")
                if part then parts[#parts + 1] = {m, part} end
            end
            if #parts > 0 then
                pcall(function() RegisterAttack:FireServer(S.attackRate) end)
                pcall(function() RegisterHit:FireServer(parts[1][2], parts, {}) end)
                task.spawn(sendValidator, parts)
            end
        end
    end

    local function fight(target, token)
        local function alive() return State.mastery and State.mToken == token end
        local tr = target:FindFirstChild("HumanoidRootPart")
        local r = hrp()
        if not (tr and r) then return end
        local name = target.Name
        local gatherOn = (S.mBring and Caps.canBring) and true or false

        State.mGatherOn = gatherOn
        State.mAnchor = tr.Position
        State.mHoverNow = S.mHover
        State.mTarget, State.mLeadMob = tr, target
        State.mCluster = {}
        State.mFollow, State.mAim = false, false
        holdOn()

        local top = tr.Position + Vector3.new(0, S.mHover, 0)
        if (r.Position - top).Magnitude > 40 then
            setStatus("Mastery: bay tới bãi quái...")
            flyTo(CFrame.new(top), S.flySpeed, alive)
        end
        if not alive() or not mobOk(target) then return end
        if gatherOn then
            ensureTool(S.mWeapon)
            local lastTap = 0
            claimMobs(scan(name, tr.Position, S.mCount), tr.Position, alive, function(m)
                if tick() - lastTap > 0.3 then lastTap = tick() strike({m}) end
            end, bringOne)
            if not alive() or not mobOk(target) then clearBring() return end
        end
        State.mFollow = true

        local cluster, track = {}, {}
        local lastScan, lastSim, nextHit = 0, 0, 0
        local inFruit, noFruit = false, 0
        local lastDrop, lastSum, lastAnyDrop = tick(), math.huge, tick()

        while alive() do
            if not hrp() then break end
            local now = tick()
            if now - lastSim > 0.25 then lastSim = now simRadius() end

            -- quét lại / bổ sung quái cùng tên quanh quái dẫn
            if #cluster == 0 or now - lastScan > 0.8 then
                lastScan = now
                local fresh
                if gatherOn then
                    local center = (State.mTarget and State.mTarget.Parent) and State.mTarget.Position or State.mAnchor
                    fresh = scan(name, center, S.mCount)
                else
                    fresh = mobOk(target) and {target} or {}
                end
                if #fresh == 0 then break end
                local lead, keep = State.mLeadMob, false
                for _, m in ipairs(fresh) do
                    if m == lead then keep = true break end
                end
                if not keep then
                    lead = fresh[1]
                    State.mLeadMob = lead
                    unbring(lead) -- quái dẫn không bị kéo
                end
                cluster = fresh
                State.mCluster = fresh
                State.mTarget = lead:FindFirstChild("HumanoidRootPart")
            end

            -- thống kê cụm: quái còn sống, % máu thấp nhất, tổng máu; theo dõi quái nào đang mất máu
            local list, minPct, sumHp = {}, 100, 0
            for _, m in ipairs(cluster) do
                local mh = m:FindFirstChildOfClass("Humanoid")
                if mh and mh.Health > 0 and m:IsDescendantOf(workspace) and not isGhost(m) then
                    list[#list + 1] = m
                    minPct = math.min(minPct, mh.Health / math.max(mh.MaxHealth, 1) * 100)
                    sumHp += mh.Health
                    local tk = track[m]
                    if not tk then
                        track[m] = {hp = mh.Health, t = now}
                    elseif mh.Health < tk.hp - 0.5 then
                        tk.hp, tk.t = mh.Health, now
                        lastAnyDrop = now
                    elseif mh.Health > tk.hp then
                        tk.hp = mh.Health
                    end
                end
            end

            if #list == 0 then
                break -- chết hết -> vào lượt mới để đi kéo đám quái mới
            else
                if inFruit then
                    if minPct > S.mThreshold + HYST then inFruit = false end
                elseif minPct <= S.mThreshold then
                    inFruit = true
                end
                local canFruit = S.mFruit and anyKey() and now >= State.mFallbackUntil

                if inFruit and canFruit then
                    ---------------- CHẾ ĐỘ CHIÊU TRÁI QUỶ ----------------
                    State.mHoverNow = S.mHover
                    if ensureTool("Blox Fruit") then
                        noFruit = 0
                        State.mAim = true
                        for _, m in ipairs(list) do
                            local tk = track[m]
                            if tk then tk.t = now end -- đang xài chiêu: không tính quái ảo
                        end
                        if sumHp < lastSum - 0.5 then lastDrop = now end
                        lastSum = sumHp
                        if now - lastDrop > FRUIT_MAX then
                            State.mFallbackUntil = now + 6 -- chiêu không gây sát thương: đánh thường 6s rồi thử lại
                            lastDrop = now
                        end
                        setStatus(string.format("Mastery: spam chiêu Trái | %d quái (thấp nhất %d%% máu)", #list, math.floor(minPct)))
                        aimCenter()
                        for _, key in ipairs(KEYS) do
                            if not alive() or not hrp() then break end
                            local anyAlive = false
                            for _, m in ipairs(list) do
                                local mh = m:FindFirstChildOfClass("Humanoid")
                                if mh and mh.Health > 0 then anyAlive = true break end
                            end
                            if not anyAlive then break end
                            if S.mKeys[key] then
                                local tool = charTool()
                                if not (tool and tool.ToolTip == "Blox Fruit") and not ensureTool("Blox Fruit") then break end
                                aimCenter()
                                pressKey(key)
                                task.wait(S.skillDelay)
                            end
                        end
                    else
                        noFruit += 1
                        if noFruit >= 3 then
                            noFruit = 0
                            State.mFallbackUntil = now + 5
                            if now > State.mNotifyAt then
                                State.mNotifyAt = now + 20
                                notify("Mastery: không cầm được Trái Quỷ (kiểm tra có Trái trong túi đồ không) - đánh thường tạm")
                            end
                        end
                    end
                else
                    ---------------- CHẾ ĐỘ ĐÁNH THƯỜNG ----------------
                    State.mAim = false
                    lastDrop, lastSum = now, sumHp
                    -- Trái M1 đánh xa được; Võ / Kiếm cần Fast Attack, không có thì hạ độ cao xuống cho với tới
                    local fast = S.mWeapon == "Blox Fruit" or (S.fastAttack and RegisterAttack and RegisterHit)
                    State.mHoverNow = fast and S.mHover or math.min(S.mHover, 6)
                    ensureTool(S.mWeapon)
                    if now >= nextHit then
                        -- gần tới ngưỡng thì đánh chậm lại để không lỡ tay giết luôn quái
                        local slow = S.mFruit and minPct <= S.mThreshold + 15
                        strike(list)
                        nextHit = now + (slow and 0.3 or math.max(S.attackRate, 0.03))
                    end
                    setStatus(string.format("Mastery: gom %d quái | đánh thường (thấp nhất %d%% máu, ngưỡng %d%%)",
                        #list, math.floor(minPct), S.mThreshold))
                    -- quái ảo: bị đánh mà không mất máu trong khi con khác vẫn mất máu -> bỏ ra, gom con khác
                    for _, m in ipairs(list) do
                        local tk = track[m]
                        if tk and now - tk.t > 3.5 and (#list == 1 or now - lastAnyDrop < 3.5) then
                            if gatherOn and m ~= State.mLeadMob then
                                unbring(m) -- kéo hụt: thả ra, lát thử lại (không đưa vào danh sách đen)
                                State.noBring[m], State.claimed[m] = now + 5, nil
                            else
                                markGhost(m, 60)
                            end
                            track[m] = nil
                            setStatus("Mastery: quái ảo (không mất máu) - đã bỏ ra, gom con khác")
                        end
                    end
                    if #list > 1 and now - lastAnyDrop > 6 then
                        setStatus("Mastery: đòn thường không gây sát thương - kiểm tra vũ khí / Fast Attack")
                    end
                end
            end
            RunService.Heartbeat:Wait()
        end

        State.mAim, State.mFollow, State.mTarget, State.mAnchor, State.mLeadMob = false, false, nil, nil, nil
        State.mCluster = {}
        clearBring() -- thả quái còn sót, trả lại va chạm
        task.wait(0.1)
    end

    function Mastery.run(token)
        resetCamera()
        State.mFallbackUntil, State.mNotifyAt = 0, 0
        State.mCluster = {}
        pcall(function()
            if S.haki and lp.Character and not lp.Character:FindFirstChild("HasBuso") then
                CommF:InvokeServer("Buso")
            end
        end)
        -- mỗi khung hình: kéo quái về chỗ quái dẫn (kiểu Hiru) + đứng ngay trên quái dẫn (kể cả lúc đang bấm chiêu)
        local follow = RunService.Heartbeat:Connect(function()
            if not (State.mastery and State.mFollow) then return end
            local rr = hrp()
            if not rr then return end
            local lead = State.mTarget
            if lead and lead.Parent then State.mAnchor = lead.Position end
            local a = State.mAnchor
            if not a then return end
            if State.mGatherOn then
                if sethiddenproperty then pcall(sethiddenproperty, lp, "SimulationRadius", math.huge) end
                for _, m in ipairs(State.mCluster) do
                    if m ~= State.mLeadMob and m.Parent and not isGhost(m) then bringOne(m, a) end
                end
            end
            local p = a + Vector3.new(0, State.mHoverNow or S.mHover, 0)
            rr.CFrame = CFrame.lookAt(p, Vector3.new(a.X + 0.01, p.Y, a.Z))
            rr.AssemblyLinearVelocity = Vector3.zero
        end)
        while State.mastery and State.mToken == token do
            local ok, err = pcall(function()
                if not hrp() then task.wait(1) return end
                local mob = pick()
                if not mob then
                    State.mAim = false
                    setStatus(string.format("Mastery: không có quái trong %d studs - đứng gần bãi quái rồi bật lại", S.mRange))
                    task.wait(1)
                    return
                end
                fight(mob, token)
            end)
            if not ok then warn("[KienHub]", err) task.wait(1) end
            task.wait(0.05)
        end
        follow:Disconnect()
        if not State.mastery then
            State.mAim, State.mFollow, State.mTarget, State.mAnchor, State.mLeadMob = false, false, nil, nil, nil
            State.mCluster = {}
            clearBring()
            holdOff()
            resetCamera()
            setStatus("Đang tắt")
        end
    end
end

-- camera khoá vào quái dẫn (chỉ trong lúc spam chiêu, để chiêu bay đúng hướng cụm quái)
pcall(function() RunService:UnbindFromRenderStep("KienMasteryAim") end)
RunService:BindToRenderStep("KienMasteryAim", Enum.RenderPriority.Camera.Value + 2, function()
    local a = State.mAnchor
    if State.mastery and State.mAim and a then
        local cam = workspace.CurrentCamera
        if cam then
            local from = cam.CFrame.Position
            local dir = a - from
            if dir.Magnitude > 0.5 then
                local up = math.abs(dir.Unit.Y) > 0.98 and Vector3.new(0, 0, 1) or Vector3.new(0, 1, 0)
                cam.CFrame = CFrame.lookAt(from, a, up)
            end
        end
    end
end)

-------------------------------------------------- AUTO CHEST
-- Chest trong Blox Fruits: "Chest1" bạc, "Chest2" vàng, "Chest3" kim cương; nhặt bằng cách chạm vào.
-- Tìm theo tag "_ChestTagged" trước, không có thì quét theo tên trong Workspace (+ Workspace.ChestModels).
local CollectionService = game:GetService("CollectionService")

local function chestMatches(name)
    if S.chestType == "Chest" then return name:match("^Chest%d*$") ~= nil end
    return name == S.chestType
end
local function chestPart(d)
    if d:IsA("BasePart") then return d end
    if d:IsA("Model") then return d.PrimaryPart or d:FindFirstChildWhichIsA("BasePart", true) end
end
local function chestAvail(d)
    if not d.Parent then return false end
    if d:GetAttribute("IsDisabled") then return false end
    local skip = State.chestSkip[d]
    if skip and tick() < skip then return false end
    return true
end
local function listChests()
    local out, seen = {}, {}
    local function add(d)
        if seen[d] or not chestMatches(d.Name) then return end
        seen[d] = true
        local p = chestPart(d)
        if p and chestAvail(d) then out[#out + 1] = {obj = d, part = p} end
    end
    local ok, tagged = pcall(function() return CollectionService:GetTagged("_ChestTagged") end)
    if ok and tagged then
        for _, d in ipairs(tagged) do add(d) end
    end
    if #out == 0 then
        for _, d in ipairs(workspace:GetChildren()) do add(d) end
        local cm = workspace:FindFirstChild("ChestModels")
        if cm then
            for _, d in ipairs(cm:GetDescendants()) do add(d) end
        end
    end
    return out
end

-- vật phẩm hiếm: nhặt được là tự dừng Auto Chest (nhận biết qua Tool xuất hiện trong Backpack / tay nhân vật)
local RARE_ITEMS = {
    {key = "fist of darkness", label = "Key Râu Đen (Fist of Darkness)"},
    {key = "chalice", label = "Chén Thánh (God's Chalice)"},
}
local function scanRare()
    local found = {}
    for _, holder in ipairs({lp.Character, lp:FindFirstChild("Backpack")}) do
        if holder then
            for _, t in ipairs(holder:GetChildren()) do
                if t:IsA("Tool") then
                    local n = t.Name:lower()
                    for _, it in ipairs(RARE_ITEMS) do
                        if n:find(it.key, 1, true) then found[it.key] = it.label end
                    end
                end
            end
        end
    end
    return found
end
-- trả về tên món hiếm MỚI có thêm so với lúc bắt đầu (món đã có sẵn từ trước thì bỏ qua)
local function newRare()
    for k, label in pairs(scanRare()) do
        if not State.rareHad[k] then return label end
    end
end
State.rareHad = {}
local function chestStopFor(label)
    State.chestDone = true
    State.chest = false
    holdOff()
    setStatus("Đã nhặt được " .. label .. " - dừng Auto Chest")
    notify("Đã nhặt được " .. label .. "! Auto Chest đã dừng.")
    dbg("Auto chest: nhặt được " .. label .. " -> dừng")
    if State.onChestStop then pcall(State.onChestStop) end
end

local function chestStep(token)
    local function alive() return State.chest and State.chestToken == token end
    local r = hrp()
    if not r then task.wait(1) return end

    local list = listChests()
    if #list == 0 then
        holdOff()
        setStatus(string.format("Auto chest: chưa có chest để nhặt (đã nhặt %d) - đợi chest hồi...", State.chestCount))
        task.wait(2)
        return
    end

    -- chest gần nhất
    local best, bd
    for _, c in ipairs(list) do
        local d = (c.part.Position - r.Position).Magnitude
        if not bd or d < bd then best, bd = c, d end
    end
    setStatus(string.format("Auto chest: bay tới %s (%d studs) | đã nhặt %d", best.obj.Name, math.floor(bd), State.chestCount))
    holdOn()
    flyTo(CFrame.new(best.part.Position + Vector3.new(0, 2, 0)), S.chestSpeed, alive)
    if not alive() then return end

    -- đứng vào chest để chạm, chờ tối đa 2 giây xem chest đã nhặt chưa
    local r2 = hrp()
    if not r2 then return end
    r2.CFrame = CFrame.new(best.part.Position)
    r2.AssemblyLinearVelocity = Vector3.zero
    local t0, tries, got = tick(), 0, false
    while alive() and tick() - t0 < 2 do
        if not best.obj.Parent or not best.part.Parent or best.obj:GetAttribute("IsDisabled") then got = true break end
        if tries < 3 and firetouchinterest then
            tries += 1
            pcall(function()
                firetouchinterest(r2, best.part, 0)
                firetouchinterest(r2, best.part, 1)
            end)
        end
        task.wait(0.25)
    end
    if not alive() then return end

    State.chestSkip[best.obj] = tick() + 100 -- tránh quay lại đúng chest vừa xử lý
    if got then
        State.chestCount += 1
        setStatus(string.format("Auto chest: đã nhặt %d (nghỉ %.1fs)", State.chestCount, S.chestDelay))
        task.wait(S.chestDelay) -- nghỉ giữa các chest cho đỡ bị game để ý
    else
        setStatus("Auto chest: không nhặt được chest này, bỏ qua, đi chest khác")
    end
end

local function chestLoop(token)
    State.chestDone = false
    State.rareHad = scanRare()
    for _, label in pairs(State.rareHad) do
        dbg("Auto chest: bạn đang có sẵn " .. label .. " nên món này sẽ không làm dừng")
    end
    dbg("Auto chest: bắt đầu, thấy " .. #listChests() .. " chest")
    -- luồng canh vật phẩm hiếm (kiểm tra mỗi 0.5s, kể cả lúc đang bay)
    task.spawn(function()
        while State.chest and State.chestToken == token do
            if S.stopOnRare then
                local label = newRare()
                if label then chestStopFor(label) return end
            end
            task.wait(0.5)
        end
    end)
    while State.chest and State.chestToken == token do
        local ok, err = pcall(chestStep, token)
        if not ok then warn("[KienHub] chest:", err) task.wait(1) end
        task.wait(0.05)
    end
    if not State.farm and not State.chest then
        holdOff()
        if not State.chestDone then setStatus("Đang tắt") end
    end
end

-------------------------------------------------- FIX LAG
local Lighting = game:GetService("Lighting")
local Lag = {on = false, effects = {}}

-- giảm tải cho 1 object: tắt hiệu ứng, bỏ bóng đổ, vật liệu về SmoothPlastic (không đụng tới nhân vật / quái)
local function lagItem(d)
    if d:IsA("ParticleEmitter") then
        d.Enabled = false
        d.Transparency = NumberSequence.new(1)
    elseif d:IsA("Trail") or d:IsA("Beam") or d:IsA("Smoke") or d:IsA("Fire") or d:IsA("Sparkles") then
        d.Enabled = false
    elseif d:IsA("Explosion") then
        d.BlastPressure = 1
        d.BlastRadius = 1
        d.Visible = false
    elseif d:IsA("BasePart") and not d:IsA("Terrain") then
        d.CastShadow = false
        local m = d:FindFirstAncestorOfClass("Model")
        if not (m and m:FindFirstChildOfClass("Humanoid")) then
            d.Material = Enum.Material.SmoothPlastic
            d.Reflectance = 0
        end
    end
end

local function setFixLag(on)
    on = on and true or false
    if on == Lag.on then return end
    Lag.on = on
    if on then
        pcall(function()
            Lag.quality = settings().Rendering.QualityLevel
            settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
        end)
        pcall(function()
            Lag.shadows = Lighting.GlobalShadows
            Lighting.GlobalShadows = false
        end)
        pcall(function()
            local t = workspace:FindFirstChildOfClass("Terrain")
            if t then
                t.WaterWaveSize = 0
                t.WaterWaveSpeed = 0
                t.WaterReflectance = 0
            end
        end)
        pcall(function()
            local t = workspace:FindFirstChildOfClass("Terrain")
            if t and sethiddenproperty then sethiddenproperty(t, "Decoration", false) end
        end)
        Lag.effects = {}
        pcall(function()
            for _, e in ipairs(Lighting:GetDescendants()) do
                if e:IsA("BloomEffect") or e:IsA("BlurEffect") or e:IsA("DepthOfFieldEffect") or e:IsA("SunRaysEffect") then
                    Lag.effects[#Lag.effects + 1] = {e, e.Enabled}
                    e.Enabled = false
                end
            end
        end)
        -- xử lý cả bản đồ ở luồng riêng, nghỉ mỗi 500 object để không đứng hình
        task.spawn(function()
            local n = 0
            for _, d in ipairs(workspace:GetDescendants()) do
                if not Lag.on then break end
                pcall(lagItem, d)
                n += 1
                if n % 500 == 0 then task.wait() end
            end
        end)
        -- hiệu ứng / vật thể mới xuất hiện cũng bị giảm tải
        if not Lag.conn then
            Lag.conn = workspace.DescendantAdded:Connect(function(d)
                if Lag.on then pcall(lagItem, d) end
            end)
        end
    else
        pcall(function() if Lag.quality then settings().Rendering.QualityLevel = Lag.quality end end)
        pcall(function() if Lag.shadows ~= nil then Lighting.GlobalShadows = Lag.shadows end end)
        for _, it in ipairs(Lag.effects) do pcall(function() it[1].Enabled = it[2] end) end
        Lag.effects = {}
    end
end

-------------------------------------------------- MENU (đơn giản: chỉ Frame / TextButton / TextLabel; không ảnh, không âm thanh, không hiệu ứng chuyển động)
local LOGO_ID = "rbxassetid://110412156058917"   -- logo Kiên (chỉ để trang trí; nếu ảnh không tải được thì chỉ trống, không lỗi)
local function tween(obj, t, props, style, dir)
    local ok, tw = pcall(function()
        local x = TS:Create(obj, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
        x:Play()
        return x
    end)
    return ok and tw or nil
end
local function isPress(i) return i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch end
local function isMove(i) return i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch end

State.conns = {}
local function clearConns()
    for _, c in ipairs(State.conns) do pcall(function() c:Disconnect() end) end
    State.conns = {}
end
local function conn(sig, fn)
    local c = sig:Connect(fn)
    State.conns[#State.conns + 1] = c
    return c
end

-- nếu game gỡ mất menu khỏi nơi đang chứa thì tự gắn lại sang nơi khác
local function keepAlive(gui)
    task.spawn(function()
        while true do
            task.wait(2)
            if State.stopped then return end
            if not gui.Parent then
                local fixed = false
                for _, get in ipairs(guiParents()) do
                    local ok, p = pcall(get)
                    if ok and p and pcall(function() gui.Parent = p end) and gui.Parent == p then fixed = true break end
                end
                if not fixed then return end
            end
        end
    end)
end

-- kéo thả: handle = chỗ cầm, target = thứ được di chuyển, onTap = gọi khi chỉ bấm (không kéo)
local function drag(handle, target, onTap)
    local dragging, startIn, startPos, moved = false, nil, nil, false
    conn(handle.InputBegan, function(i)
        if isPress(i) then
            dragging, moved = true, false
            startIn, startPos = i.Position, target.Position
        end
    end)
    conn(UIS.InputChanged, function(i)
        if dragging and isMove(i) then
            local d = i.Position - startIn
            if d.Magnitude > 6 then moved = true end
            if moved then
                target.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
            end
        end
    end)
    conn(UIS.InputEnded, function(i)
        if dragging and isPress(i) then
            dragging = false
            if not moved and onTap then onTap() end
        end
    end)
end

local function buildMenu()
    clearConns()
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

    local cam = workspace.CurrentCamera
    local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
    local W = math.max(300, math.min(430, vp.X - 20))
    local H = math.max(220, math.min(270, vp.Y - 20))

    -- nút vuông bo góc: bật/tắt menu (kéo được)
    local btn = mk("ImageButton", {
        Name = "Toggle", Size = UDim2.fromOffset(38, 38), Position = UDim2.new(0, 12, 0.5, -19),
        BackgroundColor3 = SIDE, Image = LOGO_ID, ZIndex = 20, AutoButtonColor = false,
    }, gui)
    mk("UICorner", {CornerRadius = UDim.new(0, 12)}, btn)
    mk("UIStroke", {Thickness = 1.5, Color = ACCENT}, btn)

    local main = mk("Frame", {
        Name = "Main", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(W, H), BackgroundColor3 = BG, BorderSizePixel = 0, ClipsDescendants = true, Active = true,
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
    local titleBar = mk("Frame", {Size = UDim2.new(1, 0, 0, 32), BackgroundColor3 = SIDE, BackgroundTransparency = 0.15, BorderSizePixel = 0, ZIndex = 2, Active = true}, main)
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
    local side = mk("Frame", {Position = UDim2.new(0, 0, 0, 32), Size = UDim2.new(0, 90, 1, -32), BackgroundColor3 = SIDE, BackgroundTransparency = 0.2, BorderSizePixel = 0, ZIndex = 2}, main)
    mk("Frame", {Position = UDim2.new(1, -1, 0, 0), Size = UDim2.new(0, 1, 1, 0), BackgroundColor3 = LINE, BorderSizePixel = 0, ZIndex = 3}, side)

    local holder = mk("Frame", {Position = UDim2.new(0, 96, 0, 38), Size = UDim2.new(1, -102, 1, -38 - 24), BackgroundTransparency = 1, ZIndex = 3}, main)

    -- thanh trạng thái
    mk("Frame", {Position = UDim2.new(0, 91, 1, -22), Size = UDim2.new(1, -91, 0, 1), BackgroundColor3 = LINE, BorderSizePixel = 0, ZIndex = 3}, main)
    statusLabel = mk("TextLabel", {
        Position = UDim2.new(0, 98, 1, -21), Size = UDim2.new(1, -104, 0, 20), BackgroundTransparency = 1,
        Font = Enum.Font.Gotham, TextSize = 11, TextColor3 = SUB, TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd, Text = "Trạng thái: Đang tắt", ZIndex = 3,
    }, main)

    local pages, tabBtns, orders = {}, {}, {}
    local function nxt(p) orders[p] = (orders[p] or 0) + 1 return orders[p] end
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
            Position = UDim2.new(0, 5, 0, 6 + (idx - 1) * 30), Size = UDim2.new(1, -10, 0, 26),
            BackgroundColor3 = CARD, BackgroundTransparency = 1, AutoButtonColor = false, Font = Enum.Font.GothamMedium,
            TextSize = 12, TextColor3 = SUB, TextXAlignment = Enum.TextXAlignment.Left, Text = "  " .. name, ZIndex = 4,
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
        mk("UIListLayout", {Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder}, sf)
        mk("UIPadding", {PaddingRight = UDim.new(0, 8), PaddingBottom = UDim.new(0, 6)}, sf)
        pages[idx] = sf
        conn(tb.MouseButton1Click, function() selectTab(idx) end)
        return sf
    end

    ---------------- thành phần ----------------
    local function addSection(page, text)
        mk("TextLabel", {
            LayoutOrder = nxt(page), Size = UDim2.new(1, 0, 0, 18), BackgroundTransparency = 1, Font = Enum.Font.GothamBold,
            TextSize = 11, TextColor3 = SUB, TextXAlignment = Enum.TextXAlignment.Left, Text = text, ZIndex = 3,
        }, page)
    end

    local function addLabel(page, text, h)
        return mk("TextLabel", {
            LayoutOrder = nxt(page), Size = UDim2.new(1, 0, 0, h or 34), BackgroundTransparency = 1, Font = Enum.Font.Gotham,
            TextSize = 12, TextColor3 = SUB, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
            TextWrapped = true, Text = text, ZIndex = 3,
        }, page)
    end

    local function card(page, h)
        local f = mk("Frame", {LayoutOrder = nxt(page), Size = UDim2.new(1, 0, 0, h), BackgroundColor3 = CARD, BackgroundTransparency = 0.22, BorderSizePixel = 0, ZIndex = 3}, page)
        mk("UICorner", {CornerRadius = UDim.new(0, 8)}, f)
        mk("UIStroke", {Thickness = 1, Color = LINE}, f)
        return f
    end

    local function addToggle(page, text, init, cb)
        local on = init and true or false
        local row = card(page, 30)
        local b = mk("TextButton", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 4}, row)
        mk("TextLabel", {
            Position = UDim2.new(0, 12, 0, 0), Size = UDim2.new(1, -70, 1, 0), BackgroundTransparency = 1,
            Font = Enum.Font.GothamMedium, TextSize = 12, TextColor3 = TEXT, TextXAlignment = Enum.TextXAlignment.Left,
            Text = text, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 4,
        }, row)
        local sw = mk("Frame", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(34, 18), BackgroundColor3 = OFFC, ZIndex = 4}, row)
        mk("UICorner", {CornerRadius = UDim.new(1, 0)}, sw)
        local knob = mk("Frame", {Size = UDim2.fromOffset(14, 14), Position = UDim2.fromOffset(2, 2), BackgroundColor3 = WHITE, ZIndex = 5}, sw)
        mk("UICorner", {CornerRadius = UDim.new(1, 0)}, knob)
        local function render(instant)
            local c = on and ACCENT or OFFC
            local pos = on and UDim2.fromOffset(18, 2) or UDim2.fromOffset(2, 2)
            if instant then
                sw.BackgroundColor3 = c
                knob.Position = pos
            else
                tween(sw, 0.15, {BackgroundColor3 = c})
                tween(knob, 0.15, {Position = pos})
            end
        end
        render(true)
        conn(b.MouseButton1Click, function()
            on = not on
            render(false)
            local ok, err = pcall(cb, on)
            if not ok then warn("[KienHub] " .. tostring(err)) end
        end)
        return function(v) on = v and true or false render(false) end
    end

    local function segmented(page, title, opts, isSel, onPick)
        mk("TextLabel", {
            LayoutOrder = nxt(page), Size = UDim2.new(1, 0, 0, 16), BackgroundTransparency = 1, Font = Enum.Font.GothamMedium, TextSize = 12,
            TextColor3 = SUB, TextXAlignment = Enum.TextXAlignment.Left, Text = title, ZIndex = 3,
        }, page)
        local box = mk("Frame", {LayoutOrder = nxt(page), Size = UDim2.new(1, 0, 0, 26), BackgroundTransparency = 1, ZIndex = 3}, page)
        local list = {}
        local function refresh()
            for _, o in ipairs(list) do
                local sel = isSel(o.val) and true or false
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
            conn(b.MouseButton1Click, function() onPick(o[2]) refresh() end)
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
        local f = card(page, 40)
        local lbl = mk("TextLabel", {
            Position = UDim2.new(0, 12, 0, 5), Size = UDim2.new(1, -90, 0, 18), BackgroundTransparency = 1,
            Font = Enum.Font.GothamMedium, TextSize = 13, TextColor3 = TEXT, TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 4,
        }, f)
        local val = init
        local valLbl = mk("TextLabel", {
            AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 5), Size = UDim2.fromOffset(70, 18), BackgroundTransparency = 1,
            Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = ACCENT, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 4,
        }, f)
        lbl.Text = text
        local bar = mk("Frame", {Position = UDim2.new(0, 12, 0, 28), Size = UDim2.new(1, -24, 0, 4), BackgroundColor3 = OFFC, BorderSizePixel = 0, ZIndex = 4}, f)
        mk("UICorner", {CornerRadius = UDim.new(1, 0)}, bar)
        local fill = mk("Frame", {Size = UDim2.fromScale(0, 1), BackgroundColor3 = ACCENT, BorderSizePixel = 0, ZIndex = 5}, bar)
        mk("UICorner", {CornerRadius = UDim.new(1, 0)}, fill)
        local knob = mk("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(12, 12), Position = UDim2.fromScale(0, 0.5), BackgroundColor3 = WHITE, ZIndex = 6}, bar)
        mk("UICorner", {CornerRadius = UDim.new(1, 0)}, knob)
        local hit = mk("TextButton", {Position = UDim2.new(0, 6, 0, 20), Size = UDim2.new(1, -12, 0, 20), BackgroundTransparency = 1, Text = "", ZIndex = 7}, f)

        local function render()
            local a = math.clamp((val - min) / (max - min), 0, 1)
            fill.Size = UDim2.fromScale(a, 1)
            knob.Position = UDim2.fromScale(a, 0.5)
            valLbl.Text = string.format("%g", val)
        end
        local function setFromX(x)
            local a = math.clamp((x - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1)
            local v = math.clamp(math.floor((min + (max - min) * a) / step + 0.5) * step, min, max)
            if v ~= val then
                val = v
                render()
                local ok, err = pcall(cb, v)
                if not ok then warn("[KienHub] " .. tostring(err)) end
            end
        end
        render()
        local dragging = false
        conn(hit.InputBegan, function(i)
            if isPress(i) then
                dragging = true
                setFromX(i.Position.X)
            end
        end)
        conn(UIS.InputChanged, function(i)
            if dragging and isMove(i) then setFromX(i.Position.X) end
        end)
        conn(UIS.InputEnded, function(i)
            if isPress(i) then dragging = false end
        end)
    end

    ---------------- TAB 1: FARM ----------------
    local pFarm = newPage("Farm")
    addSection(pFarm, "Hiệu năng")
    addToggle(pFarm, "Fix lag (giảm đồ hoạ, tắt hiệu ứng)", S.fixLag, function(on)
        S.fixLag = on
        setFixLag(on)
    end)
    -- Auto Farm và Auto Chest không chạy cùng lúc (bật cái này thì tự tắt cái kia)
    local setFarmUI, setChestUI, setMasteryUI, runMastery
    local function runFarm(on)
        if on and State.mastery then
            runMastery(false)
            if setMasteryUI then setMasteryUI(false) end
        end
        if on and State.chest then
            State.chest = false
            if setChestUI then setChestUI(false) end
        end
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
    end
    local function runChest(on)
        if on and State.mastery then
            runMastery(false)
            if setMasteryUI then setMasteryUI(false) end
        end
        if on and State.farm then
            runFarm(false)
            if setFarmUI then setFarmUI(false) end
        end
        State.chest = on
        if on then
            State.chestToken += 1
            State.chestCount = 0
            task.spawn(chestLoop, State.chestToken)
        elseif not State.farm then
            holdOff()
            setStatus("Đang tắt")
        end
    end

    addSection(pFarm, "Vật chất kì dị")
    setFarmUI = addToggle(pFarm, "Auto Farm Vật Chất Kì Dị", State.farm, runFarm)
    local saveRow = card(pFarm, 30)
    local saveBtn = mk("TextButton", {
        Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Font = Enum.Font.GothamMedium,
        TextSize = 12, TextColor3 = TEXT, Text = "Lưu chỗ NPC thuyền (đứng cạnh rồi bấm)", ZIndex = 4,
    }, saveRow)
    conn(saveBtn.MouseButton1Click, function()
        local r = hrp()
        if not r then return end
        local env = (getgenv and getgenv()) or _G
        env.KienDealerPos, env.KienDealerPlace = r.Position, game.PlaceId
        notify("Đã lưu chỗ mua thuyền")
    end)
    addSection(pFarm, "Chest")
    setChestUI = addToggle(pFarm, "Auto Chest (nhặt rương)", State.chest, runChest)
    addChoice(pFarm, "Loại chest", {{"Tất cả", "Chest"}, {"Bạc", "Chest1"}, {"Vàng", "Chest2"}, {"K.cương", "Chest3"}},
        function() return S.chestType end, function(v) S.chestType = v end)
    addToggle(pFarm, "Dừng khi nhặt Key Râu Đen / Chén Thánh", S.stopOnRare, function(on) S.stopOnRare = on end)
    State.onChestStop = function() if setChestUI then setChestUI(false) end end

    ---------------- TAB: MASTERY ----------------
    local pMas = newPage("Mastery")
    runMastery = function(on)
        if on then
            if State.farm then
                runFarm(false)
                if setFarmUI then setFarmUI(false) end
            end
            if State.chest then
                runChest(false)
                if setChestUI then setChestUI(false) end
            end
        end
        State.mastery = on
        if on then
            State.mToken += 1
            task.spawn(Mastery.run, State.mToken)
        else
            State.mAim, State.mFollow, State.mTarget, State.mAnchor, State.mLeadMob = false, false, nil, nil, nil
            State.mCluster = {}
            clearBring()
            holdOff()
            setStatus("Đang tắt")
        end
    end
    addSection(pMas, "Farm Mastery Trái Quỷ")
    setMasteryUI = addToggle(pMas, "Auto Farm Mastery", State.mastery, runMastery)
    addSlider(pMas, "Ngưỡng máu quái (%)", 5, 100, S.mThreshold, 5, function(v) S.mThreshold = v end)
    addToggle(pMas, "Dùng chiêu Trái Quỷ khi tới ngưỡng", S.mFruit, function(on) S.mFruit = on end)
    addKeys(pMas, "Chiêu dùng", {"Z", "X", "C", "V", "F"}, S.mKeys)
    addChoice(pMas, "Vũ khí đánh thường (Trái = M1 Trái)", {{"Võ", "Melee"}, {"Kiếm", "Sword"}, {"Trái M1", "Blox Fruit"}},
        function() return S.mWeapon end, function(v) S.mWeapon = v end)
    addSlider(pMas, "Độ cao đứng trên quái", 3, 40, S.mHover, 1, function(v) S.mHover = v end)
    addToggle(pMas, "Gom quái cùng tên về một điểm", S.mBring, function(on)
        S.mBring = on
        if not on then clearBring() end
    end)
    addSlider(pMas, "Số quái gom", 1, 20, S.mCount, 1, function(v) S.mCount = v end)
    addSlider(pMas, "Tầm gom quái (studs)", 100, 1500, S.mGather, 50, function(v) S.mGather = v end)
    addSlider(pMas, "Tầm tìm quái (studs)", 100, 1500, S.mRange, 50, function(v) S.mRange = v end)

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
    addSlider(pSet, "Tốc độ bay khi nhặt chest", 100, 400, S.chestSpeed, 10, function(v) S.chestSpeed = v end)
    addSlider(pSet, "Nghỉ giữa các chest (giây)", 0.5, 5, S.chestDelay, 0.5, function(v) S.chestDelay = v end)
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

    ---------------- mở / đóng + kéo thả ----------------
    local opened = true
    local function setOpen(v)
        opened = v
        if v then
            main.Visible = true
            tween(mScale, 0.2, {Scale = 1})
        else
            tween(mScale, 0.15, {Scale = 0.9})
            task.wait(0.15)
            if not opened then main.Visible = false end
        end
    end
    tween(mScale, 0.25, {Scale = 1})
    task.delay(0.4, function() if opened then mScale.Scale = 1 end end) -- chắc chắn về đúng cỡ dù tween lỗi
    conn(closeBtn.MouseButton1Click, function() task.spawn(setOpen, false) end)
    drag(titleBar, main, nil)
    drag(btn, btn, function() task.spawn(setOpen, not opened) end)
    conn(UIS.InputBegan, function(i, gp)
        if not gp and i.KeyCode == Enum.KeyCode.RightShift then task.spawn(setOpen, not opened) end
    end)

    keepAlive(gui)

    -- Fix lag tự bật ngay khi menu hiện (chạy luồng riêng, không làm chậm menu)
    if S.fixLag then
        task.spawn(function()
            setFixLag(true)
            notify("Fix lag đã BẬT")
        end)
    end
    return gui
end

-------------------------------------------------- KHỞI ĐỘNG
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
        State.chest = false
        State.attacking = false
        State.aimOn = false
        State.mastery = false
        State.mAim = false
        State.stopped = true
        pcall(function() RunService:UnbindFromRenderStep("KienAim") end)
        pcall(function() RunService:UnbindFromRenderStep("KienMasteryAim") end)
        Lag.on = false
        if Lag.conn then Lag.conn:Disconnect() Lag.conn = nil end
        clearConns()
        killGui("KienMenu")
    end
end
-- dọn luôn giao diện của các bản cũ (v8 trở về trước)
killGui("KienIntro") killGui("KienReopen") killGui("KienMenu") killGui("KienError")

dbg("bước 5: dựng menu (không intro, không ảnh, không âm thanh)")
local okMenu, errMenu = pcall(buildMenu)
if okMenu then
    dbg("bước 6: menu đã hiện")
    notify("Menu đã sẵn sàng - nút K hoặc RightShift để ẩn/hiện")
else
    warn("[KienHub] LỖI MENU: " .. tostring(errMenu))
    error(errMenu, 0) -- để khung báo lỗi bên dưới hiện lên màn hình
end

end, function(e) return tostring(e) .. "\n" .. tostring(debug.traceback()) end)

-- bất kỳ lỗi nào trong script cũng hiện lên màn hình (bấm vào khung để tắt) -> chụp màn hình gửi lại
if not __ok then
    warn("[KienHub] LỖI: " .. tostring(__err))
    pcall(function()
        local lp0 = game:GetService("Players").LocalPlayer
        local gui = Instance.new("ScreenGui")
        gui.Name = "KienError"
        gui.ResetOnSpawn = false
        gui.DisplayOrder = 1000
        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(1, -20, 0, 180)
        btn.Position = UDim2.fromOffset(10, 10)
        btn.BackgroundColor3 = Color3.fromRGB(60, 10, 10)
        btn.TextColor3 = Color3.new(1, 1, 1)
        btn.TextWrapped = true
        btn.TextXAlignment = Enum.TextXAlignment.Left
        btn.TextYAlignment = Enum.TextYAlignment.Top
        btn.TextSize = 14
        btn.Font = Enum.Font.SourceSans
        btn.Text = "Kiên Hub bị lỗi (chụp màn hình gửi lại, bấm vào đây để tắt):\n" .. tostring(__err):sub(1, 600)
        btn.Parent = gui
        btn.MouseButton1Click:Connect(function() gui:Destroy() end)
        local parents = {
            function() return lp0:FindFirstChildOfClass("PlayerGui") end,
            function() return gethui and gethui() end,
            function() return game:GetService("CoreGui") end,
        }
        for _, get in ipairs(parents) do
            local ok, p = pcall(get)
            if ok and p and pcall(function() gui.Parent = p end) and gui.Parent == p then break end
        end
    end)
end
