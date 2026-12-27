// Read CLI JSON from .local only. Do not edit tracked sources with account identifiers.
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import {dirname,resolve} from 'node:path';
import {fileURLToPath} from 'node:url';
const root=fileURLToPath(new URL('../',import.meta.url));
const read=name=>readFileSync(resolve(root,name),'utf8').replace(/^\uFEFF/,'');
function write(name,text) {
  const file=resolve(root,'.local',name);
  mkdirSync(dirname(file),{recursive:true});
  writeFileSync(file,text,{mode:0o600});
}
const json=name=>JSON.parse(read('.local/'+name+'.json'));
const phase=process.argv[2];
if (!['config','driver'].includes(phase)) throw new Error('Usage: node scripts/render-edge.mjs config|driver');
const id=json('capability').id;
if (!/^[a-zA-Z0-9_-]+\.qingpingAirQualityCause$/.test(id)) throw new Error('Unexpected capability ID');
const render=s=>s.replaceAll('__CAUSE_ID__',id);
const config=render(read('edge/capability/device-config.json'));
if (phase==='config') {
  write('device-config.json',config);
  console.log('Ready: .local/device-config.json');
} else {
  const p=json('presentation');
  const vid=p.presentationId ?? p.vid;
  if (!/^[a-f0-9]{8}(-[a-f0-9]{4}){3}-[a-f0-9]{12}$/i.test(vid) ||
      (p.manufacturerName ?? p.mnmn)!=='SmartThingsCommunity' ||
      !p.detailView?.some(row=>row.capability===id)) throw new Error('Mismatched device configuration');
  for (const name of ['config.yml','fingerprints.yml','profiles/qingping-cgs2.yml','src/init.lua','src/quality.lua','test-driver.lua']) {
    const text=render(read('edge/'+name)).replaceAll('__PRESENTATION_ID__',vid);
    write('driver/'+name,text);
  }
  console.log('Ready: .local/driver');
}
