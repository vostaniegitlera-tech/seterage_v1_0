local run = game:GetService("RunService")
assert(run:IsStudio() and not run:IsRunning(), "Run from Studio Command Bar in Edit mode")
assert(not workspace:FindFirstChild("Seterage"), "Seterage already installed")
local model = Instance.new("Folder")
model.Name = "Seterage"
local function add(className, name, source)
    local object = Instance.new(className)
    object.Name = name
    object.Source = source
    object.Parent = model
end
add("ModuleScript", "Config", [====[
local defaults = {
 Generator=false, Survival=false, Killer=false, Vault=false, Window=false,
 Hook=false, Items=false, AutoGen=false, AutoTrap=false, NoSlow=false,
 Crouch=false, Aim=false, FOV=90, Strength=60, Fast=false, Dagger=false,
 Radius=7, Charge=false, AutoLoad=false, AutoSave=false
}
local limits={FOV={35,360}, Strength={0,100}, Radius={3,14}}
local function clean(input)
 if type(input)~="table" then return nil end
 local result={}
 for k,d in pairs(defaults) do
  local v=input[k]
  if type(v)~=type(d) then return nil end
  if limits[k] then
   if v~=v or math.abs(v)==math.huge then return nil end
   v=math.clamp(math.floor(v+0.5),limits[k][1],limits[k][2])
  end
  result[k]=v
 end
 return result
end
return {defaults=defaults,limits=limits,clean=clean}
]====])
add("LocalScript", "Client", [====[
local RS=game:GetService("ReplicatedStorage")
local Players=game:GetService("Players")
local Http=game:GetService("HttpService")
local me=Players.LocalPlayer
local C=require(RS:WaitForChild("SRConfig"))
local event=RS:WaitForChild("SRPractice")
local arena=workspace:WaitForChild("SRArena")
local cfg=C.clean(C.defaults)
local gui=script.Parent
local dark=Color3.fromRGB(19,23,34)
local tile=Color3.fromRGB(37,44,61)
local mint=Color3.fromRGB(98,232,199)
local white=Color3.fromRGB(235,240,252)
local function make(kind,parent,x,y,w,h,caption)
 local a=Instance.new(kind)
 a.Size=UDim2.fromOffset(w,h)
 a.Position=UDim2.fromOffset(x,y)
 a.BackgroundColor3=tile
 a.BorderSizePixel=0
 if caption then
  a.Font=Enum.Font.GothamMedium
  a.TextSize=13
  a.TextColor3=white
  a.Text=caption
 end
 local corner=Instance.new("UICorner")
 corner.CornerRadius=UDim.new(0,7)
 corner.Parent=a
 a.Parent=parent
 return a
end
local function button(parent,x,y,w,title,fn)
 local b=make("TextButton",parent,x,y,w,32,title)
 b.Activated:Connect(fn)
 return b
end
local panel=make("Frame",gui,8,46,386,286)
panel.BackgroundColor3=dark
local scale=Instance.new("UIScale")
scale.Parent=panel
local function fit()
 scale.Scale=math.min(1,(gui.AbsoluteSize.X-16)/386,(gui.AbsoluteSize.Y-54)/286)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
fit()
local toggle=button(gui,8,6,52,"SR",function() panel.Visible=not panel.Visible end)
toggle.TextColor3=mint
local note=make("TextLabel",gui,68,6,250,32,"SETERAGE  /  PRACTICE")
note.TextScaled=true
local seq=0
local function notice(s)
 seq=seq+1
 local id=seq
 note.Text=s
 task.delay(3,function() if seq==id then note.Text="SETERAGE  /  PRACTICE" end end)
end
local header=make("TextLabel",panel,10,10,366,32,"SETERAGE    /    01     •     TRAINING")
header.BackgroundTransparency=1
header.TextColor3=mint
local pages={
 {"Survival",{"AutoGen","Auto generator"},{"AutoTrap","Auto bear trap"},{"NoSlow","No slowdown"},{"Crouch","Auto crouch • Abyssal M2"}},
 {"Killer",{"Aim","Veil • Silent aim"},{"FOV","FOV °"},{"Strength","Aim strength %"}},
 {"ESP",{"Generator","Generator • статус и %"},{"Survival","Survival"},{"Killer","Killer"},{"Vault","Vault"},{"Window","Window"},{"Hook","Hook"},{"Items","Предметы игроков"}},
 {"Exclusive",{"Fast","Fast vault"},{"Dagger","Auto dagger instant"},{"Radius","Dagger radius"},{"Charge","Instant charge • Twist"}},
 {"Settings",{"AutoLoad","Auto load config"},{"AutoSave","Auto save config"}}
}
local scroll=make("ScrollingFrame",panel,116,50,262,225)
scroll.BackgroundTransparency=1
scroll.ScrollBarThickness=3
scroll.ScrollBarImageColor3=mint
local tabs={}
local selected=1
local buffer=""
local function send() event:FireServer("cfg",cfg) end
local function draw()
 for _,child in ipairs(scroll:GetChildren()) do
  if not child:IsA("UICorner") then child:Destroy() end
 end
 for i,b in ipairs(tabs) do b.TextColor3=i==selected and mint or white end
 local y=0
 for j,row in ipairs(pages[selected]) do
  if j>1 then
   local k,title=row[1],row[2]
   local lim=C.limits[k]
   if lim then
    local label=make("TextLabel",scroll,37,y,182,32,title.."   "..cfg[k])
    local function change(n)
     cfg[k]=math.clamp(cfg[k]+n,lim[1],lim[2])
     label.Text=title.."   "..cfg[k]
     send()
    end
    local step=k=="Radius" and 1 or 5
    button(scroll,0,y,33,"−",function() change(-step) end)
    button(scroll,223,y,33,"+",function() change(step) end)
   else
    local b
    local function refresh()
     b.Text=title..(cfg[k] and "    ON" or "    OFF")
     b.TextColor3=cfg[k] and mint or white
    end
    b=button(scroll,0,y,256,"",function() cfg[k]=not cfg[k] refresh() send() end)
    refresh()
   end
   y=y+38
  end
 end
 if selected==5 then
  button(scroll,0,y,126,"Save config",function() event:FireServer("save",cfg) end)
  button(scroll,130,y,126,"Load config",function() event:FireServer("load") end)
  y=y+38
  local box=make("TextBox",scroll,0,y,256,60,buffer)
  box.PlaceholderText="JSON • вставь или скопируй"
  box.ClearTextOnFocus=false
  box.TextWrapped=true
  box.ClipsDescendants=true
  box.MultiLine=true
  box:GetPropertyChangedSignal("Text"):Connect(function() buffer=box.Text end)
  y=y+66
  button(scroll,0,y,126,"Import",function()
   local ok,data=pcall(function() return Http:JSONDecode(box.Text) end)
   local nextCfg=ok and C.clean(data)
   if not nextCfg then notice("Неверный JSON или поля") return end
   cfg=nextCfg
   send()
   draw()
   notice("Импортировано")
  end)
  button(scroll,130,y,126,"Export",function()
   box.Text=Http:JSONEncode(cfg)
   box:CaptureFocus()
   box.CursorPosition=#box.Text+1
   box.SelectionStart=1
   notice("Скопируй выделенный JSON")
  end)
  y=y+38
 end
 scroll.CanvasSize=UDim2.fromOffset(0,y)
end
for i,page in ipairs(pages) do
 tabs[i]=button(panel,10,50+39*(i-1),98,page[1],function()
  selected=i
  scroll.CanvasPosition=Vector2.zero
  draw()
 end)
end
local controls=make("Frame",gui,0,0,150,74)
controls.Position=UDim2.new(1,-160,0.5,-55)
controls.BackgroundTransparency=1
for i,row in ipairs({{"Veil","spear"},{"Twist","twist"},{"Duck","duck"},{"Free","free"},{"Check","check"}}) do
 button(controls,((i-1)%2)*76,math.floor((i-1)/2)*38,72,row[1],function()
  event:FireServer(row[2],workspace.CurrentCamera.CFrame.LookVector)
 end)
end
controls.Visible=false
panel:GetPropertyChangedSignal("Visible"):Connect(function() controls.Visible=not panel.Visible end)
event.OnClientEvent:Connect(function(cmd,data)
 if cmd=="cfg" then cfg=C.clean(data) draw() else notice(data) end
end)
draw()
event:FireServer("init")
local tags={}
local function mark(p,s,color)
 local tag=tags[p]
 if not tag then
  tag=Instance.new("BillboardGui")
  tag.Size=UDim2.fromOffset(270,38)
  tag.StudsOffset=Vector3.new(0,3.6,0)
  tag.AlwaysOnTop=true
  tag.Adornee=p
  tag.Parent=gui
  local label=make("TextLabel",tag,0,0,270,38,"")
  label.BackgroundTransparency=1
  label.TextStrokeTransparency=0.25
  tags[p]=tag
 end
 tag.Enabled=true
 tag.TextLabel.Text=s
 tag.TextLabel.TextColor3=color
end
while task.wait(0.2) do
 for p,tag in pairs(tags) do
  if not p:IsDescendantOf(workspace) then tag:Destroy() tags[p]=nil else tag.Enabled=false end
 end
 for _,p in ipairs(arena:GetChildren()) do
  local k=p.Name
  local item=p:GetAttribute("Item")
  if cfg[k] or (cfg.Items and item) then
   local s=cfg[k] and p:GetAttribute("Title") or ""
   if k=="Generator" then
    s=s.." • "..tostring(p:GetAttribute("Status")).." "..tostring(p:GetAttribute("Progress")).."%"
   end
   if cfg.Items and item then s=s.."  "..item end
   mark(p,s,k=="Killer" and Color3.fromRGB(255,130,126) or mint)
  end
 end
 for _,pl in ipairs(Players:GetPlayers()) do
  local ch=pl.Character
  if pl~=me and ch and ch:FindFirstChild("Head") then
   local tool=ch:FindFirstChildOfClass("Tool")
   local s=cfg.Survival and pl.DisplayName or ""
   if tool and cfg.Items then s=s.."  "..tool.Name end
   if s~="" then mark(ch.Head,s,mint) end
  end
 end
end
]====])
add("Script", "Server", [====[
-- Seterage • isolated practice map. Install the model in Workspace.
local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local Tween=game:GetService("TweenService")
local store
pcall(function() store=game:GetService("DataStoreService"):GetDataStore("SeteragePractice_v1") end)
local module=script.Parent.Config:Clone()
module.Name="SRConfig"
module.Parent=RS
local C=require(module)
local event=Instance.new("RemoteEvent")
event.Name="SRPractice"
event.Parent=RS
local arena=Instance.new("Folder")
arena.Name="SRArena"
arena.Parent=workspace
local cyan=Color3.fromRGB(65,225,203)
local coral=Color3.fromRGB(255,107,103)
local function part(kind,x,y,z,w,h,d,color,label)
 local p=Instance.new("Part")
 p.Name=kind
 p.Anchored=true
 p.Size=Vector3.new(w,h,d)
 p.Position=Vector3.new(x,100+y,z)
 p.Color=color
 p.Material=Enum.Material.SmoothPlastic
 p.TopSurface=Enum.SurfaceType.Smooth
 p.BottomSurface=Enum.SurfaceType.Smooth
 p:SetAttribute("Title",label or kind)
 p.Parent=arena
 return p
end
part("Floor",0,-1,0,96,2,96,Color3.fromRGB(33,39,53))
for _,s in ipairs({-1,1}) do
 part("Wall",47*s,2,0,1,4,95,cyan)
 part("Wall",0,2,47*s,95,4,1,cyan)
end
local function prompt(p,caption)
 local b=Instance.new("ProximityPrompt")
 b.ActionText=caption
 b.ObjectText=p:GetAttribute("Title")
 b.MaxActivationDistance=8
 b.RequiresLineOfSight=false
 b.Parent=p
 return b
end
local states={}
local function root(pl)
 local ch=pl.Character
 local h=ch and ch:FindFirstChildOfClass("Humanoid")
 if h and h.Health>0 then return ch:FindFirstChild("HumanoidRootPart"),h end
end
local function near(r,p,n) return r and (r.Position-p.Position).Magnitude<=n end
local function tell(pl,msg) event:FireClient(pl,"notice",msg) end
local gens={}
for i,x in ipairs({-23,0,23}) do
 local g=part("Generator",x,2,-14,5,4,4,Color3.fromRGB(87,105,134),"Генератор "..i)
 g:SetAttribute("Progress",0)
 g:SetAttribute("Status","Ожидает")
 local b=prompt(g,"Начать ремонт")
 b.Triggered:Connect(function(pl)
  local t=states[pl]
  if t and near(root(pl),g,8) then t.manual=g end
 end)
 gens[g]=b
end
for i,k in ipairs({"Vault","Window"}) do
 local x=i==1 and -15 or 15
 local p=part(k,x,1.5,5,9,3,1,cyan)
 if i==2 then
  for _,s in ipairs({-1,1}) do part("Frame",x+4*s,5,5,1,5,1,cyan) end
  part("Frame",x,8,5,9,1,1,cyan)
 end
 prompt(p,"Перелезть").Triggered:Connect(function(pl)
  local r=root(pl)
  local t=states[pl]
  if not t or not near(r,p,8) or t.busy or t.trapped then return end
  t.busy=true
  local side=r.Position.Z>5 and -1 or 1
  r.Anchored=true
  local dt=t.cfg.Fast and 0.09 or 0.42
  for _,pos in ipairs({Vector3.new(x,107,5),Vector3.new(x,103,5+side*4)}) do
   if not r.Parent then break end
   local tween=Tween:Create(r,TweenInfo.new(dt),{CFrame=CFrame.new(pos)*r.CFrame.Rotation})
   tween:Play()
   tween.Completed:Wait()
  end
  if r.Parent then r.Anchored=false end
  t.busy=false
 end)
end
part("Hook",-30,4,4,1,8,1,coral)
part("Frame",-29,8,4,3,1,1,coral)
local trap=part("Trap",0,0.2,6,5,0.4,4,coral,"Капкан")
local mud=part("Mud",0,0.1,14,15,0.2,5,Color3.fromRGB(136,99,76))
local targets={}
for i,x in ipairs({-9,0,9}) do
 local p=part("Survival",x,2.5,-30,3,5,2,cyan,"Мишень "..i)
 p:SetAttribute("Item",({"Аптечка","Фонарь","Ящик"})[i])
 targets[i]=p
end
local boss=part("Killer",25,3,16,4,6,3,coral,"Abyssal")
local function save(pl,t)
 if not store or pl.UserId<=0 then tell(pl,"Доступна только память сессии") return end
 if t.saving then t.pending=true return end
 t.saving=true
 repeat
  t.pending=false
  local snapshot=t.saved
  local ok=pcall(function() store:SetAsync(tostring(pl.UserId),snapshot) end)
  if pl.Parent==Players then tell(pl,ok and "Конфиг сохранён" or "Ошибка записи • копия в сессии") end
 until not t.pending
 t.saving=false
end
local function join(pl)
 if states[pl] then return end
 local t={cfg=C.clean(C.defaults),last=0,shot=0,score=0,grace=0}
 states[pl]=t
 local function spawnChar(ch)
  local r=ch:WaitForChild("HumanoidRootPart",10)
  if not r then return end
  t.manual=nil
  t.trapped=false
  ch:PivotTo(CFrame.new(0,104,24))
  local tool=Instance.new("Tool")
  tool.Name="Фонарь"
  tool.RequiresHandle=false
  tool.Parent=pl:WaitForChild("Backpack")
 end
 pl.CharacterAdded:Connect(spawnChar)
 if pl.Character then task.spawn(spawnChar,pl.Character) end
 if store and pl.UserId>0 then
  local ok,v=pcall(function() return store:GetAsync(tostring(pl.UserId)) end)
  if ok then t.saved=C.clean(v) else t.failed=true end
  if t.saved and t.saved.AutoLoad then t.cfg=C.clean(t.saved) end
 end
 if states[pl]~=t then return end
 local ui=Instance.new("ScreenGui")
 ui.Name="Seterage"
 ui.ResetOnSpawn=false
 local client=script.Parent.Client:Clone()
 client.Parent=ui
 ui.Parent=pl:WaitForChild("PlayerGui")
end
Players.PlayerAdded:Connect(join)
for _,pl in ipairs(Players:GetPlayers()) do task.spawn(join,pl) end
local function hit(pl,t,p,mode)
 t.score=t.score+1
 tell(pl,mode.." • "..p:GetAttribute("Title").." • очки "..t.score)
 p.Color=coral
 task.delay(0.25,function() p.Color=cyan end)
end
event.OnServerEvent:Connect(function(pl,cmd,data)
 local t=states[pl]
 if not t then return end
 local now=os.clock()
 if cmd=="init" then
  event:FireClient(pl,"cfg",t.cfg)
  if t.failed then tell(pl,"Ошибка чтения • используй импорт") end
  return
 end
 if cmd=="cfg" or cmd=="save" then
  local cfg=C.clean(data)
  if not cfg then return end
  local was=t.cfg.AutoSave
  t.cfg=cfg
  if cmd=="save" or cfg.AutoSave or was then
   t.saved=C.clean(cfg)
   t.due=now+(cmd=="save" and 0 or 3)
  end
  return
 elseif cmd=="load" then
  if t.saved then t.cfg=C.clean(t.saved) event:FireClient(pl,"cfg",t.cfg)
  else tell(pl,"Нет сохранения") end
  return
 end
 local r=root(pl)
 if not r or t.busy then return end
 if cmd=="check" then
  if t.check and t.manual and near(r,t.manual,8) and now<=t.check then
   t.check=nil
   t.nextCheck=now+4
   tell(pl,"Успех")
  end
  return
 end
 if cmd=="free" then t.trapped=false t.grace=now+3 return end
 if cmd=="duck" then t.duck=now+1 return end
 if now<t.shot or t.trapped then return end
 if cmd=="twist" then
  t.shot=now+2
  local delayTime=t.cfg.Charge and 0 or 1.3
  if delayTime>0 then tell(pl,"Twist • зарядка") end
  task.delay(delayTime,function()
   if root(pl)~=r then return end
   local found=false
   for _,p in ipairs(targets) do
    if near(r,p,18) then hit(pl,t,p,"Twist") found=true end
   end
   if not found then tell(pl,"Twist • нет мишеней в 18 studs") end
  end)
 elseif cmd=="spear" and typeof(data)=="Vector3" and math.abs(data.Magnitude-1)<0.01 then
  t.shot=now+0.65
  local dir=data.Unit
  local best,angle=nil,math.huge
  for _,p in ipairs(targets) do
   local delta=p.Position-r.Position
   local a=math.acos(math.clamp(dir:Dot(delta.Unit),-1,1))
   if a<angle and a<=math.rad(t.cfg.FOV/2) then best=p angle=a end
  end
  if best and t.cfg.Aim then
   local target=(best.Position-r.Position).Unit
   local axis=dir:Cross(target)
   if axis.Magnitude<0.0001 then axis=Vector3.yAxis end
   dir=CFrame.fromAxisAngle(axis.Unit,angle*t.cfg.Strength/100):VectorToWorldSpace(dir)
  end
  local params=RaycastParams.new()
  params.FilterType=Enum.RaycastFilterType.Include
  params.FilterDescendantsInstances=targets
  local result=workspace:Raycast(r.Position,dir*100,params)
  if result then hit(pl,t,result.Instance,"Veil") else tell(pl,"Veil • промах") end
 end
end)
local nextPulse=os.clock()+8
local warned=false
task.spawn(function()
 while task.wait(0.2) do
  local now=os.clock()
  local active={}
  local pulse=now>=nextPulse
  for pl,t in pairs(states) do
   if t.due and now>=t.due then t.due=nil task.spawn(save,pl,t) end
   local r,h=root(pl)
   local c=t.cfg
   if r and not t.busy then
    if not near(r,trap,4.5) then t.out=true
    elseif t.out and now>=t.grace then t.trapped=true t.out=false end
    if c.AutoTrap then t.trapped=false end
    if t.trapped then tell(pl,"Капкан • нажми Free") end
    local zone=near(r,boss,18)
    if zone and not warned and nextPulse-now<=1 then tell(pl,"Abyssal M2 • Duck!") end
    local duck=(t.duck or 0)>now or (zone and c.Crouch and nextPulse-now<=0.6)
    if pulse and zone then
     if duck then tell(pl,"M2 • уклонение") else t.slow=now+2 tell(pl,"M2 • замедление") end
    end
    if not t.hum or t.hum~=h then t.hum=h t.hip=h.HipHeight end
    h.HipHeight=duck and math.max(0,t.hip-1) or t.hip
    local slow=near(r,mud,7) or (t.slow or 0)>now
    h.WalkSpeed=t.trapped and 0 or (slow and not c.NoSlow and 7 or 16)
    if t.manual and (not near(r,t.manual,8) or t.manual:GetAttribute("Progress")==100) then t.manual=nil end
    if not t.manual or c.AutoGen then
     t.check=nil
     t.nextCheck=now+3
    elseif t.check and now>t.check then
     t.manual=nil
     t.check=nil
     tell(pl,"Проверка пропущена • начни снова")
    elseif not t.check and now>=(t.nextCheck or 0) then
     t.check=now+2
     tell(pl,"Нажми Check за 2 секунды")
    end
    for g in pairs(gens) do
     if not t.trapped and near(r,g,8) and (c.AutoGen or (t.manual==g and not t.check)) then active[g]=true end
    end
    if c.Dagger and now>=(t.dagger or 0) then
     for _,p in ipairs(targets) do
      if near(r,p,c.Radius) then hit(pl,t,p,"Dagger") t.dagger=now+1 break end
     end
    end
   end
  end
  if nextPulse-now<=1 then warned=true end
  if pulse then nextPulse=now+8 warned=false end
  for g,b in pairs(gens) do
   local value=g:GetAttribute("Progress")
   if active[g] then value=math.min(100,value+2) end
   g:SetAttribute("Progress",value)
   g:SetAttribute("Status",value==100 and "Готов" or active[g] and "Ремонт" or value>0 and "Пауза" or "Ожидает")
   b.Enabled=value<100
   if value==100 then g.Color=cyan end
  end
 end
end)
local function leave(pl)
 local t=states[pl]
 states[pl]=nil
 if t and t.due then t.due=nil save(pl,t) end
end
Players.PlayerRemoving:Connect(leave)
game:BindToClose(function()
 for pl,t in pairs(states) do
  if t.due then task.spawn(leave,pl) end
  while t.saving do task.wait() end
 end
end)
]====])
model.Parent = workspace
print("Seterage installed. Press Play.")
