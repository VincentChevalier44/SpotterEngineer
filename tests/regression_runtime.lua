local oldIO=dofile('tests/game_host.lua')


local checks=0
local function check(value,msg) assert(value,msg);checks=checks+1 end
local function frames(count)
 for _=1,count do tick(t+.05,.05) end
end
local seen=0
local warmed=0
Port.warm=function() warmed=warmed+1 end
local enumerate=Catalog.eachFile
Catalog.eachFile=function(...) seen=seen+1;return enumerate(...) end
incoming={schema=6,updateCheck=false,chirp=false,variety=false,language='EN'}
-- Les fichiers de course sont facultatifs. Le test de voix les utilise seulement
-- si le pack de base, la prise et la préférence sont tous disponibles.
io.scanDir=function(path,_,cb)
 if path:find('/sounds/race/EN/spotter',1,true) then cb('go.mp3');cb('go-2.mp3') end
 if path:find('/sounds/race/EN/engineer',1,true) then cb('boxThisLap.mp3') end
end
start()
check(warmed==1,'liste des sons prête avant la première image')
frames(5)
check(a.active and a.link.state=='connected','connexion')
check(warmed==1,'préchauffage unique au démarrage')
a.updatePort.beforeCopy()
frames(2)
check(warmed==2,'préchargement restauré après libération des fichiers')
local n=seen
for i=1,60 do a.set('spotterX',i);a.set('spotterY',i) end
check(seen==n,'pas de parcours du catalogue pendant le déplacement')
V.stop(v); a.test('spotter')
check(v.queue[1].clips[1]:match('/spotter/go%.mp3$'),'départ expressif')
V.stop(v); a.set('raceVoice',false);a.test('spotter')
check(v.queue[1].clips[1]:find('/vox/EN/',1,true),'retour à la voix de base')
V.stop(v); a.set('raceVoice',true);a.test('engineer')
check(v.queue[1].clips[1]:match('/engineer/boxThisLap%.mp3$'),'ingénieur expressif')
check(v.queue[1].kind=='test' and v.queue[1].text:find(require('src/lang').t.home.test,1,true),'essai identifié')
V.step(v,a.radioNow)
check(v.current and v.current.key=='test:engineer','lecture du test')
V.say(v,{role='spotter',prio=2,key='urgent',clips={'danger'},text='Freine'},a.radioNow)
V.step(v,a.radioNow+.35)
check(v.current and v.current.key=='urgent' and #v.queue==0,'une alerte coupe le test sans redite')
check(v.heard.boxThisLap==nil,'les essais ne masquent jamais un ordre à venir')
V.stop(v)
-- Journal de session (essai du 23/12/2026) : reprise après une coupure et phrase arrêtée en cours, notées.
do
 local m=#logs
 v.onEvent('replay',{key='gaps'}); v.onEvent('stopped',{key='side:stillLeft'},'cancel'); v.onEvent('stopped',{key='hazard'},'obsolete')
 check(#logs==m+3 and logs[m+1]:find('radio reprise après coupure : gaps',1,true) and logs[m+2]:find('radio arrêtée en cours (annulée) : side:stillLeft',1,true)
  and logs[m+3]:find('radio arrêtée en cours (plus valable) : hazard',1,true),'reprise et arrêt au journal')
 for k=#logs,m+1,-1 do logs[k]=nil end
end
-- Une tentative d'enregistrement perdue ne consomme pas la demande.
a.set('volume',1.3);failSave=true;frames(24)
check(writes>=1 and not saved,'échec simulé')
failSave=false;frames(24)
check(saved and saved.volume==1.3,'nouvelle tentative')
Port.settingsFailed=true
local c=addcar(1,30,.6,160)
sim.focusedCar=1;frames(1)
check(F.me.wheelsValid and F.view.wheelsValid,'quatre roues')
me.wheels[3]=nil;c.wheels[1]=nil
frames(1)
check(not F.me.wheelsValid and not F.view.wheelsValid,'mesure partielle rejetée')
for k=1,4 do
 check(F.me.tyres[k].core==0 and F.me.brakes[k]==0 and F.me.tyres[k].wear==0 and not F.me.tyres[k].blown,'relevé du joueur nettoyé')
 check(F.view.tyres[k].core==0 and F.view.brakes[k]==0,'relevé caméra nettoyé')
end
me.wheels[3]=me.wheels[0];c.wheels[1]=c.wheels[0];frames(1)
check(F.me.wheelsValid and F.view.wheelsValid,'retour des roues')
-- Un changement de voiture d'une fraction de seconde ne remet pas la séance à zéro.
for k=1,4 do frames(24);me.lapCount=me.lapCount+1;me.fuel=me.fuel-2 end
frames(10)
local learned=a.engineer.strategist.data
local count=learned.measured
check(count and count>0,'consommation apprise')
c.lapCount=1;c.isUserControlled=true;me.isUserControlled=false
frames(12);check(not a.active,'changement non confirmé')
me.isUserControlled=true;c.isUserControlled=false
frames(2)
check(a.active and a.engineer.strategist.data==learned and learned.measured==count,'mesures du joueur conservées')
local function logCount(key)
 local n=0
 for _,l in ipairs(logs) do if l:find(key,1,true) then n=n+1 end end
 return n
end
check(logCount('séance 0 :')==1,'une seule séance')
-- Pause réelle, liaison explicitement fermée, puis nouvelle mesure sur données valides.
local planKey=require('src/strategist').pitplanKey
local originalPlan=shared[planKey]
sim.isPaused=true;frames(50)
check(not a.active and shared[planKey]==originalPlan and not a.engineer.strategist.suspended,'plan figé en pause')
sim.isPaused=false;frames(2)
a.emergency.stranded=true;me.speedKmh=0;hello.closed=true;frames(1)
check(a.emergency.stranded and a.updateStopped==false,'pas d’installation après coupure de la liaison')
check(not a.active and not V.busy(v) and a.engineer.strategist.suspended,'fermeture explicite')
local guard=captured(script.update,'updateTick')
local stopped=captured(guard,'stoppedNow')
check(stopped()==false,'arrêt en piste')
hello.closed=false;me.speedKmh=110;frames(20)
check(a.active and a.engineer.strategist.suspended==false,'reprise de la stratégie')
local simReader=ac.getSim
ac.getSim=function()return nil end;frames(3)
check(not a.active and not F.valid and a.engineer.strategist.suspended,'pas de télémétrie')
ac.getSim=simReader;frames(1)
check(a.active and F.valid,'retour des données')
check(a.errors.count==0,a.errors.last)
-- Un pack demandé mais absent laisse fonctionner la même voix anglaise.
a.set('language','IT')
V.reset(v);a.test('spotter')
local pending=v.queue[1]
a.set('volume',1.2)
check(pending and pending==v.queue[1] and pending.clips[1]:find('/EN/',1,true),'repli anglais stable')
V.step(v,a.radioNow)
local running=v.handle
local released=0
local release=Port.release
Port.release=function() released=released+1; release() end
quit()
Port.release=release
check(running and running.stopped and released>0 and not V.busy(v),'restitution des événements au rechargement')
-- Les réglages illisibles sont préservés au repos et remplacés seulement sur action.
incoming={schema=6,enabled=false,updateCheck=false};writes=0;saved=nil
local previousWarm=warmed
start();frames(25);check(writes==0,'réglages illisibles protégés')
check(warmed==previousWarm,'aucun préchargement si désactivé')
a.clearDesktop();frames(24)
check(writes==1 and saved.desktops~=nil,'modification explicite du bureau')
-- Aucune validation de démarrage sur dix appels sans télémétrie.
local confirmed=0
a.updatePort.ready=true
a.updatePort.bootOk=function()confirmed=confirmed+1 end
local draw=captured(script.SPE__MAIN,'window')
local function noop() end
ac.getSim=function() return nil end
frames(1)
for _=1,3 do draw(noop) end
frames(15);check(confirmed==0,'démarrage non confirmé sans données')
ac.getSim=simReader;frames(11)
check(confirmed==1,'démarrage confirmé sur données valides')
check(a.errors.count==0,a.errors.last)
io=oldIO
print('runtime: '..checks..' checks passed')
