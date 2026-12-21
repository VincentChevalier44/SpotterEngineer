-- Depuis la racine : luajit tests/regression_relecture.lua
-- Écarts restants de la relecture adversariale du 20/12/2026 (REV-07, REV-13, REV-19, REV-20), corrigés le 21/12/2026.
-- Modules métier réels, horloge et port audio simulés : aucun accès au jeu ni au disque.
local Compounds=require('src/compounds')
local StratData=require('src/stratdata')
local Engineer=require('src/engineer')
local Side=require('src/side')
local Voice=require('src/voice')
local Say=require('src/say')
local passed=0
local function test(name,fn)
 local ok,err=pcall(fn)
 assert(ok,name..' - '..tostring(err))
 passed=passed+1
end

-- REV-20 : « All Terrain » contient « rain » sans être une gomme pluie ; les vrais noms gardent leur genre.
test('genre des gommes par mots',function()
 local cases={{'AT','All Terrain','dry'},{'X','Terrain Sport','dry'},{'X','Train','dry'},{'X','Between','dry'},
  {'I','Intermediate','inter'},{'INT','','inter'},{'X','Intermediates','inter'},
  {'W','Wet','wet'},{'WET','','wet'},{'R','Rain','wet'},{'RAIN','','wet'},{'X','Full Wet','wet'},{'X','FullWet','wet'},
  {'X','fullwet','wet'},{'X','wet_tyres','wet'},{'X','Michelin Pilot Sport Rain','wet'},{'P','Pluie','wet'},
  {'S','Soft','dry'},{'M','Medium','dry'},{'C3','C3','dry'},{nil,nil,'dry'}}
 for _,c in ipairs(cases) do
  local kind=Compounds.kind(c[1],c[2])
  assert(kind==c[3],tostring(c[2])..' : '..kind..' au lieu de '..c[3])
 end
 assert(Compounds.spoken('AT','All Terrain')=='tyreOther')
 assert(Compounds.spoken('W','Wet')=='tyreWet')
end)

-- REV-13 : âge physique du train depuis la grille, premier passage non mesuré compris ; relevé pris en route et tours
-- sautés : comme avant.
test('âge des pneus depuis le départ',function()
 local function at(d,lap,km,more)
  local s={now=lap*100,road=30,laps=lap,lapTime=100,kmF=km,kmR=km,fuel=50-2.5*lap,compound=0,valid=true}
  for k,v in pairs(more or {}) do s[k]=v end
  StratData.update(d,s)
 end
 local d=StratData.new()
 for lap=0,4 do at(d,lap,0.1*lap) end
 assert(d.tyreAge==4,'âge '..d.tyreAge)
 -- Pris en route (app chargée en piste) : premier tour jamais compté, comme avant.
 local j=StratData.new()
 for lap=3,7 do at(j,lap,0.1*lap,{joined=true}) end
 assert(j.tyreAge==3,'pris en route '..j.tyreAge)
 -- Tours sautés (app coupée) : âge inchangé, un changement de pneus a pu passer inaperçu ; le passage suivant non plus.
 at(d,7,0.7); at(d,8,0.8)
 assert(d.tyreAge==4,'tours sautés '..d.tyreAge)
 at(d,9,0.9)
 assert(d.tyreAge==5,'mesure reprise '..d.tyreAge)
 -- Changement de pneus : l'âge repart de zéro.
 StratData.update(d,{now=950,road=30,laps=9,lapTime=100,kmF=0,kmR=0,fuel=30,compound=0,valid=true,pit=true})
 assert(d.tyreAge==0,'train neuf '..d.tyreAge)
 -- Roues illisibles au premier passage : rien n'est compté.
 local e=StratData.new()
 StratData.update(e,{now=0,road=30,laps=3,lapTime=100,kmF=0.3,kmR=0.3,fuel=40,compound=0,valid=true})
 StratData.update(e,{now=100,road=30,laps=4,lapTime=100,kmF=0.4,kmR=0.4,fuel=37,compound=0,valid=true,wheelsValid=false})
 assert(e.tyreAge==0,'roues illisibles '..e.tyreAge)
end)

-- REV-19 : une tendance revenue après une longue absence est de nouveau confirmée CROSS_HOLD s (60 s).
test('bascule météo confirmée après une longue absence',function()
 local wx=Side.new()
 -- stamp : horloge d'AdvancedIA, qui change à chaque écriture (une clé figée vieillit, src/side.lua).
 local stamp=0
 local function wet(next) stamp=stamp+1; return 'v=1;trend=wetting;eta=300;next='..next..';forecast=rain;forecastIn=200;rain=0.1;wet=0.1;stamp='..stamp end
 local ctx={link={d={wet=false}},side=wx,cfg={weather=true},F={rain=0,grip=1,wetness=0}}
 local e=Engineer.new(); ctx.voice=Voice.new({}); ctx.say=Say.new(ctx.voice,{},'vox','EN')
 local function observe(at,text)
  wx.now=at
  Side.feed(wx,'weather',text,at)
  ctx.now,ctx.real=at,at
  Engineer.weather(e,ctx)
 end
 observe(0,nil)
 observe(1,wet('wet'))
 observe(11,wet('none'))
 observe(120,wet('none'))
 observe(121,wet('wet'))
 assert(#ctx.voice.queue==0,'annonce immédiate au retour')
 -- Relevés continus (une image toutes les 5 s suffit : absence comptée au-delà de 30 s).
 for at=125,175,5 do observe(at,wet('wet')) end
 observe(180,wet('wet'))
 assert(#ctx.voice.queue==0,'annonce après 59 s')
 observe(181,wet('wet'))
 assert(#ctx.voice.queue==1 and ctx.voice.queue[1].key=='rain','annonce après 60 s')
 -- Absence brève (moins de 30 s) : la confirmation déjà acquise est gardée.
 local w2=Side.new()
 local c2={link={d={wet=false}},side=w2,cfg={weather=true},F={rain=0,grip=1,wetness=0}}
 local e2=Engineer.new(); c2.voice=Voice.new({}); c2.say=Say.new(c2.voice,{},'vox','EN')
 local function look(at,text) w2.now=at; Side.feed(w2,'weather',text,at); c2.now,c2.real=at,at; Engineer.weather(e2,c2) end
 look(0,nil); look(1,wet('wet')); look(20,wet('wet')); look(30,wet('none')); look(45,wet('wet'))
 for at=50,60,5 do look(at,wet('wet')) end
 assert(#c2.voice.queue==0,'trop tôt')
 look(62,wet('wet'))
 assert(#c2.voice.queue==1,'coupure brève sans nouvelle attente')
 -- Relevés espacés (plus de 30 s entre deux lectures) sans absence observée : la confirmation n'est pas reprise.
 local w3=Side.new()
 local c3={link={d={wet=false}},side=w3,cfg={weather=true},F={rain=0,grip=1,wetness=0}}
 local e3=Engineer.new(); c3.voice=Voice.new({}); c3.say=Say.new(c3.voice,{},'vox','EN')
 local function read(at,text)
  w3.now=at; Side.feed(w3,'weather',text,at); c3.now,c3.real=at,at; Engineer.weather(e3,c3)
 end
 read(0,nil); read(1,wet('wet')); read(30,wet('wet')); read(62,wet('wet'))
 assert(#c3.voice.queue==1,'relevés espacés : annonce après 60 s')
end)

-- REV-07 : un mot ou un nombre qui ne démarre pas arrête la phrase ; le signal radio reste facultatif.
local function radio(failing)
 local played={}
 local port={play=function(path)
  if failing[path] then return nil end
  played[#played+1]=path; return {path=path}
 end,stop=function() end,playing=function() return false end}
 local v=Voice.new(port)
 return v,played
end
test('phrase arrêtée sur un nombre manquant',function()
 local v,played=radio({['b.wav']=true})
 assert(Voice.say(v,{key='gap',role='spotter',prio=2,clips={'a.wav','b.wav','c.wav'},text='Écart devant 3,0 s, en approche'},0))
 for k=0,4 do Voice.step(v,k*0.2) end
 assert(#played==1 and played[1]=='a.wav','clips lus : '..table.concat(played,' + '))
 assert(not v.done.gap,'jamais comptée comme entendue')
 local entry=v.log[#v.log]
 assert(entry.spoken==false and entry.incomplete==true,'ligne de radio écrite et marquée incomplète')
end)
test('premier mot manquant : écrite seulement',function()
 local v,played=radio({['a.wav']=true})
 assert(Voice.say(v,{key='gap',role='spotter',prio=2,clips={'a.wav','b.wav'},text='Écart'},0))
 for k=0,4 do Voice.step(v,k*0.2) end
 assert(#played==0,'aucun clip lu : '..table.concat(played,' + '))
 assert(v.log[#v.log].spoken==false)
end)
test('signal radio manquant : phrase dite',function()
 local v,played=radio({['chirp.wav']=true})
 assert(Voice.say(v,{key='info',role='engineer',prio=3,clips={'a.wav','b.wav'},text='Info',chirp='chirp.wav'},0))
 for k=0,4 do Voice.step(v,k*0.2) end
 assert(#played==2 and played[1]=='a.wav' and played[2]=='b.wav','clips lus : '..table.concat(played,' + '))
 assert(v.done.info and v.log[#v.log].spoken==true)
end)
-- Publication de Beta 2.3.2 : les voix de course expressives ne sont pas livrées ; leur interrupteur n'est montré
-- qu'avec au moins une prise installée (sounds/race/<langue>/<rôle>/*.mp3).
test('voix expressives : réglage montré seulement avec des prises',function()
 local Config=require('src/config')
 local scan=io.scanDir
 local function port(tree)
  io.scanDir=function(dir,_,cb) for _,name in ipairs(tree[dir] or {}) do cb(name,{isDirectory=false}) end end
  package.loaded['src/port']=nil
  local P=require('src/port')
  local found=P.hasRaceVoices('app')
  io.scanDir=scan; package.loaded['src/port']=nil
  return found
 end
 assert(port({})==false,'aucun dossier sounds/race')
 assert(port({['app/sounds/race']={'FR'},['app/sounds/race/FR/spotter']={'notes.txt'}})==false,'aucune prise mp3')
 assert(port({['app/sounds/race']={'FR'},['app/sounds/race/FR/engineer']={'push.mp3'}})==true,'une prise')
 assert(Config.keyShown('raceVoice',{})==false and Config.keyShown('raceVoice',nil)==false,'sans prise : masqué')
 assert(Config.keyShown('raceVoice',{raceVoices=true})==true,'avec prises : montré')
 assert(Config.keyShown('chirp',{})==true and Config.keyShown('variety',nil)==true,'autres réglages toujours montrés')
end)
print('relecture: '..passed..' tests passed')
