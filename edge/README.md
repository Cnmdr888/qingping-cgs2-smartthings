# Qingping CGS2 Matter 전용 Edge 드라이버

칭핑 내부 Matter 서버 v2와 함께 쓰는 SmartThings 드라이버입니다.
NAS나 별도 중계 서버가 필요하지 않습니다.

## 기기 화면

온도, 습도, CO2, PM2.5, PM10, eTVOC 추정 농도(ppb), 소음(dB), 배터리 잔량(%),
PM2.5·PM10·CO₂·VOC 지수를 반영하는 종합 공기질 등급을 제공합니다.
PM1.0 capability와 데이터 전송은 의도적으로 포함하지 않았습니다.
환기처럼 원인이 중요한 자동화에는 개별 측정값을 선택하세요. 공기질 등급으로 설정한 루틴은 네 항목 중 어느 하나로도 작동할 수 있습니다.

## 공기질 등급 결정 항목

상세 화면의 종합 공기질 다음에 **공기질 등급 결정 항목**을 배치했습니다. 대시보드는 기존 종합 등급을 유지합니다.

- 한 항목이 등급을 결정하면 `CO₂ 2100 ppm`처럼 표시합니다. VOC는 판정에 사용하는 원본 지수를 표시하고 기존 eTVOC 카드는 ppb를 유지합니다.
- 여러 항목이 공동으로 가장 나쁘면 `CO₂ 2200 ppm · VOC 지수 121`처럼 함께 표시합니다.
- 네 항목 모두 좋으면 ‘모든 항목 좋음’, 일부 값만 유효하면 ‘측정된 3개 항목 좋음’과 같이 표시합니다. 유효한 값이 없으면 ‘측정값 없음’으로 바뀝니다.
- 등급이 같아도 원인이나 해당 수치가 바뀌면 갱신합니다. 등급과 원인이 그대로일 때는 수치만 바뀐 이벤트의 기록 표시를 끕니다.
- 센서 보고를 약 1초간 모아 계산하므로 개별 센서 카드와 표시 시점이 잠시 다를 수 있습니다.

계정별 식별자는 [설치 안내](../README.md)에 따라 로컬에서 생성합니다.

## 종합 공기질 등급

칭핑 본체의 실시간 측정값을 기기 펌웨어의 구간으로 분류한 뒤, 유효한 항목 중 가장 나쁜 등급을 표시합니다.
아래 표의 숫자는 각 등급의 상한입니다. 등호를 포함하며 빈 구간은 건너뜁니다.

| SmartThings 값 | PM2.5 (μg/m³) | PM10 (μg/m³) | CO₂ (ppm) | VOC Index |
|---|---:|---:|---:|---:|
| good | 9 | 54 | 1,000 | 37 |
| moderate | 35 | 154 | 2,000 | 120 |
| slightlyUnhealthy | 55 | 254 | — | — |
| unhealthy | 125 | 354 | 3,000 | 293 |
| veryUnhealthy | 225 | 424 | 3,000 초과 | 293 초과 |
| hazardous | 225 초과 | 424 초과 | — | — |

기기에서 확인한 미국 설정(`standard=16385`)을 사용합니다. 칭핑에서 지역 기준을 바꿔도 이 드라이버 설정은 자동으로 바뀌지 않습니다.
칭핑의 VOC Index 0–3과 4–37은 각각 Excellent와 Good이며, SmartThings에서는 둘 다 good입니다.
가스의 Slightly high, High, Very high는 각각 moderate, unhealthy, veryUnhealthy로 대응시켰습니다.
이 대응표는 스마트싱스 표시용입니다. 별도의 의학적 위험 기준이나 실외 AQI로 사용할 수 없습니다.

한 보고에서 여러 수치가 바뀌면 약 1초간 모아 등급을 한 번 갱신합니다. 무효 값은 즉시 계산에서 빼고,
5분 이상 수신하지 못한 값은 다음 계산 때 제외합니다. 전부 빠지면 unknown입니다.
칭핑의 기본 Matter 공기질 값은 PM2.5만 반영하므로 이 드라이버는 해당 값 대신 원본 VOC 지수를 구독합니다.
기기의 Matter 서버와 Qingping+ 앱은 그대로입니다.

### 확인 근거와 한계

펌웨어 4.5.6_0175의 AirEvalution::initHash(0x56a9e8), getEvaluationInfo(0x56dd3c),
AirData::setValue(0x5366e4)에서 항목별 구간과 경계 포함 여부를 확인했습니다.
[칭핑 종합 원칙](https://www.qingping.co/environment-rating-guide/index.html?lang=en)과
[공식 세부 지표](https://www.qingping.co/environment-rating-guide/indicators.html?lang=en)는 PM2.5, PM10, CO₂, 포름알데히드를 다룹니다.
이 프로젝트에서는 VOC를 포함해 실시간으로 판정합니다.
공통 가이드와 본체의 CO₂ 단계 수 및 일부 경계가 달라 본체를 우선했습니다. 모바일 앱의 시간 평균과 종합 결과가 동일한지는 검증하지 않았습니다.

## 데이터 계약

Matter endpoint 1: AirQuality(0x005B), CO2(0x040D), PM2.5(0x042A), PM10(0x042D),
TVOC(0x042E), PowerSource(0x002F).
Endpoint 2: TemperatureMeasurement(0x0402).
Endpoint 3: RelativeHumidityMeasurement(0x0405).
Endpoint 1의 제조사 클러스터 0xFFF1FC01: attribute 0 = NoiseLevel(single, nullable),
attribute 1 = VocIndex(uint16, nullable).
배터리 BatPercentRemaining은 Matter 규격에 따라 실제 %의 2배로 전송하며 드라이버에서 나눕니다.
값이 바뀌면 Matter 구독 보고로 수신하며, 120초 주기 읽기는 통신 복구 보조용입니다. 앱의 새로고침도 지원합니다.

## 구독과 복구

- 초기화, 새로고침, 120초 보조 조회 시 9개 경로를 하나의 Matter 읽기 요청으로 묶습니다.
- 기기별로 초기화가 겹쳐도 구독 목록과 타이머를 한 번만 등록합니다. 드라이버를 다시 시작하면 새로 등록합니다.
- 보조 조회 직전까지 90초 이상 지정된 경로에서 아무 응답도 받지 못했다면 구독을 다시 요청합니다.
  재시도 간격은 최소 15분입니다. 센서값이 일정해도 보고가 없을 수 있으므로 이 조건으로 오프라인 판정을 내리지 않습니다.
- 지정된 엔드포인트의 보고만 처리합니다. 값이 없거나 범위를 벗어날 경우 이전 측정값이 앱에 남을 수 있습니다.
- eTVOC는 부동소수점 전송 오차를 제거해 소수점 한 자리까지 전달합니다.
- 공기질 등급 목록을 초기화 시 직접 등록합니다.

소스 폴더에서 `lua test-driver.lua`로 기기 없이 모의 시험을 실행할 수 있습니다(Lua 5.3).
시험 파일은 허브에 설치되는 패키지에 포함되지 않습니다.

## VOC

기본 앱 4.5.6_0175의 AppUtils::convert2CurrentUnitValue를 읽기 전용 분석했습니다.
ppb 표시 분기는 다음 계산을 사용합니다.

```
min(2999, (ln(501 - VOC_Index) - 6.24) * -2215.4)
```

이는 칭핑의 지수 기반 eTVOC 추정 농도입니다. 실제 가스 농도를 직접 측정한 결과나
독립적인 화학 분석값으로 해석하면 안 됩니다. 원시 SGP 값(/debug/tvoc)은 농도가 아니므로
직접 ppb로 표시하지 않습니다. 원시 VOC Index(/debug/etvoc)는 별도로 보존합니다.

## 참고

공식 제품 사양: https://shop.qingping.co/products/qingping-air-monitor
기반 Matter 서버: https://github.com/ea/cgs2_decloud (MIT)
SmartThings 공식 드라이버의 cluster_base API 및 단위 표기 참고:
https://github.com/SmartThingsCommunity/SmartThingsEdgeDrivers/tree/main/drivers/SmartThings/matter-sensor

[Matter 구독 관리](https://developer.smartthings.com/docs/edge-device-drivers/matter/device.html) · [읽기 요청 병합](https://developer.smartthings.com/docs/edge-device-drivers/matter/interaction_model.html)
