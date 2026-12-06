--[[ 2K | Anime Pixel Legends — Full Hub (TH/EN) ]]
if getgenv().TwoK then pcall(getgenv().TwoK.Stop) end

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local LP = Players.LocalPlayer
local Remotes = RS:WaitForChild("Remotes")

local Hub = { Running = true, Flags = {}, Conns = {}, Status = "idle", Wins = 0, Summons = 0, LastChar = "ashknight" }
getgenv().TwoK = Hub

local UI = loadstring(game:HttpGet("https://ai.zeinstore.xyz/prism.luau"))()
Hub.UI = UI

local okS, Story = pcall(function() return require(RS.Shared.Story) end)
if not okS then Story = nil end

local function R(n) return Remotes:FindFirstChild(n) end
local function log(...) print("[2K]", ...) end

-- ================= DATA (GC save table) =================
local function getData()
    local d = Hub._data
    if type(d) == "table" and rawget(d, "gems") ~= nil then return d end
    for _, v in ipairs(getgc(true)) do
        if type(v) == "table" and rawget(v, "gems") ~= nil and rawget(v, "team") ~= nil and rawget(v, "story") ~= nil then
            Hub._data = v
            return v
        end
    end
    return nil
end

local function inv(remote, ...)
    if not remote then return { ok = false, msg = "no remote" } end
    local args = table.pack(...)
    local ok, res = pcall(function() return remote:InvokeServer(table.unpack(args, 1, args.n)) end)
    if ok and type(res) == "table" then return res end
    return { ok = false, msg = tostring(res) }
end

-- ================= STORY HELPERS =================
local PER = (Story and Story.PerChapter) or 5
local function stageIdx(ch, st) return (ch - 1) * PER + st end

local function bestStage()
    local d = getData()
    if not d or not Story then return 1, 1 end
    for diff = #Story.Diffs, 1, -1 do
        local okd, unlocked = pcall(Story.DiffUnlocked, d, diff)
        if okd and unlocked then
            local prog = Story.Prog(d, diff)
            for s = Story.Count, 1, -1 do
                local oku, u = pcall(Story.Unlocked, prog, s)
                if oku and u then return s, diff end
            end
        end
    end
    return 1, 1
end

-- ================= BATTLE RESULT =================
local function findResult()
    local pg = LP:FindFirstChild("PlayerGui")
    if not pg then return nil end
    for _, v in ipairs(pg:GetDescendants()) do
        if v:IsA("GuiObject") and v:GetAttribute("Result") == true then return v end
    end
    return nil
end

local function clickBtn(b)
    if not b then return end
    pcall(function()
        for _, c in ipairs(getconnections(b.MouseButton1Click)) do
            if c.Function then pcall(c.Function) end
        end
    end)
end

local function isWin(w)
    for _, v in ipairs(w:GetDescendants()) do
        if v:IsA("TextButton") and v.Visible and v.Text:upper():find("NEXT") then return true end
    end
    return false
end

local function closeResult(w)
    if not w then return end
    for _, v in ipairs(w:GetDescendants()) do
        if v:IsA("TextButton") and v.Visible then
            local t = v.Text:upper()
            if t:find("CLOSE") or t == "X" or t:find("BACK") or t:find("OK") then
                clickBtn(v)
                return
            end
        end
    end
end

-- ================= STAGE FARM LOOP =================
task.spawn(function()
    while Hub.Running do
        if Hub.Flags.StageFarm then
            local stage = Hub.Flags.Stage or 1
            local diff = Hub.Flags.Diff or 1
            if Hub.Flags.BestStage then stage, diff = bestStage() end

            local d = getData()
            local starsBefore, gemsBefore = 0, 0
            if d then
                gemsBefore = d.gems or 0
                if Story then
                    local okp, prog = pcall(function() return Story.Prog(d, diff) end)
                    if okp and prog then starsBefore = prog[stage] or 0 end
                end
            end

            local res = inv(R("Story"), "start", stage, diff)
            Hub.Status = ("STAGE %d | D%d"):format(stage, diff)
            if res and res.ok then
                local t0 = os.clock()
                local win
                while Hub.Running and Hub.Flags.StageFarm and os.clock() - t0 < 150 do
                    task.wait(0.4)
                    local w = findResult()
                    if w then
                        local d2 = getData()
                        local starsAfter, gemsAfter = 0, 0
                        if d2 then
                            gemsAfter = d2.gems or 0
                            if Story then
                                local okp, prog = pcall(function() return Story.Prog(d2, diff) end)
                                if okp and prog then starsAfter = prog[stage] or 0 end
                            end
                        end
                        win = isWin(w) or starsAfter > starsBefore or gemsAfter > gemsBefore
                        closeResult(w)
                        break
                    end
                end

                if win then
                    Hub.Wins = Hub.Wins + 1
                    if Hub.Flags.ExitOnWin then
                        Hub.Flags.StageFarm = false
                        UI:Notify({ Title = "2K", Text = "ชนะแล้ว — หยุดฟาร์ม / Victory, farm stopped", Duration = 4 })
                    elseif Hub.Flags.AutoNext and Hub.Flags.AllStages then
                        local nxt = stage + 1
                        if Story and nxt > Story.Count then nxt = 1 end
                        Hub.Flags.Stage = nxt
                    end
                elseif not Hub.Flags.Retry then
                    Hub.Flags.StageFarm = false
                end
            end
            task.wait(Hub.Flags.StageDelay or 3)
        else
            task.wait(0.3)
        end
    end
end)

-- ================= GENERIC MODE LOOP =================
local function modeLoop(flag, starter)
    task.spawn(function()
        while Hub.Running do
            if Hub.Flags[flag] then
                pcall(starter)
                Hub.Status = flag
                local t0 = os.clock()
                while Hub.Running and Hub.Flags[flag] and os.clock() - t0 < 200 do
                    task.wait(0.5)
                    local w = findResult()
                    if w then closeResult(w) break end
                end
                task.wait(Hub.Flags.ModeDelay or 5)
            else
                task.wait(0.4)
            end
        end
    end)
end

modeLoop("Dungeon", function()
    inv(R("Dungeon"), "solo", nil)
    task.wait(1)
    inv(R("Dungeon"), "begin", nil)
end)

modeLoop("Infinite", function()
    local s, d = Hub.Flags.Stage or 1, Hub.Flags.Diff or 1
    if Hub.Flags.BestStage then s, d = bestStage() end
    inv(R("Story"), "run", s, d)
end)

modeLoop("Raid", function()
    inv(R("Raid"), "create", 1, 1)
    task.wait(1)
    inv(R("Raid"), "start")
end)

modeLoop("BossRush", function()
    inv(R("Rush"), "start", Hub.Flags.BossIndex or 1)
end)

modeLoop("ElemRush", function()
    inv(R("Elem"), "start", Hub.Flags.ElemKey or 1)
end)

modeLoop("WorldBoss", function()
    inv(R("WorldBoss"), "fight")
end)

modeLoop("Dummy", function()
    local dm = R("Dummy")
    if dm then inv(dm, "start") else inv(R("Social"), "dummy") end
end)

-- ================= CLAIM LOOP =================
local CLAIM_CANDIDATES = { "all", "daily", "missions", "mission", "event", "events", "quest", "login", "bonus", "reward", "rewards", "free" }
Hub.ClaimOK = {}

task.spawn(function()
    while Hub.Running do
        if Hub.Flags.ClaimAll then
            local list = (#Hub.ClaimOK > 0) and Hub.ClaimOK or CLAIM_CANDIDATES
            for _, act in ipairs(list) do
                if not Hub.Running or not Hub.Flags.ClaimAll then break end
                local res = inv(R("Claim"), act)
                if res and res.ok and not table.find(Hub.ClaimOK, act) then table.insert(Hub.ClaimOK, act) end
                task.wait(0.35)
            end
            task.wait(3)
        else
            task.wait(0.5)
        end
    end
end)

-- ================= HEROES =================
local function bestTeam()
    local d = getData()
    if not d or not d.lv then return nil end
    local list = {}
    for k, lv in pairs(d.lv) do
        local evo = (d.evo and d.evo[k]) and 1 or 0
        local dup = (d.dupes and d.dupes[k]) or 0
        table.insert(list, { k = k, score = (tonumber(lv) or 1) * 10 + evo * 50 + dup })
    end
    table.sort(list, function(a, b) return a.score > b.score end)
    local out = {}
    for i = 1, math.min(4, #list) do out[i] = list[i].k end
    return out
end

local function equipBest()
    local t = bestTeam()
    if not t or #t == 0 then return false end
    local st = R("SetTeam")
    if not st then return false end
    pcall(function() st:FireServer(t) end)
    return true
end

local function upgradeHeroes()
    local d = getData()
    if not d or not d.lv then return end
    local lvl = R("Level")
    if not lvl then return end
    for k in pairs(d.lv) do
        for _, act in ipairs({ "up", "level", "upgrade", "lvup" }) do
            local res = inv(lvl, act, k)
            if res and res.ok then break end
            task.wait(0.15)
        end
        task.wait(0.2)
    end
end

-- ================= SUMMON (FIXED — real signature) =================
-- จับได้จากเกมจริง: Remotes.Roll:InvokeServer(count, banner, paidFlag, lastCharKey, rarityStr)
-- ตัวอย่างที่เกมยิงเอง: Roll:InvokeServer(1, nil, nil, "ashknight", "normal")
-- Free pull: Roll:InvokeServer("pull")  (ใช้สิทธิ์ฟรี 10 ครั้ง/วัน)
local function doSummon(count, free)
    local roll = R("Roll")
    if not roll then return false, "no remote" end
    count = tonumber(count) or 1

    if free then
        local res = inv(roll, "pull")
        if res and res.ok then Hub.Summons = Hub.Summons + 10 return true end
        return false, tostring(res and res.msg)
    end

    local d = getData()
    local cost = (count > 1) and 1000 or 100
    if d and (d.gems or 0) < cost then return false, "gems ไม่พอ / not enough gems" end

    local banner = Hub.Flags.Banner
    if banner == "AUTO" then banner = nil end
    local last = Hub.Flags.LastChar or "ashknight"
    local gemsBefore = d and (d.gems or 0) or 0

    local tries = {
        function() return inv(roll, count, banner, nil, last, "normal") end,
        function() return inv(roll, count, nil, nil, last, "normal") end,
        function() return inv(roll, count) end,
        function() return inv(roll, count, banner) end,
    }

    local lastMsg = "?"
    for _, f in ipairs(tries) do
        local res = f()
        local d2 = getData()
        local spent = d2 and (gemsBefore - (d2.gems or 0)) or 0
        if res and res.ok and (spent > 0 or type(res.results) == "table") then
            Hub.Summons = Hub.Summons + count
            if type(res.results) == "table" and res.results[1] then
                local r1 = res.results[1]
                local key = type(r1) == "table" and (r1.k or r1.key or r1.id) or nil
                if key then Hub.Flags.LastChar = key end
            end
            return true
        end
        lastMsg = tostring(res and res.msg)
        task.wait(1.3)
    end
    return false, lastMsg
end

task.spawn(function()
    while Hub.Running do
        if Hub.Flags.AutoSummon then
            local amount = Hub.Flags.SummonAmount or 1
            local ok, msg = doSummon(amount)
            if not ok and amount > 1 then
                for _ = 1, amount do
                    if not Hub.Running or not Hub.Flags.AutoSummon then break end
                    local ok2 = doSummon(1)
                    if not ok2 then break end
                    task.wait(1.3)
                end
            end
            Hub.Status = "SUMMON x" .. tostring(amount) .. (ok and "" or (" (" .. tostring(msg) .. ")"))
            if not ok and tostring(msg):lower():find("gem") then
                Hub.Flags.AutoSummon = false
                UI:Notify({ Title = "2K", Text = "gems หมด — หยุดสุ่ม / out of gems", Duration = 4 })
            end
            task.wait(amount > 1 and 2.6 or 1.4)
        else
            task.wait(0.5)
        end
    end
end)

-- ================= CONFIG =================
local CONFIG_FILE = "2k_apl_config.json"
local HttpService = game:GetService("HttpService")

local function saveConfig()
    local ok = pcall(function() writefile(CONFIG_FILE, HttpService:JSONEncode(Hub.Flags)) end)
    UI:Notify({ Title = "2K", Text = ok and "บันทึกคอนฟิกแล้ว / Config saved" or "บันทึกไม่สำเร็จ / Save failed", Duration = 3 })
end

local function loadConfig()
    local ok, raw = pcall(readfile, CONFIG_FILE)
    if not ok or not raw then
        UI:Notify({ Title = "2K", Text = "ไม่พบไฟล์คอนฟิก / No config found", Duration = 3 })
        return
    end
    local ok2, tbl = pcall(function() return HttpService:JSONDecode(raw) end)
    if ok2 and type(tbl) == "table" then
        for k, v in pairs(tbl) do Hub.Flags[k] = v end
        UI:Notify({ Title = "2K", Text = "โหลดคอนฟิกแล้ว / Config loaded", Duration = 3 })
    end
end

task.spawn(function()
    while Hub.Running do
        if Hub.Flags.AutoSave then pcall(function() writefile(CONFIG_FILE, HttpService:JSONEncode(Hub.Flags)) end) end
        task.wait(30)
    end
end)

-- ================= ANTI-AFK =================
table.insert(Hub.Conns, LP.Idled:Connect(function()
    local vu = game:GetService("VirtualUser")
    vu:CaptureController()
    vu:ClickButton2(Vector2.new())
end))

-- ================= UI =================
UI:SetTitle("2K | Anime Pixel Legends")

-- ---- STAGE ----
local TStage = UI:Tab("STAGE | ด่าน")
local S1 = TStage:Section("AUTO STAGE — เล่นด่านอัตโนมัติ")
S1:Toggle({ Name = "Auto Play All Waves (เล่นทุกเวฟอัตโนมัติ)", Default = false, Callback = function(v) Hub.Flags.StageFarm = v end })
S1:Dropdown({ Name = "Chapter (บท 1-9)", Options = { "1", "2", "3", "4", "5", "6", "7", "8", "9" }, Default = "1", Callback = function(v)
    Hub.Flags.Chapter = tonumber(v) or 1
    Hub.Flags.Stage = stageIdx(Hub.Flags.Chapter, Hub.Flags.StageInChapter or 1)
end })
S1:Dropdown({ Name = "Stage (ด่าน 1-5)", Options = { "1", "2", "3", "4", "5" }, Default = "1", Callback = function(v)
    Hub.Flags.StageInChapter = tonumber(v) or 1
    Hub.Flags.Stage = stageIdx(Hub.Flags.Chapter or 1, Hub.Flags.StageInChapter)
end })
S1:Dropdown({ Name = "Difficulty (ความยาก)", Options = { "Normal", "Hard", "Nightmare", "Abyss" }, Default = "Normal", Callback = function(v)
    local map = { Normal = 1, Hard = 2, Nightmare = 3, Abyss = 4 }
    Hub.Flags.Diff = map[v] or 1
end })
S1:Toggle({ Name = "Auto Next Stage (ไปด่านถัดไป)", Default = false, Callback = function(v) Hub.Flags.AutoNext = v end })
S1:Toggle({ Name = "Auto Play All Stages (วนทุกด่าน)", Desc = "วนจนสุดแล้วกลับไปเริ่มใหม่", Default = false, Callback = function(v) Hub.Flags.AllStages = v end })
S1:Slider({ Name = "Stage Delay (หน่วงระหว่างด่าน)", Min = 1, Max = 20, Step = 1, Default = 3, Suffix = "s", Callback = function(v) Hub.Flags.StageDelay = v end })
S1:Toggle({ Name = "Auto Farm Best Stage (ฟาร์มด่านสูงสุด)", Desc = "เลือกด่านสูงสุดที่ปลดล็อคให้เอง", Default = false, Callback = function(v) Hub.Flags.BestStage = v end })
S1:Button({ Name = "Play Selected Stage Now (เล่นด่านที่เลือกเลย)", Callback = function()
    local s = Hub.Flags.Stage or 1
    local d = Hub.Flags.Diff or 1
    if Hub.Flags.BestStage then s, d = bestStage() end
    local res = inv(R("Story"), "start", s, d)
    UI:Notify({ Title = "2K", Text = (res and res.ok) and ("เริ่มด่าน " .. s) or ("ไม่สำเร็จ: " .. tostring(res and res.msg)), Duration = 3 })
end })

-- ---- OTHER MODES ----
local TModes = UI:Tab("MODES | โหมดอื่น")
local S2 = TModes:Section("OTHER MODES — โหมดอื่นๆ")
S2:Toggle({ Name = "Auto Play Dungeon Solo (ดันเจี้ยนเดี่ยว)", Default = false, Callback = function(v) Hub.Flags.Dungeon = v end })
S2:Toggle({ Name = "Auto Play Infinite (โหมดไม่สิ้นสุด)", Default = false, Callback = function(v) Hub.Flags.Infinite = v end })
S2:Toggle({ Name = "Auto Play Raids (เรด)", Default = false, Callback = function(v) Hub.Flags.Raid = v end })
S2:Toggle({ Name = "Auto Play Boss Rush (บอสรัช)", Default = false, Callback = function(v) Hub.Flags.BossRush = v end })
S2:Slider({ Name = "Boss Rush Index (ลำดับบอส)", Min = 1, Max = 10, Step = 1, Default = 1, Callback = function(v) Hub.Flags.BossIndex = v end })
S2:Toggle({ Name = "Auto Play Elemental Rush (ธาตุรัช)", Default = false, Callback = function(v) Hub.Flags.ElemRush = v end })
S2:Slider({ Name = "Element Index (ลำดับธาตุ)", Min = 1, Max = 8, Step = 1, Default = 1, Callback = function(v) Hub.Flags.ElemKey = v end })
S2:Toggle({ Name = "Auto Play World Boss (เวิลด์บอส)", Default = false, Callback = function(v) Hub.Flags.WorldBoss = v end })
S2:Toggle({ Name = "Auto Play DPS Dummy (ตุ๊กตา DPS)", Default = false, Callback = function(v) Hub.Flags.Dummy = v end })
S2:Slider({ Name = "Mode Delay (หน่วงระหว่างโหมด)", Min = 1, Max = 30, Step = 1, Default = 5, Suffix = "s", Callback = function(v) Hub.Flags.ModeDelay = v end })
S2:Toggle({ Name = "Auto Retry Battle (เล่นซ้ำเมื่อแพ้)", Default = true, Callback = function(v) Hub.Flags.Retry = v end })
S2:Toggle({ Name = "Auto Exit After Victory (ออกเมื่อชนะ)", Default = false, Callback = function(v) Hub.Flags.ExitOnWin = v end })
S2:Button({ Name = "Auto Farm Boss (ฟาร์มบอสบทที่เลือก)", Callback = function()
    local s = stageIdx(Hub.Flags.Chapter or 1, 5)
    local res = inv(R("Story"), "start", s, Hub.Flags.Diff or 1)
    UI:Notify({ Title = "2K", Text = (res and res.ok) and ("ด่านบอส " .. s) or "ไม่สำเร็จ", Duration = 3 })
end })

-- ---- AUTO FARM ----
local TFarm = UI:Tab("FARM | ฟาร์ม")
local S3 = TFarm:Section("AUTO FARM — ฟาร์มอัตโนมัติ")
S3:Toggle({ Name = "Auto Farm Gems (ฟาร์ม gems)", Desc = "ฟาร์มด่านที่ดีที่สุดเพื่อเก็บ gems", Default = false, Callback = function(v)
    Hub.Flags.BestStage = v
    Hub.Flags.StageFarm = v
end })
S3:Toggle({ Name = "Auto Collect Items (เก็บไอเทม/ของรางวัล)", Default = false, Callback = function(v) Hub.Flags.ClaimAll = v end })
S3:Toggle({ Name = "Auto Farm Best Stage (ฟาร์มด่านสูงสุด)", Default = false, Callback = function(v) Hub.Flags.BestStage = v end })
S3:Button({ Name = "Show Gems Earned (ดู gems ที่ได้)", Callback = function()
    local d = getData()
    UI:Notify({ Title = "Gems", Text = d and ("Gems: " .. tostring(d.gems) .. " | ชนะ: " .. Hub.Wins) or "อ่านข้อมูลไม่ได้", Duration = 4 })
end })

-- ---- HEROES ----
local THero = UI:Tab("HEROES | ฮีโร่")
local S4 = THero:Section("HERO MANAGEMENT — จัดการฮีโร่")
S4:Toggle({ Name = "Auto Equip Best Team (จัดทีมเก่งสุด)", Default = false, Callback = function(v)
    Hub.Flags.AutoTeam = v
    if v then
        local ok = equipBest()
        UI:Notify({ Title = "2K", Text = ok and "จัดทีมเก่งสุดแล้ว" or "จัดทีมไม่สำเร็จ", Duration = 3 })
    end
end })
S4:Toggle({ Name = "Auto Upgrade Heroes (อัปเกรดฮีโร่)", Default = false, Callback = function(v) Hub.Flags.AutoUpgrade = v end })
S4:Button({ Name = "Equip Best Team Now (จัดทีมเลย)", Callback = function()
    local ok = equipBest()
    UI:Notify({ Title = "2K", Text = ok and "จัดทีมเก่งสุดแล้ว" or "จัดทีมไม่สำเร็จ", Duration = 3 })
end })

task.spawn(function()
    while Hub.Running do
        if Hub.Flags.AutoUpgrade then
            pcall(upgradeHeroes)
            task.wait(5)
        else
            task.wait(0.5)
        end
    end
end)

-- ---- SUMMON ----
local TSum = UI:Tab("SUMMON | สุ่ม")
local S5 = TSum:Section("SUMMON SYSTEM — ระบบสุ่มฮีโร่")
S5:Toggle({ Name = "Auto Summon Heroes (สุ่มฮีโร่อัตโนมัติ)", Desc = "เว้นจังหวะ 1.4s กัน rate limit", Default = false, Callback = function(v)
    Hub.Flags.AutoSummon = v
    if v then UI:Notify({ Title = "2K", Text = "เริ่มสุ่มอัตโนมัติ", Duration = 2 }) end
end })
S5:Dropdown({ Name = "Summon Amount (จำนวนต่อครั้ง)", Options = { "1", "50" }, Default = "1", Callback = function(v) Hub.Flags.SummonAmoun
