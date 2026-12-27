// Firmware 4.5.6_0175: read files maintained by the stock sensor application.
// No sensor device, SQLite database, or manufacturer configuration is written.
import { readFile, stat } from 'node:fs/promises';
import path from 'node:path';
import {setTimeout as delay} from 'node:timers/promises';
import {vocIndexToPpb} from './voc.mjs';
const directory = process.env.QP_DEBUG_PATH ?? '/data/etc/debug';
const maxAge = Number(process.env.QP_STALE_AFTER_S ?? 120);
const ranges = {temperature: [-40,125], humidity:[0,100], co2:[0,40000],
    pm25:[0,1000], pm10:[0,2000], noise:[0,150], etvoc:[0,500], battery:[0,100]};
export async function readLatest() {
    const now = Date.now();
    const entries = await Promise.all(Object.entries(ranges).map(async ([name, range]) => {
        try {
            const file = path.join(directory, name);
            let [raw, info] = await Promise.all([readFile(file, 'utf8'), stat(file)]);
            // The vendor truncates then rewrites these files; retry that brief gap.
            for (let attempt=0; raw.trim()==='' && attempt<2; attempt++) {
                await delay(10);
                [raw, info] = await Promise.all([readFile(file, 'utf8'), stat(file)]);
            }
            const age = (now - info.mtimeMs) / 1000;
            const value = raw.trim() === '' ? NaN : Number(raw.trim());
            const valid = Number.isFinite(value) && value >= range[0] && value <= range[1]
                && age >= -5 && age <= maxAge;
            return [name, {value: valid ? value : null, age}];
        } catch { return [name, {value:null, age:Infinity}]; }
    }));
    const fields = Object.fromEntries(entries);
    const result = Object.fromEntries(entries.map(([name, field]) => [name, field.value]));
    // Keep the raw index separately and use the vendor's actual ppb conversion.
    result.vocIndex = result.etvoc;
    result.tvoc = vocIndexToPpb(result.etvoc);
    try {
        const status = (await readFile(process.env.QP_POWER_STATUS_PATH ?? '/sys/class/power_supply/battery/status','utf8')).trim();
        result.batChargeState = ({Charging:1,Full:2,Discharging:3,'Not charging':3})[status] ?? 0;
    } catch { result.batChargeState=0; }
    result.ageS = Math.max(...['temperature','humidity','co2','pm25','pm10'].map(k => fields[k].age));
    result.stale = ['temperature','humidity','co2','pm25','pm10'].every(k => result[k] === null);
    // Qualitative PM2.5-based display grade, not the manufacturer's overall AQI.
    result.statuses = result.pm25 === null ? [] : [[15,35,55,150].filter(t => result.pm25 >= t).length];
    return result;
}
export default readLatest;
