-- Exécuter depuis la racine avec luajit tests/regression_strategy.lua.
-- Les ports audio, l'horloge et les données de course sont en mémoire.
local S=require('src/strategy')
local St=require('src/strategist')
local SD=require('src/stratdata')
local Engineer=require('src/engineer')
local Position=require('src/position')
local Coach=require('src/coach')
local Debrief=require('src/debrief')
local Compounds=require('src/compounds')
local Rule=require('src/tyrerule')
local SetupLab=require('src/setuplab')
local Config=require('src/config')
local Timing=require('src/timing')
local Voice=require('src/voice')
local Say=require('src/say')
local files={}
require('src/catalog').eachFile(function(path) files[path]=true end)
Say.strict=true
local passed=0
local function test(name,f)
 local ok,err=pcall(f)
 assert(ok,name..' - '..tostring(err))
 passed=passed+1
end
local function near(a,b) assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b)) end
local function scene()
 local e=Engineer.new()
 local t=e.strategist
 local me={valid=true,laps=4,spline=0.2,pitlane=false,lastMs=100000,bestMs=100000,kmh=160,position=1}
 local tyres={}
 for i=1,4 do tyres[i]={vkm=0,core=90,opt=90,inner=90,mid=90,outer=90,grain=0,blister=0,flat=0} end
 local F={clock=420,count=1,player=0,cars={[0]=me},fuelRate=1,lap0=0,session=1,sessionType=3,
  me={fuel=60,fuelPerLapAC=2,maxFuel=100,tyres=tyres,compound=0,lapValid=true,kers=false,p2p=0,drsPresent=false,
   fuelMaps=2,brakes={0,0,0,0},damage={0,0,0,0,0},brake=0},isRace=true,started=true,timeLeft=0,laps=30,
  ambient=20,road=30,trackLength=4000,rain=0,wetness=0,grip=1,windKmh=0}
 local d={pitState='pending',pitDue=1,playerStops=0,mandatoryStops=1,pitPosition=4/30,pitOpen=.2,pitClose=.95,
  neutral=false,neutralFor=10,standing='none',playerStintFor=-1}
 local v=Voice.new({play=function() return {} end, playing=function() return true end, stop=function() end})
 local ctx={F=F,cfg=Config.defaults(),link={d=d,remoteRelease='Beta 2.1.0'},timing=Timing.new(),real=420,now=420,
  voice=v,engineer=e,strategist=function() return t end,say=Say.new(v,files,'vox','EN'),tyrerule={ruleNow=false}}
 t.data.measured=3; t.data.fuelPerLap=2; t.data.kmF=.25; t.data.kmR=.25; t.data.base=100
 return t,ctx,F,me,d
end
local hard=S.lut({0,100},{100,100})
local soft=S.lut({0,2.5,2.6},{100,100,90})
local function tyres(t,short,mu,curve)
 local cv={F=hard,R=hard}
 t.car={compoundCount=2,curves=cv,compounds={
  [0]={short='H',long='Hard',kind='dry',legal=true,curves=cv,mu=1},
  [1]={short=short,long=short,kind='dry',legal=true,curves={F=curve,R=curve},mu=mu}}}
end

-- Contre-calcul par énumération de chaque découpage de la course et consommation tour par tour.
-- Le véhicule ne peut pas vider son réservoir à un arrêt, y compris au troisième relais.
test('fuel across every stint',function()
 local m=S.defaultModel()
 m.fuelMargin=2; m.fuelPerLap=2; m.tank=32; m.stintNow=3; m.stintMax=3; m.age0=2
 local function enumerate(x,fuel,cost)
  if x==11 then return cost end
  local best=math.huge
  for n=1,math.min(3,11-x) do
   local c,f=cost,fuel
   if x>0 then
    local add=math.max(0,2*n+m.fuelMargin-f)
    c=c+m.pitLane+m.tyreChange+m.fuelRate*add+m.warmup
    f=f+add
   end
   if f>=n*2+m.fuelMargin then
    for j=0,n-1 do
     c=c+m.base+m.degLinear*(j+(x==0 and m.age0 or 0))+m.fuelK*(f-1)
     f=f-2
    end
    best=math.min(best,enumerate(x+n,f,c))
   end
  end
  return best
 end
 for fuel=8,32,2 do
  m.fuel=fuel
  local plan=S.solve(m,{done=0,total=11})
  assert(plan.ok and plan.stops>=3)
  near(plan.cost,enumerate(0,m.fuel,0))
 end
end)

test('short GT window and exact Plan.v1 window',function()
 local t,c,F,me,d=scene()
 F.laps=10; d.pitOpen=.42; d.pitClose=.58
 local p=St.solve(t,c)
 assert(p.ok and p.optimal==6 and p.mandatoryLap==6 and not p.mandatoryLost)
 local pc={valid=true,mandatoryOwed=1,windowStops=0,windowFromLap=7,windowToLap=7}
 c.link.plan={cars={[0]=pc}}
 St.step(t,c)
 assert(t.plan.optimal==7 and St.regulatoryLap(t,me,d)==7)
 pc.windowFromLap=8; pc.windowToLap=8
 assert(St.step(t,c) and t.plan.optimal==8)
 pc.windowFromLap=-1; pc.windowToLap=-1
 assert(St.step(t,c) and t.plan.optimal==6)
 d.pitDue=0; pc.mandatoryOwed=0
 assert(St.step(t,c) and t.owed==0 and not St.regulatoryLap(t,me,d))
end)

-- GT 12 tours à 42–58 % : en passant devant, le joueur décale sa fenêtre de T6 à T7.
local function takeLead(fuel,neutral)
 local t,c,F,me,d=scene()
 F.laps=12; F.me.fuel=fuel; F.count=2
 me.laps=neutral and 5 or 4; me.spline=neutral and .25 or .61; me.position=2
 F.cars[1]={valid=true,laps=me.laps,spline=me.spline+.01,position=1,pitlane=false,lastMs=100000,bestMs=100000,kmh=140}
 d.pitPosition=me.laps/12; d.pitOpen=.42; d.pitClose=.58
 if neutral then tyres(t,'M',1,hard); c.tyrerule.ruleNow=true end
 local pc={valid=true,mandatoryOwed=1,windowStops=0,windowFromLap=6,windowToLap=6}
 c.link.plan={cars={[0]=pc}}
 St.step(t,c)
 assert(t.boxLap==6 and t.plan.mandatoryLap==6 and t.plan.stops==1)
 local order=assert(Voice.find(c.voice,'box'))
 me.position=1; me.spline=me.spline+.04; F.cars[1].position=2; F.cars[1].spline=me.spline-.002
 pc.windowFromLap=7; pc.windowToLap=7; d.neutral=neutral
 c.now=c.now+4; c.real=c.real+4
 assert(St.step(t,c))
 return t,c,order
end

test('a shifted window releases the now useless stop',function()
 local t,c,order=takeLead(60,false)
 assert(order.dropped and not Voice.find(c.voice,'box') and not t.boxLap)
 assert(t.plan.stops==1 and t.plan.optimal==7 and t.plan.mandatoryLap==7)
 assert(St.pitplan(t,c,true):find('lap=7;compound=-;state=planned;window=7-7',1,true))
 local free=S.solve(t.model,{done=4,total=12,mandatory=1,windowOpen=7,windowClose=7})
 near(t.plan.cost,free.cost)
end)

test('a shifted window cannot postpone a necessary refuelling stop',function()
 local t,c,order=takeLead(7.1,false)
 assert(t.boxLap==6 and t.plan.optimal==6 and t.plan.mandatoryLap==7 and t.plan.stops==2)
 assert(Voice.find(c.voice,'box')==order and not order.dropped)
end)

test('a shifted window preserves a valid early tyre change under VSC',function()
 local t,c,order=takeLead(60,true)
 assert(t.boxLap==6 and t.plan.earlyLap==6 and t.plan.mandatoryLap==6 and t.plan.stops==1)
 assert(Voice.find(c.voice,'box')==order and not Voice.find(c.voice,'boxNeutral'))
 -- Le recalcul périodique après 70 % du tour ne doit pas reporter l'ordre déjà donné.
 c.now=c.now+45; c.real=c.real+45; c.F.cars[0].spline=.75; c.F.me.fuel=59.1
 assert(St.step(t,c) and t.boxLap==6 and t.plan.earlyLap==6 and t.plan.stops==1)
 assert(St.pitplan(t,c,true):find('lap=6;compound=M;state=boxnow',1,true))
end)

test('mandatory stop distinct from a refuelling stop and impossible window',function()
 local t,c,F,me,d=scene()
 local m=S.defaultModel(); m.fuel=5
 local r={done=4,total=15,mandatory=1,windowOpen=9,windowClose=10}
 t.ready=true; t.plan=S.solve(m,r)
 assert(t.plan.optimal==5 and t.plan.mandatoryLap>=9 and t.plan.mandatoryLap<=10)
 assert(St.regulatoryLap(t,me,d)==t.plan.mandatoryLap)
 r.windowClose=3
 t.plan=S.solve(m,r)
 assert(t.plan.mandatoryLost and t.plan.optimal==5 and not St.regulatoryLap(t,me,d))
end)

test('VSC uses the immediate optimum including the correct tyres',function()
 local t,c,F,me,d=scene()
 tyres(t,'S',1+1/120,soft)
 F.laps=20; F.me.fuel=59.5; t.data.fuelPerLap=2.5
 d.neutral=true; d.pitState='open'; d.pitPosition=.2
 local plan=St.solve(t,c)
 assert(plan.optimal==10 and plan.tyres[1]==1 and plan.immediate.tyres[1]==0)
 St.boxCalls(t,c)
 assert(t.boxLap==5 and t.neutralBox and t.plan.stops==1 and t.plan.optimal==5)
 near(t.plan.cost,1652.7)
 near(t.loss,t.plan.losses[1])
 assert(St.nextTyre(t)==0 and St.pitplan(t,c,true):find('lap=5;compound=H;state=boxnow;window=5-5',1,true))
 assert(Voice.find(c.voice,'boxNeutral').text:find('(H)',1,true))
 assert(St.solve(t,c).optimal==5 and St.nextTyre(t)==0)
end)

test('F1 early exception expires when the neutralisation ends',function()
 local t,c,F,me,d=scene()
 tyres(t,'M',1,hard); c.tyrerule.ruleNow=true; d.neutral=true
 St.step(t,c)
 assert(t.boxLap==5 and t.plan.earlyLap==5 and St.regulatoryLap(t,me,d)==5 and St.nextTyre(t)==1)
 d.neutral=false
 St.step(t,c)
 assert(not t.boxLap and not t.neutralBox and t.plan.mandatoryLap>=7 and not Voice.find(c.voice,'boxNeutral'))
end)

test('rain waiver retracts a previously committed dry stop',function()
 local t,c,F,me,d=scene()
 tyres(t,'M',.99,hard); c.tyrerule.ruleNow=true
 me.laps=26; me.spline=.62; F.me.fuel=20
 d.pitState='open'; d.pitPosition=26/30
 St.step(t,c)
 assert(t.boxLap==28 and Voice.find(c.voice,'box'))
 d.wet=true; d.pitWaived=true; d.pitDue=0; d.pitState='off'; c.tyrerule.ruleNow=false
 St.step(t,c)
 assert(not t.boxLap and not t.plan.optimal and not Voice.find(c.voice,'box'))
 assert(St.pitplan(t,c,true):find('state=none',1,true))
end)

test('closed pit lane cuts the active order and publishes no stop',function()
 local t,c,F,me,d=scene()
 me.spline=.65
 t.ready=true; t.plan={ok=true,optimal=6,cost=100,costs={102,100},window={5,6}}
 St.boxCalls(t,c)
 Voice.step(c.voice,c.real)
 assert(c.voice.current and c.voice.current.key=='box')
 d.pitsClosed=true; d.neutral=true
 St.boxCalls(t,c)
 assert(not t.boxLap and not Voice.find(c.voice,'box') and not Voice.find(c.voice,'boxNeutral'))
 assert(St.pitplan(t,c,true):find('state=none',1,true))
 d.pitsClosed=false; d.neutral=false
 St.boxCalls(t,c)
 assert(Voice.find(c.voice,'box'))
 me.pitlane=true; St.laneSeen(t,me)
 me.laps=5; St.laneSeen(t,me)
 assert(St.pitplan(t,c,true):find('lap=5;compound=-;state=done',1,true))
end)

test('empty tank, consumption and fuel effect are independent',function()
 local t,c,F,me,d=scene()
 d.pitState='off'; me.spline=0; F.me.fuel=0; c.cfg.fuelK=0
 local p=St.solve(t,c)
 assert(t.model.fuel==0 and t.model.fuelPerLap==2 and p.optimal==5)
 F.fuelRate=0; F.me.maxFuel=1
 p=St.solve(t,c)
 assert(p.ok and p.stops==0 and not Engineer.fuelStatus(c.engineer,F,c.cfg))
end)

test('instantaneous fuel delta and modest mandatory saving',function()
 local t,c,F,me,d=scene()
 d.pitState='off'; me.laps=3; me.spline=0; F.laps=13; F.me.fuel=23.65
 local e=c.engineer
 e.lap=2
 Engineer.step(e,c,.1)
 local f=Engineer.fuelStatus(e,F,c.cfg)
 near(f.delta,-.175); near(t.plan.saveLitres,.35)
 assert(e.fuelSign==-1 and St.saving(t) and Voice.find(c.voice,'fuel'))
 assert(not Voice.find(c.voice,'target') and not Voice.find(c.voice,'attack'))
 me.spline=.8; F.me.fuel=22.05
 f=Engineer.fuelStatus(e,F,c.cfg)
 near(f.remaining,9.2); near(f.delta,-.175)
 assert(f.target==10)
 c.cfg.fuel=false
 St.step(t,c)
 assert(t.plan.stops>0 and t.plan.saveLitres==0)
end)

test('preparation cancels attack and protects last lap advice',function()
 local t,c,F,me,d=scene()
 me.position=2; me.spline=0; F.me.fuel=23; F.laps=14; F.count=2
 F.cars[1]={valid=true,position=1,laps=4,spline=.01}
 t.ready=true; t.plan={ok=true,total=14,saveLitres=1}
 Voice.say(c.voice,{role='engineer',key='position',attack=true,prio=3,text='push'},c.real)
 Engineer.prepare(c.engineer,c)
 assert(St.saving(t) and not Voice.find(c.voice,'position'))
 local gap=Timing.gap
 Timing.gap=function() return .4 end
 local advice=Position.lastLapAdvice(c)
 t.saving=false; t.plan.saveLitres=0
 local normal=Position.lastLapAdvice(c)
 Timing.gap=gap
 assert(advice=='lastSafe' and normal=='lastReach')
end)

test('Plan.v1 stop and unknown versus completed stops',function()
 local lc={planned=true,nextStopLap=8,plannedStops=1,stops=1}
 assert(St.rivalStop(lc,nil,4)==9 and St.rivalStop({planned=true,nextStopLap=0},nil,0)==1)
 assert(St.rivalStop(lc,{stopLap=6,mandatoryOwed=1},4)==6)
 lc.plannedStops=0
 local lap,none=St.rivalStop(lc,{stopLap=-1,mandatoryLap=8,mandatoryOwed=1},4)
 assert(lap==8 and not none)
 lap,none=St.rivalStop(lc,{mandatoryOwed=1,totalStops=2},4)
 assert(lap==-1 and not none)
 lap,none=St.rivalStop(nil,{totalStops=-1},4)
 assert(lap==-1 and not none)
 lap,none=St.rivalStop(lc,{totalStops=1},4)
 assert(lap==-1 and none)
end)

test('duel horizon includes both stops',function()
 local m=S.defaultModel(); m.degLinear=0
 local a={km0F=0,km0R=0,age0=0}
 local b={km0F=0,km0R=0,age0=0,gap=1,stop=15}
 local duel=S.duels(m,5,a,b,nil,30,8,30)
 assert(not duel.undercut and not duel.overcut and not duel.overcutGap)
end)

test('neutralisation history rejects a contaminated reference',function()
 local function sample(history)
  local d=SD.new()
  local function capture()
   local x={}
   for k=0,399 do x[k]=k*.25+(k<=380 and 100 or 0) end
   return x,400
  end
  SD.observePit(d,1,false,100,190,.9,capture)
  SD.observePit(d,1,true,80,195,.95,capture)
  SD.observePit(d,1,true,0,196,.96,capture)
  SD.observePit(d,1,true,0,197,.96,capture)
  assert(SD.observePit(d,1,false,80,225,.05,capture,120,165,history))
  return d.laneLoss
 end
 assert(sample({{0,3},{120,165}}))
 assert(not sample({{94,96},{120,165}}))
end)

test('zero fuel use and invalid wheel readings are not measurements',function()
 local d=SD.new()
 local function sample(i,fuel,kmR,wheels,valid)
  SD.update(d,{now=i*100,laps=i,lapTime=100,fuel=fuel,kmF=i*.2,kmR=kmR,
   wheelsValid=wheels,valid=valid,road=20,neutral=false,pit=false})
 end
 for i=0,5 do sample(i,30,i*.1,true,false) end
 assert(not d.measured and not d.fuelPerLap and not St.dataReady({data=d}))
 sample(6,28,100,true,true)
 assert(d.measured==1 and d.fuelPerLap==2 and not d.kmR)
 local age=d.tyreAge
 sample(7,26,0,false,true)
 assert(d.lastKmR==100 and d.tyreAge==age+1)
 local t,c,F=scene()
 F.me.wheelsValid=false
 for i=1,4 do F.me.tyres[i].core=0 end
 Engineer.tyres(c.engineer,c,25)
 assert(not Voice.find(c.voice,'tyreTemp'))
end)

test('suspension discards partial measurements and plans',function()
 local t,c,F,me=scene()
 Engineer.step(c.engineer,c,.1)
 assert(t.plan and t.data.start)
 Engineer.suspend(c.engineer)
 assert(t.suspended and not t.plan and not t.data.start and not St.saving(t))
 me.laps=8
 Engineer.step(c.engineer,c,.1)
 assert(not t.suspended and t.plan and t.plan.done==8 and #t.data.records==0)
end)

test('SetupLab rejects previous session counters and stale qualifying verdicts',function()
 local t,c,F,me=scene()
 local s=SetupLab.new(); c.setuplab=s
 F.isRace=false; F.sessionType=2
 local function feed(session,version,id,verdict)
  local text='v=1;kind=quali;ver=e'..version..';tune=running;tid='..id..';tv='..verdict..';tdl=.2;sess='..session
  SetupLab.feed(s,text,id,F.session)
  Engineer.setupLab(c.engineer,c)
 end
 feed(0,1,1,'better')
 feed(1,1,2,'better')
 assert(not c.engineer.slPending)
 feed(1,1,3,'worse')
 assert(c.engineer.slPending.verdict)
 feed(1,2,4,'wait')
 me.pitlane=true; feed(1,2,4,'wait')
 assert(not Voice.find(c.voice,'setupLab'))
 feed(1,2,5,'better')
 assert(Voice.find(c.voice,'setupLab'))
end)

test('coach requires the same loss on three clean laps',function()
 local c=Coach.new()
 local function lap(loss)
  for k=0,Coach.segments-1 do c.lap[k]={time=2+(k==3 and loss or 0),minKmh=150,brakeAt=30} end
  return Coach.lap(c,true,.1)
 end
 lap(0); lap(0); lap(0)
 assert(not lap(1))
 assert(not lap(0) and not lap(.2) and not lap(.2))
 local advice=lap(.2)
 assert(advice and advice.segment==3)
end)

test('safety car and tyre contracts',function()
 local t,c,F,me=scene()
 F.count=2; F.cars[1]={valid=true,sc=true,bestMs=80000}
 assert(select(2,Debrief.best(F)))
 local rule=Rule.new()
 Rule.feed(rule,'v=1;rule=1;used=M;stamp=1',0)
 Rule.feed(rule,'v=1;rule=1;used=M;stamp=2',1)
 assert(Rule.live(rule,1))
 Rule.reset(rule,true)
 assert(not rule.ruleNow and not Rule.live(rule,1))
 assert(not Rule.parse('v=1;rule=1;used=M;stamp=bad'))
 assert(Compounds.publishName('1234567'..string.char(195,169))=='1234567')
 assert(not S.lut({1,1},{1,2}) and not S.lut({1,2},{1,math.huge}))
end)

test('pending pit messages retry before the line and never as an old next-lap call',function()
 local t,c,F,me,d=scene()
 t.ready=true; t.plan={ok=true,optimal=6,cost=100,costs={102,100},window={5,6}}
 me.spline=.8
 St.boxCalls(t,c)
 local initial=assert(Voice.find(c.voice,'box'))
 Voice.cancel(c.voice,{box=true})
 St.boxCalls(t,c)
 local retry=assert(Voice.find(c.voice,'box'))
 assert(retry~=initial and initial.dropped)
 me.laps=5; me.spline=.01
 St.boxCalls(t,c)
 assert(not Voice.find(c.voice,'box'))
 me.spline=.2
 St.boxCalls(t,c)
 assert(Voice.find(c.voice,'box').sense=='boxThisLap')
end)

test('a rival entering the pits on the line cannot select the previous lap',function()
 local t,c,F,me=scene()
 t.ready=true; me.laps=5; me.spline=.01
 t.plan={ok=true,done=4,optimal=7,cost=100,costs={102,100},window={5,8},
  immediate={ok=true,optimal=5,losses={25}}}
 t.duel={behind={index=1},threat=true}
 assert(not St.cover(t,c,1) and not t.boxLap and not St.duelTalk(t,c))
end)

test('a neutralisation supersedes a box order already in progress',function()
 local t,c,F,me,d=scene()
 me.spline=.61
 t.ready=true; t.plan={ok=true,optimal=6,cost=100,costs={102,100},window={5,6}}
 t.model={pitLane=22}
 St.boxCalls(t,c); Voice.step(c.voice,c.real)
 local prev=assert(c.voice.current)
 d.neutral=true
 St.boxCalls(t,c)
 assert(prev.dropped and not Voice.find(c.voice,'box') and Voice.find(c.voice,'boxNeutral'))
 assert(t.boxLap==5)
end)

test('right brake overheat with missing left sensors',function()
 local t,c,F,me,d=scene()
 d.pitState='off'; F.me.brakes={0,910,0,500}; F.me.hasBias=true
 Engineer.step(c.engineer,c,6)
 assert(Voice.find(c.voice,'brakes') and c.engineer.biasFor==0)
end)

test('an unfinished debrief retries, a completed one never repeats',function()
 local t,c,F,me,d=scene()
 me.finished=true
 local e=c.engineer
 Engineer.debrief(e,c); c.real=c.real+Debrief.DELAY+1
 Engineer.debrief(e,c)
 local first=assert(Voice.find(c.voice,'debrief'))
 Voice.cancel(c.voice,{debrief=true})
 Engineer.debrief(e,c)
 local retry=assert(Voice.find(c.voice,'debrief'))
 assert(first~=retry and first.dropped and not e.debrief.said)
 c.voice.port.playing=function() return false end
 for i=1,100 do Voice.step(c.voice,c.real+i*.2) end
 Engineer.debrief(e,c)
 assert(retry.completed and e.debrief.said and not Voice.find(c.voice,'debrief'))
end)

test('retired or disqualified rivals are not overtakes',function()
 local t,c,F,me=scene()
 F.count=2; F.cars[1]={valid=true,position=2,laps=4}
 local lc={valid=true,sanctionDq=true}
 c.link.cars={[1]=lc}
 Position.withoutSafetyCar(F,c.link)
 local a,b=Position.neighbours(F,me)
 assert(not a and not b and not Position.overtook(F,me,{[1]=true},{}))
 lc.sanctionDq=false; lc.retired=true
 Position.withoutSafetyCar(F,c.link)
 assert(not Position.overtook(F,me,{[1]=true},{}))
end)

print('Strategy regression tests passed',passed)
