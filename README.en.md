# Qingping Air Monitor 2 × SmartThings

[한국어](README.md) · English

**Unofficial community project · v0.1.0-beta**

[Before you start](#before-you-start) · [Installation](#installation) · [Troubleshooting](#troubleshooting) · [Updates and recovery](#updates-and-recovery)

Connect the **Qingping Air Monitor 2** (CGS2, `cgllc.airm.cgs2`) to Samsung SmartThings over **Matter over Wi-Fi**. The monitor runs a Matter server that reads the sensor files written by the stock Qingping app. A custom SmartThings Edge driver on the hub calculates the overall air quality rating and shows which readings determined it.

You can keep using Qingping+. Once setup is complete, the monitor and hub work without a separate server, NAS or always-on PC.

> **Already using this integration?** Keep your existing pairing. See [Updates and recovery](#updates-and-recovery) before running any installation commands. This repository contains no device-specific settings or pairing data.

## What appears in SmartThings

| Reading | What the driver reports |
|---|---|
| Overall air quality | The worst valid rating across PM2.5, PM10, CO₂ and VOC Index |
| Readings behind the rating | All measurements tied for the worst rating, with their values |
| Temperature and humidity | °C and % relative humidity |
| Carbon dioxide | ppm |
| Particulate matter | PM2.5 and PM10 in µg/m³. The driver omits PM1.0 because the monitor provides no reading for it. |
| Volatile organic compounds | Estimated eTVOC in ppb. The rating uses the original VOC Index. |
| Noise and battery | Sound level in dB and charge remaining in % |

The custom field **공기질 등급 결정 항목** means “Readings behind the air quality rating.” The driver uses Korean for this field and its messages even when the app uses English. These examples use simulated readings with PM2.5 at 6 µg/m³ and PM10 at 12 µg/m³.

| CO₂ (ppm) | VOC Index | Overall rating | Custom field in the app |
|---:|---:|---|---|
| 750 | 28 | Good | 모든 항목 좋음 |
| 2,100 | 28 | Unhealthy | CO₂ 2100 ppm |
| 2,100 | 150 | Unhealthy | CO₂ 2100 ppm · VOC 지수 150 |

The server samples every five seconds. The hub receives changes through Matter subscriptions, groups reports for about one second and performs a backup read every 120 seconds. It also supports manual refresh. A reading can change without changing the overall rating. For a ventilation routine, consider using CO₂ directly. For an air purifier, consider PM2.5.

The driver uses the firmware’s US particulate thresholds and maps gas readings to SmartThings ratings. Changing the region in Qingping+ does not change this mapping. The result may differ from Qingping+ or an outdoor AQI. Other Matter controllers receive a PM2.5-based rating through the standard AirQuality attribute. See the [threshold table and VOC conversion details](edge/README.md#종합-공기질-등급) (Korean).

Display controls, calibration, alarm settings and historical data import are outside the scope of this integration.

## Before you start

The existing installation was tested on **CGS2 firmware `4.5.6_0175`, Linux ARM64, Node.js `22.23.4` and SmartThings Station**. The configuration generator and account-specific driver templates have passed local tests. A fresh installation from this repository and migration to another hub still need end-to-end testing. Other firmware versions, SmartThings Hub v4, the Lite and first-generation models are unverified.

This project uses development Matter identifiers. SmartThings may warn you about an uncertified device. The optional startup hook modifies the monitor’s boot script. Check your backup in step 3 before enabling it.

- Power the monitor over USB. Check that Wi-Fi and the stock app work. Keep the monitor, phone, hub and PC on the same LAN with local IPv6 and mDNS connectivity. A reserved IP address is optional.
- Install Node.js 22 with npm, [Android Platform Tools](https://developer.android.com/tools/releases/platform-tools) and the [SmartThings CLI](https://developer.smartthings.com/docs/sdks/cli/) on your PC. Use **PowerShell 7** for the commands below.
- On a monitor you own, temporarily enable ADB and Wi-Fi debugging from its debug menu. Setup requires the device’s administrator shell and write access to `/data` and `/oem`. Leave sensor file generation enabled. Turn off Wi-Fi debugging after setup and check that readings continue to update.

## Installation

Clone this repository or choose **Code → Download ZIP** on GitHub and extract the archive. Open PowerShell in the folder containing `README.md`, `matter` and `edge`. Run steps 1–7 in the same window so the variables stay available. Stop and investigate any failed command before continuing.

### 1. Connect to the monitor

Find the monitor’s IPv4 address in your router’s device list. Enter it when prompted.

```powershell
$ip = Read-Host 'Monitor IPv4 address from your router'
$target = "${ip}:5555"
$base = '/data/bin/qp-matter'
adb connect $target
adb -s $target shell 'id; uname -m; df -k /data /oem; ls -l /oem/bin/start.sh'
adb -s $target shell 'cd /data/etc/debug && ls -l temperature humidity co2 pm25 pm10 etvoc noise battery'
adb -s $target shell 'ls -ld /data/bin/qp-matter /data/matter 2>/dev/null || true'
```

Confirm that the architecture is `aarch64` and all eight sensor files are present. Repeat the sensor listing after a short wait to verify that their timestamps advance. The Node executable and two bundles need about 126 MiB, plus space for pairing data and normal operation.

**If either installation directory already exists, stop here.** See [Updates and recovery](#updates-and-recovery) to preserve your existing installation.

### 2. Build the server and commissioning tool on the PC

```powershell
New-Item -ItemType Directory -Force .local | Out-Null
foreach ($part in 'matter','tools') {
    npm --prefix $part ci
    if ($LASTEXITCODE) { throw "$part dependency installation failed" }
    npm --prefix $part run build
    if ($LASTEXITCODE) { throw "$part build failed" }
}
node matter/test-sensors.mjs
node scripts/test-config.mjs
```

The monitor needs the Linux ARM64 executable. This example uses the [official Node.js release and checksums](https://nodejs.org/dist/v22.23.4/).

```powershell
$release = 'node-v22.23.4-linux-arm64'
$archive = ".local/$release.tar.xz"
Invoke-WebRequest "https://nodejs.org/dist/v22.23.4/$release.tar.xz" -OutFile $archive
$expected = '6287aa46b6c375d816e63ae66d024fbbfd70404825aabdfdf898a970871d2f4b'
if ((Get-FileHash $archive -Algorithm SHA256).Hash -ne $expected) { throw 'Checksum mismatch' }
tar -xf $archive -C .local "$release/bin/node"
```

### 3. Back up the boot script and install the files

Keep `.local` private. If you already have a backup named `start-before.sh`, preserve it separately before running these commands. Check that the backup succeeds before proceeding.

```powershell
adb -s $target pull /oem/bin/start.sh .local/start-before.sh
if ($LASTEXITCODE) { throw 'Backup failed' }
adb -s $target shell 'test ! -e /data/matter && mkdir -p /data/bin && mkdir /data/bin/qp-matter'
if ($LASTEXITCODE) { throw 'Check installation and existing directories' }
foreach ($file in ".local/$release/bin/node",'matter/dist/qp-air-quality.mjs','tools/dist/qp-ctl.mjs','device/service.sh','device/ctl.sh','device/autostart.sh','device/create-config.mjs') {
    adb -s $target push $file "$base/"
    if ($LASTEXITCODE) { throw "Transfer failed for $file" }
}
adb -s $target shell "cd $base && chmod 755 node && ./node create-config.mjs && sh service.sh start && sleep 45 && sh service.sh status"
adb -s $target shell "tail -5 /tmp/qp-matter.log"
```

`running` means the supervisor is active. Check the log for current sensor readings as well. The configuration script creates `config.env` once with random commissioning settings and a serial number. Keep that file on the monitor and never share it.

At startup the service sets `addr_gen_mode` on `wlan0` so the monitor can obtain an IPv6 link-local address. It leaves the router and vendor services unchanged.

### 4. Pair with SmartThings

The local tool on the monitor acts as the first Matter administrator. Run the `commission` command **once**. For QR pairing, replace the last line with the QR option below.

```powershell
adb -s $target shell "sh $base/ctl.sh commission --ip=127.0.0.1"
adb -s $target shell "sh $base/ctl.sh read"
adb -s $target shell "sh $base/ctl.sh open-window --window-seconds=900"
```

In the SmartThings app, choose **Add device → Matter → Enter setup code**, select your hub and enter the `MANUAL PAIRING CODE`. The exact screens may vary. The window stays open for 15 minutes. If it expires, repeat only the `open-window` command. Keep screenshots, logs and terminal output containing pairing codes private.

<details>
<summary>Use a QR code instead of a manual code</summary>

This option requires Python 3 on the PC. The script displays the QR code locally in the terminal. Widen the window if necessary and scan it with your phone.

```powershell
python -m pip install qrcode
$env:PYTHONIOENCODING = 'utf-8'
adb -s $target shell "sh $base/ctl.sh open-window --window-seconds=900 --qr-only" | python scripts/pair-qr.py
```

</details>

Once pairing succeeds and you have verified the sensor readings and backup, you can enable automatic startup. The script saves the original file at `/oem/bin/start.sh.qp-before` and appends a service start command to the boot script.

```powershell
adb -s $target shell "sh $base/autostart.sh enable"
```

### 5. Generate an Edge driver for your account

SmartThings may initially assign a stock driver. The custom driver adds the combined rating, its contributing readings, noise and battery data, and omits the empty PM1.0 field.

For a first installation, sign in with the Samsung account that owns the hub and create the custom capability. If your account already has this capability, skip `capabilities:create` and retrieve it with `smartthings capabilities <existing-capability-id> 1 -j -o .local/capability.json`, replacing the placeholder with your ID.

```powershell
smartthings devices
smartthings capabilities:create -i edge/capability/definition.json -j -o .local/capability.json
$cap = (Get-Content .local/capability.json -Raw | ConvertFrom-Json).id
smartthings capabilities:presentation:create $cap 1 -i edge/capability/presentation.json
```

Skip the last command if the capability already has a presentation. Use `capabilities:presentation:update` when changing an existing presentation.

Register the translations and generate the driver. Both language files intentionally use the Korean label. The generated files in `.local` contain identifiers specific to your account.

```powershell
$cap = (Get-Content .local/capability.json -Raw | ConvertFrom-Json).id
foreach ($lang in 'ko','en') {
    smartthings capabilities:translations:upsert $cap 1 -i "edge/capability/$lang.json"
    if ($LASTEXITCODE) { throw 'Translation registration failed' }
}
node scripts/render-edge.mjs config
smartthings presentation:device-config:create -i .local/device-config.json -j -o .local/presentation.json
node scripts/render-edge.mjs driver
smartthings edge:drivers:package .local/driver --build-only .local/qingping-edge.zip
```

The `edge/` directory holds templates. Use **`.local/driver`** for packaging and upload. If you are updating an existing driver, verify that the generated `packageKey` matches the installed package. If needed, edit only the generated `.local/driver/config.yml` before packaging.

### 6. Install the driver on the hub

Use `smartthings devices` to find the ID of the target hub and the **CGS2 you just paired**. Use `smartthings edge:channels` to find a channel you own. If needed, create a personal channel with `smartthings edge:channels:create` and supply a terms URL appropriate for your distribution if requested. Enroll each hub in the channel only once. Skip the enrollment line if it is already enrolled.

```powershell
$hub = Read-Host 'SmartThings hub ID'
$channel = Read-Host 'Personal channel ID'
$device = Read-Host 'Qingping CGS2 device ID'
smartthings edge:channels:enroll $hub --channel $channel
smartthings edge:drivers:package .local/driver -j -o .local/driver-upload.json
$driver = (Get-Content .local/driver-upload.json -Raw | ConvertFrom-Json).driverId
smartthings edge:channels:assign $driver --channel $channel
smartthings edge:drivers:install $driver --hub $hub --channel $channel
smartthings devices $device
```

Only switch drivers if a different driver is currently assigned. Double-check the device and hub IDs first. Other development devices can share the same Matter test identifiers.

```powershell
smartthings edge:drivers:switch $device --hub $hub --driver $driver
```

### 7. Verify the installation

```powershell
smartthings devices:health $device
smartthings devices:commands $device refresh:refresh
smartthings devices:status $device
adb -s $target shell "sh $base/service.sh status"
adb disconnect $target
```

Check that the device is `ONLINE`. Open the device in SmartThings and look for the overall air quality, the custom field **공기질 등급 결정 항목** and the individual measurements. Disable Wi-Fi debugging on the monitor and confirm that updates continue.

## Troubleshooting

| Symptom | What to check |
|---|---|
| The pairing code expired | Open another commissioning window as described in step 4. Keep the existing local administrator. |
| The custom field has an unexpected title | Confirm the translations were registered before regenerating the presentation and driver. The app can cache an earlier layout. |
| Noise or battery is missing | Check which driver is assigned to this device in step 6. |
| The last update time is unchanged | Stable values may retain their previous timestamps. Try a manual refresh. If all readings stop, check sensor file timestamps, the service log and hub connectivity. |
| The overall rating is unknown | The server treats sensor files older than 120 seconds as invalid. Individual cards can retain an earlier value. The driver reports an unknown rating when it has no valid inputs. |

## Updates and recovery

**Driver only.** Reuse the existing capability ID, presentation ID and package key on the same account. Build and install the driver on the existing channel and hub. Leave the monitor files and pairing intact.

**Monitor software.** Back up the commissioning configuration and state privately. Stop the service and replace only the bundles that changed. Preserve `config.env`, `/data/matter` and `.matter-ctl`. If an older installation lacks `ctl.sh` or `autostart.sh`, copy the missing helper scripts first. After a firmware change, recheck the sensor files, boot script and executable compatibility.

**Stop the service and disable automatic startup.** Reconnect with the variables and `adb connect` command from step 1. The following command keeps the software and pairing data on the monitor.

```powershell
adb -s $target shell "sh $base/service.sh stop && sh $base/autostart.sh disable"
```

If the boot script changed after installation, automatic restoration stops. Review the differences and remove only this project’s managed startup section.

## Development and tests

| Directory | Contents |
|---|---|
| [matter](matter) | Sensor reader, eTVOC conversion, Matter server and vendor cluster |
| [tools](tools) | Local Matter controller and commissioning window |
| [device](device) | Configuration generator, service supervisor, log rotation and startup management |
| [edge](edge) | Lua driver, rating logic, device profile, Korean labels and tests |
| [scripts](scripts) | Account-specific driver generation, local QR display and configuration tests |

Run these local checks with Node.js and Lua 5.3 or 5.4. They do not require a hub.

```powershell
node matter/test-sensors.mjs
node scripts/test-config.mjs
Push-Location edge
lua test-driver.lua
Pop-Location
```

The existing hardware installation was tested for startup, commissioning, sensor reporting, subscriptions, backup reads and changes in the rating and contributing readings. The local tests exercise the sensor parser, configuration generator and driver logic with simulated inputs.

## Reporting issues and protecting privacy

When [opening an issue](https://github.com/Cnmdr888/qingping-cgs2-smartthings/issues), include the firmware version, hub model, failing step, expected result and observed behavior. Share only the relevant error text. Remove home and room names, addresses, account and device IDs, QR codes and setup codes from any excerpts.

Keep `.local/`, sign-in data, backups, pairing codes, Matter state and logs out of Git. This project does not distribute vendor executables or device credentials.

## License and credits

The source and documentation are available under the [MIT License](LICENSE). Retain the copyright and permission notices when redistributing the code.

- The Matter server and local controller adapt [ea/cgs2_decloud at the original revision](https://github.com/ea/cgs2_decloud/tree/8d550fe5af41193011515a5d5dd17f904bf20361). See the [upstream MIT notice](UPSTREAM-LICENSE.txt).
- SmartThings references include [Matter subscriptions](https://developer.smartthings.com/docs/edge-device-drivers/matter/device.html), [custom capabilities](https://developer.smartthings.com/docs/devices/capabilities/custom-capabilities/) and [capability translations](https://developer.smartthings.com/docs/devices/capabilities/capability-translations/).
