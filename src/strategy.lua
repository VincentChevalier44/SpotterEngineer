-- Stratégie d'arrêt (ingénieur) : meilleure fenêtre d'arrêt, tour optimal, nombre d'arrêts, ressortie dans le trafic,
-- undercut et overcut. Module pur, sans aucune fonction de CSP : le modèle est appris en course (src/stratdata.lua) et
-- donné ici sous forme de tables.
--
-- Temps d'un tour = rythme de base (pneus au mieux, sans carburant)
--                 + dégradation : perte d'adhérence de la courbe d'usure (WEAR_CURVE, % selon les km virtuels) aux km
--                   prévus pour ce tour, multipliée par la sensibilité du temps au tour (s par % d'adhérence perdu) ;
--                   les km virtuels par tour sont mesurés en course (ils contiennent déjà le style, la piste, la charge
--                   et la température) et projetés avec la tendance de la température de piste ; sans courbe : perte
--                   linéaire mesurée (s par tour d'âge) ;
--                 + carburant : masse embarquée (s par litre) ;
--                 + premier tour après l'arrêt : pneus à chauffer (warmup).
-- Arrêt = voie des stands (perte mesurée ou estimée) + pneus + ravitaillement du relais suivant, au moins le temps
--         d'arrêt minimal des règles d'AdvancedIA.
-- Contraintes : carburant du relais en cours (réservoir actuel), contenance du réservoir, adhérence plancher des pneus
-- (au-delà : relais trop long), arrêts obligatoires et leur fenêtre (règles d'AdvancedIA).
-- Recherche : programmation dynamique sur les tours restants (tour de chaque arrêt et nombre d'arrêts optimaux), puis
-- coût de chaque tour d'arrêt possible pour le premier arrêt (fenêtre : tours à moins de tolerance s de l'optimum).
local U=require('src/util')
local M={}
local INF=1e18
-- LUT { xs, ys } triée ; interpolation linéaire, bornée aux extrémités.
function M.lut(xs,ys)
 if not xs or not ys or #xs==0 or #xs~=#ys then return nil end
 local l={xs={},ys={},max=-INF}
 for k=1,#xs do
  local x,y=xs[k],ys[k]
  if type(x)~='number' or type(y)~='number' or not (math.abs(x)<INF and math.abs(y)<INF)
   or k>1 and x<=xs[k-1] then return nil end
  l.xs[k]=x; l.ys[k]=y; if y>l.max then l.max=y end
 end
 return l
end
function M.eval(l,x)
 local xs,ys=l.xs,l.ys; local n=#xs
 if x<=xs[1] then return ys[1] end
 if x>=xs[n] then return ys[n] end
 local lo,hi=1,n
 while hi-lo>1 do local mid=math.floor((lo+hi)/2); if xs[mid]<=x then lo=mid else hi=mid end end
 local t=(x-xs[lo])/(xs[hi]-xs[lo])
 return ys[lo]+(ys[hi]-ys[lo])*t
end
-- Texte d'une LUT d'AC « 0=100|10=98.5 » ou lignes « 0|100 » ; renvoie la LUT ou nil.
function M.parseLut(text)
 if type(text)~='string' then return nil end
 local xs,ys={},{}
 local inline=text:match('^%s*%((.*)%)%s*$')
 if inline then
  for a,b in inline:gmatch('([%d%.%-eE]+)%s*=%s*([%d%.%-eE]+)') do xs[#xs+1]=tonumber(a); ys[#ys+1]=tonumber(b) end
 else
  for raw in (text..'\n'):gmatch('([^\n]*)\n') do
   local line=raw:gsub(';.*$','')
   local a,b=line:match('^%s*([%d%.%-eE]+)%s*|%s*([%d%.%-eE]+)')
   if a then xs[#xs+1]=tonumber(a); ys[#ys+1]=tonumber(b) end
  end
 end
 if #xs<2 then return nil end
 return M.lut(xs,ys)
end
-- Modèle par défaut (valeurs prudentes, remplacées par les mesures).
function M.defaultModel()
 return {base=100,fuelPerLap=2.5,fuelK=0.03,tank=100,fuel=50,fuelMargin=2.0,
  wearF=nil,wearR=nil,kmF=0.25,kmR=0.25,km0F=0,km0R=0,gripK=0.6,degLinear=0.05,age0=0,
  warmup=1.5,pitLane=22,tyreChange=10,fuelRate=0.5,minPit=0,changeTyres=true,
  wearGrowth=0,gripFloor=94,trafficCost=1.5,trafficWindow=2.0,tolerance=2.0}
end
-- Perte d'adhérence (%) aux km virtuels donnés d'un essieu ; 0 sans courbe.
local function loss(curve,km) if not curve then return 0 end return math.max(0,curve.max-M.eval(curve,km)) end
-- Km virtuels moyens pendant le k-ième tour (0 = premier) d'un relais qui part de km0, à rate km par tour, avec une
-- croissance relative de l'usure de growth par tour (tendance de la température de piste). Piste qui refroidit
-- (growth < 0) : tendance prise sur GROWTH_LAPS tours au plus, l'usure projetée ne recule jamais (sinon, au-delà d'une
-- cinquantaine de tours, les pneus « guérissaient » et un relais sans fin devenait possible).
M.GROWTH_LAPS=25
local function kmAt(km0,rate,growth,k)
 if growth<0 and k>M.GROWTH_LAPS then return km0+rate*(k+0.5)*(1+growth*M.GROWTH_LAPS*0.5) end
 return km0+rate*(k+0.5)*(1+growth*k*0.5)
end
-- Dégradation (s) du k-ième tour d'un relais (pneus partis de km0F/km0R, âge0 tours pour la perte linéaire).
function M.lapDeg(m,km0F,km0R,age0,k)
 if m.wearF or m.wearR then
  local lf=loss(m.wearF,kmAt(km0F,m.kmF,m.wearGrowth,k))
  local lr=loss(m.wearR,kmAt(km0R,m.kmR,m.wearGrowth,k))
  local n=(m.wearF and 1 or 0)+(m.wearR and 1 or 0)
  return m.gripK*(lf+lr)/n
 end
 return m.degLinear*(age0+k)
end
-- Adhérence restante (%) au k-ième tour, ou nil sans courbe (plancher non vérifiable).
function M.lapGrip(m,km0F,km0R,k)
 if not (m.wearF or m.wearR) then return nil end
 local g=100
 if m.wearF then g=math.min(g,100-loss(m.wearF,kmAt(km0F,m.kmF,m.wearGrowth,k))) end
 if m.wearR then g=math.min(g,100-loss(m.wearR,kmAt(km0R,m.kmR,m.wearGrowth,k))) end
 return g
end
-- Sommes préfixes de la dégradation d'un relais (D[n] = somme des n premiers tours) et longueur maximale permise par
-- l'adhérence plancher.
local function prefix(m,km0F,km0R,age0,count)
 local D={[0]=0}; local life=count
 for k=0,count-1 do
  D[k+1]=D[k]+M.lapDeg(m,km0F,km0R,age0,k)
  local g=M.lapGrip(m,km0F,km0R,k)
  if g and g<m.gripFloor and life==count then life=k end
 end
 -- Sans courbe : perte linéaire au-delà de 4 s au tour = pneu fini.
 if not (m.wearF or m.wearR) and m.degLinear>0 then life=math.min(life,math.max(0,math.floor(4/m.degLinear)-age0)) end
 return D,life
end
M.prefix=prefix
-- Coût carburant d'un relais de n tours parti avec fuel litres : fuelK × somme de la masse moyenne de chaque tour.
local function fuelCost(m,n,fuel) return m.fuelK*(n*fuel-m.fuelPerLap*n*n*0.5) end
-- Économie de carburant (lift and coast, audit du 14/12/2026) : temps perdu par litre économisé. Le relais en cours peut
-- entamer les tours de réserve de la marge (jamais le plancher en litres, m.fuelFloor) en économisant : 1,5 tour de
-- carburant de trop à l'arrivée ne déclenche plus un arrêt de 29 s, l'ingénieur demande d'économiser.
-- Économie bornée : SAVE_MAX de la consommation du relais au plus, et moins de 2 tours (au-delà, l'ingénieur ne demande
-- plus d'économiser : c'est un arrêt qu'il faut) ; sinon le relais est impossible.
M.LIFT=2.5; M.SAVE_MAX=0.05
local function saving(m,n)
 local short=n*m.fuelPerLap+m.fuelMargin-m.fuel
 if short<=0 then return 0 end
 if short>n*m.fuelPerLap*M.SAVE_MAX or short>=2*m.fuelPerLap then return INF end
 return short*M.LIFT
end
-- Temps d'arrêt immobile : pneus, ravitaillement de liters litres, borné par le temps minimal.
function M.stationary(m,liters)
 local t=(m.changeTyres and m.tyreChange or 0)+m.fuelRate*math.max(0,liters)
 return math.max(t,m.minPit or 0)
end
-- Le tour d'arrêt x (fin du tour x) compte pour un arrêt obligatoire.
local function counts(race,x,rule)
 if (race.mandatory or 0)<=0 then return false end
 return rule and x==race.earlyLap or x>=(race.windowOpen or 0) and x<=(race.windowClose or INF)
end
-- Résolution complète. race = {done (tours finis), total (tours de la course), mandatory (arrêts encore dus),
-- windowOpen, windowClose (tours), rule (règle F1 du changement de composé), fixed (composé imposé au premier relais
-- neuf : préréglage de SetupLab)} ; traffic(n1) facultatif : pénalité (s) et détail de la ressortie si le premier
-- arrêt a lieu à la fin du tour done+n1.
-- Composés (Beta 2.2.0) : m.choices = {id, short, wearF, wearR, off (s/tour sur le monté)} des relais neufs possibles,
-- m.cur = id du composé monté (src/compounds.lua). Sans liste : un seul choix, le composé monté (courbes m.wearF,
-- m.wearR, même calcul qu'avant). Chaque relais neuf a une longueur et un composé. Règle F1, comptée comme AdvancedIA
-- (src/pits.lua, lu le 16/11/2026) : un arrêt obligatoire ne compte que si le composé monté à cet arrêt diffère de
-- celui de l'arrivée ; le composé du relais qui finit fait alors partie de l'état. plan.tyres[k] : composé monté au
-- k-ième arrêt du plan.
local function freshChoices(m)
 if m.choices and #m.choices>0 then return m.choices end
 return {{id=m.cur,wearF=m.wearF,wearR=m.wearR,off=0}}
end
function M.solve(m,race,traffic)
 local done=math.max(0,math.floor(race.done or 0))
 local total=math.max(done+1,math.floor(race.total or done+1))
 local R=total-done
 local plan={ok=false,done=done,total=total,stops=0,laps={},costs={},losses={},window=nil,optimal=nil,reason='',tyres={}}
 if m.fuelPerLap<=0 or m.base<=0 then plan.reason='model'; return plan end
 if R==1 and m.fuel+1e-6<m.fuelPerLap then
  plan.reason='unreachable'; plan.fuelShort=m.fuelPerLap-m.fuel
  plan.mandatoryLost=(race.mandatory or 0)>0
  return plan
 end
 local tankLaps=math.floor((m.tank-m.fuelMargin)/m.fuelPerLap)
 if tankLaps<1 then plan.reason='tank'; return plan end
 -- Relais neuf de chaque composé : dégradation et durée de vie. Relais neuf de 120 tours au plus : sans limite de
 -- carburant ni d'usure, le calcul resterait proportionnel au carré des tours restants (course d'endurance) ; aucune
 -- stratégie réelle ne fait plus.
 local list=freshChoices(m)
 local C={}
 for k=1,#list do
  local ch=list[k]
  -- Courbe absente d'un essieu : false (aucune courbe), jamais celle du composé monté prise par __index.
  local view=setmetatable({wearF=ch.wearF or false,wearR=ch.wearR or false},{__index=m})
  local D,life=prefix(view,0,0,0,math.min(R,tankLaps))
  -- Temps de relais maximal du profil d'AdvancedIA (audit du 14/12/2026) : m.stintMax tours par relais neuf.
  local maxN=math.max(0,math.min(life,tankLaps,R,120,m.stintMax or INF))
  if maxN>=1 then C[#C+1]={id=ch.id,short=ch.short,D=D,max=maxN,off=ch.off or 0,other=ch.id~=m.cur} end
 end
 if #C==0 then plan.reason='life'; return plan end
 -- Règle F1 jugée seulement quand un autre composé sec est possible (sinon, comme avant : le calcul l'ignore).
 local rule=false
 if race.rule then for k=1,#C do if C[k].other then rule=true end end end
 local fixed=nil
 if race.fixed~=nil then for k=1,#C do if C[k].id==race.fixed then fixed=k end end end
 -- Rang dans C du composé monté (0 : absent de la liste, tout composé est alors un changement).
 local p0=0
 for k=1,#C do if C[k].id==m.cur then p0=k end end
 -- Relais en cours : pneus actuels, carburant actuel.
 local Dc,lifeC=prefix(m,m.km0F,m.km0R,m.age0,R)
 -- Carburant du relais en cours avec la même marge que l'ingénieur (pas de plan qui finit à 0,1 L pendant qu'il
 -- demande d'économiser).
 local fuelLaps=math.floor((m.fuel-m.fuelMargin)/m.fuelPerLap)
 -- Pneus déjà sous le plancher d'adhérence : le plancher ne force plus un arrêt à chaque tour (la dégradation, comptée
 -- dans le coût, décide) ; il ne limite que les relais à venir.
 -- Tours possibles jusqu'au plancher en litres (m.fuelFloor) : au-delà de fuelLaps, en économisant (saving).
 local fuelMax=fuelLaps
 if m.fuelFloor and m.fuelFloor<m.fuelMargin then fuelMax=math.max(fuelLaps,math.floor((m.fuel-m.fuelFloor)/m.fuelPerLap)) end
 local maxCurrent=math.max(1,math.min(R,lifeC>0 and lifeC or R,fuelMax>0 and fuelMax or 1,m.stintNow or INF))
 plan.fuelLaps=fuelLaps
 -- f[x][s] : coût minimal de x (arrêt à la fin du tour x) à l'arrivée, dans l'état s = q × (P+1) + p : q arrêts
 -- obligatoires encore dus avant de compter cet arrêt, p rang du composé de l'arrivée (règle F1 seulement : P = #C ;
 -- sans elle P = 0, un seul état par q, le calcul d'avant) ; nxtN, nxtC : longueur et composé (rang dans C) du relais
 -- choisi.
 local Q=math.max(0,math.floor(race.mandatory or 0))
 -- Une voiture ne peut s'arrêter qu'une fois par tour et jamais après l'arrivée.
 if Q>=R then
  if race.noFallback then plan.reason='mandatory'; return plan end
  Q=0; plan.mandatoryLost=true; plan.reason='mandatory'
 end
 local P=rule and #C or 0
 local f,nxtN,nxtC={},{},{}
 -- Un arrêt ne retire pas de carburant. À la fin du tour x il reste au moins la marge (après ravitaillement
 -- au strict nécessaire), ou davantage si le réservoir initial couvre encore plusieurs relais. Le reliquat
 -- dépend donc du tour x seul. Il intervient dans le CHOIX du relais et pèse aussi sur les relais suivants.
 local fuelPart,pitPart={},{}
 local longest=0; for k=1,#C do longest=math.max(longest,C[k].max) end
 local previous
 local function fuelAt(x)
  local left=math.max(m.fuelMargin,m.fuel-(x-done)*m.fuelPerLap)
  -- Arrêt d'urgence au premier tour, même quand la réserve n'est déjà plus assurée.
  if x==done+1 then left=math.max(0,m.fuel-m.fuelPerLap) end
  if left==previous then return end
  previous=left
  for n=1,longest do
   local fuelLoad=math.max(left,math.min(m.tank,n*m.fuelPerLap+m.fuelMargin))
   fuelPart[n]=fuelCost(m,n,fuelLoad)
   pitPart[n]=m.pitLane+M.stationary(m,fuelLoad-left)
  end
 end
 local warmup=m.warmup
 -- Meilleur relais neuf après l'arrêt de la fin du tour x, dans l'état (q, p) ; only : rang du seul composé permis
 -- (nil : tous).
 local function best(x,q,p,only)
  local bc,bn,bk=INF,nil,nil
  local inWindow=q>0 and counts(race,x,rule)
  for k=only or 1,only or #C do
   local ch=C[k]
   local q2=q; if inWindow and (not rule or k~=p) then q2=q-1 end
   local base2=q2*(P+1)+(rule and k or 0)
   local lapTime=m.base+ch.off; local D=ch.D
   for n=1,math.min(ch.max,total-x) do
    local rest
    if x+n==total then rest=q2==0 and 0 or INF else rest=f[x+n][base2] end
    local c=pitPart[n]+(n*lapTime+D[n]+fuelPart[n]+warmup)+rest
    if c<bc then bc=c; bn=n; bk=k end
   end
  end
  return bc,bn,bk
 end
 -- Remplissage de f. Hors fenêtre (ou sans règle), le composé de l'arrivée p ne change rien : un seul calcul copié
 -- pour chaque p. Dans la fenêtre avec la règle : par composé k, le meilleur relais quand l'arrêt compte (q-1) et
 -- quand il ne compte pas (q), puis pour chaque p le minimum (k ~= p : compte ; k == p : ne compte pas). Mêmes
 -- comparaisons, dans le même ordre, que best(x,q,p) : résultat identique au bit près, 4 à 5 fois plus rapide.
 local Ac,An,Bc,Bn={},{},{},{}
 for x=total,done+1,-1 do
  fuelAt(x)
  local fx,nx,cx={},{},{}; f[x]=fx; nxtN[x]=nx; nxtC[x]=cx
  for q=0,Q do
   if rule and q>0 and counts(race,x,rule) then
    for k=1,#C do Ac[k],An[k]=best(x,q,0,k); Bc[k],Bn[k]=best(x,q,k,k) end
    for p=0,P do
     local bc,bn,bk=INF,nil,nil
     for k=1,#C do
      local c,n; if k~=p then c,n=Ac[k],An[k] else c,n=Bc[k],Bn[k] end
      if c<bc then bc=c; bn=n; bk=k end
     end
     local s2=q*(P+1)+p; fx[s2],nx[s2],cx[s2]=bc,bn,bk
    end
   else
    local c,n,k=best(x,q,0)
    for p=0,P do local s2=q*(P+1)+p; fx[s2],nx[s2],cx[s2]=c,n,k end
   end
  end
 end
 local s0=Q*(P+1)+(rule and p0 or 0)
 -- Premier relais : n1 tours encore à faire avec les pneus actuels (n1=R : aucun arrêt). first[n1] : relais neuf qui
 -- suit le premier arrêt (longueur, composé), imposé par fixed s'il y en a un.
 local bestCost,bestN=INF,nil
 local first={}
 for n1=1,math.min(R,maxCurrent) do
  -- Premier tour toujours possible (réservoir presque vide : arrêt à la fin de ce tour, comme avant), sans économie.
  local lift=n1>fuelLaps and n1>1 and saving(m,n1) or 0
  -- En économisant progressivement, la moitié des litres sauvés pèse en moyenne sur le relais.
  local mass=math.max(0,fuelCost(m,n1,m.fuel))+m.fuelK*n1*0.5*lift/M.LIFT
  local stint=n1*m.base+Dc[n1]+mass+lift
  local c
  local detail=nil
  -- Perte de cet arrêt (s) : voie, pneus et ravitaillement pour le relais suivant, comme dans le coût.
  local loss=nil
  if n1==R then c=Q==0 and stint or INF
  else
   local x=done+n1
   fuelAt(x)
   local rest,n2,k2
   if fixed then rest,n2,k2=best(x,Q,rule and p0 or 0,fixed)
   else rest=f[x] and f[x][s0] or INF; n2=nxtN[x] and nxtN[x][s0]; k2=nxtC[x] and nxtC[x][s0] end
   c=stint+rest
   first[n1]={n=n2,k=k2}
   if n2 then loss=pitPart[n2] end
   if traffic and c<INF then local pen,info=traffic(n1,loss); c=c+(pen or 0); detail=info end
  end
  plan.costs[n1]=c<INF and c or nil
  plan.losses[n1]=loss
  if detail then plan.detail=plan.detail or {}; plan.detail[n1]=detail end
  if c<bestCost then bestCost=c; bestN=n1 end
 end
 if not bestN then
  -- Sans arrêt obligatoire, des relais neufs mènent toujours à l'arrivée : l'échec vient de la fenêtre réglementaire.
  plan.reason=Q>0 and 'mandatory' or 'unreachable'
  -- Arrêt obligatoire devenu impossible (fenêtre qui ferme avant le premier arrêt possible, dernier tour, composé
  -- imposé sans changement sous la règle) : le plan reste fait sans lui, pour le carburant et les pneus (sinon plus
  -- aucun « box », même à sec). plan.mandatoryLost le signale.
  if Q>0 and not race.noFallback then
   local r2={}; for k,v in pairs(race) do r2[k]=v end
   r2.mandatory=0; r2.noFallback=true
   local p2=M.solve(m,r2,traffic)
   if p2.ok then
    p2.mandatoryLost=true; p2.reason='mandatory'
    if p2.immediate then p2.immediate.mandatoryLost=true; p2.immediate.reason='mandatory' end
    return p2
   end
  end
  return plan
 end
 -- Une décision avancée (neutralisation, couverture) doit reprendre la suite calculée pour CE tour,
 -- y compris le composé et le ravitaillement. On ne garde pas les tables de programmation dynamique.
 local function reconstruct(plan,bestN)
  plan.ok=true; plan.cost=plan.costs[bestN]
  -- Arrêts du plan optimal, et composé monté à chacun.
  if bestN<R then
   local x=done+bestN; local q=Q; local p=rule and p0 or 0
   plan.laps[1]=x
   local n,k=first[bestN].n,first[bestN].k
   while n and k do
    plan.tyres[#plan.tyres+1]=C[k].id
    if q>0 and counts(race,x,rule) and (not rule or k~=p) then
     plan.mandatoryLap=plan.mandatoryLap or x
     if x==race.earlyLap then plan.earlyLap=x end
     q=q-1
    end
    p=rule and k or 0
    x=x+n
    if x>=total then break end
    plan.laps[#plan.laps+1]=x
    n,k=nxtN[x] and nxtN[x][q*(P+1)+p],nxtC[x] and nxtC[x][q*(P+1)+p]
   end
  end
  plan.compounds=#C>1
  plan.stops=#plan.laps
  plan.optimal=plan.laps[1]
  -- Fenêtre : tours d'arrêt contigus autour de l'optimum dont le coût reste à moins de tolerance s.
  if plan.optimal then
   local lo,hi=bestN,bestN
   if plan.cost-bestCost<=m.tolerance then
    while lo>1 and plan.costs[lo-1] and plan.costs[lo-1]-bestCost<=m.tolerance do lo=lo-1 end
    while hi<R-1 and plan.costs[hi+1] and plan.costs[hi+1]-bestCost<=m.tolerance do hi=hi+1 end
   end
   plan.window={done+lo,done+hi}
  end
  -- Pertes au tour dues aux pneus : maintenant (relais en cours) et au tour optimal.
  plan.degNow=M.lapDeg(m,m.km0F,m.km0R,m.age0,0)
  plan.degAtStop=M.lapDeg(m,m.km0F,m.km0R,m.age0,math.max(0,bestN-1))
  plan.gripNow=M.lapGrip(m,m.km0F,m.km0R,0)
  plan.gripAtStop=M.lapGrip(m,m.km0F,m.km0R,math.max(0,bestN-1))
  -- Carburant : litres manquants pour finir sans arrêt (ou à l'arrêt prévu) avec le réservoir actuel.
  local need=(plan.optimal and bestN or R)*m.fuelPerLap
  plan.fuelShort=math.max(0,need-m.fuel)
  plan.fuelSpare=m.fuel-need
  plan.saveLitres=bestN>1 and math.max(0,need+m.fuelMargin-m.fuel) or 0
  -- Temps cible du tour en cours (modèle) : base + dégradation + carburant.
  plan.target=m.base+plan.degNow+m.fuelK*math.max(0,m.fuel-m.fuelPerLap*0.5)
 end
 local committed=race.committed and race.committed-done
 if committed and committed<R and plan.costs[committed] then bestN=committed end
 reconstruct(plan,bestN)
 if bestN~=1 and R>1 and plan.costs[1] then
  plan.immediate={done=done,total=total,laps={},tyres={},costs=plan.costs,losses=plan.losses,
   detail=plan.detail,fuelLaps=fuelLaps,reason=plan.reason,mandatoryLost=plan.mandatoryLost}
  reconstruct(plan.immediate,1)
 end
 return plan
end
-- Ressortie des stands : où le joueur reprend la piste s'il s'arrête à la fin du tour done+n1. me = {progress (tours,
-- continu), pace (s/tour), fresh (rythme pneus neufs)} ; rivals[k] = {index, progress, pace, stopLap (ou -1)} ; loss :
-- perte de l'arrêt (s). Renvoie pénalité (s) et info {position, ahead, aheadGap, behind, behindGap}.
function M.rejoin(m,me,rivals,done,n1,loss)
 local lapsToLine=(done+n1)-me.progress
 if lapsToLine<0 then lapsToLine=0 end
 -- Instant de la ressortie (s à partir de maintenant) : arrivée sur la ligne, plus la perte de l'arrêt. À cet instant,
 -- le joueur est sur la ligne (sortie des stands), là où il aurait été loss secondes plus tôt sans s'arrêter.
 local T=lapsToLine*me.pace+loss
 local mine=done+n1
 local penalty=0
 local info={position=1,ahead=-1,aheadGap=nil,behind=-1,behindGap=nil}
 for k=1,#rivals do
  local r=rivals[k]
  -- Progression du rival à l'instant de la ressortie (ses propres tours) ; son arrêt prévu (fin de son tour stopLap)
  -- tombe avant cet instant : il perd lui aussi le temps d'un arrêt.
  local p=r.progress+T/r.pace
  if r.stopLap and r.stopLap>=0 and r.stopLap>r.progress and r.stopLap<=p then
   p=math.max(r.stopLap,p-loss/r.pace)
  end
  -- Écart en temps sur la piste (rival devant > 0) à l'instant de la ressortie ; position au classement.
  local race=p-mine
  if race>0 then info.position=info.position+1 end
  local onTrack=U.wrap(race)*me.pace
  if onTrack>0 and (info.aheadGap==nil or onTrack<info.aheadGap) then info.aheadGap=onTrack; info.ahead=r.index end
  if onTrack<=0 and (info.behindGap==nil or -onTrack<info.behindGap) then info.behindGap=-onTrack; info.behind=r.index end
  local w=m.trafficWindow
  local factor=math.abs(race)>=0.5 and 0.5 or 1
  if onTrack>0 and onTrack<w and r.pace>me.fresh then
   penalty=penalty+(w-onTrack)/w*m.trafficCost*factor
  elseif onTrack<=0 and onTrack>-1 then
   penalty=penalty+0.3*factor
  end
 end
 return penalty,info
end
-- Duel avec un rival (undercut / overcut) : simulation tour par tour sur horizon tours. a et b : {gap (s, a devant de
-- b > 0 au départ), km0F, km0R, age0, stop (tour de l'arrêt, -1 : aucun)} pour le joueur (a) et le rival (b), même
-- modèle de voiture ; renvoie l'écart final (a devant > 0).
function M.duel(m,done,a,b,horizon,loss)
 local gap=a.gap
 local function lap(c,j)
  if c.stop>=0 and done+j>c.stop then
   local k=done+j-c.stop-1
   return M.lapDeg(m,0,0,0,k)+(k==0 and m.warmup or 0)
  end
  return M.lapDeg(m,c.km0F,c.km0R,c.age0,j-1)
 end
 for j=1,horizon do
  local ta=lap(a,j)+(a.stop==done+j and loss or 0)
  local tb=lap(b,j)+(b.stop==done+j and loss or 0)
  gap=gap+(tb-ta)
 end
 return gap
end
-- État de l'undercut / overcut sur la voiture devant (gap > 0 : elle est devant de gap s) et de la menace d'undercut de
-- la voiture derrière (1.3.1 : trois scénarios cohérents, revue de la 1.3.0). R : tours restants (horizon borné, rien
-- au-delà de l'arrivée). Arrêt du rival inconnu (pas de plan d'AdvancedIA) : il répond au tour suivant (cas prudent).
--   undercut : le joueur s'arrête au tour en cours (done+1), le rival à son arrêt (ou done+2) ; marge finale undercutGap
--             (joueur devant > 0), gain sur la situation actuelle undercutGain ; possible au-delà de DUEL_MARGIN s ;
--   overcut  : le rival s'arrête d'abord (son arrêt, ou done+1), le joueur au tour suivant ; même seuil ;
--   menace   : le rival derrière s'arrête au tour en cours, le joueur répond au tour suivant ; menace s'il passe devant.
-- Même modèle de voiture pour les deux (rythme de base égal) : seuls les pneus et la perte de l'arrêt comptent.
M.DUEL_MARGIN=1.0
function M.duels(m,done,me,ahead,behind,loss,horizon,R)
 horizon=horizon or 8
 local last=R and R>0 and done+R or nil
 local function cap(h) h=math.min(h,horizon+2); if last then h=math.min(h,last-done) end; return h end
 local out={}
 -- Beta 2.3.2 : rival qui ne s'arrête plus (noStop, plan d'AdvancedIA à 0 arrêt) : ni undercut ni overcut sur lui, ni
 -- menace d'undercut de sa part (il ne répondra pas, il n'attaquera pas par un arrêt).
 if ahead and ahead.gap and ahead.gap<6 and not ahead.noStop then
  -- Arrêt du rival déjà passé (AdvancedIA en retard sur son plan) : inconnu, comme sans plan (sinon il roulerait sur
  -- des pneus neufs sans avoir payé l'arrêt).
  local stop=ahead.stop and ahead.stop>done and ahead.stop or -1
  local rivalStop=stop>=0 and stop or done+2
  if not last or rivalStop<last then
   local A={gap=-ahead.gap,km0F=me.km0F,km0R=me.km0R,age0=me.age0,stop=done+1}
   local B={gap=0,km0F=ahead.km0F,km0R=ahead.km0R,age0=ahead.age0,stop=rivalStop}
   local h=cap(math.max(rivalStop-done+2,3))
   if done+h>rivalStop then
    out.undercutGap=M.duel(m,done,A,B,h,loss)
    out.undercutGain=out.undercutGap+ahead.gap
    out.undercut=rivalStop>A.stop and out.undercutGap>M.DUEL_MARGIN
   end
  end
  local first=stop>=0 and stop or done+1
  if not last or first+1<last then
   local A2={gap=-ahead.gap,km0F=me.km0F,km0R=me.km0R,age0=me.age0,stop=first+1}
   local B2={gap=0,km0F=ahead.km0F,km0R=ahead.km0R,age0=ahead.age0,stop=first}
   local h=cap(math.max(first-done+3,4))
   if done+h>first+1 then
    out.overcutGap=M.duel(m,done,A2,B2,h,loss)
    out.overcut=not out.undercut and out.overcutGap>M.DUEL_MARGIN
   end
  end
 end
 if behind and behind.gap and behind.gap<6 and not behind.noStop and (not last or done+2<last) then
  local A={gap=behind.gap,km0F=me.km0F,km0R=me.km0R,age0=me.age0,stop=done+2}
  local B={gap=0,km0F=behind.km0F,km0R=behind.km0R,age0=behind.age0,stop=done+1}
  local g=M.duel(m,done,A,B,cap(4),loss)
  out.threat=g<0
 end
 return out
end
return M
