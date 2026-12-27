import assert from 'node:assert/strict';
import {randomUUID} from 'node:crypto';
import {mkdtempSync,copyFileSync,readFileSync,rmSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {spawnSync} from 'node:child_process';
const temp=mkdtempSync(join(tmpdir(),'qp-test-'));
try {
  const script=join(temp,'create-config.mjs');
  copyFileSync(new URL('../device/create-config.mjs',import.meta.url),script);
  const run=()=>spawnSync(process.execPath,[script],{encoding:'utf8'});
  const first=run();
  assert.equal(first.status,0);
  const read=()=>readFileSync(join(temp,'config.env'),'utf8');
  const text=read();
  const settings=Object.fromEntries(text.trim().split('\n').map(l=>l.split('=')));
  assert.ok(!first.stdout.includes(settings.QP_PASSCODE));
  assert.match(settings.QP_SERIAL,/^[A-F0-9]{16}$/);
  assert.notEqual(run().status,0);
  assert.ok(read()===text);
  Object.assign(process.env,settings);
  const {config}=await import('../matter/src/config.mjs');
  assert.ok(config.serialNumber===settings.QP_SERIAL && config.passcode===Number(settings.QP_PASSCODE));
  delete process.env.QP_PASSCODE;
  await assert.rejects(import('../matter/src/config.mjs?'+randomUUID()),/commissioning settings/);
  console.log('PASS: local config, no overwrite, no fallback PIN');
} finally {rmSync(temp,{recursive:true,force:true})}
