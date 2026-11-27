-- Hyper Ragdoll Hub V1.4 | Update 2 | Made by xbolitas
-- Rayfield Gen 2 | NPC sandbox features | Mobile / PC
-- Combat and throw boost are experimental; server validation may reject local changes.
repeat task.wait() until game:IsLoaded()
local P=game:GetService('Players')
local R=game:GetService('RunService')
local L=game:GetService('Lighting')
local U=game:GetService('UserInputService')
local G=game:GetService('StarterGui')
local me=P.LocalPlayer
local Rayfield=loadstring(game:HttpGet('https://sirius.menu/gen2'))()
local W=Rayfield:CreateWindow({name='Hyper Ragdoll Hub',subtitle='V1.4 | Made by xbolitas',sidebarLayout=true})
local tabs={}
for _,n in ipairs({'Main','Movement','Physics','Combat','Throw','Visuals','Players','Settings'}) do tabs[n]=W:CreateTab({name=n}) end
local S={Speed=16,Jump=50,SpeedOn=false,JumpOn=false,InfiniteJump=false,Ragdoll=false,Spin=false,SpinSpeed=15,Launch=100,Fling=150,Aura=false,Range=50,AutoAttack=false,Delay=0.35,Hits=4,ThrowOn=false,ThrowForce=2,FOVOn=false,FOV=70,Fullbright=false,Animations=true,ExtraEffects=true,AnimationSpeed=1}
local defaults=table.clone(S)
local controls,connections,frozen={}, {}, {}
local running=true
local spectate=nil
local busy=false
local combatGeneration=0
local originals=setmetatable({},{__mode='k'})
local originalLight={Brightness=L.Brightness,Ambient=L.Ambient,OutdoorAmbient=L.OutdoorAmbient,ClockTime=L.ClockTime,FogEnd=L.FogEnd,GlobalShadows=L.GlobalShadows}
local originalCameraMode=me.CameraMode
local originalFOV=workspace.CurrentCamera and workspace.CurrentCamera.FieldOfView or 70
local function notify(msg) pcall(function() G:SetCore('SendNotification',{Title='Hyper Ragdoll Hub',Text=tostring(msg),Duration=4}) end) end
local function connect(signal,fn) local c=signal:Connect(fn); table.insert(connections,c); return c end
local function button(t,n,fn) return tabs[t]:CreateButton({name=n,callback=function() local ok,e=pcall(fn); if not ok then notify(e) end end}) end
local function toggle(t,n,k,fn) controls[k]=tabs[t]:CreateToggle({name=n,value=S[k],callback=function(v) S[k]=v; if fn then fn(v) end end}) end
local function slider(t,n,k,a,b,step) controls[k]=tabs[t]:CreateSlider({name=n,range={a,b},increment=step,value=S[k],callback=function(v) S[k]=v end}) end
local function section(t,n) tabs[t]:CreateSection({name=n}) end
local function set(k,v) S[k]=v; if controls[k] then pcall(function() controls[k]:Set(v) end) end end
local function character() local c=me.Character; if c then return c,c:FindFirstChildOfClass('Humanoid'),c:FindFirstChild('HumanoidRootPart') end end
local function saveHumanoid(h) if h and not originals[h] then originals[h]={WalkSpeed=h.WalkSpeed,JumpPower=h.JumpPower,UseJumpPower=h.UseJumpPower,AutoRotate=h.AutoRotate,PlatformStand=h.PlatformStand} end end
local function restoreHumanoid(h,key) if h and originals[h] then if key then h[key]=originals[h][key] else for k,v in pairs(originals[h]) do h[k]=v end end end end
local function npc(model)
 if not model or not model:IsA('Model') or P:GetPlayerFromCharacter(model) then return end
 local h=model:FindFirstChildOfClass('Humanoid')
 local root=model:FindFirstChild('HumanoidRootPart') or model.PrimaryPart or model:FindFirstChild('UpperTorso') or model:FindFirstChild('Torso')
 if not root or not root:IsA('BasePart') then return end
 -- Do not include arbitrary map models or player characters.
 local name=string.lower(model.Name)
 if not h and not (string.find(name,'dummy',1,true) and model:FindFirstChild('Head')) then return end
 if model:IsDescendantOf(me.Character or me) then return end
 for _,p in ipairs(P:GetPlayers()) do if p.Character and model:IsDescendantOf(p.Character) then return end end
 return {model=model,hum=h,root=root,head=model:FindFirstChild('Head')}
end
local cache,lastScan={},-math.huge
local function dummies(force)
 if not force and os.clock()-lastScan<0.6 then return cache end
 lastScan=os.clock(); local result,seen={},{}
 for _,obj in ipairs(workspace:GetDescendants()) do
  local m
  if obj:IsA('Humanoid') then m=obj.Parent elseif obj:IsA('Model') and string.find(string.lower(obj.Name),'dummy',1,true) then m=obj end
  if m and not seen[m] then seen[m]=true; local d=npc(m); if d then table.insert(result,d) end end
 end
 cache=result; return result
end
local function valid(d) return d and d.model.Parent and d.root.Parent and (not d.hum or d.hum.Health>0) end
local function nearest(maximum)
 local _,_,root=character(); if not root then return end
 local best,dist=nil,maximum or math.huge
 for _,d in ipairs(dummies()) do if valid(d) then local n=(d.root.Position-root.Position).Magnitude; if n<dist then best,dist=d,n end end end
 return best,dist
end
local function restoreLighting() for k,v in pairs(originalLight) do L[k]=v end end
local function stopSpectate() spectate=nil; local _,h=character(); local cam=workspace.CurrentCamera; if cam and h then cam.CameraType=Enum.CameraType.Custom; cam.CameraSubject=h end end
local function recover() set('Ragdoll',false); set('Spin',false); local _,h,root=character(); if h then saveHumanoid(h); h.PlatformStand=false; h.Sit=false; h.AutoRotate=true; h:ChangeState(Enum.HumanoidStateType.GettingUp) end; if root then root.AssemblyLinearVelocity=Vector3.zero; root.AssemblyAngularVelocity=Vector3.zero end end
local function unfreeze() for part,old in pairs(frozen) do if part.Parent then part.Anchored=old end end; table.clear(frozen) end
local function equipped() local c=me.Character; return c and c:FindFirstChildOfClass('Tool') end
local function attackOnce() local t=equipped(); if not t then return false end; t:Activate(); return true end
-- Standard Roblox Tool activation, not guessed game-specific damage events.
local function attackDummy(d,generation)
 if not valid(d) then return false end
 local _,h,root=character(); local t=equipped()
 if not h or not root or not t or h.Health<=0 then return false end
 local aim=d.head and d.head:IsA('BasePart') and d.head or d.root
 for i=1,S.Hits do
  if not running or generation~=combatGeneration or not valid(d) or equipped()~=t then break end
  local cam=workspace.CurrentCamera
  local flat=Vector3.new(aim.Position.X,root.Position.Y,aim.Position.Z)
  if (flat-root.Position).Magnitude>0.05 then root.CFrame=CFrame.lookAt(root.Position,flat) end
  local delta=aim.Position-root.Position
  if delta.Magnitude>5 then h:MoveTo(d.root.Position) else h:MoveTo(root.Position) end
  if cam and (aim.Position-cam.CFrame.Position).Magnitude>0.05 then cam.CFrame=CFrame.lookAt(cam.CFrame.Position,aim.Position) end
  t:Activate(); task.wait(S.Delay); t:Deactivate()
 end
 if h.Parent and root.Parent then h:MoveTo(root.Position) end
 return true
end
local function startCombat(all)
 if busy then notify('Combat already running'); return end
 if not equipped() then notify('Equip a Roblox Tool first. Custom hotbar may not be supported.'); return end
 local list=all and table.clone(dummies(true)) or {nearest()}
 if not list[1] then notify('No NPC detected'); return end
 busy=true; combatGeneration=combatGeneration+1; local generation=combatGeneration
 task.spawn(function()
  local processed=0
  local ok,err=pcall(function() for _,d in ipairs(list) do if generation~=combatGeneration or not running then break end; if attackDummy(d,generation) then processed=processed+1 end end end)
  busy=false; if not ok then notify(err) else notify('Attack attempts: '..processed..' (KO not verified)') end
 end)
end
local function stopCombat() combatGeneration=combatGeneration+1; set('Aura',false); set('AutoAttack',false); local _,h,r=character(); if h and r then h:MoveTo(r.Position) end end
section('Main','Hyper Ragdoll Hub V1.4')
tabs.Main:CreateText({text='Made by xbolitas | Update 2 | NPC sandbox'})
button('Main','Check Dummies',function() notify('NPCs detected: '..#dummies(true)) end)
button('Main','Player Count',function() notify('Players: '..#P:GetPlayers()) end)
button('Main','Reset Character',function() local _,h=character(); if h then h.Health=0 end end)
button('Main','Recover Character',recover)
section('Movement','Speed and Jump')
toggle('Movement','Enable Walk Speed','SpeedOn',function(v) if not v then local _,h=character(); restoreHumanoid(h,'WalkSpeed') end end)
slider('Movement','Walk Speed','Speed',0,200,1)
toggle('Movement','Enable Jump Power','JumpOn',function(v) if not v then local _,h=character(); restoreHumanoid(h,'JumpPower'); restoreHumanoid(h,'UseJumpPower') end end)
slider('Movement','Jump Power','Jump',0,300,5)
toggle('Movement','Infinite Jump','InfiniteJump')
button('Movement','Jump',function() local _,h=character(); if h then h.Jump=true end end)
connect(U.JumpRequest,function() if S.InfiniteJump then local _,h=character(); if h then h:ChangeState(Enum.HumanoidStateType.Jumping) end end end)
section('Physics','Ragdoll')
toggle('Physics','Self Ragdoll','Ragdoll',function(v) local _,h=character(); if h then saveHumanoid(h); h.PlatformStand=v; h.AutoRotate=not v; h:ChangeState(v and Enum.HumanoidStateType.Physics or Enum.HumanoidStateType.GettingUp) end end)
button('Physics','Unragdoll',recover)
slider('Physics','Launch Power','Launch',25,500,5)
button('Physics','Launch Up',function() local _,_,r=character(); if r then r.AssemblyLinearVelocity=Vector3.new(0,S.Launch,0) end end)
button('Physics','Launch Forward',function() local _,_,r=character(); if r then r.AssemblyLinearVelocity=r.CFrame.LookVector*S.Launch+Vector3.new(0,30,0) end end)
button('Physics','Random Launch',function() local _,_,r=character(); if r then local p=S.Launch; r.AssemblyLinearVelocity=Vector3.new(math.random(-p,p),p,math.random(-p,p)) end end)
toggle('Physics','Spin','Spin',function(v) if not v then local _,_,r=character(); if r then r.AssemblyAngularVelocity=Vector3.zero end end end)
slider('Physics','Spin Speed','SpinSpeed',1,100,1)
button('Physics','Stop Velocity',function() set('Spin',false); local _,_,r=character(); if r then r.AssemblyLinearVelocity=Vector3.zero; r.AssemblyAngularVelocity=Vector3.zero end end)
section('Combat','Weapon attacks (experimental)')
tabs.Combat:CreateText({text='Equip a weapon first. Attacks use Tool:Activate; KOs depend on game logic.'})
button('Combat','Kill All Dummies (attempt)',function() startCombat(true) end)
button('Combat','Kill Nearest (attempt)',function() startCombat(false) end)
toggle('Combat','Kill Aura (attempt)','Aura')
slider('Combat','Aura Range','Range',5,150,5)
slider('Combat','Hits per Target','Hits',1,20,1)
slider('Combat','Attack Delay','Delay',0.2,2,0.05)
button('Combat','Stop Combat',stopCombat)
button('Combat','Check Equipped Weapon',function() local t=equipped(); notify(t and ('Tool: '..t.Name) or 'No Roblox Tool detected; custom hotbar may be in use') end)
toggle('Combat','Auto Attack','AutoAttack')
button('Combat','Attack Once',function() if not attackOnce() then notify('No Tool equipped') end end)
section('Combat','NPC Physics (local)')
slider('Combat','Fling Power','Fling',20,500,10)
local function fling(d) if valid(d) then local p=S.Fling; d.root.AssemblyLinearVelocity=Vector3.new(math.random(-p,p),p,math.random(-p,p)) end end
button('Combat','Fling All Dummies',function() for _,d in ipairs(dummies(true)) do fling(d) end end)
button('Combat','Fling Nearest',function() fling(nearest()) end)
button('Combat','Bring All Dummies',function() local _,_,r=character(); if r then for i,d in ipairs(dummies(true)) do if valid(d) then local a=i*0.8; d.model:PivotTo(r.CFrame*CFrame.new(math.cos(a)*8,0,math.sin(a)*8)) end end end end)
button('Combat','Bring Nearest',function() local _,_,r=character(); local d=nearest(); if r and valid(d) then d.model:PivotTo(r.CFrame*CFrame.new(0,0,-6)) end end)
button('Combat','Freeze All Dummies',function() for _,d in ipairs(dummies(true)) do for _,p in ipairs(d.model:GetDescendants()) do if p:IsA('BasePart') then if frozen[p]==nil then frozen[p]=p.Anchored end; p.Anchored=true end end end end)
button('Combat','Unfreeze All Dummies',unfreeze)
section('Throw','Throw Force (experimental)')
tabs.Throw:CreateText({text='Enable boost, grab a nearby dummy and throw normally. Boost detects sudden launch velocity; server ownership may prevent changes.'})
toggle('Throw','Enable Throw Boost','ThrowOn')
slider('Throw','Throw Force Multiplier','ThrowForce',1,10,0.5)
local samples=setmetatable({},{__mode='k'})
local function boost(d,v)
 if not valid(d) or d.root.Anchored then return false end
 local speed=math.min(v.Magnitude*S.ThrowForce,450)
 if speed<0.1 then return false end
 d.root.AssemblyLinearVelocity=v.Unit*speed
 return true
end
button('Throw','Boost Nearest Moving Dummy',function() local d=nearest(40); if not d then notify('No nearby NPC'); return end; local v=d.root.AssemblyLinearVelocity; if v.Magnitude<5 then notify('Dummy is not moving'); return end; if boost(d,v) then notify('Local boost applied; replication unverified') end end)
button('Throw','Throw Nearest Forward',function() local d=nearest(25); local cam=workspace.CurrentCamera; if d and cam then d.root.AssemblyLinearVelocity=cam.CFrame.LookVector*math.min(70*S.ThrowForce,450)+Vector3.new(0,12,0); notify('Local throw attempted') else notify('No nearby NPC') end end)
section('Visuals','Lighting and Camera')
toggle('Visuals','Fullbright','Fullbright',function(v) if not v then restoreLighting() end end)
toggle('Visuals','Custom FOV','FOVOn',function(v) if not v and workspace.CurrentCamera then workspace.CurrentCamera.FieldOfView=originalFOV end end)
slider('Visuals','Field of View','FOV',40,120,1)
button('Visuals','First Person',function() me.CameraMode=Enum.CameraMode.LockFirstPerson end)
button('Visuals','Third Person',function() me.CameraMode=Enum.CameraMode.Classic end)
button('Visuals','Remove Fog',function() L.FogEnd=100000 end)
button('Visuals','Restore Lighting',function() set('Fullbright',false); restoreLighting() end)
local function spectateStep(direction)
 local list={}; for _,p in ipairs(P:GetPlayers()) do if p~=me and p.Character and p.Character:FindFirstChildOfClass('Humanoid') then table.insert(list,p) end end
 if #list==0 then notify('No other players'); return end
 local i=table.find(list,spectate); i=i and ((i-1+direction)%#list)+1 or (direction>0 and 1 or #list); spectate=list[i]; notify('Spectating: '..spectate.Name)
end
section('Players','Spectator')
button('Players','Spectate Next Player',function() spectateStep(1) end)
button('Players','Spectate Previous Player',function() spectateStep(-1) end)
button('Players','Stop Spectating',stopSpectate)
connect(P.PlayerRemoving,function(p) if p==spectate then stopSpectate() end end)
local function restoreAll()
 stopCombat(); for k,v in pairs(defaults) do set(k,v) end; recover(); unfreeze(); restoreLighting(); stopSpectate(); local _,h=character(); restoreHumanoid(h); me.CameraMode=originalCameraMode; if workspace.CurrentCamera then workspace.CurrentCamera.FieldOfView=originalFOV end; table.clear(samples)
end
section('Settings','Motion Studio')
tabs.Settings:CreateText({text='Motion effects are UI-only. Disable extra effects for weaker devices.'})
toggle('Settings','Enable UI Animations','Animations')
toggle('Settings','Extra Glow and Ripples','ExtraEffects')
slider('Settings','Animation Speed','AnimationSpeed',0.5,2,0.1)
section('Settings','Hub Management')
button('Settings','Restore All Settings',function() restoreAll(); notify('Settings restored') end)
button('Settings','Disable All Features',function() restoreAll(); notify('Features disabled') end)
button('Settings','Unload Script',function() restoreAll(); running=false; for _,c in ipairs(connections) do c:Disconnect() end; table.clear(connections); W:Unload() end)
connect(P.LocalPlayer.CharacterAdded,function(c) local h=c:WaitForChild('Humanoid',10); if h then saveHumanoid(h) end end)
connect(R.Heartbeat,function()
 local _,h,root=character(); if h then saveHumanoid(h); if S.SpeedOn then h.WalkSpeed=S.Speed end; if S.JumpOn then h.UseJumpPower=true; h.JumpPower=S.Jump end; if S.Ragdoll then h.PlatformStand=true end end
 if root and S.Spin then root.AssemblyAngularVelocity=Vector3.new(0,S.SpinSpeed,0) end
 if S.Fullbright then L.Brightness=3; L.ClockTime=14; L.GlobalShadows=false; L.FogEnd=100000; L.Ambient=Color3.fromRGB(180,180,180); L.OutdoorAmbient=L.Ambient end
end)
connect(R.RenderStepped,function() local cam=workspace.CurrentCamera; if not cam then return end; if S.FOVOn then cam.FieldOfView=S.FOV end; if spectate and spectate.Character then local h=spectate.Character:FindFirstChildOfClass('Humanoid'); if h then cam.CameraSubject=h end end end)
task.spawn(function()
 while running do task.wait(0.05); if not running then break end
  if S.ThrowOn then
   local _,_,root=character(); local cam=workspace.CurrentCamera; local now=os.clock()
   if root and cam then for _,d in ipairs(dummies()) do if valid(d) then
    local distance=(d.root.Position-root.Position).Magnitude; local v=d.root.AssemblyLinearVelocity; local speed=v.Magnitude
    local old=samples[d.root]; local lastBoost=old and old.lastBoost or -math.huge
    -- Only a nearby, previously slow NPC suddenly launched in camera direction.
    if old and now-old.time<0.25 and old.distance<22 and distance<40 and old.speed<18 and speed>35 and speed-old.speed>22 and v.Unit:Dot(cam.CFrame.LookVector)>0.45 and now-lastBoost>2 then
      if boost(d,v) then lastBoost=now end
    end
    samples[d.root]={distance=distance,speed=speed,time=now,lastBoost=lastBoost}
   end end end
  elseif next(samples) then table.clear(samples) end
 end
end)
task.spawn(function()
 while running do task.wait(math.max(0.2,S.Delay)); if not running then break end
  if not busy then
   if S.Aura then local d=nearest(S.Range); if d and equipped() then busy=true; local ok,e=pcall(attackDummy,d,combatGeneration); busy=false; if not ok then notify(e); set('Aura',false) end end
   elseif S.AutoAttack then pcall(attackOnce) end
  end
 end
end)
-- Animation errors must never prevent the original hub from loading.
local motionOK,motionError=pcall(function()
-- =====================================
-- MOTION ENGINE | UI-only, no game hooks
-- =====================================
do
 local TweenService=game:GetService('TweenService')
 local accent=Color3.fromRGB(125,170,255)
 local accent2=Color3.fromRGB(184,139,255)
 local rows,selectors={},{}
 local tweens=setmetatable({},{__mode='k'})
 local function motionTime(t) return math.max(0.06,t/math.max(0.5,S.AnimationSpeed)) end
 local function play(obj,channel,duration,props,style)
  if not obj or not obj.Parent then return end
  local channels=tweens[obj]
  if not channels then channels={}; tweens[obj]=channels end
  local previous=channels[channel]
  if previous then previous:Cancel() end
  local tw=TweenService:Create(obj,TweenInfo.new(motionTime(duration),style or Enum.EasingStyle.Quint,Enum.EasingDirection.Out),props)
  channels[channel]=tw
  tw:Play()
  return tw
 end
 local function resetMotion()
  for _,channels in pairs(tweens) do for _,tw in pairs(channels) do tw:Cancel() end end; table.clear(tweens)
  for _,collection in ipairs({rows,selectors}) do
   for _,fx in pairs(collection) do
    fx.ticket=fx.ticket+1
    if fx.layer.Parent then
     fx.layer.BackgroundTransparency=1
     fx.stroke.Transparency=1
     fx.sweep.BackgroundTransparency=1
     fx.gradient.Offset=Vector2.new(-1,0)
     fx.scale.Scale=1
     if fx.rowScale then fx.rowScale.Scale=1 end
     for _,child in ipairs(fx.layer:GetChildren()) do if child.Name=='MotionRipple' then child:Destroy() end end
    end
   end
  end
 end
 local function add(class,parent,props)
  local o=Instance.new(class)
  for k,v in pairs(props) do o[k]=v end
  o.Parent=parent
  return o
 end
 local function build(row,kind,interact)
  if typeof(row)~='Instance' or not row:IsA('GuiObject') then return end
  -- An overlay must not become a child managed by a native layout.
  if row:FindFirstChildOfClass('UIListLayout') or row:FindFirstChildOfClass('UIGridLayout') or row:FindFirstChildOfClass('UIPageLayout') or row:FindFirstChildOfClass('UITableLayout') then return end
  local baseCorner=row:FindFirstChildOfClass('UICorner')
  local radius=baseCorner and baseCorner.CornerRadius or UDim.new(0,10)
  local layer=add('Frame',row,{Name='HyperMotionFX',Size=UDim2.fromScale(1,1),BackgroundColor3=accent,BackgroundTransparency=1,BorderSizePixel=0,Active=false,Selectable=false,ClipsDescendants=true,ZIndex=row.ZIndex+1})
  add('UICorner',layer,{CornerRadius=radius})
  local scale=add('UIScale',layer,{Scale=1})
  local stroke=add('UIStroke',layer,{ApplyStrokeMode=Enum.ApplyStrokeMode.Border,Color=accent,Thickness=1.4,Transparency=1})
  add('UIGradient',stroke,{Color=ColorSequence.new(accent,accent2),Rotation=20})
  local sweep=add('Frame',layer,{Name='LightSweep',Size=UDim2.fromScale(1,1),BackgroundColor3=Color3.new(1,1,1),BackgroundTransparency=1,BorderSizePixel=0,Active=false,ZIndex=layer.ZIndex})
  add('UICorner',sweep,{CornerRadius=radius})
  local gradient=add('UIGradient',sweep,{Rotation=20,Offset=Vector2.new(-1,0),Color=ColorSequence.new(accent,accent2),Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(0.44,1),NumberSequenceKeypoint.new(0.5,0.12),NumberSequenceKeypoint.new(0.56,1),NumberSequenceKeypoint.new(1,1)})})
  -- Do not replace Rayfield's own UIScale or scale sliders/scrolling frames.
  local rowScale
  if kind~='Slider' and not row:FindFirstChildOfClass('UIScale') then rowScale=add('UIScale',row,{Name='HyperMotionScale',Scale=1}) end
  local fx={row=row,layer=layer,stroke=stroke,sweep=sweep,gradient=gradient,scale=scale,rowScale=rowScale,ticket=0,lastPress=-math.huge,hover=false,kind=kind}
  local function available() return running and S.Animations and layer.Parent~=nil and row.Visible end
  local function hover(on)
   fx.hover=on
   if not available() then return end
   play(layer,'fill',0.22,{BackgroundTransparency=on and 0.95 or 1})
   play(stroke,'edge',0.27,{Transparency=on and 0.35 or 1})
   if on and S.ExtraEffects then
    gradient.Offset=Vector2.new(-1,0); sweep.BackgroundTransparency=0.88
    play(gradient,'sweep',0.64,{Offset=Vector2.new(1,0)})
    play(sweep,'fade',0.7,{BackgroundTransparency=1})
   end
  end
  local function press(input)
   if not available() then return end
   if input.UserInputType~=Enum.UserInputType.Touch and input.UserInputType~=Enum.UserInputType.MouseButton1 then return end
   if os.clock()-fx.lastPress<0.08 then return end
   fx.lastPress=os.clock(); fx.ticket=fx.ticket+1; local ticket=fx.ticket
   play(stroke,'edge',0.1,{Transparency=0.06})
   play(layer,'fill',0.1,{BackgroundTransparency=0.88})
   if rowScale then play(rowScale,'spring',0.1,{Scale=0.976}) else play(scale,'spring',0.1,{Scale=0.98}) end
   if S.ExtraEffects then
    -- Keep at most two short-lived ripples per control, even under rapid taps.
    local ripples={}; for _,child in ipairs(layer:GetChildren()) do if child.Name=='MotionRipple' then table.insert(ripples,child) end end
    if #ripples>=2 then ripples[1]:Destroy() end
    local pos=input.Position; local origin=row.AbsolutePosition; local size=row.AbsoluteSize
    local x=math.clamp(pos.X-origin.X,0,size.X); local y=math.clamp(pos.Y-origin.Y,0,size.Y)
    local diameter=math.max(size.X,size.Y)*2.2
    local ripple=add('Frame',layer,{Name='MotionRipple',AnchorPoint=Vector2.new(0.5,0.5),Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(2,2),BackgroundColor3=accent,BackgroundTransparency=0.77,BorderSizePixel=0,ZIndex=layer.ZIndex,Active=false})
    add('UICorner',ripple,{CornerRadius=UDim.new(1,0)})
    play(ripple,'ripple',0.46,{Size=UDim2.fromOffset(diameter,diameter),BackgroundTransparency=1})
    task.delay(motionTime(0.5),function() if ripple.Parent then ripple:Destroy() end end)
   end
   task.delay(motionTime(0.11),function()
    if not available() or ticket~=fx.ticket then return end
    play(rowScale or scale,'spring',0.36,{Scale=1},Enum.EasingStyle.Back)
    play(layer,'fill',0.28,{BackgroundTransparency=fx.hover and 0.95 or 1})
    play(stroke,'edge',0.32,{Transparency=fx.hover and 0.35 or 1})
   end)
  end
  connect(row.MouseEnter,function() if U.MouseEnabled then hover(true) end end)
  connect(row.MouseLeave,function() hover(false) end)
  connect(row.InputBegan,press)
  if typeof(interact)=='Instance' and interact:IsA('GuiObject') and interact~=row then connect(interact.InputBegan,press) end
  -- Catch slider tracks and knobs without modifying their input callbacks.
  if kind=='Slider' then for _,child in ipairs(row:GetDescendants()) do if child:IsA('GuiButton') and child~=interact then connect(child.InputBegan,press) end end end
  return fx
 end
 local function intro(fx,index)
  if not fx or not S.Animations then return end
  fx.ticket=fx.ticket+1; local ticket=fx.ticket
  local delayTime=math.min(index-1,12)*motionTime(0.025)
  task.delay(delayTime,function()
   if not running or not S.Animations or ticket~=fx.ticket or not fx.layer.Parent then return end
   if fx.rowScale then
    fx.rowScale.Scale=0.965
    play(fx.rowScale,'spring',0.48,{Scale=1},Enum.EasingStyle.Back)
   end
   fx.stroke.Transparency=0.25
   fx.layer.BackgroundTransparency=0.93
   play(fx.stroke,'edge',0.52,{Transparency=fx.hover and 0.35 or 1})
   play(fx.layer,'fill',0.48,{BackgroundTransparency=fx.hover and 0.95 or 1})
   if S.ExtraEffects then
    fx.gradient.Offset=Vector2.new(-1,0); fx.sweep.BackgroundTransparency=0.9
    play(fx.gradient,'sweep',0.65,{Offset=Vector2.new(1,0)})
    play(fx.sweep,'fade',0.75,{BackgroundTransparency=1})
   end
  end)
 end
 local function decorate()
  for _,tab in pairs(tabs) do
   local pageRows={}; rows[tab]=pageRows
   for _,element in ipairs(tab.elements or {}) do
    local kind=element.__type or 'Element'
    local ok,fx=pcall(build,element.main,kind,element.interact)
    if ok and fx then table.insert(pageRows,fx) end
   end
   local ok,fx=pcall(build,tab.topbarItem,'Tab',tab.topbarItemInteract)
   if ok then selectors[tab]=fx end
  end
 end
 local main=W.main
 local windowScale,windowStroke,windowGradient
 if typeof(main)=='Instance' and main:IsA('GuiObject') then
  if not main:FindFirstChildOfClass('UIScale') then windowScale=add('UIScale',main,{Name='HyperWindowMotion',Scale=1}) end
  windowStroke=add('UIStroke',main,{Name='HyperWindowGlow',ApplyStrokeMode=Enum.ApplyStrokeMode.Border,Color=accent,Thickness=1.5,Transparency=1})
  windowGradient=add('UIGradient',windowStroke,{Color=ColorSequence.new(accent,accent2),Rotation=0})
 end
 local function windowIntro()
  if not S.Animations then return end
  if windowScale and windowScale.Parent then windowScale.Scale=0.94; play(windowScale,'open',0.53,{Scale=1},Enum.EasingStyle.Back) end
  if windowStroke and windowStroke.Parent then
   windowStroke.Transparency=0.22; play(windowStroke,'glow',0.95,{Transparency=1})
   windowGradient.Rotation=0; play(windowGradient,'rotate',0.85,{Rotation=360})
  end
 end
 local function pageIntro(tab)
  if not S.Animations then return end
  for i,fx in ipairs(rows[tab] or {}) do intro(fx,i) end
  if selectors[tab] then intro(selectors[tab],1) end
 end
 decorate()
 local lastTab,lastShown,lastEnabled,lastExtra=nil,false,S.Animations,S.ExtraEffects
 local elapsed=0
 connect(R.Heartbeat,function(dt)
  elapsed=elapsed+dt; if elapsed<0.075 then return end; elapsed=0
  if W.unloaded then return end
  local shown=main and main.Parent~=nil and main.Visible and not W.hidden and (not W.screenGui or W.screenGui.Enabled)
  if lastEnabled~=S.Animations or lastExtra~=S.ExtraEffects then
   resetMotion()
   if windowScale and windowScale.Parent then windowScale.Scale=1 end
   if windowStroke and windowStroke.Parent then windowStroke.Transparency=1 end
   lastEnabled=S.Animations; lastExtra=S.ExtraEffects
   if shown and S.Animations then windowIntro(); pageIntro(W.selectedTab) end
  elseif shown and not lastShown then windowIntro(); pageIntro(W.selectedTab)
  elseif shown and W.selectedTab~=lastTab then pageIntro(W.selectedTab) end
  lastShown=shown; lastTab=W.selectedTab
 end)
end

end)
if not motionOK then warn('[Hyper Motion] '..tostring(motionError)) end
notify('Hyper Ragdoll Hub V1.4 loaded!')
