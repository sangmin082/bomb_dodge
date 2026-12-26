import Foundation

/// 광고 설정.
///
/// 광고 ID는 AdMob에 등록한 폭탄 피하기의 실제 값이다 (앱 ID는 `BombDodge/Info.plist`의
/// `GADApplicationIdentifier`). 실제 광고를 직접 누르면 계정이 정지될 수 있으니, 개발·테스트할 때는
/// AdMob 콘솔에서 본인 기기를 테스트 기기로 등록하거나 아래 값을 Google 테스트 ID로 잠시 바꿀 것:
///   배너 ca-app-pub-3940256099942544/2934735716 · 전면 …/4411468910 · 보상형 …/1712485313
enum MonetizationConfig {
    /// 배너 광고: 스테이지 지도 아래
    static let bannerAdUnitID = "ca-app-pub-1063542820867439/9577260937"
    /// 전면 광고: 몇 판에 한 번, 결과 화면에서 다음으로 넘어갈 때
    static let interstitialAdUnitID = "ca-app-pub-1063542820867439/8572492997"
    /// 보상형 광고: 실패했을 때 "광고 보고 이어하기"
    static let rewardedAdUnitID = "ca-app-pub-1063542820867439/9626554362"

    /// 전면 광고 노출 빈도: N판이 끝날 때마다 1회
    static let roundsPerInterstitial = 4
    /// 전면 광고 최소 간격 (초)
    static let minSecondsBetweenAds: TimeInterval = 150
}
