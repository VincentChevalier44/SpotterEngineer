-- Tests isolés du lecteur avec des événements CSP factices. Aucune sortie sonore réelle.
local normalIO=io
local time=0
local checks=0
local function check(x,msg) assert(x,msg); checks=checks+1 end
os.preciseClock=function()return time end
local channel,opened,events={},{},{}
local noLoad,noStart,invalid={},{},{}
local function create(opt)
 local path=opt.filename
 opened[path]=(opened[path] or 0)+1
 if noLoad[path] then return nil end
 local e={path=path}
 events[#events+1]=e
 function e:start()
  if noStart[self.path] then return false end
  self.playing=not invalid[self.path]
 end
 function e:stop() self.playing=false end
 function e:dispose() check(not self.disposed,'double libération'); self.disposed=true end
 function e:isPlaying() return self.playing end
 function e:isValid() return not invalid[self.path] end
 return e
end
ac={AudioEvent={fromFile=create},getAudioVolume=function(ch,i) return ch=='wind' and .6 or .9 end,
 setAudioVolume=function(ch,v,i)channel[i..ch]=v end}
local list={}
io={scanDir=function(dir,_,cb)for _,name in ipairs(list[dir] or {}) do cb(name,{}) end end}
local P=require('src/port')
local V=require('src/voice')
local S=require('src/say')
local C=require('src/catalog')
local bank='app/sounds/race/EN/'
local sroot=bank..'spotter/'
local eroot=bank..'engineer/'
local original='app/vox/EN/'..C.clips.go.EN
list[sroot:sub(1,-2)]={'go-2.mp3','go.mp3','red.mp3','raceDone.mp3','notAClip.mp3','boxThisLap.mp3','push.mp3',
 'lastLap.mp3','lastSafe.mp3','lastReach.mp3','lastDefend.mp3','escaping.mp3','pullingAway.mp3','point.mp3',
 'stoppedAhead.mp3','onLeft.mp3'}
list[eroot:sub(1,-2)]={'boxThisLap.mp3','go.mp3','debriefWin.mp3','posReach.mp3','push.mp3',
 'liftCoast.mp3','point.mp3','goodPace_b.mp3','goodPace_c.mp3'}
local files={}
C.eachFile(function(rel) files[rel]=true end,{'EN'})
local race=P.raceFiles('app','EN',files)
check(race.spotter.go[1]==sroot..'go.mp3' and race.spotter.go[2]==sroot..'go-2.mp3','ordre des prises')
check(not race.spotter.notAClip and not race.spotter.push and not race.engineer.go,'identifiants et rôles')
check(race.engineer.boxThisLap and race.spotter.red,'partagés')
local hot={}
local warm=P.warm
P.warm=function(paths) for _,path in ipairs(paths) do hot[path]=true end end
P.warmRadio('app','EN',files,race,'tone')
P.warm=warm
check(hot[sroot..'go.mp3'] and hot[sroot..'go-2.mp3'] and not hot[original],'départs préchargés sans doublon')
check(hot['app/vox/EN/'..C.clips.boxThisLap.EN] and hot[eroot..'boxThisLap.mp3'] and hot.tone,'ordre composé et appel court')
noLoad[sroot..'go.mp3']=true
P.warm({sroot..'go.mp3'});P.warmStep()
check(opened[original]==1,'préchargement du repli si la prise est illisible')
noLoad[sroot..'go.mp3']=nil
P.release()
-- La dernière case est rechargée même si elle est consommée immédiatement.
P.warm({'left','right','left'});P.warmStep()
local h=P.prepare('left',1)
P.stop(h)
P.warm({'middle','middle','left'});P.warmStep();P.warmStep()
check(opened.left==2 and opened.right==1 and opened.middle==1,'file sans trous ni doublons')
P.release()
for _,ev in ipairs(events) do check(ev.disposed,'libération du préchargement') end
-- Trois modes d'échec avant le premier échantillon de voix. Repli unique sur le pack.
local main=race.spotter.go[1]
for _,failure in ipairs({noLoad,noStart,invalid}) do
 failure[main]=true
 local clip=P.play(main,.72)
 check(clip and P.playing(clip) and clip.ev.path==original and clip.ev.volume==.72,'retour au clip original')
 clip.ev.playing=false;time=time+1
 check(not P.playing(clip),'pas de répétition après la fin')
 P.stop(clip)
 failure[main]=nil
end
noStart[main]=true;noStart[original]=true
check(P.play(main,1)==nil,'double échec sans lecture fantôme')
noStart[main]=nil;noStart[original]=nil
local v=V.new({play=P.play,prepare=P.prepare,start=P.start,playing=P.playing,stop=P.stop})
local say=S.new(v,files,'app/vox','EN')
say.race=race;say.vary=true
local function clips(role,parts)
 V.stop(v)
 check(S.say(say,role,'test',1,parts,time,{fresh=true}),'appel en file')
 return v.queue[1].clips
end
check(clips('spotter',{'go'})[1]==main,'premier départ')
check(clips('spotter',{'go'})[1]==sroot..'go-2.mp3','départ différent')
say.vary=false
check(clips('spotter',{'go'})[1]==main,'prise fixe sans variantes')
check(clips('engineer',{'boxThisLap',{text='info'}})[1]==eroot..'boxThisLap.mp3','note silencieuse')
check(clips('engineer',{'boxThisLap','fitTyres','tyreC1'})[1]:find('/vox/EN/',1,true),'phrase incomplète dans la même voix')
local endRace=clips('engineer',{{n=3},'placesGained','debriefWin'})
check(endRace[#endRace]==eroot..'debriefWin.mp3','conclusion autonome après le résultat')
local chase=clips('engineer',{{pos=7},'posReach'})
check(#chase==2 and chase[1]:find('/vox/EN/',1,true) and chase[2]==eroot..'posReach.mp3','position puis conseil autonome')
local flag=clips('spotter',{'raceDone',{pos=7}})
check(#flag==2 and flag[1]==sroot..'raceDone.mp3' and flag[2]:find('/vox/EN/F/',1,true),'drapeau puis position du spotter')
for _,id in ipairs({'lastSafe','lastReach','lastDefend'}) do
 local last=clips('spotter',{'lastLap',{pos=7},id})
 check(#last==3 and last[1]==sroot..'lastLap.mp3' and last[2]==flag[2] and last[3]==sroot..id..'.mp3','dernier tour avec position et '..id)
end
local lastSafe=race.spotter.lastSafe
race.spotter.lastSafe=nil
check(clips('spotter',{'lastLap',{pos=7},'lastSafe'})[1]:find('/vox/EN/',1,true),'conseil manquant, dernier tour homogène')
race.spotter.lastSafe=lastSafe
check(clips('spotter',{'passRight','stoppedAhead','onLeft'})[2]:find('/vox/EN/',1,true),'ordre directionnel incomplet, danger homogène')
-- L'index de chaque commentaire dépend du nombre réel de clips du nombre qui le précède.
local function compare(role,parts,ids)
 say.race=nil
 local base=clips(role,parts)
 local text,sense=v.queue[1].text,v.queue[1].sense
 say.race=race
 local live=clips(role,parts)
 check(#base==#live and v.queue[1].text==text and v.queue[1].sense==sense,'texte et sens inchangés')
 local seen=0
 for k,path in ipairs(base) do
  local expected=ids[path]
  if expected then seen=seen+1 end
  check(live[k]==(expected or path),'prise au bon emplacement '..path)
 end
 check(seen>0,'consigne autonome remplacée')
end
local function originalPath(id) return 'app/vox/EN/'..C.clips[id].EN end
local gapTakes={[originalPath('escaping')]=sroot..'escaping.mp3',[originalPath('pullingAway')]=sroot..'pullingAway.mp3'}
for _,ahead in ipairs({{n=2.3,dec=1,unit='s'},{n=1.07,dec=2,unit='s'},{n=123,dec=1,unit='s'}}) do
 compare('spotter',{'gapAhead',ahead,'escaping','andBehind',{n=3.1,dec=1,unit='s'},'pullingAway'},gapTakes)
end
files['EN/'..C.secondsFile(31)]=nil
compare('spotter',{'gapBehind',{n=3.1,dec=1,unit='s'},'pullingAway'},gapTakes)
files['EN/'..C.secondsFile(31)]=true
compare('engineer',{'liftCoast','fuelTarget','minus',{n=.6,dec=1},'laps'},{[originalPath('liftCoast')]=eroot..'liftCoast.mp3'})
say.vary=true; say.random=function(n) return n end
V.stop(v)
check(S.say(say,'engineer','target',5,{'goodPace'},time,{tone='motivating'}) and
 v.queue[1].clips[1]==eroot..'goodPace_c.mp3' and v.queue[1].sense=='goodPace','prise motivante et sens de base')
check(clips('engineer',{'goodPace'})[1]==eroot..'goodPace_b.mp3','variante neutre après le ton motivant')
say.race=nil
check(clips('spotter',{'go'})[1]==original,'préférence désactivée')
files['EN/'..C.clips.go.EN]=nil
check(not P.raceFiles('app','EN',files).spotter.go,'pas de substitution sans original')
V.stop(v);P.release()
for _,e in ipairs(events) do check(e.disposed,'aucun événement audio abandonné') end
check(P.duckCar(5,.5) and channel['5wind']==.3 and channel['5engine']==.45,'atténuation par canal')
check(P.duckCar(-1,1) and channel['5wind']==.6 and channel['5engine']==.9,'restitution sans voiture')
check(P.duckCar(3,.25) and P.duckCar(1,.5) and channel['3wind']==.6,'changement de voiture')
-- Même gestion du journal si write renvoie un échec au lieu de lever une erreur.
local log,fail='',true
ac.FolderID={Logs=2};ac.getFolder=function()return 'memory' end
io.fileExists=function()return false end
io.open=function()
 return {write=function(f,s) if fail then return nil,'quota' end;log=log..s;return f end,close=function()return true end}
end
check(P.journalOpen(),'journal disponible')
check(P.journalWrite('première ligne\n') and not P.journalFlush(),'erreur écriture')
fail=false
P.journalWrite('seconde ligne\n')
check(P.journalFlush() and P.journalFlush() and log=='première ligne\nseconde ligne\n','journal réessayé sans perte ni doublon')
io=normalIO
print('audio: '..checks..' checks passed')
