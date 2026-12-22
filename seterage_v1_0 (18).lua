-- Violence District Hub v3
-- Includes: config system, charge %, anti-jitter ESP pool, FOV without jitter,
--           fast vault (flowstate-like), generator/player state

local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local VirtualInputManager = game:GetService("VirtualInputManager")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local LocalPlayer = Players.LocalPlayer
local Camera = Workspace.CurrentCamera

local CONFIG_FILE = "vd_hub_config.json"

-- ===========================================================================
-- State
-- ===========================================================================
local State = {
    -- Survivor
    AutoParry = false, AutoParryRadius = 30, ParryKey = Enum.KeyCode.Q,
    AutoSkillcheck = false, AutoGenerator = false, AutoHeal = false, GodMode = false,

    -- Movement
    SpeedHack = false, WalkSpeed = 32, JumpPower = 80,
    Noclip = false, AntiFall = false, NoSlow = false,

    -- Fast Vault
    FastVault = false, VaultRange = 10, VaultSpeed = 120,
    VaultMode = "Instant",  -- Instant / Safe
    VaultKey = Enum.KeyCode.Space,

    -- Twist of Fate
    TwistCharge = false, ChargeTime = 3.1, ShowChargePct = true,

    -- Killer
    KillAura = false, KillAuraRange = 12,
    AutoAttack = false, AttackRange = 10,
    HitboxExpand = false, HitboxSize = 2,
    Aimbot = false, AimbotFOV = 200, AimbotSmooth = 0.25, SilentAim = false,

    -- ESP
    ESP = false,
    ESPKiller = true, ESPSurvivor = true,
    ESPGenerator = true, ESPPallet = true, ESPHook = true,
    ESPWindow = true, ESPExit = true,
    ESPBox = true, ESPName = true, ESPDistance = true,
    ESPState = true,
    ESPColorKiller = Color3.fromRGB(255, 60, 60),
    ESPColorSurvivor = Color3.fromRGB(60, 255, 60),
    ESPColorGenerator = Color3.fromRGB(255, 200, 60),
    ESPColorPallet = Color3.fromRGB(100, 200, 255),
    ESPColorHook = Color3.fromRGB(255, 100, 200),
    ESPColorExit = Color3.fromRGB(100, 255, 100),
    ESPColorWindow = Color3.fromRGB(200, 200, 100),

    -- Misc
    Fullbright = false, FPSBoost = false, AntiAFK = false,
    FakeName = false, FakeNameValue = "Player",
    CameraFOV = false, CameraFOVValue = 90,

    -- Internal (not saved)
    _parryCooldown = 0, _repairing = false, _skillcheckLast = 0,
    _vaultCooldown = 0, _chargeLock = false,
}

-- ===========================================================================
-- Helpers
-- ===========================================================================
local function getChar() return LocalPlayer.Character end
local function getHRP()
    local c = getChar(); return c and c:FindFirstChild("HumanoidRootPart")
end
local function getHum()
    local c = getChar(); return c and c:FindFirstChildOfClass("Humanoid")
end
local function alive()
    local h = getHum(); return h and h.Health > 0
end
local function dist(a, b)
    if not a or not b then return math.huge end
    return (a - b).Magnitude
end

local function getKiller()
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer and p.Team and p.Team.Name:lower():find("killer") then
            return p
        end
    end
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer and p.Character then
            if p.Character:FindFirstChild("Killer") or p:FindFirstChild("IsKiller") then
                return p
            end
        end
    end
end

local function getSurvivors()
    local list = {}
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer and p.Character then
            local isK = p.Team and p.Team.Name:lower():find("killer")
            if not isK then table.insert(list, p) end
        end
    end
    return list
end

-- ===========================================================================
-- Input
-- ===========================================================================
local function sendKey(down, code)
    if keypress and keyrelease then
        local ok = pcall(function()
            if down then keypress(code) else keyrelease(code) end
        end)
        if ok then return end
    end
    pcall(function()
        VirtualInputManager:SendKeyEvent(down, code, false, game)
    end)
end

local function pressKey(code, hold)
    hold = hold or 0.05
    sendKey(true, code)
    task.wait(hold)
    sendKey(false, code)
end

local function rmbDown()
    if mouse2press and pcall(mouse2press) then return true end
    if pcall(function()
        VirtualInputManager:SendMouseButtonEvent(0, 0, 1, true, game, 0)
    end) then return true end
    pcall(function()
        UserInputService:SendMouseButtonEvent(0, 0, Enum.UserInputType.MouseButton2, true, game, 0)
    end)
    return false
end

local function rmbUp()
    if mouse2release and pcall(mouse2release) then return true end
    if pcall(function()
        VirtualInputManager:SendMouseButtonEvent(0, 0, 1, false, game, 0)
    end) then return true end
    pcall(function()
        UserInputService:SendMouseButtonEvent(0, 0, Enum.UserInputType.MouseButton2, false, game, 0)
    end)
    return false
end

-- ===========================================================================
-- Charge tracking (percentage)
-- ===========================================================================
local charge = {
    scriptActive = false, scriptStart = 0,
    manualActive = false, manualStart = 0,
    percentage = 0, charged = false,
}

UserInputService.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton2 then
        if not charge.scriptActive and not charge.manualActive and not charge.charged then
            charge.manualActive = true
            charge.manualStart = os.clock()
        end
    elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
        charge.charged = false
        charge.percentage = 0
        charge.scriptActive = false
        charge.manualActive = false
    end
end)

UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton2 and charge.manualActive then
        local elapsed = os.clock() - charge.manualStart
        charge.percentage = math.min(elapsed / State.ChargeTime * 100, 100)
        if charge.percentage >= 100 then charge.charged = true end
        charge.manualActive = false
    end
end)

local function getChargePercent()
    if charge.scriptActive then
        local el = os.clock() - charge.scriptStart
        return math.min(el / State.ChargeTime * 100, 100)
    elseif charge.manualActive then
        local el = os.clock() - charge.manualStart
        return math.min(el / State.ChargeTime * 100, 100)
    elseif charge.charged then
        return 100
    else
        return charge.percentage
    end
end

local function findTwistTool()
    local c = getChar()
    if not c then return nil end
    local tool = c:FindFirstChildOfClass("Tool")
    if not tool then return nil end
    local n = tool.Name:lower()
    if n:find("twist") or n:find("revolver") then return tool end
end

local function startTwistCharge()
    if not State.TwistCharge then return end
    if State._chargeLock then return end
    if not findTwistTool() then return end

    State._chargeLock = true
    task.spawn(function()
        charge.scriptActive = true
        charge.scriptStart = os.clock()
        charge.manualActive = false
        rmbDown()
        task.wait(State.ChargeTime)
        rmbUp()
        local el = os.clock() - charge.scriptStart
        charge.percentage = math.min(el / State.ChargeTime * 100, 100)
        charge.charged = charge.percentage >= 100
        charge.scriptActive = false
        task.wait(0.3)
        State._chargeLock = false
    end)
end

-- ===========================================================================
-- Auto Parry
-- ===========================================================================
local function tryParry()
    if os.clock() - State._parryCooldown < 0.25 then return end
    local k = getKiller()
    if not k or not k.Character then return end
    local khrp = k.Character:FindFirstChild("HumanoidRootPart")
    local hrp = getHRP()
    if not khrp or not hrp then return end
    if dist(hrp.Position, khrp.Position) <= State.AutoParryRadius then
        State._parryCooldown = os.clock()
        pressKey(State.ParryKey)
    end
end

-- ===========================================================================
-- Skillcheck detection
-- ===========================================================================
local function findSkillcheck()
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    if not pg then return nil end
    for _, d in ipairs(pg:GetDescendants()) do
        if d:IsA("GuiObject") and d.Visible then
            local n = (d.Name or ""):lower()
            if n:find("skillcheck") or n:find("skill_check")
               or n:find("qte") or n:find("minigame") then
                return d
            end
        end
    end
    for _, d in ipairs(pg:GetDescendants()) do
        if d:IsA("TextLabel") and d.Visible then
            local t = (d.Text or ""):lower()
            if t == "great" or t == "good" or t == "perfect" then
                return d.Parent
            end
        end
    end
end

local function handleSkillcheck()
    if not State.AutoSkillcheck then return end
    local sc = findSkillcheck()
    if not sc then return end
    local now = os.clock()
    if now - State._skillcheckLast < 0.35 then return end
    State._skillcheckLast = now
    task.spawn(function()
        task.wait(0.1)
        pressKey(Enum.KeyCode.Space)
    end)
end

local function findNearestGeneratorPrompt(hrp)
    local nearest, nearestDist = nil, math.huge
    for _, d in ipairs(Workspace:GetDescendants()) do
        if d:IsA("ProximityPrompt") and d.Enabled then
            local parent = d.Parent
            if parent and parent:IsA("BasePart") then
                local n = (parent.Name or ""):lower()
                local pn = parent.Parent and parent.Parent.Name and parent.Parent.Name:lower() or ""
                if n:find("gen") or n:find("repair") or pn:find("gen") or pn:find("repair") then
                    local dd = dist(hrp.Position, parent.Position)
                    if dd < nearestDist and dd < 15 then
                        nearestDist = dd
                        nearest = d
                    end
                end
            end
        end
    end
    return nearest
end

local function autoGenerator()
    if not State.AutoGenerator then return end
    local hrp = getHRP()
    if not hrp then return end
    local prompt = findNearestGeneratorPrompt(hrp)
    if not prompt then State._repairing = false; return end
    if not State._repairing then
        pressKey(Enum.KeyCode.E, 0.08)
        State._repairing = true
        task.wait(0.15)
    end
    local sc = findSkillcheck()
    if sc and os.clock() - State._skillcheckLast > 0.35 then
        State._skillcheckLast = os.clock()
        task.spawn(function()
            task.wait(0.1)
            pressKey(Enum.KeyCode.Space)
        end)
    end
end

-- ===========================================================================
-- Fast Vault (flowstate-like — works from any state/facing)
-- ===========================================================================
local function findVaultObject(hrp)
    local nearest, nearestDist = nil, math.huge
    for _, d in ipairs(Workspace:GetDescendants()) do
        if d:IsA("BasePart") then
            local n = (d.Name or ""):lower()
            local pn = d.Parent and d.Parent.Name and d.Parent.Name:lower() or ""
            if n:find("window") or n:find("vault") or n:find("pallet")
               or pn:find("window") or pn:find("vault") then
                local dd = dist(hrp.Position, d.Position)
                if dd < nearestDist and dd <= State.VaultRange then
                    nearestDist = dd
                    nearest = d
                end
            end
        end
    end
    return nearest
end

local function tryFastVault()
    if not State.FastVault then return end
    if os.clock() - State._vaultCooldown < 1.2 then return end
    local h = getHum()
    local hrp = getHRP()
    if not h or not hrp then return end
    local vaultObj = findVaultObject(hrp)
    if not vaultObj then return end

    local st = h:GetState()
    if st == Enum.HumanoidStateType.Jumping or st == Enum.HumanoidStateType.Freefall then
        return
    end

    State._vaultCooldown = os.clock()

    if State.VaultMode == "Instant" then
        -- Teleport past the vault, preserving rotation
        local dir = vaultObj.Position - hrp.Position
        dir = Vector3.new(dir.X, 0, dir.Z)
        if dir.Magnitude < 0.1 then
            dir = hrp.CFrame.LookVector
        else
            dir = dir.Unit
        end
        local exitPos = vaultObj.Position + dir * 6
        exitPos = Vector3.new(exitPos.X, hrp.Position.Y, exitPos.Z)

        local params = RaycastParams.new()
        params.FilterDescendantsInstances = { getChar() }
        params.FilterType = Enum.RaycastFilterType.Exclude
        local ray = Workspace:Raycast(hrp.Position, exitPos - hrp.Position, params)
        if ray then
            exitPos = hrp.Position + dir * math.max(ray.Distance - 2, 3)
        end

        hrp.CFrame = CFrame.new(exitPos) * (hrp.CFrame - hrp.CFrame.Position)
    else
        -- Safe mode: face vault + press key
        local dir = vaultObj.Position - hrp.Position
        dir = Vector3.new(dir.X, 0, dir.Z).Unit
        hrp.CFrame = CFrame.new(hrp.Position, hrp.Position + dir)
        task.wait(0.03)
        pressKey(State.VaultKey, 0.1)
    end

    task.spawn(function()
        local old = h.WalkSpeed
        h.WalkSpeed = State.VaultSpeed
        task.wait(0.4)
        if h and h.Parent then h.WalkSpeed = old end
    end)
end

-- ===========================================================================
-- God mode / heal / unhook / escape
-- ===========================================================================
local function applyGodMode()
    if not State.GodMode then return end
    local h = getHum()
    if h then
        h.Health = h.MaxHealth
        h:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
    end
end

local function applyAutoHeal()
    if not State.AutoHeal then return end
    local h = getHum()
    if h and h.Health < h.MaxHealth then h.Health = h.MaxHealth end
end

-- ===========================================================================
-- Movement
-- ===========================================================================
local function applyMovement()
    local h = getHum()
    if not h then return end
    if State.SpeedHack then
        h.WalkSpeed = State.WalkSpeed
        h.JumpPower = State.JumpPower
    end
    if State.Noclip then
        local c = getChar()
        if c then
            for _, p in ipairs(c:GetDescendants()) do
                if p:IsA("BasePart") then p.CanCollide = false end
            end
        end
    end
    if State.AntiFall then
        h:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
        h:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
    end
    if State.NoSlow and h.WalkSpeed < 16 then h.WalkSpeed = 16 end
end

-- ===========================================================================
-- Killer
-- ===========================================================================
local function killAura()
    if not State.KillAura then return end
    local hrp = getHRP()
    if not hrp then return end
    for _, p in ipairs(getSurvivors()) do
        if p.Character then
            local thrp = p.Character:FindFirstChild("HumanoidRootPart")
            if thrp and dist(hrp.Position, thrp.Position) <= State.KillAuraRange then
                local c = getChar()
                local tool = c and c:FindFirstChildOfClass("Tool")
                if tool then pcall(function() tool:Activate() end)
                else pressKey(Enum.KeyCode.E) end
            end
        end
    end
end

local function killerAutoAttack()
    if not State.AutoAttack then return end
    local hrp = getHRP()
    if not hrp then return end
    local best, bestDist = nil, math.huge
    for _, p in ipairs(getSurvivors()) do
        if p.Character then
            local thrp = p.Character:FindFirstChild("HumanoidRootPart")
            if thrp then
                local d = dist(hrp.Position, thrp.Position)
                if d < bestDist then bestDist = d; best = p end
            end
        end
    end
    if best and bestDist <= State.AttackRange then
        local c = getChar()
        local tool = c and c:FindFirstChildOfClass("Tool")
        if tool then pcall(function() tool:Activate() end) end
    end
end

local function applyHitbox()
    if not State.HitboxExpand then return end
    local c = getChar()
    if not c then return end
    for _, p in ipairs(c:GetDescendants()) do
        if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then
            p.Size = Vector3.new(State.HitboxSize, State.HitboxSize, State.HitboxSize)
        end
    end
end

local function getTargetPart()
    local hrp = getHRP()
    if not hrp then return nil end
    local best, bestDist = nil, math.huge
    for _, p in ipairs(getSurvivors()) do
        if p.Character then
            local part = p.Character:FindFirstChild("HumanoidRootPart")
            if part then
                local d = dist(hrp.Position, part.Position)
                if d < bestDist then bestDist = d; best = part end
            end
        end
    end
    return best, bestDist
end

local function applyAimbot()
    if not State.Aimbot then return end
    local target, d = getTargetPart()
    if not target or d > State.AimbotFOV then return end
    local goal = CFrame.new(Camera.CFrame.Position, target.Position)
    Camera.CFrame = Camera.CFrame:Lerp(goal, State.AimbotSmooth)
end

local function applySilentAim()
    if not State.SilentAim then return end
    local target = getTargetPart()
    if not target then return end
    local c = getChar()
    local tool = c and c:FindFirstChildOfClass("Tool")
    if tool and tool:FindFirstChild("Handle") then
        tool.Handle.CFrame = CFrame.new(tool.Handle.Position, target.Position)
    end
end

-- ===========================================================================
-- ESP pool (persistent Drawings, dedup by model, outlines)
-- ===========================================================================
local espPool = {}
local espSeen = {}
local espFrame = 0

local function ensureBox(key, pos, size, color)
    local outline = espPool[key .. "_o"]
    if not outline then
        outline = Drawing.new("Square")
        outline.Filled = false
        outline.Thickness = 4
        outline.Color = Color3.new(0, 0, 0)
        espPool[key .. "_o"] = outline
    end
    outline.Position = pos
    outline.Size = size
    outline.Visible = true
    espSeen[key .. "_o"] = espFrame

    local border = espPool[key .. "_b"]
    if not border then
        border = Drawing.new("Square")
        border.Filled = false
        border.Thickness = 2
        espPool[key .. "_b"] = border
    end
    border.Color = color
    border.Position = pos
    border.Size = size
    border.Visible = true
    espSeen[key .. "_b"] = espFrame

    local fill = espPool[key .. "_f"]
    if not fill then
        fill = Drawing.new("Square")
        fill.Filled = true
        fill.Transparency = 0.85
        espPool[key .. "_f"] = fill
    end
    fill.Color = color
    fill.Position = pos
    fill.Size = size
    fill.Visible = true
    espSeen[key .. "_f"] = espFrame
end

local function ensureText(key, pos, text, color, size)
    local o = espPool[key]
    if not o then
        o = Drawing.new("Text")
        o.Center = true
        o.Outline = true
        o.OutlineColor = Color3.new(0, 0, 0)
        espPool[key] = o
    end
    o.Text = text
    o.Color = color
    o.Size = size or 13
    o.Position = pos
    o.Visible = true
    espSeen[key] = espFrame
end

local function sweepESP()
    for key, o in pairs(espPool) do
        local seen = espSeen[key] or 0
        if espFrame - seen > 30 then
            pcall(function() o:Remove() end)
            espPool[key] = nil
            espSeen[key] = nil
        elseif espFrame - seen > 0 then
            o.Visible = false
        end
    end
end

-- Player state text
local function getPlayerState(plr)
    if not plr.Character then return "none" end
    local h = plr.Character:FindFirstChildOfClass("Humanoid")
    if not h then return "none" end
    local hp, maxHp = math.floor(h.Health), math.floor(h.MaxHealth)
    if hp <= 0 then return "DEAD" end
    if h.PlatformStand then return "HOOKED " .. hp .. "/" .. maxHp end
    if hp < maxHp then return "HURT " .. hp .. "/" .. maxHp end
    return "OK " .. hp .. "/" .. maxHp
end

-- Generator state (best-effort)
local function getGeneratorState(part)
    for _, attr in ipairs({"Progress", "RepairProgress", "Percentage", "Completed", "Repaired"}) do
        local v = part:GetAttribute(attr)
        if v ~= nil then return attr .. ":" .. tostring(v) end
    end
    for _, d in ipairs(part:GetDescendants()) do
        if d:IsA("NumberValue") or d:IsA("IntValue") then
            local n = (d.Name or ""):lower()
            if n:find("progress") or n:find("repair") or n:find("percent") then
                return "P:" .. tostring(d.Value)
            end
        end
    end
    for _, d in ipairs(part:GetDescendants()) do
        if d:IsA("ProximityPrompt") and d.Enabled then return "Active" end
    end
    return ""
end

-- Scan (cached every 0.3s), dedup by model
local scanCache = { last = 0, gens = {}, pallets = {}, hooks = {}, windows = {}, exits = {} }
local function rescan()
    if os.clock() - scanCache.last < 0.3 then return end
    scanCache.last = os.clock()
    scanCache.gens, scanCache.pallets, scanCache.hooks, scanCache.windows, scanCache.exits = {}, {}, {}, {}, {}
    for _, d in ipairs(Workspace:GetDescendants()) do
        if d:IsA("BasePart") then
            local n = (d.Name or ""):lower()
            local pn = d.Parent and d.Parent.Name and d.Parent.Name:lower() or ""
            local full = n .. " " .. pn
            if full:find("gen") or full:find("repair") then
                table.insert(scanCache.gens, d)
            elseif full:find("pallet") then
                table.insert(scanCache.pallets, d)
            elseif full:find("hook") then
                table.insert(scanCache.hooks, d)
            elseif full:find("window") or full:find("vault") then
                table.insert(scanCache.windows, d)
            elseif full:find("exit") or full:find("escape") or full:find("gate") then
                table.insert(scanCache.exits, d)
            end
        end
    end
end

local function drawPlayerESP(plr, color)
    if not plr.Character then return end
    local head = plr.Character:FindFirstChild("Head")
    local hrp = plr.Character:FindFirstChild("HumanoidRootPart")
    if not head or not hrp then return end
    local pos, on = Camera:WorldToViewportPoint(head.Position)
    if not on then return end

    local key = "plr_" .. plr.Name
    if State.ESPBox then
        ensureBox(key, Vector2.new(pos.X - 25, pos.Y - 55), Vector2.new(50, 75), color)
    end
    if State.ESPName then
        ensureText(key .. "_n", Vector2.new(pos.X, pos.Y - 70), plr.Name, color, 14)
    end
    if State.ESPDistance then
        local lhrp = getHRP()
        if lhrp then
            local d = math.floor(dist(lhrp.Position, hrp.Position))
            ensureText(key .. "_d", Vector2.new(pos.X, pos.Y - 55), d .. "m", color, 12)
        end
    end
    if State.ESPState then
        ensureText(key .. "_s", Vector2.new(pos.X, pos.Y + 20), getPlayerState(plr), color, 11)
    end
end

local function drawObjectESP(part, color, label, key, extra)
    local pos, on = Camera:WorldToViewportPoint(part.Position)
    if not on then return end
    local txt = label
    if extra and extra ~= "" then txt = label .. " | " .. extra end
    ensureText(key, Vector2.new(pos.X, pos.Y), txt, color, 12)
end

local function drawListDedup(list, color, label, extraFn)
    local seen = {}
    for _, d in ipairs(list) do
        local model = d:FindFirstAncestorOfClass("Model") or d
        if not seen[model] then
            seen[model] = true
            local extra = extraFn and extraFn(d) or nil
            drawObjectESP(d, color, label, "obj_" .. model:GetDebugId(), extra)
        end
    end
end

local function updateESP()
    espFrame = espFrame + 1
    if not State.ESP then sweepESP(); return end
    rescan()

    if State.ESPKiller then
        local k = getKiller()
        if k then drawPlayerESP(k, State.ESPColorKiller) end
    end
    if State.ESPSurvivor then
        for _, p in ipairs(getSurvivors()) do
            drawPlayerESP(p, State.ESPColorSurvivor)
        end
    end

    if State.ESPGenerator then
        drawListDedup(scanCache.gens, State.ESPColorGenerator, "Generator", getGeneratorState)
    end
    if State.ESPPallet then
        drawListDedup(scanCache.pallets, State.ESPColorPallet, "Pallet")
    end
    if State.ESPHook then
        drawListDedup(scanCache.hooks, State.ESPColorHook, "Hook")
    end
    if State.ESPWindow then
        drawListDedup(scanCache.windows, State.ESPColorWindow, "Window")
    end
    if State.ESPExit then
        drawListDedup(scanCache.exits, State.ESPColorExit, "Exit")
    end

    sweepESP()
end

-- ===========================================================================
-- Charge percentage display
-- ===========================================================================
local chargeText = Drawing.new("Text")
chargeText.Visible = false
chargeText.Center = true
chargeText.Outline = true
chargeText.Size = 22
chargeText.Position = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y - 100)

local function updateChargeDisplay()
    if not State.ShowChargePct or not findTwistTool() then
        chargeText.Visible = false
        return
    end
    local pct = getChargePercent()
    chargeText.Visible = true
    if charge.charged then
        chargeText.Text = "Charge: 100% READY"
        chargeText.Color = Color3.fromRGB(0, 255, 0)
    else
        chargeText.Text = string.format("Charge: %.0f%%", pct)
        chargeText.Color = pct >= 100 and Color3.fromRGB(0, 255, 0) or Color3.fromRGB(255, 200, 0)
    end
    chargeText.Position = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y - 100)
end

-- ===========================================================================
-- Misc
-- ===========================================================================
local function applyFullbright()
    if State.Fullbright then
        Lighting.Brightness = 2
        Lighting.GlobalShadows = false
    end
end

local function applyFPSBoost()
    settings().Rendering.QualityLevel = State.FPSBoost and Enum.QualityLevel.Level01 or Enum.QualityLevel.Automatic
end

local afkConn = nil
local function applyAntiAFK()
    if State.AntiAFK and not afkConn then
        afkConn = LocalPlayer.Idled:Connect(function()
            local vu = game:GetService("VirtualUser")
            vu:Button2Down(Vector2.new(0,0), Workspace.CurrentCamera.CFrame)
            task.wait(1)
            vu:Button2Up(Vector2.new(0,0), Workspace.CurrentCamera.CFrame)
        end)
    elseif not State.AntiAFK and afkConn then
        afkConn:Disconnect(); afkConn = nil
    end
end

local function applyFakeName()
    if not State.FakeName then return end
    local c = getChar()
    if not c then return end
    local head = c:FindFirstChild("Head")
    if head and not head:FindFirstChild("FakeName") then
        local bb = Instance.new("BillboardGui")
        bb.Name = "FakeName"
        bb.Size = UDim2.new(0, 100, 0, 30)
        bb.Adornee = head
        bb.AlwaysOnTop = true
        bb.Parent = head
        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1,0,1,0)
        lbl.BackgroundTransparency = 1
        lbl.Text = State.FakeNameValue
        lbl.TextColor3 = Color3.new(1,1,1)
        lbl.TextStrokeTransparency = 0
        lbl.Parent = bb
    end
end

-- FOV — anti-jitter via BindToRenderStep, only when toggle is ON
RunService:BindToRenderStep("VDHub_FOV", Enum.RenderPriority.Camera.Value + 1, function()
    if State.CameraFOV then
        Camera.FieldOfView = State.CameraFOVValue
    end
end)

-- ===========================================================================
-- Config system
-- ===========================================================================
local function serialize()
    local d = {}
    for k, v in pairs(State) do
        if type(k) == "string" and not k:find("^_") then
            if typeof(v) == "Color3" then
                d[k] = { _t = "Color3", r = v.R, g = v.G, b = v.B }
            elseif typeof(v) == "EnumItem" then
                d[k] = { _t = "Enum", e = tostring(v.EnumType), n = v.Name }
            elseif type(v) == "number" or type(v) == "boolean" or type(v) == "string" then
                d[k] = v
            end
        end
    end
    return d
end

local function saveConfig()
    if not writefile then return end
    pcall(function()
        writefile(CONFIG_FILE, HttpService:JSONEncode(serialize()))
    end)
end

local function loadConfig()
    if not readfile or not isfile then return false end
    if not isfile(CONFIG_FILE) then return false end
    local ok, data = pcall(function()
        return HttpService:JSONDecode(readfile(CONFIG_FILE))
    end)
    if not ok or type(data) ~= "table" then return false end
    for k, v in pairs(data) do
        if type(v) == "table" and v._t == "Color3" then
            State[k] = Color3.new(v.r, v.g, v.b)
        elseif type(v) == "table" and v._t == "Enum" then
            local e = Enum[v.e]
            if e then State[k] = e[v.n] end
        else
            State[k] = v
        end
    end
    return true
end

local function applyAllFromState()
    applyFullbright()
    applyFPSBoost()
    applyAntiAFK()
    if State.FakeName then applyFakeName() end
end

-- Auto-save loop
task.spawn(function()
    local lastHash = ""
    while task.wait(3) do
        local ok, hash = pcall(function()
            return HttpService:JSONEncode(serialize())
        end)
        if ok and hash ~= lastHash then
            lastHash = hash
            saveConfig()
        end
    end
end)

-- ===========================================================================
-- Load config BEFORE creating UI
-- ===========================================================================
loadConfig()

-- ===========================================================================
-- Main loop
-- ===========================================================================
local function onFrame()
    if not alive() then return end

    startTwistCharge()
    if State.AutoParry then tryParry() end
    if State.AutoSkillcheck then handleSkillcheck() end
    if State.AutoGenerator then autoGenerator() end
    if State.AutoHeal then applyAutoHeal() end
    if State.GodMode then applyGodMode() end
    if State.FastVault then tryFastVault() end

    applyMovement()
    if State.KillAura then killAura() end
    if State.AutoAttack then killerAutoAttack() end
    if State.HitboxExpand then applyHitbox() end
    applyAimbot()
    applySilentAim()
    updateESP()
    updateChargeDisplay()
end

RunService.RenderStepped:Connect(onFrame)

LocalPlayer.CharacterAdded:Connect(function()
    State._chargeLock = false
    State._repairing = false
    State._vaultCooldown = 0
    State._skillcheckLast = 0
end)

-- Apply settings loaded from config
applyAllFromState()

-- ===========================================================================
-- UI
-- ===========================================================================
local Window = Rayfield:CreateWindow({
    Name = "Violence District Hub v3",
    LoadingTitle = "Loading...",
    LoadingSubtitle = "Config + charge % + anti-jitter ESP",
    ConfigurationSaving = { Enabled = false },
    KeySystem = false,
})

-- Survivor
local STab = Window:CreateTab("Survivor", "shield")
STab:CreateSection("Twist of Fate")
STab:CreateToggle({ Name = "Auto Charge (100% persists)", CurrentValue = State.TwistCharge, Flag = "TwistCharge", Callback = function(v) State.TwistCharge = v end })
STab:CreateSlider({ Name = "Charge Hold Time", Range = {2.8, 3.5}, Increment = 0.1, Suffix = " sec", CurrentValue = State.ChargeTime, Flag = "ChargeTime", Callback = function(v) State.ChargeTime = v end })
STab:CreateToggle({ Name = "Show Charge %", CurrentValue = State.ShowChargePct, Flag = "ShowChargePct", Callback = function(v) State.ShowChargePct = v end })

STab:CreateSection("Combat")
STab:CreateToggle({ Name = "Auto Parry", CurrentValue = State.AutoParry, Flag = "AutoParry", Callback = function(v) State.AutoParry = v end })
STab:CreateSlider({ Name = "Parry Radius", Range = {5, 80}, Increment = 1, Suffix = " studs", CurrentValue = State.AutoParryRadius, Flag = "AutoParryRadius", Callback = function(v) State.AutoParryRadius = v end })
STab:CreateKeybind({ Name = "Parry Key", CurrentKeybind = "Q", HoldToInteract = false, Flag = "ParryKey", Callback = function(k) State.ParryKey = k end })

STab:CreateSection("Generator")
STab:CreateToggle({ Name = "Auto Generator + Skillcheck", CurrentValue = State.AutoGenerator, Flag = "AutoGenerator", Callback = function(v) State.AutoGenerator = v end })
STab:CreateToggle({ Name = "Auto Skillcheck (standalone)", CurrentValue = State.AutoSkillcheck, Flag = "AutoSkillcheck", Callback = function(v) State.AutoSkillcheck = v end })

STab:CreateSection("Fast Vault")
STab:CreateToggle({ Name = "Fast Vault (flowstate)", CurrentValue = State.FastVault, Flag = "FastVault", Callback = function(v) State.FastVault = v end })
STab:CreateDropdown({ Name = "Vault Mode", Options = {"Instant", "Safe"}, CurrentOption = {State.VaultMode}, Flag = "VaultMode", Callback = function(opt) State.VaultMode = opt[1] end })
STab:CreateSlider({ Name = "Vault Range", Range = {4, 20}, Increment = 1, Suffix = " studs", CurrentValue = State.VaultRange, Flag = "VaultRange", Callback = function(v) State.VaultRange = v end })
STab:CreateSlider({ Name = "Vault Speed Boost", Range = {60, 250}, Increment = 5, CurrentValue = State.VaultSpeed, Flag = "VaultSpeed", Callback = function(v) State.VaultSpeed = v end })

STab:CreateSection("Utility")
STab:CreateToggle({ Name = "God Mode", CurrentValue = State.GodMode, Flag = "GodMode", Callback = function(v) State.GodMode = v end })
STab:CreateToggle({ Name = "Auto Heal", CurrentValue = State.AutoHeal, Flag = "AutoHeal", Callback = function(v) State.AutoHeal = v end })

-- Killer
local KTab = Window:CreateTab("Killer", "sword")
KTab:CreateToggle({ Name = "Kill Aura", CurrentValue = State.KillAura, Flag = "KillAura", Callback = function(v) State.KillAura = v end })
KTab:CreateSlider({ Name = "Kill Aura Range", Range = {5, 40}, Increment = 1, Suffix = " studs", CurrentValue = State.KillAuraRange, Flag = "KillAuraRange", Callback = function(v) State.KillAuraRange = v end })
KTab:CreateToggle({ Name = "Auto Attack", CurrentValue = State.AutoAttack, Flag = "AutoAttack", Callback = function(v) State.AutoAttack = v end })
KTab:CreateSlider({ Name = "Attack Range", Range = {3, 25}, Increment = 1, Suffix = " studs", CurrentValue = State.AttackRange, Flag = "AttackRange", Callback = function(v) State.AttackRange = v end })
KTab:CreateToggle({ Name = "Hitbox Expander", CurrentValue = State.HitboxExpand, Flag = "HitboxExpand", Callback = function(v) State.HitboxExpand = v end })
KTab:CreateSlider({ Name = "Hitbox Size", Range = {1, 6}, Increment = 0.5, CurrentValue = State.HitboxSize, Flag = "HitboxSize", Callback = function(v) State.HitboxSize = v end })
KTab:CreateSection("Aim")
KTab:CreateToggle({ Name = "Aimbot", CurrentValue = State.Aimbot, Flag = "Aimbot", Callback = function(v) State.Aimbot = v end })
KTab:CreateSlider({ Name = "Aimbot FOV", Range = {50, 600}, Increment = 10, CurrentValue = State.AimbotFOV, Flag = "AimbotFOV", Callback = function(v) State.AimbotFOV = v end })
KTab:CreateSlider({ Name = "Smoothness", Range = {0.05, 1}, Increment = 0.05, CurrentValue = State.AimbotSmooth, Flag = "AimbotSmooth", Callback = function(v) State.AimbotSmooth = v end })
KTab:CreateToggle({ Name = "Silent Aim", CurrentValue = State.SilentAim, Flag = "SilentAim", Callback = function(v) State.SilentAim = v end })

-- ESP
local ETab = Window:CreateTab("ESP", "eye")
ETab:CreateToggle({ Name = "Enable ESP", CurrentValue = State.ESP, Flag = "ESP", Callback = function(v) State.ESP = v end })
ETab:CreateSection("Entities")
ETab:CreateToggle({ Name = "Killer", CurrentValue = State.ESPKiller, Flag = "ESPKiller", Callback = function(v) State.ESPKiller = v end })
ETab:CreateToggle({ Name = "Survivor", CurrentValue = State.ESPSurvivor, Flag = "ESPSurvivor", Callback = function(v) State.ESPSurvivor = v end })
ETab:CreateSection("Objects")
ETab:CreateToggle({ Name = "Generators", CurrentValue = State.ESPGenerator, Flag = "ESPGenerator", Callback = function(v) State.ESPGenerator = v end })
ETab:CreateToggle({ Name = "Pallets", CurrentValue = State.ESPPallet, Flag = "ESPPallet", Callback = function(v) State.ESPPallet = v end })
ETab:CreateToggle({ Name = "Hooks", CurrentValue = State.ESPHook, Flag = "ESPHook", Callback = function(v) State.ESPHook = v end })
ETab:CreateToggle({ Name = "Windows", CurrentValue = State.ESPWindow, Flag = "ESPWindow", Callback = function(v) State.ESPWindow = v end })
ETab:CreateToggle({ Name = "Exits", CurrentValue = State.ESPExit, Flag = "ESPExit", Callback = function(v) State.ESPExit = v end })
ETab:CreateSection("Display")
ETab:CreateToggle({ Name = "Boxes", CurrentValue = State.ESPBox, Flag = "ESPBox", Callback = function(v) State.ESPBox = v end })
ETab:CreateToggle({ Name = "Names", CurrentValue = State.ESPName, Flag = "ESPName", Callback = function(v) State.ESPName = v end })
ETab:CreateToggle({ Name = "Distance", CurrentValue = State.ESPDistance, Flag = "ESPDistance", Callback = function(v) State.ESPDistance = v end })
ETab:CreateToggle({ Name = "Player/Gen State", CurrentValue = State.ESPState, Flag = "ESPState", Callback = function(v) State.ESPState = v end })
ETab:CreateSection("Colors")
ETab:CreateColorPicker({ Name = "Killer", Color = State.ESPColorKiller, Flag = "ESPColorKiller", Callback = function(v) State.ESPColorKiller = v end })
ETab:CreateColorPicker({ Name = "Survivor", Color = State.ESPColorSurvivor, Flag = "ESPColorSurvivor", Callback = function(v) State.ESPColorSurvivor = v end })
ETab:CreateColorPicker({ Name = "Generator", Color = State.ESPColorGenerator, Flag = "ESPColorGenerator", Callback = function(v) State.ESPColorGenerator = v end })
ETab:CreateColorPicker({ Name = "Pallet", Color = State.ESPColorPallet, Flag = "ESPColorPallet", Callback = function(v) State.ESPColorPallet = v end })
ETab:CreateColorPicker({ Name = "Hook", Color = State.ESPColorHook, Flag = "ESPColorHook", Callback = function(v) State.ESPColorHook = v end })
ETab:CreateColorPicker({ Name = "Exit", Color = State.ESPColorExit, Flag = "ESPColorExit", Callback = function(v) State.ESPColorExit = v end })
ETab:CreateColorPicker({ Name = "Window", Color = State.ESPColorWindow, Flag = "ESPColorWindow", Callback = function(v) State.ESPColorWindow = v end })

-- Misc
local MTab = Window:CreateTab("Misc", "settings")
MTab:CreateSection("Movement")
MTab:CreateToggle({ Name = "Speed Hack", CurrentValue = State.SpeedHack, Flag = "SpeedHack", Callback = function(v) State.SpeedHack = v end })
MTab:CreateSlider({ Name = "WalkSpeed", Range = {16, 150}, Increment = 2, CurrentValue = State.WalkSpeed, Flag = "WalkSpeed", Callback = function(v) State.WalkSpeed = v end })
MTab:CreateSlider({ Name = "JumpPower", Range = {50, 200}, Increment = 5, CurrentValue = State.JumpPower, Flag = "JumpPower", Callback = function(v) State.JumpPower = v end })
MTab:CreateToggle({ Name = "Noclip", CurrentValue = State.Noclip, Flag = "Noclip", Callback = function(v) State.Noclip = v end })
MTab:CreateToggle({ Name = "Anti Fall / Ragdoll", CurrentValue = State.AntiFall, Flag = "AntiFall", Callback = function(v) State.AntiFall = v end })
MTab:CreateToggle({ Name = "No Slowdown", CurrentValue = State.NoSlow, Flag = "NoSlow", Callback = function(v) State.NoSlow = v end })

MTab:CreateSection("Visuals")
MTab:CreateToggle({ Name = "Fullbright", CurrentValue = State.Fullbright, Flag = "Fullbright", Callback = function(v) State.Fullbright = v; applyFullbright() end })
MTab:CreateToggle({ Name = "FPS Boost", CurrentValue = State.FPSBoost, Flag = "FPSBoost", Callback = function(v) State.FPSBoost = v; applyFPSBoost() end })
MTab:CreateToggle({ Name = "Camera FOV (anti-jitter)", CurrentValue = State.CameraFOV, Flag = "CameraFOV", Callback = function(v) State.CameraFOV = v end })
MTab:CreateSlider({ Name = "FOV Value", Range = {50, 130}, Increment = 1, CurrentValue = State.CameraFOVValue, Flag = "CameraFOVValue", Callback = function(v) State.CameraFOVValue = v end })

MTab:CreateSection("Other")
MTab:CreateToggle({ Name = "Anti AFK", CurrentValue = State.AntiAFK, Flag = "AntiAFK", Callback = function(v) State.AntiAFK = v; applyAntiAFK() end })
MTab:CreateToggle({ Name = "Fake Name", CurrentValue = State.FakeName, Flag = "FakeName", Callback = function(v) State.FakeName = v; if v then applyFakeName() end end })
MTab:CreateInput({ Name = "Fake Name Text", CurrentValue = State.FakeNameValue, Flag = "FakeNameValue", Callback = function(v) State.FakeNameValue = v end })

MTab:CreateSection("Config")
MTab:CreateButton({ Name = "Save Config Now", Callback = function() saveConfig(); print("[VDHub] Config saved") end })
MTab:CreateButton({ Name = "Load Config Now", Callback = function()
    if loadConfig() then
        applyAllFromState()
        print("[VDHub] Config loaded — перезапустите скрипт для применения UI")
    else
        print("[VDHub] Config not found")
    end
end })
MTab:CreateButton({ Name = "Reset Config", Callback = function()
    if delfile then pcall(delfile, CONFIG_FILE) end
    print("[VDHub] Config reset")
end })

MTab:CreateSection("Debug")
MTab:CreateButton({ Name = "Dump UI (во время скилл-чека)", Callback = function()
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    if not pg then print("[DUMP] нет PlayerGui"); return end
    print("=== DUMP PlayerGui ===")
    for _, d in ipairs(pg:GetDescendants()) do
        if d:IsA("GuiObject") and d.Visible then
            local t = "-"
            if d:IsA("TextLabel") then t = d.Text
            elseif d:IsA("TextButton") then t = d.Text end
            print(string.format("[%s] %s Pos=%s Size=%s Text=%s", d.ClassName, d.Name, tostring(d.Position), tostring(d.Size), t))
        end
    end
    print("=== END ===")
end })

MTab:CreateButton({ Name = "Dump Workspace Objects", Callback = function()
    print("=== DUMP Workspace ===")
    local counts = { gen = 0, pallet = 0, hook = 0, window = 0, exit = 0 }
    for _, d in ipairs(Workspace:GetDescendants()) do
        if d:IsA("BasePart") then
            local n = (d.Name or ""):lower()
            if n:find("gen") then counts.gen = counts.gen + 1; print("GEN:", d:GetFullName()) end
            if n:find("pallet") then counts.pallet = counts.pallet + 1; print("PALLET:", d:GetFullName()) end
            if n:find("hook") then counts.hook = counts.hook + 1; print("HOOK:", d:GetFullName()) end
            if n:find("window") or n:find("vault") then counts.window = counts.window + 1; print("WINDOW:", d:GetFullName()) end
            if n:find("exit") or n:find("gate") or n:find("escape") then counts.exit = counts.exit + 1; print("EXIT:", d:GetFullName()) end
        end
    end
    print(string.format("=== SUMMARY: gen=%d pallets=%d hooks=%d windows=%d exits=%d ===", counts.gen, counts.pallet, counts.hook, counts.window, counts.exit))
end })

MTab:CreateButton({ Name = "Dump Twist Input", Callback = function()
    print("=== DUMP Twist ===")
    print("mouse2press:", mouse2press and "OK" or "nil")
    print("mouse2release:", mouse2release and "OK" or "nil")
    print("keypress:", keypress and "OK" or "nil")
    print("current charge:", getChargePercent(), "charged:", charge.charged)
    print("Twist tool:", findTwistTool() and "FOUND" or "NO")
end })

Rayfield:LoadConfiguration()
