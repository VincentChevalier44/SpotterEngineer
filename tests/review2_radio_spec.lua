-- Revue de la radio (16/11/2026) : annonce de priorité 1 coupée par un côte à côte puis redite jusqu'au bout, conseil
-- du dernier tour dit par le spotter dans sa voix, annonce chassée d'une file pleine.
local Voice=require('src/voice')
local Say=require('src/say')
local Catalog=require('src/catalog')
local Position=require('src/position')
local Timing=require('src/timing')
local T={}
local check=require('tests/helpers').check
-- Radio sur une horloge en centièmes (pas de dérive) : chaque clip dure 0,6 s, « long » 1,6 s ; journal des sons.
local function radio()
 local clock={t=0}
 local log={}
 local port={play=function(p) log[#log+1]='play '..p; return {p=p,stop=clock.t+(p=='long' and 1.6 or 0.6)} end,
  playing=function(h) return clock.t<h.stop end,
  stop=function(h) if clock.t<h.stop then log[#log+1]='stop '..h.p end end}
 local v=Voice.new(port)
 local function run(to) while clock.t<to-1e-9 do clock.t=math.floor((clock.t+0.05)*100+0.5)/100; Voice.step(v,clock.t) end end
 return v,clock,run,log
end
local function count(log,line) local n=0; for _,l in ipairs(log) do if l==line then n=n+1 end end; return n end
-- Une annonce de priorité 1 qui n'est pas d'un instant (« Box, box, ce tour-ci », drapeau rouge), coupée par un côte à
-- côte avant d'être entendue : le côte à côte d'abord, puis l'annonce coupée redite jusqu'au bout (avant : reprise dans
-- la même image grâce à son heure plus ancienne, coupée de nouveau, abandonnée, jamais entendue).
local function cutByCarLeft(key,role)
 local v,clock,run,log=radio()
 Voice.say(v,{key=key,role=role,prio=1,clips={'long'},text=key,ttl=20},clock.t); run(0.3)
 check(not v.done[key],key..': not heard yet when cut')
 Voice.say(v,{key='side:left',role='spotter',prio=1,clips={'carLeft'},text='Voiture à gauche.',ttl=1.5,once=true},clock.t); run(10)
 local all=table.concat(log,' | ')
 check(v.done[key],key..': cut call heard to the end after the side call: '..all)
 check(v.done['side:left'],key..': side call heard: '..all)
 check(count(log,'play long')==2 and count(log,'stop long')==1,key..': cut once, replayed once to the end: '..all)
 local side,second=nil,nil
 for k,l in ipairs(log) do if l=='play carLeft' then side=side or k elseif l=='play long' and k>1 then second=k end end
 check(side and second and side<second,key..': side call first, then the replay: '..all)
end
function T.box_this_lap_cut_by_side_call_is_heard()
 cutByCarLeft('box','engineer')
end
function T.red_flag_cut_by_side_call_is_heard()
 cutByCarLeft('red','spotter')
end
-- Dernier tour avec la voiture devant à moins de 1,2 s : « Dernier tour ! Tu es P3. Il est à portée, donne tout ! » dit
-- par le spotter, tout dans sa voix (lastReach commun : copie féminine dans F/), aucune erreur du mode strict.
function T.last_lap_reach_said_in_the_spotter_voice()
 local F={player=1,count=3,cars={[0]={valid=true,position=2},[1]={valid=true,position=3},[2]={valid=true,position=4}}}
 local ctx={F=F,timing={},now=100}
 local gap=Timing.gap
 Timing.gap=function(_,ahead,behind) if ahead==0 and behind==1 then return 0.9,0 end return 5,0 end
 local ok,extra=pcall(Position.lastLapParts,ctx)
 Timing.gap=gap
 check(ok,tostring(extra))
 check(extra and extra[2]=='lastReach','advice: within reach: '..tostring(extra and extra[2]))
 check(Catalog.isShared.lastReach,'lastReach shared by both roles')
 for _,lang in ipairs(Catalog.languages) do
  local clips={}
  local port={play=function(p) clips[#clips+1]=p; return {p=p} end,playing=function() return false end,stop=function() end}
  local v=Voice.new(port)
  local files={}
  Catalog.eachFile(function(rel) files[rel]=true end)
  local s=Say.new(v,files,'vox',lang); s.vary=false
  local parts={'lastLap'}; for k=1,#extra do parts[#parts+1]=extra[k] end
  local said,err=pcall(Say.say,s,'spotter','panel:white',3,parts,0,{ttl=6,cooldown=30})
  check(said and err,lang..': said by the spotter: '..tostring(err))
  for t=0,10 do Voice.step(v,t*0.1) end
  check(#clips==3,lang..': three clips: '..table.concat(clips,' '))
  for _,p in ipairs(clips) do
   local name=p:match('[^/]+$')
   local own=p:find('/'..lang..'/'..Catalog.femaleDir,1,true)
   if not own then for _,id in ipairs(Catalog.spotterOnly) do if Catalog.clips[id][lang]==name then own=true end end end
   check(own,lang..': spotter voice for every clip: '..p)
  end
  check(clips[3]=='vox/'..lang..'/'..Catalog.femaleDir..Catalog.clips.lastReach[lang],lang..': female copy of lastReach: '..tostring(clips[3]))
 end
end
-- File pleine : l'annonce chassée n'a jamais été dite, le délai de sa clé ne compte pas (redite dès que vraie) et le
-- journal le sait ; une annonce reprise après une coupure (déjà en partie dite) garde le sien.
function T.evicted_call_keeps_no_cooldown()
 local v=Voice.new({play=function() return {} end,playing=function() return true end,stop=function() end})
 local seen={}
 v.onEvent=function(kind,item) seen[#seen+1]=kind..':'..tostring(item.key) end
 for i=1,12 do check(Voice.say(v,{key='i'..i,role='engineer',prio=5,text='i'..i,ttl=30,cooldown=60},0),'queued '..i) end
 check(Voice.say(v,{key='safety',role='spotter',prio=2,text='s',ttl=5},1),'more urgent call takes a place')
 check(#v.queue==12 and v.last.i1==nil,'oldest least urgent evicted, its cooldown cleared: '..tostring(v.last.i1))
 check(table.concat(seen,' '):find('evicted:i1',1,true),'evicted event: '..table.concat(seen,' '))
 check(Voice.refused(v,'engineer','i1',60,2)==false,'evicted call not refused by its cooldown')
 check(v.last.i2==0,'other calls keep their cooldown')
 -- Annonce reprise (replay) chassée : en partie dite, son délai compte.
 local v2=Voice.new({play=function() return {} end,playing=function() return true end,stop=function() end})
 for i=1,12 do Voice.say(v2,{key='r'..i,role='engineer',prio=3,text='r'..i,ttl=30,cooldown=60},0) end
 v2.queue[1].replay=true
 Voice.say(v2,{key='new',role='engineer',prio=3,text='n',ttl=30},1)
 check(v2.last.r1==0,'evicted replay keeps its cooldown: '..tostring(v2.last.r1))
end
return T
