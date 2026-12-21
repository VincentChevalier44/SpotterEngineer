-- Réglages de SpotterEngineer : valeurs par défaut, bornes et validation (un réglage illisible reprend sa valeur par
-- défaut). Module pur. Chaque réglage : {clé, défaut, min, max, pas} pour un nombre, {clé, défaut} pour un booléen,
-- {clé, défaut, {choix}} pour une liste.
local M={}
-- Plus grande position enregistrable d'un overlay ou du bouton d'édition (px) : au-delà d'un triple écran 4K (11520 de
-- large) ; l'affichage borne toujours à l'écran réel (src/overlays.lua).
M.maxX,M.maxY=16000,9000
M.schema={
 -- Général
 {'language','EN','code'},{'windowScale',0.85,0.5,1.5,0.05},{'enabled',true},{'updateCheck',true},{'volume',1.7,0,2,0.05},{'chirp',true},{'variety',true},{'raceVoice',true},{'infoGap',12,0,60,1},{'repeatGap',180,0,600,10},{'duck',true},{'duckLevel',0.85,0.1,1,0.05},
 -- Spotter
 {'spotterOn',true},{'spotterVolume',1.0,0,2,0.05},{'raceControl',true},{'sideBySide',true},{'flipSides',false},
 {'stillThere',true},{'gaps',true},{'gapEvery',2,1,5,1},{'gapDecimals',1,0,2,1},{'closingAlert',0.3,0.1,1.5,0.05},
 {'blueFlags',true},{'vscCountdown',true},{'shRadar',true},{'shAvoid',true},{'spectatorRadio',true},{'backmarkers',true},{'fasterBehind',true},{'pitExit',true},{'hazards',true},{'markers',true},{'rivalPenalties',true},
 -- 1.3.0 : anticipation, urgences, écarts en direct.
 {'anticipation',true},{'emergencies',true},{'gapEvents',true},
 {'trackLimits',true},{'drsVoice',false},{'deltaVoice',true},{'penaltiesVoice',true},{'flashVoice',true},{'aaiMessages',true},{'sec_penalties',true},{'sec_traffic',true},
 -- Ingénieur
 {'engineerOn',true},{'engineerVolume',1.0,0,2,0.05},{'pace',true},{'paceEvery',3,1,10,1},{'pushHold',true},{'positionCalls',true},{'raceCountdown',true},{'positionLive',true},{'debrief',true},
 {'fuel',true},{'fuelMargin',2.0,0,5,0.25},{'fuelReserve',1,0,3,1},{'fuelK',0.03,0.005,0.08,0.005},
 {'tyres',true},{'tyreCold',15,5,40,1},{'tyreHot',12,4,40,1},{'brakes',true},{'brakeHot',850,400,1200,10},
 {'biasDiff',180,60,400,10},{'damage',true},{'weather',true},{'wind',true},{'windMin',15,5,50,1},{'driving',true},
 {'drivingLoss',0.15,0.05,0.6,0.01},
 -- SetupLab (Beta 2.0.0, app facultative) : verdicts des tours d'essai et nouvelle version prête, hors course.
 {'setupLab',true},{'setupTrials',true},{'setupReady',true},
 -- Stratégie
 {'strategyOn',true},{'compounds',true},{'tolerance',2.0,0.5,6,0.1},{'gripFloor',94,85,99,0.5},{'tempSens',0.02,0,0.06,0.005},
 {'trafficCost',1.5,0,5,0.1},{'pitLane',22,8,60,0.5},{'warmup',1.5,0,6,0.1},{'degPrior',0.05,0.0,0.5,0.01},
 {'boxCalls',true},{'neutralBox',true},{'neutralFactor',0.55,0.2,1,0.05},{'duels',true},{'rivalPitVoice',true},{'strategyTalk',true},{'sec_stratCalls',true},
 -- Overlays : réglages communs (comme SuperHUD et AdvancedIA)
 {'overlaysOn',true},{'clickThrough',true},{'hideReplay',true},{'hidePits',false},{'hotkeys',true},
 -- Édition en jeu (1.2.0) : bouton montré quand la souris bouge, position (-1 : en haut au centre), commune aux bureaux.
 {'editButton',true},{'editorX',-1,-1,M.maxX,1},{'editorY',-1,-1,M.maxY,1},
 {'radioLines',4,1,8,1},{'followCamera',true},{'radioSeconds',10,3,30,1},
}
-- Réglages de chaque overlay (Spotter, Ingénieur, Stratégie), comme chaque bloc de SuperHUD : affiché, verrouillé,
-- position (-1 : automatique), échelle, fond (opaque, atténué à 38 %, transparent), opacité du fond et du contenu,
-- bande décorative, en-tête.
M.overlays={'spotter','engineer','strategy'}
-- Écran supposé tant que CSP ne donne pas sa taille (px).
M.screenDefault={x=1920,y=1080}
M.overlayKeys={'Show','Locked','X','Y','Scale','Background','Opacity','Content','Accent','Header'}
for _,o in ipairs(M.overlays) do
 local list={{o..'Show',true},{o..'Locked',true},{o..'X',-1,-1,M.maxX,1},{o..'Y',-1,-1,M.maxY,1},{o..'Scale',0.85,0.35,4,0.05},
  {o..'Background','solid',{'solid','ghost','transparent'}},{o..'Opacity',0.88,0,1,0.02},{o..'Content',1,0.3,1,0.05},
  {o..'Accent',false},{o..'Header',true}}
 for _,item in ipairs(list) do M.schema[#M.schema+1]=item end
end
-- Bureaux d'applications AC (1 à 4, comme SuperHUD) : chacun garde ses overlays (affichés, positions, tailles, fonds…)
-- et leurs réglages d'affichage communs ; le reste (spotter, ingénieur, voix) est commun à tous les bureaux.
M.desktopCount=4
M.desktopKeys={'overlaysOn','clickThrough','hideReplay','hidePits','radioLines','radioSeconds','followCamera'}
for _,o in ipairs(M.overlays) do for _,sfx in ipairs(M.overlayKeys) do M.desktopKeys[#M.desktopKeys+1]=o..sfx end end
M.index={}
for k=1,#M.schema do M.index[M.schema[k][1]]=M.schema[k] end
-- Fenêtre de réglages (comme AdvancedIA) : onglets en haut ; dans chaque onglet, une colonne de sections groupées,
-- chacune avec son interrupteur (master : réglage qui l'active ; nil : section toujours active, sans rien à couper).
-- gate : section d'annonces seulement ; coupée, ses options booléennes valent « non » pour le spotter, l'ingénieur et
-- la stratégie (vue effective, M.effective), sans changer les choix enregistrés. Une seule table, lue par l'interface
-- et par la vue effective : ce qui est montré coupé est ce qui se tait.
M.tabs={'home','spotter','engineer','strategy','radio','overlays','diag'}
M.roles={spotter='spotterOn',engineer='engineerOn',strategy='strategyOn'}
M.sections={
 spotter={
  {'raceControl',{
   {id='flags',master='raceControl',keys={'blueFlags','vscCountdown','aaiMessages'},gate=true},
   {id='delta',master='deltaVoice',keys={},gate=true},
   {id='drs',master='drsVoice',keys={},gate=true},
   {id='penalties',master='sec_penalties',keys={'penaltiesVoice','trackLimits','rivalPenalties'},gate=true}}},
  {'traffic',{
   {id='sides',master='sideBySide',keys={'stillThere','flipSides'},gate=true},
   -- Montrée seulement quand SuperHUD est installé (requires : M.shown).
   {id='superhudRadar',master='shRadar',keys={},gate=true,requires='superhud'},
   {id='trafficCalls',master='sec_traffic',keys={'backmarkers','fasterBehind','hazards','anticipation','flashVoice'},gate=true},
   {id='emergencies',master='emergencies',keys={},gate=true},
   -- Radio de la voiture regardée (src/spectator.lua) : active par défaut (migration 5).
   {id='spectator',master='spectatorRadio',keys={},gate=true},
   {id='pitExit',master='pitExit',keys={},gate=true},
   -- Marqueurs d'AILineStudio (Beta 2.2.0) : montrée seulement quand AILineStudio est installé.
   {id='markers',master='markers',keys={},gate=true,requires='ailinestudio'},
   {id='gaps',master='gaps',keys={'gapEvents','gapEvery','gapDecimals','closingAlert'},gate=true}}}},
 engineer={
  {'raceGroup',{
   {id='pace',master='pace',keys={'paceEvery','pushHold','positionCalls','positionLive','raceCountdown'},gate=true},
   {id='debrief',master='debrief',keys={},gate=true},
   {id='fuel',master='fuel',keys={'fuelMargin','fuelReserve','fuelK'},gate=true},
   {id='driving',master='driving',keys={'drivingLoss'},gate=true}}},
  {'carGroup',{
   {id='tyres',master='tyres',keys={'tyreCold','tyreHot'},gate=true},
   {id='brakes',master='brakes',keys={'brakeHot','biasDiff'},gate=true},
   {id='damage',master='damage',keys={},gate=true}}},
  {'conditions',{
   {id='weather',master='weather',keys={},gate=true},
   {id='wind',master='wind',keys={'windMin'},gate=true}}},
  -- Montrée seulement quand SetupLab est installé (requires : M.shown).
  {'setupGroup',{
   {id='setuplab',master='setupLab',keys={'setupTrials','setupReady'},gate=true,requires='setuplab'}}}},
 strategy={
  {'stratCalc',{
   {id='plan',keys={},custom='plan'},
   {id='model',keys={'compounds','tolerance','gripFloor','tempSens','degPrior'}},
   {id='pits',keys={'pitLane','warmup','trafficCost','neutralBox','neutralFactor'}}}},
  {'stratRadio',{
   {id='stratCalls',master='sec_stratCalls',keys={'boxCalls','duels','strategyTalk','rivalPitVoice'},gate=true}}}},
 radio={
  {'radioLevels',{
   {id='volumes',keys={'volume','spotterVolume','engineerVolume'},custom='test'},
   {id='duck',master='duck',keys={'duckLevel'}}}},
  {'radioVoice',{
   -- Beta 2.3.2 : taille du texte de la fenêtre (comme AdvancedIA), avec la langue.
   {id='languages',keys={'windowScale'},custom='languages'},
   {id='voice',keys={'chirp','variety','raceVoice'},custom='mute'},
   {id='pacing',keys={'infoGap','repeatGap'}},
   {id='log',keys={},custom='log'}}}},
 overlays={
  {'ovAll',{
   {id='desktops',keys={},custom='desktops'},
   {id='editor',master='editButton',keys={'editorX','editorY'},custom='editor'},
   {id='common',master='overlaysOn',keys={'clickThrough','hideReplay','hidePits','followCamera','radioLines','radioSeconds'},custom='overlayActions'},
   {id='hotkeys',master='hotkeys',keys={},custom='hotkeys'},
   {id='superhudAvoid',master='shAvoid',keys={},gate=true,requires='superhud'}}},
  {'ovEach',{}}},
}
-- Une section par overlay : affiché (interrupteur), puis ses autres réglages, propres au bureau courant.
for _,o in ipairs(M.overlays) do
 local keys={}
 for _,sfx in ipairs(M.overlayKeys) do if sfx~='Show' then keys[#keys+1]=o..sfx end end
 local list=M.sections.overlays[2][2]
 list[#list+1]={id='ov_'..o,master=o..'Show',keys=keys,custom='overlay',overlay=o}
end
-- Toutes les sections d'un onglet, dans l'ordre ; section par identifiant.
M.sectionsOf={}; M.sectionById={}
for tab,groups in pairs(M.sections) do
 local list={}
 for _,g in ipairs(groups) do for _,sec in ipairs(g[2]) do list[#list+1]=sec; sec.tab=tab; sec.group=g[1]; M.sectionById[sec.id]=sec end end
 M.sectionsOf[tab]=list
end
-- Réglages d'une section (interrupteur compris) : remise à zéro et nombre de réglages modifiés.
function M.sectionKeys(sec)
 if sec.all then return sec.all end
 local all={}
 if sec.master then all[1]=sec.master end
 for _,k in ipairs(sec.keys) do all[#all+1]=k end
 sec.all=all
 return all
end
-- Section montrée : sans condition, ou app facultative présente (has : {setuplab=true…}). Sections montrées d'un onglet.
function M.shown(sec,has) return sec.requires==nil or (has~=nil and has[sec.requires]==true) end
-- Réglage montré, de même : les voix de course expressives ne sont pas livrées avec l'app (sounds/race) ; sans
-- prise installée, leur interrupteur ne servirait à rien.
M.keyRequires={raceVoice='raceVoices'}
function M.keyShown(key,has)
 local need=M.keyRequires[key]
 return need==nil or (has~=nil and has[need]==true)
end
function M.shownOf(tab,has)
 local list={}
 for _,sec in ipairs(M.sectionsOf[tab] or {}) do if M.shown(sec,has) then list[#list+1]=sec end end
 return list
end
function M.sectionOn(cfg,sec) return sec.master==nil or cfg[sec.master]==true end
-- Vue effective des réglages pour la logique : lecture à travers les réglages (une écriture y va aussi) ; seules les
-- options booléennes des sections d'annonces coupées y valent « non ». Refaite après chaque changement (apply).
local gated={}
for _,tab in ipairs(M.tabs) do
 for _,sec in ipairs(M.sectionsOf[tab] or {}) do
  if sec.gate and sec.master then
   local keys={}
   for _,k in ipairs(sec.keys) do if type(M.index[k][2])=='boolean' then keys[#keys+1]=k end end
   gated[#gated+1]={master=sec.master,keys=keys}
  end
 end
end
function M.effective(cfg,eff)
 if not eff then eff=setmetatable({},{__index=cfg,__newindex=function(_,k,v) cfg[k]=v end}) end
 for _,g in ipairs(gated) do for _,k in ipairs(g.keys) do rawset(eff,k,nil) end end
 for _,g in ipairs(gated) do if cfg[g.master]~=true then for _,k in ipairs(g.keys) do rawset(eff,k,false) end end end
 return eff
end
function M.defaults()
 local t={}
 for k=1,#M.schema do local s=M.schema[k]; t[s[1]]=s[2] end
 return t
end
-- Valeur valide d'un réglage (bornée, au pas, du bon type) ou sa valeur par défaut.
function M.valid(key,value)
 local s=M.index[key]
 if not s then return nil end
 local d=s[2]
 if type(d)=='boolean' then if type(value)=='boolean' then return value end return d end
 -- Langue (Beta 2.3.0) : tout code de deux lettres majuscules (anglais, ou langue d'un pack, installé ou non : sans son
 -- pack, l'app parle anglais et propose de l'installer).
 if s[3]=='code' then return type(value)=='string' and value:match('^[A-Z][A-Z]$') and value or d end
 if type(s[3])=='table' then for _,c in ipairs(s[3]) do if c==value then return value end end return d end
 if type(value)~='number' or value~=value then return d end
 local v=math.max(s[3],math.min(s[4],value))
 -- Au pas, sans l'erreur de la virgule flottante (1,7 et non 1,7000000000000002 : une valeur par défaut reste égale
 -- à elle-même, « réglage modifié » ne s'affiche pas à tort).
 if s[5] and s[5]>0 then v=tonumber(string.format('%.10g',s[3]+math.floor((v-s[3])/s[5]+0.5)*s[5])) end
 return math.max(s[3],math.min(s[4],v))
end
-- Marge de carburant en litres, une seule règle pour la radio, les overlays et le modèle de stratégie : fuelReserve
-- tour(s) de consommation fpl plus fuelMargin litres (comme SuperHUD et SetupLab : 1 tour + 2 L par défaut).
function M.fuelMarginLitres(cfg,fpl) return (cfg.fuelMargin or 2)+(cfg.fuelReserve or 0)*(fpl or 0) end
-- Bureau jamais configuré : réglages par défaut, aucun overlay affiché (comme un bureau vide de SuperHUD).
function M.emptyDesktop()
 local t={}
 for _,k in ipairs(M.desktopKeys) do t[k]=M.index[k][2] end
 for _,o in ipairs(M.overlays) do t[o..'Show']=false end
 return t
end
-- Fenêtre de réglages en jeu enregistrée par bureau (1 à 4) : {open, x, y, w, h} ; place et taille gardées seulement
-- complètes et plausibles.
function M.loadWindows(raw)
 local out={}
 if type(raw)~='table' then return out end
 local function n(v,a,b) v=tonumber(v); if v and v==v and v>=a and v<=b then return v end return nil end
 for d=1,M.desktopCount do
  local w=raw[d] or raw[tostring(d)]
  if type(w)=='table' then
   local t={open=w.open==true}
   local x,y,ww,h=n(w.x,-M.maxX,M.maxX),n(w.y,-10000,10000),n(w.w,100,M.maxX),n(w.h,100,M.maxY)
   if x and y and ww and h then t.x,t.y,t.w,t.h=x,y,ww,h end
   out[d]=t
  end
 end
 return out
end
-- Bureaux enregistrés : une table par bureau (1 à 4), valeurs validées ; bureau absent : nil.
-- schema : version des réglages enregistrés (migration 4 : barre d'accent masquée).
function M.loadDesktops(raw,schema)
 local out={}
 if type(raw)~='table' then return out end
 local from=tonumber(schema) or 1
 for d=1,M.desktopCount do
  local page=raw[d] or raw[tostring(d)]
  if type(page)=='table' then
   local t=M.emptyDesktop()
   for _,k in ipairs(M.desktopKeys) do if page[k]~=nil then t[k]=M.valid(k,page[k]) end end
   if from<4 then for _,o in ipairs(M.overlays) do t[o..'Accent']=false end end
   out[d]=t
  end
 end
 return out
end
-- Version des réglages : les changements de valeur par défaut s'appliquent aussi aux réglages déjà enregistrés.
--   2 : DRS à la voix coupé par défaut (AdvancedIA a déjà son bip et son panneau).
--   3 : volume général 170 % et son de la voiture pendant la radio 85 % (réglages du pilote, 05/11/2026) ; seules les
--       valeurs restées aux anciens défauts (100 %, 40 %) changent : un choix fait à la main est gardé.
--   4 : barre d'accent des overlays masquée par défaut (Beta 2.0.0, comme SuperHUD ; demande du pilote, 14/11/2026) : une
--       barre restée à l'ancien défaut (affichée) est masquée, dans les réglages et dans chaque bureau.
--   5 : radio de la voiture regardée active par défaut (demande du pilote, 14/11/2026 : « que j'ai le spotter et
--       l'ingénieur de l'IA sélectionnée ») ; un réglage resté à l'ancien défaut (coupé) passe à actif.
--   6 : marge de carburant commune aux apps (décision du pilote, 14/11/2026 : comme SuperHUD et SetupLab) : un tour de
--       réserve (fuelReserve) plus 2 L ; une marge restée à l'ancien défaut (1 L) passe à 2 L.
M.version=6
function M.load(raw)
 local t=M.defaults()
 if type(raw)=='table' then
  for k in pairs(t) do if raw[k]~=nil then t[k]=M.valid(k,raw[k]) end end
  local from=tonumber(raw.schema) or (next(raw)~=nil and 1 or M.version)
  if from<2 then t.drsVoice=false end
  if from<3 then
   if math.abs(t.volume-1.0)<1e-6 then t.volume=1.7 end
   if math.abs(t.duckLevel-0.4)<1e-6 then t.duckLevel=0.85 end
  end
  if from<4 then for _,o in ipairs(M.overlays) do t[o..'Accent']=false end end
  if from<5 then t.spectatorRadio=true end
  -- Marge restée à l'ancien défaut : 2 L et un tour de réserve ; marge réglée à la main : gardée telle quelle, sans
  -- tour de réserve ajouté par-dessus (relecture du 15/11/2026). Marge absente (jamais enregistrée : défaut) ou déjà à
  -- 2 L (le nouveau défaut) : traitée comme le défaut, le tour de réserve reste (relecture du 16/11/2026).
  if from<6 then
   if raw.fuelMargin==nil or math.abs(t.fuelMargin-1.0)<1e-6 then t.fuelMargin=2.0
   elseif math.abs(t.fuelMargin-2.0)>1e-6 then t.fuelReserve=0 end
  end
 end
 t.schema=M.version
 return t
end
return M
