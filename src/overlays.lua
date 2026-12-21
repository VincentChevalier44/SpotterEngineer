-- Overlays en jeu : Spotter, Ingénieur, Stratégie. Comme ceux de SuperHUD et d'AdvancedIA : fenêtres transparentes
-- dessinées par l'app (rappel IN_GAME du manifeste), chacune à sa position et à son échelle, avec ses réglages :
-- affichée, verrouillée (clics traversants) ou déverrouillée (glisser pour déplacer, coin bas droit pour la taille,
-- clic droit pour verrouiller), fond opaque / atténué (38 %) / transparent, opacité du fond et du contenu, bande
-- décorative (couleur de l'état de course), en-tête. Thème Racing 26 aux couleurs de l'app (pervenche).
-- Beta 2.0.0 (demande du pilote : « le même que SuperHUD ») : panneau au coin haut droit coupé, barre d'accent à gauche,
-- petit titre et état à droite sur un filet ; poignée de taille à deux traits, taille de 0,35 à 4 fois, poignées en
-- pixels d'écran ; Ingénieur et Stratégie de la voiture suivie par la caméra (src/focus.lua, réglage followCamera).
local W=require('src/kit')
local L=require('src/lang')
local U=require('src/util')
local Timing=require('src/timing')
local Engineer=require('src/engineer')
local Strategist=require('src/strategist')
local Position=require('src/position')
local Config=require('src/config')
local SuperHUD=require('src/superhud')
local Focus=require('src/focus')
local Layout=require('src/bridge_layout')
local Link=require('src/link')
local M={}
M.design={spotter=340,engineer=340,strategy=380}
M.handle=18
function M.new() local v={}; for _,o in ipairs(Config.overlays) do v[o]={h=64,x=0,y=0,wp=0,hp=0} end; return v end
-- Noms des réglages de chaque overlay, identifiants des zones et de la fenêtre par bureau : faits une fois.
local K={}
for _,o in ipairs(Config.overlays) do
 K[o]={show=o..'Show',locked=o..'Locked',scale=o..'Scale',x=o..'X',y=o..'Y',ids={},content=o..'Content',
  canvas='spe_'..o,mv1='mv1_'..o,mv2='mv2_'..o,rs='rs_'..o,lk='lk_'..o,size='size_'..o,
  header=o..'Header',background=o..'Background',opacity=o..'Opacity',accent=o..'Accent'}
end
local function windowId(o,d) local ids=K[o].ids; local id=ids[d]; if not id then id='SpotterEngineer_d'..d..'_'..o; ids[d]=id end; return id end
-- Fond à l'opacité voulue : couleur du panneau du kit (gardée par palier de 1 %).
local backs={}
local function background(a)
 local k=math.floor(a*100+0.5); local b=backs[k]
 if not b then local p=W.colors().panel; b=rgbm(p.r,p.g,p.b,k/100); backs[k]=b end
 return b
end
-- En rediffusion, garder les fenêtres demandées et les mesures de la voiture. L'état de course
-- publié par AdvancedIA est alors celui de la dernière image du direct.
local function live(app)
 if app.F and app.F.valid==false then return false end
 local s=app.link.state
 return s=='connected' or s=='suspended' and app.link.reason=='replay' and app.link.d~=nil and not app.cfg.hideReplay
end
M.live=live
local function currentFrame(app)
 local F=app.F
 return app.active~=false and F.valid~=false and not F.paused and not F.replay and not F.online
end
-- Couleur de la bande décorative : état décidé par AdvancedIA (drapeau du joueur), pervenche de l'app sinon.
local function accent(app)
 local c=W.colors(); local d=app.link.d
 if not d or not live(app) or not currentFrame(app) then return c.marker end
 if d.red then return c.flagRed end
 if d.neutral or d.zone or d.yellow then return c.flagYellow end
 local k=d.panelKind
 if k=='blue' or k=='nativeBlue' then return c.flagBlue end
 if d.finished then return c.flagWhite end
 return c.cyan
end
-- Haut du contenu selon l'en-tête.
local function top(app,o) return app.cfg[K[o].header] and 38 or 10 end
-- Cadre (Racing 26, comme les blocs de SuperHUD) : panneau au coin haut droit coupé, barre d'accent de 3 px à gauche
-- (couleur de l'état de course), en-tête : petit titre, étiquette (CAMÉRA : voiture suivie) puis état à droite, filet.
local function frameBox(app,o,f,h,title,right,tag)
 local cfg=app.cfg; local c=W.colors(); local k=K[o]
 local mode=cfg[k.background]
 local a=mode=='transparent' and 0 or cfg[k.opacity]*(mode=='ghost' and 0.38 or 1)
 if a>0.005 then W.panel(0,0,f.w,h,background(a),10) end
 if cfg[k.accent] then W.rect(0,0,3,h,accent(app)) end
 if cfg[k.header] then
  local x=14
  local tw=W.width(W.upper(title),13,'cond')
  local room=f.w-14-x-(right and right~='' and 96 or 0)-(tag and 70 or 0)
  W.cell(W.upper(title),x,9,room,13,tag and c.text or c.label,'cond')
  x=x+math.min(tw,room)+8
  if tag then
   local gw=W.width(tag,9,'label')+10
   W.rect(x,10,gw,15,c.cyan,2); W.text(tag,x+5,12,9,c.ink,'label')
  end
  if right and right~='' then W.right(W.upper(right),f.w-14,10,11,c.cyanText,'cond') end
  W.rect(14,30,f.w-28,1,c.rule)
 end
end
-- Textes chiffrés des overlays, refaits seulement quand la valeur affichée change (aucune chaîne neuve par image) :
-- une case par identifiant (les nombres ont les leurs : un même identifiant sert au nombre et au texte qui le porte).
-- num : nombre à dec décimales, signé ou non (comme U.fixed et U.gap) ; text : format et jusqu'à six valeurs ;
-- lapText : temps au tour ; range : plage de tours.
local slots,numbers={},{}
local function slot(id) local m=slots[id]; if not m then m={}; slots[id]=m end; return m end
local SCALE={[0]=1,10,100,1000}
local function num(id,v,dec,mark,signed)
 if not U.finite(v) then return '--' end
 local m=numbers[id]; if not m then m={}; numbers[id]=m end
 local k=math.floor(v*SCALE[dec]+0.5)
 if m.k~=k or m.mark~=mark then m.k=k; m.mark=mark; m.s=(signed and U.gap or U.fixed)(k/SCALE[dec],dec,mark) end
 return m.s
end
local function text(id,fmt,a,b,c,d,e,g)
 local m=slot(id)
 if m.a~=a or m.b~=b or m.c~=c or m.d~=d or m.e~=e or m.g~=g or m.f~=fmt then
  m.a,m.b,m.c,m.d,m.e,m.g,m.f=a,b,c,d,e,g,fmt; m.s=string.format(fmt,a,b,c,d,e,g)
 end
 return m.s
end
local function lapText(id,s,mark)
 local m=slot(id)
 if m.a~=s or m.mark~=mark then m.a=s; m.mark=mark; m.s=U.lapTime(s,mark) end
 return m.s
end
-- Composés du plan (Beta 2.2.0) : « M → H → H » (monté, puis celui de chaque arrêt) et conseil sur le préréglage de
-- SetupLab, refaits seulement quand le plan, le conseil ou la langue changent.
local function tyreLine(t,plan)
 local m=slot('sTyres')
 if m.plan~=plan or m.adv~=t.advice or m.lang~=L.stamp then
  m.plan=plan; m.adv=t.advice; m.lang=L.stamp
  local cur=Strategist.compound(t,t.model and t.model.cur)
  local names={cur and cur.short or '?'}
  for k=1,#(plan.tyres or {}) do local c=Strategist.compound(t,plan.tyres[k]); names[#names+1]=c and c.short or '?' end
  m.s=table.concat(names,' → ')
  local a=t.advice and Strategist.compound(t,t.advice.id)
  m.a=a and string.format(L.t.ov.tyreAdvice,a.short,U.fixed(t.advice.gain,1,L.mark())) or nil
 end
 return m.s,m.a
end
local function range(id,a,b)
 local m=slot(id)
 if m.a~=a or m.b~=b then m.a=a; m.b=b; m.s=U.lapRange(a,b) end
 return m.s
end
-- Rôles montrés sur la radio de chaque overlay.
local SPOTTER_ROLES={spotter=true,race=true}
local ENGINEER_ROLES={engineer=true}
-- Hauteur d'une ligne de la radio (taille du texte × 1,45) : la même pour le dessin et pour la place réservée.
local RADIO_ROW=1.45
local function radioHeight(lines,size) return math.ceil(lines*size*RADIO_ROW) end
local function spotterHeight(t0,lines)
 return t0+4+62+40+12+radioHeight(lines,12)
end
-- Un texte sans voix est le seul support de la consigne. Il prend plusieurs lignes sur le HUD.
-- Pour la dernière alerte urgente, garder sa fin même si une seule ligne a été demandée.
local function recent(app,e,now)
 return not app.F.replay and not (app.spectator and app.spectator.holding)
  and (not e.serial or e.serial>(app.voice.logStartSerial or 0)) and now>=e.at and now-e.at<=app.cfg.radioSeconds
end
local function radioLines(app,w,roles)
 local lines=app.cfg.radioLines
 local log=app.voice.log; local now=app.radioNow or app.real
 for k=#log,1,-1 do
  local e=log[k]
  if not recent(app,e,now) then break end
  if roles[e.role] then
   if not e.spoken and (e.prio or 3)<=2 then lines=math.max(lines,math.min(8,#W.lines(e.text,w-64,12))) end
   break
  end
 end
 return lines
end
-- Messages récents de la radio pour un ou deux rôles (âge sur l'horloge de la radio : figé en pause).
local function radio(app,x,y,w,roles,lines,size)
 local c=W.colors(); local log=app.voice.log; local now=app.radioNow or app.real
 local shown=0
 for k=#log,1,-1 do
  local e=log[k]
  if not recent(app,e,now) then break end
  if roles[e.role] then
   local col=e.role=='engineer' and c.warn or e.role=='race' and c.label or c.cyanText
   W.text(L.t.roles[e.role] or '',x,y+2,9,col,'label')
   local list=not e.spoken and W.lines(e.text,w-64,size) or nil
   local n=list and math.min(#list,lines-shown) or 1
   for i=1,n do
    local str=list and list[i] or e.text
    if list and i==n and n<#list then str=str..'…' end
    W.cell(str,x+64,y,w-64,size,e.spoken and c.text or c.soft)
    y=y+size*RADIO_ROW; shown=shown+1
   end
   if shown>=lines then break end
  end
 end
 return y
end
-- AdvancedIA pas connecté (overlay visible seulement déverrouillé, pour le placer) : état de la liaison.
local function waiting(app,o,f,title)
 local t=top(app,o); local h=t+30
 frameBox(app,o,f,h,title,'')
 local state,kind=require('src/ui').linkChip(app.link)
 W.dotChip(state,12,t,kind)
 return h
end
local function idle(app) return not app.cfg.enabled or not live(app) end
local function playerModel(app,t)
 local sp=app.spectator
 return app.cfg.engineerOn~=false and t and not t.suspended and currentFrame(app)
  and not (sp and (sp.holding or (sp.index or -1)>=0))
end
-- Les réglages et l'overlay utilisent le même critère de disponibilité du plan joueur.
function M.planUnavailable(app,t)
 local ov=L.t.ov; local F=app.F
 local me=F.cars and F.cars[F.player]
 if not F.isRace then return ov.noRace end
 if not app.cfg.strategyOn or app.cfg.engineerOn==false then return ov.stratOff end
 if me and me.finished then return ov.raceDone end
 if not app.cfg.enabled or app.link and not Link.connected(app.link) then return ov.waitingLink end
 if not playerModel(app,t) or not me or not me.valid then return ov.none end
 if t.boxLap and t.boxLap<=math.max(me.laps,t.plan and t.plan.done or 0) then return ov.none end
end
M.draw={}
-- Morceaux du dessin, fonctions de module (aucune fermeture créée à chaque image).
local function sideBar(c,y,on,x,label,left)
 W.rect(x,y,70,48,on and c.warnBack or c.block)
 W.rect(x+(left and 66 or 0),y,4,48,on and c.warn or c.rule)
 local col=on and c.warn or c.group
 local tw=W.width(label,12,'cond')
 W.text(label,x+35-tw/2,y+16,12,col,'cond')
end
-- ref : voiture de référence (le joueur, ou la voiture regardée quand sa radio parle).
local function gapRow(app,f,c,ov,y,label,i,ahead,ref)
 local F=app.F; ref=ref or F.player
 W.text(label,12,y+2,10,c.label,'label')
 if i and F.cars[i] and F.cars[i].valid then
  local car=F.cars[i]
  local g,laps
  if ahead then g,laps=Timing.gap(app.timing,i,ref,app.now) else g,laps=Timing.gap(app.timing,ref,i,app.now) end
  W.text(text(ahead and 'gapAp' or 'gapBp','P%d',car.position),86,y,13,c.text,'mono')
  W.cell(car.name,124,y+1,f.w-124-80,12,c.body)
  local v=g and num(ahead and 'gapA' or 'gapB',g,1,L.mark()) or laps and laps>0 and text(ahead and 'gapAl' or 'gapBl','+%s %s',laps,ov.laps) or ov.none
  W.right(v,f.w-14,y,14,c.text,'mono')
 else W.text(ov.none,86,y,13,c.group,'mono') end
 return y+20
end
local function who(id,F,ov,mark,i,g) if i and i>=0 and F.cars[i] then return text(id,'%s %s s',F.cars[i].name,num(id,g or 0,1,mark)) end return ov.none end
-- Duel : possible (vert) ou non, avec la marge sur le rival après les arrêts ; « — » sans rival à moins de 6 s, ou trop
-- près de l'arrivée (rien n'est calculé).
local function duel(id,c,ov,mark,y,label,on,gap,x)
 W.text(label,x,y+2,10,c.label,'label')
 if gap==nil then W.text(ov.none,x+70,y,11,c.group,'mono'); return end
 local col=on and c.ok or c.group
 W.text(text(id,'%s %s',on and ov.possible or ov.no,num(id,gap,1,mark,true)),x+70,y,11,col,'mono')
end
-- Spotter : côte à côte, écarts devant et derrière, radio du spotter et de la direction de course.
function M.draw.spotter(app,f,o)
 local ov=L.t.ov; local c=W.colors()
 if idle(app) then return waiting(app,o,f,L.t.roles.spotter) end
 local F=app.F
 -- Radio de la voiture regardée en cours (src/spectator.lua) : ses côtés et ses écarts, jamais ceux du joueur figés
 -- (relecture du 15/11/2026).
 local sp=app.spectator; local watching=sp and (sp.index or -1)>=0 and sp.s
 local waitingCar=sp and (sp.holding or watching and sp.index~=F.focus)
 local ref=waitingCar and F.focus or watching and sp.index or F.player
 local me=F.cars[ref]
 local lines=radioLines(app,f.w-24,SPOTTER_ROLES)
 local t0=top(app,o)
 -- Lignes de radio : 12 × 1,45 px chacune (fonction radio), jamais coupées en bas.
 local h=spotterHeight(t0,lines)
 local d=currentFrame(app) and app.link.d
 local state=F.replay and L.t.reason.replay or d and d.neutral and (d.neutralMode=='sc' and 'SC' or d.neutralMode=='vsc' and 'VSC' or d.neutralMode=='fcy' and 'FCY' or ov.neutral) or (d and d.panelTitle or '')
 frameBox(app,o,f,h,watching and me and me.name or L.t.roles.spotter,state,watching and ov.camera or nil)
 -- Côte à côte : voiture au centre, côtés allumés quand une voiture est à côté.
 local source=watching and sp.s or app.spotter
 local p=not waitingCar and currentFrame(app) and me and me.valid and source and source.proxAvailable and source.prox
 local left=p and (p.left or p.rawLeft)
 local right=p and (p.right or p.rawRight)
 local cx=f.w*0.5; local y=t0+4
 W.rect(cx-9,y+4,18,40,c.text,3)
 sideBar(c,y,left,cx-96,ov.left,true); sideBar(c,y,right,cx+26,ov.right,false)
 if not left and not right then
  local status=p and ov.clear or ov.none
  local tw=W.width(status,10,'label'); W.text(status,cx-tw/2,y+50,10,c.group,'label')
 end
 y=y+62
 -- Écarts (en direct) avec les voisins au classement.
 local ahead,behind=nil,nil
 if me and me.valid and currentFrame(app) and not waitingCar then ahead,behind=Position.neighbours(F,me) end
 if F.isRace then y=gapRow(app,f,c,ov,y,ov.ahead,ahead,true,ref); y=gapRow(app,f,c,ov,y,ov.behind,behind,false,ref) else y=y+40 end
 y=y+6
 W.rect(12,y,f.w-24,1,c.rule); y=y+6
 radio(app,12,y,f.w-24,SPOTTER_ROLES,lines,12)
 return h
end
-- Ingénieur : carburant, pneus, freins, rythme, radio de l'ingénieur.
-- Couleur d'un pneu, aux seuils de la radio (1.3.1, réglages Pneus froids / chauds : le cœur, et la surface au-delà de
-- 1,6 fois le seuil chaud) : bleu froid, orange chaud, rouge très chaud (deux fois le seuil), vert dans la fenêtre.
local TYRE_T={'tyreT1','tyreT2','tyreT3','tyreT4'}
local TYRE_KM={'tyreK1','tyreK2','tyreK3','tyreK4'}
-- Pneu encore sans mesure (tables vides de F.me.tyres avant la première lecture des roues) : gris, jamais une erreur.
local function tyreColor(t,cfg)
 local c=W.colors()
 local core=t.core or 0
 if core<=0 then return c.group end
 local opt=t.opt or 80
 local cold,hot=cfg.tyreCold or 15,cfg.tyreHot or 12
 local surface=((t.inner or core)+(t.mid or core)+(t.outer or core))/3
 local over=math.max(core-opt-hot,surface-opt-hot*1.6)
 if over>hot then return c.danger elseif over>0 then return c.warn elseif core<opt-cold then return c.flagBlue end
 return c.ok
end
-- Vie d'un pneu (comme SuperHUD : 1 - usure d'AC), en %, ou nil.
local function life(t) local wv=t.wear; if type(wv)=='number' and wv>=0 and wv<=1 then return (1-wv)*100 end return nil end
-- Défaut d'un pneu, le plus grave d'abord (texte court, couleur), ou nil.
-- Seuils de la radio (src/engineer.lua) : méplat > 0,2, cloques > 0,35, grains > 0,35 seulement sur un pneu chaud
-- (warm : depuis Engineer.GRAIN_WARM s pour la vôtre, à température maintenant pour une autre voiture), comme SuperHUD.
local function defect(t,ov,c,warm)
 if t.blown then return ov.blown,c.danger end
 local D=Engineer.DEFECT
 if (t.flat or 0)>D.flat then return ov.flat,c.warn end
 if (t.blister or 0)>D.blister then return ov.blister,c.warn end
 if (t.grain or 0)>D.grain and warm then return ov.grain,c.warn end
 return nil
end
local LIFE={'tyreL1','tyreL2','tyreL3','tyreL4'}
local IMO={'tyreS1','tyreS2','tyreS3','tyreS4'}
-- km virtuels sans décimale à partir de 100 km (case de pneu : jamais sur les températures à gauche).
local TYRE_KM0={'tyreKi1','tyreKi2','tyreKi3','tyreKi4'}
-- Pas verticaux de l'Ingénieur, partagés par le dessin et sa hauteur : carburant, pneus, freins, dégâts (s'il y en a),
-- ligne « données partielles » (à la place des quatre), rythme (deux lignes), filet avant la radio.
local E_FUEL,E_TYRES,E_BRAKES,E_DAMAGE,E_PARTIAL,E_LAST,E_AVG,E_RULE=42,92,24,22,26,20,22,6
-- Hauteur de l'Ingénieur, connue avant le dessin (le cadre est dessiné avant le contenu) : toute la place de la radio
-- réservée (le panneau ne grandit pas quand un message arrive), une voiture sans données physiques réduite à sa ligne.
function M.engineerHeight(t0,lines,partial,damaged)
 local y=t0+2+(partial and E_PARTIAL or E_FUEL+E_TYRES+E_BRAKES+(damaged and E_DAMAGE or 0))
 return y+E_LAST+E_AVG+E_RULE+radioHeight(lines,12)+10
end
-- Ingénieur (Beta 2.0.0) : voiture affichée (la vôtre, ou celle que suit la caméra) : carburant, pneus (cœur, surface,
-- vie, km, défauts), âge du train ou relais, freins, dégâts, rythme (dernier, cible, moyenne des 3, meilleur),
-- radio de l'ingénieur (toujours la vôtre).
function M.draw.engineer(app,f,o)
 local ov=L.t.ov; local c=W.colors()
 if idle(app) then return waiting(app,o,f,L.t.roles.engineer) end
 local F=app.F; local t=app.engineer.strategist; local plan=t.plan
 local sub=Focus.subject(app.focus,F,app.cfg.followCamera)
 local car=sub.car; local data=sub.data; local own=sub.own
 if not car or not car.valid then
  local t0=top(app,o)
  frameBox(app,o,f,t0+28,L.t.roles.engineer,'')
  W.text(ov.none,12,t0+2,12,c.muted)
  return t0+28
 end
 local model=own and playerModel(app,t)
 local lines=radioLines(app,f.w-24,ENGINEER_ROLES)
 local t0=top(app,o)
 local y=t0+2; local mark=L.mark()
 -- Dégâts : une ligne seulement s'il y en a (avant, arrière, gauche, droite).
 local dm=not sub.partial and data.damage or nil
 local damaged=dm and math.max(dm[1] or 0,dm[2] or 0,dm[3] or 0,dm[4] or 0)>0.5
 local h=M.engineerHeight(t0,lines,sub.partial,damaged)
 frameBox(app,o,f,h,own and L.t.roles.engineer or (car and car.name or ''),car and text('eLap','%s %d',ov.lap,car.laps+1) or '',not own and ov.camera or nil)
 if sub.partial then
  -- Les capteurs de roues peuvent manquer même en solo. Garder la lecture du réservoir.
  if data and data.wheelsValid==false and (own or (data.fuel or 0)>0) then
   W.text(ov.fuel,12,y+2,10,c.label,'label')
   W.text(text('eFuel','%s L',num('eFuel',data.fuel,1,mark)),86,y,14,c.text,'mono')
   W.cell(text('eNoWheels','%s %s  ·  %s %s',ov.tyres,ov.none,ov.brakes,ov.none),170,y+2,f.w-182,10,c.muted,'label')
  else W.text(ov.partial,12,y+2,12,c.muted) end
  y=y+E_PARTIAL
 else
  -- Carburant : le calcul de la radio pour la vôtre (Engineer.fuelStatus : marge déduite, jusqu'au « box » engagé ou à
  -- l'arrêt du plan prêt, sinon à l'arrivée) ; pour une autre voiture, sa consommation mesurée tour après tour.
  W.text(ov.fuel,12,y+2,10,c.label,'label')
  W.text(text('eFuel','%s L',num('eFuel',data.fuel,1,mark)),86,y,14,c.text,'mono')
  if own then
   local fs=model and Engineer.fuelStatus(app.engineer,F,app.cfg)
   if fs then
    W.right(text('eLaps',ov.fuelLaps,num('eLaps',fs.laps,1,mark)),f.w-14,y,13,c.text,'mono')
    W.text(text('eFpl','%s L%s',num('eFpl',fs.fpl,2,mark),ov.perLap),86,y+20,11,c.muted,'mono')
    if fs.delta then
     local col=fs.delta<-0.2 and c.danger or fs.delta<0.5 and c.warn or c.ok
     W.right(text('eSpare','%s %s %s',fs.delta>=0 and ov.spare or ov.short,num('eSpare',fs.delta,1,mark,true),fs.toStop and ov.toStop or ov.toEnd),f.w-14,y+20,11,col,'mono')
    end
   end
  else
   local fpl=sub.fpl
   if fpl then
    W.right(text('eLaps',ov.fuelLaps,num('eLaps',data.fuel/fpl,1,mark)),f.w-14,y,13,c.text,'mono')
    W.text(text('eFpl','%s L%s',num('eFpl',fpl,2,mark),ov.perLap),86,y+20,11,c.muted,'mono')
   else W.text(ov.measuring,86,y+20,11,c.muted,'mono') end
  end
  y=y+E_FUEL
  -- Pneus : AVG AVD / ARG ARD ; cœur, vie, surface intérieur · milieu · extérieur (ou le défaut), km virtuels.
  W.text(ov.tyres,12,y+2,10,c.label,'label')
  if own then W.text(model and text('eAge',ov.ageShort,t.data.tyreAge or 0) or ov.none,12,y+18,9,c.muted,'mono')
  else W.text(text('eAge',ov.ageShort,sub.stint),12,y+18,9,c.muted,'mono') end
  local bw=(f.w-100)/2
  for k=1,4 do
   local tt=data.tyres[k]
   local col=(k-1)%2; local rw=math.floor((k-1)/2)
   local bx=86+col*(bw+6); local by=y+rw*44
   W.rect(bx,by,bw,40,c.block)
   W.rect(bx,by,3,40,tyreColor(tt,app.cfg))
   W.text(text(TYRE_T[k],'%d°',math.floor((tt.core or 0)+0.5)),bx+8,by+4,14,c.text,'mono')
   local lv=life(tt)
   if lv then W.right(text(LIFE[k],'%d %%',math.floor(lv+0.5)),bx+bw-6,by+5,11,lv<35 and c.danger or lv<60 and c.warn or c.ok,'mono') end
   local warm
   if model then warm=(app.engineer.grainWarm and app.engineer.grainWarm[k] or 0)>=Engineer.GRAIN_WARM
   else warm=(tt.core or 0)>=(tt.opt or 80)-(app.cfg.tyreCold or 15) end
   local dtext,dcol=defect(tt,ov,c,warm)
   -- Surface serrée (« 110·112·108 ») et km sans décimale dès 100 km : au pire (trois températures à trois chiffres,
   -- « 99,9 km » ou « 1210 km »), 8 px entre les deux textes avec les polices livrées (JetBrains Mono 9 : 5,4 px).
   if dtext then W.text(dtext,bx+8,by+24,9,dcol,'label')
   else W.text(text(IMO[k],'%d·%d·%d',math.floor((tt.inner or 0)+0.5),math.floor((tt.mid or 0)+0.5),math.floor((tt.outer or 0)+0.5)),bx+8,by+24,9,c.muted,'mono') end
   local km=tt.vkm or 0
   local kmText=km>=99.95 and text(TYRE_KM0[k],'%s km',num(TYRE_KM0[k],km,0,mark)) or text(TYRE_KM[k],'%s km',num(TYRE_KM[k],km,1,mark))
   W.right(kmText,bx+bw-6,by+25,9,c.muted,'mono')
  end
  y=y+E_TYRES
  local b=data.brakes
  W.text(ov.brakes,12,y+2,10,c.label,'label')
  local hottest=math.max(b[1],b[2],b[3],b[4])
  if hottest>0 then
   W.text(text('eBrakes','%d° %d°  ·  %d° %d°',math.floor(b[1]),math.floor(b[2]),math.floor(b[3]),math.floor(b[4])),86,y,12,hottest>app.cfg.brakeHot and c.warn or c.text,'mono')
  else W.text(ov.none,86,y,12,c.group,'mono') end
  y=y+E_BRAKES
  if damaged then
   W.text(ov.damage,12,y+2,10,c.label,'label')
   W.text(text('eDamage',ov.damageFmt,math.floor((dm[1] or 0)+0.5),math.floor((dm[2] or 0)+0.5),math.floor((dm[3] or 0)+0.5),math.floor((dm[4] or 0)+0.5)),86,y,12,c.warn,'mono')
   y=y+E_DAMAGE
  end
 end
 -- Rythme : dernier tour (rouge s'il n'était pas normal, pour la vôtre), écart à la cible du modèle (la vôtre) ;
 -- moyenne des trois derniers tours de course et meilleur tour.
 local last=car and car.lastMs/1000 or 0
 local normal=model and car and Engineer.normalLap(t,car)
 W.text(ov.last,12,y+2,10,c.label,'label')
 W.text(lapText('eLast',last,mark),86,y,13,(model and last>0 and not normal) and c.danger or c.text,'mono')
 if own and t.targetPrev and last>0 and normal then
  local dl=last-t.targetPrev
  W.text(num('eDelta',dl,1,mark,true),158,y+1,12,dl<=0.05 and c.ok or dl<0.5 and c.warn or c.danger,'mono')
 end
 if model and app.cfg.strategyOn and plan and plan.ok and plan.target then
  W.text(ov.target,214,y+2,10,c.label,'label')
  W.right(lapText('eTarget',plan.target,mark),f.w-14,y,13,t.ready and c.cyanText or c.muted,'mono')
 end
 y=y+E_LAST
 W.text(ov.avg3,12,y+2,10,c.label,'label')
 W.text(sub.avg3 and lapText('eAvg',sub.avg3,mark) or ov.none,86,y,12,sub.avg3 and c.text or c.group,'mono')
 W.text(ov.best,214,y+2,10,c.label,'label')
 local best=car and car.bestMs/1000 or 0
 W.right(best>0 and lapText('eBest',best,mark) or ov.none,f.w-14,y,12,best>0 and c.record or c.group,'mono')
 y=y+E_AVG
 W.rect(12,y,f.w-24,1,c.rule); y=y+E_RULE
 radio(app,12,y,f.w-24,ENGINEER_ROLES,lines,12)
 return h
end
-- Stratégie : fenêtre, tour optimal, dégradation, ressortie, duels, coût selon le tour d'arrêt.
-- Stratégie d'une autre voiture (caméra) : le plan qu'AdvancedIA publie pour elle au pont (arrêts prévus et faits,
-- prochain arrêt, raison, limite, panne, appel aux stands, relais), jamais celui de votre ingénieur.
-- Hauteur du volet de la voiture regardée, calculée avant le dessin à partir des mêmes lignes (le fond suit le contenu
-- de cette image, jamais celui de l'image d'avant) : sans plan, abandon, sinon bandeau d'appel, quatre lignes fixes,
-- sanction et panne.
local function otherHeight(t0,lc)
 if not lc then return t0+30 end
 if lc.retired then return t0+2+34 end
 local y=t0+2+((lc.called or lc.boxed) and 30 or 0)+20+24+20+20
 if (lc.lastReason or 0)>0 then y=y+20 end
 if (Layout.failures[lc.failure or 0] or '')~='' then y=y+20 end
 return y+8
end
-- Frise de la course (votre plan) : tours faits, fenêtre, tour d'arrêt prévu, tour en cours, arrivée.
-- Abscisse du début du tour n sur la frise (fonction de module : aucune fermeture créée à chaque image).
local function at(n,x0,w,total) return x0+w*U.clamp((n-1)/total,0,1) end
local function timeline(c,ov,f,y,plan,stopLap,lap)
 local total=math.max(1,plan.total or 1)
 local x0,w=12,f.w-24
 W.rect(x0,y,w,8,c.block)
 W.rect(x0,y,at(plan.done+1,x0,w,total)-x0,8,c.rule)
 if plan.window then local wx=at(plan.window[1],x0,w,total); W.rect(wx,y,math.max(2,at(plan.window[2]+1,x0,w,total)-wx),8,c.select) end
 if stopLap then local sx=at(stopLap,x0,w,total); W.rect(sx-1.5,y-4,3,16,c.cyan) end
 W.rect(at(lap,x0,w,total)-1,y-2,2,12,c.text)
 W.text('T1',x0,y+11,9,c.group,'mono')
 W.right(text('tlEnd','T%d',total),x0+w,y+11,9,c.group,'mono')
 if stopLap then local lab=text('tlStop','T%d',stopLap); local lw=W.width(lab,9,'mono'); W.text(lab,U.clamp(at(stopLap,x0,w,total)-lw/2,x0+22,x0+w-lw-26),y+11,9,c.cyanText,'mono') end
end
-- Stratégie publiée par AdvancedIA pour la voiture regardée (src/plan_layout.lua, Beta 2.3.2) : prochain arrêt (toutes
-- causes, arrêt obligatoire compris), frise avec la fenêtre de la règle, arrêts, gommes, usure. Hauteur calculée
-- d'avance avec les mêmes lignes.
local function planRows(pc,lc)
 local n=4
 if (pc.mandatoryOwed or -1)>=0 then n=n+1 end
 if (pc.wear or -1)>=0 then n=n+1 end
 if (lc.lastReason or 0)>0 then n=n+1 end
 if (Layout.failures[lc.failure or 0] or '')~='' then n=n+1 end
 return n
end
local function planHeight(t0,pc,lc,timeline)
 return t0+2+((lc.called or lc.boxed) and 30 or 0)+30+(timeline and 26 or 0)+20*planRows(pc,lc)+8
end
local function planLaps(app,pc,car)
 local p=app.link and app.link.plan
 local total=p and p.totalLaps or -1
 if total<=0 and app.F.laps and app.F.laps>0 then total=app.F.laps end
 if total<=0 or not car then return nil end
 return total
end
local function aiPlan(app,f,o,sub,lc,pc)
 local ov=L.t.ov; local c=W.colors(); local mark=L.mark()
 local t0=top(app,o); local car=sub.car
 local total=planLaps(app,pc,car)
 local h=planHeight(t0,pc,lc,total~=nil)
 frameBox(app,o,f,h,car and car.name or '',ov.aiPlan,ov.camera)
 local y=t0+2
 if lc.called or lc.boxed then
  W.rect(10,y-2,f.w-20,26,c.block)
  local label=lc.boxed and ov.inPit or ov.called
  local tw=W.width(label,18,'display'); W.text(label,(f.w-tw)/2,y,18,c.warn,'display')
  y=y+30
 end
 -- Prochain arrêt : tour, tours restants, « obligatoire » s'il sert la règle.
 local lap=car and car.laps+1 or 0
 local stop=pc.stopLap or -1
 local made=math.max(0,lc.stops or 0)
 local remaining=(pc.totalStops or -1)>=0 and math.max(0,pc.totalStops-made) or nil
 local owed=math.max(0,pc.mandatoryOwed or 0)
 -- Le pont des arrêts faits et celui du plan se mettent à jour séparément. Ne pas annoncer
 -- un arrêt restant sur la seule foi de l'ancien tour obligatoire déjà acquitté.
 if stop<0 and remaining==1 and pc.mandatoryOwed==0 and (pc.mandatoryLap or -1)>0 then remaining=0 end
 if remaining and remaining<owed then remaining=owed end
 if stop>0 then
  W.text(ov.nextStop,12,y+6,11,c.label,'label')
  W.text(text('pNext','T%d',stop),86,y-2,24,c.cyan,'display')
  if (pc.mandatoryOwed or 0)>0 and stop==pc.mandatoryLap then W.text(ov.mandTag,150,y+6,10,c.warn,'label') end
  local laps=car and stop-lap or nil
  if laps and laps>=0 then W.right(text('pIn',ov.inLaps,laps),f.w-14,y+5,11,c.muted,'mono') end
 elseif remaining==0 and owed==0 and not lc.called and not lc.boxed then
  W.text(ov.noStopAI,12,y+2,16,c.ok,'cond')
 else
  W.text(ov.nextStop,12,y+6,11,c.label,'label')
  W.text(ov.none,86,y,16,c.muted,'cond')
 end
 y=y+30
 if total then
  local from,to=pc.windowFromLap or -1,pc.windowToLap or -1
  timeline(c,ov,f,y,{total=total,done=car.laps,window=from>0 and to>=from and {from,to} or nil},stop>0 and stop or nil,lap)
  y=y+26
 end
 -- Arrêts faits et prévus jusqu'à l'arrivée (obligatoire compris) ; cause et limite du prochain.
 W.text(ov.stops,12,y+2,10,c.label,'label')
 if remaining then W.text(text('pStops',ov.stopsFmt,made,remaining),110,y,13,c.text,'mono')
 else W.text(text('pStops1',ov.stopsMade,made),110,y,13,c.text,'mono') end
 y=y+20
 if (pc.mandatoryOwed or -1)>=0 then
  W.text(ov.mandatory,12,y+2,10,c.label,'label')
  if pc.mandatoryOwed==0 then W.text(ov.mandDone,110,y,12,c.ok,'cond')
  elseif (pc.mandatoryLap or -1)>0 then W.text(text('pMand',ov.mandLap,pc.mandatoryOwed,pc.mandatoryLap),110,y,12,c.warn,'mono')
  else W.text(text('pMand1',ov.mandOwed,pc.mandatoryOwed),110,y,12,c.warn,'mono') end
  y=y+20
 end
 local cause=Layout.causes[lc.stopCause or 0] or ''
 W.text(ov.cause,12,y+2,10,c.label,'label')
 W.text(cause~='' and (ov.causes[cause] or cause) or ov.none,110,y,12,cause~='' and c.text or c.group,'cond')
 local limit=Layout.limits[lc.stopLimit or 0] or ''
 if limit~='' then W.text(ov.limit,200,y+2,10,c.label,'label'); W.right(ov.limits[limit] or limit,f.w-14,y,12,c.warn,'cond') end
 y=y+20
 -- Gommes : montée, puis prévue au prochain arrêt ; relais (tours faits sur tours prévus, ou durée).
 W.text(ov.tyres,12,y+2,10,c.label,'label')
 local cur=pc.compound or ''
 local nxt=pc.nextCompound or ''
 local tyres=cur~='' and (nxt~='' and stop>0 and text('pTyres','%s → %s',cur,nxt) or cur) or ov.none
 W.text(tyres,110,y,12,cur~='' and c.cyanText or c.group,'mono')
 if (pc.stintLaps or -1)>0 then W.right(text('pStint',ov.stintPlan,sub.stint,pc.stintLaps),f.w-14,y+1,11,c.muted,'mono')
 else W.right(text('pStint1',ov.ageShort,sub.stint),f.w-14,y+1,11,c.muted,'mono') end
 y=y+20
 if (pc.wear or -1)>=0 then
  W.text(ov.wear,12,y+2,10,c.label,'label')
  local lim=pc.wearLimit or -1
  local col=lim>0 and pc.wear>=lim and c.danger or lim>0 and pc.wear>=lim*0.8 and c.warn or c.text
  if (pc.wearRate or -1)>=0 then W.text(text('pWear',ov.wearFmt,num('pWearN',pc.wear,0,mark),num('pWearR',pc.wearRate,1,mark)),110,y,12,col,'mono')
  else W.text(text('pWear1','%s %%',num('pWearN',pc.wear,0,mark)),110,y,12,col,'mono') end
  if lim>0 then W.right(text('pLim',ov.wearAt,num('pLimN',lim,0,mark)),f.w-14,y+1,11,c.muted,'mono') end
  y=y+20
 end
 -- Risque (part des courses où le plan d'AdvancedIA craint de ne pas tenir) et durée du relais.
 W.text(ov.risk,12,y+2,10,c.label,'label')
 if (pc.risk or -1)>=0 then W.text(text('pRisk','%s %%',num('pRiskN',pc.risk,0,mark)),110,y,12,pc.risk>=50 and c.warn or c.text,'mono')
 else W.text(ov.none,110,y,12,c.group,'mono') end
 local sf=lc.stintFor or -1
 if sf>=0 then W.right(text('pFor','%d:%02d',math.floor(sf/60),math.floor(sf%60)),f.w-14,y+1,11,c.muted,'mono') end
 y=y+20
 local rc=lc.lastReason or 0
 if rc>0 then
  local key=Layout.reasons and Layout.reasons[rc] or nil
  W.text(ov.sanction,12,y+2,10,c.label,'label')
  W.text(key and ov.reasons2[key] or ov.reasonOther,110,y,12,c.warn,'cond')
  y=y+20
 end
 local failure=Layout.failures[lc.failure or 0] or ''
 if failure~='' then
  W.text(ov.failure,12,y+2,10,c.label,'label')
  W.text(ov.failures[failure] or failure,110,y,12,lc.critical and c.danger or c.warn,'cond')
  y=y+20
 end
 M.otherMismatch=y+8-h
 return h
end
local function otherStrategy(app,f,o,sub)
 local ov=L.t.ov; local c=W.colors()
 local t0=top(app,o); local car=sub.car
 local lc=currentFrame(app) and Link.car(app.link,sub.index)
 local pc=lc and not lc.retired and Link.plan(app.link,sub.index)
 if pc then return aiPlan(app,f,o,sub,lc,pc) end
 local h=otherHeight(t0,lc)
 frameBox(app,o,f,h,car and car.name or '',ov.aiPlan,ov.camera)
 local y=t0+2
 if not lc then W.text(ov.noPlan,12,y+2,12,c.muted); return h end
 -- Pont v2 (AdvancedIA 1.64) : IA abandonnée (dépannée, garée jusqu'à la fin) : seulement l'abandon.
 if lc.retired then
  W.rect(10,y-2,f.w-20,26,c.block)
  local tw=W.width(ov.retired,18,'display'); W.text(ov.retired,(f.w-tw)/2,y,18,c.danger,'display')
  return h
 end
 if lc.called or lc.boxed then
  W.rect(10,y-2,f.w-20,26,c.block)
  local label=lc.boxed and ov.inPit or ov.called
  local tw=W.width(label,18,'display'); W.text(label,(f.w-tw)/2,y,18,c.warn,'display')
  y=y+30
 end
 W.text(ov.stops,12,y+2,10,c.label,'label')
 -- -1 publié pour une valeur inconnue : jamais affiché.
 -- Sans la stratégie complète (AdvancedIA d'avant la 2.1.0) : arrêt obligatoire de la règle absent du plan publié ;
 -- jamais « 0 prévu » quand une règle impose un arrêt.
 local ruled=app.link.d and (app.link.d.mandatoryStops or 0)>0
 if (lc.plannedStops or -1)>=0 and not (ruled and lc.plannedStops==0) then W.text(text('oStops',ov.stopsFmt,math.max(0,lc.stops or 0),lc.plannedStops),110,y,13,c.text,'mono')
 else W.text(text('oStops1',ov.stopsMade,math.max(0,lc.stops or 0)),110,y,13,c.text,'mono') end
 y=y+20
 W.text(ov.nextStop,12,y+2,10,c.label,'label')
 -- Le pont v2 compte en tours bouclés. Plan.v1 donne directement le numéro de tour.
 if lc.planned and (lc.nextStopLap or -1)>=0 and (lc.plannedStops or -1)~=0 then
  local nextLap=math.max(lc.nextStopLap+1,car and car.laps+1 or 1)
  W.text(text('oNext','T%d',nextLap),110,y-2,20,c.cyan,'display')
  local laps=car and nextLap-(car.laps+1) or nil
  if laps and laps>=0 then W.right(text('oIn',ov.inLaps,laps),f.w-14,y,11,c.muted,'mono') end
 else W.text(ov.none,110,y,13,c.group,'mono') end
 y=y+24
 local cause=Layout.causes[lc.stopCause or 0] or ''
 W.text(ov.cause,12,y+2,10,c.label,'label')
 W.text(cause~='' and (ov.causes[cause] or cause) or ov.none,110,y,12,cause~='' and c.text or c.group,'cond')
 local limit=Layout.limits[lc.stopLimit or 0] or ''
 if limit~='' then W.text(ov.limit,200,y+2,10,c.label,'label'); W.right(ov.limits[limit] or limit,f.w-14,y,12,c.warn,'cond') end
 y=y+20
 W.text(ov.stint,12,y+2,10,c.label,'label')
 local sf=lc.stintFor or -1
 if sf>=0 then W.text(text('oStint',ov.stintFmt,sub.stint,math.floor(sf/60),math.floor(sf%60)),110,y,12,c.text,'mono')
 else W.text(text('oStint1',ov.ageShort,sub.stint),110,y,12,c.text,'mono') end
 y=y+20
 -- Dernière sanction (pont v2 : code de L.reasons, 99 ou inconnu : « autre »).
 local rc=lc.lastReason or 0
 if rc>0 then
  local key=Layout.reasons and Layout.reasons[rc] or nil
  W.text(ov.sanction,12,y+2,10,c.label,'label')
  W.text(key and ov.reasons2[key] or ov.reasonOther,110,y,12,c.warn,'cond')
  y=y+20
 end
 local failure=Layout.failures[lc.failure or 0] or ''
 if failure~='' then
  W.text(ov.failure,12,y+2,10,c.label,'label')
  W.text(ov.failures[failure] or failure,110,y,12,lc.critical and c.danger or c.warn,'cond')
  y=y+20
 end
 -- Garde-fou des tests : écart entre le contenu dessiné et la hauteur calculée d'avance (0 attendu).
 M.otherMismatch=y+8-h
 return h
end
-- Tours d'arrêt montrés par le graphique des coûts (n : tours après le dernier fait) : au plus 24 autour de l'optimum
-- n0, puis réduits aux tours dont le coût est connu (un tour impossible n'a pas de coût : sa case vide passerait pour
-- la moins chère). Renvoie from, to (to<from : aucun coût à montrer), n0.
function M.costRange(plan)
 local n0=plan.optimal-plan.done
 local from=math.max(1,n0-12); local to=math.min(plan.total-plan.done-1,n0+11)
 local costs=plan.costs
 if not costs then return from,from-1,n0 end
 while from<=to and not costs[from] do from=from+1 end
 while to>=from and not costs[to] do to=to-1 end
 return from,to,n0
end
function M.draw.strategy(app,f,o)
 local ov=L.t.ov; local c=W.colors()
 if idle(app) then return waiting(app,o,f,L.t.home.strategy) end
 local sub=Focus.subject(app.focus,app.F,app.cfg.followCamera)
 if not sub.own then return otherStrategy(app,f,o,sub) end
 local F=app.F; local t=app.engineer.strategist; local plan=t.plan
 local status=t.status=='measured' and ov.measured or ov.estimated
 -- Arrêt obligatoire devenu impossible : le plan suit le carburant et les pneus, l'en-tête le dit.
 if plan and plan.mandatoryLost then status=ov.reasons.mandatory end
 local t0=top(app,o)
 local me=F.cars[F.player]
 -- Stratégie coupée (jamais « apprentissage » sans fin) ; course finie (jamais un plan périmé).
 local off=M.planUnavailable(app,t)
 if off then
  local h=t0+28
  frameBox(app,o,f,h,L.t.home.strategy,'')
  -- En édition, présenter le cas sans arrêt sans afficher de consigne, ni la fenêtre d'un ancien plan.
  -- La mention reste dans le corps du panneau, même quand son en-tête est masqué.
  if app.editing and off==ov.none then
   local sample=plan and plan.ok and plan.stops==0 and not plan.optimal and ov.noStopAI or ov.none
   W.cell(text('sPreview','%s · %s',ov.preview,sample),12,t0+2,f.w-24,13,c.muted)
  else W.text(off,12,t0+2,13,c.muted) end
  return h
 end
 if not plan or not plan.ok then
  local h=t0+28
  frameBox(app,o,f,h,L.t.home.strategy,status)
  W.text(plan and (ov.reasons[plan.reason] or plan.reason) or text('sLearn',ov.learning,#t.data.clean),12,t0+2,13,c.muted)
  return h
 end
 -- Ligne des composés quand le plan en choisit (Beta 2.2.0).
 local h=t0+(plan.compounds and 328 or 310)
 frameBox(app,o,f,h,L.t.home.strategy,status)
 local y=t0+2
 -- Arrêt engagé (1.3.1) : « BOX CE TOUR » / « BOX AU PROCHAIN TOUR » en grand, le tour du « box » dit à la radio et
 -- publié pour AdvancedIA (jamais l'optimum recalculé à côté) ; voie fermée ; sinon fenêtre et tour d'arrêt.
 local d=app.link and app.link.d
 local lap=me and me.laps+1 or 0
 local L0=t.boxLap or plan.optimal
 local banner,bannerCol=nil,nil
 if d and d.pitsClosed and L0 then banner,bannerCol=ov.pitsClosed,c.warn
 elseif t.ready and t.boxLap==lap and not me.pitlane then banner,bannerCol=ov.boxThis,c.danger
 elseif t.ready and t.boxLap and t.boxLap==lap+1 then banner,bannerCol=ov.boxNext,c.warn end
 if banner then
  W.rect(10,y-2,f.w-20,30,c.block)
  local tw=W.width(banner,22,'display')
  W.text(banner,(f.w-tw)/2,y,22,bannerCol,'display')
 elseif L0 then
  -- plan.window : un « box » engagé peut rester alors que le plan refait ne prévoit plus d'arrêt (ni fenêtre).
  W.text(ov.window,12,y+6,11,c.label,'label')
  W.text(plan.window and range('sWindow',plan.window[1],plan.window[2]) or ov.none,86,y,22,c.text,'display')
  W.text(ov.optimal,230,y+6,11,c.label,'label')
  -- Tour d'arrêt grisé tant que le plan n'est pas prêt (estimations des premiers tours, jamais annoncé).
  W.right(text('sOptimal','T%d',L0),f.w-14,y-2,26,t.ready and c.cyan or c.muted,'display')
 else W.text(ov.noStop,12,y+2,16,c.ok,'cond') end
 y=y+34
 timeline(c,ov,f,y,plan,L0,lap)
 y=y+26
 local mark=L.mark()
 local stops=math.max(t.boxLap and 1 or 0,plan.stops or 0)
 W.text(text('sStops','%s %d  ·  %s %d/%d  ·  %s',ov.stops,stops,ov.lap,lap,plan.total,text('sAge',ov.stintAge,t.data.tyreAge)),12,y,11,c.muted,'mono')
 y=y+18
 if plan.compounds then
  local line,adv=tyreLine(t,plan)
  W.text(ov.tyres,12,y+2,10,c.label,'label')
  W.text(line,110,y,12,c.cyanText,'mono')
  if adv then W.right(adv,f.w-14,y+1,11,c.warn,'cond') end
  y=y+18
 end
 -- Températures qui pèsent sur l'usure (piste et air) et leur tendance projetée.
 W.text(text('sTemps','%s %d°  ·  %s %d°  ·  %s °/min',ov.trackT,math.floor(F.road+0.5),ov.airT,math.floor(F.ambient+0.5),num('sTrend',t.data.roadTrend,1,mark,true)),12,y,11,c.label,'mono')
 y=y+20
 -- Dégradation et adhérence : maintenant et au tour d'arrêt.
 W.text(ov.deg,12,y+2,10,c.label,'label')
 -- Perte au tour sur des pneus neufs, maintenant et au tour d'arrêt (pas un rythme de dégradation par tour).
 W.text(text('sDeg','+%s → +%s s %s',num('sDegNow',plan.degNow or 0,2,mark),num('sDegStop',plan.degAtStop or 0,2,mark),ov.vsNew),110,y,12,c.text,'mono')
 y=y+18
 if plan.gripNow then
  W.text(ov.grip,12,y+2,10,c.label,'label')
  W.text(text('sGrip','%s %% → %s %%',num('sGripNow',plan.gripNow,1,mark),num('sGripStop',plan.gripAtStop or plan.gripNow,1,mark)),110,y,12,c.text,'mono')
 end
 y=y+18
 W.text(ov.pitLoss,12,y+2,10,c.label,'label')
 W.text(text('sLoss','%s s',num('sLoss',t.loss or 0,1,mark)),110,y,12,c.text,'mono')
 -- Table réutilisée par l'ingénieur : lue aussitôt, jamais gardée.
 local fs=Engineer.fuelStatus(app.engineer,F,app.cfg)
 if fs and fs.delta then
  W.text(ov.fuel,200,y+2,10,c.label,'label')
  W.right(text('sFuel','%s %s',num('sFuel',fs.delta,1,mark,true),ov.laps),f.w-14,y,12,fs.delta<-0.2 and c.danger or fs.delta<0.5 and c.warn or c.text,'mono')
 end
 y=y+20
 -- Ressortie prévue au tour optimal.
 local r=t.rejoin
 W.text(ov.rejoin,12,y+2,10,c.label,'label')
 if r then
  W.text(text('sRejoin',ov.position,r.position),110,y,13,c.cyanText,'mono')
  W.cell(text('sAround','%s %s  ·  %s %s',ov.aheadShort,who('sAhead',F,ov,mark,r.ahead,r.aheadGap),ov.behindShort,who('sBehind',F,ov,mark,r.behind,r.behindGap)),150,y+1,f.w-164,11,c.body)
 else W.text(ov.none,110,y,12,c.group,'mono') end
 y=y+20
 -- Duels.
 local du=t.duel
 duel('sUnder',c,ov,mark,y,ov.undercut,du and du.undercut,du and du.undercutGap,12)
 duel('sOver',c,ov,mark,y,ov.overcut,du and du.overcut,du and du.overcutGap,200)
 y=y+18
 if du and du.threat then W.text(text('sThreat','%s · %s',ov.threat,ov.undercut),12,y,11,c.warn,'cond') end
 y=y+20
 -- Coût de chaque tour d'arrêt (au plus 24 tours autour de l'optimum) : plus la barre est basse, meilleur est le tour.
 W.text(ov.costChart,12,y,10,c.label,'label'); y=y+16
 local from,to,n0
 if plan.optimal and plan.cost then from,to,n0=M.costRange(plan) end
 if from and to>=from then
  local count=to-from+1
  local bwid=(f.w-24)/count
  local span=math.max(1,(app.cfg.tolerance or 2)*4)
  for n=from,to do
   local cost=plan.costs[n]
   local bx=12+(n-from)*bwid
   if cost then
    local rel=U.clamp((cost-plan.cost)/span,0,1)
    local bh=6+rel*40
    local inWindow=plan.window and plan.done+n>=plan.window[1] and plan.done+n<=plan.window[2]
    local col=n==n0 and c.cyan or inWindow and c.cyanActive or c.rule
    W.rect(bx+1,y+46-bh,bwid-2,bh,col)
   end
  end
  W.text(text('sFrom','T%d',plan.done+from),12,y+50,9,c.group,'mono')
  W.right(text('sTo','T%d',plan.done+to),f.w-12,y+50,9,c.group,'mono')
 end
 return h
end
-- Déverrouillé : glisser pour déplacer, coin bas droit pour la taille, clic droit pour verrouiller (cadre et poignée
-- à l'accent). Verrouillé sans clics traversants : clic droit pour déverrouiller. Édition en jeu (src/editor.lua,
-- app.editing) : tous déverrouillés sans toucher au réglage enregistré ; un geste ou un clic droit choisit l'overlay
-- réglé dans le panneau (cadre plus épais, nom en bas).
local function edit(v,app,o,f)
 local st=v[o]; local cfg=app.cfg; local c=W.colors(); local k=K[o]
 -- Poignée et zone de glisser en pixels d'écran (comme SuperHUD : 22 px à l'échelle 1, jamais moins de 18) : elles
 -- s'attrapent aussi à 0,35 fois.
 local w,h=f.w,st.h; local hs=math.max(M.handle,22*f.s)/f.s
 local editing=app.editing==true
 if editing or not cfg[k.locked] then
  local _,_,a1,r1=W.hit(k.mv1,0,0,w,math.max(1,h-hs))
  local _,_,a2,r2=W.hit(k.mv2,0,math.max(0,h-hs),math.max(1,w-hs),hs)
  local _,_,a3,r3=W.hit(k.rs,math.max(0,w-hs),math.max(0,h-hs),hs,hs)
  if (a1 or a2 or a3) and ui.mouseDelta then
   -- Valeurs non arrondies gardées pendant le geste : un glissé lent (moins d'un pas par image) avance quand même ;
   -- seule la valeur enregistrée est arrondie au pas du réglage.
   if not st.drag then st.drag={x=st.x,y=st.y,scale=cfg[k.scale]} end
   local g=st.drag
   local d=ui.mouseDelta()
   if d and (d.x~=0 or d.y~=0) then
    if a3 then
     local r=math.abs(d.x)>=math.abs(d.y) and d.x/math.max(1,st.wp) or d.y/math.max(1,st.hp)
     local bounds=Config.index[k.scale]
     g.scale=math.max(bounds[3],math.min(bounds[4],g.scale*(1+r)))
     -- Position figée à l'endroit montré, arrondie comme pendant un déplacement.
     app.set(k.scale,g.scale); app.set(k.x,math.floor(st.x+0.5)); app.set(k.y,math.floor(st.y+0.5))
    else
     -- Bornée à l'écran : au-delà du bord, revenir en arrière répond aussitôt (pas de zone morte).
     local sc=app.screen and app.screen()
     g.x=U.clamp(g.x+d.x,0,math.max(0,(sc and sc.x or Config.screenDefault.x)-st.wp)); g.y=U.clamp(g.y+d.y,0,math.max(0,(sc and sc.y or Config.screenDefault.y)-st.hp))
     app.set(k.x,math.floor(g.x+0.5)); app.set(k.y,math.floor(g.y+0.5))
    end
   end
  else st.drag=nil end
  if editing then
   if a1 or a2 or a3 or r1 or r2 or r3 then app.editSel=o end
  elseif r1 or r2 or r3 then app.set(k.locked,true) end
  local sel=editing and app.editSel==o
  -- Marques Racing 26 (SuperHUD) : filet d'accent en haut, poignée à deux traits dans le coin ; taille en pixels
  -- pendant le redimensionnement.
  W.frameRect(0,0,w,h,c.cyan,sel and 3 or 1)
  W.rect(0,0,w-10,2,c.cyan)
  W.line(w-4,h-18,w-18,h-4,c.cyan,2.2); W.line(w-4,h-11,w-11,h-4,c.cyan,2.2)
  if a3 then
   local label=text(k.size,'%d × %d px',math.floor(st.wp+0.5),math.floor(st.hp+0.5))
   W.rect(6,h-22,W.width(label,10,'mono')+12,16,c.panel,2); W.text(label,12,h-20,10,c.cyanText,'mono')
  else
   W.right(W.upper(editing and L.t.ovui.names[o] or L.t.ov.unlocked),w-hs-4,h-16,10,c.cyan,'cond')
  end
 elseif not cfg.clickThrough then
  local _,_,_,r=W.hit(k.lk,0,0,w,h)
  if r then app.set(k.locked,false) end
 end
end
local function content(v,app,o)
 local f=W.beginOverlay(K[o].canvas,M.design[o])
 W.useAlpha(app.cfg[K[o].content])
 local ok,h=pcall(M.draw[o],app,f,o)
 if ok and type(h)=='number' then v[o].h=h end
 W.useAlpha(1)
 local ok2,err2=pcall(edit,v,app,o,f)
 W.finish()
 -- Erreur gardée et relancée après la boucle (M.hud) : un overlay en erreur ne masque pas les autres.
 if not ok then v.err=v.err or h elseif not ok2 then v.err=v.err or err2 end
end
-- Beta 2.3.2 (méthode responsive commune v4, triple écran, décision du pilote du 17/12/2026) : un écran plus large
-- que 2,5 fois sa hauteur (5760 × 1080, 7680 × 1440) reçoit les overlays par défaut sur son tiers central (écran du
-- milieu) ; un écran simple, même ultra-large (2560 × 1080, 3440 × 1440), garde toute sa largeur. Bord gauche, largeur.
function M.zone(sw,sh)
 if sw>2.5*sh then return sw/3,sw/3 end
 return 0,sw
end
-- Hauteur de contenu par bureau, en unités de dessin. Une autre échelle s'applique immédiatement,
-- même quand l'overlay est caché et que la fenêtre de réglages est la seule à le mesurer.
local sizes={}
for d=1,Config.desktopCount do
 local page={}; sizes[d]=page
 for _,o in ipairs(Config.overlays) do page[o]={} end
end
local function designHeight(o,cfg,sz)
 local header=cfg[K[o].header]~=false
 local lines=cfg.radioLines or Config.index.radioLines[2]
 if sz.h and sz.header==header and sz.lines==lines then return sz.h end
 local t0=header and 38 or 10
 if o=='spotter' then return spotterHeight(t0,lines) end
 if o=='engineer' then return M.engineerHeight(t0,lines,false,false) end
 return 64
end
local defaults=Config.defaults()
function M.size(o,cfg,desktop)
 cfg=cfg or defaults
 local scale=cfg[K[o].scale] or Config.index[K[o].scale][2]
 local sz=(sizes[desktop] or sizes[1])[o]
 return M.design[o]*scale,designHeight(o,cfg,sz)*scale
end
-- Positions automatiques : déplacer ensemble les deux panneaux de gauche si celui du bas
-- dépasserait de l'écran. Les coordonnées enregistrées par l'utilisateur restent prioritaires.
local function defaultPos(o,sw,sh,w,h,v,cfg,desk,stack,avoid)
 local zx,zw=M.zone(sw,sh)
 local x,y=zx+zw*0.015,sh*0.26
 local right=zx+zw-w-zw*0.015
 if o=='spotter' then
  if stack then
   local ew,eh=M.size('engineer',cfg,desk)
   local total=h+12+eh
   -- Sur un écran bas et étroit les trois colonnes peuvent aussi se recouvrir.
   -- Dans ce cas seul, essayer le spotter au-dessus de la stratégie à droite.
   if total>sh and cfg.strategyShow and cfg.strategyX<0 and cfg.strategyY<0 then
    local tw,th=M.size('strategy',cfg,desk)
    if w+ew+tw+24>zw*0.97 and math.max(w,tw)+12+ew<=zw*0.97 and h+12+th<=sh then
     v.stackRight=true; x=right; ew=tw; total=h+12+th
    end
   end
   if total<=sh then
    y=math.min(y,sh-total)
    if avoid then
     local width=math.max(w,ew)
     local _,freeY=SuperHUD.avoid(v.stackRight and x+w-width or x,y,width,total,avoid,sh)
     y=freeY
    end
   end
  end
  return x,y
 end
 if o=='engineer' then
  if not cfg.spotterShow or v.stackRight then return x,y end
  local sp=v.spotter
  if stack and sp.hp+12+h>sh and sp.wp+12+w+zw*0.03<=zw then return x+sp.wp+12,y end
  return x,(stack and sp.y or y)+(sp.hp>0 and sp.hp or 240)+12
 end
 return right,v.stackRight and v.spotter.y+v.spotter.hp+12 or y
end
-- Zones à éviter (blocs de SuperHUD, puis nos overlays placés) : liste et rectangles gardés d'une image à l'autre.
local avoidList,placed={},{}
for _,o in ipairs(Config.overlays) do placed[o]={x=0,y=0,w=0,h=0} end
-- Rappel IN_GAME : chaque overlay affiché dans sa fenêtre transparente. Masqués : app coupée, overlays coupés
-- (Ctrl+Alt+J), rediffusion, voie des stands (réglages), AdvancedIA pas connecté ; toujours visibles déverrouillés.
function M.hud(v,app)
 if not (type(ui.transparentWindow)=='function' or type(ui.transparentWindow)=='cdata') then return end
 v.err=nil; v.stackRight=false
 local cfg=app.cfg; local F=app.F; local me=F.cars and F.cars[F.player]
 local hidden=not cfg.enabled or not cfg.overlaysOn or cfg.hideReplay and F.replay or cfg.hidePits and me and me.valid and me.pitlane
 local connected=live(app)
 local desk=app.desktop or 1
 local page=sizes[desk] or sizes[1]
 local stack=cfg.spotterShow and cfg.engineerShow and cfg.spotterY<0 and cfg.engineerY<0
  and cfg.spotterX<0 and cfg.engineerX<0
  and (not hidden and connected or app.editing or not cfg.spotterLocked and not cfg.engineerLocked)
 local screen=app.screen and app.screen() or nil
 local sw=screen and screen.x or Config.screenDefault.x; local sh=screen and screen.y or Config.screenDefault.y
 -- Beta 2.0.0 : blocs de SuperHUD sur ce bureau (installé, réglage, clé vivante), puis nos overlays déjà placés : une
 -- position automatique (Y à -1) se décale verticalement pour ne rien recouvrir.
 local avoid=nil
 if app.has and app.has.superhud and cfg.shAvoid and app.superhud then
  avoid=U.wipe(avoidList)
  for _,r in ipairs(SuperHUD.blocks(app.superhud,app.real or 0,app.desktop or 1,sw,sh)) do avoid[#avoid+1]=r end
 end
 for _,o in ipairs(Config.overlays) do
  local st=v[o]; local k=K[o]
  local unlocked=app.editing or not cfg[k.locked]
  if cfg[k.show] and (unlocked or not hidden and connected) then
   if st.desktop~=desk then st.desktop=desk; st.drag=nil end
   local sz=page[o]
   st.h=designHeight(o,cfg,sz)
   local s=cfg[k.scale]; local w=M.design[o]*s; local h=math.max(30,st.h)*s
   local dx,dy=defaultPos(o,sw,sh,w,h,v,cfg,desk,stack,avoid)
   local x=cfg[k.x]>=0 and cfg[k.x] or dx
   local y=cfg[k.y]>=0 and cfg[k.y] or dy
   x=U.clamp(x,0,math.max(0,sw-w)); y=U.clamp(y,0,math.max(0,sh-h))
   if avoid then
    if cfg[k.y]<0 then x,y=SuperHUD.avoid(x,y,w,h,avoid,sh) end
   end
   -- Beta 2.3.2 (textes nets) : fenêtre de l'overlay au pixel entier, son contenu arrondi aussi (src/kit.lua).
   x=math.floor(x+0.5); y=math.floor(y+0.5)
   if avoid then
    local r=placed[o]; r.x=x; r.y=y; r.w=w; r.h=h
    avoid[#avoid+1]=r
   end
   st.x,st.y,st.wp,st.hp=x,y,w,h
   if st.pos then st.pos.x=x; st.pos.y=y; st.size.x=w; st.size.y=h else st.pos=vec2(x,y); st.size=vec2(w,h) end
   if not st.draw then st.draw=function() content(v,app,o) end end
   ui.transparentWindow(windowId(o,desk),st.pos,st.size,true,unlocked or not cfg.clickThrough,st.draw)
   sz.h,sz.header,sz.lines=st.h,cfg[k.header],cfg.radioLines
  end
 end
 if v.err then local e=v.err; v.err=nil; error(e,0) end
end
return M
