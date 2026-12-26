import Foundation
import Observation
import SwiftUI
import UIKit
#if canImport(AppTrackingTransparency)
import AppTrackingTransparency
#endif
#if canImport(GoogleMobileAds)
import GoogleMobileAds
#endif

/// 광고 관리 (AdMob).
/// - 배너: 스테이지 지도 아래에만.
/// - 전면: 몇 판에 한 번, 결과 화면에서 다음으로 넘어가는 버튼을 누를 때만.
/// 폭탄을 피하는 도중에는 어떤 광고도 띄우지 않는다.
@Observable
@MainActor
final class AdsManager: NSObject {
    /// UI 테스트·스크린샷(-uiTestReset)에서는 광고와 추적 허용 팝업을 아예 쓰지 않는다.
    let isEnabled = !UserDefaults.standard.bool(forKey: "uiTestReset")

    /// 광고 SDK가 시작되었는지 (배너를 올려도 되는 시점)
    private(set) var isStarted = false

    @ObservationIgnored private var roundsSinceLastAd = 0
    @ObservationIgnored private var lastAdShownAt: Date?
    @ObservationIgnored private var retryScheduled = false

    #if canImport(GoogleMobileAds)
    @ObservationIgnored private var interstitial: InterstitialAd?
    #endif

    /// 배너를 보여도 되는가
    var showsBanner: Bool { isEnabled && isStarted }

    /// 앱 시작 후 1회 — 추적 허용(ATT)을 묻고 광고 SDK를 시작한다.
    func startAfterTrackingPrompt() {
        guard isEnabled, !isStarted else { return }
        #if canImport(AppTrackingTransparency)
        ATTrackingManager.requestTrackingAuthorization { [weak self] _ in
            // 허용/거부와 무관하게 SDK는 시작한다 (거부하면 맞춤형이 아닌 광고)
            Task { @MainActor in self?.startSDK() }
        }
        #else
        startSDK()
        #endif
    }

    private func startSDK() {
        guard !isStarted else { return }
        #if canImport(GoogleMobileAds)
        MobileAds.shared.start(completionHandler: nil)
        isStarted = true
        loadInterstitial()
        #endif
    }

    // MARK: - 전면

    /// 한 판이 끝날 때마다(성공이든 실패든) 호출 (빈도 계산용)
    func roundDidEnd() {
        roundsSinceLastAd += 1
    }

    /// 결과 화면의 버튼을 누를 때 호출 — 빈도 조건을 만족하면 전면 광고를 띄운다. 띄웠으면 true.
    @discardableResult
    func maybeShowInterstitial() -> Bool {
        guard isEnabled, isStarted else { return false }
        guard roundsSinceLastAd >= MonetizationConfig.roundsPerInterstitial else { return false }
        if let last = lastAdShownAt,
           Date().timeIntervalSince(last) < MonetizationConfig.minSecondsBetweenAds { return false }

        #if canImport(GoogleMobileAds)
        guard let ad = interstitial, let viewController = Self.topViewController() else {
            loadInterstitial()
            return false
        }
        roundsSinceLastAd = 0
        lastAdShownAt = Date()
        interstitial = nil
        ad.present(from: viewController)
        return true
        #else
        return false
        #endif
    }

    #if canImport(GoogleMobileAds)
    private func loadInterstitial() {
        guard interstitial == nil else { return }
        InterstitialAd.load(with: MonetizationConfig.interstitialAdUnitID,
                            request: Request()) { [weak self] ad, _ in
            Task { @MainActor in
                guard let self else { return }
                if let ad {
                    ad.fullScreenContentDelegate = self
                    self.interstitial = ad
                } else {
                    // 로드 실패(광고 재고 없음 등) — 잠시 후 재시도
                    self.scheduleRetry()
                }
            }
        }
    }

    private func scheduleRetry() {
        guard !retryScheduled else { return }
        retryScheduled = true
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(30))
            guard let self else { return }
            self.retryScheduled = false
            self.loadInterstitial()
        }
    }
    #endif

    static func topViewController() -> UIViewController? {
        let scene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
        guard let root = scene?.keyWindow?.rootViewController else { return nil }
        var top = root
        while let presented = top.presentedViewController {
            top = presented
        }
        return top
    }
}

#if canImport(GoogleMobileAds)
extension AdsManager: FullScreenContentDelegate {
    func adDidDismissFullScreenContent(_ ad: FullScreenPresentingAd) {
        loadInterstitial() // 다음 광고 미리 로드
    }

    func ad(_ ad: FullScreenPresentingAd, didFailToPresentFullScreenContentWithError error: Error) {
        loadInterstitial()
    }
}

/// 320×50 배너
struct BannerAdView: UIViewRepresentable {
    func makeUIView(context: Context) -> BannerView {
        let banner = BannerView(adSize: AdSizeBanner)
        banner.adUnitID = MonetizationConfig.bannerAdUnitID
        banner.rootViewController = AdsManager.topViewController()
        banner.load(Request())
        return banner
    }

    func updateUIView(_ uiView: BannerView, context: Context) {}
}
#endif

/// 지도 아래의 배너 자리. 광고를 쓸 수 없으면 아무것도 차지하지 않는다.
struct BannerSlot: View {
    @Environment(AdsManager.self) private var ads

    var body: some View {
        #if canImport(GoogleMobileAds)
        if ads.showsBanner {
            BannerAdView()
                .frame(width: 320, height: 50)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4)
                .background(Theme.cream)
        }
        #endif
    }
}
