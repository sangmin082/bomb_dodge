# 폭탄 피하기 — iOS

경고가 뜬 칸을 피해 끝까지 살아남는 게임. SwiftUI로 만든 네이티브 iOS 앱.

- Bundle ID: `com.poktanpihagi.game`
- 한국어/영어 · 인터넷 없이 동작 (광고·결제 없음)

## 게임 규칙

1. 7×9 판 위의 주인공을 조이스틱(화면 아무 곳이나 누른 채 끌기)으로 움직인다.
2. 칸에 **경고**가 뜨고, 테두리가 가운데로 조여 들면 그 칸이 **터진다**.
3. 터지는 순간 그 칸에 서 있으면 목숨을 하나 잃는다. 목숨은 3개, 맞은 뒤 1.5초는 무적.
4. 폭발 한 묶음(웨이브)을 버티면 다음 단계. **통과한 단계 수가 기록**이다.
5. 단계가 오를수록 경고 시간이 짧아지고(1.5초 → 0.62초) 새 패턴이 나온다. 10단계마다 잃은 목숨 하나가 돌아온다.

### 패턴

| 패턴 | 처음 나오는 단계 | 내용 |
|---|---|---|
| 여기저기 `scatter` | 1 | 무작위 칸이 한꺼번에 (단계가 오르면 2~3번 연달아) |
| 가로줄 `rows` | 2 | 가로줄이 한 줄 걸러 번갈아 |
| 세로줄 `columns` | 3 | 세로줄이 한 줄 걸러 번갈아 |
| 체크무늬 `checker` | 4 | 체크무늬 두 쪽이 번갈아 |
| 십자 조준 `cross` | 5 | 경고가 뜨는 순간 내가 선 가로줄·세로줄 전체 |
| 밀물 `sweep` | 6 | 한쪽 끝에서 줄이 차례로 밀려온다. 터진 뒤쪽으로 넘어가야 한다 |
| 고리 `ring` | 8 | 바깥에서 조여 오거나(가운데가 안전) 가운데에서 퍼진다(테두리가 안전) |
| 추격 `chase` | 10 | 내 둘레 3×3이 계속 터진다 |
| 틈새 `slalom` | 12 | 두 칸짜리 틈만 뚫린 줄이 연달아, 틈은 줄마다 한 칸씩 옮겨 간다 |
| 안전지대 `islands` | 14 | 몇 칸만 남기고 전부 |

새 패턴은 처음 나오는 단계에서 반드시 나오고, 그 뒤로는 지금까지 열린 패턴 중에서 무작위(직전 패턴은 제외).

## 앱 구성

```
BombDodge/
  App/      BombDodgeApp.swift
  Engine/   Board.swift(판·칸·좌표) Random.swift(시드 난수) Wave.swift(패턴·웨이브 생성)
            Solver.swift(피할 길이 있는지 계산) Game.swift(한 판의 진행) AutoPilot.swift(자동 조종)
  Views/    HomeView / GameScreen / GameModel(프레임 진행) / BoardView(Canvas로 판 그리기) / RulesView / Theme / Records / Haptics
Tests/BombDodgeCoreTests/   엔진 단위 테스트 (Package.swift)
BombDodgeUITests/           시뮬레이터 플레이 테스트와 스크린샷
```

### 공정한 판 보장

- 칸이 정해진 폭발은 만들 때마다 `Solver`가 **어느 칸에서 시작해도 피할 길이 있는지** 따진다.
  시간을 잘게 나누고, 한 칸 옮기는 동안은 떠나는 칸·가는 칸 둘 다에 걸친 것으로 치고, 속도는 실제의 80%로 잡는다(사람 손에 여유가 남게).
  길이 없으면 경고 시간과 간격을 15%씩 늘려 다시 만든다.
- 플레이어를 겨냥하는 패턴(십자 조준·추격)은 경고 시간을 넉넉히(0.7~0.8초 이상) 둔다.
- 테스트(`testAutoPilotSurvivesWithoutAHit`)에서 **보이는 경고만 보고 움직이는 자동 조종**이 25개 판을 한 번도 맞지 않고 60단계까지 간다.
- 자동 조종은 첫 화면의 시범 플레이에도 쓴다.

## 빌드

로컬(Mac): `BombDodge.xcodeproj`를 Xcode 26+로 열고 실행.
엔진 테스트는 Mac 없이도 가능: `swift test` (리눅스 Swift 툴체인 OK).

CI (GitHub Actions):

- `.github/workflows/ios.yml` — push/PR 시 엔진 테스트 + 서명 없이 컴파일 검증
- `.github/workflows/ui-tests.yml` — 시뮬레이터에서 주요 흐름을 눌러 보고 스크린샷을 아티팩트로 남김
- `.github/workflows/pages.yml` — `docs/`의 지원·개인정보 페이지를 gh-pages 브랜치로 복사
- `.github/workflows/testflight.yml` — Actions 탭 Run workflow 또는 `v*` 태그 푸시 시 TestFlight 업로드
  (다른 앱들과 같은 방식: `scripts/asc.py`가 번들 ID 등록·빌드 번호 결정, fastlane match 서명)

UI 테스트는 `-uiTestSeed <n>`(판 고정), `-uiTestAutoPilot YES`(주인공이 스스로 피함) 실행 인자를 쓴다.

시크릿과 첫 배포 절차는 [docs/RELEASE.md](./docs/RELEASE.md) 참고.
