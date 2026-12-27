-- Run with Lua 5.3+ from the source root. No network access or real device required.
local now = 0
os.time = function() return now end
local template
package.loaded["st.matter.driver"] = function(_,d) template=d; return {run=function() end} end
package.loaded.log={warn=function() end,info=function() end}
local caps=setmetatable({}, {__index=function(t,c)
  local cap=setmetatable({ID=c,commands={refresh={NAME="refresh"}}},{__index=function(_,a)
    return function(v,opts) return {cap=c,attr=a,value=type(v)=="table" and v.value or v,opts=opts} end
  end})
  t[c]=cap;return cap
end})
package.loaded["st.capabilities"]=caps
package.loaded["st.matter.cluster_base"]={read=function(_,ep,c,a)
  return {{ep,c,a},merge=function(self,other) table.insert(self,other[1]) end}
end}
package.path="src/?.lua;"..package.path
dofile("src/init.lua")
local function device()
  local d={sub=0,attrs={},reads=0,events={},timers=0,thread={},fields={}}
  function d:get_field(k) return self.fields[k] end
  function d:set_field(k,v) self.fields[k]=v end
  function d:try_update_metadata(m) assert(m.profile=="qingping-cgs2");self.migrating=true end
  function d:supports_capability_by_id(id) return id=="__CAUSE_ID__" and not self.old end
  function d:send(r) assert(#r==9);self.req=r;self.reads=self.reads+1 end
  function d:add_subscribed_attribute(a) table.insert(self.attrs,a) end
  function d:subscribe() assert(#self.attrs==9);self.sub=self.sub+1 end
  function d.thread:call_on_schedule(n,f) assert(n==120);d.timers=d.timers+1;d.tick=f end
  function d.thread:call_with_delay(n,f) assert(n==1 and not d.waiting); d.waiting=f end
  function d:flush() if self.waiting then local f=self.waiting; self.waiting=nil;f() end end
  function d:emit_event(e) table.insert(self.events,e) end
  return d
end
local d=device()
for _,e in ipairs({"init","added","doConfigure","driverSwitched","init"}) do template.lifecycle_handlers[e](nil,d) end
assert(d.reads==1 and d.sub==1 and d.timers==1)
assert(#d.events==1 and #d.events[1].value==7)
local cases={
 {1,0xfff1fc01,1,53},{2,0x0402,0,-925,-9.25},{3,0x0405,0,3540,35.4},
 {1,0x040d,0,2446,2446},{1,0x042a,0,13,13},{1,0x042d,0,20,20},
 {1,0x042e,0,294.6000061035156,294.6},{1,0x002f,12,198,99},{1,0xfff1fc01,0,68,68}}
for i,c in ipairs(cases) do
  for j=1,3 do assert(d.req[i][j]==c[j]) end
  assert(d.attrs[i].cluster==c[2] and d.attrs[i].attribute==c[3])
  local h=template.matter_handlers.attr[c[2]][c[3]]
  local function report(ep,v) h(nil,d,{endpoint_id=ep,cluster_id=c[2],data={value=v}}) end
  local n=#d.events
  report(0,c[4]);report(c[1],nil)
  for _,v in ipairs({0/0,math.huge,-math.huge,-99999,99999,"bad"}) do report(c[1],v) end
  assert(#d.events==n)
  report(c[1],c[4])
  if i~=1 then assert(d.events[#d.events].value==c[5]) end
  assert(#d.events==n+(i==1 and 0 or i==5 and 2 or 1))
end
assert(not template.matter_handlers.attr[0x005b])
local function grade(expected)
  d:flush()
  for i=#d.events,1,-1 do
    if d.events[i].attr=="airQualityHealthConcern" then
      assert(d.events[i].value==expected, d.events[i].value.." ~= "..expected)
      return
    end
  end
  error("no composite")
end
local function send(i,v)
  local c=cases[i]
  template.matter_handlers.attr[c[2]][c[3]](nil,d,{endpoint_id=c[1],cluster_id=c[2],data={value=v}})
end
local function cause(expected)
  for i=#d.events,1,-1 do
    if d.events[i].attr=="cause" then
      assert(d.events[i].value==expected, d.events[i].value.." ~= "..expected)
      return d.events[i]
    end
  end
  error("no cause")
end
grade("unhealthy"); cause("CO₂ 2446 ppm")
send(1,121);grade("unhealthy"); cause("CO₂ 2446 ppm · VOC 지수 121")
send(5,56);send(6,255);grade("unhealthy")
cause("CO₂ 2446 ppm · VOC 지수 121 · PM2.5 56 µg/m³ · PM10 255 µg/m³")
send(1,53);send(5,13);send(6,20);grade("unhealthy")
cause("CO₂ 2446 ppm")
send(4,3001);grade("veryUnhealthy")
cause("CO₂ 3001 ppm")
send(1,294);send(4,800);grade("veryUnhealthy")
assert(cause("VOC 지수 294").opts.visibility.displayed)
send(1,53);send(5,6);grade("moderate")
send(1,37);grade("good")
cause("모든 항목 좋음")
send(6,425);grade("hazardous")
send(6,nil);grade("good")
cause("측정된 3개 항목 좋음")
send(1,nil);send(4,nil);send(5,nil);grade("unknown")
cause("측정값 없음")
send(7,2999);grade("unknown")
send(1,53);grade("moderate")
local n=#d.events;send(1,60);grade("moderate");assert(#d.events==n+1)
assert(not cause("VOC 지수 60").opts.visibility.displayed)
send(1,60);grade("moderate");assert(#d.events==n+1)
local q=require "quality"
for metric,c in pairs({
  co2={{1000,2000,3000},{1,2,4,5}},voc={{3,37,120,293},{1,1,2,4,5}},
  pm25={{9,35,55,125,225},{1,2,3,4,5,6}},pm10={{54,154,254,354,424},{1,2,3,4,5,6}}
}) do
  for i,t in ipairs(c[1]) do
    local a,b=q.sample(metric,t,0),q.sample(metric,t+1,0)
    assert(a.band==i and b.band==i+1 and a.grade==c[2][i] and b.grade==c[2][i+1])
  end
  for _,v in ipairs({0/0,math.huge,-math.huge,-1,99999,"bad"}) do assert(not q.sample(metric,v,0)) end
end
local stale={co2=q.sample("co2",3100,0),pm25=q.sample("pm25",5,100)}
assert(q.worst(stale,299)==5 and q.worst(stale,300)==1 and q.worst(stale,400)==0)
assert(not template.matter_handlers.attr[0x042c])
template.capability_handlers.refresh.refresh(nil,d)
assert(d.reads==2)
now=90;template.matter_handlers.attr[0x040d][0](nil,d,{endpoint_id=1,data={value=2350}})
now=120;d.tick();assert(d.reads==3 and d.sub==1)
now=240;d.tick();assert(d.reads==4 and d.sub==2)
now=360;d.tick();assert(d.reads==5 and d.sub==2)
now=1200;d.tick();assert(d.reads==6 and d.sub==3)
grade("unknown")
local d2=device();d2.old=true;template.lifecycle_handlers.init(nil,d2)
assert(d2.migrating)
template.matter_handlers.attr[0x042a][0](nil,d2,{endpoint_id=1,data={value=40.5}})
d2:flush();assert(d2.events[#d2.events].value=="slightlyUnhealthy")
d2.old=false;template.lifecycle_handlers.infoChanged(nil,d2);d2:flush()
assert(d2.events[#d2.events].value=="PM2.5 40.5 µg/m³")
assert(d2.sub==1 and d2.reads==1 and d2.timers==1)
print("PASS: tied causes, unchanged rank, values, good/partial/unknown, migration, 17 boundaries, composite, null/expiry, duplicate reports, 9 paths, retry, restart")
