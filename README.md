# Qingping Air Monitor 2 × SmartThings

**비공식 커뮤니티 프로젝트 · v0.1.0-beta · [설치](#설치-전-확인) · [공기질 판정표](edge/README.md#종합-공기질-등급) · [업데이트와 복구](#업데이트와-복구)**

Qingping Air Monitor 2(CGS2)의 측정값을 **Matter over Wi-Fi**로 SmartThings 허브에 전달합니다. 칭핑 본체에서 센서를 읽고 허브의 Edge 드라이버가 종합 공기질과 등급을 결정한 항목을 표시합니다. Qingping+ 앱도 계속 사용할 수 있고, 설치 후 PC나 NAS를 계속 켜 둘 필요가 없습니다.

> **English** · Connect a Qingping Air Monitor 2 (CGS2) to SmartThings over Wi-Fi. The Matter server runs on the monitor. A custom Edge driver on the hub reports noise, battery level and the readings behind the overall air quality rating. No separate server is required. The integration ran on firmware `4.5.6_0175` with SmartThings Station. A fresh installation of this unofficial beta still needs end-to-end testing. Setup requires ADB access and the SmartThings CLI. The installation guide and custom labels are in Korean.

```text
칭핑 기본 앱 ── 센서 파일 ── 본체의 Matter 서버 ── Wi-Fi ── SmartThings 허브
     │                                                     │
  Qingping+ 유지                                    Edge 드라이버 → 앱·루틴
```

**이미 이 프로젝트로 연동한 기기라면** 기존 등록을 유지하고 [업데이트와 복구](#업데이트와-복구)를 먼저 확인하세요. 이 저장소에는 기기별 설정이나 등록 정보가 포함되지 않습니다.

## 스마트싱스 표시 예시

다음은 기능을 설명하기 위한 가상 측정값입니다. 미세먼지가 낮아도 CO₂나 VOC 지수가 높으면 원인을 바로 확인할 수 있습니다.

| PM2.5 · PM10 (µg/m³) | CO₂ (ppm) | VOC 지수 | 공기질 | 공기질 등급 결정 항목 |
|---|---:|---:|---|---|
| 6 · 12 | 750 | 28 | 좋음 | 모든 항목 좋음 |
| 6 · 12 | 2,100 | 28 | 나쁨 | CO₂ 2100 ppm |
| 6 · 12 | 2,100 | 150 | 나쁨 | CO₂ 2100 ppm · VOC 지수 150 |

## 기능

| 스마트싱스 항목 | 표시와 동작 |
|---|---|
| 공기질 | PM2.5, PM10, CO₂, VOC 지수 중 가장 나쁜 유효 등급 |
| 공기질 등급 결정 항목 | 예시 `CO₂ 2100 ppm` 또는 `CO₂ 2100 ppm · VOC 지수 150`. 공동 원인도 함께 표시 |
| 온도와 습도 | °C, 상대습도 % |
| 이산화탄소 | ppm |
| 미세먼지와 초미세먼지 | PM10과 PM2.5를 µg/m³로 표시. 출력이 없는 PM1.0은 제외 |
| 휘발성 유기화합물 | eTVOC 추정 농도(ppb). 등급을 계산할 때는 변환 전 VOC 지수 사용 |
| 소음과 배터리 | dB, 잔량 % |
| 갱신 | 본체에서 5초마다 읽고 변경된 값을 구독 보고로 전달. 수동 새로고침과 120초 보조 조회 지원 |

약 1초간 수신값을 모아 판정하며, 등급이 같아도 원인과 수치는 갱신합니다. 환기 루틴은 CO₂, 공기청정기 루틴은 PM2.5처럼 목적에 맞는 개별 수치를 조건으로 쓸 수 있습니다.

- [판정표와 VOC 환산식](edge/README.md)에는 펌웨어의 미국식 미세먼지 기준과 SmartThings 등급 대응을 정리했습니다. 칭핑에서 지역 설정을 바꿔도 자동으로 동기화되지 않습니다.
- 종합 등급은 이 드라이버에서 계산합니다. Qingping+ 화면이나 공식 실외 AQI와의 일치를 보장하지 않습니다. 다른 Matter 컨트롤러가 읽는 기본 AirQuality 속성은 PM2.5 기준입니다.
- 기기 화면 제어, 센서 보정, 알람 변경, 기존 기록 가져오기는 지원하지 않습니다.

## 설치 전 확인

실기에서 확인한 조합은 **CGS2 펌웨어 `4.5.6_0175` · Linux ARM64 · Node.js `22.23.4` · SmartThings Station**입니다. SmartThings 허브 v4와 다른 펌웨어는 별도 검증이 필요합니다. 이 프로젝트는 개인용 비공식 연동이며 개발용 Matter 식별자를 사용합니다. 등록 중 미인증 기기 안내가 표시될 수 있습니다.

> **시작하기 전에** · 이 가이드는 Air Monitor 2(CGS2) 전용입니다. Lite나 1세대의 호환성은 확인하지 않았습니다. 자동 시작 설정은 기기의 부팅 파일을 수정합니다. 3단계에서 백업을 확인한 뒤 진행하세요. 계정별 드라이버 생성은 로컬에서 시험했고, 새 기기에서 전체 설치를 처음부터 반복하는 시험은 아직 진행하지 않았습니다.

1. 칭핑에 USB 전원을 연결하고 기본 앱과 Wi-Fi가 정상 동작하는지 확인합니다. PC, 휴대폰, 칭핑, 허브를 서로 통신할 수 있는 같은 LAN에 둡니다. 기기 사이의 mDNS와 로컬 IPv6 통신이 필요합니다. 고정 IP는 선택 사항입니다.
2. PC에 Node.js 22와 npm, [Android Platform Tools](https://developer.android.com/tools/releases/platform-tools), [SmartThings CLI](https://developer.smartthings.com/docs/sdks/cli/)를 준비합니다. 아래 명령은 **저장소 루트에서 PowerShell 7**로 실행합니다. 각 단계에서 오류가 나면 원인을 확인하고 진행하세요.
3. 소유한 칭핑의 디버그 메뉴에서 ADB와 Wi-Fi 디버깅을 잠시 켭니다. 아래 작업에는 기기 자체에서 제공하는 관리자 셸과 쓰기 가능한 `/data`, `/oem`이 필요합니다. 작업 후 Wi-Fi 디버깅을 끄고 센서 갱신이 유지되는지 확인하세요. 디버그 센서 파일 생성은 유지해야 합니다.

GitHub에서 **Code → Download ZIP**으로 소스를 받아 압축을 풀거나 Git으로 복제합니다. `README.md`, `matter`, `edge`가 함께 보이는 폴더에서 PowerShell을 열고 1~7단계를 같은 창에서 진행하세요.

### 1. 칭핑 연결과 사전 점검

```powershell
$ip = Read-Host '공유기에서 확인한 칭핑 IPv4 주소'
$target = "${ip}:5555"
$base = '/data/bin/qp-matter'
adb connect $target
adb -s $target shell 'id; uname -m; df -k /data /oem; ls -l /oem/bin/start.sh'
adb -s $target shell 'cd /data/etc/debug && ls -l temperature humidity co2 pm25 pm10 etvoc noise battery'
adb -s $target shell 'ls -ld /data/bin/qp-matter /data/matter 2>/dev/null || true'
```

`aarch64`와 센서 파일 8개를 확인하세요. 잠시 뒤 다시 조회해 파일이 갱신되는지도 확인합니다. Node 실행 파일과 번들 두 개에 약 126MiB가 필요하며 등록 정보와 여유 공간이 추가로 필요합니다. **이미 설치 경로나 등록 정보가 있으면 초기 설치를 중단**하고 아래 업데이트 절차를 사용하세요.

### 2. PC에서 서버와 등록 도구 빌드

```powershell
New-Item -ItemType Directory -Force .local | Out-Null
foreach ($part in 'matter','tools') {
    npm --prefix $part ci
    if ($LASTEXITCODE) { throw "$part 의존성 설치 실패" }
    npm --prefix $part run build
    if ($LASTEXITCODE) { throw "$part 빌드 실패" }
}
node matter/test-sensors.mjs
node scripts/test-config.mjs
```

칭핑에 올릴 실행 파일은 Linux ARM64용입니다. 아래 예시는 [공식 Node 배포 파일과 체크섬](https://nodejs.org/dist/v22.23.4/)을 사용합니다.

```powershell
$release = 'node-v22.23.4-linux-arm64'
$archive = ".local/$release.tar.xz"
Invoke-WebRequest "https://nodejs.org/dist/v22.23.4/$release.tar.xz" -OutFile $archive
$expected = '6287aa46b6c375d816e63ae66d024fbbfd70404825aabdfdf898a970871d2f4b'
if ((Get-FileHash $archive -Algorithm SHA256).Hash -ne $expected) { throw '체크섬 불일치' }
tar -xf $archive -C .local "$release/bin/node"
```

### 3. 본체에 설치하고 센서 확인

먼저 부팅 파일을 PC의 비공개 폴더에 보관합니다. 기존 파일을 덮어쓰지 않도록 새 설치 경로를 만든 후 프로그램만 전송합니다.

```powershell
adb -s $target pull /oem/bin/start.sh .local/start-before.sh
if ($LASTEXITCODE) { throw '백업 실패' }
adb -s $target shell 'test ! -e /data/matter && mkdir -p /data/bin && mkdir /data/bin/qp-matter'
if ($LASTEXITCODE) { throw '기존 설치 또는 경로 확인 필요' }
foreach ($file in ".local/$release/bin/node",'matter/dist/qp-air-quality.mjs','tools/dist/qp-ctl.mjs','device/service.sh','device/ctl.sh','device/autostart.sh','device/create-config.mjs') {
    adb -s $target push $file "$base/"
    if ($LASTEXITCODE) { throw "전송 실패 $file" }
}
adb -s $target shell "cd $base && chmod 755 node && ./node create-config.mjs && sh service.sh start && sleep 45 && sh service.sh status"
adb -s $target shell "tail -5 /tmp/qp-matter.log"
```

`running`은 감시 프로세스가 실행 중이라는 뜻입니다. 로그에 실제 센서값이 들어오는지도 확인합니다. `create-config.mjs`는 기기별 무작위 등록 설정과 일련번호를 한 번만 생성합니다. 이 파일은 PC에 복사하거나 공유하지 마세요.

서버는 시작 시 본체의 `wlan0`에 IPv6 링크 로컬 주소가 생기도록 `addr_gen_mode`를 설정합니다. 공유기 설정과 제조사 서비스는 변경하지 않습니다.

### 4. 등록 창을 열고 SmartThings에 추가

본체의 임시 관리 도구를 첫 Matter 관리자로 등록합니다. 아래 첫 줄은 처음 한 번만 실행합니다.

```powershell
adb -s $target shell "sh $base/ctl.sh commission --ip=127.0.0.1"
adb -s $target shell "sh $base/ctl.sh read"
adb -s $target shell "sh $base/ctl.sh open-window --window-seconds=900"
```

SmartThings 앱에서 **기기 추가 → Matter → 설정 코드 입력**으로 들어가 해당 허브를 선택하고 `MANUAL PAIRING CODE`를 입력합니다. 화면 순서는 앱 버전에 따라 다를 수 있습니다. 등록 창은 15분 동안 열립니다. 만료되면 마지막 줄만 다시 실행하세요. 등록 코드가 포함된 터미널이나 로그를 공유하지 마세요.

<details>
<summary>QR 코드로 등록하기</summary>

수동 코드 대신 처음부터 아래 명령으로 등록 창을 엽니다. PC에 Python 3이 필요하며 QR은 로컬 터미널에서만 그립니다. 화면을 넓히고 휴대폰으로 스캔하세요.

```powershell
python -m pip install qrcode
$env:PYTHONIOENCODING = 'utf-8'
adb -s $target shell "sh $base/ctl.sh open-window --window-seconds=900 --qr-only" | python scripts/pair-qr.py
```
</details>

센서와 등록이 정상일 때만 자동 실행을 켭니다. 원본은 기기의 `/oem/bin/start.sh.qp-before`에 보관하고, 기존 부팅 스크립트 끝에 서비스 시작 구문을 추가합니다.

```powershell
adb -s $target shell "sh $base/autostart.sh enable"
```

### 5. 개인 계정용 Edge 드라이버 생성

스마트싱스 기본 드라이버로도 기기가 등록될 수 있습니다. 종합 판정, 원인 표시, 소음과 배터리, PM1.0 항목 제거는 전용 드라이버가 담당합니다.

**최초 등록** 시 아래 명령으로 삼성계정에 로그인하고 사용자 정의 기능을 생성합니다. 계정에 이미 같은 기능이 있다면 `smartthings capabilities <기존기능ID> 1 -j -o .local/capability.json`으로 정보를 저장하고 생성 단계를 건너뜁니다.

```powershell
smartthings devices
smartthings capabilities:create -i edge/capability/definition.json -j -o .local/capability.json
$cap = (Get-Content .local/capability.json -Raw | ConvertFrom-Json).id
smartthings capabilities:presentation:create $cap 1 -i edge/capability/presentation.json
```

화면 정의가 이미 있다면 마지막 명령은 생략합니다. 기존 정의를 수정할 때는 `capabilities:presentation:update`를 사용하세요. 아래 명령은 한국어 제목을 기본 언어에도 적용하고, 본인 계정의 식별자를 넣은 드라이버를 `.local/driver`에 생성합니다.

```powershell
$cap = (Get-Content .local/capability.json -Raw | ConvertFrom-Json).id
foreach ($lang in 'ko','en') {
    smartthings capabilities:translations:upsert $cap 1 -i "edge/capability/$lang.json"
    if ($LASTEXITCODE) { throw '번역 등록 실패' }
}
node scripts/render-edge.mjs config
smartthings presentation:device-config:create -i .local/device-config.json -j -o .local/presentation.json
node scripts/render-edge.mjs driver
smartthings edge:drivers:package .local/driver --build-only .local/qingping-edge.zip
```

`edge/`는 템플릿입니다. 업로드할 때는 **`.local/driver`** 를 사용합니다. 같은 계정의 기존 드라이버를 업데이트하려면 기존 패키지의 `packageKey`와 일치하는지 먼저 확인하세요. 이 저장소의 기본값은 계정 정보가 없는 새 패키지용입니다. 필요하면 생성 후 `.local/driver/config.yml`에서만 수정하세요.

### 6. 허브에 드라이버 설치

`smartthings devices`에서 대상 허브와 **방금 등록한 CGS2**의 ID를 확인합니다. `smartthings edge:channels`에서 본인이 소유한 채널을 선택합니다. 없으면 `smartthings edge:channels:create`로 개인용 채널을 생성합니다. 약관 URL을 요구하면 해당 배포에 맞는 URL을 사용하세요. 채널 등록은 허브별로 한 번만 필요합니다.

```powershell
$hub = Read-Host 'SmartThings 허브 ID'
$channel = Read-Host '개인 채널 ID'
$device = Read-Host 'Qingping CGS2 기기 ID'
smartthings edge:channels:enroll $hub --channel $channel
smartthings edge:drivers:package .local/driver -j -o .local/driver-upload.json
$driver = (Get-Content .local/driver-upload.json -Raw | ConvertFrom-Json).driverId
smartthings edge:channels:assign $driver --channel $channel
smartthings edge:drivers:install $driver --hub $hub --channel $channel
smartthings devices $device
```

허브와 기기 ID를 확인한 뒤 **다른 드라이버가 연결돼 있을 때만** 다음 명령으로 교체합니다. 다른 개발용 Matter 기기도 같은 테스트 식별자를 사용할 수 있습니다.

```powershell
smartthings edge:drivers:switch $device --hub $hub --driver $driver
```

### 7. 설치 확인

```powershell
smartthings devices:health $device
smartthings devices:commands $device refresh:refresh
smartthings devices:status $device
adb -s $target shell "sh $base/service.sh status"
adb disconnect $target
```

- 기기가 `ONLINE`이고 앱에 **공기질 → 공기질 등급 결정 항목**과 센서가 표시되는지 확인합니다. 값이 일정할 때는 마지막 변경 시각도 그대로일 수 있습니다.
- 제목이 영어로 남아 있으면 번역 등록 후 화면 구성과 드라이버를 다시 생성했는지 확인합니다. 앱이 기존 구성을 잠시 표시할 수 있습니다.
- 소음이나 배터리가 비면 전용 드라이버가 선택됐는지 확인합니다. 전체 데이터가 멈추면 본체 센서 파일, 서비스 로그와 허브 연결을 확인합니다.
- 기본 앱이 기록한 센서 파일이 120초보다 오래되면 서버가 무효 처리합니다. 개별 카드는 이전 값을 유지할 수 있습니다. 유효한 항목이 없으면 종합 등급은 ‘알 수 없음’으로 바뀝니다.

## 업데이트와 복구

**기존 연동 유지** — Edge만 변경할 때 칭핑에 파일을 다시 올릴 필요가 없습니다. 같은 계정의 기존 기능 ID, 화면 ID와 패키지 키를 사용하고 드라이버를 빌드해 기존 채널과 허브에 설치합니다. 기존 기기를 삭제하거나 다시 등록하지 마세요.

**본체 업데이트** — 등록 설정과 상태를 백업하고 서비스 중지 후 변경한 번들만 교체합니다. `config.env`, `/data/matter`, `.matter-ctl`은 유지합니다. 기기 펌웨어를 바꾸면 센서 파일, 부팅 스크립트와 실행 파일 호환성을 다시 점검하세요. 이전 설치에 `ctl.sh`나 `autostart.sh`가 없다면 해당 보조 스크립트만 먼저 복사합니다.

**자동 실행 중지** — 1단계의 연결 변수를 설정하고 다음 명령을 실행합니다. 설치 이후 부팅 파일이 달라졌다면 복원 스크립트가 중단됩니다. 이 경우 변경분을 확인하고 관리 구문만 제거하세요. 이 명령은 페어링 정보와 프로그램을 지우지 않습니다.

```powershell
adb -s $target shell "sh $base/service.sh stop && sh $base/autostart.sh disable"
```

## 개발 및 검증

| 경로 | 내용 |
|---|---|
| [matter](matter) | 센서 읽기, eTVOC 변환, Matter 서버와 제조사 클러스터 |
| [tools](tools) | 본체에서 실행하는 로컬 Matter 관리자와 등록 창 |
| [device](device) | 기기별 설정 생성, 서비스 감시, 로그 순환, 자동 시작과 복원 |
| [edge](edge) | Lua 드라이버, 등급 계산, 프로필, 한국어 표시와 테스트 |
| [scripts](scripts) | 계정별 패키지 생성, QR 표시와 설정 테스트 |

```powershell
node matter/test-sensors.mjs
node scripts/test-config.mjs
Push-Location edge
lua test-driver.lua
Pop-Location
```

실기에서는 기존 설치 조합의 부팅, Matter 등록, 센서 수신, 구독과 보조 조회, 종합 등급 변화 및 원인 수신을 확인했습니다. 저장소용으로 정리한 새 설정 생성과 계정별 템플릿은 로컬에서 검증했습니다. 빈 기기부터 재설치하는 전체 과정과 다른 허브로 이전하는 과정은 추가 검증이 필요합니다.

## 문제 제보와 개인정보

[이슈](https://github.com/Cnmdr888/qingping-cgs2-smartthings/issues)에 펌웨어 버전, 허브 모델, 실패한 단계, 예상 동작과 실제 동작을 적어 주세요. 오류 문구는 필요한 부분만 발췌하세요. 집·방 이름, IP·MAC 주소, 계정·기기 ID와 등록 코드가 보이는 화면이나 명령 출력은 올리지 마세요.

`.local/`의 계정별 생성물, 로그인 정보, 기기 백업, 페어링 코드와 QR, Matter 등록 데이터, 앱 로그는 Git에 추가하지 마세요. 장치 계정 정보와 제조사 실행 파일은 포함하지 않습니다. 기기에서 생성된 등록 설정은 접근을 제한하고 별도로 보관하세요.

## 라이선스와 출처

이 프로젝트의 소스와 문서는 [MIT 라이선스](LICENSE)로 배포합니다. 복사하거나 수정한 코드를 배포할 때는 원저작자 고지와 라이선스 전문을 함께 보존하세요.

- Matter 서버와 로컬 관리 도구는 [ea/cgs2_decloud의 해당 버전](https://github.com/ea/cgs2_decloud/tree/8d550fe5af41193011515a5d5dd17f904bf20361)을 수정했습니다. [원저작자 MIT 고지](UPSTREAM-LICENSE.txt)를 포함합니다.
- SmartThings 참고 자료는 [Matter 기기 구독](https://developer.smartthings.com/docs/edge-device-drivers/matter/device.html), [사용자 정의 기능](https://developer.smartthings.com/docs/devices/capabilities/custom-capabilities/), [기능 번역](https://developer.smartthings.com/docs/devices/capabilities/capability-translations/)입니다.
