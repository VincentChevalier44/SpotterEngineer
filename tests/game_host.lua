-- Simulation minimale du point d'entrée CSP, dans un interpréteur dédié.
-- Les clés, le journal, le stockage et tous les appels audio restent en mémoire.
local oldIO=io
local startApp=assert(loadfile('SpotterEngineer.lua'))

io={}; os={clock=function() return t end,preciseClock=function()return t end,time=function() return 100000+math.floor(t) end}; getup=debug.getupvalue
unpack=table.unpack or unpack; math.atan2=math.atan2 or math.atan
function captured(f,target)
 for i=1,300 do local name,value=getup(f,i) if name==target then return value end end
end
function vec2(x,y)return {x=x or 0,y=y or x or 0} end;script={}; SPE_TEST={}; ac={}; t=0; shared={}; unload={}; warnings={}; logs={}; writes=0; failSave=false; desk=1; incoming={}; audio={}; duration=1
function ac.load(k) return shared[k] end
function ac.store(k,v) shared[k]=v end
function ac.log(item) warnings[#warnings+1]=item end
function ac.onRelease(fn) unload[#unload+1]=fn end
function quit() for _,fn in ipairs(unload) do fn() end end
Port=require('src/port')
C=require('src/config'); U=require("src/update"); Layout=require('src/bridge_layout'); V=require('src/voice'); Say=require('src/say'); Catalog=require('src/catalog'); PK=require("src/packs")
Port.appDir=function() return 'app' end; Port.ownVersion=function() return 'Beta 2.3.2' end; Port.detect=function() return true,true,'Beta 2.1.0' end
Port.loadSettings=function()return incoming end
Port.saveSettings=function(x) writes=writes+1; if failSave then return false,"IO" end; saved=x; return true end
Port.journalOpen=function()return true,false end; Port.journalWrite=function(text) logs[#logs+1]=text end; Port.journalFlush=function()return true end
Port.desktop=function()return desk end; Port.screen=function()return {x=1920,y=1080} end
Port.voiceFiles=function() return setmetatable({},{__index=function()return true end}),857 end
Port.warm=function() end; Port.warmStep=function() end
Port.prepare=function(path,vol)return {path=path,vol=vol}end
Port.start=function(h) h.to=t+duration; audio[#audio+1]={at=t,path=h.path} end
Port.play=function(path,vol)local h=Port.prepare(path,vol);Port.start(h);return h end
Port.playing=function(h) return not h.stopped and h.to>=t end
Port.stop=function(h)h.stopped=true end
Port.trackLateral=function(x)return x end; Port.trackKey=function()return "mock" end
Port.carData=function()return {curves={},compounds={},source='linear',tank=100} end
function initFields(fields)
 local r={}
 for _,f in ipairs(fields) do if f[2]=='bool' then r[f[1]]=false elseif f[2]=='string' then r[f[1]]='' else r[f[1]]=0 end end
 return r
end
hello={heartbeat=1,bridgeVersion=Layout.version,release="Beta 2.1.0",closed=false}
d=initFields(Layout.fields);d.ready=true;d.enabled=true;d.slowCar=-1;d.giveBack=-1;d.zoneCar=-1;d.standing='none';d.panelDecided='none';d.pitState='off';d.safetyPhase='none';d.neutralMode='local';d.raceKnown=true;d.raceLapsLeft=8;d.cars={}
Port.bridgeOpen=function()return hello,d,nil end;Port.planOpen=function()return nil end
session={type=3,laps=10,hasAdditionalLap=false,isTimedRace=false}
sim={isPaused=false,isReplayActive=false,isOnlineRace=false,currentSessionIndex=0,raceSessionType=3,sessionTimeLeft=0,fuelConsumptionRate=1,trackLengthM=5000,roadGrip=1,isSessionStarted=true,currentSessionTime=0,carsCount=1,focusedCar=0}
function ac.getSession() return session end; function ac.getSim() return sim end
cars={}
function addcar(i,x,spline,kmh)
 sim.carsCount=math.max(sim.carsCount,i+1)
 local car={index=i,isUserControlled=i==0,isAIControlled=i~=0,isActive=true,isConnected=true,position={x=x,y=0,z=(spline-.1)*5000},look={x=0,z=1},speedKmh=kmh,splinePosition=spline,lapCount=2,racePosition=i+1,previousLapTimeMs=100000,bestLapTimeMs=100000,collidedWith=-1,aabbSize={z=4.6},fuel=36,maxFuel=100,fuelPerLap=2,compoundIndex=0,brake=0,isLapValid=true,localAngularVelocity={y=0},localVelocity={z=kmh/3.6},damage={},suspensionDamage={},wheels={}}
 for j=0,3 do car.wheels[j]={tyreCoreTemperature=80,tyreInsideTemperature=80,tyreMiddleTemperature=80,tyreOutsideTemperature=80,tyreOptimumTemperature=80,tyreWear=.05,tyreVirtualKM=12,discTemperature=340} end
 cars[i]=car; local bc=initFields(Layout.car); bc.valid=true; d.cars[i]=bc;d.carCount=sim.carsCount; return car
end
me=addcar(0,0,.1,180)
function ac.getCar(i)return cars[i]end
function ac.getDriverName(i)return 'racer'..i end
function start() startApp(); a=SPE_TEST.app; v=a.voice; F=a.F; end
function tick(now,dt)
 dt=dt or math.min(.05,now-t);t=now;sim.currentSessionTime=t*1000
 hello.heartbeat=hello.heartbeat+1;d.serial=d.serial+1;d.clock=t;d.paused=sim.isPaused;d.replay=sim.isReplayActive
 script.update(dt)
end
return oldIO
