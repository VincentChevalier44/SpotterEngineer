-- Stratège (ingénieur) : relie les mesures (src/stratdata.lua), les données de la voiture (courbes d'usure, réservoir,
-- temps d'arrêt), les règles et plans d'AdvancedIA (arrêts obligatoires, fenêtre, arrêts prévus des IA) et le calcul
-- (src/strategy.lua). Recalcul à chaque tour du joueur, à chaque arrêt et au début d'une neutralisation ; résultat
-- gardé pour l'overlay Stratégie et les annonces (fenêtre, tour optimal, box, undercut, overcut). Module pur.
local U=require('src/util')
local S=require('src/strategy')
local SD=require('src/stratdata')
local Timing=require('src/timing')
local Link=require('src/link')
local Say=require('src/say')
local Voice=require('src/voice')
local Compounds=require('src/compounds')
local M={}
-- Temps passé dans la voie avant de juger qu'un rival s'arrête (s).
M.RIVAL_LANE=1
-- Table vide partagée (voiture sans données, courbes absentes) : jamais modifiée.
local NONE={}
function M.new()
 return {data=SD.new(),car=nil,plan=nil,model=nil,duel=nil,rejoin=nil,solvedLap=-1,solvedAt=-1e9,neutral=false,
  announcedWindow=nil,boxSaid={},lastPit={},rivalPit={},rivalLaneAt={},rivalSaid={},costMs=0,status='learning',neutralBox=false,targetPrev=nil,ready=false,boxLap=false,stopDone=false,
  stayOutSaid=false,hadStop=false,noMoreSaid=false,exitAt=-1e9,windowAt=-1e9}
end
-- Retard sur le leader en tours, en continu (tours + fraction) : stable quand le leader passe la ligne avant le joueur
-- (les tours entiers du leader feraient croire le joueur attardé pendant ce temps). 0 pour le leader ou sans leader.
local function behindLeader(F,me)
 if not me or me.position==1 then return 0 end
 for i=0,F.count-1 do
  local c=F.cars[i]
  if c.valid and c.position==1 then return math.max(0,(c.laps+(c.spline or 0))-(me.laps+(me.spline or 0))) end
 end
 return 0
end
M.behindLeader=behindLeader
-- Voiture en tête (le joueur s'il mène, ou faute de classement).
local function leaderOf(F,me)
 if me.position==1 then return me end
 for i=0,F.count-1 do local c=F.cars[i]; if c.valid and c.position==1 then return c end end
 return me
end
-- Tours de la course : course aux tours, ou course au temps (temps restant / rythme, plus le tour de plus éventuel).
-- over, overLeader : tours finis du joueur et du leader quand le temps s'est écoulé (retenus à chaque image, M.step).
-- Course au temps (relecture du 15/11/2026) : la course finit pour tous au passage du leader après l'échéance ; un
-- joueur à quelques secondes derrière lui, encore dans son tour à l'échéance, en fait un de plus que son propre
-- chrono ne le dit. Tours du leader, puis ceux du joueur d'après son retard (même rythme supposé).
local function totalLaps(F,me,pace,over,overLeader)
 -- Course aux tours : un pilote attardé en fait moins (tours de retard sur le leader).
 if not F.timed and F.laps>0 then return math.max(me.laps+1,math.ceil(F.laps-behindLeader(F,me)-1e-6)) end
 if pace and pace>0 and F.timeLeft>0 then
  -- Course au temps : le tour en cours compte (fraction déjà faite), puis les tours que permet le temps restant.
  local L=leaderOf(F,me)
  local leaderTotal=L.laps+math.max(1,math.floor(F.timeLeft/pace+(L.spline or 0))+1)+(F.additional and 1 or 0)
  return math.max(me.laps+1,math.ceil(leaderTotal-behindLeader(F,me)-1e-6))
 end
 -- Temps écoulé : le tour de l'échéance, et le tour de plus s'il existe. Compté depuis le tour de l'échéance, pas
 -- depuis le tour en cours : avec le tour de plus, il restait « deux tours » pendant tout le dernier tour (carburant
 -- jugé court, « box ce tour-ci » dans le dernier tour).
 if F.timed and pace and pace>0 then
  if not overLeader then return math.max(me.laps+1,(over or me.laps)+1+(F.additional and 1 or 0)) end
  return math.max(me.laps+1,math.ceil(overLeader+1+(F.additional and 1 or 0)-behindLeader(F,me)-1e-6))
 end
 return F.laps>0 and F.laps or me.laps+1
end
-- Tours de la course sans plan (stratégie coupée, plan pas encore calculé), pour le carburant de l'ingénieur ; nil
-- quand rien ne permet de les compter (course au temps sans rythme mesuré, séance sans nombre de tours).
function M.total(t,F,me)
 if F.timed then if not (t.pace and t.pace>0) then return nil end
 elseif (F.laps or 0)<=0 then return nil end
 return totalLaps(F,me,t.pace,t.overLap,t.overLeader)
end
-- Arrêts du joueur vus depuis l'ouverture de la fenêtre (compteur d'arrêts d'AdvancedIA suivi pendant l'état « open »),
-- ou nil si l'ouverture n'a pas été vue par cet état de l'app (rechargement dans la fenêtre : compte inconnu).
function M.windowStops(t,d)
 if not d then return t.winStops end
 local stops=d.playerStops or 0
 if d.pitState=='pending' then t.winStops=0
 elseif d.pitState~='open' then t.winStops=nil
 elseif t.winStops and t.stopsSeen and stops>t.stopsSeen then t.winStops=t.winStops+stops-t.stopsSeen end
 t.stopsSeen=stops
 return t.winStops
end
-- Arrêts obligatoires encore dus et fenêtre (tours), d'après les règles d'AdvancedIA.
-- Arrêts encore dus : avant la fenêtre, tous (un arrêt fait avant ne compte pas), sauf un arrêt déjà compté sous
-- neutralisation (AdvancedIA Beta 1.63, voir Link.owedBeforeWindow) ; pendant, le signal d'AdvancedIA
-- (pitDue : 0 ou 1) et, à plusieurs arrêts obligatoires, ceux qui restent (made : arrêts du joueur vus dans la fenêtre,
-- M.windowStops ; inconnu : le signal seul) ; après, aucun. Fenêtre en tours du joueur : AdvancedIA compte l'arrêt à
-- l'arrivée à l'emplacement, sur les tours ENTIERS du leader (ou le temps, course chronométrée ou fenêtre de CSP).
-- Ouverture : premier tour x dont la fin trouve la fenêtre ouverte, BOX tour de marge (emplacement avant la ligne) ;
-- fermeture avec 0,3 tour de marge. frac : part du tour en cours déjà faite (temps et CSP : l'avancement est lu
-- maintenant, pas au début du tour).
local BOX=0.1
local function rules(d,done,total,pace,F,behind,frac,made,before,pc)
 if not d or d.pitState=='off' or d.pitWaived or (d.mandatoryStops or 0)<=0 then return 0,0,total end
 local owed=0
 if d.pitState=='pending' then owed=before~=false and d.mandatoryStops or 0
 elseif d.pitState=='open' and (d.pitDue or 0)>0 then owed=made and math.max(d.pitDue,d.mandatoryStops-made) or d.pitDue end
 -- Plan.v1 connaît aussi les arrêts validés avant un rechargement et ceux refusés pour le composé.
 -- Le pont des règles est plus fréquent, une dispense ou une obligation soldée y prime sur un ancien plan.
 if pc and owed>0 then
  local pending=pc.mandatoryOwed
  if pending==nil and (pc.windowStops or -1)>=0 then pending=math.max(0,d.mandatoryStops-pc.windowStops) end
  if pending and pending>=0 and pending<=d.mandatoryStops and (pending>0 or (d.pitDue or 0)==0) then owed=pending end
  local a,b=pc.windowFromLap,pc.windowToLap
  if a and a>=1 and b and b>=a and b>done and a<=total then return owed,a,b,a,b end
 end
 local p=math.max(1,pace or 100)
 local from=done+(frac or 0)
 local open,close,hardClose
 if not d.pitOpen or not d.pitClose or not d.pitPosition then return owed,done+1,total end
 if d.pitCsp then
  open=from+math.max(0,(d.pitOpen-d.pitPosition)/1000/p); close=from+math.max(0,(d.pitClose-d.pitPosition)/1000/p)
 elseif d.pitPosition>=0 and d.pitPosition<1 then
  if F and F.timed and F.timeLeft>0 then
   -- Course au temps : avancement continu (temps), converti en tours du joueur depuis maintenant.
   local perUnit=F.timeLeft/(1-d.pitPosition)/p
   open=from+math.max(0,(d.pitOpen-d.pitPosition)*perUnit); close=from+math.max(0,(d.pitClose-d.pitPosition)*perUnit)
  else
   -- Course aux tours : la fenêtre s'ouvre quand le leader a fini son tour N (premier entier à atteindre le seuil) ;
   -- le joueur, en retard de behind tours, y est à la fin de son tour N - behind. Sans l'arrondi, « box » était dit
   -- un tour trop tôt et l'arrêt n'était pas compté (20 tours, 42 %, joueur à un demi-tour : tour 8 au lieu de 9).
   local laps=F and F.laps>0 and F.laps or total
   open=math.ceil(d.pitOpen*laps-1e-6)-(behind or 0); close=d.pitClose*laps-(behind or 0)
   hardClose=math.floor(math.floor(d.pitClose*laps+1e-9)-(behind or 0)+1e-9)+1
  end
 else open=d.pitOpen*total; close=d.pitClose*total end
 local first,last=math.ceil(open+BOX-1e-9),math.floor(close-0.3)
 local hardOpen=math.floor(open+1e-9)+1
 hardClose=hardClose or math.floor(close+1e-9)
 -- Fenêtre déjà ouverte pour AdvancedIA : un arrêt ce tour-ci compte.
 if d.pitState=='open' then first=math.min(first,done+1); hardOpen=math.min(hardOpen,done+1) end
 -- Sans Plan.v1, garder la marge de prudence si elle laisse le temps de faire les arrêts dus.
 -- Sinon reprendre les bornes du producteur, en particulier sur les courses courtes (GT 10 tours : T6 seul).
 if last-math.max(first,done+1)+1<math.max(1,owed) then first,last=hardOpen,hardClose end
 return owed,first,last,hardOpen,hardClose
end
-- Rythme de référence du joueur : médiane des derniers tours propres, sinon meilleur tour.
local function pace(t,ctx)
 local d=t.data
 local list={}
 for k=math.max(1,#d.clean-4),#d.clean do list[#list+1]=d.clean[k].time end
 if #list>0 then return U.median(list) end
 local p=Timing.pace(ctx.timing,ctx.F.player,3)
 return p or d.best
end
-- Âge des pneus d'un rival (tours depuis son dernier passage aux stands vu par l'app, ou relais d'AdvancedIA).
local function rivalAge(t,ctx,i,p)
 local c=ctx.F.cars[i]
 local seen=t.lastPit[i]
 if seen then return math.max(0,c.laps-seen) end
 local lc=Link.car(ctx.link,i)
 if lc and lc.stintFor and lc.stintFor>0 and p then return math.floor(lc.stintFor/p) end
 return c.laps
end
-- Plan prêt à être annoncé. Il est calculé et affiché dès le départ (overlay Stratégie : modèle estimé), mais aucune
-- annonce n'en part (fenêtre, tour optimal, box, undercut / overcut, carburant jusqu'à l'arrêt, temps cible) tant
-- qu'il repose sur des estimations : il faut deux tours propres mesurés (le tour du départ ne l'est jamais), ou trois
-- tours vus par l'app hors arrêt et neutralisation (tours lents ; audit du 14/12/2026 : jamais sous la voiture de
-- sécurité seulement), ou un arrêt qui ne peut pas attendre (carburant mesuré pour
-- deux tours au plus). Compté sur ce que l'app a vu dans la séance (remis à zéro à chaque séance ; un rechargement en
-- course repart de zéro). Avant, les rappels réglementaires d'AdvancedIA (fenêtre ouverte, fermeture proche) restent
-- dits : un arrêt obligatoire n'est jamais oublié.
M.readyClean=2; M.readyLaps=3
local function dataReady(d) return #d.clean>=M.readyClean or (d.measured or 0)>=M.readyLaps end
M.dataReady=function(t) return dataReady(t.data) end
local function ready(t)
 local plan=t.plan
 if not plan or not plan.ok then return false end
 if dataReady(t.data) then return true end
 return t.data.fuelPerLap~=nil and plan.optimal~=nil and plan.fuelLaps~=nil and plan.fuelLaps<=2
end
M.ready=ready
-- Tour d'arrêt retenu, seule référence des appels « box », du plan publié (pitplan), du duel publié (strategy) et du
-- carburant jusqu'à l'arrêt : celui du « box » engagé, sinon le tour optimal du plan ; nil sans arrêt prévu.
function M.stopLap(t)
 if t.boxLap then return t.boxLap end
 local plan=t.plan
 return plan and plan.ok and plan.optimal or nil
end
function M.saving(t)
 if not t or t.suspended then return false end
 return t.saving==true or t.ready and t.plan and t.plan.ok and (t.plan.saveLitres or 0)>1e-6 or false
end
-- Un arrêt carburant avant la fenêtre ne remplace jamais le rappel réglementaire du spotter.
function M.regulatoryLap(t,me,d)
 if not t or t.suspended or not t.ready or not me or me.pitlane or me.finished then return nil end
 local plan=t.plan
 if not plan or not plan.ok or plan.mandatoryLost or t.owed==0 then return nil end
 if d and (d.pitWaived or d.pitsClosed or d.red or d.pitState=='closed' or d.pitState=='off'
  or d.pitState=='open' and d.pitDue==0) then return nil end
 local lap=plan.mandatoryLap or M.stopLap(t)
 if not lap or lap<=me.laps or t.windowClose and lap>t.windowClose then return nil end
 if t.windowOpen and lap<t.windowOpen and not (d and d.neutral and plan.earlyLap==lap) then return nil end
 return lap
end
-- Arrêt au tour en cours (« box » engagé ou tour optimal) : ni overcut (« on reste dehors ») ni menace d'undercut dits
-- ou publiés, l'arrêt de ce tour les contredit (revue du 16/11/2026 : « box ce tour-ci » puis « on reste dehors, on
-- fait l'overcut » dans le même tour).
local function stopping(t,me)
 local L=M.stopLap(t)
 return L~=nil and me~=nil and L<=me.laps+1
end
-- Avancement sur le tour des appels « box » (partagé par boxCalls et pitplan) : « box au prochain tour » après
-- BOX_NEXT_AT de l'avant-dernier tour ; « box ce tour-ci » (et boxnow publié) à partir de BOX_NOW_FROM ; ni « box ce
-- tour-ci » ni arrêt sous neutralisation à partir de BOX_NOW_TO (entrée des stands trop proche).
M.BOX_NEXT_AT=0.6; M.BOX_NOW_FROM=0.1; M.BOX_NOW_TO=0.7
-- Écart (s) entre le joueur et la voiture i, devant (ahead) ou derrière lui, ou nil.
local function gapTo(ctx,i,ahead)
 local F=ctx.F
 return ahead and Timing.gap(ctx.timing,i,F.player,ctx.now) or Timing.gap(ctx.timing,F.player,i,ctx.now)
end
-- Effet du carburant sur le temps au tour (s par litre) : nul sans consommation (réglage d'AC, voiture sans
-- carburant), le même pour l'ajustement du temps de base et pour le modèle (sinon le temps cible est faussé).
local function consumes(F,fpl)
 return F.fuelRate~=0 and (F.me.fuel>0 or (fpl or 0)>0 or (F.me.fuelPerLapAC or 0)>0)
end
local function fuelEffect(F,cfg,fpl) if not consumes(F,fpl) then return 0 end return cfg.fuelK end
M.fuelEffect=fuelEffect
-- Consommation par tour avant toute mesure (une seule règle pour le modèle, la radio et les overlays) : celle de SetupLab
-- (Beta 2.0.0, t.setupFpl, posée par l'ingénieur : setup de course, clé acceptée), sinon celle d'AC, sinon nil.
function M.baseFuel(t,F)
 return t.setupFpl or ((F.me.fuelPerLapAC or 0)>0 and F.me.fuelPerLapAC) or nil
end
-- stopLap (Plan.v1) désigne le tour d'appel. nextStopLap (pont v2) est un nombre de tours bouclés.
-- totalStops comprend les arrêts déjà faits, -1 signifie inconnu. Un appel ou un arrêt dû prime sur zéro.
function M.rivalStop(lc,pc,done)
 local current=done+1
 if pc and (pc.stopLap or -1)>=current then return pc.stopLap,false end
 if lc and lc.called then return current,false end
 local owed=pc and (pc.mandatoryOwed or 0)>0
 if pc then
  if (pc.mandatoryLap or -1)>=current and pc.mandatoryOwed~=0 then return pc.mandatoryLap,false end
  if not owed and (pc.totalStops or -1)>=0 and pc.totalStops<=(lc and lc.stops or 0) then return -1,true end
 end
 if lc and lc.planned then
  if lc.plannedStops==0 then return -1,not owed and (not pc or pc.totalStops==nil) end
  if (lc.nextStopLap or -1)>=0 then return math.max(current,lc.nextStopLap+1),false end
 end
 return -1,false
end
local function eligible(c,lc)
 return not (c.sc or c.retired or c.finished or lc and (lc.safety or lc.retired or lc.sanctionDq or lc.flagDq))
end
local function solve(t,ctx)
 local F=ctx.F; local cfg=ctx.cfg; local me=F.cars[F.player]; local d=ctx.link.d
 local p=pace(t,ctx)
 t.pace=p
 local car=t.car or NONE
 local carIn={tank=F.me.maxFuel>0 and F.me.maxFuel or car.tank,fuel=F.me.fuel,tyreChange=car.tyreChange,fuelRate=car.fuelRate,
  curves=car.curves,km0F=(F.me.tyres[1].vkm+F.me.tyres[2].vkm)*0.5,km0R=(F.me.tyres[3].vkm+F.me.tyres[4].vkm)*0.5,
  fuelPerLap=M.baseFuel(t,F),minPit=d and d.minPitTime or 0}
 if F.me.wheelsValid==false then carIn.km0F=t.data.lastKmF or 0; carIn.km0R=t.data.lastKmR or 0 end
 -- Perte de voie estimée sans mesure : longueur de voie inconnue -> réglage.
 local fpl=t.data.fuelPerLap or carIn.fuelPerLap
 local m=SD.model(t.data,carIn,cfg,p,fuelEffect(F,cfg,fpl))
 if cfg.fuel==false then m.fuelFloor=m.fuelMargin end
 -- Sans consommation (réglage d'AC, voiture sans carburant) : le carburant ne limite rien (jamais de plan sur la
 -- consommation par défaut) ; la masse ne change pas non plus (fuelEffect : 0, au modèle comme à l'ajustement).
 if not consumes(F,fpl) then
  m.fuelPerLap=1e-4; m.fuel=m.tank
  m.fuelMargin=0; m.fuelFloor=0; m.fuelRate=0
 end
 -- Composés (Beta 2.2.0, réglage compounds) : relais neufs sur chaque composé sec de la voiture (usure de sa courbe,
 -- rythme mesuré en course ou estimé par son adhérence), en course seulement ; sinon le seul composé monté (calcul
 -- d'avant). Piste humide : le monté seul.
 local fitted=F.me.compound
 m.cur=fitted; m.choices=nil
 if cfg.compounds~=false and F.isRace then
  local learned=nil
  local by=t.data.baseBy
  -- Écart mesuré borné comme l'estimation (Compounds.MAX_OFF du tour de base) : deux tours suffisent à le mesurer.
  local cap=m.base*Compounds.MAX_OFF
  if by and by[fitted] then for c,b in pairs(by) do if c~=fitted and c>=0 then learned=learned or {}; learned[c]=math.max(-cap,math.min(cap,b-by[fitted])) end end end
  m.choices=Compounds.choices(car,fitted,m.gripK,m.base,learned,d and d.wet)
 end
 -- État au début du tour en cours (le plan compte des tours entiers depuis là) : un recalcul en milieu de tour donne
 -- le même tour d'arrêt qu'au passage de la ligne. Carburant et usure sont lus maintenant (ramenés au début du tour) ;
 -- l'âge des pneus compte déjà les tours finis (src/stratdata.lua).
 local frac=me.pitlane and 0 or math.max(0,math.min(1,me.spline or 0))
 m.fuel=m.fuel+frac*m.fuelPerLap; m.km0F=math.max(0,m.km0F-frac*(m.kmF or 0)); m.km0R=math.max(0,m.km0R-frac*(m.kmR or 0))
 local done=me.laps
 local total=totalLaps(F,me,p,t.overLap,t.overLeader)
 local pc=Link.plan(ctx.link,F.player)
 local owed,open,close,hardOpen,hardClose=rules(d,done,total,p,F,behindLeader(F,me),frac,t.winStops,Link.owedBeforeWindow(ctx.link,d),pc)
 t.owed,t.windowOpen,t.windowClose=owed,hardOpen or open,hardClose or close
 local race={done=done,total=total,mandatory=owed,windowOpen=open,windowClose=close,committed=t.boxLap}
 -- Temps de relais maximal du profil d'AdvancedIA (audit du 14/12/2026 : le plan l'ignorait, relais trop long puis
 -- « temps de relais atteint » du spotter) : tours par relais neuf, et tours encore permis au relais en cours comptés
 -- depuis le début du tour.
 m.stintMax=nil; m.stintNow=nil
 if d and (d.maxStintMin or 0)>0 and p and p>0 then
  local lim=d.maxStintMin*60
  m.stintMax=math.max(1,math.floor(lim/p))
  local used=(d.playerStintFor or -1)>=0 and d.playerStintFor or 0
  m.stintNow=math.max(1,math.floor((lim-used)/p+frac))
 end
 -- Règle F1 du changement de composé (clé AdvancedIA.tyres, sinon ce que l'app a vu : src/tyrerule.lua) ; composé
 -- du préréglage posé par SetupLab (pitc) : imposé au prochain relais, l'ingénieur conseille seulement (accord du
 -- 12/11/2026, confirmé par le pilote le 16/11/2026).
 if m.choices then
  local tr=ctx.tyrerule
  race.rule=tr and tr.ruleNow or false
  -- AdvancedIA compte aussi un changement de composé avant l'ouverture sous VSC/FCY/SC.
  -- Cette exception ne vaut que pour la fin du tour en cours, tant que la neutralisation dure.
  if owed>0 and done+1<t.windowOpen and race.rule and F.started and d.neutral and not d.red and not d.pitsClosed
   and d.standing~='form' and d.standing~='roll' and cfg.neutralBox and cfg.boxCalls
   and (frac<M.BOX_NOW_TO or t.boxLap==done+1) and not me.pitlane then race.earlyLap=done+1 end
 end
 -- Un changement de leader peut décaler la fenêtre d'un tour. Si l'arrêt engagé ne la
 -- satisfait plus, le réévaluer librement, sinon il force un deuxième arrêt inutile.
 -- Le garder si le carburant l'exige encore ou si le changement de pneus compte sous VSC.
 local L=race.committed
 if L and t.plan and t.plan.mandatoryLap==L and owed>0 and L>done and L~=race.earlyLap then
  if L<t.windowOpen or L>t.windowClose then race.committed=nil
  else
   -- La marge de prudence du repli sans Plan.v1 ne révoque pas un ordre encore valable.
   race.windowOpen=math.min(open,L); race.windowClose=math.max(close,L)
  end
 end
 if m.choices then race.fixed=race.committed and t.boxTyre or M.fixedCompound(t,car) end
 -- Rivaux pour la ressortie : progression, rythme, arrêt prévu par AdvancedIA.
 local rivals={}
 local mine=Timing.car(ctx.timing,F.player)
 for i=0,F.count-1 do
  local c=F.cars[i]
  local tc=Timing.car(ctx.timing,i)
  if i~=F.player and c.valid and not c.retired and tc.progress then
   local lc=Link.car(ctx.link,i)
   local rp=Timing.pace(ctx.timing,i,3) or p or 100
   if rp and eligible(c,lc) then
    local stop=M.rivalStop(lc,Link.plan(ctx.link,i),c.laps)
    rivals[#rivals+1]={index=i,progress=tc.progress,pace=rp,stopLap=stop}
   end
  end
 end
 local meInfo={progress=mine.progress or done,pace=p or m.base,fresh=m.base+m.fuelK*m.fuel*0.5}
 -- Perte d'un arrêt à la fin du tour done+n1 hors plan (aucun relais suivant connu) : voie, pneus et carburant pour
 -- finir (au plus un plein). Dans le plan, la perte vient du calcul (ravitaillement du relais suivant seulement).
 local tankLaps=math.max(1,math.floor((m.tank-m.fuelMargin)/m.fuelPerLap))
 local function lossAt(n1)
  local left=math.max(0,m.fuel-n1*m.fuelPerLap)
  local want=math.min(m.tank,m.fuelPerLap*math.min(total-done-n1,tankLaps)+m.fuelMargin)
  return m.pitLane+S.stationary(m,want-left)
 end
 local traffic=nil
 if F.isRace and #rivals>0 then traffic=function(n1,loss) return S.rejoin(m,meInfo,rivals,done,n1,loss or lossAt(n1)) end end
 -- Préréglage de SetupLab (composé imposé) : plan libre d'abord. S'il monte déjà ce composé (ou ne s'arrête pas), c'est
 -- aussi le meilleur plan avec lui : un seul calcul. Sinon, plan avec le composé imposé, et conseil quand le plan libre
 -- fait gagner au moins ADVICE_GAIN s. Composé imposé qui ferait perdre l'arrêt obligatoire (règle F1 : pas de
 -- changement) : le plan libre est suivi, il dit lui-même quel composé monter.
 t.advice=nil
 local function solveRace(r)
  local plan=S.solve(m,r,traffic)
  if plan.mandatoryLost and (open~=t.windowOpen or close~=t.windowClose) then
   r.windowOpen,r.windowClose=t.windowOpen,t.windowClose
   plan=S.solve(m,r,traffic)
  end
  return plan
 end
 local plan
 if race.fixed~=nil then
  local free={}; for k,v in pairs(race) do free[k]=v end
  free.fixed=nil
  local alt=solveRace(free)
  if not alt.ok or (alt.stops==0 or alt.tyres[1]==race.fixed)
   and (not alt.immediate or alt.immediate.tyres[1]==race.fixed) then plan=alt
  else
   plan=solveRace(race)
   if not plan.ok or (plan.mandatoryLost and not alt.mandatoryLost) then plan=alt
   elseif not t.boxLap and plan.cost-alt.cost>=M.ADVICE_GAIN then t.advice={id=alt.tyres[1],gain=plan.cost-alt.cost} end
  end
 else plan=solveRace(race) end
 local loss=plan.optimal and plan.losses[plan.optimal-done] or lossAt(plan.optimal and plan.optimal-done or 1)
 t.plan=plan; t.model=m; t.loss=loss
 t.rejoin=plan.optimal and plan.detail and plan.detail[plan.optimal-done] or nil
 -- Duels avec les voisins au classement : toujours calculés (overlay Stratégie), annoncés selon le réglage.
 t.duel=nil
 if F.isRace and p then
  -- Jamais contre une voiture dans la voie des stands (elle fait son arrêt : « undercut » dit à sa ligne) ni abandonnée.
  local function rival(pos,ahead)
   for i=0,F.count-1 do
    local c=F.cars[i]
    if c.valid and c.position==pos and i~=F.player and not c.pitlane and not c.retired then
     local g=gapTo(ctx,i,ahead)
     if g then
      local age=rivalAge(t,ctx,i,p)
      local lc=Link.car(ctx.link,i)
      if not eligible(c,lc) then return nil end
      local stop,noStop=M.rivalStop(lc,Link.plan(ctx.link,i),c.laps)
      return {index=i,gap=g,age0=age,km0F=age*m.kmF,km0R=age*m.kmR,stop=stop,noStop=noStop}
     end
    end
   end
   return nil
  end
  local a=me.position>1 and rival(me.position-1,true) or nil
  local b=rival(me.position+1,false)
  local out=S.duels(m,done,{km0F=m.km0F,km0R=m.km0R,age0=m.age0},a,b,loss,nil,total-done)
  out.ahead=a; out.behind=b
  t.duel=out
 end
 local wasReady=t.ready
 t.ready=ready(t)
 if t.ready and not wasReady and ctx.journal then
  ctx.journal(string.format('plan prêt : %d tour(s) propre(s), %d tour(s) vus, %d arrêt(s), optimal T%s',#t.data.clean,#t.data.records,plan.stops or 0,tostring(plan.optimal or '-')))
 end
 t.status=plan.ok and (t.ready and t.data.base and 'measured' or 'estimated') or 'failed'
 return plan
end
M.solve=solve
M.rules=rules
-- Gain exigé pour conseiller un autre composé que celui du préréglage de SetupLab (s sur la course).
M.ADVICE_GAIN=3
-- Composé du préréglage de SetupLab (t.setupPitc : nom court, posé par l'ingénieur) parmi ceux de la voiture, ou nil.
function M.fixedCompound(t,car)
 local name=t.setupPitc
 if not name or not car or not car.compounds then return nil end
 for index=0,(car.compoundCount or 0)-1 do
  local c=car.compounds[index]
  if c and (c.short==name or Compounds.publishName(c.short)==name) then return index end
 end
 return nil
end
-- Composé d'indice id de la voiture du joueur, ou nil.
function M.compound(t,id)
 local car=t.car
 return id~=nil and car and car.compounds and car.compounds[id] or nil
end
-- Parties d'une annonce de composé : lead (« On monte »), le nom dit, et le nom court d'AC écrit.
function M.tyreParts(t,id,lead,parts)
 local c=M.compound(t,id)
 if not c then return parts end
 parts=parts or {}
 if lead then parts[#parts+1]=lead end
 parts[#parts+1]=Compounds.spoken(c.short,c.long)
 parts[#parts+1]={text='('..c.short..')'}
 return parts
end
-- Composé du prochain arrêt du plan, quand le plan en choisit un (plusieurs composés possibles).
-- « Box » engagé (t.boxLap) : composé figé au premier appel après l'engagement (celui dit avec « box au prochain
-- tour »), publié tel quel jusqu'à l'arrêt même si le plan recalculé en choisit un autre (relecture du 16/11/2026,
-- deuxième tour : radio « les durs », pitplan « M »).
function M.nextTyre(t)
 local plan=t.plan
 local tyre=nil
 if plan and plan.ok and plan.compounds and plan.tyres then tyre=plan.tyres[1] end
 if not t.boxLap then t.boxTyreLap=nil; return tyre end
 if t.boxTyreLap~=t.boxLap then t.boxTyreLap=t.boxLap; t.boxTyre=tyre end
 return t.boxTyre
end
local say=Say.as('engineer')
local BOX_KEYS={box=true,boxNeutral=true,window=true,tyrePlan=true,tyreAdvice=true,stayOut=true,noMore=true,duel=true}
local PLAN_KEYS={window=true,tyrePlan=true,tyreAdvice=true,noMore=true,duel=true}
local function cancel(ctx,keys)
 local v=ctx.voice or ctx.say and ctx.say.voice
 if v then Voice.cancel(v,keys) end
end
-- Suivre l'occurrence exacte. Une pause ou une éviction peut retirer un ordre avant le premier mot.
local function boxMessage(t,ctx,key,priority,parts,opts,nextLap)
 local accepted=say(ctx,key,priority,parts,opts)
 local v=ctx.voice or ctx.say and ctx.say.voice
 t.boxMessage=v and {key=key,priority=priority,parts=parts,opts=opts,lap=t.boxLap,nextLap=nextLap,
  item=accepted and Voice.find(v,key),at=ctx.real or 0} or nil
end
local function checkBoxMessage(t,ctx,lap,me)
 local m=t.boxMessage
 if not m then return end
 if m.lap~=t.boxLap or m.nextLap and lap>=m.lap then
  if m.item and not m.item.completed then cancel(ctx,{[m.key]=true}) end
  if m.nextLap and not (m.item and m.item.delivered) then t.boxSaid[m.lap..'n']=nil end
  t.boxMessage=nil
  return
 end
 if m.item and m.item.completed then t.boxMessage=nil; return end
 if m.item and (not m.item.dropped or m.item.delivered) then return end
 if not m.nextLap and me.spline>=M.BOX_NOW_TO then return end
 if m.item or (ctx.real or 0)-m.at>=1 then boxMessage(t,ctx,m.key,m.priority,m.parts,m.opts,m.nextLap) end
end
local function release(t,ctx)
 if t.boxLap then t.boxSaid[t.boxLap..'n']=nil; t.boxSaid[t.boxLap..'t']=nil end
 t.boxLap=false; t.boxTyreLap=nil; t.boxTyre=nil; t.neutralBox=false; t.boxMessage=nil
 t.stayOutSaid=false; t.neutralCostly=false
 cancel(ctx,BOX_KEYS)
end
local function blocked(d) return d and (d.pitsClosed or d.red or d.disqualified) or false end
-- Même choix à la radio, sur le bandeau, pour la consommation et pour les autres apps.
local function commitNow(t,ctx,lap)
 local plan=t.plan
 cancel(ctx,BOX_KEYS)
 if plan.immediate then
  plan=plan.immediate; t.plan=plan
  t.rejoin=plan.detail and plan.detail[1] or nil
  t.loss=plan.losses[1]
  t.advice=nil
 end
 t.boxLap=lap; t.boxSaid[lap..'n']=true; t.boxSaid[lap..'t']=true
 t.boxTyreLap=nil
 return M.nextTyre(t)
end
-- Voie des stands : le « box » engagé est fait et libéré ; arrêt tenu pour le plan publié (state=done), même si le
-- plan recalculé n'a plus d'arrêt (relecture du 16/11/2026, deuxième tour : state=none en plein arrêt).
function M.laneSeen(t,me)
 if not me.pitlane then t.entryLap=nil; return end
 t.entryLap=t.entryLap or me.laps+1
 if M.stopLap(t) then t.stopDone=t.entryLap end
 t.boxLap=false; t.boxTyreLap=nil; t.boxTyre=nil; t.neutralBox=false; t.boxMessage=nil
 t.stayOutSaid=false; t.neutralCostly=false
end
-- Le plan partagé est une vue mutable. Comparer les valeurs du joueur, jamais l'identité de la table
-- ni le numéro de série global qui change aussi à chaque mesure d'usure d'un rival.
local function changedInputs(t,ctx,d)
 local p=Link.plan(ctx.link,ctx.F.player)
 local a=t.inputs or {}
 local rule=ctx.tyrerule and ctx.tyrerule.ruleNow or false
 local due=d and d.pitDue or 0
 local wet=d and d.wet or false
 local waived=d and d.pitWaived or false
 local open=p and p.windowFromLap
 local close=p and p.windowToLap
 local owed=p and p.mandatoryOwed
 local state=d and d.pitState
 local closed=blocked(d)
 local fitted=ctx.F.me.compound
 local empty=ctx.F.me.fuel<=0
 local wheels=ctx.F.me.wheelsValid~=false
 local withdraw=t.inputs and (wet~=a.wet or waived~=a.waived or rule~=a.rule or due~=a.due
  or fitted~=a.fitted or state=='off' and a.state~='off' or owed==0 and a.owed and a.owed>0)
 local changed=withdraw or not t.inputs or a.open~=open or a.close~=close or a.owed~=owed
  or a.state~=state or a.closed~=closed or a.setup~=t.setupPitc or a.fpl~=t.setupFpl
  or a.empty~=empty or a.wheels~=wheels or a.fuelRate~=ctx.F.fuelRate or a.calls~=ctx.cfg.boxCalls
  or a.compounds~=ctx.cfg.compounds or a.fuel~=ctx.cfg.fuel or a.neutralBox~=ctx.cfg.neutralBox
  or a.count~=(d and d.mandatoryStops) or a.start~=(d and d.pitOpen) or a.finish~=(d and d.pitClose)
 a.rule,a.due,a.wet,a.waived,a.open,a.close,a.owed,a.state=rule,due,wet,waived,open,close,owed,state
 a.closed,a.setup,a.fpl,a.fitted,a.empty,a.wheels,a.fuelRate=closed,t.setupPitc,t.setupFpl,fitted,empty,wheels,ctx.F.fuelRate
 a.calls,a.compounds,a.fuel,a.neutralBox=ctx.cfg.boxCalls,ctx.cfg.compounds,ctx.cfg.fuel,ctx.cfg.neutralBox
 a.count,a.start,a.finish=d and d.mandatoryStops,d and d.pitOpen,d and d.pitClose
 t.inputs=a
 local earlyEnded=t.plan and t.plan.earlyLap and (not d or not d.neutral or not ctx.cfg.neutralBox)
 if withdraw or closed and not t.blocked or t.boxLap and not ctx.cfg.boxCalls or earlyEnded then
  release(t,ctx)
  t.announcedWindow=nil; t.announcedTyre=nil; t.tyreCand=nil
 end
 return changed
end
-- Chaque image. Renvoie vrai quand un nouveau calcul a été fait.
function M.step(t,ctx)
 local F=ctx.F; local cfg=ctx.cfg; local me=F.cars[F.player]; local d=ctx.link.d
 if not me or not me.valid then return false end
 -- Passages de la voiture figés à son entrée dans la voie (la traversée de la voie les remplace ensuite) : référence
 -- du tronçon en piste pour mesurer la perte de la voie.
 if not t.capture then
  t.capture=function(idx)
   local tc=ctx.timing.cars[idx]
   if not tc then return nil end
   local snap={}; for k,v in pairs(tc.cross) do snap[k]=v end
   return snap,ctx.timing.n
  end
 end
 local tyres=F.me.tyres
 -- Mesures de l'image dans une table gardée (aucune table neuve par image).
 local s=t.sample
 if not s then s={}; t.sample=s end
 s.now=ctx.now; s.laps=me.laps; s.lap0=F.lap0 or 0; s.lapTime=me.lastMs/1000; s.fuel=F.me.fuel
 s.wheelsValid=F.me.wheelsValid~=false
 s.kmF=(tyres[1].vkm+tyres[2].vkm)*0.5; s.kmR=(tyres[3].vkm+tyres[4].vkm)*0.5
 s.pit=me.pitlane; s.road=F.road; s.ambient=F.ambient; s.neutral=Link.neutralised(d); s.valid=F.me.lapValid; s.compound=F.me.compound
 -- Relecture du 21/12/2026 (REV-13) : train suivi depuis son départ (grille avant le départ, premier tour de course,
 -- sortie des stands) ; sinon relevé pris en route, le premier tour ne compte pas dans l'âge (src/stratdata.lua).
 s.joined=F.started~=false and not me.pitlane and not (F.isRace and me.laps<=(F.lap0 or 0))
 local curves=t.car and t.car.curves or NONE
 local lapDone=SD.update(t.data,s)
 -- Rythme de référence : il ne change qu'à la fin d'un tour du joueur (gardé pour M.total, sans plan).
 if t.paceLap~=me.laps then t.paceLap=me.laps; t.pace=pace(t,ctx) end
 -- Course au temps : tour du joueur où le temps s'est écoulé (totalLaps).
 if F.timed and F.timeLeft and F.timeLeft<=0 then t.overLap=t.overLap or me.laps; t.overLeader=t.overLeader or leaderOf(F,me).laps
 else t.overLap=nil; t.overLeader=nil end
 M.windowStops(t,d)
 local changed=changedInputs(t,ctx,d)
 local pitExit=t.wasPit and not me.pitlane
 if me.pitlane and not t.wasPit then cancel(ctx,BOX_KEYS) end
 if pitExit then t.exitAt=ctx.now end
 t.wasPit=me.pitlane
 M.laneSeen(t,me)
 -- Course finie pour le meneur (drapeau à damier, ou arrivée derrière la voiture de sécurité) : une voiture qui rentre
 -- alors est arrivée, ou retirée par le jeu avant la ligne (isRaceFinished encore faux) ; AdvancedIA 2.0.8 la garde à
 -- son stand et l'y ramène si le jeu la relâche. Jamais un arrêt de rival, ni sa sortie (relecture du 06/12/2026 avec
 -- la session AdvancedIA : « la voiture devant rentre aux stands » possible pendant le dernier tour du joueur).
 local raceOver=F.finishedSession or leaderOf(F,me).finished==true
 -- Une autre neutralisation peut survenir entre le tronçon de référence et la sortie des stands.
 -- Garder les intervalles récents. Au-delà de 64 épisodes, fusion prudente des deux plus anciens.
 if d and (d.neutral or d.red) then
  local h=t.slowHistory or {}
  if not t.slowOn or not t.slowFrom or ctx.now<t.slowFrom then
   if t.slowTo and ctx.now<t.slowTo then h={} end
   t.slowFrom=ctx.now
   h[#h+1]={ctx.now,ctx.now}
   if #h>64 then h[2][1]=h[1][1]; table.remove(h,1) end
  end
  h[#h][2]=ctx.now; t.slowHistory=h
  t.slowOn=true; t.slowTo=ctx.now
 else t.slowOn=false end
 for i=0,F.count-1 do
  local c=F.cars[i]
  if c.valid then
   local lcp=Link.car(ctx.link,i)
   local r=eligible(c,lcp) and SD.observePit(t.data,i,c.pitlane,c.kmh,ctx.now,c.spline,t.capture,t.slowFrom,t.slowTo,t.slowHistory)
   if r then t.lastPit[i]=c.laps end
   -- Voiture déjà dans la voie à la première image (rechargement, nouvelle séance) : elle n'y « rentre » pas.
   if t.rivalPit[i]==nil then t.rivalPit[i]=c.pitlane end
   -- Avant le départ (1.3.7 : AC replace les voitures pour la course, « la voiture devant rentre aux stands » dit sur
   -- la grille) : rien.
   -- Entrée dans la voie tenue RIVAL_LANE s (une coupe de l'entrée des stands met pitlane une image), et jamais pour
   -- une pénalité à purger (drive-through, stop-and-go d'AdvancedIA : relecture du 15/11/2026, « cover, box » pour
   -- un drive-through).
   if c.pitlane and not t.rivalPit[i] then t.rivalLaneAt[i]=ctx.now; t.rivalSaid[i]=false end
   -- Pénalité vue pendant ce passage : rien à dire, même quand elle s'efface avant la sortie de la voie.
   if c.pitlane and lcp and (lcp.pending or 0)~=0 then t.rivalSaid[i]=true end
   local held=c.pitlane and t.rivalLaneAt[i] and ctx.now-t.rivalLaneAt[i]>=M.RIVAL_LANE and not t.rivalSaid[i]
   -- Voiture de sécurité qui rentre (c.sc, sans place) : jamais un rival.
   if held and not raceOver and eligible(c,lcp) and not (lcp and (lcp.pending or 0)~=0) and i~=F.player and F.started then
    t.rivalSaid[i]=true
    -- Voiture directement devant qui rentre aux stands ; overcut favorable (1.3.0, réglage « Stratégie commentée ») :
    -- « on reste dehors, on fait l'overcut ». Voiture directement derrière qui rentre et peut passer devant par l'undercut :
    -- « il rentre, on couvre, box ce tour-ci » si l'arrêt ce tour-ci reste dans la fenêtre et coûte peu (M.cover).
    -- Jamais « on reste dehors » quand l'arrêt est pour ce tour-ci.
    if F.isRace and me.position>1 and c.position==me.position-1 and cfg.strategyOn and cfg.rivalPitVoice then
     local over=not changed and cfg.strategyTalk and t.duel and t.duel.overcut and t.duel.ahead and t.duel.ahead.index==i and M.duelTalk(t,ctx) and not stopping(t,me)
     say(ctx,'rivalPitted',3,over and {'rivalPitted','overcutStay'} or {'rivalPitted'},{ttl=8})
    elseif F.isRace and c.position==me.position+1 and cfg.strategyOn and cfg.strategyTalk and not changed and M.cover(t,ctx,i) then
     -- Couverture décidée : « box ce tour-ci » dit par M.cover.
    elseif F.isRace and c.position==me.position+1 and cfg.strategyOn and cfg.rivalPitVoice then
     -- Couverture refusée (ou stratégie non commentée) : annonce de la voiture qui rentre, comme sans la stratégie
     -- commentée (revue du 16/11/2026 : avec les réglages par défaut, rien n'était dit et la sortie jamais suivie).
     -- Voiture directement derrière qui rentre (Beta 2.1.1) ; à sa sortie : devant ou derrière le joueur, et l'écart.
     t.watchOut=t.watchOut or {}; t.watchOut[i]=true
     say(ctx,'rivalPitted',3,{'behindPitting'},{ttl=8})
    end
   end
   if t.watchOut and t.watchOut[i] and t.rivalPit[i] and not c.pitlane then
    t.watchOut[i]=nil
    local ahead=(tonumber(c.position) or 99)<(tonumber(me.position) or 0)
    local g=not raceOver and cfg.strategyOn and cfg.rivalPitVoice and eligible(c,lcp) and gapTo(ctx,i,ahead)
    if g and g>0 and g<60 then say(ctx,'rivalOut',3,{ahead and 'outAhead' or 'outBehind',{n=g,dec=1,unit='s'}},{ttl=10}) end
   end
   t.rivalPit[i]=c.pitlane
  end
 end
 if lapDone then SD.fit(t.data,curves,fuelEffect(F,cfg,t.data.fuelPerLap or M.baseFuel(t,F)),SD.gripPrior(t.pace),cfg.degPrior,F.me.compound,t.car and t.car.compounds) end
 local neutral=d and d.neutral or false
 -- Recalcul : au passage de la ligne, à la sortie des stands, sous neutralisation qui change, quand le compte des
 -- arrêts obligatoires dus change (décision d'AdvancedIA : arrêt validé, ou non compté faute de changement de composé,
 -- parfois après la sortie des stands), et toutes les 30 s.
 local need=lapDone or pitExit or changed or t.solvedLap~=me.laps or neutral~=t.neutral or ctx.now-t.solvedAt>30
 t.neutral=neutral
 if not cfg.strategyOn then
  -- Stratégie coupée en course : plus de plan ni de « box » engagé (le dernier plan restait la cible du carburant, du
  -- temps au tour et des tours restants) ; remise en marche : recalcul tout de suite.
  if t.plan or t.boxLap then
   release(t,ctx)
   t.plan=nil; t.ready=false; t.duel=nil; t.rejoin=nil; t.advice=nil; t.solvedLap=-1; t.status='learning'
  end
  return false
 end
 if need then
  local started=ctx.clock and ctx.clock() or 0
  local previous=t.plan
  local plan=solve(t,ctx)
  if t.boxLap and t.boxLap>me.laps and (not plan.ok or plan.optimal~=t.boxLap or t.boxTyre~=nil and t.boxTyre~=plan.tyres[1]) then
   release(t,ctx)
   t.announcedWindow=nil; t.announcedTyre=nil; t.tyreCand=nil
  end
  if previous and (previous.optimal~=plan.optimal or previous.mandatoryLost~=plan.mandatoryLost
   or previous.tyres and previous.tyres[1]~=plan.tyres[1]) then cancel(ctx,PLAN_KEYS) end
  t.costMs=ctx.clock and (ctx.clock()-started)*1000 or 0
  t.solvedLap=me.laps; t.solvedAt=ctx.now
  M.announce(t,ctx,lapDone)
 end
 M.boxCalls(t,ctx)
 return need
end
-- Arrêt ce tour-ci décidé par l'ingénieur (1.3.0, réglage « Stratégie commentée ») : possible si les appels « box » sont
-- dits, le plan prêt avec un arrêt prévu au plus MOVE tours plus tard, ce tour dans la fenêtre, la voie ouverte, pas
-- d'autre « box » engagé, le joueur assez tôt dans le tour (spline sous maxSpline) ; extra : coût toléré en plus du
-- meilleur plan (s). Engagé comme un « box » (t.boxLap, jamais « box ce tour » puis « box au prochain tour ») : le plan
-- publié pour AdvancedIA (pitplan) passe à ce tour.
M.MOVE=3
-- Gain d'arrêt sous neutralisation exigé après « on reste dehors » (s).
M.STAY_SWITCH=3
function M.stopNow(t,ctx,extra,maxSpline)
 local F=ctx.F; local cfg=ctx.cfg; local me=F.cars[F.player]; local plan=t.plan; local d=ctx.link.d
 if not (cfg.boxCalls and F.isRace and t.ready and plan and plan.ok and plan.optimal and plan.window and plan.costs and plan.costs[1] and plan.cost) then return false end
 -- Un rival peut entrer dans la voie sur l'image du passage de la ligne du joueur, avant le recalcul.
 if plan.done and plan.done~=me.laps then return false end
 if t.boxLap or me.pitlane or me.finished or me.spline>=maxSpline or blocked(d) or Link.neutralised(d) or M.saving(t) then return false end
 local lap=me.laps+1
 if lap<plan.window[1] or lap>plan.window[2] or plan.optimal-lap>M.MOVE or plan.optimal<lap then return false end
 if plan.costs[1]-plan.cost>extra then return false end
 commitNow(t,ctx,lap)
 return true
end
-- Couverture : la voiture derrière rentre et menace l'undercut ; arrêt ce tour-ci au coût du plan (tolérance).
function M.cover(t,ctx,index)
 if not (t.duel and t.duel.threat) then return false end
 if index and (not t.duel.behind or t.duel.behind.index~=index) then return false end
 if not M.stopNow(t,ctx,ctx.cfg.tolerance,0.6) then return false end
 local parts=M.tyreParts(t,M.nextTyre(t),'fitTyres',{'coverStop','boxThisLap'})
 boxMessage(t,ctx,'box',2,parts,{ttl=12})
 if ctx.journal then ctx.journal('stratégie : couverture de l\'undercut, box ce tour') end
 return true
end
-- Undercut, overcut et menace dits (1.3.1, revue de la 1.3.0) : jamais dans la voie des stands, sous neutralisation
-- (l'arrêt y est jugé à part), un « box » engagé ou un arrêt sous neutralisation dit, sans arrêt prévu, ni avec l'arrêt
-- prévu plus de DUEL_LAPS tours plus tard (le duel du modèle ne vaut que près de l'arrêt).
M.DUEL_LAPS=4
-- Arrêt prévu assez proche pour juger un duel.
local function duelRange(t,me)
 local plan=t.plan
 return plan~=nil and plan.ok and (not plan.done or plan.done==me.laps)
  and plan.optimal~=nil and plan.optimal>me.laps and plan.optimal-(me.laps+1)<=M.DUEL_LAPS
end
function M.duelTalk(t,ctx)
 local F=ctx.F; local me=F.cars[F.player]; local d=ctx.link.d
 if not t.ready or not me or me.pitlane or me.finished or blocked(d) or Link.neutralised(d) or M.saving(t) or t.boxLap or t.neutralBox then return false end
 return duelRange(t,me)
end
-- Fenêtre : pas dans les 10 s qui suivent la sortie des stands (AdvancedIA décide parfois de l'arrêt après la sortie :
-- fenêtre fantôme, puis « plus d'arrêt ») ; redite au plus toutes les WINDOW_AGAIN s, sauf si l'arrêt avance.
M.EXIT_HOLD=10
M.WINDOW_AGAIN=90
-- Annonces de la stratégie : fenêtre (à son premier calcul fiable et quand elle bouge de 2 tours), undercut / overcut.
function M.announce(t,ctx,lapDone)
 local plan=t.plan; local cfg=ctx.cfg
 -- Plan pas encore prêt (premiers tours, voir ready) : rien d'annoncé, ni fenêtre ni duel.
 if not plan or not plan.ok or not ctx.F.isRace or not t.ready or blocked(ctx.link and ctx.link.d) then return end
 -- Entre un « box » et l'arrêt, et dans la voie des stands : pas de fenêtre réannoncée (elle contredirait le box).
 local me=ctx.F.cars[ctx.F.player]
 local now=ctx.now or 0
 local exitAt=t.exitAt or -1e9; local windowAt=t.windowAt or -1e9
 local justOut=now-exitAt<M.EXIT_HOLD and now>=exitAt
 local quietWindow=t.boxLap or (me and me.pitlane) or justOut
 -- Composé du prochain arrêt différent du dernier dit : candidat retenu au tour où il paraît, sûr quand il tient
 -- encore au calcul d'un tour suivant (sans autre composé entre-temps).
 local nt=M.nextTyre(t)
 local laps=me and me.laps or 0
 if nt==nil or nt==t.announcedTyre then t.tyreCand=nil
 elseif not t.tyreCand or t.tyreCand[1]~=nt then t.tyreCand={nt,laps} end
 local tyreSure=t.tyreCand~=nil and laps>t.tyreCand[2]
 -- Fenêtre et tour optimal : appels d'arrêt du plan (réglage « Box » et fenêtre) ; coupés, les rappels d'AdvancedIA
 -- restent dits par le spotter (une seule référence des stands, voir plannedLap dans src/spotter.lua).
 if cfg.boxCalls and plan.window and not quietWindow then
  local w=plan.window; local a=t.announcedWindow
  local said=a and (a[3] or 0)
  -- Le début de la fenêtre avance avec la course une fois dedans : seuls le tour optimal et la fermeture comptent.
  -- Redite quand le tour annoncé n'est plus un bon tour (sorti de la fenêtre), ou quand l'arrêt ou la fermeture
  -- avancent de 2 tours : un optimum qui oscille dans une fenêtre plate (trafic à la ressortie) n'est pas redit à
  -- chaque tour, et un arrêt qui recule est redit une fois le tour annoncé passé.
  local moved=not a or said<w[1] or said>w[2] or plan.optimal<=said-2 or w[2]<=a[2]-2
  local earlier=a and plan.optimal<said
  if moved and (not a or earlier or now-windowAt>=M.WINDOW_AGAIN or now<windowAt) then
   t.announcedWindow={w[1],w[2],plan.optimal}; t.windowAt=now
   -- Fenêtre d'un seul tour : le tour d'arrêt seul (jamais « du tour 18 au tour 18 »).
   local parts=w[1]==w[2] and {'optimalLap',{n=plan.optimal}} or {'pitWindow',{n=w[1]},'toLap',{n=w[2]},'optimalLap',{n=plan.optimal}}
   -- Composé du prochain arrêt (Beta 2.2.0), quand le plan en choisit un ; le composé dit (aucun : nil) est la
   -- référence du « on monte » suivant, et compte comme une annonce de composé (tyreAt).
   local tyre=M.nextTyre(t)
   if tyre~=nil then M.tyreParts(t,tyre,'fitTyres',parts); t.tyreAt=now end
   t.announcedTyre=tyre; t.tyreCand=nil
   say(ctx,'window',4,parts,{ttl=20})
  elseif t.announcedWindow and tyreSure and (now-(t.tyreAt or -1e9)>=M.WINDOW_AGAIN or now<(t.tyreAt or 0)) then
   -- Composé du prochain arrêt changé sans que la fenêtre bouge : dit seul quand le nouveau composé tient sur deux tours
   -- (calculs de deux tours différents), au plus toutes les WINDOW_AGAIN s (revue du 16/11/2026 : un plan qui hésite
   -- entre deux composés proches le redisait à chaque tour, et juste après la fenêtre).
   t.announcedTyre=M.nextTyre(t); t.tyreAt=now; t.tyreCand=nil
   local parts=M.tyreParts(t,t.announcedTyre,'fitTyres')
   if parts then say(ctx,'tyrePlan',4,parts,{ttl=20}) end
  end
 end
 -- Conseil sur le préréglage de SetupLab (stratégie commentée) : un autre composé ferait gagner du temps ; dit une
 -- fois par relais et par composé conseillé, jamais entre un « box » et l'arrêt.
 local adv=t.advice
 if adv and cfg.strategyTalk and cfg.boxCalls and not quietWindow and me then
  local key=(me.laps-(t.data.tyreAge or 0))..':'..adv.id
  if t.adviceSaid~=key then
   t.adviceSaid=key
   local parts=M.tyreParts(t,adv.id,'betterWith')
   if parts then
    parts[#parts+1]='weGain'; parts[#parts+1]={n=adv.gain,unit='s'}
    say(ctx,'tyreAdvice',4,parts,{ttl=20,tone='calm'})
   end
   if ctx.journal then ctx.journal(string.format('stratégie : préréglage de SetupLab conservé, %s ferait gagner %.1f s',tostring((M.compound(t,adv.id) or {}).short),adv.gain)) end
  end
 end
 if lapDone and t.duel and cfg.duels and M.duelTalk(t,ctx) then
  local du=t.duel
  -- Stratégie commentée (1.3.0) : l'undercut est décidé quand l'arrêt ce tour-ci coûte moins que ce qu'il fait gagner
  -- (« on tente l'undercut, box ce tour-ci », gain écrit) ; sinon dit comme une possibilité, comme avant.
  if du.undercut and not t.wasUndercut then
   -- Marge à la ressortie (joueur devant du rival après les deux arrêts), écrite ; gain sur la situation actuelle
   -- (undercutGain) pour juger le coût toléré de l'arrêt avancé.
   local margin=du.undercutGap or 0
   if cfg.strategyTalk and M.stopNow(t,ctx,math.max(0,du.undercutGain or 0)+cfg.tolerance*0.5,0.3) then
    local parts=M.tyreParts(t,M.nextTyre(t),'fitTyres',{'undercutGo','boxThisLap'})
    parts[#parts+1]={text=Say.note(ctx.say,'undercutMargin',U.fixed(margin,1,Say.mark(ctx.say)))}
    boxMessage(t,ctx,'box',2,parts,{ttl=15,tone='motivating'})
    if ctx.journal then ctx.journal(string.format('stratégie : undercut décidé, box T%d (devant de %.1f s après les arrêts, gain %.1f s)',t.boxLap,margin,du.undercutGain or 0)) end
   else say(ctx,'duel',3,{'undercut'},{ttl=15}) end
  end
  -- Arrêt prévu pour ce tour-ci (box engagé ou tour optimal) : ni overcut ni menace (voir stopping) ; gardés non dits,
  -- ils restent à dire s'ils valent encore une fois l'arrêt reporté.
  local now1=stopping(t,me)
  local over=du.overcut and not now1; local threat=du.threat and not now1
  if over and not t.wasOvercut then say(ctx,'duel',3,{cfg.strategyTalk and 'overcutStay' or 'overcut'},{ttl=15}) end
  if threat and not t.wasThreat then
   say(ctx,'duel',3,cfg.strategyTalk and {'coverThreat'} or {'push',{text=Say.note(ctx.say,'coverUndercut')}},{ttl=15,tone='urgent'})
  end
  t.wasUndercut=du.undercut; t.wasOvercut=over; t.wasThreat=threat
 elseif lapDone and me and not duelRange(t,me) then
  -- Loin de l'arrêt : duels oubliés (ceux d'un relais précédent masquaient un nouvel undercut à l'arrêt suivant).
  t.wasUndercut=false; t.wasOvercut=false; t.wasThreat=false
 end
 -- Plus d'arrêt à faire alors qu'un arrêt était prévu (1.3.0) : dit une fois par course.
 if plan.optimal then t.hadStop=true
 -- Jamais quand l'arrêt obligatoire reste dû sans pouvoir être fait (plan.mandatoryLost : AdvancedIA le rappelle encore).
 elseif t.hadStop and not t.noMoreSaid and cfg.strategyTalk and cfg.boxCalls and not (me and me.pitlane) and not t.boxLap and not justOut and not plan.mandatoryLost then
  t.noMoreSaid=true; say(ctx,'noMore',4,{'noMoreStops'},{ttl=20})
 end
end
-- « Box au prochain tour » pendant l'avant-dernier tour, « Box ce tour-ci » au début du tour d'arrêt ; sous
-- neutralisation, si s'arrêter maintenant coûte moins que le plan. Plan prêt seulement (voir ready).
function M.boxCalls(t,ctx)
 local F=ctx.F; local cfg=ctx.cfg; local me=F.cars[F.player]; local plan=t.plan
 local lap=me.laps+1
 local d=ctx.link.d
 if not (d and d.neutral) then
  if t.neutralBox then
   cancel(ctx,{boxNeutral=true})
   local m=t.boxMessage
   if t.boxLap and m and not (m.item and m.item.delivered) then t.boxSaid[t.boxLap..'t']=nil end
   t.boxMessage=nil
  end
  if t.stayOutSaid then cancel(ctx,{stayOut=true}) end
  t.neutralBox=false; t.stayOutSaid=false; t.neutralCostly=false
 end
 if blocked(d) or me.finished then
  if not t.blocked or t.boxLap then release(t,ctx) end
  t.blocked=true
  return
 end
 t.blocked=false
 -- Engagement : un « box » dit pour le tour L ne change plus (le plan peut bouger d'un tour d'un calcul à l'autre) tant
 -- que l'arrêt n'est pas fait (voie des stands) ou que le tour L n'est pas passé : jamais « box ce tour » puis « box au
 -- prochain tour » (constaté en course le 05/11/2026). Libéré avant tout retour (tour passé, appels coupés) : un plan
 -- sans arrêt le gardait jusqu'à l'arrivée (carburant muet, plan publié sur un tour passé).
 -- Tour du « box ce tour-ci » passé sans entrer dans la voie : dit une fois (Beta 2.1.1), puis le plan se refait.
 if t.boxLap and lap>t.boxLap and cfg.boxCalls and t.boxSaid[t.boxLap..'t'] and not t.stopDone and F.isRace
  and (not t.boxMessage or t.boxMessage.item and (t.boxMessage.item.delivered or not t.boxMessage.item.dropped)) then
  say(ctx,'missedBox',3,{'missedBox'},{ttl=10})
 end
 if t.boxLap and (lap>t.boxLap or not cfg.boxCalls) then release(t,ctx) end
 -- Un « box » engagé est tenu même quand un recalcul ne prévoit plus d'arrêt (revue du 16/11/2026 : « box au prochain
 -- tour » dit, puis ni « box ce tour-ci » ni rien alors que le plan publié restait boxnow) : seul le plan sans arrêt
 -- ni « box » engagé ne dit rien.
 if not cfg.boxCalls or not F.isRace or not t.ready or not plan or not plan.ok or me.pitlane then return end
 checkBoxMessage(t,ctx,lap,me)
 local L=M.stopLap(t)
 if not L or L<lap then return end
 -- Neutralisation : s'arrêter ce tour-ci (n1 = 1) coûte-t-il moins que le meilleur plan ?
 -- Seul l'arrêt fait maintenant profite de la neutralisation (perte de voie réduite) ; le reste du plan, non.
 -- Jugé avant les appels du plan (revue du 16/11/2026) : « box au prochain tour » dit dans la même image passait après
 -- le « box ce tour-ci » de la neutralisation (dernière consigne fausse).
 local cheap=t.model and t.model.pitLane*(1-cfg.neutralFactor) or 0
 -- Après « on reste dehors », un arrêt sous la même neutralisation demande un gain net (STAY_SWITCH s) : jamais « on
 -- reste dehors » puis « box » pour un écart de calcul.
 -- Audit du 14/12/2026 : arrêt de ce tour jugé (plan, tour et place sur le tour le permettent) ; s'il coûte trop,
 -- t.neutralCostly : « on reste dehors » n'est dit qu'après ce jugement (neutralisation venue tard dans le tour : jamais
 -- « on reste dehors » puis « box » au tour suivant).
 local judged=d and d.neutral and cfg.neutralBox and plan.optimal and plan.costs and plan.costs[1] and plan.cost
  and (L~=lap or plan.earlyLap==lap and not t.boxSaid[lap..'t']) and not t.neutralBox and me.spline<M.BOX_NOW_TO
 if judged and plan.costs[1]-cheap-plan.cost>cfg.tolerance then t.neutralCostly=true end
 if judged and plan.costs[1]-cheap-plan.cost<=cfg.tolerance
  and (not t.stayOutSaid or plan.cost-(plan.costs[1]-cheap)>=M.STAY_SWITCH) then
  -- Engagé comme tout « box » (1.3.1) : jamais « box au prochain tour » ensuite dans le même tour, et le plan publié
  -- pour AdvancedIA passe à ce tour. Un « box au prochain tour » encore en file (dit à une image précédente) est
  -- retiré : il contredirait ce « box ».
  local tyre=commitNow(t,ctx,lap)
  t.neutralBox=true
  -- Stratégie commentée (1.3.0) : pourquoi, et ce que l'arrêt fait gagner sur le plan.
  local gain=plan.cost-(plan.costs[1]-cheap)
  local parts=cfg.strategyTalk and {'scBoxGain','boxThisLap'} or {'boxThisLap',{text=Say.note(ctx.say,'neutralised')}}
  if tyre~=nil then M.tyreParts(t,tyre,'fitTyres',parts) end
  if cfg.strategyTalk and gain>=1 then parts[#parts+1]='weGain'; parts[#parts+1]={n=gain,unit='s'} end
  boxMessage(t,ctx,'boxNeutral',1,parts,{ttl=15,tone=cfg.strategyTalk and 'motivating' or nil,fresh=true})
  L=lap
 end
 if lap==L-1 and me.spline>M.BOX_NEXT_AT and not t.boxSaid[L..'n'] then
  cancel(ctx,PLAN_KEYS)
  t.boxSaid[L..'n']=true; t.boxLap=L
  -- Composé à monter (Beta 2.2.0), quand le plan en choisit un.
  local tyre=M.nextTyre(t)
  boxMessage(t,ctx,'box',2,tyre~=nil and M.tyreParts(t,tyre,'fitTyres',{'boxNextLap'}) or {'boxNextLap'},{ttl=20},true)
 end
 if lap==L and me.spline>M.BOX_NOW_FROM and me.spline<M.BOX_NOW_TO and not t.boxSaid[L..'t'] then
  cancel(ctx,BOX_KEYS)
  t.boxSaid[L..'t']=true; t.boxLap=L
  local tyre=M.nextTyre(t)
  local parts={'boxThisLap'}
  if tyre~=nil and not t.boxSaid[L..'n'] then M.tyreParts(t,tyre,'fitTyres',parts) end
  boxMessage(t,ctx,'box',1,parts,{ttl=20,fresh=true})
 end
 -- Neutralisation qui ne vaut pas un arrêt (1.3.0) : dit une fois, après 5 s de neutralisation, quand un arrêt reste
 -- prévu plus tard (le pilote se pose la question) et que la voie est ouverte.
 if d and d.neutral and cfg.neutralBox and cfg.strategyTalk and not t.neutralBox and not t.stayOutSaid and t.neutralCostly and (d.neutralFor or 0)>5 and L-lap>=2 then
  t.stayOutSaid=true; say(ctx,'stayOut',3,{'stayOutNeutral'},{ttl=12,tone='calm'})
 end
end
-- Plan d'arrêt publié pour AdvancedIA (contrat v1 avec sa session, 10/11/2026 ; son overlay d'arrêt suit ce plan) :
-- ac.store('SpotterEngineer.pitplan','v=1;lap=<N>;compound=-;state=planned|boxnow|done|none;window=<a>-<b>;boxcalls=0|1;
-- stamp=<s>'), 160 octets au plus.
-- lap : tour en cours au moment d'entrer (me.laps+1), celui du « box » (figé dès « box au prochain tour »). compound :
-- nom court d'AC du composé du prochain arrêt (Beta 2.2.0) quand le plan en choisit un (planned, boxnow), sinon « - ». state : planned (plan prêt, jamais sur les estimations des
-- premiers tours), boxnow (tour d'arrêt à partir de 10 % du tour, comme « box ce tour-ci », ou dès l'arrêt dit sous
-- neutralisation pour ce tour ; jamais pour un tour à venir, même sous la neutralisation qui dure), done (joueur dans
-- la voie des stands pendant un plan, puis jusqu'au plan d'un arrêt suivant : un recalcul fait dans la voie, ligne
-- passée avant le ravitaillement, ne l'efface pas), none (pas de plan prêt, hors course, app ou ingénieur coupés).
-- stamp : temps de simulation en secondes entières (le texte change chaque seconde : AdvancedIA tient le plan pour figé
-- s'il n'avance plus pendant 6 s, et repart de zéro s'il recule). Texte refait seulement quand une valeur change.
M.pitplanKey='SpotterEngineer.pitplan'
-- Ancien nom de l'app (SpotterEnginer, jusqu'à Beta 2.0.0) : même texte publié aussi sous l'ancienne clé, pour les
-- versions d'AdvancedIA, SuperHUD et SetupLab qui ne lisent que celle-là (renommage du 15/11/2026).
M.pitplanKeyOld='SpotterEnginer.pitplan'
function M.pitplan(t,ctx,on)
 local F=ctx.F; local plan=t.plan; local me=F.cars and F.cars[F.player]
 local stamp=math.max(0,math.floor(tonumber(F.clock) or 0))
 local box=ctx.cfg.boxCalls and 1 or 0
 local state,lap,a,b='none',0,0,0
 local compound='-'
 -- Course finie : plus de plan publié (relecture du 15/11/2026 : « planned » restait après le damier).
 if on and not t.suspended and F.isRace and me and me.valid and not me.finished and t.ready and plan and plan.ok then
  local cur=me.laps+1
  local L=M.stopLap(t)
  -- Arrêt fait : voie des stands empruntée pendant un plan ; tenu jusqu'à ce qu'un arrêt suivant soit prévu.
  if me.pitlane and (L or t.stopDone) then t.stopDone=t.entryLap or cur end
  if t.stopDone and (me.pitlane or not L or L<=t.stopDone) then state='done'; lap=t.stopDone
  elseif L and L>=cur and not blocked(ctx.link and ctx.link.d) then
   t.stopDone=false
   lap=L; state=cur==L and (me.spline>M.BOX_NOW_FROM or t.neutralBox) and 'boxnow' or 'planned'
   -- Composé du prochain arrêt (Beta 2.2.0, accepté par AdvancedIA et SuperHUD le 16/11/2026) : nom court d'AC.
   local c=M.compound(t,M.nextTyre(t))
   if c then compound=Compounds.publishName(c.short) end
  end
  if plan.window and state~='none' then
   a,b=plan.window[1] or 0,plan.window[2] or 0
   if state~='done' and (lap<a or lap>b) then a,b=lap,lap end
  end
 end
 local c=t.published
 if not c then c={}; t.published=c end
 if c.lap~=lap or c.state~=state or c.a~=a or c.b~=b or c.box~=box or c.stamp~=stamp or c.compound~=compound then
  c.lap,c.state,c.a,c.b,c.box,c.stamp,c.compound=lap,state,a,b,box,stamp,compound
  c.text=string.format('v=1;lap=%d;compound=%s;state=%s;window=%d-%d;boxcalls=%d;stamp=%d',lap,compound,state,a,b,box,stamp)
 end
 return c.text
end
-- Duel de stratégie publié pour AdvancedIA (1.3.4, contrat v1 avec sa session, 11/11/2026 ; lu pour son affichage et
-- son journal seulement, jamais pour ses IA) : ac.store('SpotterEngineer.strategy','v=1;mode=undercut|overcut|cover|none;
-- rival=<indice d'AC|-1>;gain=<s, une décimale|-1.0>;lap=<tour d'arrêt|0>;stamp=<s>'), 160 octets au plus.
-- mode : undercut (on rentre avant la voiture de devant ; gain = ce que l'arrêt avancé fait gagner sur elle), cover (la
-- voiture de derrière menace d'un undercut), overcut (on reste dehors face à la voiture de devant), none (pas de duel,
-- plan pas prêt, arrêt trop loin, voie des stands, neutralisation, hors course, réglages coupés). rival : la voiture
-- du duel. lap : tour d'arrêt du plan (celui du « box » engagé). stamp : comme pitplan (périmé après 6 s sans avancer).
M.strategyKey='SpotterEngineer.strategy'
M.strategyKeyOld='SpotterEnginer.strategy'
function M.strategy(t,ctx,on)
 local F=ctx.F; local me=F.cars and F.cars[F.player]; local du=t.duel
 local stamp=math.max(0,math.floor(tonumber(F.clock) or 0))
 local mode,rival,gain,lap='none',-1,-1,0
 if on and ctx.cfg.duels and F.isRace and me and me.valid and not me.pitlane and not me.finished and t.ready and du
  and not blocked(ctx.link.d) and not M.saving(t) and not Link.neutralised(ctx.link.d) and duelRange(t,me) then
  -- Arrêt pour ce tour-ci : ni overcut ni couverture publiés (comme à la radio, voir stopping).
  local now1=stopping(t,me)
  if du.undercut and du.ahead then mode='undercut'; rival=du.ahead.index; gain=math.max(0,tonumber(du.undercutGain) or 0)
  elseif du.threat and du.behind and not now1 then mode='cover'; rival=du.behind.index
  elseif du.overcut and du.ahead and not now1 then mode='overcut'; rival=du.ahead.index end
  if mode~='none' then lap=M.stopLap(t) or 0 end
 end
 -- Gain publié au dixième : le texte ne change pas pour un écart de calcul.
 if gain>=0 then gain=math.floor(gain*10+0.5)/10 end
 local c=t.duelPublished
 if not c then c={}; t.duelPublished=c end
 if c.mode~=mode or c.rival~=rival or c.gain~=gain or c.lap~=lap or c.stamp~=stamp then
  c.mode,c.rival,c.gain,c.lap,c.stamp=mode,rival,gain,lap,stamp
  c.text=string.format('v=1;mode=%s;rival=%d;gain=%.1f;lap=%d;stamp=%d',mode,rival,gain,lap,stamp)
 end
 return c.text
end
return M
