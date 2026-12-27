// Run locally on the monitor. Never overwrite a paired device's configuration.
import {randomInt,randomBytes} from 'node:crypto';
import {writeFileSync} from 'node:fs';
let pin;
do {
    pin = String(randomInt(10_000_000, 99_999_999));
} while (/^(\d)\1{7}$|^12345678$|^87654321$/.test(pin));
const config = [
    'QP_PASSCODE=' + pin,
    'QP_DISCRIMINATOR=' + randomInt(4096),
    'QP_SERIAL=' + randomBytes(8).toString('hex').toUpperCase(),
    'QP_PRODUCT_NAME=Qingping-CGS2', ''
].join('\n');
writeFileSync(new URL('./config.env',import.meta.url),config,{flag:'wx',mode:0o600});
console.log('Created private config.env');
