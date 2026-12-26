import Foundation

/// 광고 설정.
///
/// 지금 들어 있는 값은 **Google이 공개한 테스트 ID**다 (테스트 광고만 나오고 수익은 없다).
/// AdMob 콘솔에서 이 앱(com.poktanpihagi.game)을 등록하고 배너·전면·보상형 광고 단위를 만든 뒤
/// 아래 세 값과 `BombDodge/Info.plist`의 `GADApplicationIdentifier`를 실제 값으로 바꾼다.
/// 실제 ID를 넣은 뒤에는 본인 광고를 누르지 말 것 (AdMob 콘솔에서 본인 기기를 테스트 기기로 등록).
enum MonetizationConfig {
    /// 배너 광고: 스테이지 지도 아래
    static let bannerAdUnitID = "ca-app-pub-3940256099942544/2934735716"
    /// 전면 광고: 몇 판에 한 번, 결과 화면에서 다음으로 넘어갈 때
    static let interstitialAdUnitID = "ca-app-pub-3940256099942544/4411468910"
    /// 보상형 광고: 실패했을 때 "광고 보고 이어하기"
    static let rewardedAdUnitID = "ca-app-pub-3940256099942544/1712485313"

    /// 전면 광고 노출 빈도: N판이 끝날 때마다 1회
    static let roundsPerInterstitial = 4
    /// 전면 광고 최소 간격 (초)
    static let minSecondsBetweenAds: TimeInterval = 150
}
