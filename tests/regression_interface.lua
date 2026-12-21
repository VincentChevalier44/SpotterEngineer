-- Depuis le dossier de l'app : luajit tests/regression_interface.lua
-- Hôte en mémoire, mesures déterministes et aucun accès aux réglages ni aux sons du jeu.
local assertions=0
local function check(ok,label)
 assert(ok,label)
 assertions=assertions+1
end
local function contains(text,part) return text:find(part,1,true)~=nil end
local function noop() end
local function off() return false end
function vec2(x,y) return {x=x,y=y} end
function rgbm(r,g,b,a) return {r=r,g=g,b=b,mult=a} end
local space,mouse=vec2(731,544),vec2(0,0)
local texts,hits,current,cursor,reset,click={},{}
local depth,clips=0,0
local function origin() return vec2(0,0) end
local function begin()
 texts,hits={},{}
end
local function finish()
 check(depth==0 and clips==0,'piles de dessin équilibrées')
 return table.concat(texts,' ')
end
ui={drawRectFilled=noop,drawCircleFilled=noop,drawQuadFilled=noop,drawTriangleFilled=noop,drawImage=noop,
 drawLine=noop,setTooltip=noop,getCursor=origin,availableSpace=function() return space end,
 mouseLocalPos=function() return mouse end,mouseWheel=function() return 0 end,mouseDown=off,itemActive=off,mouseDelta=origin}
function ui.mouseClicked(button) return button==1 and current==reset end
function ui.itemHovered() return current==reset end
function ui.pushDWriteFont() depth=depth+1 end
function ui.popDWriteFont() depth=depth-1 end
function ui.measureDWriteText(s,p) return {x=#s:gsub('[\128-\191]','')*p*0.49} end
function ui.setCursor(v) cursor=vec2(v.x,v.y) end
function ui.invisibleButton(k,s)
 current=k
 hits[k]={x=cursor.x,y=cursor.y,w=s.x,h=s.y}
 return k==click
end
function ui.pushClipRect() clips=clips+1 end
function ui.popClipRect() clips=clips-1 end
function ui.dwriteDrawText(s) texts[#texts+1]=s end
function ui.transparentWindow(id,pos,sz,_,_,draw)
 local prev=space; space=vec2(sz.x,sz.y); draw(); space=prev
end
package.loaded['src/port']={callable=function(f) return type(f)=='function' end}
local W=require('src/kit')
local Config=require('src/config')
local UI=require('src/ui')
local Overlay=require('src/overlays')
local Focus=require('src/focus')
local Super=require('src/superhud')
local Voice=require('src/voice')
local Say=require('src/say')
local Lang=require('src/lang')
local Pack=require('src/langpack')
local Catalog=require('src/catalog')
local Packs=require('src/packs')
local function app()
 local c={valid=true,index=0,laps=8,lastMs=80000,bestMs=80000,position=1,pitlane=false,name='Driver'}
 local F={player=0,count=2,cars={[0]=c,[1]={valid=true,index=1,laps=2,name='Other',lastMs=90000,bestMs=88000}},
  isRace=true,laps=20,road=35,ambient=20,fuelRate=1,focus=-1,
  me={fuel=4,tyres={{},{},{},{}},brakes={0,0,0,0},damage={0,0,0,0,0}},view={ok=false,tyres={{},{},{},{}}}}
 local a={cfg=Config.defaults(),F=F,desktop=1,desktopAvailable=true,real=10,now=10,version='2.3.2',
  has={},link={state='connected',reason='',remoteVersion=2,remoteRelease='2.1.0'},
  voice=Voice.new({}),focus=Focus.new(),engineer=require('src/engineer').new(),
  timing=require('src/timing').new(),spotter={prox={},proxAvailable=true},
  packs=Packs.new(),packPort={ready=true},screen=function() return vec2(1280,720) end}
 a.set=function(k,v) a.cfg[k]=Config.valid(k,v) end
 return a
end
local function overlay(a,name)
 begin()
 local w=Overlay.design[name]; space=vec2(w*0.85,500)
 local f=W.beginOverlay('test',w)
 Overlay.draw[name](a,f,name)
 W.finish()
 return finish()
end
local function pane(a,tab,section,offset)
 local v=UI.new(); v.tab=tab; v.section[tab]=section
 if offset then v.heights['pane_'..section]=1000; v.scroll['pane_'..section]=offset end
 begin(); UI.draw(v,a)
 return finish()
end

do
 local s=Super.new()
 local prefix='v=1;desk=1;sw=1280;sh=720;radar=1;stamp='
 Super.feed(s,prefix..'1;rects=',0)
 check(not Super.radar(s,0,1),'état antérieur au chargement')
 Super.feed(s,prefix..'2;rects=',1)
 check(Super.radar(s,1,1,1280,720) and Super.radar(s,1),'bureau actif et ancienne API')
 check(not Super.radar(s,1,2) and not Super.radar(s,1,0),'bureau différent ou inconnu')
 check(not Super.radar(s,1,1,1920,1080) and not Super.radar(s,4.1,1),'résolution différente ou état périmé')
 Super.feed(s,'v=1;radar=1',4.2)
 check(not Super.radar(s,4.2,1),'message incomplet')
 Super.feed(s,prefix..'2.5;rects=',4.3)
 check(not Super.radar(s,4.3,1),'horodatage mal formé')
 local a=app(); a.F.isRace=false
 check(contains(overlay(a,'spotter'),Lang.t.ov.clear),'piste dégagée avec mesure valide')
 a.spotter.prox.rawLeft=true
 check(not contains(overlay(a,'spotter'),Lang.t.ov.clear),'présence immédiate')
 a.spotter.prox.rawLeft=false; a.spotter.proxAvailable=false
 check(not contains(overlay(a,'spotter'),Lang.t.ov.clear),'aucun dégagé sans mesure')
 a.spotter.proxAvailable=true; a.spectator={holding=true}
 check(not contains(overlay(a,'spotter'),Lang.t.ov.clear),'changement de caméra')
 a.spectator=nil; a.F.replay=true; a.link.d={panelTitle='LIVE FLAG'}
 local replay=overlay(a,'spotter')
 check(not contains(replay,Lang.t.ov.clear) and not contains(replay,'LIVE FLAG'),'rediffusion sans drapeau du direct')
 a.F.replay=false; a.cfg.radioLines=1
 local say=Say.new(a.voice,{},'vox','EN'); say.vary=false
 Say.say(say,'spotter','hazard',1,{'stoppedAhead','onLeft','passRight'},10,{once=true})
 Voice.step(a.voice,10)
 local log=a.voice.log
 check(not log[1].spoken and contains(overlay(a,'spotter'),Catalog.clips.passRight.textEN),'consigne complète sans clip')
 Voice.reset(a.voice)
 check(#log==1 and not contains(overlay(a,'spotter'),Catalog.clips.passRight.textEN),'journal préservé, HUD réinitialisé')
end

do
 local a=app(); local F=a.F
 F.isRace=false; F.started=true; F.trackLength=5000
 F.me.brake=0; F.me.lapValid=true; F.me.cuts=0; F.me.wheelsOut=0
 for i=0,1 do
  local c=F.cars[i]
  c.x=i*2; c.z=0; c.lookX=0; c.lookZ=1; c.kmh=140; c.spline=0.2
 end
 local Spotter=require('src/spotter')
 a.spotter=Spotter.new()
 local ctx={F=F,link=a.link,cfg=Config.effective(a.cfg),voice=a.voice,
  timing=a.timing,say=Say.new(a.voice,{},'vox','EN')}
 local function step(now)
  ctx.now,ctx.real=now,now
  Spotter.step(a.spotter,ctx)
 end
 step(0); step(0.3)
 check(a.spotter.prox.left,'présence latérale initiale')
 a.cfg.spotterOn=false; F.cars[1].z=-40
 for i=1,10 do step(i) end
 check(contains(overlay(a,'spotter'),Lang.t.ov.clear),'mesure maintenue sans voix')
 a.cfg.spotterOn=true; F.cars[1].z=0; ctx.superhudRadar=true
 step(11)
 check(a.spotter.prox.rawLeft and not contains(overlay(a,'spotter'),Lang.t.ov.clear),'radar sonore délégué, HUD immédiat')
 F.me.brakes[2]=901
 check(contains(overlay(a,'engineer'),'901°'),'frein droit mesuré seul')
 F.me.wheelsValid=false
 local partial=overlay(a,'engineer')
 check(not contains(partial,'901°') and not contains(partial,Lang.t.ov.partial) and contains(partial,'4.0 L'),'roues indisponibles, réservoir lisible')
 F.cars[0].valid=false
 check(not contains(overlay(a,'engineer'),'4.0 L'),'voiture indisponible, pas de réservoir périmé')
end

do
 local a=app(); local s,F=a.focus,a.F
 F.focus=1; F.view.ok=true
 local function sample(lap,replay,fuel)
  F.replay=replay; F.view.fuel=fuel or 65-2*lap
  F.cars[1].laps=lap; F.cars[1].lastMs=lap<8 and 90000 or 80000
  Focus.step(s,F,true)
 end
 for lap=0,10 do sample(lap,false) end
 for lap=5,8 do sample(lap,true) end
 sample(10,false,44); sample(11,false,43)
 local q=Focus.subject(s,F)
 check(q.stint==11 and q.avg3==80 and q.fpl==2,'historique du direct après replay')
 a.cfg.followCamera=false
 check(not contains(overlay(a,'strategy'),Lang.t.ov.camera) and s.index==1,'bureau joueur dessiné avant update')
 Focus.step(s,F,false)
 a.cfg.followCamera=true
 check(contains(overlay(a,'strategy'),Lang.t.ov.camera) and s.index==-1,'bureau caméra dessiné avant update')
 Focus.step(s,F,true)
 F.view.wheelsValid=false
 check(Focus.subject(s,F).partial,'roues indisponibles avec du carburant')
 a.link.cars={[1]={valid=true,stops=0}}
 local pc={valid=true,mandatoryOwed=1,mandatoryLap=-1,stopLap=-1,totalStops=1}
 a.link.plan={cars={[1]=pc},totalLaps=20}
 local text=overlay(a,'strategy')
 check(not contains(text,Lang.t.ov.noStopAI) and contains(text,'1 due'),'arrêt dû, tour inconnu')
 pc.mandatoryOwed=-1; pc.totalStops=-1
 check(not contains(overlay(a,'strategy'),Lang.t.ov.noStopAI),'nombre inconnu')
 pc.totalStops=0
 check(contains(overlay(a,'strategy'),Lang.t.ov.noStopAI),'zéro arrêt confirmé')
 a.link.plan=nil; a.link.cars[1]={valid=true,planned=true,plannedStops=1,nextStopLap=13}
 check(contains(overlay(a,'strategy'),'T14'),'conversion des tours bouclés du pont v2')
end

do
 local a=app(); local t=a.engineer.strategist
 t.plan={ok=true,done=8,total=20,stops=0}; t.data.tyreAge=4; t.data.fuelPerLap=2
 t.ready=true; t.boxLap=9
 local text=overlay(a,'strategy')
 check(contains(text,Lang.t.ov.boxThis) and contains(text,Lang.t.ov.stops..' 1'),'arrêt engagé et plan recalculé')
 check(contains(UI.planLines(a),'T9'),'même arrêt engagé dans les réglages')
 a.cfg.engineerOn=false
 check(not contains(overlay(a,'strategy'),Lang.t.ov.boxThis) and not contains(UI.planLines(a),'T9'),'ingénieur coupé')
 a.cfg.engineerOn=true; t.suspended=true
 check(not contains(overlay(a,'strategy'),Lang.t.ov.boxThis),'stratège suspendu')
 t.suspended=false; t.boxLap=5; t.neutralBox=true
 check(not contains(overlay(a,'strategy'),Lang.t.ov.boxThis),'arrêt périmé')
 a.F.cars[0].laps=4
 check(not contains(overlay(a,'strategy'),Lang.t.ov.boxThis) and not contains(UI.planLines(a),'T5'),'arrêt antérieur au plan')
 a.active=false; t.suspended=true
 check(not contains(overlay(a,'strategy'),Lang.t.ov.noStopAI),'aucune prévisualisation hors édition')
 a.editing=true; a.cfg.strategyHeader=false
 local preview=overlay(a,'strategy')
 check(contains(preview,Lang.t.ov.preview) and contains(preview,Lang.t.ov.noStopAI) and not contains(preview,Lang.t.ov.boxThis),'aperçu explicite sans consigne')
end

do
 local a=app(); a.cfg.radioLines=8
 a.desktopAvailable=false; require('src/editor').toggle(a)
 check(not a.editing,'éditeur suspendu quand le bureau est illisible')
 a.desktopAvailable=true
 for _,enabled in ipairs({true,false}) do
  a.has.superhud=enabled; a.superhud=Super.new()
  local h=Overlay.new()
  for _=1,3 do begin(); Overlay.hud(h,a); finish() end
  local s,e=h.spotter,h.engineer
  check(s.y+s.hp<=e.y and e.y+e.hp<=721,'panneaux empilés sur 720 px')
 end
 do
  local h=Overlay.new()
  local oldScreen=a.screen
  a.screen=function() return vec2(800,600) end
  a.F.me.damage[1]=1; a.engineer.strategist.plan={ok=true,done=8,total=20,stops=0}
  for _=1,3 do begin(); Overlay.hud(h,a); finish() end
  local s,e,t=h.spotter,h.engineer,h.strategy
  check(e.x+e.wp<=math.min(s.x,t.x) and s.y+s.hp<=t.y and t.y+t.hp<=601,'trois panneaux, dégâts et huit lignes sur 800 × 600')
  a.screen=oldScreen; a.F.me.damage[1]=0; a.engineer.strategist.plan=nil
 end
 a.cfg.spotterScale=4; Overlay.hud(Overlay.new(),a)
 a.desktop=2; a.cfg.spotterScale=0.85; a.cfg.spotterShow=false
 check(Overlay.size('spotter',a.cfg,2)==289,'taille du bureau courant')
 local wins=Config.loadWindows({['1']={x=10500,y=20,w=731,h=544,open=true}})
 check(wins[1].x==10500 and wins[1].w==731,'géométrie sur triple écran 4K')
 a.cfg.windowScale=1.5; a.cfg.fuel=false; a.cfg.fuelMargin=2.25; space=vec2(1290,390)
 local found=false
 for y=0,210,15 do
  local text=pane(a,'engineer','fuel',y)
  local r=hits['##spe_cfg_fuelMargin']
  if r and r.h>=29 and contains(text,'2.25') then found=true; break end
 end
 check(found,'curseur accessible et quart de litre affiché')
 reset='##spe_pane_sw_fuel'; pane(a,'engineer','fuel'); reset=nil
 check(a.cfg.fuel,'clic droit sur la section')
 space=vec2(1600,1300); a.cfg.windowScale=1; a.cfg.spotterBackground='ghost'
 reset='##spe_cfg_spotterBackground'; pane(a,'overlays','ov_spotter'); reset=nil
 check(a.cfg.spotterBackground=='solid','clic droit sur une liste')
 a.packs.installed.FR={version='1.0.0',name='Français'}
 a.languages=function() return {'EN','FR'} end
 for _,phase in ipairs({'staging','ready','placing','removeReady','removing'}) do
  a.packs.job={phase=phase,code='FR'}
  pane(a,'radio','languages')
  check((hits['##spe_pack_cancel_FR']~=nil)==(phase=='staging' or phase=='ready' or phase=='removeReady'),'annulation '..phase)
  for _,id in ipairs({'##spe_lang','##spe_pack_use_FR'}) do
   a.cfg.language='EN'; click=id; pane(a,'radio','languages')
   check((a.cfg.language=='FR')==(phase=='staging' or phase=='ready'),'sélection '..id..' '..phase)
  end
 end
 click=nil; a.cfg.language='EN'; a.packs.job=nil
 a.desktopAvailable=false; click='##spe_desk_copy'
 a.copyDesktopToAll=function() error('bureau indisponible') end
 pane(a,'overlays','desktops')
 click=nil; a.desktopAvailable=true
 local u=require('src/update').new('2.3.2')
 a.updater=u; a.updatePort={ready=true}; u.phase='current'; u.serial=1; u.checkedWall=1700000000
 pane(a,'diag','page')
 check(a.updateClock==os.date('%H:%M',u.checkedWall),'heure du contrôle')
end

do
 local a=app(); local m=a.packs
 a.cfg.language='FR'; a.languages=function() return {'EN','DE','FR'} end
 m.recoveryError='private/transaction.txt'
 m.installed.DE={name='Deutsch',version='1.0.0'}
 m.remote={FR={name='Français',version='1.0.0'}}
 local requested=0
 a.packAct=function() requested=requested+1 end
 local v=UI.new(); v.heights.pane_languages=2200; v.scroll.pane_languages=246
 local function draw(id)
  click=id; begin(); UI.draw(v,a); click=nil
  return finish()
 end
 local text=draw('##spe_pack_header')
 check(v.tab=='radio' and v.section.radio=='languages' and v.scroll.pane_languages==0,'avertissement vers la reprise des packs')
 check(contains(text,Lang.packRecovery().message) and not contains(text,m.recoveryError),'avertissement indépendant du pack interrompu')
 check(contains(text,string.format(Lang.packRecovery().fallback,'Français')) and a.cfg.language=='FR' and Lang.lang=='EN','repli visible et préférence conservée')
 check(contains(text,'English EN IN USE') and not contains(text,'Français FR IN USE'),'langue effective signalée')
 draw('##spe_pack_remove_DE'); draw('##spe_pack_remove_DE')
 m.job={phase='failed',code='FR',error='write'}
 draw('##spe_pack_get_FR')
 check(requested==0 and not v.remove_DE,'installation et retrait bloqués')
 check(Lang.install('DE',assert(Pack.parse('meta.code=DE'))),'autre langue disponible')
 draw('##spe_pack_use_DE')
 text=draw()
 check(Lang.lang=='DE' and contains(text,'PAKETFEHLER') and not contains(text,'temporarily using English'),'langue saine sélectionnable')
 m.recoveryError=nil; m.job=nil; draw()
 check(not hits['##spe_pack_header'],'avertissement retiré après récupération')
 Lang.uninstall('DE')
end

do
 check(Pack.sameFormat('R %d %%','P %d %%') and not Pack.sameFormat('P%d, 100%','P%d'),'pourcentage final')
 local p=assert(Pack.parse('meta.code=FR\nrule.position=P%d, 100%\nrule.decimal=,\nnum.1.secondOne=une\nclip.laps=Runden.\nclip.seconds=Sekunden.\nui.ov.position=P%d%\nnote.inMeters=%dm%'))
 check(Catalog.install('FR',p) and Lang.install('FR',p),'ancien pack accepté')
 Lang.set('FR')
 check(Lang.t.ov.position==Lang.base.ov.position and Catalog.positionText('FR',2)==Catalog.positionText('EN',2),'repli des formats invalides')
 check(Config.defaults().raceVoice and Lang.t.keys.raceVoice[1]=='Voix de course expressives','voix expressives sans nouveau pack')
 local s=Say.new(nil,{},'vox','FR')
 check(Say.note(s,'inMeters',20)=='(in 20 m)','note invalide remplacée')
 check(Say.expand(s,{{n=1,dec=2,unit='s'}})[1].one=='secondOne','accord avec deux décimales')
 check(Say.expand(s,{{n=1,dec=1,unit='s'}},false)[1].one=='secondOne','accord en repli chiffre par chiffre')
 check(Say.text(s,{{n=9.95,dec=2,unit='s'}})=='9,95 Sekunden.','précision sous dix secondes')
 check(Say.text(s,{{n=2},'laps'})=='2 Runden.','majuscule de l’unité')
end
print('Interface : '..assertions..' assertions réussies')
