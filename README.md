# 폭탄 피하기 — iOS

폭탄을 피해 깃발까지 가는 스테이지 게임. SwiftUI로 만든 네이티브 iOS 앱.

- Bundle ID: `com.poktanpihagi.game`
- 한국어/영어 · 광고 말고는 인터넷 없이 동작
- 광고(AdMob): 지도 아래 배너, 4판마다 결과 화면에서 넘어갈 때 전면, 실패했을 때 보상형("광고 보고 이어하기", 한 판에 한 번). 플레이 중에는 없음.
  광고 ID는 `BombDodge/Monetization/MonetizationConfig.swift`(단위)와 `Info.plist`(앱 ID)에 있다. 본인 광고는 누르지 말 것

## 게임 규칙

1. 스테이지마다 왼쪽에서 오른쪽으로 가는 길이 있다. 왼쪽에서 출발해 **오른쪽 끝 깃발**까지 가면 성공.
2. **칸을 누르면 그 칸까지 걸어간다.** 누른 채 끌면 손가락을 따라간다.
3. 길은 폭탄이 터지는 **방**들이 **좁은 통로**(안전지대)로 이어진 모양이다. 방에서는 폭탄이 정해진 박자로 되풀이해 놓이고,
   폭탄 둘레의 흰 고리가 다 줄어들면 터진다.
4. 터지는 순간 그 칸에 서 있으면 목숨을 하나 잃고 **마지막으로 지난 통로**로 돌아간다. 목숨은 3개.
5. 깼을 때 남은 목숨만큼 별을 받는다(안 맞으면 ★3). 깨면 다음 스테이지가 열린다.

스테이지는 60개, 10개씩 여섯 세계(풀밭·사막·설원·용암 동굴·밤의 도시·우주 정거장)로 나뉜다.
뒤로 갈수록 구간이 늘고(2개 → 6개) 박자가 빨라지며 새 패턴이 나온다.

### 뒤로 갈수록

- 박자가 빨라지고(폭탄이 놓인 뒤 터지기까지 1.0초 → 0.58초) 방이 길어진다.
- **겹친 방**: 26스테이지부터 한 방에서 두 패턴이 같이 돈다(41부터 둘). 두 번째 패턴은 성기게, 반 박 어긋나게 얹는다.
- **보스 스테이지**: 세계의 마지막 스테이지(10, 20, …)는 끝 방이 훨씬 길고(9~11칸), 20부터는 겹친 방이다.

### 오늘의 피하기

날짜(yyyymmdd)만으로 정해지는 길이 날마다 하나 나온다. 38~57스테이지 수준, 방 5개, 겹친 방 2개 + 긴 마지막 방.
기록(별)과 연속 일수를 기기에 저장한다.

### 패턴

| 패턴 | 처음 나오는 스테이지 | 내용 |
|---|---|---|
| `rows` | 1 | 가로줄이 한 줄 걸러 번갈아 |
| `gates` | 2 | 두 칸짜리 구멍이 뚫린 벽이 한 줄 걸러 |
| `columns` | 3 | 세로줄이 한 줄 걸러 번갈아 |
| `checker` | 5 | 체크무늬 두 쪽이 번갈아 |
| `wave` | 7 | 가로줄이 위나 아래로 차례차례 |
| `scatter` | 9 | 정해진 칸 묶음 셋이 돌아가며 |
| `shutter` | 12 | 세로줄이 옆으로 차례차례 |
| `lattice` | 15 | 격자 줄 세 벌이 돌아가며 |
| `patrol` | 19 | 세 칸 너비 덩어리가 좌우로 오가며 |
| `diamond` | 24 | 구간 가운데에서 마름모로 퍼지며 |
| `zigzag` | 32 | 빗금 네 벌이 차례차례 |
| `press` | 42 | 양쪽 끝에서 가운데로 조여 오며 |

표의 가로·세로는 엔진 좌표 기준이다(화면에는 길을 눕혀 그리므로 가로줄이 세로로 보인다).
새 패턴은 처음 나오는 스테이지의 첫 방에 나온다. 길은 스테이지 번호만으로 정해져 누구에게나 같다.

## 앱 구성

```
BombDodge/
  App/      BombDodgeApp.swift
  Engine/   Board.swift(칸·좌표) Random.swift(시드 난수) Course.swift(스테이지의 길·구간·패턴)
            Solver.swift(구간을 지나갈 길 찾기) Game.swift(한 판의 진행) AutoPilot.swift(자동 조종)
  Views/    MapView(스테이지 지도) / GameScreen / GameModel(프레임 진행·카메라) / BoardView(Canvas로 길 그리기)
            RulesView / Theme(색·세계·버튼) / StageProgress(별 기록) / Haptics
  Assets.xcassets/   주인공(서기·걷기·맞음·기쁨)·폭탄·폭발·깃발·별·하트·자물쇠·세계별 장식 (직접 그린 그림)
art/                 그림 원본(SVG), 주인공(player.py)·장식(characters.py)을 만드는 스크립트
Tests/BombDodgeCoreTests/   엔진 단위 테스트 (Package.swift)
BombDodgeUITests/           시뮬레이터 플레이 테스트와 스크린샷
```

### 지나갈 수 있는 길 보장

- 폭발이 주기적이라 (칸, 주기 안의 시각)만 보면 길을 찾을 수 있다. `Solver`가 구간을 만들 때마다
  **들어가는 통로에서 나가는 통로까지 가는 길**이 있는지 확인하고, 없으면 주기를 15%씩 늘려 다시 만든다.
  한 칸 옮기는 동안은 떠나는 칸·가는 칸 둘 다에 걸친 것으로 치고, 속도는 실제의 80%로 잡는다(사람 손에 여유가 남게).
- 테스트(`testAutoPilotClearsEveryStageWithoutAHit`)에서 자동 조종이 **60개 스테이지를 모두 한 번도 안 맞고** 깬다.

## 빌드

로컬(Mac): `BombDodge.xcodeproj`를 Xcode 26+로 열고 실행.
엔진 테스트는 Mac 없이도 가능: `swift test` (리눅스 Swift 툴체인 OK).

CI (GitHub Actions):

- `.github/workflows/ios.yml` — push/PR 시 엔진 테스트 + 서명 없이 컴파일 검증
- `.github/workflows/ui-tests.yml` — 시뮬레이터에서 주요 흐름을 눌러 보고 스크린샷을 아티팩트로 남김
- `.github/workflows/pages.yml` — `docs/`의 지원·개인정보 페이지를 gh-pages 브랜치로 복사
- `.github/workflows/testflight.yml` — Actions 탭 Run workflow 또는 `v*` 태그 푸시 시 TestFlight 업로드
  (다른 앱들과 같은 방식: `scripts/asc.py`가 번들 ID 등록·빌드 번호 결정, fastlane match 서명)

UI 테스트는 `-uiTestAutoPilot YES`(주인공이 스스로 골인 지점까지 감), `-stage.stars.<n> <별>`(깬 기록 미리 넣기), `-uiTestFreeRevive YES`(광고 없이 이어하기), `-uiTestDailyNumber <yyyymmdd>`(오늘의 피하기 날짜 고정) 실행 인자를 쓴다.

시크릿과 첫 배포 절차는 [docs/RELEASE.md](./docs/RELEASE.md) 참고.
