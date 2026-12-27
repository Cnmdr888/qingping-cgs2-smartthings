-- Qingping CGS2 firmware 4.5.6_0175, paired through the companion Matter server.
-- Fixed endpoint contract: air=1, temperature=2, humidity=3.
-- PM1 is intentionally absent. Noise uses vendor cluster 0xFFF1FC01, attribute 0.
local MatterDriver = require "st.matter.driver"
local caps = require "st.capabilities"
local cluster_base = require "st.matter.cluster_base"
local log = require "log"
local quality = require "quality"
local causeCap = caps["__CAUSE_ID__"]

local ids = {temperature=0x0402, humidity=0x0405, co2=0x040D,
  pm25=0x042A, pm10=0x042D, tvoc=0x042E, power=0x002F, diagnostics=0xFFF1FC01}
local reads = {
  -- Replace the old PM-only AirQuality path with the original VOC index.
  {1,ids.diagnostics,1,"voc"}, {2,ids.temperature,0}, {3,ids.humidity,0}, {1,ids.co2,0,"co2"},
  {1,ids.pm25,0,"pm25"}, {1,ids.pm10,0,"pm10"}, {1,ids.tvoc,0}, {1,ids.power,0x0C},
  {1,ids.diagnostics,0},
}
local STATE = "qingping-runtime"
local function refresh(_, device)
  local request
  for _, def in ipairs(reads) do
    local part = cluster_base.read(device,def[1],def[2],def[3],nil)
    if request then request:merge(part) else request = part end
  end
  device:send(request)
end
local function numeric_handler(build, minimum, maximum)
  return function(_,device,ib)
    local value = ib.data and ib.data.value
    if type(value)~="number" or value~=value or value==math.huge or value==-math.huge then return end
    if value<minimum or value>maximum then
      log.warn("Qingping: invalid reading on cluster " .. tostring(ib.cluster_id))
      return
    end
    device:emit_event(build(value,device))
  end
end
local aq_values = {[0]="unknown",[1]="good",[2]="moderate",[3]="slightlyUnhealthy",
  [4]="unhealthy",[5]="veryUnhealthy",[6]="hazardous"}
local function queue_grade(device,state)
  -- One report can update several metrics. Wait for the batch before emitting
  -- a single grade to avoid transient improvements triggering automations.
  if state.pending then return end
  state.pending = true
  device.thread:call_with_delay(1, function()
    state.pending = false
    if device:get_field(STATE) ~= state then return end
    local grade, source, text = quality.worst(state.samples, os.time())
    local grade_changed = grade ~= state.grade
    if grade ~= state.grade then
      device:emit_event(caps.airQualityHealthConcern.airQualityHealthConcern(aq_values[grade]))
      log.info("Qingping composite " .. aq_values[grade] .. " via " .. source)
      state.grade = grade
    end
    -- The grade can stay the same when a different pollutant takes the lead.
    if text ~= state.cause and device:supports_capability_by_id(causeCap.ID) then
      local show = grade_changed or source ~= state.source
      device:emit_event(causeCap.cause(text, {visibility={displayed=show}}))
      state.source, state.cause = source, text
    end
  end)
end
-- Keep only volatile state. Rebuild subscriptions after a driver restart.
local function fallback(driver, device)
  local state = device:get_field(STATE)
  if not state then return end
  local now = os.time()
  queue_grade(device,state)
  -- Stable sensors need not report. A quiet window is only a retry hint.
  -- Check BEFORE the scheduled read so its response cannot mask a lost stream.
  if now - state.last_rx >= 90 and now >= state.retry_after then
    state.retry_after = now + 900
    log.info("Qingping: quiet reporting interval, requesting subscription again")
    device:subscribe()
  end
  refresh(driver, device)
end
local function initialize(driver,device)
  if device:get_field(STATE) then return end
  for _, def in ipairs(reads) do
    device:add_subscribed_attribute({cluster=def[2],attribute=def[3]})
  end
  local now = os.time()
  device:set_field(STATE, {last_rx=now, retry_after=now, samples={}})
  if not device:supports_capability_by_id(causeCap.ID) then
    device:try_update_metadata({profile="qingping-cgs2"})
  end
  device.thread:call_on_schedule(120,function() fallback(driver,device) end,"qingping-fallback-refresh")
  device:subscribe()
  refresh(driver,device)
  -- A fresh pairing may not have the values previously set by the stock driver.
  local supported = {}
  for i=0,6 do supported[#supported+1] = aq_values[i] end
  device:emit_event(caps.airQualityHealthConcern.supportedAirQualityValues(
    supported, {visibility={displayed=false}}))
end
local function switched(driver,device)
  initialize(driver,device)
end
local function info_changed(_,device)
  local state=device:get_field(STATE)
  if state and not state.cause and device:supports_capability_by_id(causeCap.ID) then
    queue_grade(device,state)
  end
end

local handlers = {
    [ids.temperature]={[0]=numeric_handler(function(v)
      return caps.temperatureMeasurement.temperature({value=v/100,unit="C"}) end,-4000,12500)},
    [ids.humidity]={[0]=numeric_handler(function(v)
      return caps.relativeHumidityMeasurement.humidity(v/100) end,0,10000)},
    [ids.co2]={[0]=numeric_handler(function(v)
      return caps.carbonDioxideMeasurement.carbonDioxide({value=v,unit="ppm"}) end,0,40000)},
    [ids.pm25]={[0]=numeric_handler(function(v,device)
      -- The combined dust card also reads dustSensor.fineDustLevel.
      device:emit_event(caps.dustSensor.fineDustLevel({value=v,unit="μg/m^3"}))
      return caps.fineDustSensor.fineDustLevel({value=v,unit="μg/m^3"}) end,0,1000)},
    [ids.pm10]={[0]=numeric_handler(function(v)
      return caps.dustSensor.dustLevel({value=v,unit="μg/m^3"}) end,0,2000)},
    [ids.tvoc]={[0]=numeric_handler(function(v)
      -- Restore the one decimal place sent by the CGS2 after Matter float32 transport.
      return caps.tvocMeasurement.tvocLevel({value=math.floor(v*10+0.5)/10,unit="ppb"}) end,0,2999)},
    [ids.power]={[0x0C]=numeric_handler(function(v)
      return caps.battery.battery(math.floor(v/2+0.5)) end,0,200)},
    [ids.diagnostics]={[0]=numeric_handler(function(v)
      return caps.soundPressureLevel.soundPressureLevel(v) end,0,150),
      [1]=function() end}, -- Used only in the composite. The card still shows ppb.
}
for _, def in ipairs(reads) do
  local ep, cluster, attr, metric = def[1], def[2], def[3], def[4]
  local handle = assert(handlers[cluster][attr])
  handlers[cluster][attr] = function(driver, device, ib)
    if ib.endpoint_id ~= ep then return end
    local state = device:get_field(STATE)
    if state then
      state.last_rx = os.time()
      if metric then
        state.samples[metric] = quality.sample(metric,ib.data and ib.data.value,state.last_rx)
        queue_grade(device,state)
      end
    end
    handle(driver, device, ib)
  end
end

local driver = MatterDriver("qingping-cgs2",{
  supported_capabilities = {
    caps.airQualityHealthConcern,causeCap,caps.temperatureMeasurement,caps.relativeHumidityMeasurement,
    caps.carbonDioxideMeasurement,caps.dustSensor,caps.fineDustSensor,caps.tvocMeasurement,
    caps.soundPressureLevel,caps.battery,caps.refresh,
  },
  lifecycle_handlers={init=initialize,added=initialize,doConfigure=initialize,driverSwitched=switched,infoChanged=info_changed},
  capability_handlers={[caps.refresh.ID]={[caps.refresh.commands.refresh.NAME]=refresh}},
  matter_handlers={attr=handlers},
})
driver:run()
