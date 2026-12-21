-- Position du joueur à la radio : voisins au classement, tours restants, dépassements, conseil du dernier tour, seuils
-- d'écart et de rythme des consignes. Module pur, partagé par l'ingénieur (« Tu es P5 » quand la place change, avec la
-- consigne de la ligne), le spotter (« Dernier tour ! Tu es P7 » et le conseil, en une seule transmission ; écarts) et
-- les overlays (voitures devant et derrière).
local Timing=require('src/timing')
local Link=require('src/link')
local M={}
-- Voiture de sécurité d'AdvancedIA (pont : safety) : AC la classe comme une voiture du plateau, parfois devant le
-- joueur (« Arrivée P23 sur 22 », course du 3 décembre 2026). Places refaites sans elle à chaque image, juste après la
-- lecture du pont, avec la même règle qu'AdvancedIA 2.0.7 (placeOf) : elle n'a plus de place (0, inconnue) et c.sc la
-- marque ; chaque voiture classée derrière elle remonte d'une place. Sans pont : places d'AC telles quelles. Les places
-- publiées par AdvancedIA (finalPosition, gridPosition, correctedPosition) ne sont jamais retouchées ici.
local scPos={}
function M.withoutSafetyCar(F,link)
 local n=0
 for i=0,F.count-1 do
  local c=F.cars[i]
  local lc=c.valid and Link.car(link,i) or nil
  c.sc=(lc and lc.safety) and true or false
  c.outOfRace=lc and (lc.retired or lc.flagDq or lc.sanctionDq) or false
  if c.sc then n=n+1; scPos[n]=tonumber(c.position) or 0; c.position=0 end
 end
 if n==0 then return end
 for i=0,F.count-1 do
  local c=F.cars[i]
  local p=tonumber(c.position) or 0
  if c.valid and p>0 then
   local k=0
   for j=1,n do if scPos[j]>0 and scPos[j]<p then k=k+1 end end
   c.position=p-k
  end
 end
end
-- Départ d'AdvancedIA (tour de formation, grille, feux, extinction, appel du départ lancé) : AC compte le tour de
-- formation (son lapCount passe à 1 sur la ligne franchie juste après les feux ou le vert ; un départ avorté en ajoute
-- un). Tours de course faits par une voiture = laps - F.lap0. F.lap0 : passages de ligne du leader pendant le départ ou
-- moins de START_LINE s après sa dernière image ; figé au premier passage fait plus tard (vraie course). Comptage brut
-- d'AC gardé partout ailleurs (tours restants, numéros de tour, pitplan : ceux d'AdvancedIA et de son bandeau).
-- Seuils « pas au premier tour » seulement (essai du 17/11/2026 : écarts dits au départ, « voiture qui arrive »
-- pendant le premier vrai tour).
M.START_PHASE={form=true,roll=true,grid=true,lights=true,go=true}
M.START_LINE=15
function M.startNew() return {at=nil,lead=nil,base=0,done=false} end
function M.startStep(st,F,d,now)
 if not F.isRace then F.lap0=0; return end
 if not st.done then
  if d and M.START_PHASE[d.standing] then st.at=now end
  local lead=0
  for i=0,F.count-1 do local c=F.cars[i]; if c.valid and not c.sc and (c.laps or 0)>lead then lead=c.laps end end
  if st.lead and lead>st.lead then
   if st.at and now-st.at<M.START_LINE and now>=st.at then st.base=st.base+(lead-st.lead) else st.done=true end
  end
  if not st.lead or lead>st.lead then st.lead=lead end
 end
 F.lap0=st.base
end
-- Tours de course faits par la voiture c (tours d'AC moins ceux du départ).
function M.raceLaps(F,c) return (tonumber(c.laps) or 0)-(F.lap0 or 0) end
-- Seuils des consignes (s). Écarts : attaque (voiture devant à portée), chasse (rattrapable si plus rapide), défense
-- (voiture derrière qui revient), garder la position (personne autour), pneus (personne ne menace derrière) ; dernier
-- tour : défends, donne tout. Rythme (s/tour, médiane des 3 derniers tours propres) : chasse, comparaison, défense,
-- rattrapable avant l'arrivée.
M.GAP={attack=1.0,chase=2.5,compare=6,defend=1.5,hold=4,tyres=2,lastDefend=0.8,lastReach=1.2}
M.PACE={chase=0.15,compare=0.1,defend=0.1,reach=0.05,laps=3}
-- Voiture classée à cette place (indice), ou nil ; place inconnue (0) : nil.
function M.byPosition(F,pos)
 if not pos or pos<=0 then return nil end
 for i=0,F.count-1 do local c=F.cars[i]; if c.valid and c.position==pos then return i end end
 return nil
end
-- Voitures devant et derrière au classement d'AC (indices), ou nil ; place du joueur inconnue : aucune. Un seul
-- parcours des voitures (appelé plusieurs fois par seconde).
function M.neighbours(F,me)
 local pos=tonumber(me.position) or 0
 if pos<=0 then return nil,nil end
 local ahead,behind=nil,nil
 for i=0,F.count-1 do
  local c=F.cars[i]
  if c.valid and not c.sc and not c.retired and not c.outOfRace then
   if c.position==pos+1 then behind=behind or i elseif pos>1 and c.position==pos-1 then ahead=ahead or i end
  end
 end
 return ahead,behind
end
-- Tours restants au joueur (plan de l'ingénieur, qui compte les tours de retard et les courses au temps ; sinon
-- nombre de tours de la séance), ou nil (inconnu). t : stratège de l'ingénieur (facultatif) ; sans plan (stratégie
-- coupée, plan pas encore calculé), ses tours de la course (Strategist.total : tours de retard, course au temps), comme
-- pour le carburant de l'ingénieur, plutôt que le nombre de tours de la séance.
function M.lapsLeft(F,me,plan,t)
 local total=plan and plan.total
 if not total and t then total=require('src/strategist').total(t,F,me) end
 total=total or F.laps
 if not total or total<=0 then return nil end
 return math.max(0,total-me.laps)
end
-- Course finie pour le joueur (damier d'AdvancedIA).
function M.finished(d)
 return d and (d.finished or d.panelDecided=='checkered' or d.panelDecided=='finish') or false
end
-- Dernier tour du joueur : panneau d'AdvancedIA (white : un tour restant), ou tours restants du plan (l'annonce à la
-- ligne précède parfois le panneau d'une image).
function M.lastLap(F,me,d,plan,t)
 if d and d.panelDecided=='white' then return true end
 local left=M.lapsLeft(F,me,plan,t)
 return left~=nil and left<=1
end
-- Voitures classées devant le joueur (ensemble d'indices, table réutilisée), pour juger un dépassement à la ligne
-- suivante.
function M.aheadOf(F,me,into)
 for k in pairs(into) do into[k]=nil end
 local pos=tonumber(me.position) or 0
 for i=0,F.count-1 do local c=F.cars[i]; if c.valid and i~=F.player and pos>0 and c.position>0 and c.position<pos then into[i]=true end end
 return into
end
-- Place gagnée en piste depuis la ligne précédente : une voiture qui était devant est maintenant derrière, sans être
-- passée par la voie des stands entre-temps (une place prise à un arrêt ou à un abandon n'est pas un dépassement).
function M.overtook(F,me,ahead,pitted)
 local pos=tonumber(me.position) or 0
 if pos<=0 then return false end
 for i in pairs(ahead) do
  local c=F.cars[i]
  if c and c.valid and c.position>pos and not pitted[i] and not c.retired and not c.outOfRace and not c.pitlane then return true end
 end
 return false
end
-- Place perdue en piste : une voiture qui n'était pas devant l'est maintenant, sans être passée par la voie des stands
-- (miroir de M.overtook).
function M.passedBy(F,me,ahead,pitted)
 local pos=tonumber(me.position) or 0
 for i=0,F.count-1 do
  local c=F.cars[i]
  if i~=F.player and c.valid and c.position>0 and c.position<pos and not ahead[i] and not pitted[i] and not c.retired and not c.outOfRace and not c.pitlane then return true end
 end
 return false
end
-- Conseil du dernier tour : voiture juste derrière (défends), voiture devant à portée (donne tout), sinon ramène la
-- voiture. Les deux proches : la plus proche décide.
function M.lastLapAdvice(ctx)
 local F=ctx.F; local me=F.cars[F.player]
 if not me or not me.valid then return nil end
 local ahead,behind=M.neighbours(F,me)
 local ga=ahead and Timing.gap(ctx.timing,ahead,F.player,ctx.now,true) or nil
 local gb=behind and Timing.gap(ctx.timing,F.player,behind,ctx.now,true) or nil
 local close=gb and gb<M.GAP.lastDefend
 local t=ctx.strategist and ctx.strategist() or ctx.engineer and ctx.engineer.strategist
 local reach=ga and ga<M.GAP.lastReach and not require('src/strategist').saving(t)
 if close and (not reach or gb<=ga) then return 'lastDefend' end
 if reach then return 'lastReach' end
 return 'lastSafe'
end
-- Parties ajoutées à « Dernier tour ! » : position (si connue) et conseil.
function M.lastLapParts(ctx)
 local F=ctx.F; local me=F.cars[F.player]
 if not me or not me.valid or (tonumber(me.position) or 0)<=0 then return nil end
 return {{pos=me.position},M.lastLapAdvice(ctx)}
end
-- Le spotter dira la position avec « Dernier tour ! » (rôle, direction de course et réglage actifs).
function M.spotterSaysLastLap(cfg) return cfg.spotterOn~=false and cfg.raceControl and cfg.positionCalls or false end
return M
