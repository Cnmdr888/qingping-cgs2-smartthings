// Environment only. Scripts generate a fresh private configuration on the device.
import os from 'node:os';
const env = process.env;
const passcode = Number(env.QP_PASSCODE);
const discriminator = Number(env.QP_DISCRIMINATOR);
if (!Number.isInteger(passcode) || passcode < 1 || passcode > 99_999_998 ||
    /^(\d)\1{7}$|^12345678$|^87654321$/.test(String(passcode).padStart(8,'0')) ||
    !Number.isInteger(discriminator) || discriminator < 0 || discriminator > 4095) {
    throw new Error('Missing or invalid commissioning settings. Use device/create-config.mjs first.');
}
// Keep the original identifier on older installations that lack QP_SERIAL.
function legacySerial() {
    const mac=os.networkInterfaces().wlan0?.find(i=>!i.internal && i.mac)?.mac;
    if (!mac) throw new Error('No wlan0 address. Specify QP_SERIAL.');
    return mac.replaceAll(':','').toUpperCase();
}
export const config = {
    storagePath: env.QP_STORAGE_PATH ?? '/data/matter',
    pollMs: Number(env.QP_POLL_MS ?? 5000),
    passcode, discriminator,
    port: Number(env.QP_PORT ?? 5540),
    vendorId: 0xfff1, productId: 0x8000,
    vendorName: 'Qingping (DIY)',
    productName: env.QP_PRODUCT_NAME ?? 'Qingping-CGS2',
    serialNumber: env.QP_SERIAL ?? legacySerial(),
};
export default config;
