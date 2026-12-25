import UIKit

enum Haptics {
    /// 설정에서 끌 수 있다 (값이 없으면 켜짐).
    static var isOn: Bool {
        UserDefaults.standard.object(forKey: "settings.haptics") as? Bool ?? true
    }

    static func tap() {
        guard isOn else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
    static func hit() {
        guard isOn else { return }
        UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
    }
    static func success() {
        guard isOn else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
    static func failure() {
        guard isOn else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.error)
    }
}
