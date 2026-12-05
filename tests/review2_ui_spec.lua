-- Deuxième revue de l'interface (overlays, fenêtre de réglages, kit, outils) : un test par correctif. Ce fichier n'est
-- pas un test d'intégration (pas d'hôte chargé par tests/run.py) : l'hôte CSP factice (tests/host.lua) est chargé ici,
-- ses globales écrites directement dans _G (globales strictes des tests).
do
 local path=assert(package.searchpath('tests/host',package.path),'tests/host.lua introuvable')
 local file=assert(io.open(path,'r')); local src=file:read('a'); file:close()
 local env=setmetatable({},{__index=_G,__newindex=function(_,k,v) rawset(_G,k,v) end})
 assert(load(src,'@tests/host.lua','t',env))()
end
local H=HOST
local U=require('src/util')
local L=require('src/lang')
local W=require('src/kit')
local Config=require('src/config')
local O=require('src/overlays')
local Focus=require('src/focus')
local Helpers=require('tests/helpers')
local check=Helpers.check
local T={}
-- Overlay dessiné seul à l'échelle 1 (fenêtre de la largeur du design) ; ops enregistrées.
local function draw(app,o)
 H.space=vec2(O.design[o],600); H.ops={}; H.recordOn=true
 local f=W.beginOverlay('t_'..o,O.design[o])
 local ok,h=pcall(O.draw[o],app,f,o)
 W.finish(); H.recordOn=false
 if not ok then error(h,0) end
 return h
end
-- Bas du texte le plus bas (taille × 1,2) parmi les ops enregistrées.
local function lowestText()
 local y=0
 for _,op in ipairs(H.ops) do if op.kind=='text' then y=math.max(y,op.y+op.size*1.2) end end
 return y
end
local function texts()
 local out={}
 for _,op in ipairs(H.ops) do if op.kind=='text' then out[#out+1]=op.str end end
 return table.concat(out,'\n')
end
-- App factice : AdvancedIA connecté, réglages par défaut du schéma, joueur (voiture 0) et une voiture en ligne (1).
local function tyre() return {core=85,inner=84,mid=86,outer=85,opt=85,vkm=12.3,flat=0,blister=0,grain=0,blown=false,wear=0.1} end
local function fakeApp()
 local cfg={}
 for _,s in ipairs(Config.schema) do cfg[s[1]]=s[2] end
 cfg.enabled=true; cfg.radioLines=3; cfg.radioSeconds=10
 local car=function(name) return {valid=true,name=name,laps=4,lastMs=0,bestMs=0,position=1,pitlane=false,finished=false} end
 local F={player=0,count=2,cars={[0]=car('Moi'),[1]=car('Rival')},isRace=true,fuelRate=0,road=30,ambient=20,
  me={fuel=40,tyres={tyre(),tyre(),tyre(),tyre()},brakes={0,0,0,0},damage={0,0,0,0}},view={ok=false,fuel=0,tyres={{},{},{},{}}}}
 local t={plan=nil,data={tyreAge=3,records={},clean={},roadTrend=0},ready=false}
 return {cfg=cfg,F=F,link={state='connected',reason='',d=nil},focus=Focus.new(),engineer={strategist=t},
  voice={log={}},real=100,radioNow=100,set=function(k,v) cfg[k]=v end}
end
local function say(app,text) local log=app.voice.log; log[#log+1]={role='engineer',text=text,at=app.real,spoken=true} end

-- 4. Temps au tour arrondi au millième avant d'en tirer les minutes ; jamais « -0.0 ».
function T.lap_time_rounds_to_whole_ms()
 check(U.lapTime(119.9996,'.')=='2:00.000','119,9996 s : '..U.lapTime(119.9996,'.'))
 check(U.lapTime(59.9996,',')=='1:00,000','59,9996 s : '..U.lapTime(59.9996,','))
 check(U.lapTime(102.3456,'.')=='1:42.346','102,3456 s : '..U.lapTime(102.3456,'.'))
 check(U.lapTime(0,'.')=='-:--.---','temps nul')
end
function T.gap_and_fixed_never_print_negative_zero()
 check(U.gap(-0.04,1)=='+0.0','gap(-0.04) : '..U.gap(-0.04,1))
 check(U.gap(-0.004,2,',')=='+0,00','gap(-0.004, 2) : '..U.gap(-0.004,2,','))
 check(U.gap(-0.06,1)=='-0.1','gap(-0.06) : '..U.gap(-0.06,1))
 check(U.gap(0.04,1)=='+0.0','gap(0.04) : '..U.gap(0.04,1))
 check(U.fixed(-0.04,1)=='0.0','fixed(-0.04) : '..U.fixed(-0.04,1))
 check(U.fixed(-1.25,1)=='-1.2' or U.fixed(-1.25,1)=='-1.3','fixed(-1.25) : '..U.fixed(-1.25,1))
end
-- 1. Hauteur de l'Ingénieur faite avant le dessin, des mêmes pas que le contenu : la radio a toute sa place (le panneau
-- ne grandit pas quand un message arrive), une voiture sans données physiques a une hauteur courte.
function T.engineer_height_matches_content()
 L.set('FR')
 local app=fakeApp()
 local h0=draw(app,'engineer')
 say(app,'Un.'); say(app,'Deux.'); say(app,'Trois.')
 local h3=draw(app,'engineer')
 check(h0==h3,'hauteur stable quand la radio parle : '..h0..' puis '..h3)
 check(lowestText()<=h3,'texte sous le panneau : '..lowestText()..' > '..h3)
 check(h3==O.engineerHeight(app.cfg.engineerHeader and 38 or 10,3,false,false),'hauteur calculée')
 -- Dégâts : une ligne de plus, connue dès la première image.
 app.F.me.damage={3,0,0,0}
 local hd=draw(app,'engineer')
 check(hd==h3+22,'ligne des dégâts : '..hd)
 check(lowestText()<=hd,'dégâts sous le panneau')
 -- Voiture en ligne suivie par la caméra, sans données physiques : ligne « partielles », rythme, radio.
 app.F.me.damage={0,0,0,0}
 app.focus.index=1
 local hp=draw(app,'engineer')
 check(hp==h3-(42+92+24-26),'hauteur courte en données partielles : '..hp..' (complet '..h3..')')
 check(hp==O.engineerHeight(app.cfg.engineerHeader and 38 or 10,3,true,false),'hauteur partielle calculée')
 check(lowestText()<=hp,'texte sous le panneau partiel : '..lowestText()..' > '..hp)
end
-- 5. Pneus encore vides (F.me.tyres avant la première lecture des roues) : dessinés gris, jamais une erreur.
function T.engineer_draws_empty_tyres()
 L.set('FR')
 local app=fakeApp()
 app.F.me.tyres={{},{},{},{}}
 local ok,err=pcall(draw,app,'engineer')
 check(ok,'pneus vides : '..tostring(err))
end
-- 7. Case de pneu : surface serrée, km sans décimale dès 100 km.
function T.tyre_cell_texts_are_compact()
 L.set('FR')
 local app=fakeApp()
 for k=1,4 do local t=app.F.me.tyres[k]; t.inner=110; t.mid=112; t.outer=108 end
 app.F.me.tyres[1].vkm=210.04; app.F.me.tyres[2].vkm=99.94
 draw(app,'engineer')
 local s=texts()
 check(s:find('110·112·108',1,true),'surface serrée')
 check(s:find('210 km',1,true),'km sans décimale : '..s)
 check(s:find('99,9 km',1,true),'km avec décimale sous 100')
end
-- 2. Graphique des coûts : réduit aux tours dont le coût est connu (cases vides jamais prises pour les moins chères).
function T.cost_range_trims_impossible_laps()
 local costs={}
 for n=5,14 do costs[n]=n end
 local from,to,n0=O.costRange({optimal=10,done=0,total=40,costs=costs})
 check(from==5 and to==14 and n0==10,'plage réduite : '..from..'..'..to)
 local a,b=O.costRange({optimal=10,done=0,total=12,costs={[3]=1,[11]=2}})
 check(a==3 and b==11,'fin de course : '..a..'..'..b)
 local c,d=O.costRange({optimal=10,done=0,total=40,costs={}})
 check(d<c,'aucun coût : plage vide')
end
-- Stratégie : plan prêt, avec composés.
local function strategyApp()
 local app=fakeApp()
 local t=app.engineer.strategist
 local costs={}
 for n=4,12 do costs[n]=10+math.abs(n-8) end
 t.car={compounds={M={short='M'},H={short='H'}}}
 t.model={cur='M'}
 t.advice={id='H',gain=1.5}
 t.plan={ok=true,total=30,done=3,stops=1,optimal=11,window={10,12},costs=costs,cost=10,compounds=true,tyres={'H'},degNow=0.5,degAtStop=1.2}
 t.status='measured'; t.loss=22
 return app
end
-- Libellés « Tn » seuls (frise et graphique), triés.
local function lapLabels()
 local out={}
 for _,op in ipairs(H.ops) do if op.kind=='text' and op.str:match('^T%d+$') then out[#out+1]=op.str end end
 table.sort(out)
 return table.concat(out,' ')
end
function T.strategy_cost_chart_has_no_empty_slots()
 L.set('FR')
 local app=strategyApp()
 draw(app,'strategy')
 -- Tour d'arrêt (T11, en haut et sur la frise), frise : T1, T30 (arrivée) ; graphique : du premier au dernier tour au coût connu (T7 à T15).
 check(lapLabels()=='T1 T11 T11 T15 T30 T7','libellés : '..lapLabels())
 -- Aucun coût : ni barres ni libellés (jamais une plage inversée).
 app.engineer.strategist.plan.costs={}
 draw(app,'strategy')
 check(lapLabels()=='T1 T11 T11 T30','sans coût : '..lapLabels())
end
-- 6. Ligne des composés et conseil refaits quand la langue change.
function T.tyre_line_follows_language()
 local app=strategyApp()
 L.set('FR'); draw(app,'strategy')
 check(texts():find('Conseil',1,true),'conseil en français')
 L.set('EN'); draw(app,'strategy')
 local s=texts()
 L.set('FR')
 check(s:find('Advice',1,true) and not s:find('Conseil',1,true),'conseil en anglais : '..s)
end
-- 3. Résumé du plan (page Stratégie) : valeurs et mots de l'overlay (perte vs pneus neufs, carburant en tours avec la
-- marge, Engineer.fuelStatus).
function T.plan_summary_matches_strategy_overlay()
 local UI=require('src/ui')
 for _,lang in ipairs({'FR','EN'}) do
  L.set(lang)
  local app=strategyApp()
  app.F.fuelRate=1; app.engineer.strategist.data.fuelPerLap=2.5
  draw(app,'strategy')
  local ov=texts()
  local _,deg,loss=UI.planLines(app)
  local mark=L.mark()
  local degText=string.format('+%s → +%s s %s',U.fixed(0.5,2,mark),U.fixed(1.2,2,mark),L.t.ov.vsNew)
  check(ov:find(degText,1,true) and deg:find(degText,1,true),lang..' dégradation : '..deg)
  local fuel=ov:match('([%+%-]%d+[,%.]%d '..L.t.ov.laps..')')
  check(fuel and loss:find(fuel,1,true),lang.." carburant comme dans l'overlay : "..tostring(fuel)..' / '..loss)
  check(not loss:match(' L$'),lang..' jamais des litres : '..loss)
 end
 L.set('FR')
end
-- Arrêt engagé (« box » dit à la radio) : le résumé montre son tour, comme l'overlay Stratégie, jamais l'optimum
-- recalculé à côté.
function T.plan_summary_shows_engaged_box_lap()
 local UI=require('src/ui')
 local app=strategyApp()
 local t=app.engineer.strategist
 local opt=t.plan.optimal
 local line1=UI.planLines(app)
 check(line1:find('T'..opt,1,true),'optimum without a box: '..line1)
 t.boxLap=opt+2
 line1=UI.planLines(app)
 check(line1:find('T'..(opt+2),1,true),'engaged box lap shown: '..line1)
 t.boxLap=false
end
-- 9. Bornes des curseurs X et Y : l'écran moins la taille de l'overlay.
function T.overlay_size_for_slider_bounds()
 local w,h=O.size('strategy',{strategyScale=2})
 check(w>0 and h>0,'taille par défaut')
 check(w==O.design.strategy*2,'largeur à l\'échelle : '..w)
end
-- 11. Kit : commandes sans table d'état allumé (jamais lue) ; segment à un seul identifiant.
function T.kit_dead_state_removed()
 check(W.frame().active==nil,'f.active retiré')
 check(W.choiceIds==nil,'W.choiceIds retiré')
end
return T
