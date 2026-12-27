-- Air Monitor 2, QingSnow2App 4.5.6_0175, AirEvalution::initHash.
-- Upper bounds are inclusive. US particulate profile, standard=16385.
-- Ranks 1..6 are SmartThings display positions. Gas ranks are a local
-- translation of the CGS2 labels, not a health or exposure standard.
local quality = {}
local rules = {
  pm25 = {limit=1000, bounds={9,35,55,125,225}, levels={1,2,3,4,5,6}},
  pm10 = {limit=2000, bounds={54,154,254,354,424}, levels={1,2,3,4,5,6}},
  co2  = {limit=40000, bounds={1000,2000,3000}, levels={1,2,4,5}},
  voc  = {limit=500, bounds={3,37,120,293}, levels={1,1,2,4,5}},
}
local metrics = {"co2","voc","pm25","pm10"}

function quality.sample(metric,v,now)
  local rule=rules[metric]
  if type(v)~="number" or v~=v or v<0 or v>rule.limit then return nil end
  if metric=="voc" and v%1~=0 then return nil end
  local band=1
  while rule.bounds[band] and v>rule.bounds[band] do band=band+1 end
  return {grade=rule.levels[band],time=now,band=band,value=v}
end

local names={co2="CO₂",voc="VOC 지수",pm25="PM2.5",pm10="PM10"}
local units={co2=" ppm",voc="",pm25=" µg/m³",pm10=" µg/m³"}
local function reading(metric,value)
  local number=string.format("%.1f",value):gsub("%.0$","")
  return names[metric].." "..number..units[metric]
end

function quality.worst(samples,now)
  local rank,available=0,0
  local sources={}
  for _,metric in ipairs(metrics) do
    local sample=samples[metric]
    -- The hub reads even unchanged values every 120 s. Tolerate one lost read.
    if sample and (now < sample.time or now-sample.time >= 300) then
      samples[metric]=nil
    elseif sample then
      available=available+1
      if sample.grade>rank then
        rank=sample.grade
        sources={}
      end
      if sample.grade==rank then sources[#sources+1]=metric end
    end
  end
  if rank==0 then return 0,"unknown","측정값 없음" end
  if rank==1 then
    if available==#metrics then return 1,"good","모든 항목 좋음" end
    return 1,"partial","측정된 "..available.."개 항목 좋음"
  end
  local parts={}
  for _,metric in ipairs(sources) do
    parts[#parts+1]=reading(metric,samples[metric].value)
  end
  return rank,table.concat(sources,"+"),table.concat(parts," · ")
end

return quality
