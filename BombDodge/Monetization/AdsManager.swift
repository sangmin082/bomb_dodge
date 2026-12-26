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
/// - 보상형: 실패했을 때 사용자가 "광고 보고 이어하기"를 직접 고를 때만.
/// 폭탄을 피하는 도중에는 어떤 광고도 띄우지 않는다.
@Observable
@MainActor
final class AdsManager: NSObject {
    /// UI 테스트·스크린샷(-uiTestReset)에서는 광고와 추적 허용 팝업을 아예 쓰지 않는다.
    let isEnabled = !UserDefaults.standard.bool(forKey: "uiTestReset")

    /// 광고 SDK가 시작되었는지 (배너를 올려도 되는 시점)
    private(set) var isStarted = false
    /// 보상형 광고가 로드되어 바로 보여줄 수 있는지
    private(set) var rewardedReady = false

    @ObservationIgnored private var roundsSinceLastAd = 0
    @ObservationIgnored private var lastAdShownAt: Date?
    @ObservationIgnored private var retryScheduled = false
    @ObservationIgnored private var rewardedRetryScheduled = false
    @ObservationIgnored private var rewardedCompletion: ((Bool) -> Void)?
    @ObservationIgnored private var rewardEarned = false

    #if canImport(GoogleMobileAds)
    @ObservationIgnored private var interstitial: InterstitialAd?
    @ObservationIgnored private var rewarded: RewardedAd?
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
        loadRewarded()
        #endif
    }

    // MARK: - 보상형

    /// 보상형 광고 표시 — 끝까지 봐서 보상을 얻으면 completion(true), 중간에 닫거나 실패하면 false
    func showRewarded(completion: @escaping (Bool) -> Void) {
        #if canImport(GoogleMobileAds)
        guard let ad = rewarded, let viewController = Self.topViewController() else {
            completion(false)
            loadRewarded()
            return
        }
        rewarded = nil
        rewardedReady = false
        rewardedCompletion = completion
        rewardEarned = false
        // 보상형을 본 직후에 전면이 또 뜨지 않게 한다.
        lastAdShownAt = Date()
        ad.present(from: viewController) { [weak self] in
            Task { @MainActor in self?.rewardEarned = true }
        }
        #else
        completion(false)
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

    private func loadRewarded() {
        guard rewarded == nil else { return }
        RewardedAd.load(with: MonetizationConfig.rewardedAdUnitID,
                        request: Request()) { [weak self] ad, _ in
            Task { @MainActor in
                guard let self else { return }
                if let ad {
                    ad.fullScreenContentDelegate = self
                    self.rewarded = ad
                    self.rewardedReady = true
                } else {
                    guard !self.rewardedRetryScheduled else { return }
                    self.rewardedRetryScheduled = true
                    Task { [weak self] in
                        try? await Task.sleep(for: .seconds(30))
                        guard let self else { return }
                        self.rewardedRetryScheduled = false
                        self.loadRewarded()
                    }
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
        if ad is RewardedAd {
            let completion = rewardedCompletion
            rewardedCompletion = nil
            completion?(rewardEarned)
            loadRewarded()
        } else {
            loadInterstitial() // 다음 광고 미리 로드
        }
    }

    func ad(_ ad: FullScreenPresentingAd, didFailToPresentFullScreenContentWithError error: Error) {
        if ad is RewardedAd {
            let completion = rewardedCompletion
            rewardedCompletion = nil
            completion?(false)
            loadRewarded()
        } else {
            loadInterstitial()
        }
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
