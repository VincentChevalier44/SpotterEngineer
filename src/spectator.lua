-- Radio de la voiture regardée (Beta 2.0.0, demande du pilote : « quand je change de caméra, j'entends le spotter de la
-- voiture que j'ai sélectionnée ») : réglage spectatorRadio, actif par défaut. Jamais quand le joueur pilote (sa radio
-- seule) : seulement quand il ne pilote pas (abandon, IA au volant, voiture arrêtée dans la voie des stands ou au stand
-- plus de PARK s : retour aux stands d'une pénalité, garage), la caméra
-- sur une autre voiture depuis ENTER s. Après le damier, AdvancedIA suspend son pont : plus rien n'est dit.
-- Spotter : une instance à part, sur un contexte à part (voiture suivie à la place du joueur, données d'AdvancedIA
-- réduites aux états de course communs, réglages propres au joueur coupés, aucune écriture gardée). Ingénieur : un
-- petit ingénieur à part (pneus, freins, appel aux stands du plan qu'AdvancedIA publie pour cette voiture), jamais le
-- modèle de stratégie du joueur. La radio écrite porte le nom de la voiture et l'étiquette CAMÉRA.
local Spotter=require('src/spotter')
local Layout=require('src/bridge_layout')
local Say=require('src/say')
local Voice=require('src/voice')
local Link=require('src/link')
local Position=require('src/position')
local Timing=require('src/timing')
local M={}
M.ENTER=2
M.PARK=10
-- Audit du 14/12/2026 (journal du 14/12 : « Tu es P10 », « P8 », « P6 » en 7 s, la caméra passant d'une voiture à
-- l'autre) : un briefing d'arrivée au plus toutes les BRIEF_AGAIN s, d'une voiture regardée à l'autre.
M.BRIEF_AGAIN=20
-- Délai du briefing d'arrivée (s) : au-delà, il n'est plus dit.
M.BRIEF_TTL=6
-- Champs du pont communs à toutes les voitures (liste blanche) : tout le reste garde sa valeur neutre.
-- standing (départ, tour de formation, départ lancé) et serial (redémarrage d'AdvancedIA) : sans eux, une formation
-- se disait « FCY » et un départ lancé donnait du côte à côte (relecture du 15/11/2026).
M.GLOBAL={'neutral','neutralMode','ending','endingLeft','safetyPhase','red','reds','greenLeft','relaunch','wet','wetSerial','pitsClosed',
 'standing','serial'}
-- Valeurs neutres : selon le type, puis les sentinelles (aucune voiture lente, aucune place à rendre, aucune voiture
-- de zone jaune, panneau et départ sans état, fenêtre d'arrêt hors service, aucun message).
local NEUTRAL={}
for _,f in ipairs(Layout.fields) do
 local kind=f[2]
 if kind=='bool' then NEUTRAL[f[1]]=false elseif kind=='string' then NEUTRAL[f[1]]='' elseif kind~='struct' and kind~='array' then NEUTRAL[f[1]]=0 end
end
local SENTINEL={slowCar=-1,giveBack=-1,zoneCar=-1,panelDecided='none',panelKind='none',standing='none',pitState='off',safetyPhase='none',neutralMode='local'}
for k,v in pairs(SENTINEL) do NEUTRAL[k]=v end
-- Réglages propres au joueur coupés pour la voiture regardée.
M.OFF={penaltiesVoice=false,trackLimits=false,deltaVoice=false,blueFlags=false,drsVoice=false,boxCalls=false,strategyTalk=false,
 engineerOn=false,aaiMessages=false,emergencies=false,flashVoice=false,rivalPenalties=false,setupLab=false,neutralBox=false,
 fasterBehind=false,pitExit=false,shRadar=false,playerOnly=false,markers=false,
 -- Écarts à chaque tour (on ne suit une voiture que quelques tours).
 gapEvery=1}
local function neutralD()
 local d={}; for k,v in pairs(NEUTRAL) do d[k]=v end
 return d
end
function M.new() return {index=-1,since=nil,parkedAt=nil,on=false,s=nil,d=neutralD(),eng={},sayer=nil} end
-- Le joueur pilote-t-il ? Abandon ou IA au volant : non, tout de suite ; garé au stand (immobile) : non après PARK s.
function M.driving(st,F,now)
 local me=F.cars[F.player]
 if not me or not me.valid then st.parkedAt=nil; return false end
 if me.retired or me.ai then st.parkedAt=nil; return false end
 if (me.inPit or me.pitlane) and (me.kmh or 0)<1 then
  if not st.parkedAt or now<st.parkedAt then st.parkedAt=now end
  return now-st.parkedAt<M.PARK
 end
 st.parkedAt=nil
 return true
end
-- Voiture à faire parler (indice d'AC), ou -1 : réglage, joueur qui ne pilote pas, caméra sur une autre voiture
-- valide depuis ENTER s (sortie immédiate).
function M.target(st,F,cfg,now)
 local f=F.focus or -1
 -- L'immobilisation est celle du joueur, indépendamment de la caméra.
 local driving=M.driving(st,F,now)
 local me=F.cars[F.player]
 local want=cfg.spectatorRadio and not (F.isRace and me and me.finished) and f>=0 and f~=F.player and F.cars[f] and F.cars[f].valid and not driving
 if not want then st.since=nil; st.wanted=nil; return -1 end
 if st.wanted~=f or not st.since or now<st.since then st.wanted=f; st.since=now end
 -- Attente d'ENTER s sur la nouvelle voiture : déjà sur la radio d'une voiture regardée, on y reste sans la faire
 -- parler (-2) ; jamais un retour de 2 s à la radio du joueur entre deux voitures (relecture du 15/11/2026).
 if now-st.since<M.ENTER then return st.index>=0 and -2 or -1 end
 return f
end
-- Contexte de la voiture regardée, refait à chaque image à partir de celui du joueur (tables gardées).
local function context(st,ctx,i)
 local F=ctx.F
 local c=st.ctx
 if not c then
  c={}; st.ctx=c
  c.Fp=setmetatable({},{__index=F})
  c.me=setmetatable({brake=0,lapValid=true,wheelsOut=0,cuts=0,kers=false,p2p=0,drsPresent=false,fuelMaps=1,hasBias=false,sector=-1,
   yaw=0,vz=0,hit=-1,susp={0,0,0,0},lookX=0,lookZ=1},{__index=F.view})
  c.link=setmetatable({},{__index=ctx.link})
  c.cfg=setmetatable({},{__index=function(_,k) local v=M.OFF[k]; if v~=nil then return v end; return ctx.cfg[k] end})
  c.keep={load=function() return nil end,store=function() end,resume=function() return false end}
 end
 c.Fp.player=i; c.Fp.me=c.me
 local d=ctx.link.d
 if d then for _,k in ipairs(M.GLOBAL) do st.d[k]=d[k] end; c.link.d=st.d else c.link.d=nil end
 c.ctx=c.ctx or {}
 local x=c.ctx
 x.F=c.Fp; x.link=c.link; x.cfg=c.cfg; x.say=st.sayer; x.voice=ctx.voice; x.timing=ctx.timing; x.side=ctx.side
 x.now=ctx.now; x.real=ctx.real; x.clock=ctx.clock; x.sectorName=ctx.sectorName
 x.trackLateral=nil; x.strategist=nil; x.emergency=nil; x.setuplab=nil; x.journal=ctx.journal; x.keep=c.keep; x.resumed=false
 x.superhudRadar=false
 return x
end
-- Petit ingénieur de la voiture regardée : appel aux stands d'AdvancedIA, pneus trop chauds ou froids, freins chauds.
local sayEngineer=Say.as('engineer')
local saySpotter=Say.as('spotter')
-- Arrivée sur une voiture (Beta 2.0.0, essai du pilote : rien entendu en restant 15 à 30 s sur une IA sans incident) : son
-- spotter donne tout de suite sa position et ses écarts devant et derrière (« Tu es P7. Écart devant : 1,2 seconde. »).
-- Rien avant le départ (essai du pilote du 17/11/2026 : « Tu es P1 », « Tu es P11 » pendant le tour de formation, à
-- chaque changement de caméra) : grille, feux, tour de formation, appel du départ lancé, vert, drapeau rouge ; sous
-- neutralisation, la position seule (la file se reforme : écarts sans valeur).
local START={grid=true,lights=true,form=true,roll=true,go=true}
local function briefing(x,i)
 local F=x.F; local me=F.cars[i]; local d=x.link.d
 if not F.isRace or F.started==false or not me or not me.valid or (me.position or 0)<1 then return end
 if d and (d.red or START[d.standing]) then return end
 local parts={}
 if x.cfg.positionCalls~=false then parts[1]={pos=me.position} end
 if x.cfg.gaps==false or Link.neutralised(d) then
  if #parts>0 then return saySpotter(x,'gaps',3,parts,{ttl=M.BRIEF_TTL}) end
  return
 end
 local ahead,behind=Position.neighbours(F,me)
 local g=ahead and Timing.gap(x.timing,ahead,i,x.now,true) or nil
 if g then parts[#parts+1]='gapAhead'; parts[#parts+1]={n=g,dec=x.cfg.gapDecimals,unit='s'} end
 local gb=behind and Timing.gap(x.timing,i,behind,x.now,true) or nil
 if gb then parts[#parts+1]=g and 'andBehind' or 'gapBehind'; parts[#parts+1]={n=gb,dec=x.cfg.gapDecimals,unit='s'} end
 if #parts>0 then return saySpotter(x,'gaps',3,parts,{ttl=M.BRIEF_TTL}) end
end
-- Première image sur la voiture (e vide) : appel aux stands, pneus et freins du moment pris comme référence, en silence
-- (revue du 16/11/2026 : « box ce tour-ci », « pneus en surchauffe », « freins très chauds » dits d'un coup à l'arrivée
-- sur une voiture) ; seuls leurs changements ensuite sont dits.
local CAMERA_BOX={box=true}
local function engineer(st,x,i,cfg)
 local F=x.F; local v=F.view; local e=st.eng
 local lc=Link.car(x.link,i)
 local called=lc and lc.called or false
 local d=x.link.d
 local box=called and cfg.engineerOn~=false and cfg.strategyOn~=false and cfg.boxCalls~=false
  and not F.cars[i].pitlane and not (d and (d.red or d.pitsClosed))
 if box and e.called==false then sayEngineer(x,'box',1,{'boxThisLap'},{ttl=15})
 elseif not box and e.box then Voice.cancel(x.voice,CAMERA_BOX) end
 e.box=box
 e.called=called
 if cfg.engineerOn==false or not (v and v.ok) or ((v.tyres[1] or {}).core or 0)<=0 then return end
 -- Réglages Pneus et Freins de l'ingénieur respectés (comme pour la voiture du joueur).
 local hot,cold=0,0
 for k=1,4 do
  local t=v.tyres[k]
  if (t.core or 0)>0 then
   if t.core>t.opt+(cfg.tyreHot or 12) then hot=hot+1 elseif t.core<t.opt-(cfg.tyreCold or 15) then cold=cold+1 end
  end
 end
 local state=hot>=2 and 'hot' or cold>=3 and 'cold' or 'ok'
 if e.tyres==nil then e.tyres=state end
 if state~=e.tyres and cfg.tyres~=false then
  if state=='hot' then sayEngineer(x,'tyreTemp',3,{'tyresHot'},{ttl=15,cooldown=60})
  elseif state=='cold' then sayEngineer(x,'tyreTemp',4,{'tyresCold'},{ttl=15,cooldown=60}) end
  e.tyres=state
 end
 local b=v.brakes
 local brakeHot=math.max(b[1] or 0,b[2] or 0,b[3] or 0,b[4] or 0)>(cfg.brakeHot or 850)
 if brakeHot and e.brakes==false and cfg.brakes~=false then sayEngineer(x,'brakes',3,{'brakesHot'},{ttl=15,cooldown=90}) end
 e.brakes=brakeHot
end
-- Mémoire de la radio du joueur (délais par clé, annonces entendues, débuts, fins) : copiée à l'entrée dans la radio
-- d'une voiture regardée, remise telle quelle au retour. Ce que la voiture regardée a dit ne fait ni taire ni réarmer
-- les annonces du joueur (relecture du 15/11/2026 : « pneus chauds » d'une IA taisait celui du joueur 180 s).
local MEM={'last','heard','started','done'}
local function copy(t) local o={}; for k,v in pairs(t) do o[k]=v end; return o end
local function keep(st,v) st.mem={}; for _,k in ipairs(MEM) do st.mem[k]=copy(v[k]) end end
local function restore(st,v)
 if not st.mem then return end
 for _,k in ipairs(MEM) do local t=v[k]; for key in pairs(t) do t[key]=nil end; for key,val in pairs(st.mem[k]) do t[key]=val end end
 st.mem=nil
end
M.keepMemory=keep; M.restoreMemory=restore
-- À chaque image active : radio de la voiture i (i<0 : aucune ; -2 : attente d'une autre voiture regardée, rien dit).
-- Renvoie vrai si la radio est celle d'une voiture regardée (celle du joueur ne tourne pas alors). Entrée, changement
-- de voiture et sortie : file vidée.
function M.step(st,ctx,i,playerSpotter)
 if i==-2 then
  if not st.holding then st.holding=true; Voice.purge(ctx.voice,function(q) return tostring(q.key):sub(1,5)~='test:' end,true) end
  return true
 end
 st.holding=false
 if i~=st.index then
  local was=st.index
  st.index=i
  ctx.voice.logStartSerial=ctx.voice.serial or 0
  -- Briefing d'arrivée encore en file au départ de la caméra (Beta 2.3.3 : gardé par la circulation autour de la voiture
  -- quittée, Voice.hold) : jamais entendu, il ne compte pas dans BRIEF_AGAIN, la voiture suivante a le sien.
  if st.briefAt and ctx.real-st.briefAt<=M.BRIEF_TTL and Voice.pending(ctx.voice,'gaps') then st.briefAt=nil end
  if was>=0 or i>=0 then Voice.purge(ctx.voice,function(q) return tostring(q.key):sub(1,5)~='test:' end,true) end
  if i<0 then
   -- Retour au joueur : rien de ce qui a changé pendant ce temps n'est redit (chaque détecteur de son spotter repart de
   -- l'état du moment : Spotter.resync) ; délais des annonces de l'autre voiture oubliés (une position dite pour elle ne
   -- bloque pas celle du joueur).
   -- Neutralisation : la référence est ce que la radio de la voiture regardée vient de dire (jamais redite au retour).
   if playerSpotter then Spotter.resync(playerSpotter,true); if st.s and st.s.prev then playerSpotter.heard=st.s.prev end end
   restore(st,ctx.voice)
   st.s=nil; st.eng={}
   return false
  end
  if was<0 then keep(st,ctx.voice) end
  -- Direction de course déjà entendue (radio d'avant : voiture regardée précédente ou joueur) : une neutralisation en
  -- cours n'est pas redite à l'arrivée (Spotter, s.heard).
  local heard=st.s and (st.s.prev or st.s.heard) or (was<0 and playerSpotter and playerSpotter.prev) or nil
  st.s=Spotter.new()
  st.s.heard=heard
  -- Écarts de la ligne : le tour du moment sert de référence (l'arrivée a les siens, briefing ; jamais d'écarts dits
  -- sur la grille quand le briefing s'y tait).
  st.s.gapLap=nil
  -- Côtés : l'inversion apprise pour le joueur vaut pour toutes les voitures (repère du jeu).
  if playerSpotter then st.s.autoFlip=playerSpotter.autoFlip end
  st.eng={}
  st.d=neutralD()
  local car=ctx.F.cars[i]
  st.sayer=Say.new(ctx.voice,ctx.say.files,ctx.say.root,ctx.say.lang)
  st.sayer.prefix=(car and car.name or ('#'..(i+1)))..' · '..(st.cameraTag or 'CAMÉRA')..' · '
  st.sayer.chirp=ctx.say.chirp
  st.brief=true
 end
 if i<0 then return false end
 st.sayer.lang=ctx.say.lang; st.sayer.chirp=ctx.say.chirp; st.sayer.vary=ctx.say.vary; st.sayer.files=ctx.say.files
 st.sayer.race=ctx.say.race
 local x=context(st,ctx,i)
 Spotter.step(st.s,x)
 if ctx.F.isRace and ctx.F.cars[i].finished then st.brief=false; return true end
 if st.brief then
  st.brief=false
  if not st.briefAt or ctx.real-st.briefAt>=M.BRIEF_AGAIN or ctx.real<st.briefAt then
   if briefing(x,i) then st.briefAt=ctx.real end
  end
 end
 engineer(st,x,i,ctx.cfg)
 return true
end
return M
