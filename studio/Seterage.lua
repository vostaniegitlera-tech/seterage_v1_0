-- Roblox Studio local plugin. UI prototype only.
local json = game:GetService("HttpService")
local key = "SeterageDemo_v1"
local names = {"ESP","Survival","Killer","Exclusive","Settings"}
local groups = {
    {"Generator","Generator state","Repair %","Survivor","Killer","Vault","Window","Hook","Player items"},
    {"Auto generator","Auto bear trap","No slowdown","Auto crouch • Abyssal M2"},
    {"Veil • Silent Aim Spear","FOV","Strength %"},
    {"Fast vault","Auto dagger instant","Dagger radius","Instant charge • Twist of Fate"},
    {"Auto load config","Auto save config"}
}
local limits = {FOV={35,360},["Strength %"]={0,100},["Dagger radius"]={3,14}}
local defaults = {}
for _,group in ipairs(groups) do
    for _,k in ipairs(group) do
        defaults[k] = limits[k] and limits[k][1] or false
    end
end
local function validate(t)
    if type(t)~="table" then return nil end
    local result={}
    for k,v in pairs(defaults) do
        local x=t[k]
        if type(x)~=type(v) then return nil end
        local r=limits[k]
        if r and (x%1~=0 or x<r[1] or x>r[2]) then return nil end
        result[k]=x
    end
    return result
end
local autoLoad,autoSave=groups[5][1],groups[5][2]
local state=table.clone(defaults)
local function read()
    local ok,data=pcall(function() return plugin:GetSetting(key) end)
    if ok and type(data)=="table" then return data end
    return {}
end
local record=read()
if record.load then state=validate(record.values) or state end
state[autoLoad]=record.load==true
state[autoSave]=record.save==true
local info=DockWidgetPluginGuiInfo.new(Enum.InitialDockState.Float,true,false,400,510,320,270)
local widget=plugin:CreateDockWidgetPluginGuiAsync("SeteragePreview1",info)
widget.Title="Seterage  /  UI Preview"
local toggle=plugin:CreateToolbar("Seterage"):CreateButton("SRPreview","Show or hide preview","","SR")
toggle.Click:Connect(function() widget.Enabled=not widget.Enabled end)
local rgb=Color3.fromRGB
local bg,card,ink,accent=rgb(17,20,28),rgb(34,39,52),rgb(230,235,249),rgb(112,235,189)
local function element(parent,class,title,x,y,w,h)
    local a=Instance.new(class)
    a.Position=UDim2.fromOffset(x,y)
    a.Size=UDim2.new(w<=0 and 1 or 0,w,h<=0 and 1 or 0,h)
    a.BackgroundColor3=card
    a.BorderSizePixel=0
    if title then
        a.Text=title
        a.TextColor3=ink
        a.Font=Enum.Font.GothamMedium
        a.TextSize=13
        a.TextWrapped=true
        local c=Instance.new("UICorner")
        c.CornerRadius=UDim.new(0,7)
        c.Parent=a
    end
    a.Parent=parent
    return a
end
local root=element(widget,"Frame",nil,0,0,0,0)
root.BackgroundColor3=bg
local heading=element(root,"TextLabel","SR   /   Демо • только интерфейс",10,8,-20,32)
heading.TextColor3=accent
local status=element(root,"TextLabel","Настройки хранятся в Studio",10,0,-20,32)
status.Position=UDim2.new(0,10,1,-40)
local body=element(root,"ScrollingFrame",nil,104,50,-112,-98)
body.BackgroundTransparency=1
body.ScrollBarThickness=4
body.CanvasSize=UDim2.fromOffset(0,0)
local function save(snapshot)
    local nextRecord={load=state[autoLoad],save=state[autoSave],values=record.values}
    if snapshot then nextRecord.values=table.clone(state) end
    local ok=pcall(function() plugin:SetSetting(key,nextRecord) end)
    if ok then record=nextRecord end
    status.Text=ok and (snapshot and "Конфиг записан" or "Режим сохранения изменён") or "Ошибка записи"
end
local tabs,refresh={},{}
local function update(k)
    status.Text="Изменено"
    if state[autoSave] then save(true)
    elseif k==autoSave or k==autoLoad then save(false) end
    for _,fn in ipairs(refresh) do fn() end
end
local draft=""
local function show(i)
    body:ClearAllChildren()
    body.CanvasPosition=Vector2.zero
    refresh={}
    for j,tab in ipairs(tabs) do tab.TextColor3=j==i and accent or ink end
    local y=0
    local function row(class,title,h)
        local a=element(body,class,title,0,y,-8,h or 40)
        y=y+(h or 40)+6
        return a
    end
    for _,k in ipairs(groups[i]) do
        local r=limits[k]
        if r then
            local label=row("TextLabel",k,28)
            local box=row("TextBox",tostring(state[k]))
            label.Text=k.."  ("..r[1].."–"..r[2]..")"
            box.FocusLost:Connect(function()
                local n=tonumber(box.Text)
                if n and n%1==0 and n>=r[1] and n<=r[2] then
                    state[k]=n
                    update(k)
                else status.Text="Введи целое число в указанном диапазоне" end
                box.Text=tostring(state[k])
            end)
        else
            local b=row("TextButton","")
            local function paint()
                b.Text=k..(state[k] and "  • ON" or "  • OFF")
                b.TextColor3=state[k] and accent or ink
            end
            paint()
            table.insert(refresh,paint)
            b.Activated:Connect(function() state[k]=not state[k] update(k) end)
        end
    end
    if i==5 then
        row("TextButton","Save config").Activated:Connect(function() save(true) end)
        row("TextButton","Load config").Activated:Connect(function()
            local v=validate(record.values)
            if not v then status.Text="Нет сохранённого конфига" return end
            v[autoLoad],v[autoSave]=state[autoLoad],state[autoSave]
            state=v
            for _,fn in ipairs(refresh) do fn() end
            status.Text="Загружено"
        end)
        local box=row("TextBox",draft,110)
        box.ClearTextOnFocus=false
        box.MultiLine=true
        box.TextSize=11
        box.PlaceholderText="JSON"
        box:GetPropertyChangedSignal("Text"):Connect(function() draft=box.Text end)
        row("TextButton","Export config").Activated:Connect(function()
            box.Text=json:JSONEncode(state)
            status.Text="Скопируй JSON из поля"
        end)
        row("TextButton","Import config").Activated:Connect(function()
            if #box.Text>8192 then status.Text="Слишком большой JSON" return end
            local ok,t=pcall(function() return json:JSONDecode(box.Text) end)
            local v=ok and validate(t)
            if not v then status.Text="Неверный формат или значения" return end
            state=v
            update(autoLoad)
            if status.Text~="Ошибка записи" then status.Text="Импортировано" end
        end)
    end
    body.CanvasSize=UDim2.fromOffset(0,y)
end
for i,name in ipairs(names) do
    local tab=element(root,"TextButton",name,8,50+(i-1)*42,88,36)
    tabs[i]=tab
    tab.Activated:Connect(function() show(i) end)
end
show(1)
