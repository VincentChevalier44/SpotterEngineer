-- Une heure simulée à 20 Hz. Lancer avec luajit tests/stress.lua.
local profileClock=os.clock
local begin=profileClock()
local realIO=dofile('tests/game_host.lua')

incoming={schema=6,updateCheck=false,chirp=false,variety=false}; session.laps=40;sim.trackLengthM=5100
Port.setupLabManifest=function()return 'NAME=SetupLab' end
Port.superhudManifest=function()return 'NAME=SuperHUD' end
local n=61
me.fuel=96;me.lapCount=0;me.splinePosition=0;me.bestLapTimeMs=0
for i=1,n-1 do local c=addcar(i,0,.001,i%3+150);c.lapCount=0;c.bestLapTimeMs=0 end
d.pitState="pending";d.pitDue=1;d.mandatoryStops=1;d.pitOpen=.35;d.pitClose=.65
local pos={};for i=1,n do pos[i]=i-1 end
local function rank(a,b)return cars[a].progress>cars[b].progress end
start(); local frames=0;local maxQ=0
for k=0,72000 do
 local dt=1/20
 local now=k*dt
 local sc=now%740>670
 local wet=now>1580 and now<2220
 local maxlap=0
 for i=0,n-1 do
  local c=cars[i]; local pace=95+(i%11)*.8-.15*(i%3)
  local pr=math.max(0,now/pace-i*.002)
  local lap=math.floor(pr);local s=pr-lap;maxlap=math.max(maxlap,lap)
  c.progress=pr;c.lapCount=lap;c.splinePosition=s;c.previousLapTimeMs=lap>0 and pace*1000 or 0;c.bestLapTimeMs=c.previousLapTimeMs
  c.speedKmh=(sc and 91 or 5100*3.6/pace);c.isInPitlane=pr>18.93 and pr<19.1
  c.fuel=(pr<19 and 45-pr*2 or 50-(pr-19)*2)
  c.position.z=5100*s;c.position.x=2*(i%3-1)
  for _,w in pairs(c.wheels) do w.tyreVirtualKM=.29*(pr%19);w.tyreWear=(pr%19)/30 end
  if i~=0 then d.cars[i].planned=true;d.cars[i].plannedStops=pr<19 and 1 or 0;d.cars[i].nextStopLap=pr<19 and 18 or -1 end
 end
 if k%10==0 then table.sort(pos,rank);for place=1,n do cars[pos[place]].racePosition=place end end
 d.neutral=sc;d.neutralMode=sc and 'sc' or 'local';d.safetyPhase=sc and 'out' or 'none'
 d.pitPosition=maxlap/40;d.pitState=maxlap<14 and 'pending' or maxlap<=26 and 'open' or 'closed'
 d.playerStops=me.progress>=19 and 1 or 0;d.pitDue=1-d.playerStops
 d.raceProgress=maxlap/40;d.raceLapsLeft=40-maxlap
 sim.rainIntensity=wet and .25 or 0;sim.rainWetness=sim.rainIntensity
 if d.wet~=wet then d.wet=wet;d.wetSerial=d.wetSerial+1 end
 if k%20==0 then
  shared['SuperHUD.state']='v=1;desk=1;sw=1920;sh=1080;radar=0;stamp='..k..';rects=0,0,100,150'
  shared['SetupLab.state']='v=1;ver=1;kind=race;fuel=46;fpl=2.1;stint=20;compound=M;tune=idle;readyN=0;tid=0;sess=0'
 end
 tick(now,dt);frames=frames+1;maxQ=math.max(maxQ,#v.queue)
 if k%12000==0 then
  local st=a.engineer.strategist
  collectgarbage('collect')
  assert(a.errors.count==0,a.errors.last)
  print('seconds',now,'ready',st.ready,'pit lap',st.plan and st.plan.optimal,'records',#st.data.records,
   'max queue',maxQ,'clips',#audio,'log entries',#logs,'KB',math.floor(collectgarbage('count')))
  logs={};audio={};realIO.flush()
 end
end
print('frames',frames,'lua errors',a.errors.count);for i,w in ipairs(warnings)do print('warning',w) end

assert(a.errors.count==0 and frames==72001,a.errors.last)
assert(a.active and a.engineer.strategist.ready,'stratégie indisponible en fin de simulation')
print('CPU seconds',profileClock()-begin)
io=realIO
