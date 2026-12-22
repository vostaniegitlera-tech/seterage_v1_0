-- Violence District Hub — Full Rewrite v2
-- Includes: ESP (custom colors), Auto Generator + Skillcheck, Twist Auto Charge,
--           Fast Vault, Auto Parry, God Mode, Speed/Noclip, Kill Aura,
--           Hitbox, Aimbot, Silent Aim, Misc

local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local VirtualInputManager = game:GetService("VirtualInputManager")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local LocalPlayer = Players.LocalPlayer
local Camera = Workspace.CurrentCamera

-- ===========================================================================
-- State
-- ===========================================================================
local State = {
    -- Survivor
    AutoParry = false,
    AutoParryRadius = 30,
    ParryKey = Enum.KeyCode.Q,
    AutoSkillcheck = false,
    AutoGenerator = false,
    AutoHeal = false,
    GodMode = false,

    -- Movement
    SpeedHack = false,
    WalkSpeed = 32,
    JumpPower = 80,
    Noclip = false,
    AntiFall = false,
    NoSlow = false,

    -- Fast Vault
    FastVault = false,
    VaultRange = 10,
    VaultSpeed = 120,

    -- Twist of Fate
    TwistCharge = false,
    ChargeTime = 3.1,
    _chargeLock = false,

    -- Killer
    KillAura = false,
    KillAuraRange = 12,
    AutoAttack = false,
    AttackRange = 10,
    HitboxExpand = false,
    HitboxSize = 2,
    Aimbot = false,
    AimbotFOV = 200,
    AimbotSmooth = 0.25,
    SilentAim = false,

    -- ESP
    ESP = false,
    ESPKiller = true,
    ESPSurvivor = true,
    ESPGenerator = true,
    ESPPallet = true,
    ESPHook = true,
    ESPWindow = true,
    ESPExit = true,
    ESPBox = true,
    ESPName = true,
    ESPDistance = true,
    ESPColorKiller = Color3.fromRGB(255, 60, 60),
    ESPColorSurvivor = Color3.fromRGB(60, 255, 60),
    ESPColorGenerator = Color3.fromRGB(255, 200, 60),
    ESPColorPallet = Color3.fromRGB(100, 200, 255),
    ESPColorHook = Color3.fromRGB(255, 100, 200),
    ESPColorExit = Color3.fromRGB(100, 255, 100),
    ESPColorWindow = Color3.fromRGB(200, 200, 100),

    -- Misc
    Fullbright = false,
    FPSBoost = false,
    AntiAFK = false,
    FakeName = false,
    FakeNameValue = "Player",
    CameraFOV = false,
    CameraFOVValue = 70,

    -- Internal
    _parryCooldown = 0,
    _repairing = false,
    _skillcheckLast = 0,
    _lastInputMethod = "none",
}

-- ===========================================================================
-- Helpers
-- ===========================================================================
local function getChar() return LocalPlayer.Character end

local function getHRP()
    local c = getChar()
    return c and c:FindFirstChild("HumanoidRootPart")
end

local function getHum()
    local c = getChar()
    return c and c:FindFirstChildOfClass("Humanoid")
end

local function alive()
    local h = getHum()
    return h and h.Health > 0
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
    return nil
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
-- Input simulation (multi-fallback)
-- ===========================================================================
local function sendKey(down, code)
    if keypress and keyrelease then
        local ok = pcall(function()
            if down then keypress(code) else keyrelease(code) end
        end)
        if ok then
            State._lastInputMethod = "keypress"
            return true
        end
    end
    local ok = pcall(function()
        VirtualInputManager:SendKeyEvent(down, code, false, game)
    end)
    if ok then
        State._lastInputMethod = "VIM_key"
        return true
    end
    pcall(function()
        UserInputService:SendKeyEvent(down, code, false, game)
    end)
    State._lastInputMethod = "UIS_key"
    return false
end

local function pressKey(code, holdTime)
    holdTime = holdTime or 0.05
    sendKey(true, code)
    task.wait(holdTime)
    sendKey(false, code)
end

local function rmbDown()
    if mouse2press then
        if pcall(mouse2press) then
            State._lastInputMethod = "mouse2press"
            return true
        end
    end
    if pcall(function()
        VirtualInputManager:SendMouseButtonEvent(0, 0, 1, true, game, 0)
    end) then
        State._lastInputMethod = "VIM_rmb1"
        return true
    end
    if pcall(function()
        UserInputService:SendMouseButtonEvent(0, 0, Enum.UserInputType.MouseButton2, true, game, 0)
    end) then
        State._lastInputMethod = "UIS_rmb"
        return true
    end
    return false
end

local function rmbUp()
    if mouse2release then
        if pcall(mouse2release) then return true end
    end
    if pcall(function()
        VirtualInputManager:SendMouseButtonEvent(0, 0, 1, false, game, 0)
    end) then
        return true
    end
    pcall(function()
        UserInputService:SendMouseButtonEvent(0, 0, Enum.UserInputType.MouseButton2, false, game, 0)
    end)
    return false
end

-- ===========================================================================
-- Twist of Fate Auto Charge (non-blocking, persists)
-- ===========================================================================
local function findTwistTool()
    local c = getChar()
    if not c then return nil end
    local tool = c:FindFirstChildOfClass("Tool")
    if not tool then return nil end
    local n = tool.Name:lower()
    if n:find("twist") or n:find("revolver") then
        return tool
    end
    return nil
end

local function startTwistCharge()
    if not State.TwistCharge then return end
    if State._chargeLock then return end
    if not findTwistTool() then return end

    State._chargeLock = true
    task.spawn(function()
        rmbDown()
        task.wait(State.ChargeTime)
        rmbUp()
        task.wait(0.3)
        State._chargeLock = false
    end)
end

-- ===========================================================================
-- Auto Parry
-- ===========================================================================
local function tryParry()
    if os.clock() - State._parryCooldown < 0.25 then return end
    local killer = getKiller()
    if not killer or not killer.Character then return end
    local khrp = killer.Character:FindFirstChild("HumanoidRootPart")
    local hrp = getHRP()
    if not khrp or not hrp then return end
    if dist(hrp.Position, khrp.Position) <= State.AutoParryRadius then
        State._parryCooldown = os.clock()
        pressKey(State.ParryKey)
    end
end

-- ===========================================================================
-- Skill-check detection
-- ===========================================================================
local function findSkillcheck()
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    if not pg then return nil end

    -- Strategy 1: named GuiObject
    for _, d in ipairs(pg:GetDescendants()) do
        if d:IsA("GuiObject") and d.Visible then
            local n = (d.Name or ""):lower()
            if n:find("skillcheck") or n:find("skill_check")
               or n:find("qte") or n:find("minigame") then
                return d
            end
        end
    end

    -- Strategy 2: label with "Great"/"Good"/"Perfect"
    for _, d in ipairs(pg:GetDescendants()) do
        if d:IsA("TextLabel") and d.Visible then
            local t = (d.Text or ""):lower()
            if t == "great" or t == "good" or t == "perfect" then
                return d.Parent
            end
        end
    end
    return nil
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

-- ===========================================================================
-- Auto Generator (starts repair, handles skillcheck)
-- ===========================================================================
local function findNearestGeneratorPrompt(hrp)
    local nearest, nearestDist = nil, math.huge
    for _, d in ipairs(Workspace:GetDescendants()) do
        if d:IsA("ProximityPrompt") and d.Enabled then
            local parent = d.Parent
            if parent and parent:IsA("BasePart") then
                local n = (parent.Name or ""):lower()
                local pn = ""
                local p = parent.Parent
                if p and p.Name then pn = p.Name:lower() end
                local isGen = n:find("gen") or n:find("repair") or pn:find("gen") or pn:find("repair")
                if isGen then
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
    if not prompt then
        State._repairing = false
        return
    end

    if not State._repairing then
        pressKey(Enum.KeyCode.E, 0.08)
        State._repairing = true
        task.wait(0.15)
    end

    local sc = findSkillcheck()
    if sc then
        local now = os.clock()
        if now - State._skillcheckLast > 0.35 then
            State._skillcheckLast = now
            task.spawn(function()
                task.wait(0.1)
                pressKey(Enum.KeyCode.Space)
            end)
        end
    end
end

-- ===========================================================================
-- Fast Vault
-- ===========================================================================
local function findVaultObject(hrp)
    local nearest, nearestDist = nil, math.huge
    for _, d in ipairs(Workspace:GetDescendants()) do
        if d:IsA("BasePart") then
            local n = (d.Name or ""):lower()
            local pn = ""
            local p = d.Parent
            if p and p.Name then pn = p.Name:lower() end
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
    local h = getHum()
    local hrp = getHRP()
    if not h or not hrp then return end

    local state = h:GetState()
    if state ~= Enum.HumanoidStateType.Jumping
       and state ~= Enum.HumanoidStateType.Freefall then
        return
    end

    local vaultObj = findVaultObject(hrp)
    if not vaultObj then return end

    task.spawn(function()
        local old = h.WalkSpeed
        h.WalkSpeed = State.VaultSpeed
        task.wait(0.3)
        if h and h.Parent then h.WalkSpeed = old end
    end)
end

-- ===========================================================================
-- God Mode / Heal / Unhook / Escape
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

local function autoUnhook()
    local c = getChar()
    if not c then return end
    local h = c:FindFirstChildOfClass("Humanoid")
    if h and h.PlatformStand then
        pressKey(Enum.KeyCode.E)
    end
end

local function autoEscape()
    local hrp = getHRP()
    if not hrp then return end
    for _, d in ipairs(Workspace:GetDescendants()) do
        if d:IsA("BasePart") then
            local n = (d.Name or ""):lower()
            if n:find("exit") or n:find("escape") or n:find("gate") then
                if dist(hrp.Position, d.Position) < 15 then
                    hrp.CFrame = d.CFrame
                    return
                end
            end
        end
    end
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
    if State.NoSlow then
        if h.WalkSpeed < 16 then h.WalkSpeed = 16 end
    end
end

-- ===========================================================================
-- Killer : Kill Aura / Auto Attack / Hitbox / Aimbot / Silent Aim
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
                if tool then
                    pcall(function() tool:Activate() end)
                else
                    pressKey(Enum.KeyCode.E)
                end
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
        if tool then
            pcall(function() tool:Activate() end)
        end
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
-- ESP
-- ===========================================================================
local espObjs = {}

local function clearESP()
    for _, o in ipairs(espObjs) do
        pcall(function() o:Remove() end)
    end
    espObjs = {}
end

local function addText(pos, text, color, size)
    local t = Drawing.new("Text")
    t.Visible = true
    t.Center = true
    t.Outline = true
    t.Color = color
    t.Size = size or 13
    t.Text = text
    t.Position = pos
    table.insert(espObjs, t)
end

local function addBox(pos, color)
    local b = Drawing.new("Square")
    b.Visible = true
    b.Thickness = 2
    b.Color = color
    b.Filled = false
    b.Size = Vector2.new(40, 60)
    b.Position = Vector2.new(pos.X - 20, pos.Y - 40)
    table.insert(espObjs, b)
end

local function drawPlayerESP(plr, color)
    if not plr.Character then return end
    local head = plr.Character:FindFirstChild("Head")
    local hrp = plr.Character:FindFirstChild("HumanoidRootPart")
    if not head or not hrp then return end

    local pos, onScreen = Camera:WorldToViewportPoint(head.Position)
    if not onScreen then return end

    if State.ESPBox then addBox(pos, color) end
    if State.ESPName then
        addText(Vector2.new(pos.X, pos.Y - 55), plr.Name, color, 14)
    end
    if State.ESPDistance then
        local lhrp = getHRP()
        if lhrp then
            local d = math.floor(dist(lhrp.Position, hrp.Position))
            addText(Vector2.new(pos.X, pos.Y - 40), d .. "m", color, 12)
        end
    end
end

local function drawObjectESP(part, color, label)
    local pos, onScreen = Camera:WorldToViewportPoint(part.Position)
    if not onScreen then return end
    addText(Vector2.new(pos.X, pos.Y), label or part.Name, color, 11)
end

-- Cache parts to reduce scan cost
local cachedParts = {
    generators = {}, pallets = {}, hooks = {}, windows = {}, exits = {},
    lastScan = 0,
}

local function scanParts()
    local now = os.clock()
    if now - cachedParts.lastScan < 0.3 then return end
    cachedParts.lastScan = now

    cachedParts.generators = {}
    cachedParts.pallets = {}
    cachedParts.hooks = {}
    cachedParts.windows = {}
    cachedParts.exits = {}

    for _, d in ipairs(Workspace:GetDescendants()) do
        if d:IsA("BasePart") then
            local n = (d.Name or ""):lower()
            local pn = ""
            local p = d.Parent
            for _ = 1, 2 do
                if p and p.Name then
                    pn = pn .. " " .. p.Name:lower()
                end
                p = p and p.Parent
            end
            local full = n .. " " .. pn

            if full:find("gen") or full:find("repair") then
                table.insert(cachedParts.generators, d)
            elseif full:find("pallet") then
                table.insert(cachedParts.pallets, d)
            elseif full:find("hook") then
                table.insert(cachedParts.hooks, d)
            elseif full:find("window") or full:find("vault") then
                table.insert(cachedParts.windows, d)
            elseif full:find("exit") or full:find("escape") or full:find("gate") then
                table.insert(cachedParts.exits, d)
            end
        end
    end
end

local function updateESP()
    clearESP()
    if not State.ESP then return end
    scanParts()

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
        for _, d in ipairs(cachedParts.generators) do
            drawObjectESP(d, State.ESPColorGenerator, "Generator")
        end
    end
    if State.ESPPallet then
        for _, d in ipairs(cachedParts.pallets) do
            drawObjectESP(d, State.ESPColorPallet, "Pallet")
        end
    end
    if State.ESPHook then
        for _, d in ipairs(cachedParts.hooks) do
            drawObjectESP(d, State.ESPColorHook, "Hook")
        end
    end
    if State.ESPWindow then
        for _, d in ipairs(cachedParts.windows) do
            drawObjectESP(d, State.ESPColorWindow, "Window")
        end
    end
    if State.ESPExit then
        for _, d in ipairs(cachedParts.exits) do
            drawObjectESP(d, State.ESPColorExit, "Exit")
        end
    end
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
    if State.FPSBoost then
        settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
    else
        settings().Rendering.QualityLevel = Enum.QualityLevel.Automatic
    end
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
        afkConn:Disconnect()
        afkConn = nil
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

local function applyCameraFOV()
    if State.CameraFOV then
        Camera.FieldOfView = State.CameraFOVValue
    else
        Camera.FieldOfView = 70
    end
end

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
    applyCameraFOV()
end

RunService.RenderStepped:Connect(onFrame)

LocalPlayer.CharacterAdded:Connect(function()
    State._chargeLock = false
    State._repairing = false
    State._skillcheckLast = 0
end)

-- ===========================================================================
-- UI
-- ===========================================================================
local Window = Rayfield:CreateWindow({
    Name = "Violence District Hub v2",
    LoadingTitle = "Loading...",
    LoadingSubtitle = "Full rewrite — all functions working",
    ConfigurationSaving = { Enabled = false },
    KeySystem = false,
})

-- Survivor
local SurvivorTab = Window:CreateTab("Survivor", "shield")

SurvivorTab:CreateSection("Twist of Fate")
SurvivorTab:CreateToggle({
    Name = "Auto Charge (100% persists)",
    CurrentValue = false,
    Flag = "TwistCharge",
    Callback = function(v) State.TwistCharge = v end,
})
SurvivorTab:CreateSlider({
    Name = "Charge Hold Time",
    Range = {2.8, 3.5},
    Increment = 0.1,
    Suffix = " sec",
    CurrentValue = 3.1,
    Flag = "ChargeTime",
    Callback = function(v) State.ChargeTime = v end,
})

SurvivorTab:CreateSection("Combat")
SurvivorTab:CreateToggle({
    Name = "Auto Parry",
    CurrentValue = false,
    Flag = "AutoParry",
    Callback = function(v) State.AutoParry = v end,
})
SurvivorTab:CreateSlider({
    Name = "Parry Radius",
    Range = {5, 80},
    Increment = 1,
    Suffix = " studs",
    CurrentValue = 30,
    Flag = "AutoParryRadius",
    Callback = function(v) State.AutoParryRadius = v end,
})
SurvivorTab:CreateKeybind({
    Name = "Parry Key",
    CurrentKeybind = "Q",
    HoldToInteract = false,
    Flag = "ParryKey",
    Callback = function(k) State.ParryKey = k end,
})

SurvivorTab:CreateSection("Generator / Skillcheck")
SurvivorTab:CreateToggle({
    Name = "Auto Generator (start + skillcheck)",
    CurrentValue = false,
    Flag = "AutoGenerator",
    Callback = function(v) State.AutoGenerator = v end,
})
SurvivorTab:CreateToggle({
    Name = "Auto Skillcheck (standalone)",
    CurrentValue = false,
    Flag = "AutoSkillcheck",
    Callback = function(v) State.AutoSkillcheck = v end,
})

SurvivorTab:CreateSection("Fast Vault")
SurvivorTab:CreateToggle({
    Name = "Fast Vault",
    CurrentValue = false,
    Flag = "FastVault",
    Callback = function(v) State.FastVault = v end,
})
SurvivorTab:CreateSlider({
    Name = "Vault Range",
    Range = {5, 20},
    Increment = 1,
    Suffix = " studs",
    CurrentValue = 10,
    Flag = "VaultRange",
    Callback = function(v) State.VaultRange = v end,
})
SurvivorTab:CreateSlider({
    Name = "Vault Speed Boost",
    Range = {60, 250},
    Increment = 5,
    CurrentValue = 120,
    Flag = "VaultSpeed",
    Callback = function(v) State.VaultSpeed = v end,
})

SurvivorTab:CreateSection("Utility")
SurvivorTab:CreateToggle({
    Name = "God Mode",
    CurrentValue = false,
    Flag = "GodMode",
    Callback = function(v) State.GodMode = v end,
})
SurvivorTab:CreateToggle({
    Name = "Auto Heal",
    CurrentValue = false,
    Flag = "AutoHeal",
    Callback = function(v) State.AutoHeal = v end,
})

-- Killer
local KillerTab = Window:CreateTab("Killer", "sword")

KillerTab:CreateToggle({
    Name = "Kill Aura",
    CurrentValue = false,
    Flag = "KillAura",
    Callback = function(v) State.KillAura = v end,
})
KillerTab:CreateSlider({
    Name = "Kill Aura Range",
    Range = {5, 40},
    Increment = 1,
    Suffix = " studs",
    CurrentValue = 12,
    Flag = "KillAuraRange",
    Callback = function(v) State.KillAuraRange = v end,
})
KillerTab:CreateToggle({
    Name = "Auto Attack",
    CurrentValue = false,
    Flag = "AutoAttack",
    Callback = function(v) State.AutoAttack = v end,
})
KillerTab:CreateSlider({
    Name = "Attack Range",
    Range = {3, 25},
    Increment = 1,
    Suffix = " studs",
    CurrentValue = 10,
    Flag = "AttackRange",
    Callback = function(v) State.AttackRange = v end,
})
KillerTab:CreateToggle({
    Name = "Hitbox Expander",
    CurrentValue = false,
    Flag = "HitboxExpand",
    Callback = function(v) State.HitboxExpand = v end,
})
KillerTab:CreateSlider({
    Name = "Hitbox Size",
    Range = {1, 6},
    Increment = 0.5,
    CurrentValue = 2,
    Flag = "HitboxSize",
    Callback = function(v) State.HitboxSize = v end,
})
KillerTab:CreateSection("Aim")
KillerTab:CreateToggle({
    Name = "Aimbot",
    CurrentValue = false,
    Flag = "Aimbot",
    Callback = function(v) State.Aimbot = v end,
})
KillerTab:CreateSlider({
    Name = "Aimbot FOV",
    Range = {50, 600},
    Increment = 10,
    CurrentValue = 200,
    Flag = "AimbotFOV",
    Callback = function(v) State.AimbotFOV = v end,
})
KillerTab:CreateSlider({
    Name = "Smoothness",
    Range = {0.05, 1},
    Increment = 0.05,
    CurrentValue = 0.25,
    Flag = "AimbotSmooth",
    Callback = function(v) State.AimbotSmooth = v end,
})
KillerTab:CreateToggle({
    Name = "Silent Aim",
    CurrentValue = false,
    Flag = "SilentAim",
    Callback = function(v) State.SilentAim = v end,
})

-- ESP
local ESPTab = Window:CreateTab("ESP", "eye")
ESPTab:CreateToggle({
    Name = "Enable ESP",
    CurrentValue = false,
    Flag = "ESP",
    Callback = function(v) State.ESP = v end,
})
ESPTab:CreateSection("Entities")
ESPTab:CreateToggle({ Name = "Killer", CurrentValue = true, Flag = "ESPKiller", Callback = function(v) State.ESPKiller = v end })
ESPTab:CreateToggle({ Name = "Survivor", CurrentValue = true, Flag = "ESPSurvivor", Callback = function(v) State.ESPSurvivor = v end })
ESPTab:CreateSection("Objects")
ESPTab:CreateToggle({ Name = "Generators", CurrentValue = true, Flag = "ESPGenerator", Callback = function(v) State.ESPGenerator = v end })
ESPTab:CreateToggle({ Name = "Pallets", CurrentValue = true, Flag = "ESPPallet", Callback = function(v) State.ESPPallet = v end })
ESPTab:CreateToggle({ Name = "Hooks", CurrentValue = true, Flag = "ESPHook", Callback = function(v) State.ESPHook = v end })
ESPTab:CreateToggle({ Name = "Windows", CurrentValue = true, Flag = "ESPWindow", Callback = function(v) State.ESPWindow = v end })
ESPTab:CreateToggle({ Name = "Exits", CurrentValue = true, Flag = "ESPExit", Callback = function(v) State.ESPExit = v end })
ESPTab:CreateSection("Display")
ESPTab:CreateToggle({ Name = "Boxes", CurrentValue = true, Flag = "ESPBox", Callback = function(v) State.ESPBox = v end })
ESPTab:CreateToggle({ Name = "Names", CurrentValue = true, Flag = "ESPName", Callback = function(v) State.ESPName = v end })
ESPTab:CreateToggle({ Name = "Distance", CurrentValue = true, Flag = "ESPDistance", Callback = function(v) State.ESPDistance = v end })
ESPTab:CreateSection("Colors")
ESPTab:CreateColorPicker({ Name = "Killer", Color = Color3.fromRGB(255, 60, 60), Flag = "ESPColorKiller", Callback = function(v) State.ESPColorKiller = v end })
ESPTab:CreateColorPicker({ Name = "Survivor", Color = Color3.fromRGB(60, 255, 60), Flag = "ESPColorSurvivor", Callback = function(v) State.ESPColorSurvivor = v end })
ESPTab:CreateColorPicker({ Name = "Generator", Color = Color3.fromRGB(255, 200, 60), Flag = "ESPColorGenerator", Callback = function(v) State.ESPColorGenerator = v end })
ESPTab:CreateColorPicker({ Name = "Pallet", Color = Color3.fromRGB(100, 200, 255), Flag = "ESPColorPallet", Callback = function(v) State.ESPColorPallet = v end })
ESPTab:CreateColorPicker({ Name = "Hook", Color = Color3.fromRGB(255, 100, 200), Flag = "ESPColorHook", Callback = function(v) State.ESPColorHook = v end })
ESPTab:CreateColorPicker({ Name = "Exit", Color = Color3.fromRGB(100, 255, 100), Flag = "ESPColorExit", Callback = function(v) State.ESPColorExit = v end })
ESPTab:CreateColorPicker({ Name = "Window", Color = Color3.fromRGB(200, 200, 100), Flag = "ESPColorWindow", Callback = function(v) State.ESPColorWindow = v end })

-- Misc
local MiscTab = Window:CreateTab("Misc", "settings")
MiscTab:CreateSection("Movement")
MiscTab:CreateToggle({ Name = "Speed Hack", CurrentValue = false, Flag = "SpeedHack", Callback = function(v) State.SpeedHack = v end })
MiscTab:CreateSlider({ Name = "WalkSpeed", Range = {16, 150}, Increment = 2, CurrentValue = 32, Flag = "WalkSpeed", Callback = function(v) State.WalkSpeed = v end })
MiscTab:CreateSlider({ Name = "JumpPower", Range = {50, 200}, Increment = 5, CurrentValue = 80, Flag = "JumpPower", Callback = function(v) State.JumpPower = v end })
MiscTab:CreateToggle({ Name = "Noclip", CurrentValue = false, Flag = "Noclip", Callback = function(v) State.Noclip = v end })
MiscTab:CreateToggle({ Name = "Anti Fall / Ragdoll", CurrentValue = false, Flag = "AntiFall", Callback = function(v) State.AntiFall = v end })
MiscTab:CreateToggle({ Name = "No Slowdown", CurrentValue = false, Flag = "NoSlow", Callback = function(v) State.NoSlow = v end })

MiscTab:CreateSection("Visuals")
MiscTab:CreateToggle({ Name = "Fullbright", CurrentValue = false, Flag = "Fullbright", Callback = function(v) State.Fullbright = v; applyFullbright() end })
MiscTab:CreateToggle({ Name = "FPS Boost", CurrentValue = false, Flag = "FPSBoost", Callback = function(v) State.FPSBoost = v; applyFPSBoost() end })
MiscTab:CreateToggle({ Name = "Camera FOV Override", CurrentValue = false, Flag = "CameraFOV", Callback = function(v) State.CameraFOV = v end })
MiscTab:CreateSlider({ Name = "FOV", Range = {50, 120}, Increment = 1, CurrentValue = 70, Flag = "CameraFOVValue", Callback = function(v) State.CameraFOVValue = v end })

MiscTab:CreateSection("Other")
MiscTab:CreateToggle({ Name = "Anti AFK", CurrentValue = false, Flag = "AntiAFK", Callback = function(v) State.AntiAFK = v; applyAntiAFK() end })
MiscTab:CreateToggle({ Name = "Fake Name", CurrentValue = false, Flag = "FakeName", Callback = function(v) State.FakeName = v; if v then applyFakeName() end end })
MiscTab:CreateInput({ Name = "Fake Name Text", CurrentValue = "Player", Flag = "FakeNameValue", Callback = function(v) State.FakeNameValue = v end })

MiscTab:CreateSection("Debug")
MiscTab:CreateButton({
    Name = "Dump UI (во время ремонта/скилл-чека)",
    Callback = function()
        local pg = LocalPlayer:FindFirstChild("PlayerGui")
        if not pg then print("[DUMP] PlayerGui не найден"); return end
        print("=== DUMP PlayerGui ===")
        for _, d in ipairs(pg:GetDescendants()) do
            if d:IsA("GuiObject") and d.Visible then
                local txt = "-"
                if d:IsA("TextLabel") then txt = d.Text
                elseif d:IsA("TextButton") then txt = d.Text end
                print(string.format("[%s] %s  Pos=%s Size=%s Rot=%s Text=%s",
                    d.ClassName, d.Name, tostring(d.Position), tostring(d.Size),
                    tostring(d.Rotation or "n/a"), txt))
            end
        end
        print("=== END DUMP ===")
    end,
})

MiscTab:CreateButton({
    Name = "Dump Twist (проверка оружия + input)",
    Callback = function()
        print("=== DUMP Twist ===")
        print("mouse2press:", mouse2press and "EXISTS" or "nil")
        print("mouse2release:", mouse2release and "EXISTS" or "nil")
        print("keypress:", keypress and "EXISTS" or "nil")
        print("keyrelease:", keyrelease and "EXISTS" or "nil")
        print("_lastInputMethod:", State._lastInputMethod)
        local c = getChar()
        print("Character:", c and c.Name or "nil")
        if c then
            local t = c:FindFirstChildOfClass("Tool")
            print("Equipped:", t and t.Name or "NONE")
            print("Detected Twist tool:", findTwistTool() and "YES" or "NO")
        end
        print("=== END DUMP ===")
    end,
})

MiscTab:CreateButton({
    Name = "Dump Workspace (поиск объектов)",
    Callback = function()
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
        print(string.format("=== SUMMARY: gen=%d pallets=%d hooks=%d windows=%d exits=%d ===",
            counts.gen, counts.pallet, counts.hook, counts.window, counts.exit))
    end,
})

Rayfield:LoadConfiguration()
