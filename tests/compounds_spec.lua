-- Stratégie par composé (Beta 2.2.0) : classement commun avec AdvancedIA, choix des relais, règle F1 des deux composés
-- secs, composé imposé (SetupLab), et le calcul d'avant inchangé avec un seul composé.
local S=require('src/strategy')
local Co=require('src/compounds')
local Helpers=require('tests/helpers')
local check,near=Helpers.check,Helpers.near
local T={}
local function model(over)
 local m=S.defaultModel()
 m.base=100; m.fuelPerLap=2.5; m.fuelK=0.03; m.tank=200; m.fuel=150; m.fuelMargin=1
 m.gripK=0.6; m.kmF=0.25; m.kmR=0.25; m.km0F=0; m.km0R=0; m.age0=0
 m.warmup=1.5; m.pitLane=20; m.tyreChange=10; m.fuelRate=0.3; m.gripFloor=94
 for k,v in pairs(over or {}) do m[k]=v end
 return m
end
local SOFT=S.parseLut('(0=100|5=94|10=85)')
local MED=S.parseLut('(0=100|10=94|20=85)')
local HARD=S.parseLut('(0=100|20=94|40=85)')
local function same(a,b,what)
 check(a.ok==b.ok and a.stops==b.stops and a.optimal==b.optimal,what..': stops '..tostring(a.stops)..'/'..tostring(b.stops)..' optimal '..tostring(a.optimal)..'/'..tostring(b.optimal))
 for k=1,math.max(#a.laps,#b.laps) do check(a.laps[k]==b.laps[k],what..': lap '..k) end
 for n,c in pairs(a.costs) do near(c,b.costs[n] or -1,1e-9,what..': cost '..n) end
 for n in pairs(b.costs) do check(a.costs[n]~=nil,what..': cost missing '..n) end
 if a.window or b.window then check(a.window[1]==b.window[1] and a.window[2]==b.window[2],what..': window') end
end
-- Non-régression : un seul composé (la liste du seul monté, ou pas de liste), règle F1 coupée : exactement le plan
-- d'avant, mêmes tours et mêmes coûts, sur des cas d'usure, de carburant et d'arrêt obligatoire.
function T.single_compound_is_the_previous_plan()
 local cases={
  {m={wearF=MED,wearR=MED,fuel=60},race={done=0,total=40}},
  {m={wearF=SOFT,wearR=SOFT,fuel=150},race={done=3,total=45}},
  {m={fuel=90,degLinear=0.05},race={done=0,total=30,mandatory=1,windowOpen=10,windowClose=20}},
  {m={wearF=HARD,wearR=HARD,fuel=40,km0F=4,km0R=4},race={done=10,total=55,mandatory=1,windowOpen=12,windowClose=40}},
 }
 for i,cs in ipairs(cases) do
  local a=S.solve(model(cs.m),cs.race)
  local m2=model(cs.m); m2.cur=0; m2.choices={{id=0,wearF=m2.wearF,wearR=m2.wearR,off=0}}
  same(a,S.solve(m2,cs.race),'case '..i..' list')
  local r=setmetatable({rule=true},{__index=cs.race})
  same(a,S.solve(m2,r),'case '..i..' rule, no other compound')
 end
end
-- Plus de choix ne coûte jamais plus : la liste contient le monté, l'optimum ne peut que baisser.
function T.more_compounds_never_cost_more()
 local base=model({wearF=SOFT,wearR=SOFT})
 local one=S.solve(base,{done=0,total=50})
 local m=model({wearF=SOFT,wearR=SOFT,cur=0,choices={{id=0,wearF=SOFT,wearR=SOFT,off=0},{id=1,wearF=MED,wearR=MED,off=0.3},{id=2,wearF=HARD,wearR=HARD,off=0.7}}})
 local p=S.solve(m,{done=0,total=50})
 check(p.ok and one.ok,'ok'); check(p.cost<=one.cost+1e-9,'cost '..p.cost..' <= '..one.cost)
 check(#p.tyres==p.stops,'one compound per stop: '..#p.tyres..' / '..p.stops)
end
-- Durée de vie : les tendres tiennent moins de 20 tours, les durs près de 80 ; sur 50 tours, les durs évitent des arrêts.
function T.harder_compound_saves_a_stop()
 local soft=S.solve(model({wearF=SOFT,wearR=SOFT}),{done=0,total=50})
 check(soft.stops>=2,'softs only: at least two stops, got '..soft.stops)
 local m=model({wearF=SOFT,wearR=SOFT,cur=0,choices={{id=0,wearF=SOFT,wearR=SOFT,off=0},{id=2,wearF=HARD,wearR=HARD,off=0.5}}})
 local p=S.solve(m,{done=0,total=50})
 check(p.stops<soft.stops,'with hards: fewer stops, got '..p.stops..' / '..soft.stops)
 for k=1,p.stops do check(p.tyres[k]==2,'hards fitted at stop '..k..': '..tostring(p.tyres[k])) end
 check(p.cost<soft.cost,'faster overall')
 check(p.compounds==true,'compound plan')
end
-- Composé plus rapide à usure égale : choisi à l'arrêt que le carburant impose.
function T.faster_compound_with_same_wear()
 local m=model({wearF=MED,wearR=MED,fuel=40,cur=0,choices={{id=0,wearF=MED,wearR=MED,off=0},{id=1,wearF=MED,wearR=MED,off=-0.4}}})
 local p=S.solve(m,{done=0,total=30})
 check(p.stops>=1,'fuel forces a stop'); check(p.tyres[1]==1,'faster compound: '..tostring(p.tyres[1]))
end
-- Règle F1 : sans elle, le monté plus rapide reste ; avec elle, un autre composé sec à l'arrêt obligatoire ; règle déjà
-- satisfaite (deux composés roulés) : le monté plus rapide revient.
function T.f1_rule_needs_another_dry_compound()
 local function mk() return model({wearF=HARD,wearR=HARD,cur=0,choices={{id=0,wearF=HARD,wearR=HARD,off=0},{id=1,wearF=HARD,wearR=HARD,off=0.3}}}) end
 local race={done=0,total=30,mandatory=1,windowOpen=10,windowClose=20}
 local free=S.solve(mk(),race)
 check(free.stops==1 and free.tyres[1]==0,'no rule: same compound, got '..tostring(free.tyres[1]))
 local r=S.solve(mk(),{done=0,total=30,mandatory=1,windowOpen=10,windowClose=20,rule=true})
 check(r.ok and r.stops==1 and r.tyres[1]==1,'rule: other compound, got '..tostring(r.tyres[1]))
 check(r.cost>free.cost,'the rule costs time')
 local done=S.solve(mk(),{done=0,total=30,mandatory=1,windowOpen=10,windowClose=20,rule=true,mixed=true})
 check(done.tyres[1]==0,'rule already met: fitted compound again')
 -- Règle sans arrêt obligatoire dû et sans autre besoin d'arrêt : un arrêt quand même, sur l'autre composé.
 local late=S.solve(mk(),{done=0,total=30,rule=true})
 check(late.stops==1 and late.tyres[1]==1,'rule alone forces the other compound')
end
-- Composé imposé au prochain relais (préréglage de SetupLab) : gardé même plus lent ; les relais suivants restent libres.
function T.fixed_next_compound()
 local m=model({wearF=SOFT,wearR=SOFT,cur=0,choices={{id=0,wearF=SOFT,wearR=SOFT,off=0},{id=1,wearF=MED,wearR=MED,off=0.2},{id=2,wearF=HARD,wearR=HARD,off=0.5}}})
 local free=S.solve(m,{done=0,total=60})
 local p=S.solve(m,{done=0,total=60,fixed=0})
 check(p.ok and p.tyres[1]==0,'fixed softs at the next stop: '..tostring(p.tyres[1]))
 check(p.cost>=free.cost-1e-9,'a fixed compound never beats the free plan')
 local bad=S.solve(m,{done=0,total=60,fixed=7})
 same(bad,free,'unknown fixed compound: free plan')
end
-- Classement commun avec AdvancedIA (sa règle du 16/11/2026).
function T.classification_matches_advancedia()
 check(Co.kind('W','Wet')=='wet' and Co.kind('I','Intermediate')=='inter' and Co.kind('INT','')=='inter','wet / inter')
 check(Co.kind('R','Rain tyres')=='wet' and Co.kind('S','Soft')=='dry' and Co.kind('C3','')=='dry','rain, dry')
 check(Co.hardness('S','Super Soft')==2 and Co.hardness('X','Extra-Hard')==6 and Co.hardness('X','Hard')==5,'long names')
 check(Co.hardness('S','')==3 and Co.hardness('M',nil)==4 and Co.hardness('HS','')==0 and Co.hardness('HYS','')==0,'short names')
 check(Co.hardness('C1','')==7 and Co.hardness('C5','')==3 and Co.hardness('V','Vintage')==nil,'Pirelli, unknown')
 check(Co.spoken('SS','Supersoft')=='tyreSuperSoft' and Co.spoken('C4','')=='tyreC4' and Co.spoken('ST','Street')=='tyreOther','spoken')
 check(Co.spoken('W','Wet')=='tyreWet' and Co.spoken('H','')=='tyreHard','spoken wet, short')
 check(Co.publishName('S;M=1,x')=='S_M_1_x' and Co.publishName('LONGNAME99')=='LONGNAME' and Co.publishName('')=='-' and Co.publishName(nil)=='-','publish')
end
-- Choix des relais : secs autorisés avec courbe, écart de rythme mesuré prioritaire, piste humide : aucun choix.
function T.choices_from_car_data()
 local car={compoundCount=4,compounds={
  [0]={index=0,short='S',long='Soft',kind='dry',legal=true,curves={F=SOFT,R=SOFT},mu=1.30},
  [1]={index=1,short='M',long='Medium',kind='dry',legal=true,curves={F=MED,R=MED},mu=1.26},
  [2]={index=2,short='W',long='Wet',kind='wet',legal=true,curves={F=MED},mu=1.1},
  [3]={index=3,short='H',long='Hard',kind='dry',legal=false,curves={F=HARD},mu=1.2}}}
 local list,cur=Co.choices(car,0,0.6,100,nil,false)
 check(list and #list==2 and cur==0,'soft and medium only')
 near(list[2].off,-0.6*(1.26/1.30-1)*100,1e-9,'grip estimate')
 check(list[2].off>0,'medium slower')
 local l2=Co.choices(car,0,0.6,100,{[1]=0.15},false)
 near(l2[2].off,0.15,1e-9,'measured offset first')
 check(Co.choices(car,0,0.6,100,nil,true)==nil,'wet track: none')
 check(Co.choices(car,2,0.6,100,nil,false)==nil,'wet tyres fitted: none')
 car.compounds[1].curves={}
 check(Co.choices(car,0,0.6,100,nil,false)==nil,'no curve: fitted alone')
 check(not Co.mixed({S=true},'S') and Co.mixed({S=true},'M') and Co.mixed({S=true,M=true},nil) and not Co.mixed(nil,'S'),'mixed')
end
return T
