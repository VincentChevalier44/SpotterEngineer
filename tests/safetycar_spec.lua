-- Voiture de sécurité d'AdvancedIA classée par AC comme une voiture du plateau (course du 3 décembre 2026 : « Arrivée
-- P23 sur 22 ») : places refaites sans elle à chaque image (src/position.lua, même règle qu'AdvancedIA 2.0.7), jamais
-- voisine, en tête ni dépassée au bilan ; sans pont, places d'AC telles quelles.
local Position=require('src/position')
local Strategist=require('src/strategist')
local Debrief=require('src/debrief')
local Timing=require('src/timing')
local check=require('tests/helpers').check
local T={}
-- Plateau : places d'AC par indice (0 : le joueur), voitures de sécurité vues par le pont ; linked=false : pas de pont.
local function field(places,sc,linked)
 local F={cars={},count=0,player=0,isRace=true,started=true,trackLength=4000}
 local link={state='connected',cars=linked~=false and {} or nil}
 for i=0,#places do
  F.cars[i]={valid=true,position=places[i],laps=5,spline=0.5,pitlane=false,retired=false,finished=false,bestMs=0}
  F.count=i+1
  if link.cars then link.cars[i]={valid=true,safety=sc[i]==true} end
 end
 return F,link
end
local function positions(F) local p={} for i=0,F.count-1 do p[#p+1]=F.cars[i].position end return table.concat(p,',') end
function T.safety_car_ahead_removed_from_places()
 -- Voiture de sécurité (indice 1) P1 pour AC, joueur P6.
 local F,link=field({[0]=6,1,2,3,4,5,7},{[1]=true})
 Position.withoutSafetyCar(F,link)
 check(positions(F)=='5,0,1,2,3,4,6','places without the safety car: '..positions(F))
 check(F.cars[1].sc==true and F.cars[0].sc==false,'safety car marked, the others not')
 local ahead,behind=Position.neighbours(F,F.cars[0])
 check(ahead==5 and behind==6,'neighbours are real cars: '..tostring(ahead)..' / '..tostring(behind))
 check(Position.byPosition(F,1)==2,'leader is the first real car, not the safety car')
 F.cars[0].laps=5; F.cars[2].laps=6
 check(Strategist.behindLeader(F,F.cars[0])==1,'gap to the leader measured on the real leader')
 -- Une seconde passe sur la même image ne retire rien de plus (sa place est déjà 0).
 Position.withoutSafetyCar(F,link)
 check(positions(F)=='5,0,1,2,3,4,6','second pass changes nothing: '..positions(F))
end
function T.places_unchanged_without_safety_car_or_link()
 local F,link=field({[0]=3,1,2,4},{})
 Position.withoutSafetyCar(F,link)
 check(positions(F)=='3,1,2,4','no safety car: AC places: '..positions(F))
 F,link=field({[0]=6,1,2,3,4,5,7},{[1]=true},false)
 Position.withoutSafetyCar(F,link)
 check(positions(F)=='6,1,2,3,4,5,7' and F.cars[1].sc==false,'no bridge: AC places: '..positions(F))
end
function T.safety_car_behind_last_player_is_no_neighbour()
 -- Joueur dernier des voitures en course (P5), voiture de sécurité classée juste derrière (P6).
 local F,link=field({[0]=5,1,2,3,4,6},{[5]=true})
 Position.withoutSafetyCar(F,link)
 check(F.cars[0].position==5 and F.cars[5].position==0,'player keeps P5: '..positions(F))
 local ahead,behind=Position.neighbours(F,F.cars[0])
 check(ahead==4 and behind==nil,'nobody behind: '..tostring(ahead)..' / '..tostring(behind))
end
function T.safety_car_never_an_overtake_in_debrief()
 local t=Timing.new()
 local F,link=field({[0]=2,1,3},{[1]=true})
 local prog={[0]=3.50,[1]=3.52,[2]=3.40}
 local st=Debrief.new()
 local now=0
 local function frame()
  now=now+0.05
  for i=0,2 do F.cars[i].position=({[0]=2,1,3})[i]; Timing.update(t,i,prog[i]%1,math.floor(prog[i]),now,true,false) end
  Position.withoutSafetyCar(F,link); Debrief.step(st,F,t)
 end
 frame(); frame()
 check(st.grid==1,'grid without the safety car: '..st.grid)
 -- Le joueur passe la voiture de sécurité, puis elle le repasse : rien.
 prog[0]=3.56; frame(); prog[1]=3.60; frame()
 check(st.made==0 and st.lost==0,'safety car passes not counted: '..st.made..' / '..st.lost)
 -- Une vraie voiture qui le passe compte toujours.
 prog[2]=3.62; frame()
 check(st.lost==1,'real car passing still counted: '..st.lost)
end
return T
