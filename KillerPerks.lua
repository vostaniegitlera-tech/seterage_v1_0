-- Killer Perks Info | standalone local display
local Players = game:GetService("Players")
local Storage = game:GetService("ReplicatedStorage")
local Http = game:GetService("HttpService")
local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
local guiName = "RoundKillerPerksInfo"
local old = playerGui:FindFirstChild(guiName)
if old then old:Destroy() end

local function create(class, parent, properties)
    local object = Instance.new(class)
    for key, value in pairs(properties) do object[key] = value end
    object.Parent = parent
    return object
end

local gui = create("ScreenGui", playerGui, {
    Name = guiName, ResetOnSpawn = false, DisplayOrder = 80,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})
local panel = create("Frame", gui, {
    AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0.34, 0),
    Size = UDim2.fromOffset(224, 92), BackgroundColor3 = Color3.fromRGB(17, 17, 23),
    BackgroundTransparency = 0.12, BorderSizePixel = 0, Active = true,
})
create("UICorner", panel, {CornerRadius = UDim.new(0, 8)})
create("UIStroke", panel, {Color = Color3.fromRGB(80, 80, 96), Transparency = 0.4})
local function label(y, height, font, color, size)
    return create("TextLabel", panel, {
        Position = UDim2.fromOffset(12, y), Size = UDim2.new(1, -24, 0, height),
        BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center, Font = font, TextSize = size,
        TextColor3 = color, Text = "", TextTruncate = Enum.TextTruncate.AtEnd,
    })
end
local white = Color3.fromRGB(240, 243, 250)
label(6, 20, Enum.Font.GothamBold, white, 13).Text = "Killer Perks Info"
local name = label(27, 18, Enum.Font.GothamMedium, Color3.fromRGB(255, 113, 122), 12)
local rows = {}
local dim = Color3.fromRGB(180, 183, 198)
local function render(who, entries)
    name.Text = who and who.DisplayName or "Waiting for killer..."
    local count = math.max(1, #entries)
    panel.Size = UDim2.fromOffset(224, 60 + count * 19)
    for i = 1, math.max(count, #rows) do
        local row = rows[i] or label(49 + (i-1)*19, 19, Enum.Font.Gotham, white, 12)
        rows[i] = row
        row.Visible = i <= count
        local entry = entries[i]
        row.TextColor3 = entry and white or dim
        if entry then
            row.Text = "• " .. entry.name .. (entry.level and "  lvl " .. entry.level or "")
        else
            row.Text = who and "No perks observed yet" or "Waiting for round..."
        end
    end
end

-- Only remember evidence for the current killer. Never use the lobby prediction.
local owner, avatar, map
local entries, byName = {}, {}
local function sync()
    local current
    for _, p in ipairs(Players:GetPlayers()) do
        local team = p.Team and p.Team.Name:lower()
        if team == "killer" or team == "killers" then
            if current then current = nil break end
            current = p
        end
    end
    local currentMap = workspace:FindFirstChild("Map")
    local character = current and current.Character
    if current ~= owner or currentMap ~= map or (character and avatar and avatar ~= character) then
        entries, byName, avatar = {}, {}, nil
    end
    owner, map = current, currentMap
    if character then avatar = character end
end

local function record(value, level)
    if not owner or type(value) ~= "string" then return end
    value = value:match("^%s*(.-)%s*$")
    local key = value:lower():gsub("’", "'")
    if key == "" or key == "none" or key == "null" or key == "false" or tonumber(key)
        or #value > 64 or value:find("[%c%[%]{}]") or key:match("^perk%d+$") then return end
    local entry = byName[key]
    if not entry then
        if #entries >= 8 then return end
        entry = {name = value}
        byName[key] = entry
        table.insert(entries, entry)
    end
    local n = tonumber(level)
    if n and n >= 1 and n <= 3 and n % 1 == 0 then entry.level = n end
end

local function parse(value)
    if type(value) ~= "string" then return end
    if not value:match("^%s*[%[{]") then record(value) return end
    local ok, data = pcall(Http.JSONDecode, Http, value)
    if not ok or type(data) ~= "table" then return end
    if data.name or data.Name then data = {data} end
    for slot, item in pairs(data) do
        if type(item) == "table" then
            record(item.name or item.Name or item.PerkName, item.level or item.Level)
        elseif type(slot) == "number" or tostring(slot):lower():match("^perk%d+$") then
            record(item)
        elseif item == true then
            record(slot)
        end
    end
end

local function activeEffects(root, field)
    parse(root:GetAttribute(field))
    local folder = root:FindFirstChild(field)
    if not folder then return end
    if folder:IsA("StringValue") then parse(folder.Value) end
    for _, item in ipairs(folder:GetChildren()) do
        if item:IsA("BoolValue") and item.Value then
            record(item.Name, item:GetAttribute("Level"))
        elseif item:IsA("StringValue") then
            parse(item.Value)
        elseif item:GetAttribute("Active") ~= false then
            record(item:GetAttribute("PerkName"), item:GetAttribute("Level"))
        end
    end
end

-- Only named effect notifications. Generic cooldowns can belong to survivors.
local watched, connection
local function watch()
    local remotes = Storage:FindFirstChild("Remotes")
    local perks = remotes and remotes:FindFirstChild("KillerPerks")
    local folder = perks and perks:FindFirstChild("kingscourge")
    local event = folder and folder:FindFirstChild("KingScourgeStart")
    if event == watched then return end
    if connection then connection:Disconnect() connection = nil end
    watched = event
    if event and event:IsA("RemoteEvent") then
        connection = event.OnClientEvent:Connect(function()
            if not gui.Parent or watched ~= event then return end
            sync()
            record("King's Scourge")
            render(owner, entries)
        end)
    end
end

gui.Destroying:Connect(function()
    if connection then connection:Disconnect() end
    watched = nil
end)
render(nil, entries)
local function update()
    sync()
    watch()
    if owner then
        activeEffects(owner, "ActiveKillerPerks")
        if owner.Character then
            activeEffects(owner.Character, "ActiveKillerPerks")
            activeEffects(owner.Character, "ActivePerks")
        end
    end
    render(owner, entries)
end
task.spawn(function()
    while gui.Parent do
        update()
        task.wait(0.25)
    end
end)
