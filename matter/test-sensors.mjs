import assert from 'node:assert/strict';
import {rm,mkdtemp,writeFile,utimes} from 'node:fs/promises';
import path from 'node:path';
const dir = await mkdtemp(path.resolve('sensor-fixture-'));
process.env.QP_DEBUG_PATH = dir;
process.env.QP_POWER_STATUS_PATH = path.join(dir,'power-status');
process.env.QP_STALE_AFTER_S='120';
await writeFile(process.env.QP_POWER_STATUS_PATH,'Charging');
const {readLatest} = await import('./src/debug-sensors.mjs');
for (const [key,value] of Object.entries({temperature:25.5,humidity:60,co2:1000,pm25:8,pm10:12,etvoc:53,noise:40,battery:99}))
    await writeFile(path.join(dir,key),String(value));
let result = await readLatest();
assert.equal(result.temperature,25.5); assert.equal(result.co2,1000);
assert.equal(result.batChargeState,1);assert.equal(result.battery,99);assert.equal(result.noise,40);
assert.equal(result.vocIndex,53); assert.ok(result.tvoc>290 && result.tvoc<310);
await writeFile(path.join(dir,'co2'),'');
await writeFile(path.join(dir,'humidity'),'999');
await utimes(path.join(dir,'pm25'),new Date(0),new Date(0));
result = await readLatest();
assert.equal(result.co2,null); assert.equal(result.humidity,null);
assert.equal(result.pm25,null); assert.deepEqual(result.statuses,[]);
assert.equal(result.temperature,25.5);
const {vocIndexToPpb}=await import('./src/voc.mjs');
assert.equal(vocIndexToPpb(null),null); assert.equal(vocIndexToPpb(501),null);
assert.equal(vocIndexToPpb(500),2999);
assert.ok(vocIndexToPpb(200)>vocIndexToPpb(100));
console.log('PASS: fresh/stale/invalid values and firmware VOC conversion/bounds');

await rm(dir,{recursive:true});
