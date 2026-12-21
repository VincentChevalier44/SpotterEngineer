-- Contrôle indépendant du coût sur usure linéaire et carburant de départ suffisant.
-- On énumère tous les relais qui respectent la durée de vie du pneu.
local total=0
local S=require('src/strategy')
local function reprice(m,laps,done,total)
 local x,fuel,cost=done,m.fuel,0
 for i=1,#laps+1 do
  local finish=laps[i] or total
  local n=finish-x
  local add=math.max(0,n*m.fuelPerLap+m.fuelMargin-fuel)
  if i>1 then cost=cost+m.pitLane+S.stationary(m,add)+m.warmup;fuel=fuel+add end
  for k=0,n-1 do
   cost=cost+m.base+m.degLinear*(k+(i==1 and m.age0 or 0))+(fuel-m.fuelPerLap*.5)*m.fuelK
   fuel=fuel-m.fuelPerLap
  end
  x=finish
 end
 return cost,fuel
end

for _,fuelK in ipairs{0.03,0.08} do for _,pitLane in ipairs{22,12} do
 local n=0
 for _,fpl in ipairs{1.5,2.0,2.5,3} do for fuel=40,100,10 do
 for _,deg in ipairs{.05,.10,.15,.20,.25} do for R=10,40,5 do
  local m=S.defaultModel();m.fuelPerLap=fpl;m.fuelMargin=fpl+2;m.fuelFloor=2;m.age0=3;m.fuel=fuel;m.fuelK=fuelK;m.degLinear=deg;m.pitLane=pitLane
  if fuel+1e-8>=m.fuelMargin+R*fpl then
   n=n+1
   local p=S.solve(m,{done=3,total=R+3})
   assert(p.ok)
   local actual,excess=reprice(m,p.laps,3,3+R)
   assert(math.abs(excess-(fuel-R*fpl))<1e-5)
   local cost={[0]=0}
   local life=math.floor(4/deg)
   for i=1,R do
    cost[i]=math.huge
    for j=math.max(0,i-life),i-1 do
     local age=(j==0) and m.age0 or 0
     local l=i-j
     if l+age<=life then
      local c=cost[j]+(j>0 and (m.pitLane+S.stationary(m,0)+m.warmup) or 0)+m.base*l+deg*(age*l+l*(l-1)/2)+fuelK*(l*(fuel-j*fpl)-fpl*l*l/2)
      if c<cost[i]-1e-7 then cost[i]=c end
     end
    end
   end
   assert(math.abs(actual-p.cost)<1e-5,'coût publié différent du coût recalculé')
   assert(math.abs(actual-cost[R])<1e-5,
    string.format('carburant %.1f, consommation %.1f, usure %.2f, tours %d',fuel,fpl,deg,R))
  end
 end end end end
 total=total+n
end end
assert(total==2460)
print('strategy grid: '..total..' cases passed')
